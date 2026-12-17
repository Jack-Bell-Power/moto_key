
import 'package:flutter/cupertino.dart';

class SlideAction extends StatefulWidget {
  const SlideAction({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.isOn,
    required this.onCompleted,
  });

  final String title;
  final IconData icon;
  final Color color;
  final bool isOn;
  final VoidCallback onCompleted;

  @override
  State<SlideAction> createState() => _SlideActionState();
}

class _SlideActionState extends State<SlideAction> {
  double _dragOffset = 0;

  static const double _height = 48;
  static const double _padding = 4;
  static const double _thumbSize = _height - _padding * 2;

  static const Color _red = Color(0xFFFF3B30);
  static const Color _lightBlue = Color(0xFFF0F5FF);
  static const Color _lightRed = Color(0xFFFFEDEC);

  void _onDragUpdate(DragUpdateDetails details, double maxOffset) {
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dx)
          .clamp(0.0, maxOffset)
          .toDouble();
    });
  }

  void _onDragEnd(double maxOffset) {
    final double progress = maxOffset <= 0 ? 0 : _dragOffset / maxOffset;

    final bool targetState = progress >= 0.75
        ? true
        : progress <= 0.25
            ? false
            : widget.isOn;

    setState(() {
      _dragOffset = targetState ? maxOffset : 0;
    });

    if (targetState != widget.isOn) {
      widget.onCompleted();
    }
  }

  @override
  void didUpdateWidget(covariant SlideAction oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.isOn != widget.isOn) {
      _dragOffset = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxOffset =
            (constraints.maxWidth - _thumbSize - _padding * 2)
                .clamp(0.0, double.infinity)
                .toDouble();

        final double dragOffset = widget.isOn
            ? maxOffset
            : _dragOffset.clamp(0.0, maxOffset).toDouble();

        final Color activeColor = widget.isOn ? _red : widget.color;
        final Color trackColor = widget.isOn ? _lightRed : _lightBlue;

        return Container(
          height: _height,
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Stack(
            children: [
              Center(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: activeColor,
                  ),
                ),
              ),
              Positioned(
                left: _padding + dragOffset,
                top: _padding,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) =>
                      _onDragUpdate(details, maxOffset),
                  onHorizontalDragEnd: (_) => _onDragEnd(maxOffset),
                  child: Container(
                    width: _thumbSize,
                    height: _thumbSize,
                    decoration: BoxDecoration(
                      color: activeColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      widget.icon,
                      color: CupertinoColors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
