import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class SensitiveExportCache {
  static Future<void> clearExpired() async {
    try {
      final directory = await getTemporaryDirectory();
      final threshold = DateTime.now().subtract(const Duration(hours: 1));
      final shared = Directory(p.join(directory.path, 'share_plus'));
      final entries = [
        ...await directory.list().toList(),
        if (await shared.exists())
          ...await shared.list(recursive: true).toList(),
      ];
      for (final entry in entries) {
        if (entry is! File) continue;
        final name = p.basename(entry.path);
        if (name != 'credenciais_backup.csv' &&
            !name.startsWith('passfin_credentials_') &&
            !name.startsWith('keybudget_credentials_') &&
            !name.startsWith('credencial_')) {
          continue;
        }
        if (!const {'.csv', '.pdf', '.png'}.contains(p.extension(name))) {
          continue;
        }
        final stat = await entry.stat();
        if (stat.modified.isBefore(threshold)) {
          await entry.delete();
        }
      }
    } catch (_) {
      return;
    }
  }
}
