import 'dart:convert';
import 'package:encqder/app/app_theme.dart';
import 'package:encqder/app/theme_controller.dart';
import 'package:encqder/data/history_store.dart';
import 'package:encqder/domain/qr_models.dart';
import 'package:encqder/features/home/home_screen.dart';
import 'package:encqder/shared/qr/qr_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'test_environment.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestEnvironment env;
  setUp(() async {
    env = await TestEnvironment.create();
  });
  tearDown(() => env.dispose());

  test(
    'large history survives background encoding, selective export and bulk removal',
    () async {
      final store = env.historyStore;
      final items = List.generate(
        600,
        (i) => QrItem(
          id: 'id-$i',
          data: '$i-${'abc' * 100}',
          createdAt: DateTime.utc(2026),
          kind: QrKind.text,
        ),
      );
      await store.mergeItems(items);
      final ids = {'id-0', 'id-20'};
      final subset = HistoryDocumentCodec.decode(
        utf8.decode(env.backupService.encodeBackup(selected: ids)),
      );
      expect(subset.items.map((e) => e.id).toSet(), ids);
      await store.removeItems(ids);
      final reopened = HistoryStore(directory: env.directory);
      addTearDown(reopened.dispose);
      await reopened.initialize();
      expect(reopened.items, hasLength(598));
      expect(reopened.items.any((e) => ids.contains(e.id)), isFalse);
    },
  );
  test('large preview is reusable across isolates', () async {
    final data = 'abc' * 400;
    final image = await QrStyle.prepare(data);
    expect(QrStyle.encode(data), same(image));
    QrStyle.clear();
  });
  test('appearance and scanner preferences survive restart', () async {
    await env.themeController.update(AppOption.startup, 2);
    await env.themeController.update(AppOption.haptics, false);
    await env.themeController.update(AppOption.timeout, 5);
    final loaded = await ThemeController.load(
      preferences: env.asyncPreferences,
    );
    addTearDown(loaded.dispose);
    expect(loaded.number(AppOption.startup), 2);
    expect(loaded.number(AppOption.timeout), 5);
    expect(loaded.enabled(AppOption.haptics), isFalse);
  });
  testWidgets('compact dark UI handles reduced motion and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(340, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(const ColorScheme.dark(), black: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: const TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: HomeScreen(
          historyStore: env.historyStore,
          backupService: env.backupService,
          themeController: env.themeController,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wi-Fi Network'));
    await tester.pumpAndSettle();
    expect(find.text('Network name (SSID)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
