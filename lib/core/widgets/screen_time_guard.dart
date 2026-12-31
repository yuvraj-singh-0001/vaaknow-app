import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../theme/app_theme.dart';
import '../utils/format_utils.dart';

class ScreenTimeGuard extends StatefulWidget {
  final Widget child;
  final bool active;

  const ScreenTimeGuard({
    super.key,
    required this.child,
    required this.active,
  });

  @override
  State<ScreenTimeGuard> createState() => _ScreenTimeGuardState();
}

class _ScreenTimeGuardState extends State<ScreenTimeGuard>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _dateKey = 'vaaknow_app_usage_date';
  static const _secondsKey = 'vaaknow_app_usage_seconds';

  Timer? _timer;
  int _secondsUsed = 0;
  bool _isForeground = true;
  bool _popupShown = false;
  double? _pillTopOffset; // Allows user to drag pill vertically along the side edge
  bool _showTooltip = false;
  Timer? _tooltipTimer;

  late final AnimationController _popupCtrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _popupCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _initCounter();
  }

  @override
  void didUpdateWidget(covariant ScreenTimeGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _startTimer();
    } else if (!widget.active && oldWidget.active) {
      _timer?.cancel();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
  }

  Future<void> _initCounter() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final savedDate = prefs.getString(_dateKey);
    if (savedDate != today) {
      await prefs.setString(_dateKey, today);
      await prefs.setInt(_secondsKey, 0);
      if (mounted) setState(() => _secondsUsed = 0);
    } else {
      final saved = prefs.getInt(_secondsKey) ?? 0;
      if (mounted) {
        setState(() => _secondsUsed = saved);
        if (saved >= ApiConfig.maxDailySeconds && widget.active) {
          _triggerPopup();
        }
      }
    }
    if (widget.active) _startTimer();
  }

  void _triggerPopup() {
    if (_popupShown) return;
    _popupShown = true;
    _popupCtrl.forward(from: 0);
  }

  void _startTimer() {
    _timer?.cancel();
    if (_secondsUsed >= ApiConfig.maxDailySeconds) {
      _triggerPopup();
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!widget.active || !_isForeground) return;
      if (_secondsUsed >= ApiConfig.maxDailySeconds) {
        _triggerPopup();
        return;
      }
      final next = _secondsUsed + 1;
      if (mounted) {
        setState(() => _secondsUsed = next);
        if (next >= ApiConfig.maxDailySeconds) {
          _triggerPopup();
        }
      }
      if (next % 5 == 0 || next >= ApiConfig.maxDailySeconds) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_secondsKey, next);
      }
    });
  }

  void _toggleTooltip() {
    _tooltipTimer?.cancel();
    setState(() => _showTooltip = !_showTooltip);
    if (_showTooltip) {
      _tooltipTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _showTooltip = false);
      });
    }
  }

  Future<void> _resetDev() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_secondsKey, 0);
    _popupShown = false;
    _popupCtrl.reset();
    if (mounted) {
      setState(() => _secondsUsed = 0);
      _startTimer();
    }
  }

  void _showBreakTipDialog() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.spa_rounded,
                  color: Color(0xFF16A34A),
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Healthy Break Ideas',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF132B4C),
                ),
              ),
              const SizedBox(height: 12),
              _tipRow(Icons.visibility_outlined, 'Rest your eyes for 20 seconds'),
              _tipRow(Icons.water_drop_outlined, 'Drink a glass of fresh water'),
              _tipRow(Icons.directions_walk_rounded, 'Stretch or take a short walk'),
              _tipRow(Icons.menu_book_outlined, 'Read a chapter or sketch something'),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    SystemNavigator.pop();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1877F2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Close App & Take a Break',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tipRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 18, color: const Color(0xFF1877F2)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _tooltipTimer?.cancel();
    _popupCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;

    final screen = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final limitReached = _secondsUsed >= ApiConfig.maxDailySeconds;
    final remaining =
        (ApiConfig.maxDailySeconds - _secondsUsed).clamp(0, ApiConfig.maxDailySeconds);
    final isUrgent = remaining <= 60;
    final isWarning = remaining <= 180 && !isUrgent;

    final pillBg = isUrgent
        ? const Color(0xFFDC2626)
        : isWarning
            ? const Color(0xFFD97706)
            : const Color(0xFF1A2F4F);

    final minTop = pad.top + kToolbarHeight + 10;
    final maxTop = (screen.height - pad.bottom - 140).clamp(minTop, screen.height);
    final pillTop = (_pillTopOffset ?? (pad.top + kToolbarHeight + 14))
        .clamp(minTop, maxTop);

    final totalMinutes = (ApiConfig.maxDailySeconds / 60).round();

    return Stack(
      children: [
        widget.child,

        // Sleek floating side-edge timer pill (never overlaps AppBar/Navbar!)
        if (!limitReached)
          Positioned(
            right: -1,
            top: pillTop,
            child: Material(
              type: MaterialType.transparency,
              child: GestureDetector(
                onTap: _toggleTooltip,
                onVerticalDragUpdate: (details) {
                  setState(() {
                    _pillTopOffset = (pillTop + details.delta.dy)
                        .clamp(minTop, maxTop);
                  });
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_showTooltip)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFE2E8F0),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          '${FormatUtils.formatTimer(remaining)} left today',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF132B4C),
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(10, 6, 9, 6),
                      decoration: BoxDecoration(
                        color: pillBg.withValues(alpha: 0.92),
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(18),
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                          width: 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: pillBg.withValues(alpha: 0.30),
                            blurRadius: 12,
                            offset: const Offset(-2, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isUrgent
                                ? Icons.hourglass_bottom_rounded
                                : Icons.schedule_rounded,
                            size: 13.5,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            FormatUtils.formatTimer(remaining),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                              fontFeatures: [FontFeature.tabularFigures()],
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Professional animated Daily Limit Reached popup dialog
        if (limitReached)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _popupCtrl,
              builder: (context, child) {
                final fade = CurvedAnimation(
                  parent: _popupCtrl,
                  curve: Curves.easeOutCubic,
                ).value;
                final scale = 0.88 +
                    (0.12 *
                        CurvedAnimation(
                          parent: _popupCtrl,
                          curve: Curves.easeOutBack,
                        ).value);
                return Container(
                  color: const Color(0xFF0A192F).withValues(alpha: 0.62 * fade),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Opacity(
                    opacity: fade.clamp(0.0, 1.0),
                    child: Transform.scale(scale: scale, child: child),
                  ),
                );
              },
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 350),
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: const Color(0xFFE5ECF4),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.22),
                        blurRadius: 40,
                        spreadRadius: -4,
                        offset: const Offset(0, 18),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Glowing wellness badge
                      Container(
                        width: 82,
                        height: 82,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFFEF2F2),
                          border: Border.all(
                            color: const Color(0xFFFECACA),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.danger.withValues(alpha: 0.16),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.timer_off_rounded,
                          color: Color(0xFFDC2626),
                          size: 40,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Wellness pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.shield_rounded,
                              size: 13,
                              color: Color(0xFF1877F2),
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Vaaknow Daily Wellness',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      const Text(
                        "Time's Up for Today!",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF132B4C),
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),

                      Text(
                        "You've used your $totalMinutes-minute daily allowance on Vaaknow.\nGreat job staying balanced — take a healthy break and see you tomorrow!",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.8,
                          height: 1.5,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Usage summary strip
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFE2E8F0),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "Today's Screen Time",
                                  style: TextStyle(
                                    fontSize: 12.8,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                Text(
                                  '${FormatUtils.formatTimer(_secondsUsed)} / ${totalMinutes.toString().padLeft(2, '0')}:00',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFDC2626),
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                height: 6,
                                width: double.infinity,
                                color: const Color(0xFFE2E8F0),
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: 1.0,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFF59E0B),
                                          Color(0xFFDC2626),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Primary professional button: Close App
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1E5BE8), Color(0xFF1877F2)],
                            ),
                            borderRadius: BorderRadius.circular(13),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF1877F2)
                                    .withValues(alpha: 0.32),
                                blurRadius: 16,
                                offset: const Offset(0, 7),
                              ),
                            ],
                          ),
                          child: ElevatedButton.icon(
                            onPressed: () => SystemNavigator.pop(),
                            icon: const Icon(
                              Icons.exit_to_app_rounded,
                              size: 19,
                              color: Colors.white,
                            ),
                            label: const Text(
                              'Close App',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Secondary button: Healthy Break Ideas
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: _showBreakTipDialog,
                          icon: const Icon(
                            Icons.spa_outlined,
                            size: 18,
                            color: Color(0xFF16A34A),
                          ),
                          label: const Text(
                            'Healthy Break Ideas',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF132B4C),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: Color(0xFFCBD5E1),
                              width: 1.2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                        ),
                      ),

                      if (kDebugMode) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _resetDev,
                          icon: const Icon(
                            Icons.refresh_rounded,
                            size: 16,
                            color: Color(0xFF64748B),
                          ),
                          label: const Text(
                            'Reset Limit (Debug Only)',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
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
      ],
    );
  }
}
