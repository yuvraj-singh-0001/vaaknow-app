import 'package:flutter/material.dart';
import '../network/api_client.dart';
import '../theme/app_theme.dart';

class _ReportReason {
  final String value;
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _ReportReason({
    required this.value,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

/// Professional 2-step Report bottom sheet with double confirmation
/// and an animated confirmation screen.
class ReportSheet {
  ReportSheet._();

  static const List<_ReportReason> _reasons = [
    _ReportReason(
      value: 'bullying',
      label: 'Bullying or harassment',
      subtitle: 'Mean, hurtful, or threatening behavior toward someone',
      icon: Icons.sentiment_very_dissatisfied_rounded,
      color: Color(0xFFE11D48),
    ),
    _ReportReason(
      value: 'inappropriate',
      label: 'Inappropriate or unsafe content',
      subtitle: 'Adult, violent, or unsafe content for students',
      icon: Icons.shield_outlined,
      color: Color(0xFFDC2626),
    ),
    _ReportReason(
      value: 'spam',
      label: 'Spam or scam',
      subtitle: 'Fake links, repeated messages, or suspicious offers',
      icon: Icons.report_gmailerrorred_rounded,
      color: Color(0xFFD97706),
    ),
    _ReportReason(
      value: 'misinformation',
      label: 'False or misleading info',
      subtitle: 'Rumors or deliberately incorrect information',
      icon: Icons.fact_check_outlined,
      color: Color(0xFF7C3AED),
    ),
    _ReportReason(
      value: 'other',
      label: 'Something else',
      subtitle: 'Another concern our safety team should review',
      icon: Icons.more_horiz_rounded,
      color: Color(0xFF2563EB),
    ),
  ];

  static Future<void> show(
    BuildContext context, {
    required String targetType, // 'post', 'reel', 'comment', or 'user'
    required String targetId,
    String title = 'Report Content',
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReportSheetContent(
        targetType: targetType,
        targetId: targetId,
        title: title,
      ),
    );
  }
}

class _ReportSheetContent extends StatefulWidget {
  final String targetType;
  final String targetId;
  final String title;

  const _ReportSheetContent({
    required this.targetType,
    required this.targetId,
    required this.title,
  });

  @override
  State<_ReportSheetContent> createState() => _ReportSheetContentState();
}

class _ReportSheetContentState extends State<_ReportSheetContent> {
  // 0 = select reason, 1 = confirm report, 2 = success state
  int _step = 0;
  _ReportReason _selected = ReportSheet._reasons.first;
  final TextEditingController _detailsCtrl = TextEditingController();
  bool _submitting = false;
  String? _errorText;
  String _serverMessage =
      'Thank you for helping keep Vaaknow safe. Our safety team will review this shortly.';

  @override
  void dispose() {
    _detailsCtrl.dispose();
    super.dispose();
  }

  String get _friendlyTargetLabel {
    switch (widget.targetType) {
      case 'reel':
        return 'Reel';
      case 'comment':
        return 'Comment';
      case 'user':
        return 'Account';
      default:
        return 'Chirp';
    }
  }

  Future<void> _submitReport() async {
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      final res = await ApiClient.dio.post(
        '/reports',
        data: {
          'targetType': widget.targetType,
          'targetId': widget.targetId,
          'reason': _selected.value,
          'details': _detailsCtrl.text.trim(),
        },
      );
      final msg = (res.data as Map<String, dynamic>?)?['message']?.toString();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        if (msg != null && msg.isNotEmpty) _serverMessage = msg;
        _step = 2;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorText = ApiClient.extractError(
          e,
          fallback: 'Could not submit report. Please try again.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppColors.darkCard : Colors.white;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return PopScope(
      canPop: !_submitting,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        padding: EdgeInsets.fromLTRB(20, 10, 20, bottomInset + 20),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 28,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle pill
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),

                // Step indicator (hidden on success screen)
                if (_step < 2) _buildStepHeader(isDark),

                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.05, 0),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: _step == 0
                      ? _buildStepOneSelect(isDark)
                      : _step == 1
                          ? _buildStepTwoConfirm(isDark)
                          : _buildStepThreeSuccess(isDark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepHeader(bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Step ${_step + 1} of 2',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppColors.danger,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 4,
                    decoration: BoxDecoration(
                      color: _step >= 1
                          ? AppColors.danger
                          : (isDark
                              ? Colors.white12
                              : const Color(0xFFE2E8F0)),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _submitting ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, size: 22),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _buildStepOneSelect(bool isDark) {
    return Column(
      key: const ValueKey('report_step_1'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.flag_rounded,
                color: AppColors.danger,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Tell us why this $_friendlyTargetLabel feels unsafe.',
                    style: TextStyle(
                      fontSize: 12.8,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...ReportSheet._reasons.map((item) {
          final active = _selected.value == item.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: InkWell(
              onTap: () => setState(() => _selected = item),
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: active
                        ? item.color
                        : (isDark
                            ? Colors.white12
                            : const Color(0xFFE2E8F0)),
                    width: active ? 1.6 : 1,
                  ),
                  color: active
                      ? item.color.withValues(alpha: isDark ? 0.16 : 0.08)
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.03)
                          : const Color(0xFFF8FAFC)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(item.icon, color: item.color, size: 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.label,
                            style: const TextStyle(
                              fontSize: 14.3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            item.subtitle,
                            style: TextStyle(
                              fontSize: 11.8,
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    AnimatedScale(
                      scale: active ? 1 : 0.85,
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        active
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: active
                            ? item.color
                            : Theme.of(context).hintColor,
                        size: 21,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 4),
        TextField(
          controller: _detailsCtrl,
          maxLines: 2,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: 'Add a short note (optional)',
            hintText: 'Share anything else our safety team should know...',
            filled: true,
            fillColor: isDark
                ? Colors.white.withValues(alpha: 0.04)
                : const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Theme.of(context).dividerColor),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: () => setState(() {
                  _errorText = null;
                  _step = 1;
                }),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Continue',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepTwoConfirm(bool isDark) {
    final note = _detailsCtrl.text.trim();
    return Column(
      key: const ValueKey('report_step_2'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              color: AppColors.danger,
              size: 30,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Confirm Your Report',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        Text(
          'Please double-check before sending this report to the Vaaknow safety team.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.2,
            height: 1.4,
            color: Theme.of(context).hintColor,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: isDark
                ? Colors.white.withValues(alpha: 0.04)
                : const Color(0xFFF8FAFC),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _summaryRow('Reporting', _friendlyTargetLabel),
              const Divider(height: 18),
              _summaryRow('Reason', _selected.label, valueColor: _selected.color),
              if (note.isNotEmpty) ...[
                const Divider(height: 18),
                _summaryRow('Note', note),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 17, color: AppColors.primary),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Private report — the other user will not be told who reported them.',
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_errorText != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _submitting ? null : () => setState(() => _step = 0),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text(
                  'Back',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: _submitting ? null : _submitReport,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Confirm & Report',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepThreeSuccess(bool isDark) {
    return Padding(
      key: const ValueKey('report_step_3'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.4, end: 1.0),
            duration: const Duration(milliseconds: 420),
            curve: Curves.elasticOut,
            builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF10B981),
                size: 46,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Report Submitted!',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            _serverMessage,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.8,
              height: 1.45,
              color: isDark ? AppColors.darkSubtext : const Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Done',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.6,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).hintColor,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
