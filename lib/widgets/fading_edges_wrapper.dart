import 'package:flutter/material.dart';

/// A wrapper around a scrollable child that renders smooth non-blocking fade gradients
/// at the top and bottom edges with dynamic height expansion (20px to 64px) synchronized with scroll.
class FadingEdgesWrapper extends StatefulWidget {
  final Widget child;
  final ScrollController scrollController;
  final double minHeight;
  final double maxHeight;
  final double scrollRange;

  const FadingEdgesWrapper({
    super.key,
    required this.child,
    required this.scrollController,
    this.minHeight = 20.0,
    this.maxHeight = 64.0,
    this.scrollRange = 64.0,
  });

  @override
  State<FadingEdgesWrapper> createState() => _FadingEdgesWrapperState();
}

class _FadingEdgesWrapperState extends State<FadingEdgesWrapper> {
  late final ValueNotifier<double> _topHeight;
  late final ValueNotifier<double> _bottomHeight;

  @override
  void initState() {
    super.initState();
    _topHeight = ValueNotifier<double>(widget.minHeight);
    _bottomHeight = ValueNotifier<double>(widget.maxHeight);
    widget.scrollController.addListener(_updateMetrics);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateMetrics());
  }

  @override
  void didUpdateWidget(covariant FadingEdgesWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_updateMetrics);
      widget.scrollController.addListener(_updateMetrics);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateMetrics());
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_updateMetrics);
    _topHeight.dispose();
    _bottomHeight.dispose();
    super.dispose();
  }

  void _updateMetrics() {
    if (!mounted || !widget.scrollController.hasClients) return;
    final pos = widget.scrollController.position;
    final maxScroll = pos.maxScrollExtent;
    final offset = pos.pixels;

    double topH = widget.minHeight;
    double bottomH = widget.maxHeight;

    if (maxScroll > 0) {
      final effectiveRange = maxScroll < widget.scrollRange ? maxScroll : widget.scrollRange;

      // Top height: 20px at top, expanding smoothly up to 64px as user scrolls down
      final double tTop = (offset / effectiveRange).clamp(0.0, 1.0);
      topH = widget.minHeight + (widget.maxHeight - widget.minHeight) * tTop;

      // Bottom height: 64px away from bottom, shrinking smoothly to 20px at the very bottom
      final double remaining = maxScroll - offset;
      final double tBottom = (remaining / effectiveRange).clamp(0.0, 1.0);
      bottomH = widget.minHeight + (widget.maxHeight - widget.minHeight) * tBottom;
    } else {
      topH = widget.minHeight;
      bottomH = widget.minHeight;
    }

    if ((_topHeight.value - topH).abs() > 0.1) {
      _topHeight.value = topH;
    }
    if ((_bottomHeight.value - bottomH).abs() > 0.1) {
      _bottomHeight.value = bottomH;
    }
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis == Axis.vertical) {
          _updateMetrics();
        }
        return false;
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([_topHeight, _bottomHeight]),
        child: widget.child,
        builder: (context, child) {
          return ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => _buildEdgeMask(bounds),
            child: child,
          );
        },
      ),
    );
  }

  /// Vertical alpha mask: transparent at the very edges, fully opaque in the middle.
  /// Opacity curve matches: 0 -> 0.3 -> 0.75 -> 1.
  Shader _buildEdgeMask(Rect bounds) {
    final h = bounds.height;
    if (h <= 0) {
      return const LinearGradient(colors: [Colors.white, Colors.white]).createShader(bounds);
    }
    final top = (_topHeight.value / h).clamp(0.0, 0.5);
    final bottom = (_bottomHeight.value / h).clamp(0.0, 0.5);
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: const [
        Color(0x00FFFFFF),
        Color(0x4DFFFFFF),
        Color(0xBFFFFFFF),
        Color(0xFFFFFFFF),
        Color(0xFFFFFFFF),
        Color(0xBFFFFFFF),
        Color(0x4DFFFFFF),
        Color(0x00FFFFFF),
      ],
      stops: [
        0.0,
        top * 0.35,
        top * 0.75,
        top,
        1.0 - bottom,
        1.0 - bottom * 0.75,
        1.0 - bottom * 0.35,
        1.0,
      ],
    ).createShader(bounds);
  }
}

