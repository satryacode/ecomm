// Formatting helpers for money, dates and times.
// We avoid the `intl` package: it is a whole dependency for a handful of words.

import 'models/transaction.dart';

const List<String> _dayNames = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

const List<String> _monthNames = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// 92000 -> "Rp92.000". Expects a non-negative amount.
String formatRupiah(int amount) {
  final digits = amount.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    // Put a dot before every group of three digits, counting from the right.
    final digitsLeft = digits.length - i;
    if (i > 0 && digitsLeft % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return 'Rp$buffer';
}

/// 2026-01-05 -> "2026-01-05", the format the API expects in query strings.
String formatDateParam(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

/// 2026-11-14 -> "Sabtu, 14 November 2026".
String formatDateIndonesian(DateTime date) {
  final dayName = _dayNames[date.weekday - 1];
  final monthName = _monthNames[date.month - 1];
  return '$dayName, ${date.day} $monthName ${date.year}';
}

/// 13:42 -> "13:42", 9:05 -> "09:05".
String formatTime(DateTime dateTime) {
  final hour = dateTime.hour.toString().padLeft(2, '0');
  final minute = dateTime.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// A paid sale as one line: "#0037  13:42".
String formatTransactionTitle(Transaction tx) {
  // paidAt! is safe only because the history endpoint returns paid
  // transactions exclusively, and a paid transaction always has a paid_at.
  // Do not call this on a pending or failed sale.
  final id = tx.id.toString().padLeft(4, '0');
  return '#$id  ${formatTime(tx.paidAt!.toLocal())}';
}
