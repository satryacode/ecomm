/// One line of a sale that the server has already recorded.
class TransactionItem {
  final int menuItemId;
  final String name;
  final int quantity;
  final int price;
  final int subtotal;

  const TransactionItem({
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.price,
    required this.subtotal,
  });

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      menuItemId: json['menu_item_id'] as int,
      name: json['name'] as String,
      quantity: json['quantity'] as int,
      price: json['price'] as int,
      subtotal: json['subtotal'] as int,
    );
  }
}
