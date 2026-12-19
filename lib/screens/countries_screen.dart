import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../data/proxy_database.dart';
import '../services/remote_sync_service.dart';
import '../state/scanner_controller.dart';
import '../widgets/flagship_widgets.dart';

class CountriesScreen extends StatefulWidget {
  final ScannerController controller;
  const CountriesScreen({super.key, required this.controller});

  @override
  State<CountriesScreen> createState() => _CountriesScreenState();
}

class _CountriesScreenState extends State<CountriesScreen> {
  late final TextEditingController _customCtrl;
  final TextEditingController _urlCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _customCtrl = TextEditingController(text: widget.controller.customTargetsText);
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _importFromFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'csv'],
    );
    if (result == null || result.files.single.path == null) return;
    final content = await File(result.files.single.path!).readAsString();
    final merged = _customCtrl.text.trim().isEmpty
        ? content.trim()
        : '${_customCtrl.text.trim()}\n${content.trim()}';
    _customCtrl.text = merged;
    await widget.controller.setCustomTargetsText(merged);
  }

  Color _categoryColor(String cat) {
    return switch (cat) {
      'proxyip' => FlagshipColors.neon,
      'cleanip' => FlagshipColors.cyan,
      'cidr' => FlagshipColors.amber,
      'ipv6' => FlagshipColors.violet,
      _ => Colors.white70,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final isFa = c.isFa;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
      children: [
        // Specialized Pro Sources Hub
        SpringBentoCard(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF10242A), Color(0xFF0C1217)],
          ),
          borderColor: FlagshipColors.cyan.withValues(alpha: 0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.hub_rounded, color: FlagshipColors.cyan, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isFa
                          ? 'منابع تخصصی ProxyIP و آی‌پی تمیز'
                          : 'Specialized ProxyIP & Clean IP Feeds',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isFa
                    ? 'منابع دلخواه را فعال کنید و با یک کلیک همگام‌سازی آنلاین انجام دهید.'
                    : 'Toggle curated feeds and sync fresh targets directly from upstream.',
                style: const TextStyle(fontSize: 11, color: Colors.white60),
              ),
              const SizedBox(height: 12),
              ...RemoteSyncService.specializedSources.map((src) {
                final enabled = c.enabledSourceIds.contains(src.id);
                final count = c.syncedSpecializedTargets[src.id]?.length ?? 0;
                final catColor = _categoryColor(src.category);
                return Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  decoration: BoxDecoration(
                    color: enabled
                        ? catColor.withValues(alpha: 0.08)
                        : FlagshipColors.surfaceLow,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: enabled
                          ? catColor.withValues(alpha: 0.38)
                          : FlagshipColors.borderSubtle(0.06),
                    ),
                  ),
                  child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    leading: Checkbox(
                      value: enabled,
                      activeColor: catColor,
                      checkColor: Colors.black,
                      onChanged: (_) => c.toggleSpecializedSource(src.id),
                    ),
                    title: Text(
                      isFa ? src.nameFa : src.nameEn,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: catColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            src.category.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: catColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          count > 0
                              ? '$count ${isFa ? "هدف همگام‌سازی‌شده" : "synced"}'
                              : (isFa ? 'آماده دریافت' : 'ready to sync'),
                          style: const TextStyle(fontSize: 10.5, color: Colors.white54),
                        ),
                      ],
                    ),
                    trailing: IconButton(
                      tooltip: isFa ? 'دریافت این منبع' : 'Sync source',
                      onPressed: c.isSyncing
                          ? null
                          : () async {
                              final n = await c.syncSingleSource(src);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isFa
                                        ? '$n هدف از ${src.nameFa} دریافت شد.'
                                        : 'Synced $n targets from ${src.nameEn}.',
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(Icons.sync_rounded, size: 18),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: FlagshipColors.cyan,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: c.isSyncing
                      ? null
                      : () async {
                          final n = await c.syncEnabledSpecializedSources();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isFa
                                    ? '$n هدف از منابع تخصصی فعال دریافت شد.'
                                    : 'Synced $n targets from enabled feeds.',
                              ),
                            ),
                          );
                        },
                  icon: c.isSyncing
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : const Icon(Icons.cloud_sync_rounded, size: 18),
                  label: Text(
                    isFa
                        ? 'همگام‌سازی همه منابع تخصصی فعال'
                        : 'Sync All Enabled Specialized Sources',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Region Quick Filters + GitHub Sync
        SpringBentoCard(
          backgroundColor: FlagshipColors.surfaceMid,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isFa ? 'انتخاب سریع مناطق و همگام‌سازی کشورها' : 'Quick Regions & Country Sync',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: Text(isFa ? 'همه' : 'All'),
                    onPressed: () => c.selectCountryGroup('ALL'),
                  ),
                  ActionChip(
                    label: Text(isFa ? 'اروپا' : 'Europe'),
                    onPressed: () => c.selectCountryGroup('EU'),
                  ),
                  ActionChip(
                    label: Text(isFa ? 'خاورمیانه' : 'Middle East'),
                    onPressed: () => c.selectCountryGroup('ME'),
                  ),
                  ActionChip(
                    label: Text(isFa ? 'آمریکا' : 'Americas'),
                    onPressed: () => c.selectCountryGroup('AM'),
                  ),
                  ActionChip(
                    label: Text(isFa ? 'آسیا' : 'Asia'),
                    onPressed: () => c.selectCountryGroup('AS'),
                  ),
                  ActionChip(
                    label: Text(isFa ? 'پاک کردن' : 'Clear'),
                    onPressed: () => c.selectCountryGroup('NONE'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: c.isSyncing
                      ? null
                      : () async {
                          final count = await c.syncSelectedFromGitHub();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isFa
                                    ? '$count پروکسی آی‌پی جدید از گیت‌هاب دریافت شد.'
                                    : 'Synced $count fresh ProxyIPs from GitHub.',
                              ),
                            ),
                          );
                        },
                  icon: c.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_download_outlined),
                  label: Text(
                    isFa
                        ? 'به‌روزرسانی آنلاین لیست کشورهای انتخاب‌شده'
                        : 'Sync Selected Countries Online',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Country Grid with zero-emoji vector CountryFlagBadge
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: ProxyDatabase.countries.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.35,
          ),
          itemBuilder: (context, idx) {
            final meta = ProxyDatabase.countries[idx];
            final selected = c.selectedCountries.contains(meta.code);
            final builtInCount = ProxyDatabase.builtInByCountry[meta.code]?.length ?? 0;
            final syncedCount = c.syncedCountryTargets[meta.code]?.length ?? 0;
            final total = syncedCount > 0 ? syncedCount : builtInCount;

            return SpringBentoCard(
              onTap: () => c.toggleCountry(meta.code),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              backgroundColor: selected
                  ? FlagshipColors.neon.withValues(alpha: 0.13)
                  : FlagshipColors.surfaceLow,
              borderColor: selected
                  ? FlagshipColors.neon
                  : FlagshipColors.borderSubtle(0.08),
              borderRadius: 16,
              child: Row(
                children: [
                  CountryFlagBadge(countryCode: meta.code, width: 32, height: 22),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isFa ? meta.nameFa : meta.nameEn,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                        ),
                        Text(
                          '${meta.code} • $total IP',
                          style: const TextStyle(fontSize: 10.5, color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle_rounded, color: FlagshipColors.neon, size: 18),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 16),

        // Custom IP / CIDR Input & File/URL Import
        SpringBentoCard(
          backgroundColor: FlagshipColors.surfaceMid,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isFa
                    ? 'لیست دلخواه (IPv4/IPv6، CSV یا رنج CIDR)'
                    : 'Custom IPs (IPv4/IPv6), CSV or CIDR ranges',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _customCtrl,
                maxLines: 4,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: const InputDecoration(
                  hintText:
                      '18.184.55.249:443\n162.158.82.0/24\n[2606:4700:1000::1]:443',
                ),
                onChanged: (v) => c.setCustomTargetsText(v),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _importFromFile,
                      icon: const Icon(Icons.upload_file_outlined, size: 18),
                      label: Text(isFa ? 'ورود از فایل' : 'Import File'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        _customCtrl.clear();
                        c.setCustomTargetsText('');
                      },
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(isFa ? 'پاک کردن' : 'Clear'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _urlCtrl,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: isFa ? 'لینک خام (Raw URL) گیت‌هاب...' : 'Custom Raw URL...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: c.isSyncing
                        ? null
                        : () async {
                            if (_urlCtrl.text.trim().isEmpty) return;
                            final n = await c.syncFromCustomUrl(_urlCtrl.text.trim());
                            _customCtrl.text = c.customTargetsText;
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(isFa ? '$n آدرس اضافه شد' : 'Added $n targets')),
                            );
                          },
                    child: Text(isFa ? 'دریافت' : 'Fetch'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // IPv6 scanner presets
        SpringBentoCard(
          backgroundColor: FlagshipColors.surfaceLow,
          borderColor: FlagshipColors.violet.withValues(alpha: 0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.lan_rounded, size: 18, color: FlagshipColors.violet),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isFa ? 'رنج‌های آماده IPv6' : 'IPv6 Range Presets',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isFa
                    ? 'رنج‌های IPv6 کلودفلر را با یک ضربه به لیست دلخواه اضافه کنید.'
                    : 'Add Cloudflare IPv6 blocks with one tap.',
                style: const TextStyle(fontSize: 11, color: Colors.white60),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ProxyDatabase.ipv6Presets.map((range) {
                  return ActionChip(
                    avatar: const Icon(Icons.add_rounded, size: 14, color: FlagshipColors.violet),
                    label: Text(range, style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
                    onPressed: () async {
                      final current = _customCtrl.text.trim();
                      final merged = current.isEmpty ? range : '$current\n$range';
                      _customCtrl.text = merged;
                      await c.setCustomTargetsText(merged);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isFa ? 'رنج IPv6 اضافه شد: $range' : 'Added IPv6 range: $range',
                          ),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
