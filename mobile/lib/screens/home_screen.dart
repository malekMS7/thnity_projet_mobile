import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'my_trips_screen.dart';
import 'nearby_trips_screen.dart';
import 'notifications_screen.dart';
import 'results_screen.dart';
import 'trip_detail_screen.dart';
import 'verify_email_screen.dart';

class HomeScreen extends StatefulWidget {
  final int refreshTick;
  final VoidCallback? onSeeAllTrips;
  const HomeScreen({super.key, this.refreshTick = 0, this.onSeeAllTrips});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _from = TextEditingController(text: 'Ennasr');
  final _to = TextEditingController(text: "SUP'COM");
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  int _seats = 1;

  Map? _me;
  Map? _nextTrip;
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _loadDashboard();
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    try {
      final results = await Future.wait([
        Api.get('/auth/me'),
        Api.get('/trips/mine/next'),
        Api.get('/notifications/unread-count'),
      ]);
      if (!mounted) return;
      setState(() {
        _me = results[0] as Map?;
        _nextTrip = results[1] as Map?;
        _unreadCount = ((results[2] as Map?)?['count'] as int?) ?? 0;
      });
    } catch (_) {}
  }

  void _swap() => setState(() {
        final t = _from.text;
        _from.text = _to.text;
        _to.text = t;
      });

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _search() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResultsScreen(
          from: _from.text.trim(),
          to: _to.text.trim(),
          date: _date,
          seats: _seats,
        ),
      ),
    );
    _loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final firstName = _me?['first_name'] as String?;
    final verified = _me == null ? true : (_me?['verified'] == true);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadDashboard,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          firstName != null ? 'Bonjour, $firstName 👋' : 'Bonjour 👋',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        Text(
                          'Où vas-tu ?',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppColors.petrol,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                      );
                      _loadDashboard();
                    },
                    icon: Badge(
                      isLabelVisible: _unreadCount > 0,
                      label: Text('$_unreadCount'),
                      child: const Icon(Icons.notifications_outlined, color: AppColors.petrol),
                    ),
                  ),
                ],
              ),
              if (!verified) ...[
                const SizedBox(height: 12),
                Card(
                  color: AppColors.orange.withValues(alpha: 0.12),
                  elevation: 0,
                  child: ListTile(
                    leading: const Icon(Icons.verified_user_outlined, color: AppColors.orange),
                    title: const Text(
                      'Vérifie ton e-mail universitaire',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    subtitle: const Text(
                      'Requis pour publier ou réserver un trajet.',
                      style: TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final ok = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VerifyEmailScreen(email: _me?['email'] as String?),
                        ),
                      );
                      if (ok == true) _loadDashboard();
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.petrol,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    _box(
                      TextField(
                        controller: _from,
                        decoration: const InputDecoration(
                          labelText: 'Départ',
                          prefixIcon: Icon(Icons.radio_button_unchecked, size: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Stack(
                      alignment: Alignment.centerRight,
                      children: [
                        _box(
                          TextField(
                            controller: _to,
                            decoration: const InputDecoration(
                              labelText: 'Arrivée',
                              prefixIcon: Icon(Icons.location_on, color: AppColors.orange),
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          onPressed: _swap,
                          icon: const Icon(Icons.swap_vert),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: _pickDate,
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(DateFormat('EEE d MMM', 'fr').format(_date)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<int>(
                          value: _seats,
                          dropdownColor: AppColors.petrol,
                          underline: const SizedBox(),
                          items: [
                            for (var i = 1; i <= 4; i++)
                              DropdownMenuItem(
                                value: i,
                                child: Text(
                                  '  $i pl. ',
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() => _seats = v!),
                          iconEnabledColor: Colors.white,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _search,
                      icon: const Icon(Icons.search),
                      label: const Text('Rechercher'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  side: const BorderSide(color: AppColors.petrol),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NearbyTripsScreen()),
                  );
                  _loadDashboard();
                },
                icon: const Icon(Icons.map_outlined),
                label: const Text('Trajets près de moi (Carte & GPS)'),
              ),
              if (_nextTrip != null) ...[
                const SizedBox(height: 22),
                Row(
                  children: [
                    Text(
                      'Mon prochain trajet',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const Spacer(),
                    if (widget.onSeeAllTrips != null)
                      TextButton(
                        onPressed: widget.onSeeAllTrips,
                        child: const Text('Voir tout'),
                      ),
                  ],
                ),
                _NextTripCard(
                  trip: _nextTrip!,
                  onReturn: _loadDashboard,
                ),
              ],
              const SizedBox(height: 22),
              Text(
                'Trajets fréquents',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final r in ['La Marsa', 'Tunis Centre', 'Ennasr 2'])
                    ActionChip(
                      avatar: const Icon(Icons.history, size: 16),
                      label: Text("$r → SUP'COM"),
                      onPressed: () => setState(() {
                        _from.text = r;
                        _to.text = "SUP'COM";
                      }),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _box(Widget child) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(color: Colors.white, child: child),
      );
}

class _NextTripCard extends StatelessWidget {
  final Map trip;
  final VoidCallback onReturn;
  const _NextTripCard({required this.trip, required this.onReturn});

  @override
  Widget build(BuildContext context) {
    final dt = DateTime.parse(trip['departure_time']).toLocal();
    final isDriver = trip['role'] == 'driver';
    final pending = (trip['pending_count'] as int?) ?? 0;
    return Card(
      color: AppColors.cream,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        onTap: () async {
          if (isDriver) {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => RequestsScreen(tripId: trip['trip_id'])),
            );
          } else {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: trip['trip_id'])),
            );
          }
          onReturn();
        },
        leading: CircleAvatar(
          backgroundColor: AppColors.petrol,
          child: Icon(
            isDriver ? Icons.directions_car : Icons.airline_seat_recline_normal,
            color: Colors.white,
          ),
        ),
        title: Text(
          '${DateFormat('EEE d MMM · HH:mm', 'fr').format(dt)}\n${trip['origin_label']} → ${trip['destination_label']}',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        subtitle: Text(
          isDriver
              ? (pending > 0 ? '$pending demande(s) en attente' : 'Conducteur')
              : 'avec ${trip['other_name'] ?? ''}',
          style: const TextStyle(fontSize: 12),
        ),
        isThreeLine: true,
        trailing: StatusChip(trip['status']),
      ),
    );
  }
}
