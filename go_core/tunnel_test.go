package edgepulse

import (
	"bufio"
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/binary"
	"fmt"
	"io"
	"math/big"
	"net"
	"net/http"
	"testing"
	"time"
)

const testUUID = "9f1b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d"

// fakeVlessServer accepts one WebSocket connection, decodes the VLESS request
// and answers with an HTTP reply, exactly like a VLESS worker would.
func fakeVlessServer(t *testing.T) (string, int, chan []byte) {
	t.Helper()
	cert := selfSignedCert(t)
	ln, err := tls.Listen("tcp", "127.0.0.1:0", &tls.Config{Certificates: []tls.Certificate{cert}})
	if err != nil {
		t.Fatalf("listen: %v", err)
	}
	t.Cleanup(func() { _ = ln.Close() })

	seen := make(chan []byte, 1)
	go func() {
		conn, err := ln.Accept()
		if err != nil {
			return
		}
		defer conn.Close()
		_ = conn.SetDeadline(time.Now().Add(5 * time.Second))
		br := bufio.NewReader(conn)
		req, err := http.ReadRequest(br)
		if err != nil {
			return
		}
		if req.Header.Get("Upgrade") != "websocket" {
			return
		}
		fmt.Fprint(conn, "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: test\r\n\r\n")

		payload, err := readClientFrame(br)
		if err != nil {
			return
		}
		seen <- payload

		reply := append([]byte{0x00, 0x00}, []byte("HTTP/1.1 204 No Content\r\nConnection: close\r\n\r\n")...)
		frame := []byte{0x82, byte(len(reply))}
		_, _ = conn.Write(append(frame, reply...))
	}()

	addr := ln.Addr().(*net.TCPAddr)
	return "127.0.0.1", addr.Port, seen
}

func readClientFrame(br *bufio.Reader) ([]byte, error) {
	head := make([]byte, 2)
	if _, err := io.ReadFull(br, head); err != nil {
		return nil, err
	}
	if head[1]&0x80 == 0 {
		return nil, fmt.Errorf("client frame must be masked")
	}
	length := int(head[1] & 0x7f)
	if length == 126 {
		var v uint16
		if err := binary.Read(br, binary.BigEndian, &v); err != nil {
			return nil, err
		}
		length = int(v)
	}
	mask := make([]byte, 4)
	if _, err := io.ReadFull(br, mask); err != nil {
		return nil, err
	}
	data := make([]byte, length)
	if _, err := io.ReadFull(br, data); err != nil {
		return nil, err
	}
	for i := range data {
		data[i] ^= mask[i%4]
	}
	return data, nil
}

func selfSignedCert(t *testing.T) tls.Certificate {
	t.Helper()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatalf("key: %v", err)
	}
	tmpl := &x509.Certificate{
		SerialNumber: big.NewInt(1),
		Subject:      pkix.Name{CommonName: "tunnel.test"},
		DNSNames:     []string{"tunnel.test"},
		NotBefore:    time.Now().Add(-time.Hour),
		NotAfter:     time.Now().Add(time.Hour),
		KeyUsage:     x509.KeyUsageDigitalSignature | x509.KeyUsageCertSign,
		ExtKeyUsage:  []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
	}
	der, err := x509.CreateCertificate(rand.Reader, tmpl, tmpl, &key.PublicKey, key)
	if err != nil {
		t.Fatalf("cert: %v", err)
	}
	return tls.Certificate{Certificate: [][]byte{der}, PrivateKey: key}
}

func TestProbeTunnelRealRoundTrip(t *testing.T) {
	host, port, seen := fakeVlessServer(t)

	scanner := NewScanner(ScanConfig{
		TimeoutMs:        3000,
		RealTunnel:       true,
		TunnelHost:       "tunnel.test",
		TunnelUUID:       testUUID,
		TunnelPath:       "/?ed=2048",
		TunnelTargetHost: "cp.cloudflare.com",
		TunnelTargetPort: 80,
		TunnelTimeoutMs:  4000,
	})

	ok, ms, reason := scanner.probeTunnel(context.Background(), host, port)
	if !ok {
		t.Fatalf("tunnel probe failed: %s", reason)
	}
	if ms <= 0 {
		t.Fatalf("expected a positive round-trip time, got %d", ms)
	}

	select {
	case payload := <-seen:
		if len(payload) < 24 {
			t.Fatalf("vless request too short: %d bytes", len(payload))
		}
		if payload[0] != 0x00 || payload[18] != 0x01 {
			t.Fatalf("unexpected vless preamble: % x", payload[:19])
		}
		uuidBytes, _ := parseUUID(testUUID)
		if string(payload[1:17]) != string(uuidBytes) {
			t.Fatalf("uuid mismatch in vless request")
		}
		if binary.BigEndian.Uint16(payload[19:21]) != 80 {
			t.Fatalf("unexpected target port in vless request")
		}
		if payload[21] != 0x02 {
			t.Fatalf("expected domain address type, got %d", payload[21])
		}
		hostLen := int(payload[22])
		if string(payload[23:23+hostLen]) != "cp.cloudflare.com" {
			t.Fatalf("unexpected tunnel target host")
		}
	case <-time.After(3 * time.Second):
		t.Fatalf("fake server never received a vless request")
	}
}

func TestTunnelSkipsWhenNotConfigured(t *testing.T) {
	scanner := NewScanner(ScanConfig{RealTunnel: true, TunnelHost: "your-worker.workers.dev"})
	if scanner.isTunnelConfigured() {
		t.Fatalf("placeholder worker host must not count as configured")
	}
	if ok, _, _ := scanner.probeTunnel(context.Background(), "127.0.0.1", 443); ok {
		t.Fatalf("tunnel probe must not pass without a configured worker")
	}

	zeroUUID := NewScanner(ScanConfig{RealTunnel: true, TunnelHost: "worker.example.com"})
	if zeroUUID.isTunnelConfigured() {
		t.Fatalf("the all-zero placeholder UUID must not count as configured")
	}
}

func TestLimitPassingResults(t *testing.T) {
	results := []ScanResult{
		{IP: "1.1.1.1", Passed: true},
		{IP: "1.1.1.2", Passed: true},
		{IP: "1.1.1.3", Passed: false},
		{IP: "1.1.1.4", Passed: true},
	}
	limited := limitPassingResults(results, 2)
	passing := 0
	for _, r := range limited {
		if r.Passed {
			passing++
		}
	}
	if passing != 2 {
		t.Fatalf("expected 2 passing results, got %d", passing)
	}
	if len(limitPassingResults(results, 0)) != 4 {
		t.Fatalf("limit 0 must keep every result")
	}
}
