# UI & Interaction Decisions

## 1. Account Cards Reordering (`lib/screens/home_screen.dart`)
- **Full-Size Drag Feedback**: Dragging an account card keeps its full `cardWidth × cardHeight` dimensions and natural anchor (no collapsing to a square or snapping under the finger/cursor).
- **Gap-Aware Drop Overlay**: During drag, `_buildAccountReorderDropOverlay` covers both card halves and the `8px` gaps between cards. Hovering over an insertion slot shifts the neighboring cards laterally (`±5px`) and highlights them with a tinted background, brighter border, and subtle glow.

## 2. Subcategory Cards Layout & Reordering (`lib/screens/categories_screen.dart`)
- **2-Column Grid**: Subcategory cards use `LayoutBuilder` (`(maxWidth - 8) / 2`) so each card occupies half the available width (2 cards per row, `8px` spacing).
- **Card Actions & Consistency**: Each card shows the subcategory icon + name on the left, and `Icons.delete_outline` (`Colors.redAccent`) to the left of `Icons.drag_indicator` (6 dots) on the right.
- **Identical Drag Behavior to Account Cards**:
  - Uses `Material` + `InkWell` + `Container` instead of `InputChip` so content never darkens when `onTap` is disabled during drag.
  - Delete button stays visible (non-interactive, `onTap: null`) during drag so card width/layout never changes.
  - `_buildSubcategoryReorderDropOverlay` makes both horizontal (`8px`) and vertical (`8px`) gaps active drop targets, shifting neighboring cards (`±5px`) and highlighting them.

## 3. VFD Amount Entry Blinking (`lib/widgets/vfd_display.dart`, `lib/widgets/transfer_vfd_display.dart`, `lib/screens/home_screen.dart`)
- **Euro Digits Active on New Entry / Cents Active on Edit**: Opening new transaction or transfer input sets `VfdInputBlinkTarget.units`, blinking all integer (euro) digits while typing whole euros (excluding transfer arrow prefixes). Opening an existing record for editing starts in `VfdInputBlinkTarget.cents` so the user edits/deletes cents first in reverse order before returning to euros.
- **Dot Switches to Cents**: Pressing `.` switches to `VfdInputBlinkTarget.cents`, blinking both decimal cells (showing `0` in empty decimal slots).
- **Deleting Cents Returns to Euro**: Pressing Backspace to delete the last cent digit automatically strips the trailing `.` and switches back to `VfdInputBlinkTarget.units` without requiring an extra tap to delete the dot.
- **Natural Vacuum Tube Decay & Synchronized Bezel Reflections**: `VfdInputBlinkHost.createPhosphorBlinkAnimation` drives a `1400 ms` `TweenSequence` (`1.0` steady ON → quick drop to `0.16` → smooth phosphor afterglow decay `0.16 → 0.03` → smooth re-ignition to `1.0`). The same `Animation<double>` is shared with `VfdInnerFramePainter` (`inputBlinkTarget` + `inputBlinkAnimation`) so top and right bezel reflections fade and pulse in exact lockstep with the active euro or cents digits (including fallback `'0'` cents reflections when `.` is pressed).

## 4. Sync Settings Visibility (`lib/screens/sync_settings_dialog.dart`, `lib/services/native_sync_manager.dart`)
- **Local Folder Only**: Google Drive and iCloud sync options are hidden from `SyncSettingsDialog`, `SettingsDialog`, and `WelcomeScreen`, and blocked from activating in `NativeSyncManager`, leaving only Local Folder (`local_folder`) sync active while preserving the underlying provider code.

