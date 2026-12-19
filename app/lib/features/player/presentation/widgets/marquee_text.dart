import 'dart:async';

import 'package:flutter/material.dart';

/// Displays single-line text that gently scrolls horizontally when it overflows.
class MarqueeText extends StatefulWidget {
  const MarqueeText({
    super.key,
    required this.text,
    this.style,
    this.pauseDuration = const Duration(seconds: 2),
    this.velocity = 32.0,
    this.blankSpace = 48.0,
  });

  final String text;
  final TextStyle? style;
  final Duration pauseDuration;
  final double velocity;
  final double blankSpace;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> {
  final ScrollController _scrollController = ScrollController();
  Timer? _pauseTimer;
  double _scrollOffset = 0.0;
  double _scrollExtent = 0.0;
  bool _isOverflowing = false;
  bool _disableAnimations = false;
  int _cycleId = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScrollChanged);
  }

  void _onScrollChanged() {
    if (!mounted) return;
    final nextOffset = _scrollController.hasClients
        ? _scrollController.offset
        : 0.0;
    final wasScrolled = _scrollOffset > 1.0;
    final isScrolled = nextOffset > 1.0;
    _scrollOffset = nextOffset;
    if (wasScrolled != isScrolled) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.style != widget.style ||
        oldWidget.velocity != widget.velocity ||
        oldWidget.blankSpace != widget.blankSpace ||
        oldWidget.pauseDuration != widget.pauseDuration) {
      _resetAndRestartIfNeeded();
    }
  }

  @override
  void dispose() {
    _cancelScrolling();
    _scrollController
      ..removeListener(_onScrollChanged)
      ..dispose();
    super.dispose();
  }

  void _cancelScrolling() {
    _cycleId++;
    _pauseTimer?.cancel();
    _pauseTimer = null;
  }

  void _resetAndRestartIfNeeded() {
    _cancelScrolling();
    _scrollOffset = 0.0;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0.0);
    }
    if (_isOverflowing && !_disableAnimations) {
      _scheduleScrollCycle(_cycleId);
    }
  }

  void _scheduleScrollCycle(int cycleId) {
    _pauseTimer?.cancel();
    _pauseTimer = Timer(widget.pauseDuration, () async {
      if (!mounted ||
          cycleId != _cycleId ||
          !_isOverflowing ||
          _disableAnimations ||
          !_scrollController.hasClients ||
          _scrollExtent <= 0 ||
          widget.velocity <= 0) {
        return;
      }

      final durationMs = ((_scrollExtent / widget.velocity) * 1000).round();
      if (durationMs <= 0) return;

      await _scrollController.animateTo(
        _scrollExtent,
        duration: Duration(milliseconds: durationMs),
        curve: Curves.linear,
      );

      if (!mounted || cycleId != _cycleId || !_scrollController.hasClients) {
        return;
      }

      _scrollController.jumpTo(0.0);
      _scheduleScrollCycle(cycleId);
    });
  }

  void _syncOverflowState({
    required bool isOverflowing,
    required double scrollExtent,
    required bool disableAnimations,
  }) {
    final changed =
        isOverflowing != _isOverflowing ||
        disableAnimations != _disableAnimations ||
        (scrollExtent - _scrollExtent).abs() > 0.5;

    if (!changed) return;

    _isOverflowing = isOverflowing;
    _scrollExtent = scrollExtent;
    _disableAnimations = disableAnimations;

    if (!isOverflowing || disableAnimations) {
      _cancelScrolling();
      _scrollOffset = 0.0;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0.0);
      }
      return;
    }

    _cancelScrolling();
    _scheduleScrollCycle(_cycleId);
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(context).style
        .merge(widget.style);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: effectiveStyle),
          maxLines: 1,
          textDirection: textDirection,
          textScaler: textScaler,
        )..layout();

        final textWidth = painter.width;
        final isOverflowing =
            constraints.maxWidth.isFinite && textWidth > constraints.maxWidth;
        final scrollExtent = isOverflowing
            ? textWidth + widget.blankSpace
            : 0.0;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _syncOverflowState(
            isOverflowing: isOverflowing,
            scrollExtent: scrollExtent,
            disableAnimations: disableAnimations,
          );
        });

        if (!isOverflowing || disableAnimations) {
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: widget.style,
          );
        }

        final showLeftFade = _scrollOffset > 1.0;

        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            return LinearGradient(
              colors: [
                showLeftFade ? Colors.transparent : Colors.white,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: const [0.0, 0.06, 0.90, 1.0],
            ).createShader(bounds);
          },
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.text, maxLines: 1, style: widget.style),
                SizedBox(width: widget.blankSpace),
                Text(widget.text, maxLines: 1, style: widget.style),
              ],
            ),
          ),
        );
      },
    );
  }
}
