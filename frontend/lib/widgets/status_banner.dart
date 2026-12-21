import 'dart:ui';
import 'package:flutter/material.dart';

class StatusBanner extends StatefulWidget {
  final String? errorMessage;
  final String? successMessage;
  final VoidCallback? onDismiss;

  const StatusBanner({
    super.key,
    this.errorMessage,
    this.successMessage,
    this.onDismiss,
  });

  @override
  State<StatusBanner> createState() => _StatusBannerState();
}

class _StatusBannerState extends State<StatusBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _scaleAnimation;

  static const Color neon = Color(0xFFB6FF5C);
  static const Color errorColor = Color(0xFFFF7777);

  bool get isError => widget.errorMessage != null;

  String? get message => widget.errorMessage ?? widget.successMessage;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _scaleAnimation = Tween<double>(
      begin: 0.96,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    if (message != null) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant StatusBanner oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (message != null &&
        oldWidget.errorMessage == null &&
        oldWidget.successMessage == null) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _animatedIcon(Color color, bool error) {
    return Container(
      height: 40,
      width: 40,
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) {
          return ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        child: Icon(
          error
              ? Icons.error_outline_rounded
              : Icons.check_circle_outline_rounded,
          key: ValueKey(error),
          color: color,
          size: 23,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (message == null) {
      return const SizedBox.shrink();
    }

    final color = isError ? errorColor : neon;

    final bgColor = isError ? const Color(0xFF2B1215) : const Color(0xFF122618);

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: bgColor.withOpacity(0.90),
                    borderRadius: BorderRadius.circular(19),
                    border: Border.all(
                      color: color.withOpacity(0.35),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withOpacity(0.07),
                        blurRadius: 22,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _animatedIcon(color, isError),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isError ? 'Something went wrong' : 'Success',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                letterSpacing: 0.3,
                              ),
                            ),

                            const SizedBox(height: 4),

                            SelectableText(
                              message!,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.85),
                                fontSize: 12.5,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (widget.onDismiss != null) ...[
                        const SizedBox(width: 6),

                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: widget.onDismiss,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Icon(
                                Icons.close_rounded,
                                size: 19,
                                color: color.withOpacity(0.8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
