import 'menu_item.dart';

/// One row of the cart. Built in the app, never sent by the server.
class CartLine {
  // Not final: the cart refreshes the item and clamps the quantity
  // against the server's stock.
  MenuItem menuItem;
  int quantity;

  CartLine({required this.menuItem, required this.quantity});

  int get subtotal => menuItem.price * quantity;

  // The only toJson in the app: the cart is the only thing we ever send.
  // The server reads just the id and the quantity; it works out prices itself.
  Map<String, dynamic> toJson() {
    return {'menu_item_id': menuItem.id, 'quantity': quantity};
  }
}
