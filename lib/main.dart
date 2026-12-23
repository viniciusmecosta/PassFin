import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:passfin/app/config/app_config.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/app/utils/app_scroll_behavior.dart';
import 'package:passfin/app/utils/app_system_ui.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/view/auth_gate.dart';
import 'package:passfin/app/view/lock_screen.dart';
import 'package:passfin/core/design_system/widgets/app_confirm_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/services/app_lock_service.dart';
import 'package:passfin/core/services/home_widget_service.dart';
import 'package:passfin/core/services/notification_service.dart';
import 'package:passfin/core/services/pending_write.dart';
import 'package:passfin/core/services/sensitive_export_cache.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/app/view/startup_screen.dart';
import 'package:passfin/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:passfin/features/expenses/view/add_expense_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: AppInitializer()));
}

class AppInitializer extends ConsumerStatefulWidget {
  const AppInitializer({super.key});

  @override
  ConsumerState<AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends ConsumerState<AppInitializer> {
  Future<void>? _initFuture;

  @override
  void initState() {
    super.initState();
    _initFuture = _initServices();
  }

  Future<void> _initServices() async {
    await AppConfig.initialize();
    unawaited(SensitiveExportCache.clearExpired());
    ref.read(authViewModelProvider);
    await HomeWidgetService.initialize();
    await NotificationService.initialize();
  }

  void _retryInitialization() {
    setState(() => _initFuture = _initServices());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _initFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          if (snapshot.hasError) {
            return ErrorScreen(onRetry: _retryInitialization);
          }
          return const MyApp();
        }

        return MaterialApp(
          title: 'PassFin',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.system,
          debugShowCheckedModeBanner: false,
          scrollBehavior: const AppScrollBehavior(),
          builder: AppSystemUi.builder,
          home: const StartupScreen(),
        );
      },
    );
  }
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  Uri? _pendingWidgetUri;
  StreamSubscription<Uri?>? _widgetClickedSubscription;
  bool _isRejectedWriteOpen = false;
  bool _isWaitingForWidgetReady = false;
  bool _isWidgetNavigationScheduled = false;
  DateTime _lastActiveDay = DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    onQueuedWriteRejected = _showRejectedWrite;
    _widgetClickedSubscription = HomeWidget.widgetClicked.listen(
      _launchedFromWidget,
    );
    _checkInitialWidgetLaunch();
  }

  Future<void> _checkInitialWidgetLaunch() async {
    final uri = await HomeWidget.initiallyLaunchedFromHomeWidget();
    if (uri != null && mounted) {
      _launchedFromWidget(uri);
    }
  }

  void _launchedFromWidget(Uri? uri) {
    if (uri?.host == 'addexpense' && _pendingWidgetUri == null) {
      _pendingWidgetUri = uri;
      _processPendingWidgetUri();
    }
  }

  void _processPendingWidgetUri() {
    if (_pendingWidgetUri == null || _isWidgetNavigationScheduled) return;

    final authViewModel = ref.read(authViewModelProvider);
    final appLockService = ref.read(appLockServiceProvider);

    if (authViewModel.currentUser == null || appLockService.isLocked) {
      if (!_isWaitingForWidgetReady) {
        authViewModel.addListener(_processPendingWidgetUri);
        appLockService.addListener(_processPendingWidgetUri);
        _isWaitingForWidgetReady = true;
      }
      return;
    }

    _removeWidgetReadinessListeners();
    _isWidgetNavigationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isWidgetNavigationScheduled = false;
      if (!mounted || _pendingWidgetUri == null) return;
      final currentUser = ref.read(authViewModelProvider).currentUser;
      final isLocked = ref.read(appLockServiceProvider).isLocked;
      if (currentUser == null || isLocked) {
        _processPendingWidgetUri();
        return;
      }

      _pendingWidgetUri = null;
      final navigationContext = navigatorKey.currentContext;
      if (navigationContext != null) {
        NavigationUtils.push<void>(navigationContext, const AddExpenseScreen());
      }
    });
  }

  void _removeWidgetReadinessListeners() {
    if (!_isWaitingForWidgetReady) return;
    ref.read(authViewModelProvider).removeListener(_processPendingWidgetUri);
    ref.read(appLockServiceProvider).removeListener(_processPendingWidgetUri);
    _isWaitingForWidgetReady = false;
  }

  Future<void> _showRejectedWrite() async {
    final navigationContext = navigatorKey.currentContext;
    if (navigationContext == null || _isRejectedWriteOpen) return;
    _isRejectedWriteOpen = true;
    try {
      await showAppNoticeDialog(
        navigationContext,
        title: 'Alteração não sincronizada',
        message: 'Uma alteração feita sem conexão não pôde ser salva e foi desfeita. Confira seus dados e refaça se precisar.',
      );
    } finally {
      _isRejectedWriteOpen = false;
    }
  }

  ThemeMode _resolveThemeMode(String? storedMode) {
    switch (storedMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    onQueuedWriteRejected = null;
    _removeWidgetReadinessListeners();
    _widgetClickedSubscription?.cancel();
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async {
    if (!ref.read(appLockServiceProvider).isLocked) return false;
    await SystemNavigator.pop();
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final appLockService = ref.read(appLockServiceProvider);
    final authViewModel = ref.read(authViewModelProvider);

    if (state == AppLifecycleState.resumed) {
      unawaited(SensitiveExportCache.clearExpired());
      final today = DateUtils.dateOnly(DateTime.now());
      if (today != _lastActiveDay) {
        _lastActiveDay = today;
        ref.read(dashboardViewModelProvider).triggerRefresh();
      }
    }

    if (state == AppLifecycleState.paused &&
        authViewModel.currentUser != null) {
      if (authViewModel.currentUser!.appLocked ?? true) {
        appLockService.lockApp();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final (themeColor, themeMode) = ref.watch(
      authViewModelProvider.select(
        (v) => (v.currentUser?.themeColor, v.currentUser?.effectiveThemeMode),
      ),
    );

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'PassFin',
      themeAnimationStyle: AppAnimations.themeStyle(context),
      theme: AppTheme.getTheme(isDark: false, colorValue: themeColor),
      darkTheme: AppTheme.getTheme(isDark: true, colorValue: themeColor),
      themeMode: _resolveThemeMode(themeMode),
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AppScrollBehavior(),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('pt', 'BR')],
      locale: const Locale('pt', 'BR'),
      home: const AuthGate(),
      builder: (context, navigator) {
        return Consumer(
          builder: (context, ref, _) {
            final isLocked = ref.watch(
              appLockServiceProvider.select((v) => v.isLocked),
            );
            return AppSystemUi.builder(
              context,
              Stack(
                children: [
                  ExcludeSemantics(
                    excluding: isLocked,
                    child: ExcludeFocus(
                      excluding: isLocked,
                      child: AbsorbPointer(
                        absorbing: isLocked,
                        child: TickerMode(
                          enabled: !isLocked,
                          child: navigator ?? const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                  if (isLocked)
                    LockScreen(
                      onSignedOut: () =>
                          navigatorKey.currentState?.pushAndRemoveUntil(
                            PageRouteBuilder<void>(
                              pageBuilder: (_, _, _) => const AuthGate(),
                              transitionDuration: Duration.zero,
                              reverseTransitionDuration: Duration.zero,
                            ),
                            (_) => false,
                          ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class ErrorScreen extends StatelessWidget {
  final VoidCallback onRetry;

  const ErrorScreen({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      builder: AppSystemUi.builder,
      home: Scaffold(
        body: SafeArea(
          child: AppFeedbackPanel(
            title: 'Não foi possível iniciar o PassFin',
            message: 'Confira sua conexão e tente novamente.',
            type: AppFeedbackType.error,
            actionLabel: 'Tentar novamente',
            onAction: onRetry,
          ),
        ),
      ),
    );
  }
}
