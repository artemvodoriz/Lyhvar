# 🎨 Дизайн-система Lyhvar (Lyhvar Design System & UI Guide)

Цей документ є єдиним обов'язковим джерелом стандартів інтерфейсу (Single Source of Truth) для додатку **Lyhvar**. Будь-які нові екрани, діалогові вікна, форми та кнопки **повинні строго слідувати цим правилам**, щоб зберегти цілісність, впізнаваність та преміальний вигляд додатку.

---

## 1. 🌈 Кольорова палітра (Color Palette)

Додаток використовує палітру темного інженерно-авіаційного стилю (Dark Slate / Neon Glow):

| Елемент | HEX | Опис / Застосування |
| :--- | :--- | :--- |
| **Основний фон екрану** | `#0A0F1D` | Глибокий темно-синій фон додатку |
| **Поверхня карток / Модальні вікна** | `#1E293B` | `Card`, `AlertDialog`, панелі введення |
| **Поля введення (Input background)** | `#0F172A` | Поглиблені поля `TextField` |
| **Розділювачі та контури** | `#334155` | Рамки карток, обводки, кнопки «Скасувати» |
| **Неактивні контури** | `Colors.white12` | Тонкі рамки неактивних полів |
| **Текст основний** | `Colors.white` | Заголовки, введений текст, кнопки |
| **Текст другорядний** | `Colors.white70` | Підписи, коментарі |
| **Текст приглушений / Hint** | `Colors.white38` | Плейсхолдери, неактивні іконки |

### Семантичні акценти:
* 🟢 **Дохід / Зберегти / Створити:** `#10B981` (Emerald Green).
* 🔴 **Витрата / Видалити / Скинути:** `#EF4444` (Red Rose) / `#F87171`.
* 💼 **Бізнес / Податки / Трансфери / Info:** `#38BDF8` (Sky Cyan) або `#10B981` (активний бізнес-перемикач).
* 💳 **Кредитні рахунки / Активи AfA / Увага:** `#F59E0B` (Warm Amber).
* 💬 **Коментарі / Нотатки:** `#818CF8` (Soft Indigo).
* 🔘 **Кнопка «Скасувати» (Neutral Action):** `#334155` (Slate Gray) з білим текстом.

---

## 2. 🪟 Стандарт діалогових вікон (Modal Dialogs Standard)

Усі спливні вікна (`AlertDialog`) додатку **мають бути оформлені за єдиним шаблоном**:

### Базові параметри вікна:
* `backgroundColor: const Color(0xFF1E293B)`
* `shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))`
* `titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12)`
* `contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8)`
* `actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16)`
* `actionsAlignment: MainAxisAlignment.center`

### Заголовок (`title`):
* **Завжди центрований:**
```dart
title: Center(
  child: Text(
    'title'.tr(),
    textAlign: TextAlign.center,
    style: const TextStyle(
      color: Colors.white,
      fontWeight: FontWeight.bold,
      fontSize: 18,
    ),
  ),
),
```

### Кнопки дій (`actions`) — Строго симетричні:
Заборонено використовувати `TextButton` або несиметричні випадкові кнопки. Завжди використовуються дві кнопки `ElevatedButton` однакового розміру:
1. **Кнопка відхилення («Скасувати»):**
   * `backgroundColor: const Color(0xFF334155)`
   * `foregroundColor: Colors.white`
   * `minimumSize: const Size(110, 42)`
   * `shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))`
   * `elevation: 0`
   * `style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)`
2. **Кнопка підтвердження («Зберегти» / «Створити» / «Видалити»):**
   * `backgroundColor: primaryColor` (`#10B981` для збереження, `#EF4444` для видалення, `#38BDF8` для бізнесу, `#F59E0B` для кредитів/активів)
   * `foregroundColor: Colors.white`
   * `minimumSize: const Size(110, 42)`
   * `shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))`
   * `elevation: 0`
   * `style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)`

> [!IMPORTANT]
> Для спрощення розробки використовуйте стандартизований хелпер **`AppDialog.primaryButton`** та **`AppDialog.cancelButton`** із `lib/widgets/app_dialog.dart`.

---

## 3. ✍️ Стандарт полів введення (Input Fields Standard)

Усі текстові поля всередині діалогових вікон та форм налаштовуються так:

```dart
TextField(
  controller: controller,
  style: const TextStyle(color: Colors.white, fontSize: 15),
  decoration: InputDecoration(
    hintText: 'hint'.tr(),
    hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
    filled: true,
    fillColor: const Color(0xFF0F172A),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Colors.white12),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Colors.white12),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5), // або акцентний колір
    ),
  ),
)
```

---

## 4. 🎛 Інтерактивні перемикачі (Custom Controls)

### Перемикач «Для бізнесу» (`CustomBusinessSwitch`):
* Розмір капсули: `44×24 px`, скруглення `12 px`.
* **Вимкнено:** напівпрозорий червоний фон (`#EF4444` alpha 0.16) з червоною обводкою та круглою кнопкою-обідком ліворуч.
* **Увімкнено:** плавний рух праворуч (240 мс), перехід у смарагдово-зелений колір (`#10B981`) з м'яким свіченням.

### Вибір відсотків / чіпи (`ChoiceChip`):
* `visualDensity: const VisualDensity(horizontal: -3, vertical: -3)`
* `materialTapTargetSize: MaterialTapTargetSize.shrinkWrap`
* `padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0)`
* Активний стан: фон `#10B981` (alpha 0.25), обводка `#10B981`, текст `#10B981`.
* Неактивний стан: фон `#0F172A`, обводка `#334155`, текст `Colors.white70`.

---

## 5. 📐 Вирівнювання та відступи (Geometry & Alignment)

* **Іконки у формах:** кожен рядок (`Row`) обов'язково розміщує іконку в контейнері `SizedBox(width: 24, height: 24, child: Center(child: ...))`.
* **Відступ між іконкою та текстом:** рівно `12 px` (`const SizedBox(width: 12)`).
* **Горизонтальний відступ рядків:** однаковий для всіх рядків картки (`horizontal: 6 px`).
* **Порядок блоків транзакції:**
  1. Рахунок (Account)
  2. Категорія / Підкатегорія (Category)
  3. Для бізнесу (Business)
  4. Коментар (Comment, якщо присутній)

