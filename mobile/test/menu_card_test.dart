import 'package:flutter_test/flutter_test.dart';
import 'package:kantin_pos/models/menu_item.dart';
import 'package:kantin_pos/views/widgets/menu_card.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: SizedBox(width: 200, height: 200, child: child)),
    ),
  );
}

void main() {
  testWidgets('a card shows name, price and remaining stock', (tester) async {
    var taps = 0;
    const item = MenuItem(
        id: 1, name: 'Nasi Goreng', category: 'food', price: 10000, stock: 15);

    await tester.pumpWidget(
        _wrap(MenuCard(item: item, quantityInCart: 0, onTap: () => taps++)));

    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.text('Rp10.000'), findsOneWidget);
    expect(find.text('Sisa 15'), findsOneWidget);

    await tester.tap(find.byType(MenuCard));
    expect(taps, 1);
  });

  testWidgets('a sold-out card says Habis and does not fire onTap',
      (tester) async {
    var taps = 0;
    const item = MenuItem(
        id: 2, name: 'Es Jeruk', category: 'drink', price: 4000, stock: 0);

    // A callback is passed on purpose: the card itself must stay inert.
    await tester.pumpWidget(
        _wrap(MenuCard(item: item, quantityInCart: 0, onTap: () => taps++)));

    expect(find.text('Habis'), findsOneWidget);
    expect(find.text('Sisa 0'), findsNothing);

    await tester.tap(find.byType(MenuCard));
    expect(taps, 0);
  });
}
