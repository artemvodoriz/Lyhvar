# Design Decisions & Visual Tokens (Lyhvar)

Single Source of Truth for visual tokens, colors, modal dialogs, input fields, controls, and geometry in **Lyhvar**.

---

## 1. Color Palette (Dark Slate / Neon Glow)

| Element | HEX / Token | Usage |
| :--- | :--- | :--- |
| **Primary App Background** | `#0A0F1D` | Deep dark-blue base background |
| **Lower Metal Panel (Feed / Bottom)** | `#171A24` | `MetalBackground.deepMetal` solid lower surface |
| **Header Backdrop Presets** | `wallpaper1.webp` / `wallpaper2.webp` | `ThemeService.currentTheme` upper-zone non-tiled header backdrop |
| **Upper Metal Panel Illumination** | `#282F3E` → `#202431` | `MetalBackground.topLight` / `displayZone` subtle gradient |
| **Card / Modal Surface** | `#1E293B` | `Card`, `AlertDialog`, input panels |
| **Input Field Background** | `#0F172A` | Recessed `TextField` surfaces |
| **Borders & Dividers** | `#334155` | Card borders, outlines, "Cancel" buttons |
| **Inactive Borders** | `Colors.white12` | Thin inactive field borders |
| **Primary Text** | `Colors.white` | Titles, entered text, primary labels |
| **Secondary Text** | `Colors.white70` | Captions, comments |
| **Muted Text / Hint** | `Colors.white38` | Placeholders, inactive icons |

### Semantic Accents
- **Income / Save / Create:** `#10B981` (Emerald Green)
- **Expense / Delete / Reset:** `#EF4444` (Red Rose) / `#F87171`
- **Business / Taxes / Transfers / Info:** `#38BDF8` (Sky Cyan), `#3B82F6` (Transfer Blue), or `#10B981` (active business switch)
- **Credit Accounts / AfA Assets / Warning:** `#F59E0B` (Warm Amber)
- **Comments / Notes:** `#818CF8` (Soft Indigo)
- **Neutral Action ("Cancel"):** `#334155` (Slate Gray) with white text

---

## 2. Modal Dialogs Standard (`AlertDialog` / `AppDialog`)

Use `AppDialog.primaryButton` and `AppDialog.cancelButton` from `lib/widgets/app_dialog.dart`.

### Base Dialog Geometry
- `backgroundColor: const Color(0xFF1E293B)`
- `shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))`
- `titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12)`
- `contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8)`
- `actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16)`
- `actionsAlignment: MainAxisAlignment.center`

### Title
- Always centered, bold, `fontSize: 18`, `color: Colors.white`.

### Symmetrical Action Buttons
- Never use `TextButton` or asymmetrical buttons. Always use two equal-sized `ElevatedButton`s (`minimumSize: const Size(110, 42)`, `borderRadius: 10`, `elevation: 0`, `fontWeight: FontWeight.w600`):
  1. **Cancel:** `#334155` background, white text.
  2. **Confirm:** semantic `primaryColor` (`#10B981` save, `#EF4444` delete, `#38BDF8` business, `#F59E0B` credit/assets) with white text.

---

## 3. Input Fields Standard (`TextField`)

- `style: const TextStyle(color: Colors.white, fontSize: 15)`
- `hintStyle: const TextStyle(color: Colors.white38, fontSize: 14)`
- `filled: true`, `fillColor: const Color(0xFF0F172A)`
- `contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12)`
- `border` / `enabledBorder`: `OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white12))`
- `focusedBorder`: `OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5))` (or screen's semantic accent color)

---

## 4. Custom Controls

### Business Switch (`CustomBusinessSwitch`)
- Capsule size: `44×24 px`, border radius `12 px`.
- **Off:** semi-transparent red background (`#EF4444` alpha `0.16`) with red border and circular knob on the left.
- **On:** smooth `240 ms` transition to the right, emerald green (`#10B981`) with soft glow.

### Percentage / Filter Chips (`ChoiceChip`)
- `visualDensity: const VisualDensity(horizontal: -3, vertical: -3)`
- `materialTapTargetSize: MaterialTapTargetSize.shrinkWrap`
- `padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0)`
- **Active:** `#10B981` (alpha `0.25`) fill, `#10B981` border, `#10B981` text.
- **Inactive:** `#0F172A` fill, `#334155` border, `Colors.white70` text.

---

## 5. Geometry & Alignment

- **Form Row Icons:** always wrapped in `SizedBox(width: 24, height: 24, child: Center(child: ...))`.
- **Icon-to-Text Spacing:** `const SizedBox(width: 12)`.
- **Row Horizontal Padding:** consistent `horizontal: 6 px` across card rows.
- **Transaction Block Order:**
  1. Account
  2. Category / Subcategory
  3. Business toggle
  4. Comment (when present)
- **VFD Display Card:**
  - Inner padding: `const EdgeInsets.fromLTRB(16.0, 25.0, 16.0, 15.0)`
  - Gap between main VFD digits and subline: `const SizedBox(height: 14)`
