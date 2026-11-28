import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kantin_pos/services/api_service.dart';
import 'package:kantin_pos/theme/app_theme.dart';
import 'package:kantin_pos/viewmodels/auth_view_model.dart';
import 'package:kantin_pos/views/login_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _wrongPassword = 'Username atau password salah.';

/// A server that refuses every login.
ApiService _refusingApi() {
  return ApiService(client: MockClient((request) async {
    return http.Response(
      jsonEncode({
        'message': _wrongPassword,
        'errors': {
          'username': [_wrongPassword],
        },
      }),
      422,
      headers: {'content-type': 'application/json'},
    );
  }));
}

/// The login screen under the app's own theme, on a [size] window.
Future<void> _openLogin(
  WidgetTester tester, {
  Size size = const Size(1280, 800),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthViewModel(_refusingApi()),
      child: MaterialApp(theme: buildAppTheme(), home: const LoginView()),
    ),
  );
}

void main() {
  testWidgets('shows the brand, two fields and Masuk', (tester) async {
    await _openLogin(tester);

    expect(find.text('Kasir Kantin'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.widgetWithText(TextField, 'Username'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Password'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Masuk'), findsOneWidget);
    expect(find.text('Contoh: kasir / kasir123'), findsOneWidget);
  });

  testWidgets('is one white card in the middle of the page colour',
      (tester) async {
    await _openLogin(tester);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppColors.page);
    expect(find.byType(Card), findsOneWidget);
    expect(tester.widget<Card>(find.byType(Card)).color, AppColors.card);
    expect(tester.getCenter(find.byType(Card)), const Offset(640, 400));
  });

  testWidgets('the fields keep their themed corners with and without focus',
      (tester) async {
    await _openLogin(tester);

    final decorators = tester
        .widgetList<InputDecorator>(find.byType(InputDecorator))
        .toList();
    expect(decorators, hasLength(2));
    for (final decorator in decorators) {
      final resting = decorator.decoration.border! as OutlineInputBorder;
      final focused =
          decorator.decoration.focusedBorder! as OutlineInputBorder;
      expect(resting.borderRadius, focused.borderRadius);
    }
  });

  testWidgets('an error message is drawn in the danger colour',
      (tester) async {
    await _openLogin(tester);

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    final error = tester.widget<Text>(find.text(_wrongPassword));
    expect(error.style?.color, AppColors.danger);
  });

  // The on-screen keyboard takes about half of a landscape tablet.
  testWidgets('a short window scrolls instead of overflowing', (tester) async {
    await _openLogin(tester, size: const Size(1024, 320));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk').hitTestable(), findsOneWidget);
  });
}
