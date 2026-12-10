package main

import (
	"bytes"
	"context"
	"crypto/tls"
	"crypto/x509"
	"encoding/binary"
	"errors"
	"io"
	"mime"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"strconv"
	"strings"
	"time"
)

const (
	shoesDNSHeaderSize = 12
	shoesDNSMaxSize    = 65535 // Maximum size of a DNS message with TCP framing.
	shoesDNSQR         = 0x80
	shoesDNSTimeout    = 5 * time.Second
	shoesDNSMediaType  = "application/dns-message"
)

var (
	errShoesDNSConfig   = errors.New("invalid encrypted DNS configuration")
	errShoesDNSQuery    = errors.New("invalid DNS query")
	errShoesDNSResponse = errors.New("invalid encrypted DNS response")
	errShoesDNSUpstream = errors.New("encrypted DNS upstream unavailable")
)

type shoesDNSUpstream struct {
	URL         string `json:"url"`
	BootstrapIP string `json:"bootstrapIp,omitempty"`
}

type shoesDNSOptions struct {
	Primary shoesDNSUpstream
	Backup  shoesDNSUpstream
	// Dial opens TCP to the destination via the current shoes SOCKS listener.
	Dial    func(context.Context, string) (net.Conn, error)
	Timeout time.Duration
	rootCAs *x509.CertPool // Local test trust roots. Nil uses the system trust store.
}

type shoesDNSClient struct {
	upstreams []shoesDNSEndpoint
	dial      func(context.Context, string) (net.Conn, error)
	timeout   time.Duration
	rootCAs   *x509.CertPool
}

type shoesDNSEndpoint struct {
	url     *url.URL
	target  string
	tlsName string
}

// newShoesDNSClient prepares the user-selected resolvers before handling traffic.
func newShoesDNSClient(options shoesDNSOptions) (*shoesDNSClient, error) {
	if options.Dial == nil || options.Timeout < 0 {
		return nil, errShoesDNSConfig
	}
	client := &shoesDNSClient{dial: options.Dial, timeout: options.Timeout, rootCAs: options.rootCAs}
	if client.timeout == 0 {
		client.timeout = shoesDNSTimeout
	}
	for _, upstream := range []shoesDNSUpstream{options.Primary, options.Backup} {
		if upstream == (shoesDNSUpstream{}) {
			continue
		}
		endpoint, err := parseShoesDNSEndpoint(upstream)
		if err != nil {
			return nil, err
		}
		client.upstreams = append(client.upstreams, endpoint)
	}
	if len(client.upstreams) == 0 {
		return nil, errShoesDNSConfig
	}
	return client, nil
}

func parseShoesDNSEndpoint(upstream shoesDNSUpstream) (shoesDNSEndpoint, error) {
	u, err := url.Parse(upstream.URL)
	if err != nil || u.Opaque != "" || u.User != nil || strings.Contains(upstream.URL, "#") || strings.HasSuffix(u.Host, ":") {
		return shoesDNSEndpoint{}, errShoesDNSConfig
	}
	host := u.Hostname()
	if !validShoesDNSHost(host, strings.HasPrefix(u.Host, "[")) {
		return shoesDNSEndpoint{}, errShoesDNSConfig
	}
	port := u.Port()
	switch u.Scheme {
	case "https":
		if port == "" {
			port = "443"
		}
		if u.Path == "" {
			u.Path = "/dns-query"
		}
	case "tls":
		if (u.Path != "" && u.Path != "/") || u.ForceQuery || u.RawQuery != "" {
			return shoesDNSEndpoint{}, errShoesDNSConfig
		}
		if port == "" {
			port = "853"
		}
	default:
		return shoesDNSEndpoint{}, errShoesDNSConfig
	}
	if n, err := strconv.ParseUint(port, 10, 16); err != nil || n == 0 {
		return shoesDNSEndpoint{}, errShoesDNSConfig
	}
	target := host
	if upstream.BootstrapIP != "" {
		ip, err := netip.ParseAddr(upstream.BootstrapIP)
		if err != nil || ip.Zone() != "" {
			return shoesDNSEndpoint{}, errShoesDNSConfig
		}
		target = ip.Unmap().String()
	}
	return shoesDNSEndpoint{url: u, target: net.JoinHostPort(target, port), tlsName: host}, nil
}

func validShoesDNSHost(host string, bracketed bool) bool {
	if ip, err := netip.ParseAddr(host); err == nil {
		return ip.Zone() == "" && bracketed == ip.Is6()
	}
	host = strings.TrimSuffix(host, ".")
	if bracketed || len(host) == 0 || len(host) > 253 {
		return false
	}
	for label := range strings.SplitSeq(strings.ToLower(host), ".") {
		if len(label) == 0 || len(label) > 63 || label[0] == '-' || label[len(label)-1] == '-' {
			return false
		}
		for _, char := range label {
			if !(char >= 'a' && char <= 'z' || char >= '0' && char <= '9' || char == '-') {
				return false
			}
		}
	}
	return true
}

