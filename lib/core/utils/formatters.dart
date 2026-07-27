import 'package:intl/intl.dart';

import '../../shared/models/payment.dart';

final _currencyFormat = NumberFormat.currency(symbol: '\$', decimalDigits: 2);
final _dateFormat = DateFormat('d MMM yyyy');

String formatCurrency(num value) => _currencyFormat.format(value);

String formatDate(DateTime date) => _dateFormat.format(date.toLocal());

String paymentStatusLabel(PaymentStatus status) {
  switch (status) {
    case PaymentStatus.pending:
      return 'Pending verification';
    case PaymentStatus.paid:
      return 'Paid';
    case PaymentStatus.failed:
      return 'Failed';
    case PaymentStatus.refunded:
      return 'Refunded';
  }
}
