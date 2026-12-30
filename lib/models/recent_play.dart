class RecentPlay {
  final int surahNumber;
  final String reciterId;
  final int positionMs;
  final int durationMs;
  final DateTime playedAt;

  const RecentPlay({
    required this.surahNumber,
    required this.reciterId,
    required this.positionMs,
    required this.durationMs,
    required this.playedAt,
  });

  double get progress {
    if (durationMs <= 0) return 0.0;
    return (positionMs / durationMs).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'reciterId': reciterId,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'playedAt': playedAt.toIso8601String(),
      };

  factory RecentPlay.fromJson(Map<String, dynamic> json) {
    return RecentPlay(
      surahNumber: (json['surahNumber'] as num).toInt(),
      reciterId: json['reciterId'] as String,
      positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      playedAt: DateTime.tryParse(json['playedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
