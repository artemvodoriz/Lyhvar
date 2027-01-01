part of 'account_dialogs.dart';

Future<void> showConfirmArchiveAccountDialog({
required BuildContext context,
required IBudgetRepository repository,
required AccountModel account,
required List<AccountModel> accounts,
required Future<void> Function() onReload,
}) async {
  final confirmed = await ConfirmDeleteDialog.show(
    context,
    title: 'archive_account_confirm'.tr(),
    confirmLabel: 'archive_account'.tr(),
    confirmColor: const Color(0xFFF59E0B),
  );

  if (confirmed == true && context.mounted) {
    final updatedAccounts = accounts.map((a) {
      if (a.name == account.name) {
        return a.copyWith(isArchived: true);
      }
      return a;
    }).toList();

    await repository.saveAccounts(updatedAccounts);
    await onReload();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFF59E0B),
          content: Text('account_archived'.tr(params: {'name': account.name})),
        ),
      );
    }
  }
}


Future<void> showConfirmUnarchiveAccountDialog({
required BuildContext context,
required IBudgetRepository repository,
required AccountModel account,
required List<AccountModel> accounts,
required Future<void> Function() onReload,
StateSetter? dialogSetState,
}) async {
  final confirmed = await ConfirmDeleteDialog.show(
    context,
    title: 'unarchive_account_confirm'.tr(),
    confirmLabel: 'unarchive_account'.tr(),
    confirmColor: const Color(0xFF38BDF8),
  );

  if (confirmed == true && context.mounted) {
    final updatedAccounts = accounts.map((a) {
      if (a.name == account.name) {
        return a.copyWith(isArchived: false);
      }
      return a;
    }).toList();

    await repository.saveAccounts(updatedAccounts);
    await onReload();
    if (dialogSetState != null) {
      dialogSetState(() {});
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF38BDF8),
          content: Text('account_unarchived'.tr(params: {'name': account.name})),
        ),
      );
    }
  }
}

