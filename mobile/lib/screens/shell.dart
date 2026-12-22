import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import 'home_screen.dart';
import 'publish_screen.dart';
import 'my_trips_screen.dart';
import 'profile_screen.dart';

/// Barre de 4 onglets avec navigation gestuelle fluide (glissement horizontal entre onglets).
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  int _i = 0;
  int _refreshTick = 0;
  late final PageController _pageController = PageController(initialPage: 0);

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void selectTab(int index) {
    if (index == _i) {
      setState(() => _refreshTick++);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _i = index;
      _refreshTick++;
    });
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPageChanged(int index) {
    if (_i == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _i = index;
      _refreshTick++;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _i == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _i != 0) {
            selectTab(0);
          }
        },
        child: Scaffold(
          body: PageView(
            controller: _pageController,
            onPageChanged: _onPageChanged,
            physics: const BouncingScrollPhysics(),
            children: [
              _KeepAliveTab(
                child: HomeScreen(
                  refreshTick: _refreshTick,
                  onSeeAllTrips: () => selectTab(2),
                  onPublishTap: () => selectTab(1),
                ),
              ),
              _KeepAliveTab(
                child: PublishScreen(onPublished: () => selectTab(2)),
              ),
              _KeepAliveTab(
                child: MyTripsScreen(refreshTick: _refreshTick),
              ),
              _KeepAliveTab(
                child: ProfileScreen(refreshTick: _refreshTick),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(top: BorderSide(color: AppColors.border)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.petrol.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: NavigationBar(
              selectedIndex: _i,
              onDestinationSelected: selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore),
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
          ),
        ),
      );
}

class _KeepAliveTab extends StatefulWidget {
  final Widget child;
  const _KeepAliveTab({required this.child});
  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
