import 'package:intl/intl.dart';

final _currencyFormat = NumberFormat.currency(symbol: '\$', decimalDigits: 2);
final _dateFormat = DateFormat('d MMM yyyy');

String formatCurrency(num value) => _currencyFormat.format(value);

String formatDate(DateTime date) => _dateFormat.format(date.toLocal());

/// 12890 -> "12.9k", 950 -> "950". Used for review counts.
String compactCount(int n) {
  if (n >= 100000) return '${(n / 1000).round()}k';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
  return '$n';
}

final _shortDayFormat = DateFormat('EEE, d MMM');

/// "Mon, 1 Dec": used for delivery estimates.
String formatShortDay(DateTime date) => _shortDayFormat.format(date);
