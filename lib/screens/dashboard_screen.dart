import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/scan_models.dart';
import '../services/app_updater_service.dart';
import '../state/scanner_controller.dart';
import '../widgets/flagship_widgets.dart';

class DashboardScreen extends StatelessWidget {
  final ScannerController controller;
  final VoidCallback onOpenResults;
  final VoidCallback onOpenManualScan;
  final VoidCallback onOpenSources;

  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onOpenResults,
    required this.onOpenManualScan,
    required this.onOpenSources,
  });

  @override
  Widget build(BuildContext context) {
    final isFa = controller.isFa;
    final p = controller.progress;
    final activeTargets = controller.buildActiveTargets();
    final topPassed =
        controller.allResults.where((r) => r.passed).take(5).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      children: [
        if (controller.hasAvailableUpdate && controller.updateInfo != null) ...[
          _updateBanner(context, controller.updateInfo!, isFa),
          const SizedBox(height: 12),
        ],
        _heroBento(context, isFa, activeTargets.length),
        const SizedBox(height: 12),
        _telemetryBento(isFa, p),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _kpiTile(
                isFa ? 'سالم' : 'Passed',
                '${p.passed}',
                FlagshipColors.neon,
                Icons.verified_rounded,
                isFa ? 'تاییدشده' : 'verified',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _kpiTile(
                isFa ? 'ناموفق' : 'Failed',
                '${p.failed}',
                FlagshipColors.rose,
                Icons.cancel_rounded,
                isFa ? 'رد شده' : 'filtered out',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _kpiTile(
                isFa ? 'بهترین پینگ' : 'Best Ping',
                p.bestPingMs > 0 ? '${p.bestPingMs} ms' : '—',
                FlagshipColors.cyan,
                Icons.speed_rounded,
                isFa ? 'کمترین تاخیر' : 'lowest RTT',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _kpiTile(
                isFa ? 'سرعت دانلود' : 'Download',
                p.avgSpeedMbps > 0
                    ? '${p.avgSpeedMbps.toStringAsFixed(1)} Mbps'
                    : '—',
                FlagshipColors.amber,
                Icons.bolt_rounded,
                isFa ? 'میانگین' : 'average',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Quick Action Bento Row: Manual Clean IP + Specialized Sources
        Row(
          children: [
            Expanded(
              child: SpringBentoCard(
                onTap: onOpenManualScan,
                padding: const EdgeInsets.all(14),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0E2936), Color(0xFF0D141C)],
                ),
                borderColor: FlagshipColors.cyan.withValues(alpha: 0.28),
                borderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.biotech_rounded, color: FlagshipColors.cyan, size: 22),
                    const SizedBox(height: 10),
                    Text(
                      isFa ? 'اسکن دستی آی‌پی تمیز' : 'Manual Clean IP',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isFa ? 'تست واقعی IP و CIDR دلخواه' : 'Probe custom IP & CIDR',
                      style: const TextStyle(fontSize: 10.5, color: Colors.white54),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SpringBentoCard(
                onTap: onOpenSources,
                padding: const EdgeInsets.all(14),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF14281E), Color(0xFF0D141B)],
                ),
                borderColor: FlagshipColors.neon.withValues(alpha: 0.25),
                borderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.hub_rounded, color: FlagshipColors.neon, size: 22),
                    const SizedBox(height: 10),
                    Text(
                      isFa ? 'منابع تخصصی' : 'Pro Sources',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isFa
                          ? '${controller.enabledSourceIds.length} منبع فعال + ۲۰ کشور'
                          : '${controller.enabledSourceIds.length} feeds + 20 countries',
                      style: const TextStyle(fontSize: 10.5, color: Colors.white54),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _demoTile(context, isFa),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: _supportTile(context, isFa),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isFa ? '۵ آی‌پی برتر آخرین اسکن' : 'Top 5 Ranked IPs',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            TextButton(
              onPressed: onOpenResults,
              child: Text(isFa ? 'همه نتایج' : 'All results'),
            ),
          ],
        ),
        if (topPassed.isEmpty)
          _emptyLeaderboard(isFa)
        else
          ...topPassed.map((r) => _leaderTile(context, isFa, r)),
      ],
    );
  }

  Widget _updateBanner(BuildContext context, AppUpdateInfo info, bool isFa) {
    return SpringBentoCard(
      onTap: () => AppUpdaterService.showUpdateSheet(context, info, isFa),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      gradient: const LinearGradient(
        colors: [Color(0xFF0E2D1E), Color(0xFF0D1D24)],
      ),
      borderColor: FlagshipColors.neon.withValues(alpha: 0.45),
      borderRadius: 20,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: FlagshipColors.neon.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.system_update_rounded,
              color: FlagshipColors.neon,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isFa
                      ? 'نسخه جدید v${info.latestVersion} منتشر شد!'
                      : 'New version v${info.latestVersion} available!',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                    color: FlagshipColors.neon,
                  ),
                ),
                Text(
                  isFa ? 'برای مشاهده تغییرات و دانلود مستقیم کلیک کنید' : 'Tap for changelog & direct APK download',
                  style: const TextStyle(fontSize: 10.5, color: Colors.white60),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: FlagshipColors.neon),
        ],
      ),
    );
  }

  Widget _heroBento(BuildContext context, bool isFa, int targetCount) {
    final isScanning = controller.isScanning;
    return SpringBentoCard(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0F261C), Color(0xFF0B1117)],
      ),
      borderColor: FlagshipColors.neon.withValues(alpha: isScanning ? 0.35 : 0.14),
      borderRadius: 26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedRadarOrb(active: isScanning, size: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'miliscanner Pro',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isFa
                          ? 'اسکنر پیشرفته پروکسی آی‌پی و آی‌پی تمیز کلودفلر'
                          : 'Flagship Cloudflare ProxyIP & Clean IP Scanner',
                      style: const TextStyle(fontSize: 11.5, color: Colors.white60),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _pill(
                icon: controller.engineInfo.goAvailable
                    ? Icons.memory_rounded
                    : Icons.bolt_rounded,
                label: controller.activeEngineLabel.isEmpty
                    ? 'Go + Dart'
                    : controller.activeEngineLabel,
                color: controller.engineInfo.goAvailable
                    ? FlagshipColors.neon
                    : FlagshipColors.amber,
              ),
              _pill(
                icon: Icons.travel_explore_rounded,
                label: '$targetCount ${isFa ? 'هدف فعال' : 'targets'}',
                color: FlagshipColors.cyan,
              ),
              _pill(
                icon: Icons.public_rounded,
                label: '${controller.selectedCountries.length} ${isFa ? 'کشور' : 'countries'}',
                color: FlagshipColors.violet,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: FlagshipColors.neon,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: isScanning ? null : controller.startScan,
                  icon: Icon(isScanning ? Icons.radar_rounded : Icons.play_arrow_rounded),
                  label: Text(
                    isScanning
                        ? (isFa ? 'در حال اسکن...' : 'Scanning...')
                        : (isFa ? 'شروع اسکن هوشمند' : 'Start Smart Scan'),
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                ),
              ),
              if (isScanning) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: controller.togglePause,
                  icon: Icon(
                    controller.progress.isPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: FlagshipColors.rose),
                  onPressed: controller.stopScan,
                  icon: const Icon(Icons.stop_rounded, color: Colors.white),
                ),
              ],
            ],
          ),
          if (controller.lastError != null) ...[
            const SizedBox(height: 10),
            Text(
              controller.lastError!,
              style: const TextStyle(color: FlagshipColors.rose, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _telemetryBento(bool isFa, ScanProgress p) {
    return SpringBentoCard(
      gradient: const LinearGradient(
        colors: [Color(0xFF101922), Color(0xFF0A1016)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: 24,
      child: Column(
        children: [
          Row(
            children: [
              ScanProgressRadialGauge(
                fraction: p.fraction,
                phaseLabel: p.phase.toUpperCase(),
                subLabel: '${(p.elapsedMs / 1000).toStringAsFixed(1)}s',
                active: controller.isScanning,
                accent: FlagshipColors.neon,
                size: 112,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isFa ? 'تله‌متری زنده موتور اسکن' : 'Live Engine Telemetry',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _miniMetric(
                      isFa ? 'پیشرفت' : 'Progress',
                      '${p.completed} / ${p.total}',
                      Colors.white,
                    ),
                    const SizedBox(height: 5),
                    _miniMetric(
                      isFa ? 'بهترین IP' : 'Top IP',
                      p.bestIp.isEmpty ? '—' : p.bestIp,
                      FlagshipColors.neon,
                    ),
                    const SizedBox(height: 5),
                    _miniMetric(
                      isFa ? 'حالت' : 'Mode',
                      controller.isDemo
                          ? (isFa ? 'دمو' : 'Demo')
                          : (isFa ? 'موتور همزمان' : 'Concurrent'),
                      FlagshipColors.cyan,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LiveLatencySplineChart(
            samples: controller.liveLatencySamples,
            color: FlagshipColors.neon,
            title: isFa ? 'نمودار لحظه‌ای تاخیر (RTT)' : 'Live Latency Curve (RTT)',
            height: 78,
          ),
        ],
      ),
    );
  }

  Widget _miniMetric(String label, String value, Color color) {
    return Row(
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white54)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _kpiTile(
    String label,
    String value,
    Color accent,
    IconData icon,
    String hint,
  ) {
    return SpringBentoCard(
      padding: const EdgeInsets.all(14),
      backgroundColor: FlagshipColors.surfaceMid,
      borderColor: accent.withValues(alpha: 0.22),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Colors.white60),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: accent,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            hint,
            style: const TextStyle(fontSize: 10.5, color: Colors.white38),
          ),
        ],
      ),
    );
  }

  Widget _demoTile(BuildContext context, bool isFa) {
    return SpringBentoCard(
      onTap: () async {
        if (controller.isDemo) {
          controller.clearResults();
        } else {
          await controller.loadDemoResults();
        }
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              controller.isDemo
                  ? (isFa ? '۱۸ نتیجه دمویی بارگذاری شد.' : '18 demo results loaded.')
                  : (isFa ? 'دمو پاک شد.' : 'Demo cleared.'),
            ),
          ),
        );
      },
      padding: const EdgeInsets.all(14),
      gradient: const LinearGradient(
        colors: [Color(0xFF172736), Color(0xFF0E151E)],
      ),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.auto_awesome_rounded, color: FlagshipColors.cyan, size: 20),
          const SizedBox(height: 8),
          Text(
            controller.isDemo
                ? (isFa ? 'پاک کردن دمو' : 'Clear demo')
                : (isFa ? 'پیش‌نمایش دمو' : 'Load Demo'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
          ),
          const SizedBox(height: 2),
          Text(
            isFa ? '۱۸ نتیجه نمونه' : '18 sample nodes',
            style: const TextStyle(fontSize: 10.5, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _supportTile(BuildContext context, bool isFa) {
    return SpringBentoCard(
      onTap: () => launchUrl(
        Uri.parse('https://t.me/miliconfig'),
        mode: LaunchMode.externalApplication,
      ),
      padding: const EdgeInsets.all(14),
      backgroundColor: const Color(0xFF191226),
      borderColor: FlagshipColors.violet.withValues(alpha: 0.35),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.forum_rounded, color: FlagshipColors.violet, size: 20),
          const SizedBox(height: 8),
          Text(
            isFa ? 'پشتیبانی' : 'Support',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
          ),
          const SizedBox(height: 2),
          const Text(
            '@miliconfig',
            style: TextStyle(fontSize: 10.5, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _emptyLeaderboard(bool isFa) {
    return SpringBentoCard(
      padding: const EdgeInsets.all(18),
      backgroundColor: FlagshipColors.surfaceLow,
      borderRadius: 22,
      child: Row(
        children: [
          const Icon(Icons.radar_rounded, color: Colors.white24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isFa
                  ? 'دکمه «شروع اسکن هوشمند» را بزنید یا از تب «آی‌پی تمیز» اسکن دستی انجام دهید.'
                  : 'Tap Start Smart Scan or switch to Clean IP tab for manual scanning.',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _leaderTile(BuildContext context, bool isFa, ScanResult r) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: FlagshipColors.surfaceMid,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FlagshipColors.borderSubtle(0.07)),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CountryFlagBadge(countryCode: r.country),
            const SizedBox(width: 8),
            QualityGradeBadge(score: r.score, passed: r.passed),
          ],
        ),
        title: Text(
          r.endpoint,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
        subtitle: Text(
          '${r.provider} • ${r.colo.isEmpty ? 'CF' : r.colo} • ${r.isIpv6 ? "IPv6" : "IPv4"}',
          style: const TextStyle(fontSize: 11, color: Colors.white54),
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
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              '${r.score.toStringAsFixed(1)} pts',
              style: const TextStyle(fontSize: 10.5, color: Colors.white54),
            ),
          ],
        ),
        onTap: () {
          Clipboard.setData(ClipboardData(text: r.endpoint));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isFa ? 'کپی شد: ${r.endpoint}' : 'Copied: ${r.endpoint}'),
              duration: const Duration(seconds: 1),
            ),
          );
        },
      ),
    );
  }

  Widget _pill({required IconData icon, required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
