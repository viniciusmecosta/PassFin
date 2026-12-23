import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/features/analysis/viewmodel/analysis_viewmodel.dart';
import 'package:passfin/features/analysis/widgets/category_analysis_section_widget.dart';
import 'package:passfin/features/analysis/widgets/monthly_trend_section_widget.dart';

class AnalysisReportWidget extends ConsumerWidget {
  final AnalysisViewModel analysisViewModel;

  const AnalysisReportWidget({super.key, required this.analysisViewModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      child: Container(
        color: Colors.white,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Relatório de Análise',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                MonthlyTrendSectionWidget(),
                const SizedBox(height: 16),
                CategoryAnalysisSectionWidget(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
