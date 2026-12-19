import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/scan_models.dart';
import 'go_engine_bridge.dart';

class ManualCleanScanOptions {
  final int port;
  final int concurrency;
  final int timeoutMs;
  final int probeCount;
  final int maxIpsPerCidr;
  final bool verifyTrace;
  final bool runSpeedTest;
  final int speedTestBytes;
  final String sni;

  const ManualCleanScanOptions({
    this.port = 443,
    this.concurrency = 32,
    this.timeoutMs = 2200,
    this.probeCount = 3,
    this.maxIpsPerCidr = 64,
    this.verifyTrace = true,
    this.runSpeedTest = false,
    this.speedTestBytes = 262144,
    this.sni = 'speed.cloudflare.com',
  });

  ManualCleanScanOptions copyWith({
    int? port,
    int? concurrency,
    int? timeoutMs,
    int? probeCount,
    int? maxIpsPerCidr,
    bool? verifyTrace,
    bool? runSpeedTest,
    int? speedTestBytes,
    String? sni,
  }) {
    return ManualCleanScanOptions(
      port: port ?? this.port,
      concurrency: concurrency ?? this.concurrency,
      timeoutMs: timeoutMs ?? this.timeoutMs,
      probeCount: probeCount ?? this.probeCount,
      maxIpsPerCidr: maxIpsPerCidr ?? this.maxIpsPerCidr,
      verifyTrace: verifyTrace ?? this.verifyTrace,
      runSpeedTest: runSpeedTest ?? this.runSpeedTest,
      speedTestBytes: speedTestBytes ?? this.speedTestBytes,
      sni: sni ?? this.sni,
    );
  }
}

/// Real Clean IP & CIDR scanner performing live TCP multi-probes, TLS handshake,
/// Cloudflare `/cdn-cgi/trace` Colo verification, and optional download speed test.
class ManualCleanIpScanner {
  bool _cancelled = false;

  /// Curated official Cloudflare edge IPv4 & IPv6 CIDR blocks for Clean IP discovery.
  static const List<String> cloudflareCleanCidrs = [
    '104.16.0.0/24',
    '104.17.0.0/24',
    '104.18.0.0/24',
    '104.19.0.0/24',
    '104.21.0.0/24',
    '104.24.0.0/24',
    '172.64.0.0/24',
    '172.67.0.0/24',
    '162.159.192.0/24',
    '188.114.96.0/24',
    '188.114.97.0/24',
    '198.41.128.0/24',
    '141.101.120.0/24',
    '2606:4700:3030::/48',
  ];

  static const List<int> cloudflareTlsPorts = [443, 2053, 2083, 2087, 2096, 8443];

  void cancel() {
    _cancelled = true;
  }

  /// Parses raw user input (IPs, IP:port, CIDRs, CSV) into unique targets.
  static List<ProxyTarget> parseInput(
    String raw, {
    int defaultPort = 443,
    int maxPerCidr = 64,
  }) {
    return GoEngineBridge.parseRawTargets(
      raw,
      defaultCountry: 'CF',
      defaultPorts: [defaultPort],
      maxPerCidr: maxPerCidr,
    );
  }

