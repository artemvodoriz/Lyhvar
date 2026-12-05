import 'package:flutter/material.dart';
import '../services/app_haptics.dart';
import '../services/localization_service.dart';
import 'sentence_capitalization_formatter.dart';

/// Interactive expanding comment bar used across transactions and transfers.
///
/// Features:
/// - Collapsed empty state: circular floating button (44x44) with purple outline icon (24px).
/// - Expanded editing state: smooth expansion into a full-width capsule (stadium border, height 44),
///   autofocused single-line TextField, Enter on keyboard commits without linebreaks.
/// - Confirmed state: filled purple icon, persistent capsule with the entered text and clear button.
/// - Pure gesture-driven interaction without default Material ripple/splash or shadow blotches.
/// - Responsive keyboard scroll via [Scrollable.ensureVisible].
class QuickCommentBar extends StatefulWidget {
  final String note;
  final double? maxWidth;
  final ValueChanged<String>? onNoteChanged;
  final VoidCallback? onClearNote;
  final VoidCallback? onAddNote;

  const QuickCommentBar({
    super.key,
    required this.note,
    this.maxWidth,
    this.onNoteChanged,
    this.onClearNote,
    this.onAddNote,
  });

  @override
  State<QuickCommentBar> createState() => _QuickCommentBarState();
}

class _QuickCommentBarState extends State<QuickCommentBar> with WidgetsBindingObserver {
  bool _isEditing = false;
  bool _keyboardWasOpen = false;
  late final TextEditingController _textController;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _textController = TextEditingController(text: widget.note);
    _focusNode = FocusNode();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(QuickCommentBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note != widget.note && !_isEditing) {
      _textController.text = widget.note;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    _checkKeyboardDismissed();
  }

  void _checkKeyboardDismissed() {
    final bottomInset = View.maybeOf(context)?.viewInsets.bottom ?? 0;
    if (_isEditing) {
      if (bottomInset > 0) {
        _keyboardWasOpen = true;
      } else if (_keyboardWasOpen && bottomInset == 0) {
        _keyboardWasOpen = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _isEditing) {
            _submit(_textController.text);
          }
        });
      }
    } else {
      _keyboardWasOpen = bottomInset > 0;
    }
  }

  void _handleFocusChange() {
    if (_focusNode.hasFocus) {
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted && _focusNode.hasFocus) {
          Scrollable.ensureVisible(
            context,
            alignment: 1.0,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isEditing) {
          _submit(_textController.text);
        }
      });
    }
  }

  void _startEditing() {
    AppHaptics.buttonClick();
    setState(() {
      _isEditing = true;
      _keyboardWasOpen = false;
      _textController.text = widget.note;
    });
    widget.onAddNote?.call();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  void _submit(String rawValue) {
    final clean = rawValue.replaceAll('\r', '').replaceAll('\n', ' ').trim();
    setState(() {
      _isEditing = false;
      _keyboardWasOpen = false;
    });
    _focusNode.unfocus();
    if (clean.isEmpty) {
      widget.onClearNote?.call();
      widget.onNoteChanged?.call('');
    } else {
      widget.onNoteChanged?.call(clean);
    }
  }

  void _clear() {
    AppHaptics.buttonClick();
    _textController.clear();
    setState(() {
      _isEditing = false;
      _keyboardWasOpen = false;
    });
    _focusNode.unfocus();
    widget.onClearNote?.call();
    widget.onNoteChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final currentBottomInset = MediaQuery.of(context).viewInsets.bottom;
    if (_isEditing) {
      if (currentBottomInset > 0) {
        _keyboardWasOpen = true;
      } else if (_keyboardWasOpen && currentBottomInset == 0) {
        _keyboardWasOpen = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _isEditing) {
            _submit(_textController.text);
          }
        });
      }
    } else {
      _keyboardWasOpen = currentBottomInset > 0;
    }

    final bool hasNote = widget.note.trim().isNotEmpty;
    final bool isExpanded = _isEditing || hasNote;
    const purpleColor = Color(0xFF818CF8);

    final double fullWidth = widget.maxWidth ?? 360.0;
    final double targetWidth = isExpanded ? fullWidth : 44.0;

    return Align(
      alignment: Alignment.centerLeft,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        width: targetWidth,
        height: 44.0,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: _isEditing
                ? purpleColor.withValues(alpha: 0.85)
                : (hasNote ? purpleColor.withValues(alpha: 0.5) : const Color(0xFF334155)),
            width: _isEditing || hasNote ? 1.5 : 1.0,
          ),
        ),
        child: MouseRegion(
          cursor: !isExpanded ? SystemMouseCursors.click : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: !isExpanded ? _startEditing : null,
            child: Stack(
              children: [
                // Left Icon (Centered in 44px when collapsed, left icon when expanded)
                Positioned(
                  left: 10,
                  top: 0,
                  bottom: 0,
                  width: 24,
                  child: Center(
                    child: MouseRegion(
                      cursor: isExpanded && !_isEditing ? SystemMouseCursors.click : SystemMouseCursors.basic,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: isExpanded && !_isEditing ? _startEditing : null,
                        child: Icon(
                          hasNote ? Icons.chat_bubble : Icons.chat_bubble_outline,
                          size: 22,
                          color: purpleColor,
                        ),
                      ),
                    ),
                  ),
                ),

                // Expanded content (Revealed as width animates past 44px)
                if (isExpanded)
                  Positioned(
                    left: 42,
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Row(
                      children: [
                        Expanded(
                          child: _isEditing
                              ? TextField(
                                  controller: _textController,
                                  focusNode: _focusNode,
                                  autofocus: true,
                                  maxLines: 1,
                                  textInputAction: TextInputAction.done,
                                  inputFormatters: const [SentenceCapitalizationFormatter()],
                                  maxLength: 50,
                                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                                  onChanged: (_) => setState(() {}),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'enter_comment'.tr(),
                                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                                  ),
                                  onSubmitted: _submit,
                                )
                              : MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _startEditing,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      child: Text(
                                        widget.note.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                        if (_isEditing) ...[
                          if (_textController.text.isNotEmpty)
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                key: const ValueKey('quick_comment_clear_editing'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  _textController.clear();
                                  setState(() {});
                                },
                                child: const Padding(
                                  padding: EdgeInsets.all(6.0),
                                  child: Icon(Icons.close, size: 16, color: Colors.white38),
                                ),
                              ),
                            ),
                          const SizedBox(width: 4),
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              key: const ValueKey('quick_comment_check'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _submit(_textController.text),
                              child: const Padding(
                                padding: EdgeInsets.all(6.0),
                                child: Icon(Icons.check, size: 20, color: purpleColor),
                              ),
                            ),
                          ),
                        ] else if (hasNote) ...[
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              key: const ValueKey('quick_comment_clear_confirmed'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _clear,
                              child: const Padding(
                                padding: EdgeInsets.all(6.0),
                                child: Icon(Icons.close, size: 16, color: Colors.white38),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
