import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/core/import_export/csv_import_parser.dart';
import 'package:passfin/core/import_export/import_preview_screen.dart';
import 'package:passfin/core/import_export/import_service.dart';
import 'package:passfin/core/import_export/import_validation.dart';
import 'package:passfin/core/operations/operation_result.dart';

class _Importer extends Fake implements ImportService {
  final applying = Completer<OperationResult<ImportReport>>();

  @override
  Future<OperationResult<ImportReport>> applyPlan({
    required String userId,
    required ImportExecutionPlan plan,
    bool importOnlyValid = true,
  }) => applying.future;
}

ImportLineValidation<dynamic> _line(int number, {required bool valid}) =>
    ImportLineValidation<dynamic>(
      lineNumber: number,
      rawValues: const {'login': 'ana', 'password': 'segredo-visivel'},
      errors: valid ? const [] : const ['Local ausente.'],
      warnings: const [],
      deduplicationFingerprint: '$number',
      status: valid ? ImportRowStatus.valid : ImportRowStatus.invalid,
    );

void main() {
  testWidgets('masks passwords and blocks back while importing', (
    tester,
  ) async {
    final importer = _Importer();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getTheme(isDark: false),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ImportPreviewScreen(
                  userId: 'u1',
                  importService: importer,
                  plan: ImportExecutionPlan(
                    fileHash: 'h',
                    fileName: 'a.csv',
                    detectedType: CsvImportType.credentials,
                    totalLines: 2,
                    totalIncomeMinor: 0,
                    totalExpenseMinor: 0,
                    lineResults: [
                      _line(2, valid: false),
                      _line(3, valid: true),
                    ],
                  ),
                ),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.textContaining('password: ••••••••'), findsWidgets);
    expect(find.textContaining('segredo-visivel'), findsNothing);

    await tester.tap(find.textContaining('Importar Válidas'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ImportPreviewScreen), findsOneWidget);

    importer.applying.complete(OperationResult.failed(safeError: 'falhou'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ImportPreviewScreen), findsNothing);
  });
}
