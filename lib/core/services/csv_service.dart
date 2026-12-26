import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/analysis/domain/analysis_snapshot.dart';
import 'package:passfin/features/analysis/viewmodel/analysis_viewmodel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class CsvService {
  String generateCredentialsCsvString(
    List<Credential> credentials,
    String Function(Credential) decrypt,
  ) {
    List<List<dynamic>> rows = [
      [
        'id',
        'location',
        'login',
        'email',
        'phone_number',
        'notes',
        'password',
        'folderId',
      ],
    ];
    for (var cred in credentials) {
      rows.add([
        cred.id ?? '',
        cred.location,
        cred.login,
        cred.email ?? '',
        cred.phoneNumber ?? '',
        cred.notes ?? '',
        decrypt(cred),
        cred.folderId ?? '',
      ]);
    }
    return '\uFEFF${csv.encode(rows)}';
  }

  String generateExpensesCsvString(List<Expense> expenses) {
    List<List<dynamic>> rows = [
      [
        'id',
        'date',
        'amount',
        'categoryId',
        'motivation',
        'location',
        'isIncome',
      ],
    ];
    for (var exp in expenses) {
      rows.add([
        exp.id ?? '',
        exp.date.toIso8601String(),
        exp.amount,
        exp.categoryId ?? '',
        exp.motivation ?? '',
        exp.location ?? '',
        exp.isIncome ?? false,
      ]);
    }
    return '\uFEFF${csv.encode(rows)}';
  }

  String generateCategoriesCsvString(List<ExpenseCategory> categories) {
    List<List<dynamic>> rows = [
      ['id', 'name', 'color', 'icon'],
    ];
    for (var cat in categories) {
      rows.add([cat.id ?? '', cat.name, cat.colorValue, cat.iconCodePoint]);
    }
    return '\uFEFF${csv.encode(rows)}';
  }

  String generateRecurringExpensesCsvString(List<RecurringExpense> expenses) {
    List<List<dynamic>> rows = [
      [
        'id',
        'amount',
        'categoryId',
        'motivation',
        'location',
        'frequency',
        'startDate',
        'endDate',
      ],
    ];
    for (var exp in expenses) {
      rows.add([
        exp.id ?? '',
        exp.amount,
        exp.categoryId ?? '',
        exp.motivation ?? '',
        exp.location ?? '',
        exp.frequency.toString(),
        exp.startDate.toIso8601String(),
        exp.endDate?.toIso8601String() ?? '',
      ]);
    }
    return '\uFEFF${csv.encode(rows)}';
  }

  Future<bool> exportCredentials(
    BuildContext context,
    List<Credential> credentials,
    String Function(Credential) decrypt,
  ) async {
    String csvStr = generateCredentialsCsvString(credentials, decrypt);
    return await _saveCsvFile(context, 'passfin_credentials', csvStr) != false;
  }

  Future<bool?> exportExpenses(
    BuildContext context,
    List<Expense> expenses,
  ) async {
    String csvStr = generateExpensesCsvString(expenses);
    return _saveCsvFile(context, 'passfin_expenses', csvStr);
  }

  Future<File?> pickCsvFile() => _pickCsvFile();

  Future<File?> _pickCsvFile() async {
    final selected = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    final path = selected?.path;
    if (path != null) {
      return File(path);
    }
    return null;
  }

  Future<List<Map<String, dynamic>>?> importCsv() async {
    final file = await _pickCsvFile();
    if (file == null) return null;
    final input = file.openRead();
    final fields = await input
        .transform(utf8.decoder)
        .transform(csv.decoder)
        .toList();
    if (fields.length < 2) return [];
    final headers = fields.first.map((e) => e.toString()).toList();
    List<Map<String, dynamic>> result = [];
    for (var i = 1; i < fields.length; i++) {
      var row = fields[i];
      Map<String, dynamic> mappedRow = {};
      for (var j = 0; j < headers.length; j++) {
        mappedRow[headers[j]] = row[j];
      }
      result.add(mappedRow);
    }
    return result;
  }

  Future<bool?> _saveCsvFile(
    BuildContext context,
    String baseName,
    String data,
  ) async {
    try {
      final fileName =
          '${baseName}_${DateTime.now().toIso8601String().replaceAll(':', '-')}.csv';
      final directory = await getTemporaryDirectory();
      final filePath = '${directory.path}/$fileName';
      final file = File(filePath);
      await file.writeAsBytes(utf8.encode(data));
      if (!context.mounted) return false;
      final params = ShareParams(
        files: [XFile(filePath)],
        text: 'Exportação CSV do PassFin',
        sharePositionOrigin: const Rect.fromLTWH(0, 0, 100, 100),
      );
      final result = await SharePlus.instance.share(params);
      return result.status == ShareResultStatus.dismissed ? null : true;
    } catch (_) {
      if (!context.mounted) return false;
      SnackbarService.showError(
        context,
        'Não foi possível exportar o arquivo CSV. Tente novamente.',
        title: 'Falha na exportação',
      );
      return false;
    }
  }

  Future<bool> exportAnalysisCsv(
    BuildContext context,
    AnalysisViewModel viewModel, {
    AnalysisSnapshot? snapshot,
  }) async {
    final snap = snapshot ?? viewModel.currentSnapshot;
    final csvStr = generateAnalysisCsvContent(snap);
    return await _saveCsvFile(context, 'passfin_analise', csvStr) != false;
  }

  String generateAnalysisCsvContent(AnalysisSnapshot snap) {
    final currencyFormat = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$ ',
    );
    final dateFormat = DateFormat('dd/MM/yyyy');

    final startDateStr = dateFormat.format(snap.query.range.startInclusive);
    final endDateStr = dateFormat.format(
      snap.query.range.endExclusive.subtract(const Duration(milliseconds: 1)),
    );

    List<List<dynamic>> rows = [
      ['RELATÓRIO DE ANÁLISE FINANCEIRA - KEYBUDGET'],
      ['Período', '$startDateStr até $endDateStr'],
      [
        'Data de Geração',
        DateFormat('dd/MM/yyyy HH:mm:ss').format(snap.capturedAt),
      ],
      [
        'Total de Receitas',
        currencyFormat.format(snap.totalIncomes.amountMinor / 100.0),
      ],
      [
        'Total de Despesas',
        currencyFormat.format(snap.totalExpenses.amountMinor / 100.0),
      ],
      [
        'Saldo Líquido',
        currencyFormat.format(snap.balance.amountMinor / 100.0),
      ],
      [
        'Média Mensal de Despesas',
        currencyFormat.format(snap.averageMonthlyExpense.amountMinor / 100.0),
      ],
      [],
      ['SÉRIE MENSAL (TENDÊNCIA)'],
      ['Mês', 'Receitas', 'Despesas', 'Saldo'],
    ];

    for (var point in snap.monthlySeries) {
      rows.add([
        point.label,
        currencyFormat.format(point.incomeAmount.amountMinor / 100.0),
        currencyFormat.format(point.expenseAmount.amountMinor / 100.0),
        currencyFormat.format(point.balanceAmount.amountMinor / 100.0),
      ]);
    }

    rows.add([]);
    rows.add(['DISTRIBUIÇÃO POR CATEGORIA DE DESPESAS']);
    rows.add(['Categoria', 'Quantidade', 'Valor Total', 'Participação (%)']);

    for (var group in snap.categoryDistribution) {
      rows.add([
        group.categoryName,
        group.itemsCount,
        currencyFormat.format(group.totalAmount.amountMinor / 100.0),
        '${group.percentage.toStringAsFixed(1)}%',
      ]);
    }

    return '\uFEFF${csv.encode(rows)}';
  }
}
