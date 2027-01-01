part of 'home_screen.dart';

/// Entry preparation, numpad input, and CRUD handlers extracted from [_HomeScreenState].
extension _HomeEntryHandlers on _HomeScreenState {
  bool _isEntryShellMode(AppShellMode mode) =>
      mode == AppShellMode.addExpense ||
      mode == AppShellMode.addIncome ||
      mode == AppShellMode.editTransaction ||
      mode == AppShellMode.transferStep1 ||
      mode == AppShellMode.transferStep2 ||
      mode == AppShellMode.addTaxAllowance ||
      mode == AppShellMode.addBusinessAsset;

  /// Preserves the non-entry parent screen when switching directly between
  /// entry/edit forms (e.g. tapping one feed item and then another in dual-pane mode).
  void _captureReturnShellMode() {
    if (!_isEntryShellMode(_shellMode)) {
      _returnShellMode = _shellMode;
    }
  }

  void _startAddTransaction({required bool isExpense}) {
    _saveFeedOffsets();
    _applyState(() {
      _captureReturnShellMode();
      _editingTransfer = null;
      _editingTransferIndex = null;
      _editingTransferMonthId = null;
      _shellMode = isExpense ? AppShellMode.addExpense : AppShellMode.addIncome;
      _txIsExpense = isExpense;
      _txAmountString = '0.00';
      _txIsCentsInputMode = false;
      final defaultDebit = _userAccounts.firstWhere(
        (a) => !a.isCredit && !a.isArchived,
        orElse: () => _userAccounts.isNotEmpty ? _userAccounts.first : AccountModel(name: '', currency: 'EUR'),
      );

      AccountModel targetAcc = defaultDebit;
      if (_selectedAccountFilter != null && _selectedAccountFilter!.isNotEmpty) {
        final found = _userAccounts.where((a) => a.name == _selectedAccountFilter).firstOrNull;
        if (found != null && !found.isArchived) {
          targetAcc = found;
        }
      }

      _txAccount = targetAcc.name;
      _paymentSourceAccount = '';
      _txCategory = '';
      _txSubcategory = '';
      _txIsBusiness = targetAcc.isBusiness;
      _txBusinessPercent = 100;
      _txIsTaxDeduction = false;
      _txNoteController.clear();
      _editingTx = null;
      _editingTxIndex = null;
      _editingTxMonthId = null;
      _highlightAccount = false;
      _highlightCategory = false;
      _animateVfdRoll = true;
      _selectedDate = _getDefaultDateForSelectedMonth();

      if (targetAcc.isCredit && isExpense) {
        if (targetAcc.monthlyPayment != null && targetAcc.monthlyPayment! > 0) {
          _txAmountString = targetAcc.monthlyPayment!.toStringAsFixed(2);
        }
        _txCategory = 'Виплата за';
        _txSubcategory = targetAcc.name;
        final firstDebit = _userAccounts.firstWhere(
          (a) => !a.isCredit && !a.isArchived,
          orElse: () => _userAccounts.first,
        );
        _paymentSourceAccount = firstDebit.name;
        final sourceAcc = _userAccounts.firstWhere(
          (a) => a.name == _paymentSourceAccount,
          orElse: () => AccountModel(name: _paymentSourceAccount),
        );
        _txIsBusiness = sourceAcc.isBusiness || targetAcc.isBusiness;
      }
    });
  }

