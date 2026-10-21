import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import '../models/custom_svg_icon.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import 'app_icon.dart';

/// Convenient helper function for displaying the IconPickerDialog.
Future<String?> showIconPickerDialog(
  BuildContext context, {
  String? initialIconId,
  String? selectedIconName,
  Color? previewColor,
  String? selectedColorHex,
  IBudgetRepository? repository,
}) {
  final iconId = selectedIconName ?? initialIconId;
  final color = previewColor ??
      (selectedColorHex != null
          ? ColorCatalog.fromHex(selectedColorHex)
          : const Color(0xFF6366F1));

  return IconPickerDialog.show(
    context,
    initialIconId: iconId,
    previewColor: color,
    repository: repository,
  );
}

/// Modal dialog for browsing, filtering and selecting a vector icon or importing custom SVGs.
class IconPickerDialog extends StatefulWidget {
  final String? initialIconId;
  final Color previewColor;
  final IBudgetRepository? repository;

  const IconPickerDialog({
    super.key,
    this.initialIconId,
    this.previewColor = const Color(0xFF6366F1),
    this.repository,
  });

  static Future<String?> show(
    BuildContext context, {
    String? initialIconId,
    Color previewColor = const Color(0xFF6366F1),
    IBudgetRepository? repository,
  }) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => IconPickerDialog(
        initialIconId: initialIconId,
        previewColor: previewColor,
        repository: repository,
      ),
    );
  }

  @override
  State<IconPickerDialog> createState() => _IconPickerDialogState();
}