Future<void> showConfirmDeleteAccountDialog({
  required BuildContext context,
  required IBudgetRepository repository,
  required AccountModel account,
  required List<AccountModel> accounts,
  required Future<void> Function() onReload,
  required Color Function(AccountModel) getAccountColor,
  required String Function(AccountModel) getAccountIconId,
  ValueChanged<String>? onViewAccountFeed,
  StateSetter? setOuterDialogState,
}) async {
  final accColor = getAccountColor(account);
  final accIconId = getAccountIconId(account);

  AccountUsageAudit? audit;
  bool isLoadingAudit = true;
  AccountDeleteMode selectedMode = AccountDeleteMode.safeDecouple;
  String? selectedTargetAccount;
  bool isDeleting = false;

  // Filter compatible accounts for migration (same currency, non-archived, matching credit type)
  final compatibleAccounts = accounts.where((a) =>
      a.name != account.name &&
      a.currency == account.currency &&
      !a.isArchived &&
      a.isCredit == account.isCredit).toList();
  if (compatibleAccounts.isNotEmpty) {
    selectedTargetAccount = compatibleAccounts.first.name;
  }

  await showDialog<void>(
    context: context,
    barrierDismissible: !isDeleting,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          // Trigger audit fetch on first build
          if (isLoadingAudit && audit == null) {
            repository.auditAccountUsage(account.name).then((res) {
              if (dialogCtx.mounted) {
                setDialogState(() {
                  audit = res;
                  isLoadingAudit = false;
                  if (res.isEmpty) {
                    selectedMode = AccountDeleteMode.cleanOnly;
                  }
                });
              }
            }).catchError((_) {
              if (dialogCtx.mounted) {
                setDialogState(() {
                  isLoadingAudit = false;
                  audit = AccountUsageAudit(
                    accountName: account.name,
                    transactionCount: 0,
                    transferCount: 0,
                    monthsCount: 0,
                    affectedMonths: [],
                  );
                  selectedMode = AccountDeleteMode.cleanOnly;
                });
              }
            });
          }

          return Dialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFF334155), width: 1),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header: Account Icon & Title
                    Center(
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: accColor.withValues(alpha: 0.18),
                        child: AppIcon(
                          iconId: accIconId,
                          size: 26,
                          color: accColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: Text(
                        'delete_account_audit_title'.tr(params: {'name': account.name}),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Content State: Loading vs Audit Results
                    if (isLoadingAudit)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 32,
                              height: 32,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Color(0xFF818CF8),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'delete_account_audit_loading'.tr(),
                              style: const TextStyle(fontSize: 13, color: Colors.white60),
                            ),
                          ],
                        ),
                      )
                    else if (audit != null) ...[
                      // Audit Summary Banner
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: audit!.isEmpty ? const Color(0xFF10B981).withValues(alpha: 0.4) : const Color(0xFF334155),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              audit!.isEmpty ? Icons.check_circle_outline : Icons.analytics_outlined,
                              size: 20,
                              color: audit!.isEmpty ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                audit!.isEmpty
                                    ? 'delete_account_clean_desc'.tr()
                                    : 'delete_account_audit_stats'.tr(params: {
                                        'tx': '${audit!.transactionCount}',
                                        'tr': '${audit!.transferCount}',
                                        'months': '${audit!.monthsCount}',
                                      }),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: audit!.isEmpty ? const Color(0xFF10B981) : Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // If records exist, display the 3 action strategies
                      if (!audit!.isEmpty) ...[
                        // Strategy 1: Migrate
                        _buildDeleteModeCard(
                          mode: AccountDeleteMode.migrate,
                          currentMode: selectedMode,
                          title: 'delete_account_migrate_title'.tr(),
                          description: 'delete_account_migrate_desc'.tr(),
                          accentColor: const Color(0xFF818CF8),
                          onTap: isDeleting ? null : () => setDialogState(() => selectedMode = AccountDeleteMode.migrate),
                          child: selectedMode == AccountDeleteMode.migrate
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: compatibleAccounts.isEmpty
                                      ? Text(
                                          'delete_account_no_compatible'.tr(),
                                          style: const TextStyle(fontSize: 12, color: Color(0xFFEF4444)),
                                        )
                                      : DropdownButtonFormField<String>(
                                          initialValue: selectedTargetAccount,
                                          dropdownColor: const Color(0xFF1E293B),
                                          decoration: InputDecoration(
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: const BorderSide(color: Color(0xFF334155)),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: const BorderSide(color: Color(0xFF818CF8)),
                                            ),
                                          ),
                                          style: const TextStyle(fontSize: 13, color: Colors.white),
                                          items: compatibleAccounts.map((acc) {
                                            return DropdownMenuItem<String>(
                                              value: acc.name,
                                              child: Text(acc.name),
                                            );
                                          }).toList(),
                                          onChanged: isDeleting
                                              ? null
                                              : (val) {
                                                  if (val != null) {
                                                    setDialogState(() => selectedTargetAccount = val);
                                                  }
                                                },
                                        ),
                                )
                              : null,
                        ),
                        const SizedBox(height: 8),

                        // Strategy 2: Safe Decouple (Recommended)
                        _buildDeleteModeCard(
                          mode: AccountDeleteMode.safeDecouple,
                          currentMode: selectedMode,
                          title: 'delete_account_decouple_title'.tr(),
                          description: 'delete_account_decouple_desc'.tr(),
                          accentColor: const Color(0xFFF59E0B),
                          onTap: isDeleting ? null : () => setDialogState(() => selectedMode = AccountDeleteMode.safeDecouple),
                        ),
                        const SizedBox(height: 8),

                        // Strategy 3: Hard Purge
                        _buildDeleteModeCard(
                          mode: AccountDeleteMode.hardPurge,
                          currentMode: selectedMode,
                          title: 'delete_account_purge_title'.tr(),
                          description: 'delete_account_purge_desc'.tr(),
                          accentColor: const Color(0xFFEF4444),
                          onTap: isDeleting ? null : () => setDialogState(() => selectedMode = AccountDeleteMode.hardPurge),
                        ),
                        const SizedBox(height: 10),

                        // Feed View Link (if callback available)
                        if (onViewAccountFeed != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              icon: const Icon(Icons.search, size: 16, color: Color(0xFF818CF8)),
                              label: Text(
                                'delete_account_view_records'.tr(),
                                style: const TextStyle(fontSize: 12, color: Color(0xFF818CF8)),
                              ),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                Navigator.of(dialogCtx).pop();
                                if (setOuterDialogState != null && Navigator.of(context).canPop()) {
                                  Navigator.of(context).pop();
                                }
                                onViewAccountFeed.call(account.name);
                              },
                            ),
                          ),
                      ],
                    ],
                    const SizedBox(height: 20),

                    // Symmetrical Bottom Actions
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: const BorderSide(color: Color(0xFF475569)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: isDeleting ? null : () => Navigator.of(dialogCtx).pop(),
                            child: Text(
                              'delete_account_keep_archived'.tr(),
                              style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: selectedMode == AccountDeleteMode.hardPurge
                                  ? const Color(0xFFEF4444)
                                  : (selectedMode == AccountDeleteMode.safeDecouple
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF818CF8)),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: (isDeleting || (selectedMode == AccountDeleteMode.migrate && compatibleAccounts.isEmpty))
                                ? null
                                : () async {
                                    setDialogState(() => isDeleting = true);
                                    try {
                                      await repository.deleteAccount(
                                        account.name,
                                        mode: selectedMode,
                                        targetAccount: selectedTargetAccount,
                                      );
                                      await onReload();
                                      if (setOuterDialogState != null) {
                                        setOuterDialogState(() {});
                                      }
                                      if (dialogCtx.mounted) {
                                        Navigator.of(dialogCtx).pop();
                                      }
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            backgroundColor: const Color(0xFF10B981),
                                            content: Text('account_deleted_success'.tr(params: {'name': account.name})),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (dialogCtx.mounted) {
                                        setDialogState(() => isDeleting = false);
                                        ScaffoldMessenger.of(dialogCtx).showSnackBar(
                                          SnackBar(
                                            backgroundColor: const Color(0xFFEF4444),
                                            content: Text('Error: $e'),
                                          ),
                                        );
                                      }
                                    }
                                  },
                            child: isDeleting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Text(
                                    'delete_account_confirm_action'.tr(),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _buildDeleteModeCard({
  required AccountDeleteMode mode,
  required AccountDeleteMode currentMode,
  required String title,
  required String description,
  required Color accentColor,
  required VoidCallback? onTap,
  Widget? child,
}) {
  final isSelected = mode == currentMode;
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? accentColor.withValues(alpha: 0.08) : const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? accentColor : const Color(0xFF334155),
          width: isSelected ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: isSelected ? accentColor : Colors.white38,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? Colors.white : Colors.white70,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 4),
            child: Text(
              description,
              style: const TextStyle(fontSize: 11.5, color: Colors.white54, height: 1.3),
            ),
          ),
          if (child != null)
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: child,
            ),
        ],
      ),
    ),
  );
}

Future<void> showArchivedAccountsDialogModal({
  required BuildContext context,
  required List<AccountModel> accounts,
  required Widget Function(AccountModel, int, StateSetter) buildArchivedCard,
}) async {
  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final archivedList = accounts.where((a) => a.isArchived).toList();
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
          contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Row(
            children: [
              const Icon(Icons.inventory_2_outlined, color: Color(0xFFF59E0B), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'archived_accounts'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white70),
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: archivedList.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 48, color: Colors.white24),
                          const SizedBox(height: 12),
                          Text(
                            'no_archived_accounts'.tr(),
                            style: const TextStyle(color: Colors.white54, fontSize: 15),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: archivedList.length,
                      itemBuilder: (context, index) {
                        final acc = archivedList[index];
                        return buildArchivedCard(acc, index, setDialogState);
                      },
                    ),
            ),
          ),
        );
      },
    ),
  );
}
