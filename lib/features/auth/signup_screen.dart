import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import 'auth_provider.dart';

/// Automatically capitalizes the first letter of the input and the first letter
/// after every space (e.g., "yuvraj singh" → "Yuvraj Singh").
/// Leaves active IME composing buffers untouched so Gboard/SwiftKey never
/// duplicate characters.
class _TitleCaseFormatter extends TextInputFormatter {
  const _TitleCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
      return newValue;
    }

    final text = newValue.text;
    if (text.isEmpty) return newValue;

    final buffer = StringBuffer();
    var capitalizeNext = true;

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (capitalizeNext && RegExp(r'[a-zA-Z]').hasMatch(ch)) {
        buffer.write(ch.toUpperCase());
        capitalizeNext = false;
      } else {
        buffer.write(ch);
        if (ch == ' ') {
          capitalizeNext = true;
        } else if (RegExp(r'[a-zA-Z0-9]').hasMatch(ch)) {
          capitalizeNext = false;
        }
      }
    }

    final result = buffer.toString();
    if (result == text) return newValue;

    return TextEditingValue(
      text: result,
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}

/// Blocks more than 10 digits when the user is entering a mobile number,
/// while still allowing full email addresses when letters or '@' are typed.
class _SmartContactFormatter extends TextInputFormatter {
  const _SmartContactFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;

    // Numeric-only mobile number mode: strip spaces & cap cleanly at 10 digits
    if (RegExp(r'^[\d\s]+$').hasMatch(text)) {
      final digits = text.replaceAll(RegExp(r'\s+'), '');
      if (digits.length > 10) {
        return oldValue;
      }
      if (digits != text) {
        return TextEditingValue(
          text: digits,
          selection: TextSelection.collapsed(offset: digits.length),
        );
      }
    }

