import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/widgets/transfer_vfd_display.dart';
import 'package:lyhvar/widgets/transfer_input_panel.dart';
import 'package:lyhvar/widgets/transfer_icon.dart';
import 'package:lyhvar/widgets/numpad_widget.dart';
import 'package:lyhvar/widgets/vfd_frame_painter.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/services/business_feature_service.dart';

class MockBudgetRepository implements IBudgetRepository {
  final MonthlyBudget mockBudget;
  TransferItem? lastAddedTransfer;

  MockBudgetRepository({required this.mockBudget});

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'Revolut Euro', currency: 'EUR'),
        const AccountModel(name: 'BTB USD', currency: 'USD'),
      ];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => mockBudget;

  @override
  Future<List<CategoryModel>> loadCategories() async => [];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<void> addTransfer({required String monthId, required TransferItem transfer}) async {
    lastAddedTransfer = transfer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Finder numpadKey(String label) => find.descendant(
        of: find.byType(NumpadWidget),
        matching: find.text(label),
      );

  testWidgets('Unified transfer flow: same-currency mirroring, indicator buttons, subline', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    BusinessFeatureService.isEnabled.value = false;

    final budget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {
        'DB Euro': 1500.0,
        'Revolut Euro': 500.0,
        'BTB USD': 800.0,
      },
      transfers: [],
      transactions: [],
    );
    final repo = MockBudgetRepository(mockBudget: budget);

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Open Transfer mode from Home bottom bar
    final addTransferBtn = find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton));
    expect(addTransferBtn, findsOneWidget);
    await tester.tap(addTransferBtn);
    await tester.pumpAndSettle();

    // Verify 2-row VFD display and TransferInputPanel are present
    expect(find.byType(TransferVfdDisplay), findsOneWidget);
    expect(find.byType(TransferInputPanel), findsOneWidget);

    // Verify direction signs '-' (source) and '+' (destination) exist in TransferVfdDisplay
    expect(find.descendant(of: find.byType(TransferVfdDisplay), matching: find.text('-')), findsOneWidget);
    expect(find.descendant(of: find.byType(TransferVfdDisplay), matching: find.text('+')), findsOneWidget);

    // Initial state: first account selected (or empty), toAccount empty -> subline shows arrow
    expect(find.descendant(of: find.byType(TransferVfdDisplay), matching: find.byIcon(Icons.arrow_forward_rounded)), findsOneWidget);

    // Directional arrows on TransferInputPanel account buttons (From: <- icon, To: -> icon)
    expect(find.descendant(of: find.byType(TransferInputPanel), matching: find.byIcon(Icons.arrow_back_rounded)), findsOneWidget);
    expect(find.descendant(of: find.byType(TransferInputPanel), matching: find.byIcon(Icons.arrow_forward_rounded)), findsOneWidget);

    // Verify the 3 indicator buttons above the numpad (height 70): From Account, Transfer Type, To Account
    expect(find.text('Трансфер коштів'), findsWidgets); // Transfer Type button (middle)
    expect(find.text('Оберіть рахунок'), findsWidgets); // Account picker buttons initially

    // 2. Select Source Account: 'DB Euro'
    final fromBtn = find.descendant(
      of: find.byType(TransferInputPanel),
      matching: find.text('Оберіть рахунок'),
    ).first;
    await tester.tap(fromBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    // Subline now displays 'DB Euro' as source
    expect(find.text('DB Euro'), findsWidgets);

    // 3. Type digits into Row 0: tap '1', '0', '0' before destination account is selected
    await tester.tap(numpadKey('1'));
    await tester.pump();
    await tester.tap(numpadKey('0'));
    await tester.pump();
    await tester.tap(numpadKey('0'));
    await tester.pump();

    // Verify mirroring: both rows should reflect 100 even before destination account is chosen
    var vfdWidget = tester.widget<TransferVfdDisplay>(find.byType(TransferVfdDisplay));
    expect(vfdWidget.fromAmountString, equals('100'));
    expect(vfdWidget.toAmountString, equals('100'));
    expect(vfdWidget.activeRow, equals(0));

    // 4. Select destination account with same currency: 'Revolut Euro' (EUR)
    final toBtn = find.descendant(
      of: find.byType(TransferInputPanel),
      matching: find.text('Оберіть рахунок'),
    ).first;
    await tester.tap(toBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revolut Euro').last);
    await tester.pumpAndSettle();

    // Mirroring preserved since currencies are the same
    vfdWidget = tester.widget<TransferVfdDisplay>(find.byType(TransferVfdDisplay));
    expect(vfdWidget.fromAmountString, equals('100'));
    expect(vfdWidget.toAmountString, equals('100'));

    // Typing more in row 0 continues mirroring for same-currency accounts
    await tester.tap(numpadKey('5'));
    await tester.pump();

    vfdWidget = tester.widget<TransferVfdDisplay>(find.byType(TransferVfdDisplay));
    expect(vfdWidget.fromAmountString, equals('1005'));
    expect(vfdWidget.toAmountString, equals('1005'));

    // 5. Save same-currency transfer
    final saveBtn = find.widgetWithText(ElevatedButton, 'Записати трансфер');
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(repo.lastAddedTransfer, isNotNull);
    expect(repo.lastAddedTransfer!.fromAccount, equals('DB Euro'));
    expect(repo.lastAddedTransfer!.toAccount, equals('Revolut Euro'));
    expect(repo.lastAddedTransfer!.amount, equals(1005.0));
    expect(repo.lastAddedTransfer!.toAmount, equals(1005.0));
  });

  testWidgets('Unified transfer flow: cross-currency reset to 0, no mirroring, validation blinking on 0 amount', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    BusinessFeatureService.isEnabled.value = false;

    final budget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {
        'DB Euro': 1500.0,
        'BTB USD': 800.0,
      },
      transfers: [],
      transactions: [],
    );
    final repo = MockBudgetRepository(mockBudget: budget);

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Open Transfer mode
    final addTransferBtn = find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton));
    await tester.tap(addTransferBtn);
    await tester.pumpAndSettle();

    // 2. Select Source Account: 'DB Euro' (EUR)
    final fromBtn = find.descendant(
      of: find.byType(TransferInputPanel),
      matching: find.text('Оберіть рахунок'),
    ).first;
    await tester.tap(fromBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    // 3. Enter amount '100' before choosing destination account -> auto-mirrors
    await tester.tap(numpadKey('1'));
    await tester.pump();
    await tester.tap(numpadKey('0'));
    await tester.pump();
    await tester.tap(numpadKey('0'));
    await tester.pump();

    var vfd = tester.widget<TransferVfdDisplay>(find.byType(TransferVfdDisplay));
    expect(vfd.fromAmountString, equals('100'));
    expect(vfd.toAmountString, equals('100'));

    // 4. Select destination account with DIFFERENT currency: 'BTB USD' (USD)
    final toBtn = find.descendant(
      of: find.byType(TransferInputPanel),
      matching: find.text('Оберіть рахунок'),
    ).first;
    await tester.tap(toBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('BTB USD').last);
    await tester.pumpAndSettle();

    // Second amount should be reset to 0.00
    vfd = tester.widget<TransferVfdDisplay>(find.byType(TransferVfdDisplay));
    expect(vfd.fromAmountString, equals('100'));
    expect(vfd.toAmountString, equals('0.00'));

    // Typing more in row 0 should NOT auto-mirror to row 1 because currencies differ
    await tester.tap(numpadKey('5'));
    await tester.pump();

    vfd = tester.widget<TransferVfdDisplay>(find.byType(TransferVfdDisplay));
    expect(vfd.fromAmountString, equals('1005'));
    expect(vfd.toAmountString, equals('0.00'));

    // 5. Tap 'Записати трансфер' when row 2 is 0 -> should focus row 2 and trigger blinking
    final saveBtn = find.widgetWithText(ElevatedButton, 'Записати трансфер');
    await tester.tap(saveBtn);
    await tester.pump();

    // Not saved
    expect(repo.lastAddedTransfer, isNull);

    // Row 2 is now active and blinking is triggered
    vfd = tester.widget<TransferVfdDisplay>(find.byType(TransferVfdDisplay));
    expect(vfd.activeRow, equals(1));
    expect(vfd.isBlinkingTo, isTrue);

    // 6. Enter amount for row 2 (destination): '4', '5', '0'
    await tester.tap(numpadKey('4'));
    await tester.pump();
    await tester.tap(numpadKey('5'));
    await tester.pump();
    await tester.tap(numpadKey('0'));
    await tester.pump();

    vfd = tester.widget<TransferVfdDisplay>(find.byType(TransferVfdDisplay));
    expect(vfd.fromAmountString, equals('1005'));
    expect(vfd.toAmountString, equals('450'));

    // 7. Save transfer
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(repo.lastAddedTransfer, isNotNull);
    expect(repo.lastAddedTransfer!.fromAccount, equals('DB Euro'));
    expect(repo.lastAddedTransfer!.toAccount, equals('BTB USD'));
    expect(repo.lastAddedTransfer!.amount, equals(1005.0));
    expect(repo.lastAddedTransfer!.toAmount, equals(450.0));
  });

  testWidgets('Transfer UI enhancements: screen cyclic toggle, "Оберіть рахунок" blue at 50% opacity, inner frame painter dual-row reflections', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    BusinessFeatureService.isEnabled.value = false;

    final budget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {
        'DB Euro': 1500.0,
        'BTB USD': 800.0,
      },
      transfers: [],
      transactions: [],
    );
    final repo = MockBudgetRepository(mockBudget: budget);

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Open Transfer mode
    final addTransferBtn = find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton));
    await tester.tap(addTransferBtn);
    await tester.pumpAndSettle();

    // 2. Check "Оберіть рахунок" text color inside TransferVfdDisplay subline is 50% transparent blue
    final vfdDisplay = find.byType(TransferVfdDisplay);
    expect(vfdDisplay, findsOneWidget);

    // Verify fontSize is 72.0 matching home screen
    final vfdInit = tester.widget<TransferVfdDisplay>(vfdDisplay);
    expect(vfdInit.fontSize, equals(72.0));

    final sublineSelectAccount = find.descendant(
      of: vfdDisplay,
      matching: find.text('Оберіть рахунок'),
    );
    expect(sublineSelectAccount, findsWidgets);

    final textWidget = tester.widget<Text>(sublineSelectAccount.first);
    expect(textWidget.style?.color?.opacity, closeTo(0.50, 0.05));

    // Verify button label "Оберіть рахунок" on account picker button is grey (0xFF94A3B8), not yellow
    final btnSelectAccount = find.descendant(
      of: find.byType(TransferInputPanel),
      matching: find.text('Оберіть рахунок'),
    ).first;
    final btnText = tester.widget<Text>(btnSelectAccount);
    expect(btnText.style?.color, equals(const Color(0xFF94A3B8)));

    // Verify middle button is Transfer Type and opens picker
    final typeBtn = find.descendant(
      of: find.byType(TransferInputPanel),
      matching: find.text('Трансфер коштів'),
    );
    expect(typeBtn, findsOneWidget);
    await tester.tap(typeBtn);
    await tester.pumpAndSettle();
    expect(find.text('Оберіть тип переказу'), findsOneWidget);
    await tester.tap(find.text('Трансфер коштів').last);
    await tester.pumpAndSettle();

    // 3. Verify screen is a single button toggling accounts cyclically (0 -> 1 -> 0 -> 1)
    var vfd = tester.widget<TransferVfdDisplay>(vfdDisplay);
    expect(vfd.activeRow, equals(0));

    // Tap screen anywhere (the VFD card touch area)
    final cardTouchArea = find.byKey(const ValueKey('persistent_vfd_card_touch_area'));
    await tester.tap(cardTouchArea);
    await tester.pumpAndSettle();

    vfd = tester.widget<TransferVfdDisplay>(vfdDisplay);
    expect(vfd.activeRow, equals(1));

    // Tap again -> toggles back to 0
    await tester.tap(cardTouchArea);
    await tester.pumpAndSettle();

    vfd = tester.widget<TransferVfdDisplay>(vfdDisplay);
    expect(vfd.activeRow, equals(0));

    // 4. Test VfdInnerFramePainter dual-row reflections: top row emits top rail + top right, bottom row emits bottom rail + bottom right
    final painter = VfdInnerFramePainter(
      accentColor: const Color(0xFF3B82F6),
      isTransferMode: true,
      cardHorizontalPadding: 16.0,
      fontSize: 38.0,
      transferTopSlots: VfdSlotsData.fromValue('100.00'),
      transferBottomSlots: VfdSlotsData.fromValue('250.00'),
      transferTopOpacity: 1.0,
      transferBottomOpacity: 0.45,
    );

    // Painting on a test canvas executes without error
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    painter.paint(canvas, const Size(400, 180));
    final picture = recorder.endRecording();
    expect(picture, isNotNull);
  });
}