  void _startEditTransaction(TransactionItem tx, int index, [String? sourceMonthId]) {
    _saveFeedOffsets();
    AccountModel? creditAcc;
    for (final acc in _userAccounts) {
      if (acc.isCredit) {
        final target = acc.name.trim().toLowerCase();
        final cat = tx.category.trim().toLowerCase();
        final sub = tx.subcategory.trim().toLowerCase();
        final accName = tx.account.trim().toLowerCase();
        if (accName == target ||
            (sub.isNotEmpty && sub == target) ||
            cat == 'виплата за $target' ||
            cat == 'payment for $target' ||
            ((cat == 'виплата за' || cat == 'payment for') && sub == target) ||
            (cat.startsWith('виплата за ') && cat.endsWith(target)) ||
            (cat.startsWith('payment for ') && cat.endsWith(target))) {
          creditAcc = acc;
          break;
        }
      }
    }

    _applyState(() {
      _captureReturnShellMode();
      _editingTransfer = null;
      _editingTransferIndex = null;
      _editingTransferMonthId = null;
      _shellMode = AppShellMode.editTransaction;
      _txIsExpense = tx.isExpense;
      final absAmount = tx.amount.abs();
      _txAmountString = absAmount % 1 == 0 ? absAmount.toInt().toString() : absAmount.toStringAsFixed(2);
      _txIsCentsInputMode = true;

      if (creditAcc != null) {
        _txAccount = creditAcc.name;
        _paymentSourceAccount = tx.account;
        _txCategory = 'Виплата за';
        _txSubcategory = creditAcc.name;
      } else {
        _txAccount = tx.account;
        _paymentSourceAccount = '';
        _txCategory = tx.category;
        _txSubcategory = tx.subcategory;
      }

      _txNoteController.text = tx.note;
      final currentAcc = _userAccounts.firstWhere(
        (a) => a.name == tx.account,
        orElse: () => AccountModel(name: tx.account),
      );
      if (tx.businessPercent != null || tx.isTaxDeduction) {
        _txIsBusiness = (tx.businessPercent ?? 0) > 0;
        _txBusinessPercent = (tx.businessPercent ?? 0) > 0 ? tx.businessPercent! : 100;
        _txIsTaxDeduction = tx.isTaxDeduction;
      } else {
        _txIsBusiness = currentAcc.isBusiness;
        _txBusinessPercent = 100;
        _txIsTaxDeduction = false;
      }
      _editingTx = tx;
      _editingTxIndex = index;
      _editingTxMonthId = sourceMonthId;
      _highlightAccount = false;
      _highlightCategory = false;
      _animateVfdRoll = true;
      _selectedDate = DateTime.tryParse(tx.date) ?? _getDefaultDateForSelectedMonth();
    });
  }

  void _startAddTransfer() {
    _saveFeedOffsets();
    _applyState(() {
      _captureReturnShellMode();
      _editingTx = null;
      _editingTxIndex = null;
      _editingTxMonthId = null;
      _shellMode = AppShellMode.transferStep1;

      String initialFrom = '';
      if (_selectedAccountFilter != null && _selectedAccountFilter!.isNotEmpty) {
        final found = _userAccounts.where((a) => a.name == _selectedAccountFilter).firstOrNull;
        if (found != null && !found.isCredit && !found.isArchived) {
          initialFrom = found.name;
        }
      }

      _fromAccount = initialFrom;
      _toAccount = '';
      _fromAmountString = '0.00';
      _toAmountString = '0.00';
      _fromIsCentsInputMode = false;
      _toIsCentsInputMode = false;
      _transferType = 'Трансфер коштів';
      _transferNoteController.clear();
      _editingTransfer = null;
      _editingTransferIndex = null;
      _editingTransferMonthId = null;
      _activeTransferRow = 0;
      _hasUserEditedToAmount = false;
      _highlightAccount = false;
      _highlightToAccount = false;
      _highlightToAmount = false;
      _highlightCategory = false;
      _animateVfdRoll = true;
      _selectedDate = _getDefaultDateForSelectedMonth();
    });
  }

