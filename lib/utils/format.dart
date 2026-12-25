String timeAgo(DateTime time, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  return diff.inDays == 1 ? 'yesterday' : '${diff.inDays} days ago';
}

String formatKm(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  if (km < 10 && km != km.roundToDouble()) return '${km.toStringAsFixed(1)} km';
  final digits = km.round().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => ' ',
  );
  return '$grouped km';
}

/// `25 Dec, 14:05` in local time.
String formatDateTime(DateTime time) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final t = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.day} ${months[t.month - 1]}, ${two(t.hour)}:${two(t.minute)}';
}

String formatCoordinates(double lat, double lng) =>
    '${lat.abs().toStringAsFixed(3)}° ${lat >= 0 ? 'N' : 'S'}, '
    '${lng.abs().toStringAsFixed(3)}° ${lng >= 0 ? 'E' : 'W'}';

String plural(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';
