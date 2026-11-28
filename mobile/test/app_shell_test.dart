import 'package:flutter_test/flutter_test.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/views/widgets/app_shell.dart';
import 'package:material_ui/material_ui.dart';

const _sidebar = ValueKey('shell-sidebar');
const _panel = ValueKey('shell-panel');
const _narrowMessage =
    'Layar terlalu sempit. Perbesar jendela atau putar '
    'perangkat ke posisi landscape.';
const _sidebarLabels = [
  'Kasir Kantin',
  'Katalog',
  'Riwayat',
  'Siti Aminah',
  'Keluar',
];

void _setSurface(WidgetTester tester, double width, double height) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}

Widget _app({
  AppSection section = AppSection.katalog,
  ValueChanged<AppSection>? onSection,
  VoidCallback? onLogout,
  String cashierName = 'Siti Aminah',
  Widget content = const Text('content-marker'),
  Widget panel = const Text('panel-marker'),
}) {
  return MaterialApp(
    theme: buildAppTheme(),
    home: AppShell(
      section: section,
      onSection: onSection ?? (_) {},
      cashierName: cashierName,
      onLogout: onLogout ?? () {},
      content: content,
      panel: panel,
    ),
  );
}

/// The WCAG contrast ratio of two opaque colours, from 1 to 21.
double _contrast(Color a, Color b) {
  final first = a.computeLuminance() + 0.05;
  final second = b.computeLuminance() + 0.05;
  return first > second ? first / second : second / first;
}

/// The colour the text or icon found by [finder] is actually drawn in.
Color _drawnColor(WidgetTester tester, Finder finder) {
  final glyphs = tester.widget<RichText>(
    find.descendant(of: finder, matching: find.byType(RichText)),
  );
  return glyphs.text.style!.color!;
}

/// What is painted behind [text]: the nearest Material with a visible colour.
Color _backgroundOf(WidgetTester tester, String text) {
  final materials = tester.widgetList<Material>(
    find.ancestor(of: find.text(text), matching: find.byType(Material)),
  );
  return materials
      .map((material) => material.color)
      .firstWhere((color) => color != null && color.a > 0)!;
}

