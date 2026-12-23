import 'dart:io';

import 'package:passfin/core/services/drive_service.dart';

typedef DriveCsvExport = ({
  String label,
  String fileName,
  Future<String> Function() content,
});

Future<List<String>> uploadCsvExports({
  required DriveService drive,
  required Directory directory,
  required List<DriveCsvExport> exports,
}) async {
  final failed = <String>[];
  for (final export in exports) {
    final file = File('${directory.path}/${export.fileName}');
    try {
      await file.writeAsString(await export.content());
      final uploaded = await drive.uploadFile(file, (_, _) {}, isBackup: true);
      if (uploaded == null) failed.add(export.label);
    } on DriveAuthorizationCancelled {
      rethrow;
    } catch (_) {
      failed.add(export.label);
    } finally {
      if (await file.exists()) await file.delete();
    }
  }
  return failed;
}
