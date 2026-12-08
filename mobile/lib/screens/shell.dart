import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'publish_screen.dart';
import 'my_trips_screen.dart';
import 'profile_screen.dart';

/// Barre de 4 onglets ; permet aussi aux écrans enfants de basculer d'onglet.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  int _i = 0;
  int _refreshTick = 0;

  void selectTab(int index) => setState(() {
        _i = index;
        _refreshTick++;
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(
          index: _i,
          children: [
            HomeScreen(refreshTick: _refreshTick, onSeeAllTrips: () => selectTab(2)),
            PublishScreen(onPublished: () => selectTab(2)),
            MyTripsScreen(refreshTick: _refreshTick),
            ProfileScreen(refreshTick: _refreshTick),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Accueil',
            ),
            NavigationDestination(
              icon: Icon(Icons.add_circle_outline),
              selectedIcon: Icon(Icons.add_circle),
              label: 'Publier',
            ),
            NavigationDestination(
              icon: Icon(Icons.confirmation_number_outlined),
              selectedIcon: Icon(Icons.confirmation_number),
              label: 'Mes trajets',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
            ),
          ],
        ),
      );
}
