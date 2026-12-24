import 'dart:async';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'app/encqder_app.dart';
import 'app/theme_controller.dart';
import 'data/backup_service.dart';
import 'data/history_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final directory = await getApplicationDocumentsDirectory();
  final historyStore = HistoryStore(directory: directory);
  final loadTheme = ThemeController.load().onError((_, _) => ThemeController());
  try {
    await historyStore.initialize();
  } catch (error, stackTrace) {
    debugPrint('History initialization failed: $error\n$stackTrace');
  }

  final themeController = await loadTheme;
  final backupService = BackupService(historyStore: historyStore);
  unawaited(_cleanup(backupService));
  runApp(
    EncQderApp(
      historyStore: historyStore,
      backupService: backupService,
      themeController: themeController,
    ),
  );
}

Future<void> _cleanup(BackupService service) async {
  try {
    await service.clearTemporaryExports(await getTemporaryDirectory());
  } catch (_) {
    debugPrint('Temporary backup cleanup failed.');
  }
}
