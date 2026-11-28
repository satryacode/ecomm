import 'dart:async';
import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/format.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/viewmodels/history_view_model.dart';
import 'package:kantin_pos/views/widgets/history_pane.dart';
import 'package:kantin_pos/views/widgets/transaction_detail_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _jsonHeaders = {'content-type': 'application/json'};

const _placeholder = 'Pilih transaksi untuk melihat rinciannya.';

Map<String, Object> _line(String name, int quantity, int price) {
  return {
    'menu_item_id': 1,
    'name': name,
    'quantity': quantity,
    'price': price,
    'subtotal': quantity * price,
  };
}

Map<String, Object> _sale(
  int id,
  String time,
  List<Map<String, Object>> items,
) {
  return {
    'id': id,
    'status': 'paid',
    'total': items.fold<int>(0, (sum, line) => sum + (line['subtotal'] as int)),
    'paid_at': '2026-11-14T$time:00+07:00',
    'items': items,
  };
}

String _dayJson(List<Map<String, Object>> sales) {
  return jsonEncode({
    'data': {
      'date': '2026-11-14',
      'total_income': sales.fold<int>(0, (sum, s) => sum + (s['total'] as int)),
      'transaction_count': sales.length,
      'transactions': sales,
    },
  });
}

/// Two sales, newest first, with no item name in common.
final _first = _sale(37, '13:42', [
  _line('Mie Ayam', 2, 10000),
  _line('Es Jeruk', 1, 4000),
]);
final _second = _sale(36, '10:30', [_line('Nasi Uduk', 3, 8000)]);
final _day = _dayJson([_first, _second]);
final _emptyDay = _dayJson([]);

/// The row title as the screen writes it, in the machine's own time zone.
String _title(int id, String time) {
  final paidAt = DateTime.parse('2026-11-14T$time:00+07:00').toLocal();
  return '#00$id  ${formatTime(paidAt)}';
}

final String _firstTitle = _title(37, '13:42');
final String _secondTitle = _title(36, '10:30');

http.Response _ok(String body, [int status = 200]) {
  return http.Response(body, status, headers: _jsonHeaders);
}

http.Response _boom() => _ok('{"message":"boom"}', 500);

const _screen = ValueKey('screen');

/// The colour on screen at [point], as 0xAARRGGBB.
Future<int> _pixel(WidgetTester tester, Offset point) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_screen),
  );
  final rgba = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    final offset = (point.dy.floor() * image.width + point.dx.floor()) * 4;
    image.dispose();
    return bytes!.getUint32(offset);
  });
  return ((rgba! & 0xFF) << 24) | (rgba >> 8);
}

