import 'package:flutter_test/flutter_test.dart';
import 'package:kantin_pos/models/menu_item.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/views/widgets/menu_card.dart';
import 'package:kantin_pos/views/widgets/menu_image.dart';
import 'package:material_ui/material_ui.dart';

/// One card at the size it gets at the 1280 reference width.
Widget _wrap(Widget child, {double width = 175, double height = 236}) {
  return MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, height: height, child: child),
      ),
    ),
  );
}

MenuItem _item({
  String name = 'Nasi Goreng',
  int stock = 15,
  String? imageUrl,
}) {
  return MenuItem(
    id: 1,
    name: name,
    category: 'food',
    price: 10000,
    stock: stock,
    imageUrl: imageUrl,
  );
}

Color? _textColor(WidgetTester tester, String text) {
  return tester.widget<Text>(find.text(text)).style?.color;
}

/// The colour the card is actually painted in.
Color? _cardColor(WidgetTester tester) {
  return tester
      .widget<Material>(find
          .descendant(of: find.byType(Card), matching: find.byType(Material))
          .first)
      .color;
}

void main() {
  testWidgets('a card shows name, price and remaining stock', (tester) async {
    var taps = 0;

    await tester.pumpWidget(_wrap(
        MenuCard(item: _item(), quantityInCart: 0, onTap: () => taps++)));

    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.text('Rp10.000'), findsOneWidget);
    expect(find.text('Sisa 15'), findsOneWidget);

    await tester.tap(find.byType(MenuCard));
    expect(taps, 1);
  });

  testWidgets('the photo sits on top of the card at 4:3', (tester) async {
    await tester.pumpWidget(
        _wrap(MenuCard(item: _item(), quantityInCart: 0, onTap: () {})));

    final photo = tester.getRect(find.byType(MenuImage));
    final card = tester.getRect(find.byType(MenuCard));
    expect(photo.topLeft, card.topLeft);
    expect(photo.width, 175);
    expect(photo.height, closeTo(175 * 3 / 4, 0.01));
    expect(tester.getTopLeft(find.text('Nasi Goreng')).dy,
        greaterThanOrEqualTo(photo.bottom));
  });

  testWidgets('the card hands the item photo URL to MenuImage',
      (tester) async {
    const url = 'http://h/images/menu/card.jpg';

    await tester.pumpWidget(_wrap(MenuCard(
        item: _item(imageUrl: url), quantityInCart: 0, onTap: () {})));

    final photo = tester.widget<MenuImage>(find.byType(MenuImage));
    expect(photo.url, url);
    expect(photo.soldOut, isFalse);

    // Let the (failing) test request finish before the test ends.
    await tester.pumpAndSettle();
  });

  // Review Focus 1: a photo that cannot load must not disable the card.
  testWidgets('a card whose photo fails to load stays tappable',
      (tester) async {
    var taps = 0;

    await tester.pumpWidget(_wrap(MenuCard(
        item: _item(imageUrl: 'http://h/images/menu/card-missing.jpg'),
        quantityInCart: 0,
        onTap: () => taps++)));
    final before = tester.getSize(find.byType(MenuImage));

    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('menu-image-placeholder')),
        findsOneWidget);
    expect(tester.getSize(find.byType(MenuImage)), before);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(MenuImage));
    expect(taps, 1);
  });

  testWidgets('an item in the cart wears its count on the photo',
      (tester) async {
    await tester.pumpWidget(
        _wrap(MenuCard(item: _item(), quantityInCart: 3, onTap: () {})));

    final badge = find.text('3');
    expect(badge, findsOneWidget);

    final photo = tester.getRect(find.byType(MenuImage));
    final center = tester.getCenter(badge);
    expect(photo.contains(center), isTrue);
    expect(center.dx, greaterThan(photo.center.dx));
    expect(center.dy, lessThan(photo.center.dy));

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundColor, AppColors.accent);
    expect(avatar.foregroundColor, AppColors.onAccent);
  });

  testWidgets('an item not in the cart has no badge', (tester) async {
    await tester.pumpWidget(
        _wrap(MenuCard(item: _item(), quantityInCart: 0, onTap: () {})));

    expect(find.byType(CircleAvatar), findsNothing);
  });

  testWidgets('a sold-out card says Habis and does not fire onTap',
      (tester) async {
    var taps = 0;

    // A callback is passed on purpose: the card itself must stay inert.
    await tester.pumpWidget(_wrap(MenuCard(
        item: _item(name: 'Es Jeruk', stock: 0),
        quantityInCart: 0,
        onTap: () => taps++)));

    expect(find.text('Habis'), findsOneWidget);
    expect(find.text('Sisa 0'), findsNothing);

    await tester.tap(find.byType(MenuCard));
    expect(taps, 0);
  });

  testWidgets('a sold-out card is loudly marked', (tester) async {
    await tester.pumpWidget(_wrap(
        MenuCard(item: _item(stock: 0), quantityInCart: 0, onTap: () {})));

    final style = tester.widget<Text>(find.text('Habis')).style;
    expect(style?.color, AppColors.danger);
    expect(style?.fontWeight, FontWeight.bold);
    expect(style?.fontSize, greaterThanOrEqualTo(14));
    expect(tester.widget<MenuImage>(find.byType(MenuImage)).soldOut, isTrue);
  });

  // A dimmed placeholder alone is nearly white, so the whole card is tinted.
  testWidgets('a sold-out card without a photo is tinted', (tester) async {
    await tester.pumpWidget(_wrap(
        MenuCard(item: _item(stock: 0), quantityInCart: 0, onTap: () {})));

    expect(_cardColor(tester), AppColors.soldOutCard);
  });

  testWidgets('a card in stock keeps the plain card colour', (tester) async {
    await tester.pumpWidget(_wrap(
        MenuCard(item: _item(stock: 1), quantityInCart: 0, onTap: () {})));

    expect(_cardColor(tester), AppColors.card);
  });

  testWidgets('stock at the threshold is shown in the warning colour',
      (tester) async {
    expect(lowStockThreshold, 5);

    await tester.pumpWidget(_wrap(
        MenuCard(item: _item(stock: 5), quantityInCart: 0, onTap: () {})));

    expect(_textColor(tester, 'Sisa 5'), AppColors.warning);
  });

  testWidgets('stock above the threshold is not a warning', (tester) async {
    await tester.pumpWidget(_wrap(
        MenuCard(item: _item(stock: 6), quantityInCart: 0, onTap: () {})));

    expect(_textColor(tester, 'Sisa 6'), AppColors.textSecondary);
  });

  // Review Focus 2: a narrow column with a name that wraps.
  testWidgets('a long name in a narrow card does not overflow',
      (tester) async {
    const name = 'Nasi Ayam Geprek Spesial Level Lima Pakai Telur';

    await tester.pumpWidget(_wrap(
        MenuCard(item: _item(name: name), quantityInCart: 12, onTap: () {}),
        width: 149));

    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(find.text(name));
    expect(text.maxLines, 2);
    expect(text.overflow, TextOverflow.ellipsis);
  });

  // "Habis" is taller than the stock line. 149 x 201 is the grid's ratio at
  // the narrow width.
  testWidgets('a narrow sold-out card with a long name does not overflow',
      (tester) async {
    const name = 'Nasi Ayam Geprek Spesial Level Lima Pakai Telur';

    await tester.pumpWidget(_wrap(
        MenuCard(
            item: _item(name: name, stock: 0),
            quantityInCart: 0,
            onTap: () {}),
        width: 149,
        height: 201));

    expect(tester.takeException(), isNull);
    final card = tester.getRect(find.byType(MenuCard));
    expect(tester.getRect(find.text('Habis')).bottom,
        lessThanOrEqualTo(card.bottom));
    expect(tester.getSize(find.byType(MenuImage)).height, greaterThan(90));
  });

  testWidgets('a card too short for a 4:3 photo shrinks the photo, not the '
      'text', (tester) async {
    const name = 'Nasi Ayam Geprek Spesial Level Lima Pakai Telur';

    await tester.pumpWidget(_wrap(
        MenuCard(item: _item(name: name), quantityInCart: 0, onTap: () {}),
        width: 149,
        height: 157));

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(MenuImage)).height, lessThan(149 * 3 / 4));
    final card = tester.getRect(find.byType(MenuCard));
    expect(tester.getRect(find.text('Sisa 15')).bottom,
        lessThanOrEqualTo(card.bottom));
  });
}
