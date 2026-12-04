import 'package:flutter/material.dart';

/// A "slide to unlock" style control: drag the knob from left to right
/// to the end of the track to confirm. Released early, it springs back.
class SlideToConfirm extends StatefulWidget {
  final String label;
  final VoidCallback onConfirmed;
  final double height;

  const SlideToConfirm({
    Key? key,
    required this.label,
    required this.onConfirmed,
    this.height = 52,
  }) : super(key: key);

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm>
    with SingleTickerProviderStateMixin {
  static const double _confirmFraction = 0.95;
  double _dx = 0;
  bool _confirmed = false;
  late final AnimationController _returnController;
  Animation<double>? _returnAnimation;

  @override
  void initState() {
    super.initState();
    _returnController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 250))
      ..addListener(() {
        final a = _returnAnimation;
        if (a != null) setState(() => _dx = a.value);
      });
  }

  @override
  void dispose() {
    _returnController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = widget.height;
    const padding = 4.0;
    final knob = h - padding * 2;
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
      final maxDx = (width - knob - padding * 2).clamp(0.0, double.infinity);
      final progress = maxDx == 0 ? 0.0 : (_dx / maxDx).clamp(0.0, 1.0);
      return Container(
        width: width,
        height: h,
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withOpacity(0.12),
          borderRadius: BorderRadius.circular(h / 2),
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned.fill(
              child: Center(
                child: Opacity(
                  opacity: (1 - progress * 1.5).clamp(0.0, 1.0),
                  child: Padding(
                    padding: EdgeInsets.only(left: knob),
                    child: Text(
                      '${widget.label}  ››',
                      style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: padding + _dx,
              child: GestureDetector(
                key: const ValueKey('slide_to_confirm_knob'),
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => _returnController.stop(),
                onHorizontalDragUpdate: (d) {
                  if (_confirmed) return;
                  setState(() => _dx = (_dx + d.delta.dx).clamp(0.0, maxDx));
                },
                onHorizontalDragEnd: (_) => _onDragEnd(maxDx),
                onHorizontalDragCancel: () => _onDragEnd(maxDx),
                child: Container(
                  width: knob,
                  height: knob,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.arrow_forward,
                      color: theme.colorScheme.onPrimary),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  void _onDragEnd(double maxDx) {
    if (_confirmed) return;
    if (maxDx > 0 && _dx >= maxDx * _confirmFraction) {
      _confirmed = true;
      setState(() => _dx = maxDx);
      widget.onConfirmed();
      return;
    }
    _returnAnimation = Tween<double>(begin: _dx, end: 0).animate(
        CurvedAnimation(parent: _returnController, curve: Curves.easeOut));
    _returnController.forward(from: 0);
  }
}
