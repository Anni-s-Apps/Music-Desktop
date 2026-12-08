import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_theme_utils.dart';
import '../../../../core/theme/app_typography.dart';

class CustomVideoSlider extends StatefulWidget {
  final double value; // 0.0 to 1.0
  final ValueChanged<double> onChanged;
  final VoidCallback? onInteractionStart;
  final VoidCallback? onInteractionEnd;
  final IconData icon;
  final String label;
  final Color? activeColor;
  final bool isForceInteracting;

  final double max;
  final int segmentCount;
  final String Function(double value)? formatValue;

  /// Boost part of the scale: pills at or above this value use [boostColor]
  /// (e.g. 1.0 on a 0-2 slider: lower half normal, upper half boost colour).
  final double? boostFrom;
  final Color? boostColor;

  const CustomVideoSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onInteractionStart,
    this.onInteractionEnd,
    required this.icon,
    required this.label,
    this.activeColor,
    this.max = 1.0,
    this.segmentCount = 16,
    this.isForceInteracting = false,
    this.formatValue,
    this.boostFrom,
    this.boostColor,
  });

  @override
  State<CustomVideoSlider> createState() => _CustomVideoSliderState();
}

class _CustomVideoSliderState extends State<CustomVideoSlider> {
  bool _isInteracting = false;
  int _lastActiveSegments = -1;

  @override
  Widget build(BuildContext context) {
    // debugPrint('[CustomVideoSlider] build | value=${widget.value} | isForceInteracting=${widget.isForceInteracting} | label=${widget.label}');
    final colorScheme = context.appColors;
    final appColors = context.appColors;
    final resolvedActiveColor = widget.activeColor ?? appColors.text.primary;
    final effectiveInteracting = _isInteracting || widget.isForceInteracting;
    final normalized = (widget.value / widget.max).clamp(0.0, 1.0);
    final activeSegments = (normalized * widget.segmentCount).round().clamp(
      0,
      widget.segmentCount,
    );

    // Provide haptic feedback when a segment changes
    if (activeSegments != _lastActiveSegments && effectiveInteracting) {
      if (_lastActiveSegments != -1) {
        HapticFeedback.selectionClick();
      }
      _lastActiveSegments = activeSegments;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Percentage label
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: appColors.cardBgColor.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: effectiveInteracting
                  ? resolvedActiveColor.withValues(alpha: 0.6)
                  : appColors.borders.subtle,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            widget.formatValue != null
                ? widget.formatValue!(widget.value)
                : '${(widget.value * 100).toInt()}%',
            style: AppTypography.outfit(
              color: appColors.textPrimaryColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 4),

        // The vertical track
        Container(
          height: 118, // Compact vertical bounds to prevent layout overflow
          width: 40,
          decoration: BoxDecoration(
            color: appColors.cardBgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: effectiveInteracting 
                  ? colorScheme.primary.withValues(alpha: 0.6)
                  : appColors.borders.subtle,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: effectiveInteracting
                    ? colorScheme.primary.withValues(alpha: 0.25)
                    : appColors.borders.subtle.withValues(alpha: 0.15),
                blurRadius: 8,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final height = constraints.maxHeight;
                return GestureDetector(
                  onTapDown: (details) {
                    setState(() => _isInteracting = true);
                    widget.onInteractionStart?.call();
                    _handleTouch(details.localPosition.dy, height);
                  },
                  onVerticalDragStart: (_) {
                    setState(() => _isInteracting = true);
                    widget.onInteractionStart?.call();
                  },
                  onVerticalDragUpdate: (details) {
                    if (!_isInteracting) setState(() => _isInteracting = true);
                    _handleTouch(details.localPosition.dy, height);
                  },
                  onVerticalDragEnd: (_) {
                    setState(() => _isInteracting = false);
                    widget.onInteractionEnd?.call();
                  },
                  onVerticalDragCancel: () {
                    setState(() => _isInteracting = false);
                    widget.onInteractionEnd?.call();
                  },
                  onTapUp: (_) {
                    setState(() => _isInteracting = false);
                    widget.onInteractionEnd?.call();
                  },
                  onTapCancel: () {
                    // 🚨 IMPORTANT: Do NOT set _isInteracting = false here.
                    // When a drag starts, onTapCancel is often called for the tap gesture.
                    // We want to keep _isInteracting = true because the drag is just beginning.
                  },
                  onLongPress: () {}, // Block parent long-press (2x speed)
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(widget.segmentCount, (index) {
                        final segmentFromBottom = widget.segmentCount - 1 - index;
                        final isActive = segmentFromBottom < activeSegments;
                        
                        // The "thumb" is the top-most active pill
                        final bool isThumb = effectiveInteracting && 
                                           activeSegments > 0 && 
                                           segmentFromBottom == activeSegments - 1;
                        
                        // Neighbors are the pills immediately above or below the thumb
                        final bool isNeighbor = effectiveInteracting && 
                                              activeSegments > 0 && 
                                              (segmentFromBottom - (activeSegments - 1)).abs() == 1;

                        final bool isBoostPill = widget.boostFrom != null &&
                            segmentFromBottom >=
                                (widget.segmentCount * widget.boostFrom! / widget.max).round();
                        final Color pillColor = isBoostPill
                            ? (widget.boostColor ?? resolvedActiveColor)
                            : resolvedActiveColor;

                        return AnimatedContainer(
                          duration: Duration(milliseconds: effectiveInteracting ? 80 : 200),
                          curve: Curves.easeOutCubic,
                          height: isThumb ? 8 : (isNeighbor ? 6 : 4),
                          width: double.infinity,
                          margin: EdgeInsets.symmetric(
                            horizontal: isThumb ? 4 : (isNeighbor ? 6 : 8),
                          ),
                          decoration: BoxDecoration(
                            color: isActive 
                                ? (isThumb && !isBoostPill ? colorScheme.primary : pillColor)
                                : appColors.borders.subtle,
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: isThumb ? [
                              BoxShadow(
                                color: resolvedActiveColor.withValues(alpha: 0.6),
                                blurRadius: 8,
                                spreadRadius: 1,
                              )
                            ] : null,
                          ),
                        );
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  void _handleTouch(double localDy, double height) {
    final double normalizedValue = (1.0 - (localDy / height)).clamp(0.0, 1.0);
    widget.onChanged(normalizedValue * widget.max);
  }
}

