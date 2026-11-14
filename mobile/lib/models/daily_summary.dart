import 'transaction.dart';

/// The history screen's payload: one day's income and its sales.
class DailySummary {
  final String date;
  final int totalIncome;
  final int transactionCount;
  final List<Transaction> transactions;

  const DailySummary({
    required this.date,
    required this.totalIncome,
    required this.transactionCount,
    required this.transactions,
  });

  factory DailySummary.fromJson(Map<String, dynamic> json) {
    return DailySummary(
      date: json['date'] as String,
      totalIncome: json['total_income'] as int,
      transactionCount: json['transaction_count'] as int,
      transactions: (json['transactions'] as List)
          .map((e) => Transaction.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
