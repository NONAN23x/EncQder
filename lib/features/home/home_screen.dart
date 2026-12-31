import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
import '../../app/theme_controller.dart';
import '../../data/backup_service.dart';
import '../../data/history_store.dart';
import '../../domain/qr_models.dart';
import '../../domain/qr_payload_codec.dart';
import '../create/create_screen.dart';
import '../history/history_screen.dart';
import '../scan/scan_result_sheet.dart';
import '../scan/scan_screen.dart';
import '../scan/scanner_boundary.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.historyStore,
    required this.backupService,
    required this.themeController,
  });

  final HistoryStore historyStore;
  final BackupService backupService;
  final ThemeController themeController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _selectedIndex = widget.themeController.number(AppOption.startup);
  late final PageController _pageController = PageController(
    initialPage: _selectedIndex,
  );

  static const _android = MethodChannel('encqder/android');
  String? _sharedText;
  int _pinnedRequest = 0;

  @override
  void initState() {
    super.initState();
    _android.setMethodCallHandler(_receive);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _android.invokeMethod<void>('ready').catchError((Object _) {});
      }
    });
  }

  Future<void> _receive(MethodCall call) async {
    if (!mounted) return;
    if (['scan', 'create', 'pinned', 'text'].contains(call.method)) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
    switch (call.method) {
      case 'scan':
        _selectPage(2);
      case 'create':
        _selectPage(0);
      case 'pinned':
        _pinnedRequest++;
        _selectPage(1);
      case 'text':
        _sharedText = call.arguments as String;
        _selectPage(0);
      case 'image':
      case 'imageError':
        if (_selectedIndex == 2) _selectPage(1);
        String? data;
        if (call.method == 'image') {
          final scanner = MobileScannerBoundary();
          try {
            data = await scanner.analyzeImage(call.arguments as String);
          } catch (_) {
            data = null;
          } finally {
            await scanner.dispose();
          }
        }
        if (!mounted) return;
        if (data == null || data.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not read a QR code. Share an image up to 20 MiB.',
              ),
            ),
          );
          return;
        }
        final payload = QrPayloadCodec.classify(data);
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => ScanResultSheet(
            payload: payload,
            onSave: () async {
              await widget.historyStore.saveItem(
                payload.rawData,
                kind: payload.kind,
                origin: QrOrigin.scanned,
              );
            },
          ),
        );
    }
  }

  void _selectPage(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    final controller = _pageController;
    setState(() => _selectedIndex = index);
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(index);
      return;
    }
    controller.animateToPage(
      index,
      duration: Ui.motion(context, 220),
      curve: Curves.easeInOutCubicEmphasized,
    );
  }

  @override
  void dispose() {
    _android.setMethodCallHandler(null);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        physics: const BouncingScrollPhysics(),
        onPageChanged: (index) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _selectedIndex = index);
        },
        children: [
          CreateScreen(
            sharedText: _sharedText,
            historyStore: widget.historyStore,
          ),
          HistoryScreen(
            pinnedRequest: _pinnedRequest,
            historyStore: widget.historyStore,
            backupService: widget.backupService,
            themeController: widget.themeController,
          ),
          ScanScreen(
            active: _selectedIndex == 2,
            haptics: widget.themeController.enabled(AppOption.haptics),
            idleTimeout: Duration(
              minutes: widget.themeController.number(AppOption.timeout),
            ),
            onIdle: () => _selectPage(1),
            onSave: (data, kind, origin) async {
              await widget.historyStore.saveItem(
                data,
                kind: kind,
                origin: origin,
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(
                  const SnackBar(content: Text('Saved to history.')),
                );
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: Ui.page(context).copyWith(bottom: 8),
          child: Container(
            key: const ValueKey('home-bottom-navigation'),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              borderRadius: BorderRadius.circular(Ui.sheet),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: SizedBox(
              height: 48,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final tabWidth = constraints.maxWidth / 3;
                  return AnimatedBuilder(
                    animation: _pageController,
                    builder: (context, _) {
                      final currentPage = _pageController.hasClients
                          ? (_pageController.page ?? _selectedIndex.toDouble())
                          : _selectedIndex.toDouble();
                      return Stack(
                        children: [
                          Positioned(
                            left: tabWidth * currentPage,
                            top: 0,
                            bottom: 0,
                            width: tabWidth,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _NavigationItem(
                                  icon: Icons.edit_rounded,
                                  label: 'Create',
                                  index: 0,
                                  currentPage: currentPage,
                                  onTap: _selectPage,
                                ),
                              ),
                              Expanded(
                                child: _NavigationItem(
                                  icon: Icons.history_rounded,
                                  label: 'History',
                                  index: 1,
                                  currentPage: currentPage,
                                  onTap: _selectPage,
                                ),
                              ),
                              Expanded(
                                child: _NavigationItem(
                                  icon: Icons.qr_code_scanner_rounded,
                                  label: 'Scan',
                                  index: 2,
                                  currentPage: currentPage,
                                  onTap: _selectPage,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.icon,
    required this.label,
    required this.index,
    required this.currentPage,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int index;
  final double currentPage;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final caption = Localizations.localeOf(context).languageCode == 'hi'
        ? const ['बनाएँ', 'इतिहास', 'स्कैन'][index]
        : label;
    final selectedAmount = (1 - (currentPage - index).abs()).clamp(0.0, 1.0);
    final colors = Theme.of(context).colorScheme;
    final color = Color.lerp(
      colors.onSurfaceVariant,
      colors.primary,
      selectedAmount,
    );

    return Semantics(
      button: true,
      selected: selectedAmount > 0.5,
      label: caption,
      child: InkWell(
        key: ValueKey('nav-${label.toLowerCase()}'),
        customBorder: const StadiumBorder(),
        onTap: () => onTap(index),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: MediaQuery.textScalerOf(context).scale(14) > 18
              ? ExcludeSemantics(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: color, size: 20),
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              caption,
                              style: TextStyle(
                                color: color,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: color),
                    Flexible(
                      child: ClipRect(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: selectedAmount,
                          child: ExcludeSemantics(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    caption,
                                    maxLines: 1,
                                    overflow: TextOverflow.fade,
                                    softWrap: false,
                                    style: TextStyle(
                                      color: color?.withValues(
                                        alpha: selectedAmount,
                                      ),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
