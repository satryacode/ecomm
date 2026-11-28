import 'package:flutter_test/flutter_test.dart';
import 'package:kantin_pos/models/cart_line.dart';
import 'package:kantin_pos/models/daily_summary.dart';
import 'package:kantin_pos/models/menu_item.dart';
import 'package:kantin_pos/models/transaction.dart';

void main() {
  test('MenuItem.fromJson reads one catalogue card', () {
    final item = MenuItem.fromJson({
      'id': 1, 'name': 'Nasi Goreng', 'category': 'food', 'price': 10000, 'stock': 15,
    });
    expect(item.id, 1);
    expect(item.name, 'Nasi Goreng');
    expect(item.price, 10000);
    expect(item.stock, 15);
    expect(item.isFood, isTrue);
    expect(item.isSoldOut, isFalse);
  });

  test('MenuItem with zero stock is sold out', () {
    final item = MenuItem.fromJson(
        {'id': 9, 'name': 'Lumpia', 'category': 'food', 'price': 5000, 'stock': 0});
    expect(item.isSoldOut, isTrue);
  });

  test('MenuItem.fromJson reads the photo URL the server sends', () {
    final item = MenuItem.fromJson({
      'id': 1, 'name': 'Nasi Goreng', 'category': 'food', 'price': 10000, 'stock': 15,
      'image_url': 'http://h/images/menu/a.jpg',
    });
    expect(item.imageUrl, 'http://h/images/menu/a.jpg');
  });

  test('MenuItem.fromJson keeps a null image_url as null', () {
    final item = MenuItem.fromJson({
      'id': 9, 'name': 'Lumpia', 'category': 'food', 'price': 5000, 'stock': 3,
      'image_url': null,
    });
    expect(item.imageUrl, isNull);
  });

  test('Transaction.fromJson reads a pending sale with no paid_at', () {
    final tx = Transaction.fromJson({
      'id': 8, 'status': 'pending', 'total': 23000, 'paid_at': null,
      'items': [
        {'menu_item_id': 1, 'name': 'Nasi Goreng', 'quantity': 2, 'price': 10000, 'subtotal': 20000},
        {'menu_item_id': 13, 'name': 'Es Teh Manis', 'quantity': 1, 'price': 3000, 'subtotal': 3000},
      ],
    });
    expect(tx.id, 8);
    expect(tx.isPending, isTrue);
    expect(tx.total, 23000);
    expect(tx.paidAt, isNull);
    expect(tx.items, hasLength(2));
    expect(tx.items.first.name, 'Nasi Goreng');
    expect(tx.items.first.subtotal, 20000);
  });

  test('Transaction.fromJson parses the paid_at the server sends', () {
    final tx = Transaction.fromJson({
      'id': 8, 'status': 'paid', 'total': 23000,
      'paid_at': '2026-11-14T13:42:07+07:00', 'items': [],
    });
    expect(tx.isPending, isFalse);
    expect(tx.paidAt, isNotNull);
    expect(tx.paidAt!.toUtc(), DateTime.utc(2026, 11, 14, 6, 42, 7));
  });

  test('DailySummary.fromJson reads the history screen payload', () {
    final summary = DailySummary.fromJson({
      'date': '2026-11-14', 'total_income': 92000, 'transaction_count': 2,
      'transactions': [
        {'id': 7, 'status': 'paid', 'total': 50000, 'paid_at': '2026-11-14T13:42:07+07:00', 'items': []},
        {'id': 6, 'status': 'paid', 'total': 42000, 'paid_at': '2026-11-14T10:01:00+07:00', 'items': []},
      ],
    });
    expect(summary.date, '2026-11-14');
    expect(summary.totalIncome, 92000);
    expect(summary.transactionCount, 2);
    expect(summary.transactions, hasLength(2));
    expect(summary.transactions.first.id, 7);
  });

  test('DailySummary.fromJson accepts a day with no sales', () {
    final summary = DailySummary.fromJson({
      'date': '2026-11-20', 'total_income': 0, 'transaction_count': 0, 'transactions': [],
    });
    expect(summary.totalIncome, 0);
    expect(summary.transactionCount, 0);
    expect(summary.transactions, isEmpty);
  });

  test('CartLine computes a subtotal and serialises only what the API reads', () {
    final line = CartLine(
      menuItem: const MenuItem(id: 1, name: 'Nasi Goreng', category: 'food', price: 10000, stock: 15),
      quantity: 3,
    );
    expect(line.subtotal, 30000);
    expect(line.toJson(), {'menu_item_id': 1, 'quantity': 3});
  });
}
