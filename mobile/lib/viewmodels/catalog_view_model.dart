import 'package:flutter/foundation.dart';

import '../models/cart_line.dart';
import '../models/menu_item.dart';
import '../models/transaction.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';

/// State behind the catalogue screen: the menu, and the cart being built.
class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel(this._api);

  final ApiService _api;

  // The menu exactly as the server sent it. foods and drinks are derived.
  List<MenuItem> _menuItems = [];
  final List<CartLine> _cart = [];

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  List<MenuItem> get foods =>
      _menuItems.where((item) => item.category == 'food').toList();
  List<MenuItem> get drinks =>
      _menuItems.where((item) => item.category == 'drink').toList();

  List<CartLine> get cart => List.unmodifiable(_cart);

  int get cartItemCount => _cart.fold(0, (sum, line) => sum + line.quantity);
  int get cartTotal => _cart.fold(0, (sum, line) => sum + line.subtotal);

  /// 0 when the item is not in the cart.
  int quantityOf(MenuItem item) {
    for (final line in _cart) {
      if (line.menuItem.id == item.id) return line.quantity;
    }
    return 0;
  }

  Future<void> loadMenuItems() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _menuItems = await _api.fetchMenuItems();
      _syncCartWithStock();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// The server owns the stock, so the cart follows the server rather than
  /// the snapshot taken when the item was tapped. Without this a cashier
  /// could hold 4 of something the kitchen only has 2 of.
  void _syncCartWithStock() {
    for (final line in _cart) {
      for (final fresh in _menuItems) {
        if (fresh.id == line.menuItem.id) {
          line.menuItem = fresh;
          if (line.quantity > fresh.stock) line.quantity = fresh.stock;
          break;
        }
      }
    }

    final freshIds = _menuItems.map((item) => item.id).toSet();
    _cart.removeWhere(
      (line) => line.quantity == 0 || !freshIds.contains(line.menuItem.id),
    );
  }

  // The three edits below do nothing while [checkout] is in flight. The sale
  // already sent holds the cart as it was, and finishSale() empties the whole
  // cart, so a later change would be dropped without ever being charged.

  void addToCart(MenuItem item) {
    if (_isSubmitting || item.isSoldOut) return;

    for (final line in _cart) {
      if (line.menuItem.id == item.id) {
        increase(line);
        return;
      }
    }
    _cart.add(CartLine(menuItem: item, quantity: 1));
    notifyListeners();
  }

  void increase(CartLine line) {
    if (_isSubmitting || line.quantity >= line.menuItem.stock) return;
    line.quantity++;
    notifyListeners();
  }

  void decrease(CartLine line) {
    if (_isSubmitting) return;
    line.quantity--;
    if (line.quantity <= 0) _cart.remove(line);
    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    notifyListeners();
  }

  /// Sends the cart to the server. Returns null on failure, with
  /// [errorMessage] set. The cart is kept: the payment screen can still be
  /// cancelled, and [finishSale] is what clears it.
  Future<Transaction?> checkout() async {
    if (_isSubmitting) return null;

    if (_cart.isEmpty) {
      _errorMessage = 'Keranjang masih kosong.';
      notifyListeners();
      return null;
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      return await _api.createTransaction(_cart);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// The sale is done: empty the cart and fetch the stock it used up.
  Future<void> finishSale() async {
    clearCart();
    await loadMenuItems();
  }
}
