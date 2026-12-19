import 'package:flutter/material.dart';
import 'screens/countries_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';
import 'screens/manual_scan_screen.dart';
import 'screens/results_screen.dart';
import 'screens/settings_screen.dart';
import 'services/app_updater_service.dart';
import 'state/scanner_controller.dart';
import 'widgets/flagship_widgets.dart';
import 'widgets/mili_logo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MiliScannerApp());
}

class MiliScannerApp extends StatefulWidget {
  const MiliScannerApp({super.key});

  @override
  State<MiliScannerApp> createState() => _MiliScannerAppState();
}

class _MiliScannerAppState extends State<MiliScannerApp> {
  final ScannerController _controller = ScannerController();
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openHistorySheet(BuildContext context) {
    final isFa = _controller.isFa;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: FlagshipColors.bgVoid,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        return FractionallySizedBox(
          heightFactor: 0.82,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 12, 4),
                child: Row(
                  children: [
                    const Icon(Icons.history_rounded, color: FlagshipColors.neon),
                    const SizedBox(width: 8),
                    Text(
                      isFa ? 'تاریخچه اسکن‌ها' : 'Scan History',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: HistoryScreen(
                  controller: _controller,
                  onOpenResults: () {
                    Navigator.pop(sheetCtx);
                    setState(() => _tabIndex = 3);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final isFa = _controller.isFa;
        final scheme = ColorScheme.fromSeed(
          seedColor: FlagshipColors.neon,
          brightness: Brightness.dark,
          surface: FlagshipColors.surfaceLow,
        );

        return MaterialApp(
          title: 'miliscanner',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: scheme,
            scaffoldBackgroundColor: FlagshipColors.bgVoid,
            cardTheme: CardThemeData(
              color: FlagshipColors.surfaceMid,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: FlagshipColors.borderSubtle(0.07)),
              ),
            ),
            snackBarTheme: SnackBarThemeData(
              behavior: SnackBarBehavior.floating,
              backgroundColor: FlagshipColors.surfaceHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: FlagshipColors.surfaceHigh,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: FlagshipColors.borderSubtle(0.12)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: FlagshipColors.borderSubtle(0.10)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: FlagshipColors.neon, width: 1.4),
              ),
            ),
          ),
          builder: (context, child) {
            return Directionality(
              textDirection: isFa ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: Builder(
            builder: (homeCtx) => Scaffold(
              appBar: AppBar(
                backgroundColor: FlagshipColors.bgVoid,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                titleSpacing: 14,
                title: Row(
                  children: [
                    const MiliLogo(size: 34),
                    const SizedBox(width: 9),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'miliscanner',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: FlagshipColors.neon.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: FlagshipColors.neon.withValues(alpha: 0.35),
                                ),
                              ),
                              child: const Text(
                                'v${AppUpdaterService.currentAppVersion}',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: FlagshipColors.neon,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          _controller.activeEngineLabel.isEmpty
                              ? 'Go + Dart Core'
                              : _controller.activeEngineLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: _controller.engineInfo.goAvailable
                                ? FlagshipColors.neon
                                : FlagshipColors.amber,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                actions: [
                  if (_controller.hasAvailableUpdate && _controller.updateInfo != null)
                    IconButton(
                      tooltip: isFa ? 'نسخه جدید موجود است' : 'Update available',
                      onPressed: () => AppUpdaterService.showUpdateSheet(
                        homeCtx,
                        _controller.updateInfo!,
                        isFa,
                      ),
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(
                            Icons.system_update_rounded,
                            color: FlagshipColors.neon,
                            size: 22,
                          ),
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: FlagshipColors.rose,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  IconButton(
                    tooltip: isFa ? 'تاریخچه اسکن‌ها' : 'Scan History',
                    onPressed: () => _openHistorySheet(homeCtx),
                    icon: const Icon(Icons.history_rounded, size: 22),
                  ),
                  TextButton(
                    onPressed: _controller.toggleLocale,
                    child: Text(
                      isFa ? 'EN' : 'فارسی',
                      style: const TextStyle(
                        color: FlagshipColors.neon,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              body: IndexedStack(
                index: _tabIndex,
                children: [
                  DashboardScreen(
                    controller: _controller,
                    onOpenResults: () => setState(() => _tabIndex = 3),
                    onOpenManualScan: () => setState(() => _tabIndex = 1),
                    onOpenSources: () => setState(() => _tabIndex = 2),
                  ),
                  ManualScanScreen(
                    controller: _controller,
                    onOpenResults: () => setState(() => _tabIndex = 3),
                  ),
                  CountriesScreen(controller: _controller),
                  ResultsScreen(controller: _controller),
                  SettingsScreen(controller: _controller),
                ],
              ),
              bottomNavigationBar: NavigationBar(
                backgroundColor: FlagshipColors.surfaceLow,
                surfaceTintColor: Colors.transparent,
                indicatorColor: FlagshipColors.neon.withValues(alpha: 0.16),
                selectedIndex: _tabIndex,
                onDestinationSelected: (i) => setState(() => _tabIndex = i),
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.radar_outlined),
                    selectedIcon: const Icon(Icons.radar, color: FlagshipColors.neon),
                    label: isFa ? 'اسکنر' : 'Scanner',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.biotech_outlined),
                    selectedIcon: const Icon(Icons.biotech, color: FlagshipColors.cyan),
                    label: isFa ? 'آی‌پی تمیز' : 'Clean IP',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.public_outlined),
                    selectedIcon: const Icon(Icons.public, color: FlagshipColors.neon),
                    label: isFa ? 'منابع' : 'Sources',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.bolt_outlined),
                    selectedIcon: const Icon(Icons.bolt, color: FlagshipColors.neon),
                    label: isFa ? 'نتایج' : 'Results',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.tune_outlined),
                    selectedIcon: const Icon(Icons.tune, color: FlagshipColors.neon),
                    label: isFa ? 'تنظیمات' : 'Settings',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
