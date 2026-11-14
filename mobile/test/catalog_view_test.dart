import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/viewmodels/auth_view_model.dart';
import 'package:kantin_pos/viewmodels/catalog_view_model.dart';
import 'package:kantin_pos/views/catalog_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _jsonHeaders = {'content-type': 'application/json'};

final _menuJson = jsonEncode({
  'data': [
    {
      'id': 1,
      'name': 'Nasi Goreng',
      'category': 'food',
      'price': 10000,
      'stock': 15,
    },
    {
      'id': 2,
      'name': 'Es Teh Manis',
      'category': 'drink',
      'price': 3000,
      'stock': 40,
    },
  ],
});

/// The catalogue inside the same provider tree main.dart builds: the view
/// model lives ABOVE MaterialApp, which is what makes the first load happen
/// while listeners already exist.
Widget _app(ApiService api) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider(create: (_) => AuthViewModel(api)),
      ChangeNotifierProvider(create: (_) => CatalogViewModel(api)),
    ],
    child: const MaterialApp(home: CatalogView()),
  );
}

void main() {
  testWidgets('opening the catalogue does not throw during the first build',
      (tester) async {
    final api = ApiService(
      client: MockClient((_) async => http.Response(_menuJson, 200,
          headers: _jsonHeaders)),
    );

    await tester.pumpWidget(_app(api));

    // The regression this pins: CatalogView used to call loadMenuItems()
    // straight from initState, which notifies listeners while Flutter is
    // still building. Flutter reports that as "setState() or
    // markNeedsBuild() called during build". It is caught by the framework,
    // so the catalogue still appears and every view model test still passes
    // — the only evidence is a red exception on every single app start.
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the catalogue shows what the server returned', (tester) async {
    final api = ApiService(
      client: MockClient((_) async => http.Response(_menuJson, 200,
          headers: _jsonHeaders)),
    );

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.text('Sisa 15'), findsOneWidget);
    expect(find.text('Rp10.000'), findsOneWidget);
  });
}
