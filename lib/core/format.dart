String _two(int n) => n.toString().padLeft(2, '0');

/// تاريخ ووقت بتوقيت الجهاز: 9/12/2026 - 8:30 ص
String formatDateTimeAr(DateTime utc) {
  final d = utc.toLocal();
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final suffix = d.hour < 12 ? 'ص' : 'م';
  return '${d.day}/${d.month}/${d.year} - $h12:${_two(d.minute)} $suffix';
}

/// عدّاد الامتحان: 01:25:09 أو 25:09.
String formatCountdown(Duration d) {
  final v = d.isNegative ? Duration.zero : d;
  final h = v.inHours;
  final m = v.inMinutes % 60;
  final s = v.inSeconds % 60;
  return h > 0 ? '$h:${_two(m)}:${_two(s)}' : '${_two(m)}:${_two(s)}';
}

/// مدة تقريبية: بعد 3 أيام، بعد 5 ساعات، بعد 12 دقيقة.
String formatUntilAr(Duration d) {
  if (d.inDays >= 1) return 'بعد ${d.inDays} يوم';
  if (d.inHours >= 1) return 'بعد ${d.inHours} ساعة';
  final m = d.inMinutes < 1 ? 1 : d.inMinutes;
  return 'بعد $m دقيقة';
}
