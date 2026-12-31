import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/backup_service.dart';

Future<String?> backupPassword(
  BuildContext context, {
  required bool exporting,
}) {
  var password = '';
  var confirmation = '';
  return showDialog<String>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        scrollable: true,
        title: Text(exporting ? 'Protect backup' : 'Unlock backup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (exporting)
              const Text(
                'Keep the password somewhere safe. It cannot be recovered. Plain JSON exposes all saved content, including Wi-Fi passwords.',
              ),
            TextField(
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: exporting ? 'At least 12 characters' : null,
              ),
              onChanged: (v) => update(() => password = v),
            ),
            if (exporting)
              TextField(
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(labelText: 'Repeat password'),
                onChanged: (v) => update(() => confirmation = v),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          if (exporting && password.isEmpty && confirmation.isEmpty)
            TextButton(
              onPressed: () => Navigator.pop(dialog, ''),
              child: const Text('Export plain JSON'),
            ),
          FilledButton(
            onPressed:
                password.isEmpty ||
                    (exporting &&
                        (password.length < 12 || confirmation != password))
                ? null
                : () => Navigator.pop(dialog, password),
            child: Text(exporting ? 'Encrypt' : 'Unlock'),
          ),
        ],
      ),
    ),
  );
}

Future<void> shareBackup(
  BackupService service,
  String password, {
  Set<String>? selected,
}) async {
  final directory = await getTemporaryDirectory();
  await service.clearTemporaryExports(directory);
  File? file;
  try {
    file = await service.exportToDirectory(
      directory,
      selected: selected,
      password: password.isEmpty ? null : password,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'EncQder history backup',
        subject: 'EncQder backup',
      ),
    );
  } finally {
    if (file != null && await file.exists()) await file.delete();
  }
}
