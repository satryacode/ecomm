import 'package:flutter_test/flutter_test.dart';
import 'package:kantin_pos/views/widgets/menu_image.dart';
import 'package:material_ui/material_ui.dart';

const _placeholder = ValueKey('menu-image-placeholder');

/// The photo area of a catalogue card at the 1280 reference width. The Align
/// loosens the constraints, so MenuImage only has this size if it fills the
/// space itself.
Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 175,
          height: 131,
          child: Align(child: child),
        ),
      ),
    ),
  );
}

/// True when something above the picture (inside MenuImage) fades or filters it.
Finder _dimmerAbove(Finder picture) {
  return find.descendant(
    of: find.byType(MenuImage),
    matching: find.ancestor(
      of: picture,
      matching: find.byWidgetPredicate(
          (w) => w is ColorFiltered || (w is Opacity && w.opacity < 1)),
    ),
  );
}

void main() {
  testWidgets('an item without a photo shows the placeholder', (tester) async {
    await tester.pumpWidget(_wrap(const MenuImage(url: null, soldOut: false)));

    expect(find.byKey(_placeholder), findsOneWidget);
    expect(find.byIcon(Icons.restaurant_menu), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(tester.getSize(find.byType(MenuImage)), const Size(175, 131));
    expect(tester.getSize(find.byKey(_placeholder)), const Size(175, 131));
  });

  testWidgets('a photo URL is loaded over the network, covering the area',
      (tester) async {
    const url = 'http://h/images/menu/a.jpg';

    await tester.pumpWidget(_wrap(const MenuImage(url: url, soldOut: false)));

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<NetworkImage>());
    expect((image.image as NetworkImage).url, url);
    expect(image.fit, BoxFit.cover);
    expect(tester.getSize(find.byType(Image)), const Size(175, 131));

    // Let the (failing) test request finish before the test ends.
    await tester.pumpAndSettle();
  });

  testWidgets('a photo that fails to load keeps its size and shows the '
      'placeholder', (tester) async {
    // flutter_test's HTTP client answers every request with 400.
    await tester.pumpWidget(_wrap(const MenuImage(
        url: 'http://h/images/menu/missing.jpg', soldOut: false)));
    expect(tester.getSize(find.byType(MenuImage)), const Size(175, 131));

    // Before the first frame a plain box holds the whole area.
    final loadingBox = find.descendant(
        of: find.byType(Image), matching: find.byType(ColoredBox));
    expect(find.byKey(_placeholder), findsNothing);
    expect(loadingBox, findsOneWidget);
    expect(tester.getSize(loadingBox), const Size(175, 131));

    await tester.pumpAndSettle();

    expect(find.byKey(_placeholder), findsOneWidget);
    expect(tester.getSize(find.byType(MenuImage)), const Size(175, 131));
    expect(tester.getSize(find.byKey(_placeholder)), const Size(175, 131));
    expect(tester.takeException(), isNull);
  });

  testWidgets('an item in stock is not dimmed', (tester) async {
    await tester.pumpWidget(_wrap(const MenuImage(url: null, soldOut: false)));

    expect(_dimmerAbove(find.byKey(_placeholder)), findsNothing);
  });

  testWidgets('a sold-out item without a photo is dimmed', (tester) async {
    await tester.pumpWidget(_wrap(const MenuImage(url: null, soldOut: true)));

    expect(find.byKey(_placeholder), findsOneWidget);
    expect(_dimmerAbove(find.byKey(_placeholder)), findsOneWidget);
  });

  testWidgets('a sold-out photo is dimmed', (tester) async {
    await tester.pumpWidget(_wrap(const MenuImage(
        url: 'http://h/images/menu/sold-out.jpg', soldOut: true)));

    expect(_dimmerAbove(find.byType(Image)), findsOneWidget);

    await tester.pumpAndSettle();
  });
}
