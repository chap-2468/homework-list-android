import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/app_models.dart';

class LiquidBackground extends StatelessWidget {
  final AppThemeConfig theme;
  final bool isDark;
  final Widget child;

  const LiquidBackground({
    super.key,
    required this.theme,
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Cached background gradient canvas (RepaintBoundary avoids repainting on scroll)
        Positioned.fill(
          child: RepaintBoundary(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDark
                            ? const [Color(0xFF0B1324), Color(0xFF0F172A)]
                            : [theme.soft, const Color(0xFFF8FAFC)],
                      ),
                    ),
                  ),
                ),
                // Top-left radial pastel blob
                Positioned(
                  top: -90,
                  left: -70,
                  child: Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          theme.primary.withValues(alpha: isDark ? 0.16 : 0.38),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Top-right radial pastel blob
                Positioned(
                  top: -50,
                  right: -80,
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          (isDark ? const Color(0xFF38BDF8) : theme.secondary)
                              .withValues(alpha: isDark ? 0.12 : 0.32),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Subtle bottom-center ambient glow
                Positioned(
                  bottom: -100,
                  left: 40,
                  right: 40,
                  child: Container(
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          (isDark ? const Color(0xFF6366F1) : const Color(0xFF38BDF8))
                              .withValues(alpha: isDark ? 0.10 : 0.16),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;
  final bool useBlur;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.borderRadius = 20,
    this.tintColor,
    this.borderColor,
    this.borderWidth = 1.2,
    this.useBlur = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = tintColor ??
        (isDark
            ? const Color(0xFF1E293B).withValues(alpha: 0.84)
            : Colors.white.withValues(alpha: 0.82));
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.90));

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tintColor != null ? fill : null,
        gradient: tintColor == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF1E293B).withValues(alpha: 0.88),
                        const Color(0xFF1E293B).withValues(alpha: 0.74),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.88),
                        Colors.white.withValues(alpha: 0.72),
                      ],
              )
            : null,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: border, width: borderWidth),
      ),
      child: child,
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: useBlur
          ? ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: inner,
              ),
            )
          : inner,
    );
  }
}

class GlassInnerBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;

  const GlassInnerBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.margin,
    this.borderRadius = 14,
    this.tintColor,
    this.borderColor,
    this.borderWidth = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = tintColor ??
        (isDark
            ? const Color(0xFF0F172A).withValues(alpha: 0.55)
            : Colors.white.withValues(alpha: 0.78));
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.90));

    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: border, width: borderWidth),
      ),
      child: child,
    );
  }
}
