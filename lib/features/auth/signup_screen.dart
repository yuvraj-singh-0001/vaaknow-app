import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import 'auth_provider.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen>
    with SingleTickerProviderStateMixin {
  static const Color _navy = Color(0xFF132B4C);
  static const Color _subtext = Color(0xFF64748B);
  static const Color _linkBlue = Color(0xFF2573B8);
  static const Color _primaryBlue = Color(0xFF1877F2);
  static const Color _royalBlue = Color(0xFF1E5BE8);
  static const Color _greenTop = Color(0xFF19C35A);
  static const Color _greenBottom = Color(0xFF12A94B);
  static const Color _borderColor = Color(0xFFCBD5E1);
  static const Color _iconColor = Color(0xFF55687F);

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();
  final _firstCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  late final AnimationController _floatCtrl;

  int _step = 0; // 0 = Step 1 (Role/Name/Gender), 1 = Step 2 (Contact/Pass/DOB)
  String _role = 'student';
  String? _gender; // null shows "Select your gender" placeholder
  int _dobDay = 1;
  int _dobMonth = 1;
  int _dobYear = 2010;
  bool _obscure = true;
  bool _loading = false;
  bool _ctaPressed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final nowYear = DateTime.now().year;
    _dobYear = nowYear - 14;
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _contactCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _handleBack() {
    FocusScope.of(context).unfocus();
    if (_step == 1) {
      setState(() {
        _step = 0;
        _error = null;
      });
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _goToStep2() {
    FocusScope.of(context).unfocus();
    if (!_step1Key.currentState!.validate()) return;
    if (_gender == null || _gender!.isEmpty) {
      setState(() => _error = 'Please select your gender.');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
  }

  /// Normalizes phone inputs like "+91 8601300911" → "8601300911" so they
  /// satisfy the live Vaaknow API rule (valid email or 10-digit phone number).
  String _normalizeContact(String raw) {
    final trimmed = raw.trim();
    if (trimmed.contains('@')) return trimmed;
    var digits = trimmed.replaceAll(RegExp(r'[\s\-()]'), '');
    if (digits.startsWith('+91')) digits = digits.substring(3);
    if (digits.startsWith('91') && digits.length == 12) {
      digits = digits.substring(2);
    }
    return digits;
  }

  int _daysInMonth(int year, int month) {
    if (month == 12) return 31;
    return DateTime(year, month + 1, 0).day;
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    if (!_step2Key.currentState!.validate()) return;

    final contact = _normalizeContact(_contactCtrl.text);
    final isPhone = RegExp(r'^\d+$').hasMatch(contact);
    final isEmail = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(contact);
    if (isPhone && contact.length != 10) {
      setState(() => _error = 'Please enter a valid 10-digit mobile number.');
      return;
    }
    if (!isPhone && !isEmail) {
      setState(() =>
          _error = 'Please enter a valid email address or 10-digit phone number.');
      return;
    }

    final maxDay = _daysInMonth(_dobYear, _dobMonth);
    final safeDay = _dobDay > maxDay ? maxDay : _dobDay;
    final dob = DateTime(_dobYear, _dobMonth, safeDay);
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }

    if (_role == 'student' && (age < 1 || age > 16)) {
      setState(
          () => _error = 'Students must be between 1 and 16 years old.');
      return;
    }
    if (_role == 'parent' && age < 18) {
      setState(() => _error = 'Parents must be at least 18 years old.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final err = await ref.read(authProvider.notifier).signup(
          firstName: _firstCtrl.text.trim(),
          lastName: _lastCtrl.text.trim(),
          emailOrPhone: contact,
          password: _passCtrl.text,
          dobDay: safeDay.toString(),
          dobMonth: _dobMonth.toString(),
          dobYear: _dobYear.toString(),
          gender: _gender ?? 'male',
          role: _role,
        );

    if (!mounted) return;
    if (err == null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      setState(() {
        _loading = false;
        _error = err;
      });
    }
  }

  void _showPolicySheet(String title) {
    final body = switch (title) {
      'Terms' =>
        'By using Vaaknow, students agree to communicate kindly, avoid bullying or spam, and follow our 3-strike moderation policy.',
      'Privacy Policy' =>
        'Vaaknow stores only essential profile details securely. We never sell student data or expose private phone numbers publicly.',
      _ =>
        'Vaaknow uses secure session storage solely to keep you safely signed in and remember your preferred theme and daily screen-time balance.',
    };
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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: _subtext,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: _primaryBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Got it',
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

  InputDecoration _inputDecoration({
    String? label,
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      floatingLabelBehavior:
          label != null ? FloatingLabelBehavior.always : FloatingLabelBehavior.never,
      labelStyle: const TextStyle(
        color: _subtext,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: const TextStyle(
        color: Color(0xFF8B9AAF),
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      prefixIcon: Icon(prefixIcon, color: _iconColor, size: 20),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _borderColor, width: 1.05),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _borderColor, width: 1.05),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _primaryBlue, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
      ),
    );
  }

  Widget _buildRoleToggle(int currentYear) {
    final isStudent = _role == 'student';
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2F8),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFE0E8F2), width: 0.9),
      ),
      child: SizedBox(
        height: 40,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment:
                  isStudent ? Alignment.centerLeft : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1.0,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: _navy.withValues(alpha: 0.09),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _role = 'student';
                        _dobYear = currentYear - 14;
                        _error = null;
                      });
                    },
                    child: SizedBox(
                      height: 40,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.school_outlined,
                            size: 18,
                            color: isStudent ? _linkBlue : _subtext,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Student',
                            style: TextStyle(
                              fontSize: 14.2,
                              fontWeight: isStudent
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: isStudent ? _linkBlue : _subtext,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _role = 'parent';
                        _dobYear = currentYear - 35;
                        _error = null;
                      });
                    },
                    child: SizedBox(
                      height: 40,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.groups_outlined,
                            size: 19,
                            color: !isStudent ? _linkBlue : _subtext,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Parent',
                            style: TextStyle(
                              fontSize: 14.2,
                              fontWeight: !isStudent
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: !isStudent ? _linkBlue : _subtext,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGradientButton({
    required String label,
    required IconData icon,
    required Color startColor,
    required Color endColor,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _ctaPressed = true),
      onTapUp: (_) {
        setState(() => _ctaPressed = false);
        onTap();
      },
      onTapCancel: () => setState(() => _ctaPressed = false),
      child: AnimatedScale(
        scale: _ctaPressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 110),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 51,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [startColor, endColor],
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: _ctaPressed || isLoading
                ? [
                    BoxShadow(
                      color: startColor.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: startColor.withValues(alpha: 0.34),
                      blurRadius: 20,
                      spreadRadius: -2,
                      offset: const Offset(0, 9),
                    ),
                    BoxShadow(
                      color: endColor.withValues(alpha: 0.16),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          alignment: Alignment.center,
          child: isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Icon(icon, color: Colors.white, size: 19),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner() {
    if (_error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.28)),
        ),
        child: Text(
          _error!,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.danger,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildStep1(int currentYear) {
    return Form(
      key: _step1Key,
      child: Column(
        key: const ValueKey('signup_step_1'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Create Account',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: _navy,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 16),
          _buildErrorBanner(),
          _buildRoleToggle(currentYear),
          const SizedBox(height: 18),
          TextFormField(
            controller: _firstCtrl,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            style: const TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            decoration: _inputDecoration(
              hint: 'First name',
              prefixIcon: Icons.person_outline_rounded,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter your first name' : null,
          ),
          const SizedBox(height: 13),
          TextFormField(
            controller: _lastCtrl,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            style: const TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            decoration: _inputDecoration(
              hint: 'Surname',
              prefixIcon: Icons.person_outline_rounded,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter your surname' : null,
          ),
          const SizedBox(height: 16),
          const Text(
            'Gender',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _navy,
            ),
          ),
          const SizedBox(height: 7),
          DropdownButtonFormField<String>(
            initialValue: _gender,
            isExpanded: true,
            hint: const Text(
              'Select your gender',
              style: TextStyle(
                color: Color(0xFF5A697E),
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            icon: const Icon(Icons.arrow_drop_down_rounded, color: _navy),
            dropdownColor: Colors.white,
            style: const TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            decoration: _inputDecoration(
              hint: 'Select your gender',
              prefixIcon: Icons.wc_rounded,
            ),
            items: const [
              DropdownMenuItem(value: 'male', child: Text('Male')),
              DropdownMenuItem(value: 'female', child: Text('Female')),
              DropdownMenuItem(value: 'custom', child: Text('Custom')),
            ],
            onChanged: (v) => setState(() {
              _gender = v;
              _error = null;
            }),
          ),
          const SizedBox(height: 22),
          _buildGradientButton(
            label: 'Next',
            icon: Icons.arrow_forward_rounded,
            startColor: _royalBlue,
            endColor: _primaryBlue,
            onTap: _goToStep2,
          ),
        ],
      ),
    );
  }

  Widget _buildStep2(int currentYear) {
    final years = List.generate(90, (i) => currentYear - i - 1);
    final maxDays = _daysInMonth(_dobYear, _dobMonth);
    final safeDay = _dobDay > maxDays ? maxDays : _dobDay;
    final ageBadgeText = _role == 'student' ? 'Ages 6–16' : 'Ages 18+';

    return Form(
      key: _step2Key,
      child: Column(
        key: const ValueKey('signup_step_2'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Create Account',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: _navy,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 16),
          _buildErrorBanner(),
          TextFormField(
            controller: _contactCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            style: const TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            decoration: _inputDecoration(
              label: 'Mobile number or email address',
              hint: '10-digit number or email',
              prefixIcon: Icons.phone_outlined,
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Enter mobile number or email'
                : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _passCtrl,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            style: const TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
            ),
            decoration: _inputDecoration(
              label: 'New password',
              hint: 'Min 6 characters',
              prefixIcon: Icons.lock_outline_rounded,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: _iconColor,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: (v) =>
                (v == null || v.length < 6) ? 'Minimum 6 characters required' : null,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Date of birth',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F1FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  ageBadgeText,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _linkBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<int>(
                  key: ValueKey('day_$maxDays'),
                  initialValue: safeDay,
                  dropdownColor: Colors.white,
                  isExpanded: true,
                  icon: const Icon(Icons.arrow_drop_down_rounded, color: _navy),
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _dobDropdownDecoration(),
                  items: List.generate(
                    maxDays,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text('${i + 1}'),
                    ),
                  ),
                  onChanged: (v) => setState(() => _dobDay = v ?? 1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: DropdownButtonFormField<int>(
                  initialValue: _dobMonth,
                  dropdownColor: Colors.white,
                  isExpanded: true,
                  icon: const Icon(Icons.arrow_drop_down_rounded, color: _navy),
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _dobDropdownDecoration(),
                  items: List.generate(
                    12,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text(_months[i]),
                    ),
                  ),
                  onChanged: (v) => setState(() => _dobMonth = v ?? 1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: DropdownButtonFormField<int>(
                  initialValue:
                      years.contains(_dobYear) ? _dobYear : years.first,
                  dropdownColor: Colors.white,
                  isExpanded: true,
                  icon: const Icon(Icons.arrow_drop_down_rounded, color: _navy),
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: _dobDropdownDecoration(),
                  items: years
                      .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                      .toList(),
                  onChanged: (v) => setState(() => _dobYear = v ?? _dobYear),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            children: [
              const Text(
                'By clicking Sign Up, you agree to our ',
                style: TextStyle(fontSize: 11.8, color: _subtext, height: 1.4),
              ),
              _policyLink('Terms'),
              const Text(', ',
                  style: TextStyle(fontSize: 11.8, color: _subtext)),
              _policyLink('Privacy Policy'),
              const Text(' and ',
                  style: TextStyle(fontSize: 11.8, color: _subtext)),
              _policyLink('Cookies Policy'),
              const Text('.',
                  style: TextStyle(fontSize: 11.8, color: _subtext)),
            ],
          ),
          const SizedBox(height: 18),
          _buildGradientButton(
            label: 'Sign Up',
            icon: Icons.check_rounded,
            startColor: _greenTop,
            endColor: _greenBottom,
            onTap: _submit,
            isLoading: _loading,
          ),
        ],
      ),
    );
  }

  Widget _policyLink(String text) {
    return GestureDetector(
      onTap: () => _showPolicySheet(text),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11.8,
          color: _linkBlue,
          fontWeight: FontWeight.w600,
          height: 1.4,
        ),
      ),
    );
  }

  InputDecoration _dobDropdownDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _borderColor, width: 1.05),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _borderColor, width: 1.05),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _primaryBlue, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final currentYear = DateTime.now().year;
    final bannerHeight = (screen.height * 0.30).clamp(200.0, 275.0) + topPad;

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step == 1) {
          _handleBack();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: Colors.white,
          body: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Stack(
                  children: [
                    ClipPath(
                      clipper: const _SignupBannerArcClipper(),
                      child: Container(
                        height: bannerHeight,
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFEAF5FF),
                              Color(0xFFE7F6F5),
                            ],
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.only(top: topPad + 14),
                          child: AnimatedBuilder(
                            animation: _floatCtrl,
                            builder: (context, child) {
                              final dy = -3.0 *
                                  math.sin(_floatCtrl.value * math.pi);
                              return Transform.translate(
                                offset: Offset(0, dy),
                                child: child,
                              );
                            },
                            child: Image.asset(
                              'assets/images/login_students_banner.jpg',
                              fit: BoxFit.cover,
                              alignment: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Floating circular back button
                    Positioned(
                      left: 16,
                      top: topPad + 10,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.94),
                        shape: const CircleBorder(),
                        elevation: 3,
                        shadowColor: _navy.withValues(alpha: 0.16),
                        child: InkWell(
                          onTap: _handleBack,
                          customBorder: const CircleBorder(),
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.arrow_back_rounded,
                              color: _navy,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Step 1 / Step 2 pill badge
                    Positioned(
                      right: 16,
                      top: topPad + 15,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD6E9FF)
                              .withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: _primaryBlue.withValues(alpha: 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          'Step ${_step + 1}',
                          style: const TextStyle(
                            color: Color(0xFF1A5FB4),
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Step 1 / Step 2 animated form body
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.06, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: _step == 0
                        ? _buildStep1(currentYear)
                        : _buildStep2(currentYear),
                  ),
                ),
              ),

              // Bottom "Already have an account? Log in" footer pinned cleanly
              SliverFillRemaining(
                hasScrollBody: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      20,
                      24,
                      (bottomPad > 0 ? bottomPad : 14) + 10,
                    ),
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: RichText(
                          text: const TextSpan(
                            style: TextStyle(
                              fontSize: 14,
                              color: _subtext,
                              fontWeight: FontWeight.w500,
                            ),
                            children: [
                              TextSpan(text: 'Already have an account? '),
                              TextSpan(
                                text: 'Log in',
                                style: TextStyle(
                                  color: _linkBlue,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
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

class _SignupBannerArcClipper extends CustomClipper<Path> {
  const _SignupBannerArcClipper();

  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 26);
    path.quadraticBezierTo(
      size.width * 0.5,
      size.height + 22,
      size.width,
      size.height - 26,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
