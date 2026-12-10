package main

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/x509"
	"encoding/pem"
	"math/big"
	"time"
)

const shoesLoopbackName = "shoes.fetu.invalid"

type shoesLoopbackIdentity struct {
	certificate []byte
	certPEM     []byte
	keyPEM      []byte
}

// newShoesLoopbackIdentity pins the bridge to this worker, including when a
// different local process reuses its TCP port after the worker exits.
func newShoesLoopbackIdentity() (shoesLoopbackIdentity, error) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		return shoesLoopbackIdentity{}, errStartFailed
	}
	serial, err := rand.Int(rand.Reader, new(big.Int).Lsh(big.NewInt(1), 128))
	if err != nil {
		return shoesLoopbackIdentity{}, errStartFailed
	}
	if serial.Sign() == 0 {
		serial.SetInt64(1)
	}
	now := time.Now()
	leaf := &x509.Certificate{
		SerialNumber: serial,
		DNSNames:     []string{shoesLoopbackName},
		NotBefore:    now.Add(-time.Minute),
		NotAfter:     now.AddDate(1, 0, 0),
		KeyUsage:     x509.KeyUsageDigitalSignature,
		ExtKeyUsage:  []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
	}
	der, err := x509.CreateCertificate(rand.Reader, leaf, leaf, &key.PublicKey, key)
	if err != nil {
		return shoesLoopbackIdentity{}, errStartFailed
	}
	privateKey, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		return shoesLoopbackIdentity{}, errStartFailed
	}
	defer clear(privateKey)
	return shoesLoopbackIdentity{
		certificate: der,
		certPEM:     pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: der}),
		keyPEM:      pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: privateKey}),
	}, nil
}