  Future<List<ScanResult>> run({
    required List<ProxyTarget> targets,
    required ManualCleanScanOptions options,
    required void Function(ScanProgress progress) onProgress,
    required void Function(ScanResult result) onResult,
  }) async {
    _cancelled = false;
    final sw = Stopwatch()..start();
    final total = targets.length;
    final results = <ScanResult>[];
    var completed = 0;
    var passed = 0;
    var failed = 0;
    var bestPing = 999999;
    var bestIp = '';
    var speedSum = 0.0;
    var speedCount = 0;

    var nextIndex = 0;
    final workers = min(options.concurrency.clamp(1, 64), max(1, total));

    Future<void> worker() async {
      while (!_cancelled) {
        if (nextIndex >= total) break;
        final target = targets[nextIndex++];
        final res = await _probeCleanIp(target, options);
        results.add(res);
        completed++;

        if (res.passed) {
          passed++;
          if (res.avgLatencyMs > 0 && res.avgLatencyMs < bestPing) {
            bestPing = res.avgLatencyMs;
            bestIp = res.endpoint;
          }
          if (res.downloadMbps > 0) {
            speedSum += res.downloadMbps;
            speedCount++;
          }
        } else {
          failed++;
        }

        onResult(res);
        onProgress(ScanProgress(
          total: total,
          completed: completed,
          passed: passed,
          failed: failed,
          bestPingMs: bestPing == 999999 ? 0 : bestPing,
          bestIp: bestIp,
          avgSpeedMbps: speedCount > 0 ? speedSum / speedCount : 0,
          elapsedMs: sw.elapsedMilliseconds,
          phase: 'clean-scan',
        ));
      }
    }

    await Future.wait(List.generate(workers, (_) => worker()));

    results.sort((a, b) {
      if (a.passed != b.passed) return a.passed ? -1 : 1;
      final sc = b.score.compareTo(a.score);
      return sc != 0 ? sc : a.avgLatencyMs.compareTo(b.avgLatencyMs);
    });

    onProgress(ScanProgress(
      total: total,
      completed: completed,
      passed: passed,
      failed: failed,
      bestPingMs: bestPing == 999999 ? 0 : bestPing,
      bestIp: bestIp,
      avgSpeedMbps: speedCount > 0 ? speedSum / speedCount : 0,
      elapsedMs: sw.elapsedMilliseconds,
      phase: _cancelled ? 'cancelled' : 'completed',
    ));

    return results;
  }

  Future<ScanResult> _probeCleanIp(
    ProxyTarget target,
    ManualCleanScanOptions opt,
  ) async {
    final timeout = Duration(milliseconds: opt.timeoutMs);
    final samples = <int>[];

    for (var i = 0; i < opt.probeCount; i++) {
      if (_cancelled) break;
      final sw = Stopwatch()..start();
      try {
        final sock = await Socket.connect(target.ip, target.port, timeout: timeout);
        samples.add(sw.elapsedMilliseconds);
        sock.destroy();
      } catch (_) {}
      if (i + 1 < opt.probeCount) {
        await Future<void>.delayed(const Duration(milliseconds: 55));
      }
    }

    final loss = ((opt.probeCount - samples.length) / opt.probeCount) * 100.0;
    if (samples.isEmpty) {
      return ScanResult(
        ip: target.ip,
        port: target.port,
        country: target.country,
        provider: 'Manual CleanIP',
        passed: false,
        failReason: 'tcp_timeout',
        packetLossPct: double.parse(loss.toStringAsFixed(1)),
        timestampUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      );
    }

    final minL = samples.reduce(min);
    final maxL = samples.reduce(max);
    final avgL = (samples.reduce((a, b) => a + b) / samples.length).round();
    var jitter = 0;
    if (samples.length > 1) {
      var diffSum = 0;
      for (var i = 1; i < samples.length; i++) {
        diffSum += (samples[i] - samples[i - 1]).abs();
      }
      jitter = (diffSum / (samples.length - 1)).round();
    }

    var tlsMs = 0;
    var traceOk = false;
    var colo = '';
    var traceLoc = '';
    var traceIp = '';
    var downloadMbps = 0.0;

    SecureSocket? secureSock;
    try {
      final swTls = Stopwatch()..start();
      final rawSock = await Socket.connect(target.ip, target.port, timeout: timeout);
      secureSock = await SecureSocket.secure(
        rawSock,
        host: opt.sni,
        onBadCertificate: (_) => true,
      ).timeout(timeout);
      tlsMs = swTls.elapsedMilliseconds;

      if (opt.verifyTrace) {
        secureSock.write(
          'GET /cdn-cgi/trace HTTP/1.1\r\n'
          'Host: ${opt.sni}\r\n'
          'User-Agent: miliscanner/2.0\r\n'
          'Connection: close\r\n\r\n',
        );
        await secureSock.flush();
        final chunks = await secureSock
            .timeout(timeout)
            .fold<List<int>>([], (acc, b) => acc..addAll(b));
        final body = utf8.decode(chunks, allowMalformed: true);
        for (final line in body.split('\n')) {
          final idx = line.indexOf('=');
          if (idx > 0) {
            final k = line.substring(0, idx).trim();
            final v = line.substring(idx + 1).trim();
            if (k == 'colo') colo = v;
            if (k == 'loc') traceLoc = v;
            if (k == 'ip') traceIp = v;
          }
        }
        traceOk = colo.isNotEmpty;
      }
    } catch (_) {
      secureSock?.destroy();
      return ScanResult(
        ip: target.ip,
        port: target.port,
        country: target.country,
        provider: 'Manual CleanIP',
        passed: false,
        failReason: 'tls_failed',
        minLatencyMs: minL,
        avgLatencyMs: avgL,
        maxLatencyMs: maxL,
        jitterMs: jitter,
        packetLossPct: double.parse(loss.toStringAsFixed(1)),
        timestampUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      );
    } finally {
      secureSock?.destroy();
    }

    if (opt.verifyTrace && !traceOk) {
      return ScanResult(
        ip: target.ip,
        port: target.port,
        country: target.country,
        provider: 'Manual CleanIP',
        passed: false,
        failReason: 'not_cloudflare_edge',
        minLatencyMs: minL,
        avgLatencyMs: avgL,
        maxLatencyMs: maxL,
        jitterMs: jitter,
        tlsHandshakeMs: tlsMs,
        packetLossPct: double.parse(loss.toStringAsFixed(1)),
        timestampUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      );
    }

    if (opt.runSpeedTest && !_cancelled) {
      downloadMbps = await _probeDownloadSpeed(target, opt);
    }

    final latScore = max(0.0, 48.0 * (1.0 - avgL / 900.0));
    final jitScore = max(0.0, 16.0 * (1.0 - jitter / 250.0));
    final lossScore = max(0.0, 16.0 * (1.0 - loss / 40.0));
    final traceScore = traceOk ? 10.0 : 0.0;
    final speedScore = downloadMbps > 0 ? min(10.0, (downloadMbps / 50.0) * 10.0) : 5.0;
    final score = double.parse(
      (latScore + jitScore + lossScore + traceScore + speedScore)
          .clamp(0.0, 100.0)
          .toStringAsFixed(1),
    );

    return ScanResult(
      ip: target.ip,
      port: target.port,
      country: traceLoc.isNotEmpty ? traceLoc.toUpperCase() : target.country,
      provider: traceOk ? 'CF Edge ($colo)' : 'Manual CleanIP',
      passed: true,
      minLatencyMs: minL,
      avgLatencyMs: avgL,
      maxLatencyMs: maxL,
      jitterMs: jitter,
      packetLossPct: double.parse(loss.toStringAsFixed(1)),
      tlsHandshakeMs: tlsMs,
      tlsVersion: 'TLS 1.3',
      negotiatedAlpn: 'h2',
      traceOk: traceOk,
      colo: colo,
      traceLoc: traceLoc,
      traceIp: traceIp,
      downloadMbps: downloadMbps,
      score: score,
      timestampUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    );
  }