  void _startEditTransfer(TransferItem tr, int index, [String? sourceMonthId]) {
    _saveFeedOffsets();
    _applyState(() {
      _captureReturnShellMode();
      _editingTx = null;
      _editingTxIndex = null;
      _editingTxMonthId = null;
      _shellMode = AppShellMode.transferStep1;
      final absAmount = tr.amount.abs();
      _fromAmountString = absAmount % 1 == 0 ? absAmount.toInt().toString() : absAmount.toStringAsFixed(2);
      final toAmt = tr.effectiveToAmount;
      _toAmountString = tr.toAccount == '-'
          ? '0'
          : (toAmt % 1 == 0 ? toAmt.toInt().toString() : toAmt.toStringAsFixed(2));
      _fromIsCentsInputMode = true;
      _toIsCentsInputMode = tr.toAccount != '-';
      _fromAccount = tr.fromAccount;
      _toAccount = tr.toAccount;

      String matchedType = 'Трансфер коштів';
      String notePart = '';
      final transferCats = _userCategories.where((c) => c.isTransfer).toList();
      final sortedCats = List<CategoryModel>.from(transferCats)
        ..sort((a, b) => b.name.length.compareTo(a.name.length));
      bool found = false;
      for (final cat in sortedCats) {
        if (tr.description == cat.name ||
            tr.description.startsWith('${cat.name}:') ||
            tr.description.startsWith('${cat.name} -')) {
          matchedType = cat.name;
          final remainder = tr.description.substring(cat.name.length).trim();
          notePart = remainder.startsWith(':') || remainder.startsWith('-')
              ? remainder.substring(1).trim()
              : remainder;
          found = true;
          break;
        }
      }
      if (!found) {
        final parts = tr.description.split(': ');
        if (parts.length > 1) {
          matchedType = parts[0];
          notePart = parts.sublist(1).join(': ');
        } else {
          matchedType = tr.description.isNotEmpty ? tr.description : 'Трансфер коштів';
          notePart = '';
        }
      }
      _transferType = matchedType;
      _transferNoteController.text = notePart;

      _editingTransfer = tr;
      _editingTransferIndex = index;
      _editingTransferMonthId = sourceMonthId;
      _activeTransferRow = 0;
      _hasUserEditedToAmount = tr.toAccount != '-' && tr.toAmount != null && tr.toAmount != tr.amount.abs();
      _highlightAccount = false;
      _highlightToAccount = false;
      _highlightToAmount = false;
      _highlightCategory = false;
      _animateVfdRoll = true;
      _selectedDate = DateTime.tryParse(tr.date) ?? _getDefaultDateForSelectedMonth();
    });
  }

  void _cancelToHome() {
    final wasAccountsOrCategories =
        _shellMode == AppShellMode.accounts || _shellMode == AppShellMode.categories || _shellMode == AppShellMode.businessHub;
    final targetMode = (_editingTx != null || _editingTransfer != null || _returnShellMode != AppShellMode.home)
        ? _returnShellMode
        : AppShellMode.home;
    _applyState(() {
      _shellMode = targetMode;
      _returnShellMode = AppShellMode.home;
      _categoriesIsIncome = false;
      _categoriesTabIndex = 0;
      _accountsTabIndex = 0;
      _txAmountString = '0.00';
      _fromAmountString = '0.00';
      _toAmountString = '0.00';
      _fromIsCentsInputMode = false;
      _toIsCentsInputMode = false;
      _editingTx = null;
      _editingTxIndex = null;
      _editingTxMonthId = null;
      _editingTransfer = null;
      _editingTransferIndex = null;
      _editingTransferMonthId = null;
      _activeTransferRow = 0;
      _hasUserEditedToAmount = false;
      _highlightAccount = false;
      _highlightToAccount = false;
      _highlightToAmount = false;
      _animateVfdRoll = true;
      if (targetMode == AppShellMode.home || targetMode == AppShellMode.accounts) {
        _selectedAccountFilter = null;
        _selectedCategoryFilter = null;
        _chartsCategoryFilter = null;
        _chartsPreviewMonthId = null;
        _chartsPreviewBudget = null;
        _exportPreviewSummary = null;
        _isAllPeriodsAccountFilter = false;
        _creditAllFeedItems = null;
        if (targetMode == AppShellMode.home) {
          _pendingDeleteAccountModalName = null;
        }
      }
    });
    if (wasAccountsOrCategories || targetMode == AppShellMode.accounts) {
      _loadMonthData(_selectedMonthId);
    }
    _restoreScrollPositions();
  }