// DNSQuery exchanges an unframed DNS message over the current shoes route.
// A matching reply with a valid header is returned even for negative answers.
func (c *shoesDNSClient) DNSQuery(ctx context.Context, packet []byte) ([]byte, error) {
	if len(packet) < shoesDNSHeaderSize || len(packet) > shoesDNSMaxSize || packet[2]&shoesDNSQR != 0 {
		return nil, errShoesDNSQuery
	}
	ctx, cancel := context.WithTimeout(ctx, c.timeout)
	defer cancel()
	deadline, _ := ctx.Deadline()
	var lastErr error
	for index, endpoint := range c.upstreams {
		if err := ctx.Err(); err != nil {
			return nil, err
		}
		attemptDeadline := deadline
		if index == 0 && len(c.upstreams) == 2 {
			// Reserve half of the available budget for the configured backup.
			attemptDeadline = deadline.Add(-time.Until(deadline) / 2)
		}
		attemptCtx, cancelAttempt := context.WithDeadline(ctx, attemptDeadline)
		response, err := c.exchange(attemptCtx, endpoint, packet)
		cancelAttempt()
		if parentErr := ctx.Err(); parentErr != nil {
			return nil, parentErr
		}
		if err == nil {
			return response, nil
		}
		lastErr = err
	}
	return nil, lastErr
}

func (c *shoesDNSClient) exchange(ctx context.Context, endpoint shoesDNSEndpoint, packet []byte) ([]byte, error) {
	tlsConfig := &tls.Config{ServerName: endpoint.tlsName, RootCAs: c.rootCAs, MinVersion: tls.VersionTLS12}
	var response []byte
	var err error
	if endpoint.url.Scheme == "https" {
		response, err = c.exchangeDoH(ctx, endpoint, tlsConfig, packet)
	} else {
		response, err = c.exchangeDoT(ctx, endpoint, tlsConfig, packet)
	}
	if err != nil {
		return nil, err
	}
	if len(response) < shoesDNSHeaderSize || len(response) > shoesDNSMaxSize ||
		response[2]&shoesDNSQR == 0 || !bytes.Equal(response[:2], packet[:2]) {
		return nil, errShoesDNSResponse
	}
	return response, nil
}

func (c *shoesDNSClient) exchangeDoH(ctx context.Context, endpoint shoesDNSEndpoint, tlsConfig *tls.Config, packet []byte) ([]byte, error) {
	// This transport belongs to one attempt. Carry its context into Dial because
	// http.Transport detaches the context's deadline for potentially reusable dials.
	transport := &http.Transport{
		DialContext: func(_ context.Context, _, _ string) (net.Conn, error) {
			return c.dial(ctx, endpoint.target)
		},
		TLSClientConfig:        tlsConfig,
		ForceAttemptHTTP2:      true,
		DisableKeepAlives:      true,
		DisableCompression:     true,
		MaxResponseHeaderBytes: 16 * 1024,
	}
	defer transport.CloseIdleConnections()
	client := &http.Client{
		Transport: transport,
		CheckRedirect: func(*http.Request, []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}
	request, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint.url.String(), bytes.NewReader(packet))
	if err != nil {
		return nil, errShoesDNSConfig
	}
	request.Header.Set("Content-Type", shoesDNSMediaType)
	request.Header.Set("Accept", shoesDNSMediaType)
	response, err := client.Do(request)
	if err != nil {
		return nil, errShoesDNSUpstream
	}
	defer response.Body.Close()
	mediaType, _, err := mime.ParseMediaType(response.Header.Get("Content-Type"))
	encoding := response.Header.Get("Content-Encoding")
	if response.StatusCode < http.StatusOK || response.StatusCode >= http.StatusMultipleChoices ||
		err != nil || mediaType != shoesDNSMediaType ||
		(encoding != "" && !strings.EqualFold(encoding, "identity")) || response.ContentLength > shoesDNSMaxSize {
		return nil, errShoesDNSResponse
	}
	body, err := io.ReadAll(io.LimitReader(response.Body, shoesDNSMaxSize+1))
	if err != nil {
		return nil, errShoesDNSUpstream
	}
	return body, nil
}

func (c *shoesDNSClient) exchangeDoT(ctx context.Context, endpoint shoesDNSEndpoint, tlsConfig *tls.Config, packet []byte) ([]byte, error) {
	conn, err := c.dial(ctx, endpoint.target)
	if err != nil {
		return nil, errShoesDNSUpstream
	}
	defer conn.Close()
	stop := context.AfterFunc(ctx, func() { _ = conn.Close() })
	defer stop()
	deadline, _ := ctx.Deadline()
	if err := conn.SetDeadline(deadline); err != nil {
		return nil, errShoesDNSUpstream
	}
	tlsConn := tls.Client(conn, tlsConfig)
	if err := tlsConn.HandshakeContext(ctx); err != nil {
		return nil, errShoesDNSUpstream
	}
	frame := make([]byte, len(packet)+2)
	binary.BigEndian.PutUint16(frame, uint16(len(packet)))
	copy(frame[2:], packet)
	if _, err := io.Copy(tlsConn, bytes.NewReader(frame)); err != nil {
		return nil, errShoesDNSUpstream
	}
	var length [2]byte
	if _, err := io.ReadFull(tlsConn, length[:]); err != nil {
		return nil, errShoesDNSUpstream
	}
	size := binary.BigEndian.Uint16(length[:])
	if size < shoesDNSHeaderSize {
		return nil, errShoesDNSResponse
	}
	response := make([]byte, size)
	if _, err := io.ReadFull(tlsConn, response); err != nil {
		return nil, errShoesDNSUpstream
	}
	return response, nil
}
