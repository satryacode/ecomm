import 'transaction_item.dart';

/// A sale recorded by the server.
class Transaction {
  final int id;
  final String status;
  final int total;
  final DateTime? paidAt; // null until the sale is completed
  final List<TransactionItem> items;

  const Transaction({
    required this.id,
    required this.status,
    required this.total,
    required this.paidAt,
    required this.items,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id'] as int,
      status: json['status'] as String,
      total: json['total'] as int,
      paidAt: json['paid_at'] == null
          ? null
          : DateTime.parse(json['paid_at'] as String),
      items: (json['items'] as List)
          .map((e) => TransactionItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  bool get isPending => status == 'pending';
}
