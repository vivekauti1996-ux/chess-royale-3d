String formatClock(int ms) {
  if (ms < 0) ms = 0;
  final totalSec = (ms / 1000).ceil();
  final m = totalSec ~/ 60;
  final s = totalSec % 60;
  if (ms < 20000 && ms > 0) {
    final tenths = (ms % 1000) ~/ 100;
    return '${m.toString().padLeft(2, '0')}:${(ms ~/ 1000).toString().padLeft(2, '0')}.$tenths';
  }
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

String formatDuration(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  if (m >= 60) return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
  return '${m}m ${s.toString().padLeft(2, '0')}s';
}

String formatDate(int millis) {
  final d = DateTime.fromMillisecondsSinceEpoch(millis);
  const mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${mon[d.month - 1]} ${d.year}';
}
