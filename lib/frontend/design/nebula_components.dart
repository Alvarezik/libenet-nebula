import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'nebula_design_tokens.dart';
import '../widgets/liquid_glass.dart';

/// Quiet, content-first surfaces. Glass is opt-in; normal screens use no blur,
/// gradient, glow or shadow. This also avoids a backdrop-filter per list row.
class NebulaPanel extends StatelessWidget {
  const NebulaPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.highlight = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = NebulaDesignTokens.of(context);
    final reduce = t.reduceEffects || MediaQuery.of(context).disableAnimations;
    final useBlur = t.glass && !reduce && t.glassBlur > 0;
    final radius = BorderRadius.circular(t.cardRadius.clamp(4.0, 24.0).toDouble());
    final panel = Material(
      color: (highlight ? t.panelElevated : t.panel)
          .withValues(alpha: t.surfaceOpacity),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: highlight ? t.accent : t.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(padding: padding * t.spacingScale, child: child),
      ),
    );
    if (!useBlur) return panel;
    if (LiquidGlass.isSupported) {
      return RepaintBoundary(child: LiquidGlassSurface(
        borderRadius: radius,
        tint: Colors.transparent,
        blurSigma: t.glassBlur,
        child: panel,
      ));
    }
    return RepaintBoundary(child: ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: t.glassBlur, sigmaY: t.glassBlur),
        child: panel,
      ),
    ));
  }
}

/// A list row, not a dashboard card. The icon indicates a function rather
/// than acting as ornament; secondary copy is one line whenever possible.
class NebulaFeatureCard extends StatelessWidget {
  const NebulaFeatureCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = NebulaDesignTokens.of(context);
    return Semantics(
      button: true,
      label: '$title. $description',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 17),
            child: Row(children: [
              SizedBox(width: 38, child: Icon(icon, color: t.muted, size: 21)),
              const SizedBox(width: 10),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, height: 1.3,
                      fontWeight: FontWeight.w600, color: t.foreground)),
                  const SizedBox(height: 3),
                  Text(description, maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, height: 1.35,
                      color: t.muted)),
                ],
              )),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 20, color: t.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Editorial opening block: typography first, one accent rule, no hero artwork.
class NebulaHeroPanel extends StatelessWidget {
  const NebulaHeroPanel({
    super.key,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = NebulaDesignTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('LIBENET  /  NEBULA', style: TextStyle(
          fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w600,
          color: t.muted)),
        const SizedBox(height: 16),
        Text(title, style: TextStyle(
          fontSize: 28, height: 1.12,
          fontWeight: FontWeight.w600, color: t.foreground)),
        const SizedBox(height: 10),
        Text(subtitle, style: TextStyle(
          fontSize: 14, height: 1.48, color: t.muted)),
        if (action != null) ...[
          const SizedBox(height: 14),
          action!,
        ],
        const SizedBox(height: 22),
        Container(height: 1, color: t.border),
      ]),
    );
  }
}
