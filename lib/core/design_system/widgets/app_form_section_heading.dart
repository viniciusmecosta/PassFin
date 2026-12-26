import 'package:material_ui/material_ui.dart';

class AppFormSectionHeading extends StatelessWidget {
  final String title;

  const AppFormSectionHeading({super.key, required this.title});

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );
}
