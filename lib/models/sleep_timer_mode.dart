enum SleepTimerMode {
  off,
  minutes15,
  minutes30,
  minutes60,
  endOfSurah;

  String get arabicLabel {
    switch (this) {
      case SleepTimerMode.off:
        return 'إيقاف المؤقت';
      case SleepTimerMode.minutes15:
        return '15 دقيقة';
      case SleepTimerMode.minutes30:
        return '30 دقيقة';
      case SleepTimerMode.minutes60:
        return '60 دقيقة';
      case SleepTimerMode.endOfSurah:
        return 'نهاية السورة الحالية';
    }
  }

  Duration? get duration {
    switch (this) {
      case SleepTimerMode.minutes15:
        return const Duration(minutes: 15);
      case SleepTimerMode.minutes30:
        return const Duration(minutes: 30);
      case SleepTimerMode.minutes60:
        return const Duration(minutes: 60);
      case SleepTimerMode.off:
      case SleepTimerMode.endOfSurah:
        return null;
    }
  }
}
