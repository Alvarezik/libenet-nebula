import 'package:flutter/material.dart';
import 'package:libenet_nebula/core/config/app_fonts.dart';
import 'package:libenet_nebula/core/config/libenet_palette.dart';

class NebulaStartupScreen extends StatefulWidget {
  const NebulaStartupScreen({super.key, this.statusText});

  final String? statusText;

  @override
  State<NebulaStartupScreen> createState() => _NebulaStartupScreenState();
}

class _NebulaStartupScreenState extends State<NebulaStartupScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  late final Animation<double> _fade = CurvedAnimation(
    parent: _entrance,
    curve: Curves.easeOutCubic,
  );

  @override
  void initState() {
    super.initState();
    _entrance.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && !_entrance.isCompleted) {
      _entrance.value = 1.0;
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final bg = isDark ? LibeNetPalette.voidBlack : cs.surface;

    return Scaffold(
      backgroundColor: bg,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: FadeTransition(
              opacity: disableMotion ? kAlwaysCompleteAnimation : _fade,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: isDark
                            ? LibeNetPalette.midnight
                            : cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withAlpha(20)
                              : cs.outlineVariant.withAlpha(90),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(isDark ? 36 : 12),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                          BoxShadow(
                            color: Colors.black.withAlpha(isDark ? 64 : 20),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Image.asset(
                        'assets/libenet.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'LibeNet Nebula',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: displayFontOf(context),
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        height: 1.15,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 16),
                    RepaintBoundary(
                      child: SizedBox(
                        width: 112,
                        height: 2,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: disableMotion
                              ? ColoredBox(color: cs.primary)
                              : LinearProgressIndicator(
                                  minHeight: 2,
                                  backgroundColor: cs.onSurface.withAlpha(24),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    cs.primary,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    if (widget.statusText != null &&
                        widget.statusText!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        widget.statusText!,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Text(
                  'LibeNet Pulse',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.4,
                    color: cs.onSurfaceVariant.withAlpha(140),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
