/// One card in the catalogue, as the server describes it.
class MenuItem {
  final int id;
  final String name;
  final String category;
  final int price;
  final int stock;

  /// Full address of the photo, built by the server. Null when the item has
  /// no photo.
  final String? imageUrl;

  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.stock,
    this.imageUrl,
  });

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id'] as int,
      name: json['name'] as String,
      category: json['category'] as String,
      price: json['price'] as int,
      stock: json['stock'] as int,
      imageUrl: json['image_url'] as String?,
    );
  }

  bool get isSoldOut => stock == 0;
  bool get isFood => category == 'food';
}
