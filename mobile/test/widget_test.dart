import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:thniyti/screens/login_screen.dart';

void main() {
  testWidgets('Écran de connexion Thniyti s\'affiche correctement', (WidgetTester tester) async {
    await initializeDateFormatting('fr');
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(find.text('Bon retour !'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });
}
