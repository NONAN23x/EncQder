import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:encqder/data/backup_service.dart';
import 'package:encqder/data/history_store.dart';
import 'package:encqder/domain/qr_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late HistoryStore store;
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('enc-protect-');
    store = HistoryStore(directory: dir);
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test(
    'encrypt, reopen and disable protection with pin and whitespace intact',
    () async {
      const data = '  exact text  ';
      final item = await store.saveItem(data, kind: QrKind.text);
      await store.changeItem(item.id, pinned: true);
      await store.setEncryption(true);
      await store.updateLabel(item.id, 'Edited');
      for (final file in dir.listSync().whereType<File>()) {
        expect(
          String.fromCharCodes(await file.readAsBytes()),
          isNot(contains(data)),
        );
      }
      final reopened = HistoryStore(directory: dir);
      await reopened.initialize();
      expect(reopened.encrypted, isTrue);
      expect(reopened.items.single.pinned, isTrue);
      expect(reopened.items.single.data, data);
      await reopened.setEncryption(false);
      final plain = HistoryStore(directory: dir);
      await plain.initialize();
      expect(plain.encrypted, isFalse);
      expect(plain.items.single.data, data);
    },
  );

  test('protected export restores on a different installation', () async {
    const password = 'sample password only';
    await store.saveItem('portable payload', kind: QrKind.text);
    final file = await BackupService(
      historyStore: store,
    ).exportToDirectory(dir, password: password);
    final target = HistoryStore(directory: Directory('${dir.path}/new'));
    final service = BackupService(historyStore: target);
    await expectLater(
      service.importFile(file),
      throwsA(isA<BackupPasswordRequired>()),
    );
    await expectLater(
      service.importFile(file, password: 'wrong'),
      throwsFormatException,
    );
    expect(target.items, isEmpty);
    expect((await service.importFile(file, password: password)).added, 1);
    expect(target.items.single.data, 'portable payload');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('overflowing history cannot generate an unrestorable file', () async {
    await store.mergeItems(
      List.generate(
        10001,
        (i) => QrItem(
          id: '$i',
          data: 'item$i',
          kind: QrKind.text,
          createdAt: DateTime.utc(2026),
        ),
      ),
    );
    final timer = Stopwatch()..start();
    final reopened = HistoryStore(directory: dir);
    await reopened.initialize();
    final read = timer.elapsedMilliseconds;
    timer.reset();
    await reopened.updateLabel('9999', 'Sample');
    debugPrint(
      '10001 entries, reopen ${read}ms, edit ${timer.elapsedMilliseconds}ms',
    );
    await expectLater(
      BackupService(historyStore: store).exportToDirectory(dir),
      throwsA(isA<BackupLimitException>()),
    );
    expect(dir.listSync().where((e) => e.path.endsWith('.tmp')), isEmpty);
  });
}
