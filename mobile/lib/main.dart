import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'services/api_service.dart';
import 'viewmodels/auth_view_model.dart';
import 'viewmodels/catalog_view_model.dart';
import 'views/catalog_view.dart';
import 'views/login_view.dart';

void main() {
  runApp(
    // The providers sit above MaterialApp so every screen, including routes
    // pushed later, can reach them. ApiService is created once and shared.
    MultiProvider(
      providers: [
        Provider<ApiService>(create: (_) => ApiService()),
        ChangeNotifierProvider<AuthViewModel>(
          create: (context) => AuthViewModel(context.read<ApiService>()),
        ),
        // Above the MaterialApp so the payment route pushed on top of the
        // catalogue can still reach it to refresh the stock.
        ChangeNotifierProvider<CatalogViewModel>(
          create: (context) => CatalogViewModel(context.read<ApiService>()),
        ),
      ],
      child: const KantinApp(),
    ),
  );
}

class KantinApp extends StatelessWidget {
  const KantinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kasir Kantin',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      debugShowCheckedModeBanner: false,
      home: Consumer<AuthViewModel>(
        builder: (context, auth, _) {
          if (!auth.isLoggedIn) return const LoginView();
          return const CatalogView();
        },
      ),
    );
  }
}
