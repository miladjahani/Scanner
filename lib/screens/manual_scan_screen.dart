import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/scan_models.dart';
import '../services/manual_clean_ip_scanner.dart';
import '../state/scanner_controller.dart';
import '../widgets/flagship_widgets.dart';

/// Dedicated Manual Clean IP & CIDR Real-Time Scanner Screen.
class ManualScanScreen extends StatefulWidget {
  final ScannerController controller;
  final VoidCallback onOpenResults;

  const ManualScanScreen({
    super.key,
    required this.controller,
    required this.onOpenResults,
  });

  @override
  State<ManualScanScreen> createState() => _ManualScanScreenState();
}

class _ManualScanScreenState extends State<ManualScanScreen> {
  final TextEditingController _inputCtrl = TextEditingController(
    text: '104.16.0.0/24\n172.64.0.0/24',
  );
  final ManualCleanIpScanner _scanner = ManualCleanIpScanner();

  ManualCleanScanOptions _options = const ManualCleanScanOptions();
  bool _running = false;
  bool _fetchingCidrs = false;
  ScanProgress _progress = const ScanProgress();
  final List<ScanResult> _results = [];
  final List<double> _latencySamples = [];

  @override
  void dispose() {
    _scanner.cancel();
    _inputCtrl.dispose();
    super.dispose();
  }

