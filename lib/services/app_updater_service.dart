import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../widgets/flagship_widgets.dart';

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String tagName;
  final String releaseName;
  final String releaseNotes;
  final String htmlUrl;
  final String preferredApkUrl;
  final String apkName;
  final int apkSizeBytes;
  final bool hasUpdate;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.tagName,
    required this.releaseName,
    required this.releaseNotes,
    required this.htmlUrl,
    required this.preferredApkUrl,
    required this.apkName,
    required this.apkSizeBytes,
    required this.hasUpdate,
  });

  String get formattedSize {
    if (apkSizeBytes <= 0) return '';
    final mb = apkSizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

class AppUpdaterService {
  static const String currentAppVersion = '2.0.0';
  static const String repoOwner = 'miladjahani';
  static const String repoName = 'Scanner';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';
  static const String releasesPageUrl =
      'https://github.com/$repoOwner/$repoName/releases';

  Future<AppUpdateInfo> checkLatestRelease() async {
    final resp = await http
        .get(
          Uri.parse(latestReleaseApi),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'miliscanner/$currentAppVersion',
          },
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode != 200) {
      throw Exception('GitHub API HTTP ${resp.statusCode}');
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final tagName = (data['tag_name'] ?? '').toString().trim();
    final latestVersion = _stripLeadingV(tagName);
    final releaseName = (data['name'] ?? tagName).toString().trim();
    final releaseNotes = (data['body'] ?? '').toString().trim();
    final htmlUrl = (data['html_url'] ?? releasesPageUrl).toString().trim();

    final assets = (data['assets'] as List?) ?? const [];
    String preferredUrl = htmlUrl;
    String apkName = '';
    int apkSize = 0;

    Map<String, dynamic>? arm64Asset;
    Map<String, dynamic>? universalAsset;
    Map<String, dynamic>? anyApkAsset;

    for (final raw in assets) {
      if (raw is! Map<String, dynamic>) continue;
      final name = (raw['name'] ?? '').toString().toLowerCase();
      if (!name.endsWith('.apk')) continue;
      anyApkAsset ??= raw;
      if (name.contains('arm64')) {
        arm64Asset = raw;
      } else if (name.contains('release.apk') && !name.contains('armeabi') && !name.contains('x86')) {
        universalAsset = raw;
      }
    }

    final chosen = arm64Asset ?? universalAsset ?? anyApkAsset;
    if (chosen != null) {
      preferredUrl = (chosen['browser_download_url'] ?? htmlUrl).toString();
      apkName = (chosen['name'] ?? '').toString();
      apkSize = (chosen['size'] as num?)?.toInt() ?? 0;
    }

    final hasUpdate = compareSemVer(latestVersion, currentAppVersion) > 0;

    return AppUpdateInfo(
      currentVersion: currentAppVersion,
      latestVersion: latestVersion.isEmpty ? currentAppVersion : latestVersion,
      tagName: tagName.isEmpty ? 'v$currentAppVersion' : tagName,
      releaseName: releaseName.isEmpty ? 'miliscanner $tagName' : releaseName,
      releaseNotes: releaseNotes,
      htmlUrl: htmlUrl,
      preferredApkUrl: preferredUrl,
      apkName: apkName,
      apkSizeBytes: apkSize,
      hasUpdate: hasUpdate,
    );
  }

  static String _stripLeadingV(String version) {
    final v = version.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      return v.substring(1).split('+').first;
    }
    return v.split('+').first;
  }

  /// Returns >0 if [a] > [b], 0 if equal, <0 if [a] < [b].
  static int compareSemVer(String a, String b) {
    final pa = _stripLeadingV(a).split('.');
    final pb = _stripLeadingV(b).split('.');
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final na = i < pa.length ? int.tryParse(pa[i].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0 : 0;
      final nb = i < pb.length ? int.tryParse(pb[i].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0 : 0;
      if (na != nb) return na.compareTo(nb);
    }
    return 0;
  }

  static Future<void> openDownload(AppUpdateInfo info) async {
    final url = info.preferredApkUrl.isNotEmpty ? info.preferredApkUrl : info.htmlUrl;
    await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  }

  static Future<void> showUpdateSheet(
    BuildContext context,
    AppUpdateInfo info,
    bool isFa,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: FlagshipColors.surfaceLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: FlagshipColors.neon.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: FlagshipColors.neon.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Icon(
                        Icons.system_update_rounded,
                        color: FlagshipColors.neon,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info.hasUpdate
                                ? (isFa ? 'نسخه جدید آماده نصب است!' : 'New update available!')
                                : (isFa ? 'برنامه به‌روز است' : 'App is up to date'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'v${info.currentVersion}  →  v${info.latestVersion}'
                            '${info.formattedSize.isNotEmpty ? "  •  ${info.formattedSize}" : ""}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: FlagshipColors.neon,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 200),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: FlagshipColors.surfaceMid,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: FlagshipColors.borderSubtle(0.08)),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      info.releaseNotes.isEmpty
                          ? (isFa
                              ? 'بهبود سرعت اسکن، منابع جدید و پایداری بیشتر.'
                              : 'Performance improvements, updated sources, and stability fixes.')
                          : info.releaseNotes,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          launchUrl(
                            Uri.parse(info.htmlUrl),
                            mode: LaunchMode.externalApplication,
                          );
                        },
                        icon: const Icon(Icons.open_in_new_rounded, size: 17),
                        label: Text(isFa ? 'صفحه گیت‌هاب' : 'GitHub Page'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: FlagshipColors.neon,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          openDownload(info);
                        },
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(
                          isFa ? 'دانلود مستقیم APK' : 'Download APK',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
