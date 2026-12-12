package edgepulse

import (
	"bufio"
	"bytes"
	"context"
	"crypto/rand"
	"crypto/tls"
	"encoding/base64"
	"encoding/binary"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"strings"
	"time"
)

// tunnelProbe is a minimal VLESS-over-WebSocket client. It proves that a
// candidate IP really carries tunnel traffic: TLS with the worker SNI, a real
// WebSocket upgrade, a VLESS request, and an HTTP answer that comes back
// through the same tunnel. A TCP connect or a CDN trace alone cannot prove it.

// isTunnelConfigured reports whether the user gave a usable tunnel host.
func (s *Scanner) isTunnelConfigured() bool {
	h := strings.TrimSpace(s.cfg.TunnelHost)
	if h == "" || strings.Contains(h, "your-worker") {
		return false
	}
	uuid, err := parseUUID(s.cfg.TunnelUUID)
	if err != nil {
		return false
	}
	for _, b := range uuid {
		if b != 0 {
			return true
		}
	}
	return false // the all-zero placeholder UUID cannot open a tunnel
}

// probeTunnel runs one full VLESS round trip through ip:port.
func (s *Scanner) probeTunnel(ctx context.Context, ip string, port int) (bool, int64, string) {
	if !s.cfg.RealTunnel {
		return false, 0, "disabled"
	}
	host := strings.TrimSpace(s.cfg.TunnelHost)
	uuid, err := parseUUID(s.cfg.TunnelUUID)
	if err != nil {
		return false, 0, "bad_uuid"
	}
	targetHost := strings.TrimSpace(s.cfg.TunnelTargetHost)
	if targetHost == "" {
		targetHost = "cp.cloudflare.com"
	}
	targetPort := s.cfg.TunnelTargetPort
	if targetPort <= 0 || targetPort > 65535 {
		targetPort = 80
	}

	timeout := time.Duration(s.cfg.TunnelTimeoutMs) * time.Millisecond
	if timeout <= 0 {
		timeout = 6 * time.Second
	}
	tctx, cancel := context.WithTimeout(ctx, timeout)
	defer cancel()

	start := time.Now()
	d := net.Dialer{Timeout: timeout}
	raw, err := d.DialContext(tctx, "tcp", Endpoint(ip, port))
	if err != nil {
		return false, 0, "tunnel_dial_failed"
	}
	defer raw.Close()
	if dl, ok := tctx.Deadline(); ok {
		_ = raw.SetDeadline(dl)
	}

	tlsConn := tls.Client(raw, &tls.Config{
		ServerName:         host,
		InsecureSkipVerify: true, // raw IP, certificate belongs to the worker host
		MinVersion:         tls.VersionTLS12,
		NextProtos:         []string{"http/1.1"},
	})
	if err := tlsConn.HandshakeContext(tctx); err != nil {
		return false, 0, "tunnel_tls_failed"
	}

	path := tunnelPath(s.cfg.TunnelPath)
	wsKey := make([]byte, 16)
	if _, err := rand.Read(wsKey); err != nil {
		return false, 0, "random_failed"
	}
	upgrade := fmt.Sprintf(
		"GET %s HTTP/1.1\r\n"+
			"Host: %s\r\n"+
			"Upgrade: websocket\r\n"+
			"Connection: Upgrade\r\n"+
			"Sec-WebSocket-Key: %s\r\n"+
			"Sec-WebSocket-Version: 13\r\n"+
			"User-Agent: Mozilla/5.0\r\n\r\n",
		path, host, base64.StdEncoding.EncodeToString(wsKey),
	)
	if _, err := io.WriteString(tlsConn, upgrade); err != nil {
		return false, 0, "ws_write_failed"
	}

	br := bufio.NewReader(tlsConn)
	resp, err := http.ReadResponse(br, &http.Request{
		Method: http.MethodGet,
		URL:    &url.URL{Path: path, Host: host},
	})
	if err != nil {
		return false, 0, "ws_handshake_failed"
	}
	if resp.StatusCode != http.StatusSwitchingProtocols {
		return false, 0, fmt.Sprintf("ws_status_%d", resp.StatusCode)
	}

	ws := &wsStream{conn: tlsConn, br: br}
	if err := ws.writeBinary(buildVlessRequest(uuid, targetHost, targetPort)); err != nil {
		return false, 0, "ws_frame_write_failed"
	}

	payload, err := ws.readPayload(1500)
	if err != nil && len(payload) == 0 {
		return false, 0, "tunnel_read_failed"
	}
	body := stripVlessHeader(payload)
	if !bytes.Contains(body, []byte("HTTP/1.")) {
		return false, 0, "tunnel_no_http_response"
	}
	return true, time.Since(start).Milliseconds(), ""
}

// tunnelPath cleans a WebSocket path and drops Xray early-data parameters that
// this client does not use.
func tunnelPath(p string) string {
	p = strings.TrimSpace(p)
	if i := strings.IndexByte(p, '?'); i >= 0 {
		p = p[:i]
	}
	if p == "" {
		return "/"
	}
	if !strings.HasPrefix(p, "/") {
		p = "/" + p
	}
	return p
}