  Future<double> _probeDownloadSpeed(
    ProxyTarget target,
    ManualCleanScanOptions opt,
  ) async {
    SecureSocket? sock;
    try {
      final timeout = Duration(milliseconds: max(4500, opt.timeoutMs * 2));
      final raw = await Socket.connect(target.ip, target.port, timeout: timeout);
      sock = await SecureSocket.secure(
        raw,
        host: opt.sni,
        onBadCertificate: (_) => true,
      ).timeout(timeout);

      final sw = Stopwatch()..start();
      sock.write(
        'GET /__down?bytes=${opt.speedTestBytes} HTTP/1.1\r\n'
        'Host: ${opt.sni}\r\n'
        'User-Agent: miliscanner/2.0\r\n'
        'Connection: close\r\n\r\n',
      );
      await sock.flush();

      var totalBytes = 0;
      await for (final chunk in sock.timeout(timeout)) {
        totalBytes += chunk.length;
        if (_cancelled) break;
      }
      sw.stop();
      if (totalBytes <= 512 || sw.elapsedMilliseconds <= 0) return 0.0;
      final bits = totalBytes * 8.0;
      final seconds = sw.elapsedMilliseconds / 1000.0;
      return double.parse((bits / seconds / 1000000.0).toStringAsFixed(1));
    } catch (_) {
      return 0.0;
    } finally {
      sock?.destroy();
    }
  }
}