void main() {
  testWidgets('three columns: a 200 sidebar, the content and a 320 panel', (
    tester,
  ) async {
    _setSurface(tester, 1280, 800);

    await tester.pumpWidget(
      _app(content: const SizedBox.expand(key: ValueKey('content'))),
    );

    expect(tester.getSize(find.byKey(_sidebar)).width, 200);
    expect(tester.getSize(find.byKey(_panel)).width, 320);
    expect(
      tester.getRect(find.byKey(_sidebar)),
      const Rect.fromLTWH(0, 0, 200, 800),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('content'))),
      const Rect.fromLTWH(200, 0, 760, 800),
    );
    expect(
      tester.getRect(find.byKey(_panel)),
      const Rect.fromLTWH(960, 0, 320, 800),
    );
  });

  testWidgets('the content and the panel are placed in their columns', (
    tester,
  ) async {
    _setSurface(tester, 1280, 800);

    await tester.pumpWidget(_app());

    expect(
      find.descendant(
        of: find.byKey(_panel),
        matching: find.text('panel-marker'),
      ),
      findsOneWidget,
    );
    expect(find.text('content-marker'), findsOneWidget);
    expect(find.text(_narrowMessage), findsNothing);
  });

  testWidgets(
    'the sidebar shows the brand, both sections, cashier and Keluar',
    (tester) async {
      _setSurface(tester, 1280, 800);

      await tester.pumpWidget(_app());

      for (final label in _sidebarLabels) {
        expect(
          find.descendant(of: find.byKey(_sidebar), matching: find.text(label)),
          findsOneWidget,
          reason: label,
        );
      }
    },
  );

  testWidgets('tapping a section reports it', (tester) async {
    _setSurface(tester, 1280, 800);
    final picked = <AppSection>[];

    await tester.pumpWidget(_app(onSection: picked.add));
    await tester.tap(find.text('Riwayat'));
    await tester.tap(find.text('Katalog'));

    expect(picked, [AppSection.riwayat, AppSection.katalog]);
  });

  testWidgets('Keluar logs out', (tester) async {
    _setSurface(tester, 1280, 800);
    var logouts = 0;

    await tester.pumpWidget(_app(onLogout: () => logouts++));
    await tester.tap(find.text('Keluar'));

    expect(logouts, 1);
  });

  testWidgets('only the active section is filled with the accent', (
    tester,
  ) async {
    _setSurface(tester, 1280, 800);

    await tester.pumpWidget(_app(section: AppSection.katalog));

    expect(_backgroundOf(tester, 'Katalog'), AppColors.accent);
    expect(_backgroundOf(tester, 'Riwayat'), AppColors.sidebar);

    await tester.pumpWidget(_app(section: AppSection.riwayat));
    await tester.pumpAndSettle();

    expect(_backgroundOf(tester, 'Katalog'), AppColors.sidebar);
    expect(_backgroundOf(tester, 'Riwayat'), AppColors.accent);
  });

  // The theme draws text buttons in the dark text colour, which would vanish
  // on the dark sidebar.
  testWidgets('every sidebar label and icon can be read', (tester) async {
    _setSurface(tester, 1280, 800);

    await tester.pumpWidget(_app(section: AppSection.katalog));

    for (final label in _sidebarLabels) {
      expect(
        _contrast(
          _drawnColor(tester, find.text(label)),
          _backgroundOf(tester, label),
        ),
        greaterThan(4.5),
        reason: label,
      );
    }
    expect(
      _drawnColor(tester, find.byIcon(Icons.restaurant_menu)),
      AppColors.onAccent,
    );
    for (final icon in [Icons.history, Icons.logout]) {
      expect(
        _contrast(_drawnColor(tester, find.byIcon(icon)), AppColors.sidebar),
        greaterThan(4.5),
      );
    }
  });

  testWidgets('1024 wide is still supported, even with a long cashier name', (
    tester,
  ) async {
    _setSurface(tester, 1024, 640);

    await tester.pumpWidget(
      _app(cashierName: 'Raden Mas Soerjo Adiningrat Prawirodirdjo Kusumo'),
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(_sidebar)).width, 200);
    expect(tester.getSize(find.byKey(_panel)).width, 320);
    expect(find.text(_narrowMessage), findsNothing);
  });

  // The panel ends in the total and Bayar, which a message must not hide.
  testWidgets('a SnackBar appears under the content, not over the panel', (
    tester,
  ) async {
    _setSurface(tester, 1280, 800);
    await tester.pumpWidget(_app());

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .showSnackBar(const SnackBar(content: Text('pesan')));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
    final snackBar = tester.getRect(find.byType(SnackBar));
    expect(snackBar.left, 200);
    expect(snackBar.right, 960);
    expect(snackBar.bottom, 800);
  });

  testWidgets('below 1024 only the message is built', (tester) async {
    _setSurface(tester, 1023, 800);
    var builds = 0;
    Widget marker(String text) => Builder(
      builder: (_) {
        builds++;
        return Text(text);
      },
    );

    await tester.pumpWidget(
      _app(content: marker('content-marker'), panel: marker('panel-marker')),
    );

    expect(tester.takeException(), isNull);
    expect(find.text(_narrowMessage), findsOneWidget);
    expect(
      tester.getCenter(find.text(_narrowMessage)),
      const Offset(511.5, 400),
    );
    expect(find.text('content-marker'), findsNothing);
    expect(find.text('panel-marker'), findsNothing);
    expect(builds, 0);
    expect(find.byKey(_sidebar), findsNothing);
    expect(find.byKey(_panel), findsNothing);
  });

  testWidgets('a phone-sized window shows the message without overflowing', (
    tester,
  ) async {
    _setSurface(tester, 320, 480);

    await tester.pumpWidget(_app());

    expect(tester.takeException(), isNull);
    expect(find.text(_narrowMessage), findsOneWidget);
  });

  // Review Focus 5.
  testWidgets('widening the window brings everything back as it was', (
    tester,
  ) async {
    _setSurface(tester, 1280, 800);
    await tester.pumpWidget(const _CounterHost());
    await tester.tap(find.text('content-marker 0'));
    await tester.pump();
    expect(find.text('content-marker 1'), findsOneWidget);

    tester.view.physicalSize = const Size(1000, 800);
    await tester.pump();

    expect(find.text(_narrowMessage), findsOneWidget);
    expect(find.text('content-marker 1'), findsNothing);
    expect(find.text('panel-marker 1'), findsNothing);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pump();

    expect(find.text(_narrowMessage), findsNothing);
    expect(find.text('content-marker 1'), findsOneWidget);
    expect(find.text('panel-marker 1'), findsOneWidget);
  });
}

/// Holds state above the shell, the way the real screen holds the cart and the
/// selected section.
class _CounterHost extends StatefulWidget {
  const _CounterHost();

  @override
  State<_CounterHost> createState() => _CounterHostState();
}

class _CounterHostState extends State<_CounterHost> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return _app(
      content: TextButton(
        onPressed: () => setState(() => _count++),
        child: Text('content-marker $_count'),
      ),
      panel: Text('panel-marker $_count'),
    );
  }
}
