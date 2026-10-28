import 'dart:io' show Directory;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/home_screen.dart';
import 'services/budget_repository.dart';
import 'services/budget_repository_interface.dart';
import 'services/http_budget_repository.dart';
import 'services/mobile_budget_init.dart';
import 'services/localization_service.dart';
import 'theme/app_theme.dart';
import 'widgets/web_frame_wrapper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation strictly to portrait mode on mobile devices
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await LocalizationService.instance.init();

  final IBudgetRepository repository;
  if (kIsWeb) {
    // When running in browser on Mac, talk to the local Lyhvar server
    repository = HttpBudgetRepository();
  } else {
    // When running natively (e.g. Android or macOS desktop), resolve directory
    final budgetDir = await MobileBudgetInit.resolveDirectory();
    repository = BudgetRepository(
      budgetDir: budgetDir ?? Directory(''),
      onPickDirectory: MobileBudgetInit.pickDirectoryWithNativePicker,
      onGetDefaultDirectory: MobileBudgetInit.getDefaultDirectory,
      onPersistDirectory: MobileBudgetInit.persistCustomDirectory,
      onEnsurePermission: MobileBudgetInit.ensureStoragePermission,
    );
  }

  runApp(LyhvarApp(repository: repository));
}

class LyhvarApp extends StatelessWidget {
  final IBudgetRepository repository;

  const LyhvarApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'app_name'.tr(),
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          builder: (context, child) => WebFrameWrapper(
            child: child ?? const SizedBox.shrink(),
          ),
          home: HomeScreen(repository: repository),
        );
      },
    );
  }
}
