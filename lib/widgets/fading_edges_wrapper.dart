import 'package:flutter/material.dart';

/// A wrapper around a scrollable child that renders smooth non-blocking fade gradients
/// at the top and bottom edges with dynamic height expansion (20px to 64px) synchronized with scroll.
///
/// Uses lightweight [IgnorePointer] gradient overlays instead of [ShaderMask] so
/// scrolling never triggers full-viewport offscreen `saveLayer` passes on mobile GPUs.
class FadingEdgesWrapper extends StatefulWidget {
  final Widget child;
  final ScrollController scrollController;
  final double minHeight;
  final double maxHeight;
  final double scrollRange;
  final Color fadeColor;
  final bool useAlphaMask;

  const FadingEdgesWrapper({
    super.key,
    required this.child,
    required this.scrollController,
    this.minHeight = 20.0,
    this.maxHeight = 64.0,
    this.scrollRange = 64.0,
    this.fadeColor = const Color(0xFF171A24),
    this.useAlphaMask = false,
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
    if (widget.useAlphaMask) {
      return NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.metrics.axis == Axis.vertical) {
            _updateMetrics();
          }
          return false;
        },
        child: ValueListenableBuilder<double>(
          valueListenable: _topHeight,
          builder: (context, topH, _) {
            return ValueListenableBuilder<double>(
              valueListenable: _bottomHeight,
              builder: (context, bottomH, _) {
                return ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (Rect bounds) {
                    final h = bounds.height <= 0 ? 1.0 : bounds.height;
                    final topStop = (topH / h).clamp(0.0, 0.45);
                    final bottomStop = (1.0 - (bottomH / h)).clamp(0.55, 1.0);
                    return LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const [
                        Color(0x00FFFFFF),
                        Color(0xFFFFFFFF),
                        Color(0xFFFFFFFF),
                        Color(0x00FFFFFF),
                      ],
                      stops: [
                        0.0,
                        topStop,
                        bottomStop,
                        1.0,
                      ],
                    ).createShader(bounds);
                  },
                  child: widget.child,
                );
              },
            );
          },
        ),
      );
    }

    final transparentFade = widget.fadeColor.withValues(alpha: 0.0);
    final midOpaque = widget.fadeColor.withValues(alpha: 0.70);
    final softOpaque = widget.fadeColor.withValues(alpha: 0.25);

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis == Axis.vertical) {
          _updateMetrics();
        }
        return false;
      },
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _topHeight,
                builder: (context, height, _) {
                  if (height <= 0) return const SizedBox.shrink();
                  return Container(
                    height: height,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          widget.fadeColor,
                          midOpaque,
                          softOpaque,
                          transparentFade,
                        ],
                        stops: const [0.0, 0.35, 0.75, 1.0],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _bottomHeight,
                builder: (context, height, _) {
                  if (height <= 0) return const SizedBox.shrink();
                  return Container(
                    height: height,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          widget.fadeColor,
                          midOpaque,
                          softOpaque,
                          transparentFade,
                        ],
                        stops: const [0.0, 0.35, 0.75, 1.0],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

