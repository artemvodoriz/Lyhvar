# Lyhvar — UI & iOS / Duo Dual-Screen Ideas

Backlog of UI/UX concepts for the dual-pane layout (macOS / iPadOS / iPhone Duo). To be prioritized after resolving layout and polish across secondary screens (`AccountsScreen`, `CategoriesScreen`, `ChartsScreen`, `ExportScreen`).

---

## 1. Left Pane Empty Space (Home Mode)

In dual-pane `AppShellMode.home`, when the user has 3 or fewer accounts, there is unused vertical space between the accounts grid and the bottom action buttons.

### Option A: "Month Pulse" — Expense Donut + Top Categories *(Recommended)*
- Compact card matching the VFD / dark anodized aesthetic:
  - Left side: mini expense donut chart for the active month (`_currentBudget`).
  - Right side: top 4–5 expense categories with color icons, totals, and percentages.
- Works reactively off in-memory `_currentBudget` with zero extra SQLite queries.
- Optional compact mode switch on the card: **Expenses by Category** vs **Business & Tax Summary** (when `BusinessFeatureService` is enabled).

### Option B: Monthly Activity Heatmap Calendar + Day Summary
- Compact Monday–Sunday calendar grid for the current month where cell intensity reflects daily spending/income activity.
- Tapping a day filters or highlights that day's transactions in the Right Pane feed.

### Option C: Quick Transaction Presets + Expanded Accounts Grid
- Show up to 6 accounts (2 rows) by default in dual-pane mode.
- Display 4–6 one-tap quick presets for frequent expenses (e.g., Coffee, Groceries, Transit) below the accounts grid.

---

## 2. Secondary Screens Dual-Pane Adaptation
- **`AccountsScreen`**: Left pane for category tabs & account list; right pane for live account details, all-time credit progress, or inline edit form.
- **`CategoriesScreen`**: Left pane for parent categories; right pane for subcategory grid & refactoring actions.
- **`ChartsScreen`**: Left pane for annual multi-line trend; right pane for monthly donut breakdown & category drill-down.
- **`ExportScreen`**: Left pane for period/format selection; right pane for live export preview / backup inspection.
