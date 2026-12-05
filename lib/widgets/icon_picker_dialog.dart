import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import '../models/custom_svg_icon.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';
import 'confirm_delete_dialog.dart';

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

  List<IconItem> get _filteredIcons {
    if (_selectedCategory == 'Всі') {
      return IconCatalog.icons;
    }
    return IconCatalog.getByCategory(_selectedCategory);
  }

  Future<void> _showAddSvgDialog(String clipboardContent) async {
    await showDialog(
      context: context,
      builder: (dlgCtx) => _AddCustomSvgDialog(
        previewColor: widget.previewColor,
        repository: widget.repository,
        initialContent: clipboardContent,
        onIconCreated: (newIcon) {
          if (mounted) {
            setState(() {
              _selectedIconId = newIcon.id;
              _selectedCategory = IconCatalog.catCustomSvg;
            });
          }
        },
      ),
    );
  }

  Future<void> _confirmDeleteSvg(String iconId, String iconName) async {
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_svg_icon_confirm'.tr(),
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
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        final categories = ['Всі', IconCatalog.catCustomSvg, ...IconCatalog.categories];
        final displayIcons = _filteredIcons;
        final isCustomSection = _selectedCategory == IconCatalog.catCustomSvg;
        final totalCount = isCustomSection ? (1 + displayIcons.length) : displayIcons.length;

        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF334155), width: 1),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          title: Center(
            child: Text(
              'select_icon'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          content: SizedBox(
            width: 580,
            height: 480,
            child: Column(
              children: [
                // Horizontal Category Tabs
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = categories[index];
                      final isSelected = _selectedCategory == cat;
                      final isCustomTab = cat == IconCatalog.catCustomSvg;

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => setState(() => _selectedCategory = cat),
                          borderRadius: BorderRadius.circular(10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? widget.previewColor.withValues(alpha: 0.18)
                                  : const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? widget.previewColor
                                    : (isCustomTab
                                        ? Colors.amberAccent.withValues(alpha: 0.4)
                                        : const Color(0xFF334155)),
                                width: isSelected ? 1.5 : 1.0,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: widget.previewColor.withValues(alpha: 0.35),
                                        blurRadius: 8,
                                        spreadRadius: 0.5,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isCustomTab) ...[
                                    Icon(
                                      TablerIcons.sparkles,
                                      size: 14,
                                      color: isSelected ? Colors.white : Colors.amberAccent,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    cat.tr(),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                      color: isSelected
                                          ? Colors.white
                                          : (isCustomTab ? Colors.amberAccent : Colors.white70),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),

                // Grid of icons without labels
                Expanded(
                  child: totalCount == 0
                      ? Center(
                          child: Text(
                            'nothing_found'.tr(),
                            style: const TextStyle(color: Colors.white54, fontSize: 13),
                          ),
                        )
                      : GridView.builder(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 5,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 0.95,
                          ),
                          itemCount: totalCount,
                          itemBuilder: (context, index) {
                            if (isCustomSection && index == 0) {
                              return Tooltip(
                                message: 'add_svg_icon'.tr(),
                                child: InkWell(
                                  onTap: () => _showAddSvgDialog(''),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: widget.previewColor.withValues(alpha: 0.6),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Center(
                                      child: Icon(
                                        TablerIcons.plus,
                                        size: 32,
                                        color: widget.previewColor,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }

                            final item = isCustomSection ? displayIcons[index - 1] : displayIcons[index];
                            final isSelected = item.id == _selectedIconId;
                            final isSvg = item.isSvg || IconCatalog.isCustomSvg(item.id);

                            return Stack(
                              children: [
                                Positioned.fill(
                                  child: InkWell(
                                    onTap: () {
                                      setState(() => _selectedIconId = item.id);
                                    },
                                    onDoubleTap: () {
                                      setState(() => _selectedIconId = item.id);
                                      Navigator.pop(context, item.id);
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 150),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? widget.previewColor.withValues(alpha: 0.2)
                                            : const Color(0xFF0F172A),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: isSelected
                                              ? widget.previewColor
                                              : const Color(0xFF334155),
                                          width: isSelected ? 2 : 1,
                                        ),
                                      ),
                                      child: Center(
                                        child: AppIcon(
                                          iconId: item.id,
                                          size: 32,
                                          color: isSelected ? widget.previewColor : Colors.white70,
                                        ),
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
                                          color: Colors.red.withValues(alpha: 0.7),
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
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () => Navigator.pop(context),
              child: Text(
                'cancel'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.previewColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: _selectedIconId != null
                  ? () => Navigator.pop(context, _selectedIconId)
                  : null,
              child: Text(
                'select'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Modal dialog for adding a custom SVG icon from URL or direct SVG code.
class _AddCustomSvgDialog extends StatefulWidget {
  final Color previewColor;
  final IBudgetRepository? repository;
  final String initialContent;
  final ValueChanged<CustomSvgIcon> onIconCreated;

  const _AddCustomSvgDialog({
    required this.previewColor,
    required this.repository,
    required this.initialContent,
    required this.onIconCreated,
  });

  @override
  State<_AddCustomSvgDialog> createState() => _AddCustomSvgDialogState();
}

class _AddCustomSvgDialogState extends State<_AddCustomSvgDialog>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _svgController;
  late final AnimationController _blinkController;
  late final Animation<double> _blinkAnimation;

  String? _currentSvg;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _svgController = TextEditingController();

    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _blinkAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.2).chain(CurveTween(curve: Curves.easeInOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 0.2, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeIn)), weight: 25),
    ]).animate(_blinkController);

    if (widget.initialContent.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _processInput(widget.initialContent);
      });
    }
  }

  @override
  void dispose() {
    _svgController.dispose();
    _blinkController.dispose();
    super.dispose();
  }

  void _triggerError() {
    if (!mounted) return;
    setState(() {
      _currentSvg = null;
      _svgController.clear();
      _isLoading = false;
    });
    _blinkController.forward(from: 0.0);
  }

  Future<void> _processInput(String input) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      _triggerError();
      return;
    }

    _svgController.text = trimmed;

    final isUrl = CustomSvgIcon.isUrlOrAddress(trimmed) ||
        CustomSvgIcon.extractHrefUrl(trimmed) != null;

    if (isUrl) {
      setState(() {
        _isLoading = true;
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
          if (cleaned != null && cleaned.isNotEmpty) {
            if (mounted) {
              setState(() {
                _currentSvg = cleaned;
                _isLoading = false;
              });
            }
            return;
          }
        }
        _triggerError();
      } catch (_) {
        _triggerError();
      }
    } else {
      final cleaned = CustomSvgIcon.sanitizeSvg(trimmed);
      if (cleaned != null && cleaned.isNotEmpty) {
        setState(() {
          _currentSvg = cleaned;
          _isLoading = false;
        });
      } else {
        _triggerError();
      }
    }
  }

  Future<void> _handlePaste() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text?.trim() ?? '';
      if (text.isNotEmpty) {
        await _processInput(text);
      } else {
        _triggerError();
      }
    } catch (_) {
      _triggerError();
    }
  }

  Future<void> _saveIcon() async {
    if (_currentSvg == null) {
      final text = _svgController.text.trim();
      if (text.isNotEmpty) {
        await _processInput(text);
        if (_currentSvg == null) return;
      } else {
        _triggerError();
        return;
      }
    }

    final title = CustomSvgIcon.extractTitle(_currentSvg!) ??
        (CustomSvgIcon.isUrlOrAddress(_svgController.text.trim())
            ? CustomSvgIcon.extractNameFromUrlOrPath(_svgController.text.trim())
            : null);
    final name = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : 'SVG ${DateTime.now().millisecondsSinceEpoch}';
    final id = CustomSvgIcon.generateId('$name ${DateTime.now().millisecondsSinceEpoch}');

    final newIcon = CustomSvgIcon(
      id: id,
      name: name,
      category: IconCatalog.catCustomSvg,
      svgString: _currentSvg!,
      tags: const [],
    );

    IconCatalog.addCustomIcon(newIcon);
    if (widget.repository != null) {
      await widget.repository!.saveCustomIcons(IconCatalog.allCustomIcons);
    }

    widget.onIconCreated(newIcon);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF334155), width: 1),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      title: Center(
        child: Text(
          'add_svg_icon'.tr(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Preview box with gentle red blink on error
            AnimatedBuilder(
              animation: _blinkAnimation,
              builder: (context, child) {
                final t = _blinkAnimation.value;
                final bg = t > 0
                    ? Color.lerp(const Color(0xFF0F172A), const Color(0xFFEF4444).withValues(alpha: 0.18), t)
                    : const Color(0xFF0F172A);
                final borderColor = t > 0
                    ? Color.lerp(_currentSvg != null ? widget.previewColor : const Color(0xFF334155), const Color(0xFFEF4444).withValues(alpha: 0.85), t)!
                    : (_currentSvg != null ? widget.previewColor : const Color(0xFF334155));

                return Container(
                  width: 80,
                  height: 80,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: borderColor,
                      width: (_currentSvg != null || t > 0) ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: _isLoading
                        ? SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: widget.previewColor,
                            ),
                          )
                        : (_currentSvg != null
                            ? SvgPicture.string(
                                _currentSvg!,
                                width: 44,
                                height: 44,
                                fit: BoxFit.contain,
                                colorFilter: ColorFilter.mode(widget.previewColor, BlendMode.srcIn),
                              )
                            : const Icon(
                                TablerIcons.file_upload,
                                color: Colors.white38,
                                size: 32,
                              )),
                  ),
                );
              },
            ),

            // Input field with single "Вставити" button
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _svgController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    onChanged: (val) {
                      if (_currentSvg != null) {
                        setState(() {
                          _currentSvg = null;
                        });
                      }
                    },
                    onSubmitted: (val) => _processInput(val),
                    decoration: InputDecoration(
                      hintText: 'svg_input_hint'.tr(),
                      hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFF334155)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFF334155)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: widget.previewColor, width: 1.5),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.previewColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    minimumSize: const Size(96, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: _isLoading ? null : _handlePaste,
                  child: Text(
                    'paste'.tr(),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF334155),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            minimumSize: const Size(110, 42),
          ),
          onPressed: () => Navigator.pop(context),
          child: Text(
            'cancel'.tr(),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.previewColor,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            minimumSize: const Size(110, 42),
          ),
          onPressed: _saveIcon,
          child: Text(
            'save'.tr(),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