## 5. Screen Transition Effects (`lib/screens/home_screen.dart`)
- **Unified Fade Transitions Inside Shell**: `AccountsScreen`, `CategoriesScreen`, `ChartsScreen`, `ExportScreen`, `fullTransactions`, and `businessHub` all run inside `HomeScreen` and transition smoothly via fade (`AnimatedSwitcher`), preserving the `PersistentAnimatedBottomBar` morphing animations for `AccountsScreen` and `CategoriesScreen` and keeping the VFD display anchored for `businessHub`.
- **Smooth Bottom Bar Slide Hide/Reveal**: When entering `ChartsScreen` or `ExportScreen` (or account-filtered `fullTransactions`), the bottom action bar smoothly slides downward (`AnimatedSlide` + `AnimatedAlign` `heightFactor: 0.0`, `250 ms` `easeOutCubic`) and slides back up to its exact position upon returning home.
- **Synchronized Drawer Dismissal**: `Scaffold.drawer` stays mounted across shell mode switches (with `drawerEnableOpenDragGesture: _shellMode == AppShellMode.home`) so selecting a drawer item slides the drawer out to the left and fades its scrim smoothly (~246 ms) in lockstep with the `250 ms` screen fade transition.
- **Home ↔ Business Hub Bottom Bar Morph**: Switching between `AppShellMode.home` (3 buttons: Expense 50%, Income 25%, Transfer 25%) and `AppShellMode.businessHub` (2 buttons: Allowance 50%, Asset 50%) smoothly morphs button widths, border/dot-grid colors, icons, and glow shadows using the unified `widthProgress` / `colorProgress` curve (`0.0 → 0.75`, `Curves.easeInOutCubic` over `320 ms`) across all transitions.

## 6. Charts Screen Unified Month/Year Selector (`lib/screens/charts_screen.dart`)
- **Single Top Month Selector**: Removed the separate bottom month selector bar and top year-only bar; a single `_buildMonthSelectorBar()` at the top controls `_selectedMonthId` (with `<` / `>` navigation and `+` month creation).
- **Automatic Cross-Year Synchronization**: Switching months across a year boundary (e.g. `2026-01` → `2025-12`) automatically updates `_selectedYear`, reloads `_loadYearBudgets()`, updates the 12-month annual trend chart and its year badge, highlights the active month on the chart, and displays that month's expense breakdown below.
- **Year Filter Chips in Month Picker**: Tapping the month title opens the standard modal bottom sheet with `ChoiceChip` year filters (when multiple years exist) so users can jump to any year and month from one menu.

## 7. Adaptive Dual-Pane Layout (macOS & Foldable / Wide Screens)
- **Responsive Breakpoint (`width >= 860.0`)**: `HomeScreen` switches cleanly between single-pane phone mode (`home_core_flow`) and dual-pane mode (`home_dual_pane_flow`) using a dedicated `AnimatedSwitcher` key (`body_switcher_<isDualPane>`) to avoid dual-mounting feed `ScrollController`s during live window resize or device fold/unfold transitions.
- **Left Pane ("Control & Entry")**: Houses the persistent Date Bar, VFD Display, Accounts Grid (or active `TransactionInputPanel` / `TransferInputPanel` / Business entry view), and `PersistentAnimatedBottomBar` at the bottom (`Scaffold.bottomNavigationBar` is suppressed in core dual-pane modes).
- **Right Pane ("Live Ledger")**: Continuously displays `HomeFilterTabBar` + `TabBarView` (`All`, `Expenses`, `Income`, `Transfers`), `BusinessHubView` when in business modes, or an in-place account-filtered ledger (`_selectedAccountFilter` with close button and `all_periods` indicator for credit accounts) when tapping an account card on the Left Pane. In dual-pane mode (and wide-window single-pane preview), the backdrop behind the tabs, feed, and bottom action bar is transparent with unclipped (`Clip.none`, `height: 84`, `vertical: 14`) button glow, while `FadingEdgesWrapper(useAlphaMask: true)` and `MetalBackground` use smooth `ShaderMask(BlendMode.dstIn)` gradients (`0xFFFFFFFF` → `0x00FFFFFF`) to dissolve edges seamlessly into `#171A24` without banding or hard horizontal cuts.
- **Layout Preview Toggle**: When `width >= 860.0`, an AppBar action (`toggle_layout_mode_button`) lets the user/developer toggle between dual-pane and single-pane preview in place without resizing the window.
- **Foldable Hinge Awareness**: Inspects `MediaQuery.displayFeaturesOf(context)` for vertical `DisplayFeatureType.hinge` or `DisplayFeatureType.fold` bounds to align the Left Pane and transparent hinge spacer with hardware hinges; falls back to a symmetric 50/50 split (`totalWidth / 2.0`, `seamWidth = 0.0` with no visible divider line) matching dual-screen Duo proportions (`440 x 860` per half on macOS).
- **macOS Window Defaults (`macos/Runner/MainFlutterWindow.swift`)**: Fixed non-resizable window at `880 x 860` (clamped to screen visible frame, `styleMask.remove(.resizable)`, `minSize == maxSize`), giving two exact `440 x 860` halves without stretching. Single-pane preview in the wide macOS window centers a `439px` phone column via `toggle_layout_mode_button`.