  List<ProxyTarget> get _parsedTargets => ManualCleanIpScanner.parseInput(
        _inputCtrl.text,
        defaultPort: _options.port,
        maxPerCidr: _options.maxIpsPerCidr,
      );

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) return;
    setState(() {
      final current = _inputCtrl.text.trim();
      _inputCtrl.text = current.isEmpty ? text : '$current\n$text';
    });
  }

  Future<void> _fetchOfficialCfCidrs() async {
    setState(() => _fetchingCidrs = true);
    try {
      final raw = await widget.controller.fetchOfficialCloudflareCidrs();
      if (!mounted) return;
      final lines = raw
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .take(6)
          .join('\n');
      setState(() {
        _inputCtrl.text = lines;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.controller.isFa
                ? 'رنج‌های رسمی کلودفلر بارگذاری شدند.'
                : 'Loaded official Cloudflare IPv4 CIDRs.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => _fetchingCidrs = false);
    }
  }

  Future<void> _startManualScan() async {
    if (_running) return;
    final targets = _parsedTargets;
    final isFa = widget.controller.isFa;
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isFa
                ? 'حداقل یک IP یا رنج CIDR معتبر وارد کنید.'
                : 'Enter at least one valid IP or CIDR range.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _running = true;
      _results.clear();
      _latencySamples.clear();
      _progress = ScanProgress(total: targets.length, phase: 'clean-scan');
    });

    final all = await _scanner.run(
      targets: targets,
      options: _options,
      onProgress: (p) {
        if (!mounted) return;
        setState(() => _progress = p);
      },
      onResult: (r) {
        if (!mounted) return;
        setState(() {
          _results.add(r);
          _results.sort((a, b) {
            if (a.passed != b.passed) return a.passed ? -1 : 1;
            final sc = b.score.compareTo(a.score);
            return sc != 0 ? sc : a.avgLatencyMs.compareTo(b.avgLatencyMs);
          });
          if (r.passed && r.avgLatencyMs > 0) {
            _latencySamples.add(r.avgLatencyMs.toDouble());
            if (_latencySamples.length > 32) {
              _latencySamples.removeAt(0);
            }
          }
        });
      },
    );

    if (!mounted) return;
    setState(() {
      _running = false;
      _results
        ..clear()
        ..addAll(all);
    });
  }

  void _stopScan() {
    _scanner.cancel();
    setState(() => _running = false);
  }

  void _copyTopCleanIps() {
    final isFa = widget.controller.isFa;
    final top = _results.where((r) => r.passed).take(15).toList();
    if (top.isEmpty) return;
    final text = top.map((r) => r.ip).join('\n');
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isFa
              ? '${top.length} آی‌پی تمیز برتر کپی شد.'
              : 'Copied top ${top.length} clean IPs.',
        ),
      ),
    );
  }

  Future<void> _sendToMainResults() async {
    if (_results.isEmpty) return;
    await widget.controller.importManualResults(_results);
    widget.onOpenResults();
  }

  @override
  Widget build(BuildContext context) {
    final isFa = widget.controller.isFa;
    final parsedCount = _parsedTargets.length;
    final passedList = _results.where((r) => r.passed).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
      children: [
        // Header Bento
        SpringBentoCard(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0E242D), Color(0xFF0B1117)],
          ),
          borderColor: FlagshipColors.cyan.withValues(alpha: 0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: FlagshipColors.cyan.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: FlagshipColors.cyan.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.biotech_rounded,
                      color: FlagshipColors.cyan,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isFa
                              ? 'اسکنر واقعی آی‌پی تمیز دستی'
                              : 'Real Manual Clean IP Scanner',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isFa
                              ? 'تست زنده TCP + TLS + Trace کلودفلر (Colo) + سرعت روی IP و CIDR دلخواه'
                              : 'Live TCP + TLS + CF Trace (Colo) + Speed probe on custom IPs & CIDRs',
                          style: const TextStyle(fontSize: 11, color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Quick preset chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ManualCleanIpScanner.cloudflareCleanCidrs.map((cidr) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        backgroundColor: FlagshipColors.surfaceHigh,
                        side: BorderSide(color: FlagshipColors.cyan.withValues(alpha: 0.25)),
                        avatar: const Icon(
                          Icons.add_rounded,
                          size: 14,
                          color: FlagshipColors.cyan,
                        ),
                        label: Text(
                          cidr,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                          ),
                        ),
                        onPressed: () {
                          final cur = _inputCtrl.text.trim();
                          if (cur.contains(cidr)) return;
                          setState(() {
                            _inputCtrl.text = cur.isEmpty ? cidr : '$cur\n$cidr';
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _inputCtrl,
                maxLines: 5,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  height: 1.4,
                ),
                decoration: InputDecoration(
                  hintText:
                      '104.16.132.229\n172.64.155.209:443\n104.18.0.0/24\n2606:4700:3030::/48',
                  suffixIcon: IconButton(
                    tooltip: isFa ? 'پاک کردن' : 'Clear',
                    onPressed: () => setState(() => _inputCtrl.clear()),
                    icon: const Icon(Icons.clear_rounded, size: 18),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pasteClipboard,
                      icon: const Icon(Icons.content_paste_rounded, size: 16),
                      label: Text(
                        isFa ? 'جای‌گذاری' : 'Paste',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _fetchingCidrs ? null : _fetchOfficialCfCidrs,
                      icon: _fetchingCidrs
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_download_rounded, size: 16),
                      label: Text(
                        isFa ? 'رنج رسمی CF' : 'Official CF',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Scan Parameters Bento
        SpringBentoCard(
          backgroundColor: FlagshipColors.surfaceLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.tune_rounded, size: 17, color: FlagshipColors.neon),
                  const SizedBox(width: 6),
                  Text(
                    isFa ? 'تنظیمات اسکن واقعی' : 'Real Scan Parameters',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: FlagshipColors.neon.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$parsedCount ${isFa ? "هدف آماده" : "targets"}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: FlagshipColors.neon,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Port selector
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ManualCleanIpScanner.cloudflareTlsPorts.map((port) {
                  final selected = _options.port == port;
                  return ChoiceChip(
                    label: Text(
                      ':$port',
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                    ),
                    selected: selected,
                    onSelected: _running
                        ? null
                        : (_) => setState(
                              () => _options = _options.copyWith(port: port),
                            ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              // Max IPs per CIDR chips
              Row(
                children: [
                  Text(
                    isFa ? 'نمونه از هر CIDR:' : 'IPs / CIDR:',
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                  const SizedBox(width: 8),
                  ...[24, 64, 128, 254].map((cap) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('$cap', style: const TextStyle(fontSize: 11)),
                        selected: _options.maxIpsPerCidr == cap,
                        onSelected: _running
                            ? null
                            : (_) => setState(
                                  () => _options = _options.copyWith(maxIpsPerCidr: cap),
                                ),
                      ),
                    );
                  }),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  isFa ? 'تایید واقعی /cdn-cgi/trace (تشخیص Colo)' : 'Verify /cdn-cgi/trace (Colo)',
                  style: const TextStyle(fontSize: 12.5),
                ),
                value: _options.verifyTrace,
                onChanged: _running
                    ? null
                    : (v) => setState(
                          () => _options = _options.copyWith(verifyTrace: v),
                        ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  isFa ? 'تست سرعت دانلود واقعی (256KB)' : 'Real Download Speed Probe (256KB)',
                  style: const TextStyle(fontSize: 12.5),
                ),
                value: _options.runSpeedTest,
                onChanged: _running
                    ? null
                    : (v) => setState(
                          () => _options = _options.copyWith(runSpeedTest: v),
                        ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _running ? FlagshipColors.rose : FlagshipColors.cyan,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _running ? _stopScan : _startManualScan,
                      icon: Icon(_running ? Icons.stop_rounded : Icons.radar_rounded),
                      label: Text(
                        _running
                            ? (isFa ? 'توقف اسکن دستی' : 'Stop Clean Scan')
                            : (isFa ? 'شروع اسکن واقعی آی‌پی تمیز' : 'Start Real Clean IP Scan'),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Live Telemetry Gauge + Spline
        if (_running || _results.isNotEmpty) ...[
          SpringBentoCard(
            backgroundColor: FlagshipColors.surfaceMid,
            child: Column(
              children: [
                Row(
                  children: [
                    ScanProgressRadialGauge(
                      fraction: _progress.fraction,
                      phaseLabel: _running ? 'LIVE' : 'DONE',
                      subLabel: '${(_progress.elapsedMs / 1000).toStringAsFixed(1)}s',
                      active: _running,
                      accent: FlagshipColors.cyan,
                      size: 108,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _statRow(
                            isFa ? 'تست‌شده' : 'Probed',
                            '${_progress.completed} / ${_progress.total}',
                            Colors.white,
                          ),
                          const SizedBox(height: 6),
                          _statRow(
                            isFa ? 'آی‌پی تمیز سالم' : 'Clean Passed',
                            '${_progress.passed}',
                            FlagshipColors.neon,
                          ),
                          const SizedBox(height: 6),
                          _statRow(
                            isFa ? 'بهترین پینگ' : 'Best Ping',
                            _progress.bestPingMs > 0 ? '${_progress.bestPingMs} ms' : '—',
                            FlagshipColors.cyan,
                          ),
                          if (_progress.avgSpeedMbps > 0) ...[
                            const SizedBox(height: 6),
                            _statRow(
                              isFa ? 'میانگین سرعت' : 'Avg Speed',
                              '${_progress.avgSpeedMbps.toStringAsFixed(1)} Mbps',
                              FlagshipColors.amber,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LiveLatencySplineChart(
                  samples: _latencySamples,
                  color: FlagshipColors.cyan,
                  title: isFa ? 'نمودار زنده پینگ آی‌پی‌های تمیز' : 'Live Clean IP Latency',
                  height: 76,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Action bar & results
        if (passedList.isNotEmpty) ...[
          Row(
            children: [
              Text(
                isFa
                    ? 'آی‌پی‌های تمیز یافت‌شده (${passedList.length})'
                    : 'Found Clean IPs (${passedList.length})',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _copyTopCleanIps,
                icon: const Icon(Icons.copy_all_rounded, size: 16),
                label: Text(isFa ? 'کپی ۱۵ برتر' : 'Copy Top 15'),
              ),
              TextButton.icon(
                onPressed: _sendToMainResults,
                icon: const Icon(Icons.ios_share_rounded, size: 16),
                label: Text(isFa ? 'خروجی' : 'Export'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...passedList.take(40).map((r) => _cleanIpTile(context, isFa, r)),
        ],
      ],
    );
  }

  Widget _statRow(String label, String value, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 11.5, color: Colors.white60)),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _cleanIpTile(BuildContext context, bool isFa, ScanResult r) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: FlagshipColors.surfaceMid,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FlagshipColors.borderSubtle(0.07)),
      ),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        leading: QualityGradeBadge(score: r.score, passed: r.passed),
        title: Row(
          children: [
            Expanded(
              child: Text(
                r.endpoint,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            if (r.colo.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: FlagshipColors.cyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  r.colo,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: FlagshipColors.cyan,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          'TLS ${r.tlsHandshakeMs}ms • Jitter ${r.jitterMs}ms • Loss ${r.packetLossPct}%'
          '${r.downloadMbps > 0 ? " • ${r.downloadMbps} Mbps" : ""}',
          style: const TextStyle(fontSize: 10.5, color: Colors.white54),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${r.avgLatencyMs} ms',
              style: const TextStyle(
                color: FlagshipColors.neon,
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              '${r.score.toStringAsFixed(0)}/100',
              style: const TextStyle(fontSize: 10, color: Colors.white54),
            ),
          ],
        ),
        onTap: () {
          Clipboard.setData(ClipboardData(text: r.ip));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 1),
              content: Text(isFa ? 'کپی شد: ${r.ip}' : 'Copied: ${r.ip}'),
            ),
          );
        },
      ),
    );
  }
}
