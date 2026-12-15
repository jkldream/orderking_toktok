/// 알림 목록의 상대 시간 — '방금', '12분 전', '3시간 전', '어제', '12월 9일'.
///
/// [now]를 주면 그 시각을 기준으로 셉니다. (테스트용)
String relativeTimeLabel(DateTime createdAt, {DateTime? now}) {
  final base = now ?? DateTime.now();
  final diff = base.difference(createdAt);

  if (diff.inSeconds < 60) return '방금';
  if (diff.inMinutes < 60) return '${diff.inMinutes}분 전';

  final createdDay =
      DateTime(createdAt.year, createdAt.month, createdAt.day);
  final today = DateTime(base.year, base.month, base.day);
  final dayGap = today.difference(createdDay).inDays;

  if (dayGap <= 0) return '${diff.inHours}시간 전';
  if (dayGap == 1) return '어제';
  if (createdAt.year == base.year) {
    return '${createdAt.month}월 ${createdAt.day}일';
  }
  return '${createdAt.year}.${createdAt.month}.${createdAt.day}';
}

/// 오늘 것인가 — 목록의 '오늘 / 이전' 구분에 씁니다.
bool isToday(DateTime time, {DateTime? now}) {
  final base = now ?? DateTime.now();
  return time.year == base.year &&
      time.month == base.month &&
      time.day == base.day;
}
