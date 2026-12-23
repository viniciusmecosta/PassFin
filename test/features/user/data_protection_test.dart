import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/import_export/backup_manifest.dart';
import 'package:passfin/core/import_export/import_plan.dart';
import 'package:passfin/core/import_export/restore_service.dart';
import 'package:passfin/core/operations/operation_result.dart';
import 'package:passfin/core/services/drive_service.dart';
import 'package:passfin/features/user/application/drive_csv_export_service.dart';
import 'package:passfin/features/user/widgets/backup/restore_backup_tab.dart';
import 'package:passfin/features/user/widgets/drive_csv_export_sheet.dart';

class _Drive extends Fake implements DriveService {
  final uploaded = <String>[];

  @override
  Future<drive.File?> uploadFile(
    File file,
    void Function(int, int) onProgress, {
    String? serverClientId,
    bool isBackup = false,
    bool allowInteractive = true,
  }) async {
    uploaded.add(await file.readAsString());
    return uploaded.length == 1 ? drive.File() : null;
  }
}

class _Restore extends Fake implements RestoreService {
  final execution = Completer<OperationResult<RestoreSummary>>();

  @override
  Future<OperationResult<ImportPlan>> previewRestore({
    required Uint8List backupBytes,
    required String password,
    String? legacyKey,
  }) async => OperationResult.completed(
    data: ImportPlan(
      backupId: 'b',
      originUid: 'u1',
      targetUid: 'u1',
      manifest: _FakeManifest(),
      items: [],
      attachments: [],
    ),
  );

  @override
  Future<OperationResult<RestoreSummary>> executeRestore({
    required ImportPlan plan,
    required Uint8List backupBytes,
    bool legacyPasswordsReviewed = false,
    required String password,
    void Function(String status, double progress)? onProgress,
  }) => execution.future;
}

class _FakeManifest extends Fake implements BackupManifest {}

void main() {
  test('CSV upload deletes temp files and names what failed', () async {
    final directory = await Directory.systemTemp.createTemp('csv_export');
    addTearDown(() => directory.delete(recursive: true));
    final service = _Drive();

    final failed = await uploadCsvExports(
      drive: service,
      directory: directory,
      exports: [
        (label: 'Despesas', fileName: 'a.csv', content: () async => 'a'),
        (label: 'Credenciais', fileName: 'b.csv', content: () async => 'b'),
        (
          label: 'Categorias',
          fileName: 'c.csv',
          content: () async => throw StateError('x'),
        ),
      ],
    );

    expect(failed, ['Credenciais', 'Categorias']);
    expect(service.uploaded, ['a', 'b']);
    expect(directory.listSync(), isEmpty);
  });

  testWidgets('credentials start unchecked and warn when selected', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: DriveCsvExportSheet())),
      ),
    );
    final tile = find.widgetWithText(CheckboxListTile, 'Credenciais');
    expect(tester.widget<CheckboxListTile>(tile).value, isFalse);
    expect(find.textContaining('texto legível'), findsNothing);

    await tester.tap(tile);
    await tester.pump();
    expect(find.textContaining('texto legível'), findsOneWidget);
  });

  testWidgets('back is blocked while a restore is running', (tester) async {
    final service = _Restore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [restoreServiceProvider.overrideWithValue(() => service)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    body: RestoreBackupTab(
                      bytes: Uint8List(1),
                      fileName: 'copia.kbudget',
                      onFileSelected: (_, _) {},
                    ),
                  ),
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Analisar Arquivo (Prévia Segura)'));
    await tester.pump();
    expect(
      find.text('Informe a senha de proteção do arquivo de backup.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextFormField), 'segredo1');
    await tester.tap(find.text('Analisar Arquivo (Prévia Segura)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Confirmar e Restaurar Dados'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar e Restaurar Dados'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restaurar Agora'));
    await tester.pump(const Duration(seconds: 1));

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RestoreBackupTab), findsOneWidget);

    service.execution.complete(OperationResult.failed(safeError: 'falhou'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(RestoreBackupTab), findsNothing);
  });
}
