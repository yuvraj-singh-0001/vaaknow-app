import 'package:flutter/material.dart';
import '../network/api_client.dart';
import '../theme/app_theme.dart';

class ReportSheet {
  ReportSheet._();

  static const List<Map<String, String>> _reasons = [
    {'value': 'bullying', 'label': 'Bullying or harassment'},
    {'value': 'inappropriate', 'label': 'Inappropriate or unsafe content'},
    {'value': 'spam', 'label': 'Spam or scam'},
    {'value': 'misinformation', 'label': 'False or misleading information'},
    {'value': 'other', 'label': 'Something else'},
  ];

  static Future<void> show(
    BuildContext context, {
    required String targetType, // 'post', 'reel', 'comment', or 'user'
    required String targetId,
    String title = 'Report Content',
  }) async {
    String selectedReason = 'bullying';
    final detailsCtrl = TextEditingController();
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.flag_rounded,
                      color: AppColors.danger,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Help keep Vaaknow safe for students. Select a reason below:',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: Theme.of(ctx).hintColor,
                  ),
                ),
                const SizedBox(height: 12),
                ..._reasons.map((item) {
                  final value = item['value']!;
                  final active = selectedReason == value;
                  return InkWell(
                    onTap: submitting
                        ? null
                        : () => setModalState(() => selectedReason = value),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active
                              ? AppColors.primary
                              : Theme.of(ctx).dividerColor,
                          width: active ? 1.5 : 1,
                        ),
                        color: active
                            ? AppColors.primary.withValues(alpha: 0.08)
                            : Colors.transparent,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            active
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: active
                                ? AppColors.primary
                                : Theme.of(ctx).hintColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item['label']!,
                              style: TextStyle(
                                fontSize: 14.2,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 6),
                TextField(
                  controller: detailsCtrl,
                  enabled: !submitting,
                  maxLines: 2,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Extra details (optional)',
                    hintText: 'Tell our safety team what happened...',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                          setModalState(() => submitting = true);
                          try {
                            final res = await ApiClient.dio.post(
                              '/reports',
                              data: {
                                'targetType': targetType,
                                'targetId': targetId,
                                'reason': selectedReason,
                                'details': detailsCtrl.text.trim(),
                              },
                            );
                            final msg =
                                (res.data as Map<String, dynamic>?)?['message']
                                    ?.toString() ??
                                'Report submitted for review.';
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(msg)),
                              );
                            }
                          } catch (e) {
                            setModalState(() => submitting = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(ApiClient.extractError(e))),
                              );
                            }
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Submit Report',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    detailsCtrl.dispose();
  }
}
