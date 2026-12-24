const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `22 Dec 2026, 14:05:09`
String formatDateTime(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.day} ${_months[time.month - 1]} ${time.year}, '
      '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
}

/// `14:05`
String formatTime(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}';
}

/// `Today`, `Yesterday`, or `22 Dec 2026`, relative to [now].
String formatDay(DateTime time, {required DateTime now}) {
  final day = DateTime(time.year, time.month, time.day);
  final today = DateTime(now.year, now.month, now.day);
  final daysAgo = today.difference(day).inHours / 24;
  if (daysAgo.round() == 0) return 'Today';
  if (daysAgo.round() == 1) return 'Yesterday';
  return '${time.day} ${_months[time.month - 1]} ${time.year}';
}
