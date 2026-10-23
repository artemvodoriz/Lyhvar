import 'dart:io' show Directory;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/budget_repository.dart';
import 'services/budget_repository_interface.dart';
import 'services/http_budget_repository.dart';
import 'services/mobile_budget_init.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final IBudgetRepository repository;
  if (kIsWeb) {
    // When running in browser on Mac, talk to the local Lyhvar server
    repository = HttpBudgetRepository();
  } else {
    // When running natively (e.g. Android or macOS desktop), resolve directory
    final budgetDir = await MobileBudgetInit.resolveDirectory();
    repository = BudgetRepository(budgetDir: budgetDir ?? Directory(''));
  }

  runApp(LyhvarApp(repository: repository));
}

class LyhvarApp extends StatelessWidget {
  final IBudgetRepository repository;

  const LyhvarApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Калита - Бюджет',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: HomeScreen(repository: repository),
    );
  }
}
