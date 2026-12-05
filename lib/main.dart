import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/home_screen.dart';
import 'services/budget_repository_interface.dart';
import 'services/business_feature_service.dart';
import 'services/currency_rate_service.dart';
import 'services/localization_service.dart';
import 'services/repository_factory.dart';
import 'services/sqlite_budget_repository.dart';
import 'services/theme_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation strictly to portrait mode on mobile devices
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await LocalizationService.instance.init();
  await BusinessFeatureService.init();
  await ThemeService.init();
  await CurrencyRateService.instance.init();

  final repository = await createBudgetRepository();

  runApp(LyhvarApp(repository: repository));
}

class LyhvarApp extends StatefulWidget {
  final IBudgetRepository repository;

  const LyhvarApp({super.key, required this.repository});

  @override
  State<LyhvarApp> createState() => _LyhvarAppState();
}

class _LyhvarAppState extends State<LyhvarApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: () async {
        final repo = widget.repository;
        if (repo is SqliteBudgetRepository) {
          await repo.close();
        }
        return ui.AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        LocalizationService.instance,
        CurrencyRateService.instance,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'app_name'.tr(),
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          home: HomeScreen(repository: widget.repository),
        );
      },
    );
  }
}
