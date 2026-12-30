/// أدوات تنسيق الوقت وحجم الملفات للواجهة العربية مع مراعاة قواعد الجمع العربي.
class TimeFormatter {
  TimeFormatter._();

  /// Formats a [Duration] into "MM:SS" or "H:MM:SS" when >= 1 hour.
  static String formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(0, 86400 * 10);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  /// Formats a byte count into a human-readable Arabic size label.
  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 ك.ب';
    const kb = 1024;
    const mb = kb * 1024;
    const gb = mb * 1024;
    if (bytes >= gb) {
      return '${(bytes / gb).toStringAsFixed(2)} ج.ب';
    }
    if (bytes >= mb) {
      return '${(bytes / mb).toStringAsFixed(1)} م.ب';
    }
    return '${(bytes / kb).toStringAsFixed(0)} ك.ب';
  }

  /// Formats relative Arabic time with proper singular / dual / plural grammar.
  static String formatRelativeTime(DateTime dateTime, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(dateTime);
    if (diff.inMinutes < 1) return 'الآن';

    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      if (m == 1) return 'منذ دقيقة';
      if (m == 2) return 'منذ دقيقتين';
      if (m <= 10) return 'منذ $m دقائق';
      return 'منذ $m دقيقة';
    }

    if (diff.inHours < 24) {
      final h = diff.inHours;
      if (h == 1) return 'منذ ساعة';
      if (h == 2) return 'منذ ساعتين';
      if (h <= 10) return 'منذ $h ساعات';
      return 'منذ $h ساعة';
    }

    final d = diff.inDays;
    if (d == 1) return 'أمس';
    if (d == 2) return 'منذ يومين';
    if (d < 7) return 'منذ $d أيام';
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }
}
