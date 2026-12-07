import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Pemformat kecil untuk layar Leave Permission (teks berbahasa Inggris, sama
/// seperti layar Leave Request dan Overtime Request).

/// Contoh: 9:05 → "09:05".
String formatPermissionTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

/// Menit sejak tengah malam, untuk membandingkan dua jam di hari yang sama.
int permissionMinutesOfDay(TimeOfDay time) => time.hour * 60 + time.minute;

/// Jumlah hari kalender dari [start] sampai [end], keduanya ikut dihitung
/// (3 Mar sampai 5 Mar = 3).
///
/// PERKIRAAN: server bisa menghitung berbeda (mis. melewati akhir pekan atau
/// hari libur). Begitu API tersedia, "Total Days" dari server yang jadi acuan.
int permissionCalendarDays(DateTime start, DateTime end) {
  final from = DateTime.utc(start.year, start.month, start.day);
  final to = DateTime.utc(end.year, end.month, end.day);
  return to.difference(from).inDays + 1;
}

/// 1 → "1 day", 3 → "3 days".
String formatPermissionDays(int days) => days == 1 ? '1 day' : '$days days';

/// Contoh: "Mon, 7 Dec 2026".
String formatPermissionDate(DateTime date) =>
    DateFormat('EEE, d MMM yyyy', 'en_US').format(date);

/// Satu hari → "Mon, 7 Dec 2026"; beberapa hari → "7 Dec 2026 – 9 Dec 2026".
String formatPermissionDateRange(DateTime start, DateTime end) {
  final sameDay = start.year == end.year &&
      start.month == end.month &&
      start.day == end.day;
  if (sameDay) return formatPermissionDate(start);

  final format = DateFormat('d MMM yyyy', 'en_US');
  return '${format.format(start)} – ${format.format(end)}';
}
