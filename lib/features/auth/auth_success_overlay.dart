import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

enum AuthSuccessKind { login, signup }

class AuthSuccessEvent {
  final AuthSuccessKind kind;
  final String firstName;
  final int id;

  const AuthSuccessEvent({
    required this.kind,
    required this.firstName,
    required this.id,
  });
}

/// Smooth animated celebration overlay shown immediately after a successful
/// Login or Account Creation before revealing the live Vaaknow Home Feed.
class AuthSuccessOverlay extends StatefulWidget {
  final AuthSuccessEvent event;
  final VoidCallback onFinished;

  const AuthSuccessOverlay({
    super.key,
    required this.event,
    required this.onFinished,
  });

  @override
  State<AuthSuccessOverlay> createState() => _AuthSuccessOverlayState();
}

class _AuthSuccessOverlayState extends State<AuthSuccessOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _entryCtrl;
  late final AnimationController _burstCtrl;
  late final AnimationController _progressCtrl;
  Timer? _autoDismissTimer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();

    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1950),
    );

    _entryCtrl.forward();
    _burstCtrl.forward();
    _progressCtrl.forward();

    _autoDismissTimer = Timer(const Duration(milliseconds: 1950), _dismiss);
  }

  Future<void> _dismiss() async {
    if (_closing || !mounted) return;
    _closing = true;
    _autoDismissTimer?.cancel();
    await _entryCtrl.reverse();
    if (mounted) widget.onFinished();
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _entryCtrl.dispose();
    _burstCtrl.dispose();
    _progressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSignup = widget.event.kind == AuthSuccessKind.signup;
    final name = widget.event.firstName.trim();
    final greetingName = name.isNotEmpty ? name : 'Friend';

    final primary = isSignup
        ? const Color(0xFF16A34A)
        : const Color(0xFF1877F2);
    final secondary = isSignup
        ? const Color(0xFF22C55E)
        : const Color(0xFF38BDF8);
    final title = isSignup
        ? 'Account Created!'
        : 'Welcome Back, $greetingName!';
    final subtitle = isSignup
        ? 'Welcome to Vaaknow, $greetingName!\nYour safe student space is ready.'
        : 'You logged in successfully.\nTaking you to your safe feed...';

    return AnimatedBuilder(
      animation: _entryCtrl,
      builder: (context, child) {
        final fade = CurvedAnimation(
          parent: _entryCtrl,
          curve: Curves.easeOutCubic,
        ).value;
        final cardScale = 0.86 +
            (0.14 *
                CurvedAnimation(
                  parent: _entryCtrl,
                  curve: Curves.easeOutBack,
                ).value);

        return IgnorePointer(
          ignoring: _closing,
          child: GestureDetector(
            onTap: _dismiss,
            child: Container(
              color: const Color(0xFF0A192F).withValues(alpha: 0.48 * fade),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Opacity(
                opacity: fade.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: cardScale,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: primary.withValues(alpha: 0.16),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.18),
                blurRadius: 40,
                spreadRadius: -4,
                offset: const Offset(0, 18),
              ),
              BoxShadow(
                color: primary.withValues(alpha: 0.16),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Animated celebration ring + sparkle burst + bouncing badge
              SizedBox(
                width: 120,
                height: 120,
                child: AnimatedBuilder(
                  animation: _burstCtrl,
                  builder: (context, _) {
                    final t = _burstCtrl.value;
                    final badgeScale = Curves.elasticOut.transform(
                      (t / 0.72).clamp(0.0, 1.0),
                    );
                    final ringProgress = Curves.easeOutCubic.transform(t);

                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(120, 120),
                          painter: _SuccessSparklePainter(
                            progress: ringProgress,
                            primary: primary,
                            secondary: secondary,
                          ),
                        ),
                        // Expanding soft halo ring
                        Container(
                          width: 68 + (34 * ringProgress),
                          height: 68 + (34 * ringProgress),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: primary.withValues(
                              alpha: 0.16 * (1 - ringProgress),
                            ),
                          ),
                        ),
                        // Crisp gradient check badge
                        Transform.scale(
                          scale: badgeScale,
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [secondary, primary],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withValues(alpha: 0.36),
                                  blurRadius: 18,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),

              // Vaaknow mini brand pill
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/app_icon.png',
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 5),
                    RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                        children: [
                          TextSpan(
                            text: 'Vaak',
                            style: TextStyle(color: Color(0xFF1A2F4F)),
                          ),
                          TextSpan(
                            text: 'now.',
                            style: TextStyle(color: Color(0xFFF59E0B)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF132B4C),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 7),

              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.48,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 20),

              // Smooth auto-redirect progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 4.5,
                  width: double.infinity,
                  color: const Color(0xFFE8EEF5),
                  child: AnimatedBuilder(
                    animation: _progressCtrl,
                    builder: (context, _) {
                      return FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: _progressCtrl.value.clamp(0.0, 1.0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [secondary, primary],
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuccessSparklePainter extends CustomPainter {
  final double progress;
  final Color primary;
  final Color secondary;

  const _SuccessSparklePainter({
    required this.progress,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final colors = [
      primary,
      secondary,
      const Color(0xFFF59E0B),
      const Color(0xFFEC4899),
      const Color(0xFF8B5CF6),
      const Color(0xFF10B981),
    ];

    final fade = (1.0 - (progress * 0.85)).clamp(0.0, 1.0);
    if (fade <= 0.02) return;

    const count = 10;
    for (var i = 0; i < count; i++) {
      final angle = (i * 2 * math.pi / count) - math.pi / 2;
      final dist = 34.0 + (26.0 * progress) + (i.isEven ? 4 : -2);
      final dotCenter = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      final radius = (i.isEven ? 4.2 : 2.8) * (1.0 - progress * 0.45);
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: 0.9 * fade);
      canvas.drawCircle(dotCenter, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SuccessSparklePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