  Future<void> _saveTransaction() async {
    final amount = double.tryParse(_txAmountString);
    if (amount == null || amount <= 0 || _txAccount.isEmpty || _txCategory.isEmpty) {
      if (_txAccount.isEmpty || _txCategory.isEmpty) {
        _triggerMissingHighlight(account: _txAccount.isEmpty, category: _txCategory.isEmpty);
      }
      return;
    }

    final selectedAccModel = _userAccounts.firstWhere(
      (a) => a.name == _txAccount,
      orElse: () => AccountModel(name: _txAccount, currency: 'EUR'),
    );
    final isCredit = selectedAccModel.isCredit;

    final actualAccount = isCredit
        ? (_paymentSourceAccount.isNotEmpty
            ? _paymentSourceAccount
            : _userAccounts.firstWhere((a) => !a.isCredit && !a.isArchived, orElse: () => _userAccounts.first).name)
        : _txAccount;

    final actualCategory = isCredit ? 'Виплата за' : _txCategory;
    final actualSubcategory = isCredit ? selectedAccModel.name : _txSubcategory;
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';

    final actualAccModel = _userAccounts.firstWhere(
      (a) => a.name == actualAccount,
      orElse: () => selectedAccModel,
    );

    final int? finalBusinessPercent;
    if (_txIsBusiness) {
      finalBusinessPercent = _txBusinessPercent > 0 ? _txBusinessPercent : 100;
    } else if (actualAccModel.isBusiness ||
        selectedAccModel.isBusiness ||
        isCredit ||
        (_editingTx != null &&
            ((_editingTx!.businessPercent != null && _editingTx!.businessPercent! > 0) ||
                _userAccounts.any((a) => a.name == _editingTx!.account && a.isBusiness)))) {
      finalBusinessPercent = 0;
    } else {
      finalBusinessPercent = null;
    }

    final tx = TransactionItem(
      id: _editingTx?.id.isNotEmpty == true ? _editingTx!.id : RecordId.generate('tx'),
      date: dateStr,
      category: actualCategory,
      subcategory: actualSubcategory,
      account: actualAccount,
      amount: _txIsExpense ? -amount.abs() : amount.abs(),
      note: _txNoteController.text.trim(),
      currency: actualAccModel.currency,
      businessPercent: finalBusinessPercent,
      isTaxDeduction: _txIsTaxDeduction,
    );

    final wasMonthMissing = !_availableMonths.contains(targetMonthId);
    final editMonthId = _editingTxMonthId ?? targetMonthId;
    if (_editingTx != null && _editingTxIndex != null) {
      await widget.repository.updateTransaction(
        monthId: editMonthId,
        transactionIndex: _editingTxIndex!,
        oldTransaction: _editingTx!,
        newTransaction: tx,
      );
    } else {
      await widget.repository.addTransaction(monthId: targetMonthId, transaction: tx);
    }

    if (isCredit && !selectedAccModel.isArchived) {
      final currentPaid =
          (_creditAllTimePaidAmounts[selectedAccModel.name] ?? _creditPaidAmounts[selectedAccModel.name] ?? 0.0);
      final newTotalPaid = currentPaid + amount;
      final totalCredit = selectedAccModel.totalCreditAmount ?? 0.0;
      if (totalCredit > 0 && newTotalPaid >= totalCredit) {
        final updatedAccounts = _userAccounts.map((a) {
          return a.name == selectedAccModel.name ? a.copyWith(isArchived: true) : a;
        }).toList();
        await widget.repository.saveAccounts(updatedAccounts);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('credit_paid_congrats'.tr(params: {'name': selectedAccModel.name})),
              backgroundColor: const Color(0xFF10B981),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }

    final targetMode = _returnShellMode;
    final availableMonths = await widget.repository.listAvailableMonths();
    final monthChanged = targetMonthId != _selectedMonthId;
    if (monthChanged) {
      _savedFeedScrollOffset = 0.0;
      _savedFullFeedScrollOffset = 0.0;
    }
    if (mounted) {
      _applyState(() {
        _availableMonths = availableMonths;
        _selectedMonthId = targetMonthId;
      });
    }
    await _loadMonthData(targetMonthId);
    if (mounted && wasMonthMissing) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF10B981),
          duration: const Duration(seconds: 3),
          content: Text('month_created_msg'.tr(params: {'month': _formatMonthDisplay(targetMonthId)})),
        ),
      );
    }
    if (_selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!)) {
      await _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
    }
    if (mounted) {
      _applyState(() {
        _shellMode = targetMode;
        _returnShellMode = AppShellMode.home;
        _txAmountString = '0.00';
        _paymentSourceAccount = '';
        _editingTx = null;
        _editingTxIndex = null;
        _editingTxMonthId = null;
        _animateVfdRoll = true;
      });
    }
    _restoreScrollPositions();
  }

  Future<void> _deleteCurrentTransaction() async {
    if (_editingTx == null || _editingTxIndex == null) return;
    final confirm = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_tx_confirm'.tr(),
    );
    if (confirm != true) return;

    final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    final editMonthId = _editingTxMonthId ?? targetMonthId;
    await widget.repository.deleteTransaction(
      monthId: editMonthId,
      transactionIndex: _editingTxIndex!,
      transaction: _editingTx!,
    );
    final targetMode = _returnShellMode;
    final availableMonths = await widget.repository.listAvailableMonths();
    if (mounted) {
      _applyState(() {
        _availableMonths = availableMonths;
      });
    }
    await _loadMonthData(_selectedMonthId);
    if (_selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!)) {
      await _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
    }
    _applyState(() {
      _shellMode = targetMode;
      _returnShellMode = AppShellMode.home;
      _txAmountString = '0.00';
      _editingTx = null;
      _editingTxIndex = null;
      _editingTxMonthId = null;
      _animateVfdRoll = true;
    });
    _restoreScrollPositions();
  }

  Future<void> _saveTransfer() async {
    final fromAmount = double.tryParse(_fromAmountString);
    if (fromAmount == null || fromAmount <= 0) return;

    if (_fromAccount.isEmpty) {
      _triggerMissingHighlight(account: true);
      return;
    }

    if (_toAccount.isEmpty) {
      _triggerMissingHighlight(toAccount: true);
      return;
    }

    if (_transferType.isEmpty) {
      _transferType = 'Трансфер коштів';
    }

    if (_fromAccount == _toAccount && _toAccount != '-') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text('same_account_error'.tr()),
        ),
      );
      return;
    }

    final toAmount = double.tryParse(_toAmountString) ?? 0.0;
    if (_toAccount != '-' && toAmount <= 0) {
      _applyState(() => _activeTransferRow = 1);
      _triggerMissingHighlight(toAmount: true);
      return;
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    final note = _transferNoteController.text.trim();
    final description = note.isNotEmpty ? '$_transferType: $note' : _transferType;
    final sentAmount = (_toAccount == '-') ? -fromAmount.abs() : fromAmount.abs();

    final fromAcc = _userAccounts.firstWhere(
      (a) => a.name == _fromAccount,
      orElse: () => AccountModel(name: _fromAccount, currency: 'EUR'),
    );
    final toAcc = _userAccounts.firstWhere(
      (a) => a.name == _toAccount,
      orElse: () => AccountModel(name: _toAccount, currency: fromAcc.currency),
    );

    final transfer = TransferItem(
      id: _editingTransfer?.id.isNotEmpty == true ? _editingTransfer!.id : RecordId.generate('tr'),
      date: dateStr,
      description: description,
      fromAccount: _fromAccount,
      toAccount: _toAccount,
      amount: sentAmount,
      currency: fromAcc.currency,
      toAmount: (_toAccount == '-') ? null : toAmount.abs(),
      toCurrency: (_toAccount == '-') ? null : toAcc.currency,
    );

    final wasMonthMissing = !_availableMonths.contains(targetMonthId);
    final editMonthId = _editingTransferMonthId ?? targetMonthId;
    if (_editingTransfer != null && _editingTransferIndex != null) {
      await widget.repository.updateTransfer(
        monthId: editMonthId,
        transferIndex: _editingTransferIndex!,
        oldTransfer: _editingTransfer!,
        newTransfer: transfer,
      );
    } else {
      await widget.repository.addTransfer(monthId: targetMonthId, transfer: transfer);
    }

    final targetMode = _returnShellMode;
    final availableMonths = await widget.repository.listAvailableMonths();
    final monthChanged = targetMonthId != _selectedMonthId;
    if (monthChanged) {
      _savedFeedScrollOffset = 0.0;
      _savedFullFeedScrollOffset = 0.0;
    }
    if (mounted) {
      _applyState(() {
        _availableMonths = availableMonths;
        _selectedMonthId = targetMonthId;
      });
    }
    await _loadMonthData(targetMonthId);
    if (mounted && wasMonthMissing) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF10B981),
          duration: const Duration(seconds: 3),
          content: Text('month_created_msg'.tr(params: {'month': _formatMonthDisplay(targetMonthId)})),
        ),
      );
    }
    if (_selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!)) {
      await _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
    }
    if (mounted) {
      _applyState(() {
        _shellMode = targetMode;
        _returnShellMode = AppShellMode.home;
        _fromAmountString = '0.00';
        _toAmountString = '0.00';
        _editingTransfer = null;
        _editingTransferIndex = null;
        _editingTransferMonthId = null;
        _activeTransferRow = 0;
        _hasUserEditedToAmount = false;
        _highlightAccount = false;
        _highlightToAccount = false;
        _highlightToAmount = false;
        _animateVfdRoll = true;
      });
    }
    _restoreScrollPositions();
  }

  Future<void> _deleteCurrentTransfer() async {
    if (_editingTransfer == null || _editingTransferIndex == null) return;
    final confirm = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_transfer_confirm'.tr(),
    );
    if (confirm != true) return;

    final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    final editMonthId = _editingTransferMonthId ?? targetMonthId;
    await widget.repository.deleteTransfer(
      monthId: editMonthId,
      transferIndex: _editingTransferIndex!,
      transfer: _editingTransfer!,
    );
    final targetMode = _returnShellMode;
    final availableMonths = await widget.repository.listAvailableMonths();
    if (mounted) {
      _applyState(() {
        _availableMonths = availableMonths;
      });
    }
    await _loadMonthData(_selectedMonthId);
    if (_selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!)) {
      await _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
    }
    _applyState(() {
      _shellMode = targetMode;
      _returnShellMode = AppShellMode.home;
      _fromAmountString = '0.00';
      _toAmountString = '0.00';
      _editingTransfer = null;
      _editingTransferIndex = null;
      _editingTransferMonthId = null;
      _animateVfdRoll = true;
    });
    _restoreScrollPositions();
  }

  void _resetAllowanceForm() {
    _editingAllowance = null;
    _editingAllowanceIndex = null;
    _allowanceTitleController.clear();
    _allowanceQtyController.text = '18';
    _allowanceRateController.text = '6.00';
    _allowanceNoteController.clear();
    _allowanceUnitType = 'days';
    _allowanceUnitLabel = 'дні';
    _allowanceCurrency = 'EUR';
  }

  void _resetAssetForm() {
    _editingAsset = null;
    _assetNameController.clear();
    final now = DateTime.now();
    _assetDateController.text =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _assetCostController.clear();
    _assetMonthsController.text = '36';
    _assetPercentController.text = '100';
    _assetNoteController.clear();
    _assetCurrency = 'EUR';
  }

  bool _canSaveTaxAllowance() {
    final qty = double.tryParse(_allowanceQtyController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final rate = double.tryParse(_allowanceRateController.text.trim().replaceAll(',', '.')) ?? 0.0;
    return _allowanceTitleController.text.trim().isNotEmpty && qty > 0 && rate > 0;
  }

  Future<void> _saveTaxAllowance() async {
    if (!_canSaveTaxAllowance()) return;
    final qty = double.tryParse(_allowanceQtyController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final rate = double.tryParse(_allowanceRateController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final String id =
        (_editingAllowance != null && _editingAllowance!.id.isNotEmpty) ? _editingAllowance!.id : RecordId.generate('nm');
    final item = TaxAllowanceItem.calculate(
      id: id,
      monthId: _selectedMonthId,
      title: _allowanceTitleController.text.trim(),
      unitType: _allowanceUnitType,
      unitLabel: _allowanceUnitLabel,
      quantity: qty,
      ratePerUnit: rate,
      currency: _allowanceCurrency,
      notes: _allowanceNoteController.text.trim(),
    );

    final current = _currentBudget;
    if (current != null) {
      final updatedList = List<TaxAllowanceItem>.from(current.taxAllowances);
      if (_editingAllowanceIndex != null &&
          _editingAllowanceIndex! >= 0 &&
          _editingAllowanceIndex! < updatedList.length) {
        updatedList[_editingAllowanceIndex!] = item;
      } else {
        final idxById = updatedList.indexWhere((x) => x.id == id);
        if (idxById >= 0) {
          updatedList[idxById] = item;
        } else {
          updatedList.add(item);
        }
      }
      final updatedBudget = current.copyWith(taxAllowances: updatedList);
      await widget.repository.saveMonth(updatedBudget);
      await widget.repository.syncBusinessReport(_selectedMonthId);
      await _loadMonthData(_selectedMonthId);
    }

    _applyState(() {
      _editingAllowance = null;
      _editingAllowanceIndex = null;
      _businessTabIndex = 1;
      _shellMode = AppShellMode.businessHub;
    });
  }

  Future<bool?> _confirmDeleteRecordDialog(String titleKey) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        title: Center(
          child: Text(
            titleKey.tr(),
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          AppDialog.cancelButton(onPressed: () => Navigator.pop(ctx, false)),
          AppDialog.primaryButton(
            text: 'delete'.tr(),
            backgroundColor: AppDialog.dangerColor,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteEditingAllowance() async {
    if (_editingAllowance == null) return;
    final confirmed = await _confirmDeleteRecordDialog('delete_allowance_confirm');
    if (confirmed == true && _currentBudget != null) {
      final current = _currentBudget!;
      final updated = List<TaxAllowanceItem>.from(current.taxAllowances);
      if (_editingAllowanceIndex != null &&
          _editingAllowanceIndex! >= 0 &&
          _editingAllowanceIndex! < updated.length) {
        updated.removeAt(_editingAllowanceIndex!);
      } else {
        updated.removeWhere((x) => x.id == _editingAllowance!.id);
      }
      final updatedBudget = current.copyWith(taxAllowances: updated);
      await widget.repository.saveMonth(updatedBudget);
      await widget.repository.syncBusinessReport(_selectedMonthId);
      await _loadMonthData(_selectedMonthId);

      _applyState(() {
        _editingAllowance = null;
        _editingAllowanceIndex = null;
        _shellMode = AppShellMode.businessHub;
      });
    }
  }

  bool _canSaveBusinessAsset() {
    final cost = double.tryParse(_assetCostController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final months = int.tryParse(_assetMonthsController.text.trim()) ?? 0;
    return _assetNameController.text.trim().isNotEmpty && cost > 0 && months > 0;
  }

  Future<void> _saveBusinessAsset() async {
    if (!_canSaveBusinessAsset()) return;
    final cost = double.tryParse(_assetCostController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final months = int.tryParse(_assetMonthsController.text.trim()) ?? 36;
    final pct = int.tryParse(_assetPercentController.text.trim().replaceAll('%', '')) ?? 100;
    final String id = (_editingAsset != null && _editingAsset!.id.isNotEmpty) ? _editingAsset!.id : RecordId.generate('as');
    final asset = BusinessAsset(
      id: id,
      name: _assetNameController.text.trim(),
      purchaseDate: _assetDateController.text.trim(),
      initialCost: cost,
      currency: _assetCurrency,
      usefulLifeMonths: months,
      businessPercent: pct,
      notes: _assetNoteController.text.trim(),
    );

    await widget.repository.addAsset(asset);
    await widget.repository.syncBusinessReport(_selectedMonthId);
    await _loadMonthData(_selectedMonthId);

    _applyState(() {
      _editingAsset = null;
      _businessTabIndex = 2;
      _shellMode = AppShellMode.businessHub;
    });
  }

  Future<void> _confirmDeleteEditingAsset() async {
    if (_editingAsset == null) return;
    final confirmed = await _confirmDeleteRecordDialog('delete_asset_confirm');
    if (confirmed == true) {
      await widget.repository.deleteAsset(_editingAsset!.id);
      await widget.repository.syncBusinessReport(_selectedMonthId);
      await _loadMonthData(_selectedMonthId);

      _applyState(() {
        _editingAsset = null;
        _shellMode = AppShellMode.businessHub;
      });
    }
  }

  Future<void> _pickAssetDate() async {
    final initialDate = DateTime.tryParse(_assetDateController.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      _applyState(() {
        _assetDateController.text =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  void _onTxNumpadPress(String key) {
    final result = HomeNumpadLogic.applyNumpadPress(_txAmountString, _txIsCentsInputMode, key);
    if (result == null) return;
    _animateVfdRoll = false;
    _txAmountString = result.amount;
    _txIsCentsInputMode = result.isCentsMode;
    _amountRevision.value++;
  }

  void _onTxNumpadDelete() {
    final result = HomeNumpadLogic.applyNumpadDelete(_txAmountString, _txIsCentsInputMode);
    if (result == null) return;
    _animateVfdRoll = false;
    _txAmountString = result.amount;
    _txIsCentsInputMode = result.isCentsMode;
    _amountRevision.value++;
  }

  void _onTxNumpadClear() {
    _animateVfdRoll = true;
    _txAmountString = '0.00';
    _txIsCentsInputMode = false;
    _amountRevision.value++;
  }

  void _updateTransferAmount(String nextAmount, bool nextCentsMode, {required bool animateRoll}) {
    _animateVfdRoll = animateRoll;
    if (_activeTransferRow == 0) {
      _fromAmountString = nextAmount;
      _fromIsCentsInputMode = nextCentsMode;
      if (!_hasUserEditedToAmount && !_isDifferentCurrencyTransfer()) {
        _toAmountString = nextAmount;
        _toIsCentsInputMode = nextCentsMode;
      }
    } else {
      _hasUserEditedToAmount = true;
      _toAmountString = nextAmount;
      _toIsCentsInputMode = nextCentsMode;
    }
    _vfdSlotsNotifier.value = VfdSlotsData.fromValue(
      _activeTransferRow == 0 ? _fromAmountString : _toAmountString,
    );
    _amountRevision.value++;
  }

  void _onTransferNumpadPress(String key) {
    final currentStr = _activeTransferRow == 0 ? _fromAmountString : _toAmountString;
    final currentCentsMode = _activeTransferRow == 0 ? _fromIsCentsInputMode : _toIsCentsInputMode;
    final result = HomeNumpadLogic.applyNumpadPress(currentStr, currentCentsMode, key);
    if (result == null) return;
    _updateTransferAmount(result.amount, result.isCentsMode, animateRoll: false);
  }

  void _onTransferNumpadDelete() {
    final currentStr = _activeTransferRow == 0 ? _fromAmountString : _toAmountString;
    final currentCentsMode = _activeTransferRow == 0 ? _fromIsCentsInputMode : _toIsCentsInputMode;
    final result = HomeNumpadLogic.applyNumpadDelete(currentStr, currentCentsMode);
    if (result == null) return;
    _updateTransferAmount(result.amount, result.isCentsMode, animateRoll: false);
  }

  void _onTransferNumpadClear() {
    _updateTransferAmount('0.00', false, animateRoll: true);
  }

  void _onSelectTxAccount(AccountModel acc) {
    _applyState(() {
      _txAccount = acc.name;
      if (_editingTx == null) {
        _txIsBusiness = acc.isBusiness;
        if (acc.isBusiness) {
          _txBusinessPercent = 100;
        }
      }
      if (acc.isCredit) {
        _txIsExpense = true;
        if (acc.monthlyPayment != null && acc.monthlyPayment! > 0) {
          _txAmountString = acc.monthlyPayment!.toStringAsFixed(2);
        }
        _txCategory = 'Виплата за';
        _txSubcategory = acc.name;
        if (_paymentSourceAccount.isEmpty || _paymentSourceAccount == acc.name) {
          final firstDebit = _userAccounts.firstWhere(
            (a) => !a.isCredit && !a.isArchived,
            orElse: () => _userAccounts.first,
          );
          _paymentSourceAccount = firstDebit.name;
        }
        if (_editingTx == null) {
          final sourceAcc = _userAccounts.firstWhere(
            (a) => a.name == _paymentSourceAccount,
            orElse: () => AccountModel(name: _paymentSourceAccount),
          );
          _txIsBusiness = sourceAcc.isBusiness || acc.isBusiness;
          if (_txIsBusiness) {
            _txBusinessPercent = 100;
          }
        }
      } else {
        if (_txCategory == 'Виплата за' ||
            _txCategory.startsWith('Виплата за ') ||
            _txCategory == 'Payment for' ||
            _txCategory.startsWith('Payment for ')) {
          _txCategory = '';
          _txSubcategory = '';
        }
        _paymentSourceAccount = '';
      }
    });
  }
}
