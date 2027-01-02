import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Professional 2-step Delete Account bottom sheet with double confirmation:
/// Step 1: Clear warning + checklist of everything that will be erased.
/// Step 2: Type "DELETE" + enter current password before calling [onConfirmDelete].
class DeleteAccountSheet {
  DeleteAccountSheet._();

  static Future<bool> show(
    BuildContext context, {
    required String fullName,
    required Future<String?> Function(String password) onConfirmDelete,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DeleteAccountSheetContent(
        fullName: fullName,
        onConfirmDelete: onConfirmDelete,
      ),
    );
    return result == true;
  }
}

class _DeleteAccountSheetContent extends StatefulWidget {
  final String fullName;
  final Future<String?> Function(String password) onConfirmDelete;

  const _DeleteAccountSheetContent({
    required this.fullName,
    required this.onConfirmDelete,
  });

  @override
  State<_DeleteAccountSheetContent> createState() =>
      _DeleteAccountSheetContentState();
}

class _DeleteAccountSheetContentState
    extends State<_DeleteAccountSheetContent> {
  int _step = 0; // 0 = warning, 1 = double confirm (type DELETE + password)
  final TextEditingController _confirmCtrl = TextEditingController();
  final TextEditingController _pwdCtrl = TextEditingController();
  bool _obscure = true;
  bool _deleting = false;
  String? _errorText;

  bool get _typedDelete => _confirmCtrl.text.trim().toUpperCase() == 'DELETE';
  bool get _canSubmit =>
      !_deleting && _typedDelete && _pwdCtrl.text.isNotEmpty;

  @override
  void dispose() {
    _confirmCtrl.dispose();
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitDelete() async {
    if (!_typedDelete) {
      setState(() => _errorText = 'Please type DELETE to confirm.');
      return;
    }
    if (_pwdCtrl.text.isEmpty) {
      setState(() => _errorText = 'Please enter your current password.');
      return;
    }

    setState(() {
      _deleting = true;
      _errorText = null;
    });

    final err = await widget.onConfirmDelete(_pwdCtrl.text);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _deleting = false;
        _errorText = err;
      });
    } else {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppColors.darkCard : Colors.white;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return PopScope(
      canPop: !_deleting,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        padding: EdgeInsets.fromLTRB(20, 10, 20, bottomInset + 20),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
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

                // Step progress header
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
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
                              child: Container(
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
                                duration: const Duration(milliseconds: 240),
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
                        onPressed:
                            _deleting ? null : () => Navigator.pop(context, false),
                        icon: const Icon(Icons.close_rounded, size: 22),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),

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
                      ? _buildStepOneWarning(isDark)
                      : _buildStepTwoConfirm(isDark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepOneWarning(bool isDark) {
    return Column(
      key: const ValueKey('delete_step_1'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delete_forever_rounded,
              color: AppColors.danger,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Delete Your Account?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        Text(
          'Are you sure you want to permanently delete ${widget.fullName}?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.4,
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
                ? const Color(0xFF2B1416)
                : const Color(0xFFFEF2F2),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF7F1D1D)
                  : const Color(0xFFFECACA),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Everything below will be erased forever:',
                style: TextStyle(
                  fontSize: 12.8,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? const Color(0xFFFCA5A5)
                      : const Color(0xFF991B1B),
                ),
              ),
              const SizedBox(height: 10),
              _eraseRow(Icons.person_off_outlined, 'Profile details & login credentials', isDark),
              _eraseRow(Icons.photo_library_outlined, 'All Chirps, Reels, Stories & uploaded media', isDark),
              _eraseRow(Icons.chat_bubble_outline_rounded, 'Direct chats & Mitra connections', isDark),
              _eraseRow(Icons.sports_esports_outlined, 'Game levels, scores, XP & stars', isDark, last: true),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.16 : 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFD97706),
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'This cannot be undone. Once deleted, your account cannot be recovered.',
                  style: TextStyle(
                    fontSize: 12.3,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFFCD34D)
                        : const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () => Navigator.pop(context, false),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text(
            'Keep My Account',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 9),
        OutlinedButton.icon(
          onPressed: () => setState(() {
            _errorText = null;
            _step = 1;
          }),
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          label: const Text(
            'Continue to Delete',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            side: BorderSide(color: AppColors.danger.withValues(alpha: 0.7)),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepTwoConfirm(bool isDark) {
    return Column(
      key: const ValueKey('delete_step_2'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.gpp_maybe_rounded,
              color: AppColors.danger,
              size: 30,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Final Confirmation',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        Text(
          'To make sure this is not a mistake, type DELETE and enter your current password.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.2,
            height: 1.4,
            color: Theme.of(context).hintColor,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _confirmCtrl,
          enabled: !_deleting,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() => _errorText = null),
          decoration: InputDecoration(
            labelText: 'Type DELETE to confirm',
            hintText: 'DELETE',
            prefixIcon: const Icon(Icons.keyboard_outlined),
            suffixIcon: _typedDelete
                ? const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF10B981),
                  )
                : null,
            filled: true,
            fillColor: isDark
                ? Colors.white.withValues(alpha: 0.04)
                : const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pwdCtrl,
          obscureText: _obscure,
          enabled: !_deleting,
          onChanged: (_) => setState(() => _errorText = null),
          decoration: InputDecoration(
            labelText: 'Current Password',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
            filled: true,
            fillColor: isDark
                ? Colors.white.withValues(alpha: 0.04)
                : const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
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
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.danger,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12.6,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _deleting ? null : () => setState(() => _step = 0),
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
                onPressed: _canSubmit ? _submitDelete : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _deleting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Delete Forever',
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

  Widget _eraseRow(IconData icon, String text, bool isDark, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 8),
      child: Row(
        children: [
          Icon(
            icon,
            size: 17,
            color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.8,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? const Color(0xFFFECACA)
                    : const Color(0xFF7F1D1D),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
