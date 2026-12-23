import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/app/widgets/stored_image.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/user/view/user_screen.dart';

class DashboardHeader extends ConsumerWidget implements PreferredSizeWidget {
  const DashboardHeader({
    super.key,
    this.backgroundColor,
    this.foregroundColor,
    this.collapsed = false,
  });

  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool collapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final (name, avatarPath) = ref.watch(
      authViewModelProvider.select(
        (v) => (v.currentUser?.name, v.currentUser?.avatarPath),
      ),
    );

    final hour = DateTime.now().hour;
    final String greeting;
    if (hour >= 5 && hour < 12) {
      greeting = 'Bom dia,';
    } else if (hour >= 12 && hour < 18) {
      greeting = 'Boa tarde,';
    } else {
      greeting = 'Boa noite,';
    }

    final userName = name?.trim().isNotEmpty == true ? name!.trim() : 'Usuário';

    return AppBar(
      systemOverlayStyle:
          (foregroundColor == Colors.white ||
                      (foregroundColor == null &&
                          theme.brightness == Brightness.dark)
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: backgroundColor ?? Colors.transparent,
      toolbarHeight: 60,
      title: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                label: collapsed ? 'Painel' : '$greeting $userName',
                child: ExcludeSemantics(
                  child: collapsed
                      ? Text(
                          'Painel',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: foregroundColor,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$greeting ',
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color:
                                      foregroundColor ??
                                      theme.colorScheme.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                              ),
                              TextSpan(
                                text: userName.split(RegExp(r'\s+')).first,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color:
                                      foregroundColor ??
                                      theme.colorScheme.onSurface,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Semantics(
              button: true,
              label: 'Abrir perfil',
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                onTap: () {
                  final navigation = ref.read(navigationViewModelProvider);
                  if (navigation.availableDestinations.contains(
                    AppDestination.profile,
                  )) {
                    navigation.navigateTo(AppDestination.profile);
                  } else {
                    NavigationUtils.push<void>(context, const UserScreen());
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(6.0),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor:
                        (foregroundColor ?? theme.colorScheme.primary)
                            .withAlpha(25),
                    child: ClipOval(
                      child: StoredImage(
                        source: avatarPath,
                        size: 36,
                        fallback: Icon(
                          Icons.person,
                          color: foregroundColor ?? theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(60.0);
}
