package shoesbridge

import (
	"context"
	"encoding/binary"
	"io"
	"net"
	"time"
)

const (
	dnsPort       = 53
	dnsHeaderSize = 12
)

func (t *transport) serveDNSOverUDP(conn net.Conn) {
	query := make([]byte, maxDatagramSize)
	for {
		if err := conn.SetDeadline(time.Now().Add(t.udpIdle)); err != nil {
			return
		}
		n, err := conn.Read(query)
		if err != nil {
			return
		}
		answer := t.resolveDNS(query[:n])
		if answer == nil {
			continue
		}
		if _, err := conn.Write(answer); err != nil {
			return
		}
	}
}

func (t *transport) serveDNSOverTCP(conn net.Conn) {
	var frame [2]byte
	for {
		if err := conn.SetDeadline(time.Now().Add(t.udpIdle)); err != nil {
			return
		}
		if _, err := io.ReadFull(conn, frame[:]); err != nil {
			return
		}
		size := binary.BigEndian.Uint16(frame[:])
		if size < dnsHeaderSize {
			return
		}
		query := make([]byte, size)
		if _, err := io.ReadFull(conn, query); err != nil {
			return
		}
		answer := t.resolveDNS(query)
		if answer == nil {
			return
		}
		binary.BigEndian.PutUint16(frame[:], uint16(len(answer)))
		if _, err := conn.Write(frame[:]); err != nil {
			return
		}
		if _, err := conn.Write(answer); err != nil {
			return
		}
	}
}

func (t *transport) resolveDNS(query []byte) []byte {
	if len(query) < dnsHeaderSize || t.ctx.Err() != nil {
		return nil
	}
	ctx, cancel := context.WithTimeout(t.ctx, t.timeout)
	defer cancel()
	answer, err := t.dnsQuery(ctx, query)
	if err != nil || ctx.Err() != nil || len(answer) < dnsHeaderSize || len(answer) > maxDatagramSize {
		return nil
	}
	return answer
}
