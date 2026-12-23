import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/widgets/stored_image.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/core/utils/formatters.dart';

class ProfileHeader extends StatelessWidget {
  final User? user;

  const ProfileHeader({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Row(
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: theme.colorScheme.primaryContainer,
          child: ClipOval(
            child: StoredImage(
              source: user?.avatarPath,
              size: 72,
              fallback: Icon(
                Icons.person,
                size: 36,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user?.name ?? 'Usuário',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(user?.email ?? '', style: muted),
              if (formatPhone(user?.phoneNumber ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    formatPhone(user?.phoneNumber ?? ''),
                    style: muted,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
