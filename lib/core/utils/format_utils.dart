import 'package:intl/intl.dart';

class FormatUtils {
  FormatUtils._();

  static String relativeTime(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '';
    final date = DateTime.tryParse(isoDate)?.toLocal();
    if (date == null) return '';

    final diff = DateTime.now().difference(date);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday · ${DateFormat.jm().format(date)}';
    if (diff.inDays <= 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d, y').format(date);
  }

  static String messageTime(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '';
    final date = DateTime.tryParse(isoDate)?.toLocal();
    if (date == null) return '';
    return DateFormat.jm().format(date);
  }

  static String formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1).replaceAll('.0', '')}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1).replaceAll('.0', '')}K';
    return count.toString();
  }

  static String formatTimer(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = (safe ~/ 60).toString().padLeft(2, '0');
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  static String defaultAvatarAsset(String? gender) {
    if (gender?.toLowerCase() == 'female') {
      return 'assets/images/avatar_female.png';
    }
    return 'assets/images/avatar_male.png';
  }
}
