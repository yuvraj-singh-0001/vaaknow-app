import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import 'auth_provider.dart';

class SuspendedScreen extends ConsumerWidget {
  final String? until;
  const SuspendedScreen({super.key, this.until});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parsed = until != null ? DateTime.tryParse(until!)?.toLocal() : null;
    final untilText = parsed != null ? parsed.toString().substring(0, 16) : '24 hours';

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.gpp_bad_rounded, color: AppColors.danger, size: 46),
              ),
              const SizedBox(height: 20),
              const Text(
                'Account Temporarily Suspended',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Text(
                'Your account violated Vaaknow safety guidelines (3-Strike Policy) and is suspended until $untilText.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () => ref.read(authProvider.notifier).logout(),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                  child: const Text('Back to Login'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