/// The two columns as the shell sizes them: [width] is the content column.
Widget _app(HistoryViewModel history, double width) {
  return MaterialApp(
    theme: buildAppTheme(),
    builder: (_, child) => RepaintBoundary(key: _screen, child: child),
    home: Scaffold(
      body: ChangeNotifierProvider.value(
        value: history,
        child: Row(
          children: [
            SizedBox(width: width, child: const HistoryPane()),
            SizedBox(
              width: 320,
              child: Consumer<HistoryViewModel>(
                builder: (_, history, _) =>
                    TransactionDetailPanel(transaction: history.selected),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Loads and shows the history. 504 is the content column of the narrowest
/// supported window, 1024.
Future<HistoryViewModel> _open(
  WidgetTester tester,
  FutureOr<http.Response> Function(http.Request) answer, {
  double width = 504,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width + 320, 800);
  addTearDown(tester.view.reset);

  final history = HistoryViewModel(
    ApiService(client: MockClient((request) async => answer(request))),
  );
  addTearDown(history.dispose);
  history.load(); // not awaited: the answer may be held back
  await tester.pumpWidget(_app(history, width));
  await tester.pump();
  return history;
}

Finder _inPane(Finder finder) {
  return find.descendant(of: find.byType(HistoryPane), matching: finder);
}

Finder _inPanel(Finder finder) {
  return find.descendant(
    of: find.byType(TransactionDetailPanel),
    matching: finder,
  );
}

Finder _row(String title) => find.widgetWithText(ListTile, title);

bool _arrowEnabled(WidgetTester tester, String tooltip) {
  final button = find.ancestor(
    of: find.byTooltip(tooltip),
    matching: find.byType(IconButton),
  );
  return tester.widget<IconButton>(button).onPressed != null;
}

void _expectArrowsEnabled(WidgetTester tester) {
  expect(_arrowEnabled(tester, 'Hari sebelumnya'), isTrue);
  expect(_arrowEnabled(tester, 'Hari berikutnya'), isTrue);
}

/// The colour the text is actually painted in.
Color? _textColor(WidgetTester tester, Finder finder) {
  return tester.renderObject<RenderParagraph>(finder).text.style?.color;
}

void main() {
  testWidgets('loading shows a spinner, with the arrows enabled', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    await _open(tester, (_) => response.future);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    _expectArrowsEnabled(tester);

    response.complete(_ok(_day));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(2));
  });

  testWidgets('a failed load shows the message and Coba lagi, with the arrows '
      'still enabled', (tester) async {
    var calls = 0;
    await _open(tester, (_) => ++calls == 1 ? _boom() : _ok(_day));
    await tester.pumpAndSettle();

    expect(find.textContaining('Server sedang bermasalah'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Coba lagi'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    _expectArrowsEnabled(tester);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.textContaining('Server sedang bermasalah'), findsNothing);
    expect(_row(_firstTitle), findsOneWidget);
  });

  testWidgets('an arrow leaves a failed date', (tester) async {
    var calls = 0;
    await _open(tester, (_) => ++calls == 1 ? _boom() : _ok(_day));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Hari sebelumnya'));
    await tester.pumpAndSettle();

    expect(find.text('Coba lagi'), findsNothing);
    expect(_row(_firstTitle), findsOneWidget);
  });

  testWidgets('the title, the date at top right, the two boxes and the sales '
      'in server order', (tester) async {
    final history = await _open(tester, (_) => _ok(_day));
    await tester.pumpAndSettle();

    expect(_inPane(find.text('Riwayat')), findsOneWidget);
    expect(find.text('Total Pemasukan'), findsOneWidget);
    expect(find.text('Rp48.000'), findsOneWidget);
    expect(find.text('Jumlah Transaksi'), findsOneWidget);
    expect(find.text('2 transaksi'), findsOneWidget);
    expect(find.byType(Card), findsNWidgets(2));

    final title = tester.getRect(find.text('Riwayat'));
    final date = tester.getRect(find.text(history.dateLabel));
    final previous = tester.getRect(find.byTooltip('Hari sebelumnya'));
    final next = tester.getRect(find.byTooltip('Hari berikutnya'));
    expect(previous.left, greaterThan(title.right));
    expect(date.left, greaterThanOrEqualTo(previous.right));
    expect(next.left, greaterThanOrEqualTo(date.right));
    expect(next.right, greaterThan(504 - 24));
    expect(
      next.bottom,
      lessThan(tester.getTopLeft(find.text('Total Pemasukan')).dy),
    );

    expect(
      tester.getTopLeft(_row(_firstTitle)).dy,
      lessThan(tester.getTopLeft(_row(_secondTitle)).dy),
    );
    expect(
      find.descendant(of: _row(_firstTitle), matching: find.text('Rp24.000')),
      findsOneWidget,
    );
  });

  testWidgets('a day with no sales says so', (tester) async {
    await _open(tester, (_) => _ok(_emptyDay));
    await tester.pumpAndSettle();

    expect(
      find.text('Belum ada transaksi berhasil pada tanggal ini.'),
      findsOneWidget,
    );
    expect(find.text('0 transaksi'), findsOneWidget);
  });

  testWidgets('the arrows change the date, and the loaded figures stay while '
      'the next day is fetched', (tester) async {
    final response = Completer<http.Response>();
    var calls = 0;
    final history = await _open(
      tester,
      (_) => ++calls == 1 ? _ok(_day) : response.future,
    );
    await tester.pumpAndSettle();
    final today = history.dateLabel;

    await tester.tap(find.byTooltip('Hari sebelumnya'));
    await tester.pump();

    expect(history.dateLabel, isNot(today));
    expect(find.text(history.dateLabel), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Rp48.000'), findsOneWidget);

    response.complete(_ok(_emptyDay));
    await tester.pumpAndSettle();

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('0 transaksi'), findsOneWidget);

    await tester.tap(find.byTooltip('Hari berikutnya'));
    await tester.pump();
    expect(find.text(today), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('tapping a sale shows its rows in the panel, beside the list', (
    tester,
  ) async {
    await _open(tester, (_) => _ok(_day));
    await tester.pumpAndSettle();
    expect(_inPanel(find.text(_placeholder)), findsOneWidget);

    await tester.tap(_row(_firstTitle));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(_inPanel(find.text(_placeholder)), findsNothing);
    for (final text in [
      _firstTitle,
      'Mie Ayam',
      '2 × Rp10.000',
      'Rp20.000',
      'Es Jeruk',
      '1 × Rp4.000',
      'Rp4.000',
      'Total',
      'Rp24.000',
    ]) {
      expect(_inPanel(find.text(text)), findsOneWidget, reason: text);
    }
    // The list is still there and can be pressed.
    expect(_row(_firstTitle).hitTestable(), findsOneWidget);
    expect(_row(_secondTitle).hitTestable(), findsOneWidget);
  });

  testWidgets('tapping a second sale replaces what the panel shows', (
    tester,
  ) async {
    await _open(tester, (_) => _ok(_day));
    await tester.pumpAndSettle();
    await tester.tap(_row(_firstTitle));
    await tester.pumpAndSettle();

    await tester.tap(_row(_secondTitle));
    await tester.pumpAndSettle();

    expect(_inPanel(find.text(_secondTitle)), findsOneWidget);
    expect(_inPanel(find.text('Nasi Uduk')), findsOneWidget);
    expect(_inPanel(find.text('3 × Rp8.000')), findsOneWidget);
    expect(_inPanel(find.text('Mie Ayam')), findsNothing);
    expect(_inPanel(find.text('Es Jeruk')), findsNothing);
    expect(_inPanel(find.text(_firstTitle)), findsNothing);
  });

  testWidgets(
    'the selected sale is filled with the accent and stays readable',
    (tester) async {
      await _open(tester, (_) => _ok(_day));
      await tester.pumpAndSettle();

      await tester.tap(_row(_secondTitle));
      await tester.pumpAndSettle();

      final selected = tester.widget<ListTile>(_row(_secondTitle));
      expect(selected.selected, isTrue);
      expect(selected.selectedTileColor, AppColors.accent);
      expect(tester.widget<ListTile>(_row(_firstTitle)).selected, isFalse);
      // Not the theme's primary, which is the pale accent itself.
      for (final text in [_secondTitle, 'Rp24.000']) {
        final inRow = find.descendant(
          of: _row(_secondTitle),
          matching: find.text(text),
        );
        expect(_textColor(tester, inRow), AppColors.onAccent, reason: text);
      }
    },
  );

  // The money the cashier reconciles. A ListTile writes its trailing text
  // small and grey unless told otherwise.
  testWidgets('the amount of a sale is large and dark, on a normal row and on '
      'a selected one', (tester) async {
    await _open(tester, (_) => _ok(_day));
    await tester.pumpAndSettle();

    await tester.tap(_row(_secondTitle));
    await tester.pumpAndSettle();

    for (final (title, colour) in [
      (_firstTitle, AppColors.text),
      (_secondTitle, AppColors.onAccent),
    ]) {
      final amount = find.descendant(
        of: _row(title),
        matching: find.text('Rp24.000'),
      );
      final style = tester.renderObject<RenderParagraph>(amount).text.style!;
      expect(style.fontSize, greaterThanOrEqualTo(16), reason: title);
      expect(style.fontWeight, FontWeight.w600, reason: title);
      expect(
        style.fontFeatures,
        contains(const FontFeature.tabularFigures()),
        reason: title,
      );
      expect(style.color, colour, reason: title);
    }
  });

  // A ListTile's fill is painted on the Material around the list, which does
  // not clip it unless that Material does.
  testWidgets('the fill of the selected sale stays inside the list', (
    tester,
  ) async {
    final sales = [
      for (var i = 10; i < 40; i++) _sale(i, '10:00', [_line('Menu', 1, 1000)]),
    ];
    await _open(tester, (_) => _ok(_dayJson(sales)));
    await tester.pumpAndSettle();
    await tester.tap(_row(_title(10, '10:00')));
    await tester.pumpAndSettle();

    // Scroll the selected row part of the way out above the list.
    final scrollable = tester.state<ScrollableState>(
      _inPane(find.byType(Scrollable)),
    );
    scrollable.position.jumpTo(30);
    await tester.pumpAndSettle();

    final list = tester.getRect(_inPane(find.byType(ListView)));
    final inside = await _pixel(tester, Offset(list.left + 4, list.top + 4));
    final above = await _pixel(tester, Offset(list.left + 2, list.top - 2));
    expect(inside, AppColors.accent.toARGB32());
    expect(above, isNot(AppColors.accent.toARGB32()));
  });

  testWidgets('changing the date empties the panel', (tester) async {
    await _open(tester, (_) => _ok(_day));
    await tester.pumpAndSettle();
    await tester.tap(_row(_firstTitle));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Hari sebelumnya'));
    await tester.pumpAndSettle();

    expect(_inPanel(find.text(_placeholder)), findsOneWidget);
    expect(_inPanel(find.text('Mie Ayam')), findsNothing);
    expect(
      tester.widgetList<ListTile>(find.byType(ListTile)).map((t) => t.selected),
      everyElement(isFalse),
    );
  });

  testWidgets('a long sale scrolls inside the panel and the total stays', (
    tester,
  ) async {
    const longName = 'Nasi Ayam Geprek Spesial Sambal Matah Level Lima';
    final long = _sale(40, '14:00', [
      _line(longName, 99, 99000),
      for (var i = 2; i <= 30; i++) _line('Menu $i', 1, 1000),
    ]);
    await _open(tester, (_) => _ok(_dayJson([long, _second])));
    await tester.pumpAndSettle();

    await tester.tap(_row(_title(40, '14:00')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final panel = tester.getRect(find.byType(TransactionDetailPanel));
    final total = _inPanel(find.text('Total'));
    expect(total.hitTestable(), findsOneWidget);
    expect(panel.contains(tester.getCenter(total)), isTrue);

    await tester.scrollUntilVisible(
      _inPanel(find.text('Menu 30')),
      200,
      scrollable: _inPanel(find.byType(Scrollable)),
    );
    expect(_inPanel(find.text('Menu 30')).hitTestable(), findsOneWidget);
    expect(total.hitTestable(), findsOneWidget);

    // The next sale starts at its top, not where this one was left.
    await tester.tap(_row(_secondTitle));
    await tester.pumpAndSettle();
    await tester.tap(_row(_title(40, '14:00')));
    await tester.pumpAndSettle();
    expect(_inPanel(find.text(longName)).hitTestable(), findsOneWidget);
  });

  testWidgets('large figures fit the narrowest column', (tester) async {
    final huge = _sale(41, '15:00', [_line('Menu', 999, 99999999)]);
    await _open(tester, (_) => _ok(_dayJson([huge])));
    await tester.pumpAndSettle();
    await tester.tap(_row(_title(41, '15:00')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
