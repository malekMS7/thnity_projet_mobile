import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/api.dart';
import 'core/theme.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr'); // dates en français
  runApp(const ThniytiApp());
}

class ThniytiApp extends StatelessWidget {
  const ThniytiApp({super.key});
  @override
  Widget build(BuildContext context) {
    // Garde d'authentification : JWT expiré -> retour à la Connexion
    Api.onUnauthorized = () => navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
    return MaterialApp(
      title: 'Thniyti', navigatorKey: navigatorKey, debugShowCheckedModeBanner: false, theme: buildTheme(),
      home: FutureBuilder<String?>(
        future: Api.token,
        builder: (c, s) => s.connectionState != ConnectionState.done
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : (s.data == null ? const LoginScreen() : const Shell())),
    );
  }
}

