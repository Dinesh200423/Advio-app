import 'package:intl/intl.dart';

const _symbols = {'INR': '₹', 'USD': r'$', 'EUR': '€', 'GBP': '£', 'AED': 'AED '};

String money(double amount, [String currency = 'INR']) {
  final symbol = _symbols[currency] ?? '$currency ';
  final whole = amount == amount.roundToDouble();
  final format = NumberFormat.currency(
    locale: currency == 'INR' ? 'en_IN' : 'en_US',
    symbol: symbol,
    decimalDigits: whole ? 0 : 2,
  );
  return format.format(amount);
}

String shortDate(DateTime d, [DateTime? now]) {
  final sameYear = now == null || d.year == now.year;
  return DateFormat(sameYear ? 'd MMM' : 'd MMM y').format(d);
}

/// "Today", "Tomorrow", "Yesterday", "3 days ago", or a short date when it is far off.
String relativeDay(DateTime d, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
  return switch (diff) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    < 0 && > -8 => '${-diff} days ago',
    > 1 && < 8 => 'In $diff days',
    _ => shortDate(d, now),
  };
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return parts.length == 1
      ? parts.first[0].toUpperCase()
      : '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';
