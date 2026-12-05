import 'package:flutter/material.dart';
import '../services/budget_repository_interface.dart';
import 'home_screen.dart';

export '../widgets/business_hub_view.dart';

/// Standalone hub for business accounting, asset depreciation (AfA),
/// tax allowances (Home-Office, mileage), and clean P&L reporting.
///
/// Reuses the unified [HomeScreen] app shell in [AppShellMode.businessHub]
/// to ensure 100% architectural alignment and identical visual presentation.
class BusinessHubScreen extends StatelessWidget {
  final IBudgetRepository repository;
  final String initialMonthId;

  const BusinessHubScreen({
    super.key,
    required this.repository,
    required this.initialMonthId,
  });

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      repository: repository,
      initialShellMode: AppShellMode.businessHub,
      initialMonthId: initialMonthId,
    );
  }
}
