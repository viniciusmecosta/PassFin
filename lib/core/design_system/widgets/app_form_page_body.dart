import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';

class AppFormPageBody extends StatelessWidget {
  final Widget form;
  final Widget action;

  const AppFormPageBody({super.key, required this.form, required this.action});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final typingInTightSpace =
                  View.of(context).viewInsets.bottom > 0 &&
                  constraints.maxHeight < 280;
              return Column(
                children: [
                  Expanded(child: form),
                  if (!typingInTightSpace) ...[
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(width: double.infinity, child: action),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
