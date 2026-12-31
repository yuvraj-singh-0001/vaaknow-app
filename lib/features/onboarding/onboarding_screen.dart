import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class _OnboardingSlide {
  final String imagePath;
  final String title;
  final String subtitle;

  const _OnboardingSlide({
    required this.imagePath,
    required this.title,
    required this.subtitle,
  });
}

/// Flagship student-first onboarding screen shown right after the splash video.
/// Matches the crisp icy-white shield brand aesthetic with soft layered shadows,
/// subtle floating motion, 3 interactive swipeable slides, and a Student Safety
/// Guidelines bottom sheet.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onGetStarted;

  const OnboardingScreen({
    super.key,
    required this.onGetStarted,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      imagePath: 'assets/images/onboarding_safe_space.jpg',
      title: 'Safe Social Space\nfor Students',
      subtitle:
          'Connect with classmates, share creative ideas, and chat safely in a 100% moderated student community.',
    ),
    _OnboardingSlide(
      imagePath: 'assets/images/onboarding_share_ideas.jpg',
      title: 'Share Creative Ideas\n& Short Reels',
      subtitle:
          'Post Chirps, Stories, and fun Reels with smart moderation that keeps your feed positive and inspiring.',
    ),
    _OnboardingSlide(
      imagePath: 'assets/images/onboarding_safe_chat.jpg',
      title: 'Chat Safely with\nYour Classmates',
      subtitle:
          'Build trusted Mitra friendships and chat in real time inside a protected, student-first space.',
    ),
  ];

  static const Color _navy = Color(0xFF1A2F4F);
  static const Color _amber = Color(0xFFF59E0B);
  static const Color _primaryBlue = Color(0xFF1877F2);
  static const Color _primaryBlueLight = Color(0xFF2889FF);
  static const Color _subtitleColor = Color(0xFF5A697E);
  static const Color _footerColor = Color(0xFF8A97A8);

  final PageController _pageCtrl = PageController();
  late final AnimationController _floatCtrl;
  Timer? _autoSlideTimer;
  bool _userDragging = false;
  int _currentIndex = 0;
  bool _buttonPressed = false;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);
    _startAutoSlide();
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(milliseconds: 3200), (_) {
      if (!mounted || _userDragging || !_pageCtrl.hasClients) return;
      final next = (_currentIndex + 1) % _slides.length;
      _pageCtrl.animateToPage(
        next,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Precache all 3 illustrations so swiping feels instantaneous
    for (final slide in _slides) {
      precacheImage(AssetImage(slide.imagePath), context);
    }
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _pageCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }

  void _showSafetyGuidelines() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: _primaryBlue,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Student Safety Guidelines',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _guidelineRow(
                  icon: Icons.shield_outlined,
                  color: const Color(0xFF1877F2),
                  title: '100% Moderated Community',
                  desc:
                      'Automated safety checks and our 3-strike policy protect students from harmful language and spam.',
                ),
                _guidelineRow(
                  icon: Icons.favorite_outline_rounded,
                  color: const Color(0xFFEF4444),
                  title: 'Respect & Kindness',
                  desc:
                      'No bullying, harassment, or unkind remarks. Celebrate creativity and support classmates.',
                ),
                _guidelineRow(
                  icon: Icons.lock_outline_rounded,
                  color: const Color(0xFFF59E0B),
                  title: 'Privacy First',
                  desc:
                      'Never share passwords, home addresses, or private phone numbers in public posts or chats.',
                ),
                _guidelineRow(
                  icon: Icons.timer_outlined,
                  color: const Color(0xFF16A34A),
                  title: 'Healthy Screen Time',
                  desc:
                      'Built-in daily usage balance helps students stay focused on studies, hobbies, and rest.',
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: _primaryBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Got it',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _guidelineRow({
    required IconData icon,
    required Color color,
    required String title,
    required String desc,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: _navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: _subtitleColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderLogo() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: _navy.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Image.asset(
              'assets/images/app_icon.png',
              height: 36,
              width: 36,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 9),
          RichText(
            text: const TextSpan(
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7,
              ),
              children: [
                TextSpan(text: 'Vaak', style: TextStyle(color: _navy)),
                TextSpan(text: 'now.', style: TextStyle(color: _amber)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIllustrationCard(String imagePath, double size) {
    return AnimatedBuilder(
      animation: _floatCtrl,
      builder: (context, child) {
        final wave = math.sin(_floatCtrl.value * math.pi);
        final dy = -4.5 * wave;
        final shadowScale = 1.0 - (0.045 * wave);
        final shadowOpacity = 0.17 - (0.03 * wave);

        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Soft ambient sky-blue aura behind the shield for depth
              Container(
                width: size * 0.72,
                height: size * 0.72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF60A5FA).withValues(alpha: 0.18),
                      blurRadius: 64,
                      spreadRadius: 8,
                    ),
                    BoxShadow(
                      color: const Color(0xFF818CF8).withValues(alpha: 0.10),
                      blurRadius: 48,
                      offset: const Offset(0, 18),
                    ),
                  ],
                ),
              ),

              // Realistic soft floor shadow beneath the floating shield
              Positioned(
                bottom: size * 0.04,
                child: Transform.scale(
                  scaleX: shadowScale,
                  scaleY: 1.0,
                  child: Container(
                    width: size * 0.44,
                    height: 18,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF3B82F6)
                              .withValues(alpha: shadowOpacity),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                        BoxShadow(
                          color: _navy.withValues(alpha: shadowOpacity * 0.45),
                          blurRadius: 16,
                          spreadRadius: 0,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Seamlessly feathered illustration floating smoothly
              Transform.translate(
                offset: Offset(0, dy),
                child: child,
              ),
            ],
          ),
        );
      },
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) {
          return const RadialGradient(
            center: Alignment.center,
            radius: 0.52,
            colors: [
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: [0.0, 0.80, 1.0],
          ).createShader(rect);
        },
        child: Image.asset(
          imagePath,
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  Widget _buildDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_slides.length, (i) {
        final active = i == _currentIndex;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _pageCtrl.animateToPage(
              i,
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
            );
            _startAutoSlide();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: active ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: active ? _primaryBlue : const Color(0xFFCBD7E6),
                borderRadius: BorderRadius.circular(10),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: _primaryBlue.withValues(alpha: 0.38),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : const [],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildGetStartedButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _buttonPressed = true),
        onTapUp: (_) {
          setState(() => _buttonPressed = false);
          widget.onGetStarted();
        },
        onTapCancel: () => setState(() => _buttonPressed = false),
        child: AnimatedScale(
          scale: _buttonPressed ? 0.972 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: double.infinity,
            height: 55,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_primaryBlueLight, _primaryBlue],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: _buttonPressed
                  ? [
                      BoxShadow(
                        color: _primaryBlue.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: _primaryBlue.withValues(alpha: 0.36),
                        blurRadius: 24,
                        spreadRadius: -2,
                        offset: const Offset(0, 12),
                      ),
                      BoxShadow(
                        color: const Color(0xFF0F4FB8).withValues(alpha: 0.20),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            alignment: Alignment.center,
            child: const Text(
              'Get Started',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final artSize = math
        .min(screen.width * 0.88, screen.height * 0.44)
        .clamp(220.0, 390.0);
    final isCompact = screen.height < 720;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFF1F6FC),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF7FAFE),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFFFFFF),
                Color(0xFFF8FBFF),
                Color(0xFFF1F6FC),
              ],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                _buildHeaderLogo(),

                // Auto-sliding & swipeable illustration + headline + subtitle
                Expanded(
                  child: Listener(
                    onPointerDown: (_) {
                      _userDragging = true;
                      _autoSlideTimer?.cancel();
                    },
                    onPointerUp: (_) {
                      _userDragging = false;
                      _startAutoSlide();
                    },
                    onPointerCancel: (_) {
                      _userDragging = false;
                      _startAutoSlide();
                    },
                    child: PageView.builder(
                      controller: _pageCtrl,
                      physics: const BouncingScrollPhysics(),
                      itemCount: _slides.length,
                      onPageChanged: (index) {
                        setState(() => _currentIndex = index);
                      },
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            flex: 6,
                            child: Center(
                              child: _buildIllustrationCard(
                                slide.imagePath,
                                artSize,
                              ),
                            ),
                          ),
                          SizedBox(height: isCompact ? 6 : 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 26),
                            child: Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: isCompact ? 26 : 30,
                                fontWeight: FontWeight.w800,
                                height: 1.16,
                                letterSpacing: -0.7,
                                color: _navy,
                              ),
                            ),
                          ),
                          SizedBox(height: isCompact ? 10 : 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 30),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 330),
                              child: Text(
                                slide.subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: isCompact ? 14 : 15.2,
                                  fontWeight: FontWeight.w400,
                                  height: 1.5,
                                  color: _subtitleColor,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: isCompact ? 8 : 16),
                        ],
                      );
                    },
                    ),
                  ),
                ),

                _buildDots(),
                SizedBox(height: isCompact ? 12 : 18),
                _buildGetStartedButton(),
                SizedBox(height: isCompact ? 12 : 16),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: GestureDetector(
                    onTap: _showSafetyGuidelines,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: RichText(
                        textAlign: TextAlign.center,
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 12.2,
                            color: _footerColor,
                            fontWeight: FontWeight.w400,
                          ),
                          children: [
                            TextSpan(text: 'By continuing, you agree to our '),
                            TextSpan(
                              text: 'Student Safety Guidelines',
                              style: TextStyle(
                                color: Color(0xFF5D728F),
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                                decorationColor: Color(0xFFCBD5E1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: isCompact ? 10 : 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
