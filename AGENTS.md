# UI Standardization & Architectural Rules

## 1. UI Standardization & Consistency
- **Unified Patterns Over Ad-Hoc Solutions**: Never invent a new mechanism or animation technique for a component when a proven, established pattern already exists in a sister screen.
- **Sister Screens Parity**: Screens with similar interaction models (such as `AccountsScreen`, `CategoriesScreen`, and future tabbed modules) must share:
  - Tab navigation: `FolderTabsBar` coupled with `TabBarView`.
  - Tooltips disabled on folder tabs (`showTooltips: false`) to prevent unwanted desktop hover popups.
  - Reactive state propagation: Notify the shell via `onTabChanged?.call(index)` immediately so parent bottom bars update seamlessly.
  - Standalone bottom button: Standard `DecoratedBox` + `ElevatedButton` + `ButtonDotGrid` pattern without ad-hoc `AnimatedContainer` or `AnimatedSwitcher` wrappers that conflict with tab transitions.
  - Embedded bottom button: Pure reactive color & icon mapping in `PersistentAnimatedBottomBar` (`lib/widgets/persistent_bottom_bar.dart`) without separate conflicting `AnimationController` ticker state machines.

## 2. Before Implementing or Modifying UI
- Always inspect how existing, working screens in the app implement the exact same behavior (e.g. check `accounts_screen.dart` when modifying `categories_screen.dart` or vice versa).
- Do not add ad-hoc `AnimationController`s to interpolate colors across tab switches when standard reactive rebuilds provide instant, glitch-free transitions.

## 3. Living Documentation (Technical, Design & UI Decisions)
- **Always Maintain Decision Docs**: Keep dedicated, up-to-date documentation for:
  - Implemented features & capabilities: `docs/FEATURES.md`
  - Technical & architectural decisions: `docs/TECH_DECISIONS.md`
  - Design decisions & visual tokens: `docs/DESIGN_DECISIONS.md`
  - UI behavior & interaction decisions: `docs/UI_DECISIONS.md`
- **Verify Before Changing**: Before implementing or modifying any feature, architecture, or UI component, always read and cross-check against `AGENTS.md`, `docs/FEATURES.md`, `docs/DESIGN_DECISIONS.md`, `docs/TECH_DECISIONS.md`, and `docs/UI_DECISIONS.md`.
- **Update After Changing**: Whenever any code, architecture, design token, or UI behavior is added or modified, always update the corresponding document(s) in the same task so they never drift from the actual codebase.