// parseUUID converts a canonical UUID string into its 16 raw bytes.
func parseUUID(s string) ([]byte, error) {
	clean := strings.ReplaceAll(strings.TrimSpace(s), "-", "")
	if len(clean) != 32 {
		return nil, errors.New("uuid must have 32 hex digits")
	}
	b, err := hex.DecodeString(clean)
	if err != nil {
		return nil, err
	}
	return b, nil
}

// buildVlessRequest encodes a VLESS TCP request that asks the proxy to fetch
// the tunnel target with plain HTTP, which keeps the check independent of the
// target's TLS stack.
func buildVlessRequest(uuid []byte, host string, port int) []byte {
	var b bytes.Buffer
	b.WriteByte(0x00) // version
	b.Write(uuid)     // 16 bytes user id
	b.WriteByte(0x00) // no addons
	b.WriteByte(0x01) // command: TCP

	var portBytes [2]byte
	binary.BigEndian.PutUint16(portBytes[:], uint16(port))
	b.Write(portBytes[:])

	host = strings.Trim(host, "[]")
	if ip := net.ParseIP(host); ip != nil {
		if v4 := ip.To4(); v4 != nil {
			b.WriteByte(0x01) // IPv4
			b.Write(v4)
		} else {
			b.WriteByte(0x03) // IPv6
			b.Write(ip.To16())
		}
	} else {
		if len(host) > 255 {
			host = host[:255]
		}
		b.WriteByte(0x02) // domain
		b.WriteByte(byte(len(host)))
		b.WriteString(host)
	}

	path := "/"
	if strings.Contains(host, "cloudflare.com") || strings.Contains(host, "gstatic.com") {
		path = "/generate_204"
	}
	b.WriteString(fmt.Sprintf(
		"GET %s HTTP/1.1\r\nHost: %s\r\nUser-Agent: miliscanner/1.2\r\nConnection: close\r\n\r\n",
		path, host,
	))
	return b.Bytes()
}

// stripVlessHeader removes the version + addons preamble from the proxy reply.
func stripVlessHeader(p []byte) []byte {
	if len(p) < 2 {
		return nil
	}
	offset := 2 + int(p[1])
	if offset > len(p) {
		return nil
	}
	return p[offset:]
}

// wsStream is a tiny WebSocket client frame layer over an open TLS socket.
type wsStream struct {
	conn net.Conn
	br   *bufio.Reader
}

// writeBinary sends one masked binary frame, as RFC 6455 requires for clients.
func (w *wsStream) writeBinary(payload []byte) error {
	var frame bytes.Buffer
	frame.WriteByte(0x82) // FIN + binary
	n := len(payload)
	switch {
	case n < 126:
		frame.WriteByte(0x80 | byte(n))
	case n <= 65535:
		frame.WriteByte(0x80 | 126)
		var v [2]byte
		binary.BigEndian.PutUint16(v[:], uint16(n))
		frame.Write(v[:])
	default:
		frame.WriteByte(0x80 | 127)
		var v [8]byte
		binary.BigEndian.PutUint64(v[:], uint64(n))
		frame.Write(v[:])
	}
	mask := make([]byte, 4)
	if _, err := rand.Read(mask); err != nil {
		return err
	}
	frame.Write(mask)
	masked := make([]byte, n)
	for i := 0; i < n; i++ {
		masked[i] = payload[i] ^ mask[i%4]
	}
	frame.Write(masked)
	_, err := w.conn.Write(frame.Bytes())
	return err
}

// readPayload reads server frames until an HTTP reply appears or the byte
// budget is used. Ping and close frames are tolerated.
func (w *wsStream) readPayload(limit int) ([]byte, error) {
	var out []byte
	for attempt := 0; attempt < 16; attempt++ {
		opcode, data, err := w.readFrame()
		if err != nil {
			return out, err
		}
		switch opcode {
		case 0x1, 0x2, 0x0:
			out = append(out, data...)
			if bytes.Contains(out, []byte("HTTP/1.")) || len(out) >= limit {
				return out, nil
			}
		case 0x8:
			return out, io.EOF
		}
	}
	return out, nil
}

func (w *wsStream) readFrame() (byte, []byte, error) {
	head := make([]byte, 2)
	if _, err := io.ReadFull(w.br, head); err != nil {
		return 0, nil, err
	}
	opcode := head[0] & 0x0f
	masked := head[1]&0x80 != 0
	length := int64(head[1] & 0x7f)
	switch length {
	case 126:
		var v uint16
		if err := binary.Read(w.br, binary.BigEndian, &v); err != nil {
			return 0, nil, err
		}
		length = int64(v)
	case 127:
		var v uint64
		if err := binary.Read(w.br, binary.BigEndian, &v); err != nil {
			return 0, nil, err
		}
		length = int64(v)
	}
	if length < 0 || length > 1<<20 {
		return 0, nil, errors.New("websocket frame too large")
	}
	var mask []byte
	if masked {
		mask = make([]byte, 4)
		if _, err := io.ReadFull(w.br, mask); err != nil {
			return 0, nil, err
		}
	}
	data := make([]byte, length)
	if _, err := io.ReadFull(w.br, data); err != nil {
		return 0, nil, err
	}
	if masked {
		for i := range data {
			data[i] ^= mask[i%4]
		}
	}
	return opcode, data, nil
}