    return newValue;
  }
}

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen>
    with TickerProviderStateMixin {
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

  final _pageCtrl = PageController();
  final _step2ScrollCtrl = ScrollController();
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();
  final _contactFieldKey = GlobalKey();
  final _passFieldKey = GlobalKey();

  final _firstCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _passFocus = FocusNode();

  late final AnimationController _floatCtrl;
  late final AnimationController _shakeCtrl;

  int _step = 0; // 0 = Step 1, 1 = Step 2
  String _role = 'student';
  String? _gender;
  int _dobDay = 1;
  int _dobMonth = 1;
  int _dobYear = 2010;
  bool _obscure = true;
  bool _acceptedTerms = false;
  bool _loading = false;
  bool _ctaPressed = false;
  String? _error;

  // Live reactive field states
  bool _contactTouched = false;
  bool _passTouched = false;
  bool _passFocused = false;

  @override
  void initState() {
    super.initState();
    final nowYear = DateTime.now().year;
    _dobYear = nowYear - 14;
    _passFocus.addListener(() {
      if (mounted) setState(() => _passFocused = _passFocus.hasFocus);
    });
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat(reverse: true);
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _step2ScrollCtrl.dispose();
    _floatCtrl.dispose();
    _shakeCtrl.dispose();
    _passFocus.dispose();
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _contactCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  bool get _isPhoneMode {
    final v = _contactCtrl.text.trim();
    if (v.isEmpty) return true; // Default +91 visible for mobile numbers
    return RegExp(r'^\d+$').hasMatch(v);
  }

  String? _validateContact(String? raw) {
    final v = _normalizeContact(raw ?? '');
    if (v.isEmpty) return 'Enter 10-digit mobile number or email';
    final isDigitsOnly = RegExp(r'^\d+$').hasMatch(v);
    if (isDigitsOnly) {
      if (v.length != 10) {
        return 'Mobile number must be exactly 10 digits (${v.length}/10)';
      }
      return null;
    }
    final isEmail = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v);
    if (!isEmail) {
      return 'Enter a valid email address (e.g. name@gmail.com)';
    }
    return null;
  }

  bool get _hasMinLen => _passCtrl.text.length >= 8;
  bool get _hasUpper => RegExp(r'[A-Z]').hasMatch(_passCtrl.text);
  bool get _hasLower => RegExp(r'[a-z]').hasMatch(_passCtrl.text);
  bool get _hasDigit => RegExp(r'\d').hasMatch(_passCtrl.text);
  bool get _hasSpecial => RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=\[\]\\\/~`]').hasMatch(_passCtrl.text);

  List<String> get _unmetPasswordRules {
    final missing = <String>[];
    if (!_hasMinLen) missing.add('At least 8 characters');
    if (!_hasUpper) missing.add('1 uppercase letter (A-Z)');
    if (!_hasLower) missing.add('1 lowercase letter (a-z)');
    if (!_hasDigit) missing.add('1 numeric digit (0-9)');
    if (!_hasSpecial) missing.add('1 special symbol (!@#\$%^&*)');
    return missing;
  }

  String? _validatePassword(String? raw) {
    final p = raw ?? '';
    if (p.isEmpty) return 'Enter a new password';
    if (_unmetPasswordRules.isNotEmpty) {
      return 'Please complete all password requirements above';
    }
    return null;
  }

  void _scrollToKey(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
        alignment: 0.25,
      );
    }
  }

  void _triggerShake() {
    _shakeCtrl.forward(from: 0);
  }

  void _handleBack() {
    FocusScope.of(context).unfocus();
    if (_step == 1) {
      setState(() {
        _step = 0;
        _error = null;
      });
      _pageCtrl.animateToPage(
        0,
        duration: const Duration(milliseconds: 460),
        curve: Curves.easeInOutCubic,
      );
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _goToStep2() {
    FocusScope.of(context).unfocus();
    final first = _toTitleCase(_firstCtrl.text);
    final last = _toTitleCase(_lastCtrl.text);
    if (first != _firstCtrl.text) _firstCtrl.text = first;
    if (last != _lastCtrl.text) _lastCtrl.text = last;
    if (!_step1Key.currentState!.validate()) return;
    if (_gender == null || _gender!.isEmpty) {
      setState(() => _error = 'Please select your gender.');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
    _pageCtrl.animateToPage(
      1,
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeInOutCubic,
    );
  }

  String _toTitleCase(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    return trimmed
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty
            ? ''
            : '${w[0].toUpperCase()}${w.length > 1 ? w.substring(1) : ''}')
        .join(' ');
  }

  /// Normalizes phone inputs like "+91 8601300911" → "8601300911" so they
  /// satisfy the live Vaaknow API rule (valid email or 10-digit phone number).
  String _normalizeContact(String raw) {
    final trimmed = raw.trim();
    if (trimmed.contains('@') || RegExp(r'[a-zA-Z]').hasMatch(trimmed)) {
      return trimmed;
    }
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

    setState(() {
      _contactTouched = true;
      _passTouched = true;
    });

    final contactErr = _validateContact(_contactCtrl.text);
    final passErr = _validatePassword(_passCtrl.text);
    final formValid = _step2Key.currentState!.validate();

    if (!formValid || contactErr != null) {
      _triggerShake();
      if (contactErr != null) {
        _scrollToKey(_contactFieldKey);
      } else if (passErr != null) {
        _scrollToKey(_passFieldKey);
      }
      return;
    }
    if (passErr != null) {
      _triggerShake();
      _scrollToKey(_passFieldKey);
      return;
    }

    if (!_acceptedTerms) {
      _triggerShake();
      setState(() => _error =
          'Please accept the Terms, Privacy Policy and Cookies Policy to continue.');
      return;
    }

    final contact = _normalizeContact(_contactCtrl.text);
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
          firstName: _toTitleCase(_firstCtrl.text),
          lastName: _toTitleCase(_lastCtrl.text),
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

  Future<void> _openGenderPicker() async {
    FocusScope.of(context).unfocus();
    const options = [
      (
        value: 'male',
        label: 'Male',
        icon: Icons.male_rounded,
        color: Color(0xFF1877F2),
      ),
      (
        value: 'female',
        label: 'Female',
        icon: Icons.female_rounded,
        color: Color(0xFFEC4899),
      ),
      (
        value: 'custom',
        label: 'Custom',
        icon: Icons.diversity_1_rounded,
        color: Color(0xFF8B5CF6),
      ),
    ];

    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 12, left: 4),
                  child: Text(
                    'Select your gender',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _navy,
                    ),
                  ),
                ),
                ...options.map((opt) {
                  final selected = _gender == opt.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: selected
                          ? _primaryBlue.withValues(alpha: 0.08)
                          : const Color(0xFFF6F9FC),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.of(ctx).pop(opt.value),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? _primaryBlue
                                  : const Color(0xFFE3EAF3),
                              width: selected ? 1.4 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: opt.color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  opt.icon,
                                  color: opt.color,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  opt.label,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: _navy,
                                  ),
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: _primaryBlue,
                                  size: 22,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _gender = picked;
        _error = null;
      });
    }
  }

  String _genderDisplayLabel() {
    switch (_gender) {
      case 'male':
        return 'Male';
      case 'female':
        return 'Female';
      case 'custom':
        return 'Custom';
      default:
        return 'Select your gender';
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
    required String label,
    required String hint,
    Widget? prefixIcon,
    Widget? suffixIcon,
    bool isValidState = false,
  }) {
    final activeBorderColor = isValidState
        ? _greenBottom
        : _primaryBlue;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: TextStyle(
        color: isValidState ? _greenBottom : _navy,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
      ),
      hintStyle: const TextStyle(
        color: Color(0xFF8B9AAF),
        fontSize: 14.3,
        fontWeight: FontWeight.w400,
      ),
      errorStyle: const TextStyle(
        color: AppColors.danger,
        fontSize: 11.8,
        fontWeight: FontWeight.w600,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: isValidState ? _greenBottom : _borderColor,
          width: isValidState ? 1.4 : 1.1,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: isValidState ? _greenBottom : _borderColor,
          width: isValidState ? 1.4 : 1.1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: activeBorderColor, width: 1.65),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.45),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.7),
      ),
    );
  }

  Widget _buildPasswordRequirementsBox(List<String> unmetRules) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD5A93A),
          width: 1.25,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 17,
                color: Color(0xFF9A6B06),
              ),
              SizedBox(width: 6),
              Text(
                'Password Requirements:',
                style: TextStyle(
                  fontSize: 13.8,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF9A6B06),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...unmetRules.map(
            (rule) => Padding(
              padding: const EdgeInsets.only(bottom: 4, left: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text(
                    '•  ',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFB58617),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      rule,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF6B531D),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
    bool muted = false,
  }) {
    final effectiveStart = muted ? const Color(0xFFB5C4D6) : startColor;
    final effectiveEnd = muted ? const Color(0xFF9DB0C6) : endColor;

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
          duration: const Duration(milliseconds: 180),
          height: 52,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [effectiveStart, effectiveEnd],
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: muted || _ctaPressed || isLoading
                ? [
                    BoxShadow(
                      color:
                          effectiveStart.withValues(alpha: muted ? 0.18 : 0.25),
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

  /// Clipped pastel hero banner using BoxFit.contain so the shield tip &
  /// floating bubbles NEVER crop on ANY mobile screen size or aspect ratio!
  Widget _buildClippedBanner({
    required double bannerHeight,
    required double topPad,
    required int stepNumber,
  }) {
    return Stack(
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
                  Color(0xFFE9F4FE),
                  Color(0xFFE6F8F3),
                ],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, topPad + 6, 8, 12),
              child: AnimatedBuilder(
                animation: _floatCtrl,
                builder: (context, child) {
                  final dy = -2.5 * math.sin(_floatCtrl.value * math.pi);
                  return Transform.translate(
                    offset: Offset(0, dy),
                    child: child,
                  );
                },
                child: Image.asset(
                  'assets/images/login_students_banner.jpg',
                  fit: BoxFit.contain,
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

        // Step pill badge
        Positioned(
          right: 16,
          top: topPad + 15,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFD6E9FF).withValues(alpha: 0.94),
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
              'Step $stepNumber',
              style: const TextStyle(
                color: Color(0xFF1A5FB4),
                fontSize: 12.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(double bottomPad) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            16,
            24,
            (bottomPad > 0 ? bottomPad : 14) + 10,
          ),
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
    );
  }

  Widget _buildStep1Page({
    required double bannerHeight,
    required double topPad,
    required double bottomPad,
    required int currentYear,
  }) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: _buildClippedBanner(
            bannerHeight: bannerHeight,
            topPad: topPad,
            stepNumber: 1,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: const Color(0xFFD0DFEE),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _navy.withValues(alpha: 0.08),
                    blurRadius: 26,
                    spreadRadius: -3,
                    offset: const Offset(0, 12),
                  ),
                  BoxShadow(
                    color: _primaryBlue.withValues(alpha: 0.05),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Form(
                key: _step1Key,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Create Account',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 15),
                    if (_step == 0) _buildErrorBanner(),
                    _buildRoleToggle(currentYear),
                    const SizedBox(height: 19),

                    TextFormField(
                      controller: _firstCtrl,
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: const [_TitleCaseFormatter()],
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: _inputDecoration(
                        label: 'First name',
                        hint: 'Enter your first name',
                        prefixIcon: const Icon(
                          Icons.person_outline_rounded,
                          color: _iconColor,
                          size: 20,
                        ),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter your first name'
                          : null,
                    ),
                    const SizedBox(height: 17),

                    TextFormField(
                      controller: _lastCtrl,
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: const [_TitleCaseFormatter()],
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: _inputDecoration(
                        label: 'Surname',
                        hint: 'Enter your surname',
                        prefixIcon: const Icon(
                          Icons.person_outline_rounded,
                          color: _iconColor,
                          size: 20,
                        ),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter your surname'
                          : null,
                    ),
                    const SizedBox(height: 17),

                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            onTap: _openGenderPicker,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 52,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _gender != null
                                      ? _primaryBlue.withValues(alpha: 0.65)
                                      : _borderColor,
                                  width: _gender != null ? 1.3 : 1.1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.wc_rounded,
                                    color: _iconColor,
                                    size: 21,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _genderDisplayLabel(),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: _gender != null
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: _gender != null
                                            ? _navy
                                            : const Color(0xFF8B9AAF),
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: _navy,
                                    size: 22,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 10,
                          top: -8,
                          child: Container(
                            color: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: const Text(
                              'Gender',
                              style: TextStyle(
                                color: _navy,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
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
              ),
            ),
          ),
        ),
        _buildFooter(bottomPad),
      ],
    );
  }

  Widget _buildStep2Page({
    required double bannerHeight,
    required double topPad,
    required double bottomPad,
    required int currentYear,
  }) {
    final years = List.generate(90, (i) => currentYear - i - 1);
    final maxDays = _daysInMonth(_dobYear, _dobMonth);
    final safeDay = _dobDay > maxDays ? maxDays : _dobDay;
    final ageBadgeText = _role == 'student' ? 'Ages 6–16' : 'Ages 18+';

    final contactValid =
        _contactCtrl.text.isNotEmpty && _validateContact(_contactCtrl.text) == null;
    final unmetRules = _unmetPasswordRules;
    final passValid = _passCtrl.text.isNotEmpty && unmetRules.isEmpty;
    final showRequirementsBox =
        (_passFocused || _passTouched) && unmetRules.isNotEmpty;

    return CustomScrollView(
      controller: _step2ScrollCtrl,
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: _buildClippedBanner(
            bannerHeight: bannerHeight,
            topPad: topPad,
            stepNumber: 2,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
            child: AnimatedBuilder(
              animation: _shakeCtrl,
              builder: (context, child) {
                final dx = math.sin(_shakeCtrl.value * math.pi * 4) *
                    6.0 *
                    (1 - _shakeCtrl.value);
                return Transform.translate(
                  offset: Offset(dx, 0),
                  child: child,
                );
              },
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: const Color(0xFFD0DFEE),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _navy.withValues(alpha: 0.08),
                      blurRadius: 26,
                      spreadRadius: -3,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: _primaryBlue.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Form(
                  key: _step2Key,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Create Account',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 15),
                      if (_step == 1) _buildErrorBanner(),

                      // Smart +91 mobile (exact 10 digits) / email field with live validation
                      Container(
                        key: _contactFieldKey,
                        child: TextFormField(
                          controller: _contactCtrl,
                          keyboardType: TextInputType.emailAddress,
                          inputFormatters: const [_SmartContactFormatter()],
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => setState(() {
                            _contactTouched = true;
                            if (_error != null &&
                                (_error!.contains('mobile') ||
                                    _error!.contains('email'))) {
                              _error = null;
                            }
                          }),
                          style: const TextStyle(
                            color: _navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: _inputDecoration(
                            label: 'Mobile number or email address',
                            hint: _isPhoneMode
                                ? 'Enter 10-digit number'
                                : 'name@gmail.com',
                            isValidState: _contactTouched && contactValid,
                            prefixIcon: _isPhoneMode
                                ? const Padding(
                                    padding:
                                        EdgeInsets.only(left: 12, right: 8),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '+91',
                                          style: TextStyle(
                                            color: _navy,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        SizedBox(
                                          height: 20,
                                          child: VerticalDivider(
                                            width: 1,
                                            thickness: 1.2,
                                            color: Color(0xFFCBD5E1),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : const Icon(
                                    Icons.mail_outline_rounded,
                                    color: _iconColor,
                                    size: 20,
                                  ),
                            suffixIcon: _contactTouched &&
                                    _contactCtrl.text.isNotEmpty
                                ? Icon(
                                    contactValid
                                        ? Icons.check_circle_rounded
                                        : Icons.error_outline_rounded,
                                    color: contactValid
                                        ? _greenBottom
                                        : AppColors.danger,
                                    size: 20,
                                  )
                                : null,
                          ),
                          validator: (v) =>
                              _contactTouched ? _validateContact(v) : null,
                        ),
                      ),
                      const SizedBox(height: 17),

                      // Password field with dynamic Password Requirements box
                      Container(
                        key: _passFieldKey,
                        child: TextFormField(
                          controller: _passCtrl,
                          focusNode: _passFocus,
                          obscureText: _obscure,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => setState(() => _passTouched = true),
                          style: const TextStyle(
                            color: _navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.0,
                          ),
                          decoration: _inputDecoration(
                            label: 'New password',
                            hint: 'Create a strong password',
                            isValidState: passValid,
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              color: _iconColor,
                              size: 20,
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: _iconColor,
                                size: 20,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: (v) =>
                              (_passTouched && (v ?? '').isEmpty)
                                  ? 'Enter a new password'
                                  : null,
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: showRequirementsBox
                            ? Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child:
                                    _buildPasswordRequirementsBox(unmetRules),
                              )
                            : const SizedBox.shrink(),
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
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
                              icon: const Icon(Icons.arrow_drop_down_rounded,
                                  color: _navy),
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
                              onChanged: (v) =>
                                  setState(() => _dobDay = v ?? 1),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
                            child: DropdownButtonFormField<int>(
                              initialValue: _dobMonth,
                              dropdownColor: Colors.white,
                              isExpanded: true,
                              icon: const Icon(Icons.arrow_drop_down_rounded,
                                  color: _navy),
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
                              onChanged: (v) =>
                                  setState(() => _dobMonth = v ?? 1),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
                            child: DropdownButtonFormField<int>(
                              initialValue: years.contains(_dobYear)
                                  ? _dobYear
                                  : years.first,
                              dropdownColor: Colors.white,
                              isExpanded: true,
                              icon: const Icon(Icons.arrow_drop_down_rounded,
                                  color: _navy),
                              style: const TextStyle(
                                color: _navy,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: _dobDropdownDecoration(),
                              items: years
                                  .map((y) => DropdownMenuItem(
                                        value: y,
                                        child: Text('$y'),
                                      ))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _dobYear = v ?? _dobYear),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Required Terms & Privacy acceptance checkbox
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() {
                          _acceptedTerms = !_acceptedTerms;
                          if (_acceptedTerms &&
                              (_error?.contains('Terms') ?? false)) {
                            _error = null;
                          }
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _acceptedTerms
                                ? const Color(0xFFF0FDF4)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: _acceptedTerms
                                  ? const Color(0xFF86EFAC)
                                  : const Color(0xFFE2E8F0),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  value: _acceptedTerms,
                                  activeColor: _greenBottom,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  side: const BorderSide(
                                    color: Color(0xFF94A3B8),
                                    width: 1.4,
                                  ),
                                  onChanged: (val) => setState(() {
                                    _acceptedTerms = val ?? false;
                                    if (_acceptedTerms &&
                                        (_error?.contains('Terms') ?? false)) {
                                      _error = null;
                                    }
                                  }),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Wrap(
                                    children: [
                                      const Text(
                                        'I agree to the ',
                                        style: TextStyle(
                                          fontSize: 12.2,
                                          color: _subtext,
                                          height: 1.4,
                                        ),
                                      ),
                                      _policyLink('Terms'),
                                      const Text(', ',
                                          style: TextStyle(
                                              fontSize: 12.2, color: _subtext)),
                                      _policyLink('Privacy Policy'),
                                      const Text(' and ',
                                          style: TextStyle(
                                              fontSize: 12.2, color: _subtext)),
                                      _policyLink('Cookies Policy'),
                                      const Text('.',
                                          style: TextStyle(
                                              fontSize: 12.2, color: _subtext)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      _buildGradientButton(
                        label: 'Sign Up',
                        icon: Icons.check_rounded,
                        startColor: _greenTop,
                        endColor: _greenBottom,
                        onTap: _submit,
                        isLoading: _loading,
                        muted: !_acceptedTerms,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        _buildFooter(bottomPad),
      ],
    );
  }

  Widget _policyLink(String text) {
    return GestureDetector(
      onTap: () => _showPolicySheet(text),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.2,
          color: _linkBlue,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline,
          decorationColor: Color(0xFFBFDBFE),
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
        borderSide: const BorderSide(color: _borderColor, width: 1.1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _borderColor, width: 1.1),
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
    final bannerHeight = (screen.height * 0.28).clamp(200.0, 270.0) + topPad;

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
          body: PageView(
            controller: _pageCtrl,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildStep1Page(
                bannerHeight: bannerHeight,
                topPad: topPad,
                bottomPad: bottomPad,
                currentYear: currentYear,
              ),
              _buildStep2Page(
                bannerHeight: bannerHeight,
                topPad: topPad,
                bottomPad: bottomPad,
                currentYear: currentYear,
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
    path.lineTo(0, size.height - 24);
    path.quadraticBezierTo(
      size.width * 0.5,
      size.height + 20,
      size.width,
      size.height - 24,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
