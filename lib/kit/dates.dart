const List<String> kDays = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const List<String> kMonths = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
String two(int n) => n.toString().padLeft(2, '0');
String mon3(DateTime d) => kMonths[d.month - 1].substring(0, 3);
String day3(DateTime d) => kDays[d.weekday - 1].substring(0, 3);
String fmtDate(DateTime d) => '${d.day} ${mon3(d)} ${d.year}';
String fmtLongDate(DateTime d) =>
    '${kDays[d.weekday - 1]}, ${d.day} ${kMonths[d.month - 1]} ${d.year}';
String fmtTime(DateTime d, {required bool h24, bool seconds = false}) {
  final String s = seconds ? ':${two(d.second)}' : '';
  if (h24) return '${two(d.hour)}:${two(d.minute)}$s';
  final int h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${two(d.minute)}$s ${d.hour < 12 ? 'AM' : 'PM'}';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