class _IconPickerDialogState extends State<IconPickerDialog> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'Всі';
  String? _selectedIconId;

  @override
  void initState() {
    super.initState();
    _selectedIconId = widget.initialIconId;
    _ensureCustomIconsLoaded();
  }

  Future<void> _ensureCustomIconsLoaded() async {
    if (widget.repository != null && IconCatalog.allCustomIcons.isEmpty) {
      final loaded = await widget.repository!.loadCustomIcons();
      if (loaded.isNotEmpty) {
        IconCatalog.registerCustomIcons(loaded);
        if (mounted) setState(() {});
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<IconItem> get _filteredIcons {
    List<IconItem> list = IconCatalog.icons;
    if (_selectedCategory != 'Всі') {
      list = IconCatalog.getByCategory(_selectedCategory);
    }
    final q = _searchController.text.trim();
    if (q.isNotEmpty) {
      final queryLower = q.toLowerCase();
      list = list.where((i) {
        return i.id.toLowerCase().contains(queryLower) ||
            i.name.toLowerCase().contains(queryLower) ||
            i.tags.any((t) => t.toLowerCase().contains(queryLower));
      }).toList();
    }
    return list;
  }

  /// Opens the dialog to add a new custom SVG icon from clipboard or manual entry.
  Future<void> _handlePasteSvg() async {
    String initialContent = '';
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      initialContent = clipboardData?.text?.trim() ?? '';
    } catch (_) {}

    if (!mounted) return;
    await _showAddSvgDialog(initialContent);
  }

  Future<void> _showAddSvgDialog(String clipboardContent) async {
    final isInitialAddress = CustomSvgIcon.isUrlOrAddress(clipboardContent) ||
        CustomSvgIcon.extractHrefUrl(clipboardContent) != null;

    final sanitizedInitial = !isInitialAddress ? CustomSvgIcon.sanitizeSvg(clipboardContent) : null;
    final suggestedTitle = sanitizedInitial != null
        ? CustomSvgIcon.extractTitle(sanitizedInitial)
        : (isInitialAddress ? CustomSvgIcon.extractNameFromUrlOrPath(clipboardContent) : null);

    final nameController = TextEditingController(text: suggestedTitle ?? '');
    final svgController = TextEditingController(text: sanitizedInitial ?? clipboardContent);
    final tagsController = TextEditingController();
    String category = IconCatalog.catCustomSvg;
    String? currentSvg = sanitizedInitial;
    String? validationError;
    bool isLoading = false;
    bool isStrokeMode = false;
    bool initialFetchTriggered = false;

    if (currentSvg != null && currentSvg.contains('fill="none"') && currentSvg.contains('stroke=')) {
      isStrokeMode = true;
    }

    final availableCategories = [
      IconCatalog.catCustomSvg,
      ...IconCatalog.categories,
    ];

    await showDialog(
      context: context,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (context, setDlgState) {
            Future<void> fetchFromAddress(String address) async {
              final trimmed = address.trim();
              if (trimmed.isEmpty) return;

              setDlgState(() {
                isLoading = true;
                validationError = null;
              });

              try {
                String? fetched;
                if (widget.repository != null) {
                  fetched = await widget.repository!.fetchSvgFromAddress(trimmed);
                } else if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
                  final res = await http.get(Uri.parse(trimmed));
                  if (res.statusCode == 200) {
                    fetched = res.body;
                  }
                }

                if (fetched != null && fetched.isNotEmpty) {
                  final cleaned = CustomSvgIcon.sanitizeSvg(fetched);
                  if (cleaned != null) {
                    final title = CustomSvgIcon.extractTitle(cleaned) ?? CustomSvgIcon.extractNameFromUrlOrPath(trimmed);
                    setDlgState(() {
                      currentSvg = cleaned;
                      svgController.text = cleaned;
                      if (nameController.text.trim().isEmpty) {
                        nameController.text = title;
                      }
                      isStrokeMode = cleaned.contains('fill="none"') && cleaned.contains('stroke=');
                      validationError = null;
                    });
                  } else {
                    setDlgState(() {
                      validationError = 'Отриманий вміст не є коректним SVG';
                    });
                  }
                } else {
                  setDlgState(() {
                    validationError = 'Не вдалося завантажити SVG за адресою. Перевірте посилання або інтернет.';
                  });
                }
              } catch (e) {
                setDlgState(() {
                  validationError = 'Помилка під час завантаження: $e';
                });
              } finally {
                setDlgState(() => isLoading = false);
              }
            }

            if (isInitialAddress && !initialFetchTriggered) {
              initialFetchTriggered = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                fetchFromAddress(clipboardContent);
              });
            }

            void updatePreview(String text) {
              final trimmed = text.trim();
              if (CustomSvgIcon.isUrlOrAddress(trimmed) || CustomSvgIcon.extractHrefUrl(trimmed) != null) {
                setDlgState(() {
                  validationError = null;
                });
                return;
              }

              final cleaned = CustomSvgIcon.sanitizeSvg(trimmed);
              setDlgState(() {
                currentSvg = cleaned;
                if (trimmed.isNotEmpty && cleaned == null) {
                  validationError = 'Вставте коректний код SVG, <path>, координати або посилання на файл';
                } else {
                  validationError = null;
                  if (cleaned != null && nameController.text.trim().isEmpty) {
                    final title = CustomSvgIcon.extractTitle(cleaned);
                    if (title != null) nameController.text = title;
                  }
                }
              });
            }

            final isUrlInput = CustomSvgIcon.isUrlOrAddress(svgController.text) ||
                CustomSvgIcon.extractHrefUrl(svgController.text) != null;

            return AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFF334155), width: 1),
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              title: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: widget.previewColor.withOpacity(0.2),
                    radius: 18,
                    child: Icon(TablerIcons.file_code, color: widget.previewColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Додати SVG іконку',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(dlgCtx),
                  ),
                ],
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Preview Box
                      Center(
                        child: Container(
                          width: 80,
                          height: 80,
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: currentSvg != null ? widget.previewColor : const Color(0xFF334155),
                              width: currentSvg != null ? 2 : 1,
                            ),
                          ),
                          child: Center(
                            child: isLoading
                                ? SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: widget.previewColor,
                                    ),
                                  )
                                : (currentSvg != null
                                    ? SvgPicture.string(
                                        currentSvg!,
                                        width: 44,
                                        height: 44,
                                        fit: BoxFit.contain,
                                        colorFilter: ColorFilter.mode(widget.previewColor, BlendMode.srcIn),
                                        placeholderBuilder: (_) => Icon(
                                          TablerIcons.sparkles,
                                          color: widget.previewColor,
                                          size: 36,
                                        ),
                                      )
                                    : const Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(TablerIcons.file_upload, color: Colors.white38, size: 28),
                                          SizedBox(height: 4),
                                          Text('SVG прев\'ю', style: TextStyle(color: Colors.white38, fontSize: 10)),
                                        ],
                                      )),
                          ),
                        ),
                      ),

                      // Style Mode Chips (Fill vs Stroke)
                      if (currentSvg != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ChoiceChip(
                                label: const Text('Заливка (Fill)', style: TextStyle(fontSize: 11)),
                                selected: !isStrokeMode,
                                selectedColor: widget.previewColor.withOpacity(0.3),
                                backgroundColor: const Color(0xFF0F172A),
                                side: BorderSide(
                                  color: !isStrokeMode ? widget.previewColor : const Color(0xFF334155),
                                ),
                                onSelected: (val) {
                                  if (val && currentSvg != null) {
                                    setDlgState(() {
                                      isStrokeMode = false;
                                      final updated = CustomSvgIcon.applyStyleMode(currentSvg!, isStroke: false);
                                      currentSvg = updated;
                                      svgController.text = updated;
                                    });
                                  }
                                },
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('Контур (Stroke)', style: TextStyle(fontSize: 11)),
                                selected: isStrokeMode,
                                selectedColor: widget.previewColor.withOpacity(0.3),
                                backgroundColor: const Color(0xFF0F172A),
                                side: BorderSide(
                                  color: isStrokeMode ? widget.previewColor : const Color(0xFF334155),
                                ),
                                onSelected: (val) {
                                  if (val && currentSvg != null) {
                                    setDlgState(() {
                                      isStrokeMode = true;
                                      final updated = CustomSvgIcon.applyStyleMode(currentSvg!, isStroke: true);
                                      currentSvg = updated;
                                      svgController.text = updated;
                                    });
                                  }
                                },
                              ),
                            ],
                          ),
                        ),

                      if (validationError != null)
                        Container(
                          padding: const EdgeInsets.all(8),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                          ),
                          child: Text(
                            validationError!,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                          ),
                        ),

                      // Name field
                      TextField(
                        controller: nameController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'Назва іконки *',
                          labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                          hintText: 'наприклад: Monobank, Spotify, Квитки',
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFF334155)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Category dropdown
                      DropdownButtonFormField<String>(
                        value: category,
                        dropdownColor: const Color(0xFF1E293B),
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'Категорія',
                          labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFF334155)),
                          ),
                        ),
                        items: availableCategories.map((c) {
                          return DropdownMenuItem<String>(
                            value: c,
                            child: Text(c, style: const TextStyle(color: Colors.white)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setDlgState(() => category = val);
                        },
                      ),
                      const SizedBox(height: 12),

                      // Search tags
                      TextField(
                        controller: tagsController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: 'Теги для пошуку (через кому)',
                          labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                          hintText: 'банк, картка, бонуси',
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFF334155)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // SVG Input with Actions
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Адреса (URL) або код SVG:',
                            style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          Row(
                            children: [
                              if (isUrlInput)
                                TextButton.icon(
                                  icon: const Icon(TablerIcons.download, size: 14),
                                  label: const Text('Завантажити', style: TextStyle(fontSize: 12)),
                                  onPressed: isLoading ? null : () => fetchFromAddress(svgController.text),
                                ),
                              TextButton.icon(
                                icon: const Icon(TablerIcons.clipboard, size: 14),
                                label: const Text('Вставити', style: TextStyle(fontSize: 12)),
                                onPressed: () async {
                                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                                  final txt = data?.text?.trim() ?? '';
                                  if (txt.isNotEmpty) {
                                    svgController.text = txt;
                                    if (CustomSvgIcon.isUrlOrAddress(txt) || CustomSvgIcon.extractHrefUrl(txt) != null) {
                                      await fetchFromAddress(txt);
                                    } else {
                                      updatePreview(txt);
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextField(
                        controller: svgController,
                        maxLines: 4,
                        style: const TextStyle(color: Colors.white70, fontSize: 11, fontFamily: 'monospace'),
                        onChanged: updatePreview,
                        decoration: InputDecoration(
                          hintText: 'Вставте https://.../icon.svg, шлях до файлу або <svg>...</svg>',
                          hintStyle: const TextStyle(color: Colors.white24, fontSize: 11),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFF334155)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dlgCtx),
                  child: const Text('Скасувати'),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.previewColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(TablerIcons.check, size: 16),
                  label: const Text('Зберегти іконку'),
                  onPressed: () async {
                    var rawSvg = svgController.text.trim();

                    // If user entered a URL and hasn't fetched it yet, do it now
                    if (currentSvg == null &&
                        (CustomSvgIcon.isUrlOrAddress(rawSvg) || CustomSvgIcon.extractHrefUrl(rawSvg) != null)) {
                      await fetchFromAddress(rawSvg);
                      rawSvg = svgController.text.trim();
                    }

                    final sanitized = CustomSvgIcon.sanitizeSvg(rawSvg) ?? currentSvg;
                    if (sanitized == null) {
                      setDlgState(() {
                        validationError = 'Будь ласка, вкажіть дійсну адресу SVG або коректний код';
                      });
                      return;
                    }

                    final name = nameController.text.trim();
                    if (name.isEmpty) {
                      setDlgState(() {
                        validationError = 'Вкажіть назву для іконки';
                      });
                      return;
                    }

                    final tags = tagsController.text
                        .split(',')
                        .map((e) => e.trim().toLowerCase())
                        .where((e) => e.isNotEmpty)
                        .toList();

                    final id = CustomSvgIcon.generateId(name);
                    final newIcon = CustomSvgIcon(
                      id: id,
                      name: name,
                      category: category,
                      svgString: sanitized,
                      tags: tags,
                    );

                    IconCatalog.addCustomIcon(newIcon);
                    if (widget.repository != null) {
                      await widget.repository!.saveCustomIcons(IconCatalog.allCustomIcons);
                    }

                    if (mounted) {
                      setState(() {
                        _selectedIconId = newIcon.id;
                        _selectedCategory = category;
                      });
                    }

                    Navigator.pop(dlgCtx);

                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: Text('SVG іконку "$name" успішно додано!'),
                        duration: const Duration(seconds: 2),
                        backgroundColor: const Color(0xFF10B981),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteSvg(String iconId, String iconName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF334155)),
        ),
        title: const Text('Видалити SVG іконку?', style: TextStyle(color: Colors.white, fontSize: 16)),
        content: Text(
          'Ви впевнені, що хочете видалити "$iconName"?',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Скасувати'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Видалити'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      IconCatalog.removeCustomIcon(iconId);
      if (widget.repository != null) {
        await widget.repository!.saveCustomIcons(IconCatalog.allCustomIcons);
      }
      if (_selectedIconId == iconId) {
        _selectedIconId = null;
      }
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ['Всі', IconCatalog.catCustomSvg, ...IconCatalog.categories];
    final displayIcons = _filteredIcons;

    return AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF334155), width: 1),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      title: Row(
        children: [
          CircleAvatar(
            backgroundColor: widget.previewColor.withOpacity(0.2),
            radius: 18,
            child: AppIcon(
              iconId: _selectedIconId,
              color: widget.previewColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Оберіть іконку',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.previewColor.withOpacity(0.2),
              foregroundColor: widget.previewColor,
              elevation: 0,
              side: BorderSide(color: widget.previewColor.withOpacity(0.5)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(TablerIcons.clipboard_plus, size: 16),
            label: const Text('Вставити SVG', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            onPressed: _handlePasteSvg,
          ),
          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white70),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      content: SizedBox(
        width: 580,
        height: 500,
        child: Column(
          children: [
            // Search input
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search, size: 20, color: Colors.white54),
                hintText: 'Пошук іконки (наприклад: картка, їжа, авто, дім...)',
                hintStyle: const TextStyle(fontSize: 13, color: Colors.white38),
                isDense: true,
                filled: true,
                fillColor: const Color(0xFF0F172A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF334155)),
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18, color: Colors.white54),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),

            // Horizontal Categories (Emoji-style + "Мої SVG")
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final cat = categories[index];
                  final isSelected = _selectedCategory == cat;
                  final isCustomTab = cat == IconCatalog.catCustomSvg;

                  return ChoiceChip(
                    avatar: isCustomTab
                        ? Icon(
                            TablerIcons.sparkles,
                            size: 14,
                            color: isSelected ? Colors.white : Colors.amberAccent,
                          )
                        : null,
                    label: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected
                            ? Colors.white
                            : (isCustomTab ? Colors.amberAccent : Colors.white70),
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: const Color(0xFF6366F1),
                    backgroundColor: const Color(0xFF0F172A),
                    side: BorderSide(
                      color: isSelected
                          ? const Color(0xFF818CF8)
                          : (isCustomTab ? Colors.amberAccent.withOpacity(0.5) : const Color(0xFF334155)),
                    ),
                    onSelected: (val) {
                      if (val) setState(() => _selectedCategory = cat);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),

            // Grid of icons
            Expanded(
              child: displayIcons.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _selectedCategory == IconCatalog.catCustomSvg
                                ? TablerIcons.file_upload
                                : TablerIcons.search_off,
                            color: Colors.white38,
                            size: 40,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _selectedCategory == IconCatalog.catCustomSvg
                                ? 'Ще немає доданих SVG іконок'
                                : 'Нічого не знайдено',
                            style: const TextStyle(color: Colors.white54, fontSize: 13),
                          ),
                          if (_selectedCategory == IconCatalog.catCustomSvg) ...[
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: widget.previewColor,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(TablerIcons.clipboard_plus, size: 16),
                              label: const Text('Вставити перший SVG з буфера'),
                              onPressed: _handlePasteSvg,
                            ),
                          ],
                        ],
                      ),
                    )
                  : GridView.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 5,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 0.95,
                      ),
                      itemCount: displayIcons.length,
                      itemBuilder: (context, index) {
                        final item = displayIcons[index];
                        final isSelected = item.id == _selectedIconId;
                        final isSvg = item.isSvg || IconCatalog.isCustomSvg(item.id);

                        return Stack(
                          children: [
                            Positioned.fill(
                              child: InkWell(
                                onTap: () {
                                  setState(() => _selectedIconId = item.id);
                                  Navigator.pop(context, item.id);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? widget.previewColor.withOpacity(0.2)
                                        : const Color(0xFF0F172A),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected
                                          ? widget.previewColor
                                          : const Color(0xFF334155),
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      AppIcon(
                                        iconId: item.id,
                                        size: 26,
                                        color: isSelected ? widget.previewColor : Colors.white70,
                                      ),
                                      const SizedBox(height: 4),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                        child: Text(
                                          item.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: isSelected ? Colors.white : Colors.white54,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (isSvg)
                              Positioned(
                                top: 2,
                                right: 2,
                                child: InkWell(
                                  onTap: () => _confirmDeleteSvg(item.id, item.name),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: Colors.red.withOpacity(0.7),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      size: 10,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Скасувати'),
        ),
        if (_selectedIconId != null)
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.previewColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, _selectedIconId),
            child: const Text('Обрати'),
          ),
      ],
    );
  }
}
