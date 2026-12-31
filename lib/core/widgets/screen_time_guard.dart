import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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

class _ScreenTimeGuardState extends State<ScreenTimeGuard> with WidgetsBindingObserver {
  static const _dateKey = 'vaaknow_app_usage_date';
  static const _secondsKey = 'vaaknow_app_usage_seconds';

  Timer? _timer;
  int _secondsUsed = 0;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
      if (mounted) setState(() => _secondsUsed = saved);
    }
    if (widget.active) _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!widget.active || !_isForeground) return;
      if (_secondsUsed >= ApiConfig.maxDailySeconds) return;
      final next = _secondsUsed + 1;
      if (mounted) setState(() => _secondsUsed = next);
      if (next % 5 == 0 || next >= ApiConfig.maxDailySeconds) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_secondsKey, next);
      }
    });
  }

  Future<void> _resetDev() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_secondsKey, 0);
    if (mounted) setState(() => _secondsUsed = 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;

    final limitReached = _secondsUsed >= ApiConfig.maxDailySeconds;
    final remaining = ApiConfig.maxDailySeconds - _secondsUsed;

    return Stack(
      children: [
        widget.child,
        if (limitReached)
          Positioned.fill(
            child: Material(
              color: Colors.black.withValues(alpha: 0.92),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.timer_off_rounded, color: AppColors.danger, size: 44),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Daily Limit Reached',
                        style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'You have used your 15-minute daily allowance on Vaaknow.\nTake a healthy break and come back tomorrow!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.shield_rounded, color: AppColors.primary, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Today: ${FormatUtils.formatTimer(_secondsUsed)} / 15:00',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      if (kDebugMode) ...[
                        const SizedBox(height: 24),
                        TextButton.icon(
                          onPressed: _resetDev,
                          icon: const Icon(Icons.refresh, color: Colors.white70),
                          label: const Text('Reset Limit (Debug Only)', style: TextStyle(color: Colors.white70)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          )
        else
          Positioned(
            left: 0,
            right: 0,
            top: MediaQuery.of(context).padding.top + 14,
            child: IgnorePointer(
              child: Center(
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (remaining <= 60
                              ? AppColors.danger
                              : const Color(0xFF1A2F4F))
                          .withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 12,
                          color: remaining <= 60 ? Colors.white : Colors.white70,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          FormatUtils.formatTimer(remaining),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
