import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:thniyti/core/theme.dart';
import 'package:thniyti/screens/home_screen.dart';
import 'package:thniyti/screens/login_screen.dart';

void main() {
  testWidgets('Écran de connexion Thniyti s\'affiche correctement', (WidgetTester tester) async {
    await initializeDateFormatting('fr');
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Bon retour !'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('Carte de recherche Accueil affiche DÉPART et ARRIVÉE sans rognage', (WidgetTester tester) async {
    await initializeDateFormatting('fr');
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const HomeScreen()));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('DÉPART'), findsOneWidget);
    expect(find.text('ARRIVÉE'), findsOneWidget);
    expect(find.text('Rechercher un trajet'), findsOneWidget);
  });
}
