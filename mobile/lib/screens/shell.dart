import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'publish_screen.dart';
import 'my_trips_screen.dart';
import 'profile_screen.dart';

/// Barre de 4 onglets ; IndexedStack conserve l'état de chaque onglet.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: _i, children: const [HomeScreen(), PublishScreen(), MyTripsScreen(), ProfileScreen()]),
    bottomNavigationBar: NavigationBar(selectedIndex: _i, onDestinationSelected: (v) => setState(() => _i = v), destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Accueil'),
      NavigationDestination(icon: Icon(Icons.add_circle_outline), selectedIcon: Icon(Icons.add_circle), label: 'Publier'),
      NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), selectedIcon: Icon(Icons.confirmation_number), label: 'Mes trajets'),
      NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
    ]),
  );
}
