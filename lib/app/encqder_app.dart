import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../data/backup_service.dart';
import '../data/history_store.dart';
import '../features/home/home_screen.dart';
import 'app_theme.dart';
import 'theme_controller.dart';

class EncQderApp extends StatelessWidget {
  const EncQderApp({
    super.key,
    required this.historyStore,
    required this.backupService,
    required this.themeController,
  });

  final HistoryStore historyStore;
  final BackupService backupService;
  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        return DynamicColorBuilder(
          builder: (lightDynamic, darkDynamic) {
            final lightScheme =
                (themeController.enabled(AppOption.dynamicColor)
                    ? lightDynamic?.harmonized()
                    : null) ??
                ColorScheme.fromSeed(
                  seedColor: Colors.black,
                  brightness: Brightness.light,
                );
            final darkScheme =
                (themeController.enabled(AppOption.dynamicColor)
                    ? darkDynamic?.harmonized()
                    : null) ??
                ColorScheme.fromSeed(
                  seedColor: Colors.white,
                  brightness: Brightness.dark,
                );
            return MaterialApp(
              title: 'EncQder',
              supportedLocales: const [Locale('en'), Locale('hi')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              debugShowCheckedModeBanner: false,
              themeMode: themeController.themeMode,
              theme: AppTheme.build(lightScheme),
              darkTheme: AppTheme.build(
                darkScheme,
                black: themeController.enabled(AppOption.black),
              ),
              builder: (context, child) {
                final media = MediaQuery.of(context);
                return MediaQuery(
                  data: media.copyWith(
                    disableAnimations:
                        media.disableAnimations ||
                        themeController.enabled(AppOption.reduceMotion),
                  ),
                  child: child!,
                );
              },
              home: HomeScreen(
                historyStore: historyStore,
                backupService: backupService,
                themeController: themeController,
              ),
            );
          },
        );
      },
    );
  }
}
