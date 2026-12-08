import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'public_profile_screen.dart';
import 'review_screen.dart';
import 'trip_detail_screen.dart';

class MyTripsScreen extends StatelessWidget {
  final int refreshTick;
  const MyTripsScreen({super.key, this.refreshTick = 0});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Mes trajets'),
            bottom: const TabBar(
              tabs: [Tab(text: 'Passager'), Tab(text: 'Conducteur')],
            ),
          ),
          body: TabBarView(
            children: [
              _PassengerTab(refreshTick: refreshTick),
              _DriverTab(refreshTick: refreshTick),
            ],
          ),
        ),
      );
}

class _PassengerTab extends StatefulWidget {
  final int refreshTick;
  const _PassengerTab({required this.refreshTick});
  @override
  State<_PassengerTab> createState() => _PassengerTabState();
}

class _PassengerTabState extends State<_PassengerTab> {
  late Future<List<dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(covariant _PassengerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      setState(_reload);
    }
  }

  void _reload() {
    _f = Api.get('/bookings/mine').then((v) => v as List);
  }

  Future<void> _cancel(String id) async {
    try {
      await Api.patch('/bookings/$id/cancel');
      setState(_reload);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async => setState(_reload),
        child: FutureBuilder<List<dynamic>>(
          future: _f,
          builder: (c, s) {
            if (!s.hasData) {
              return s.hasError
                  ? Center(child: Text('${s.error}'))
                  : const Center(child: CircularProgressIndicator());
            }
            if (s.data!.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 160),
                  Center(child: Text('Aucune réservation pour le moment.')),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final b in s.data!)
                  Card(
                    color: AppColors.cream,
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TripDetailScreen(tripId: b['trip_id']),
                          ),
                        );
                        setState(_reload);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  DateFormat('EEE d MMM · HH:mm', 'fr').format(
                                    DateTime.parse(b['departure_time']).toLocal(),
                                  ),
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const Spacer(),
                                StatusChip(b['status']),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('${b['origin_label']} → ${b['destination_label']}'),
                            Text(
                              'avec ${b['driver_name']} · ${b['seats']} place(s)',
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (b['meeting_point'] != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                '📍 Point de rencontre : ${b['meeting_point']}',
                                style: const TextStyle(
                                  color: AppColors.green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (b['driver_phone'] != null)
                                  TextButton.icon(
                                    onPressed: () => launchUrl(Uri.parse('tel:${b['driver_phone']}')),
                                    icon: const Icon(Icons.phone_outlined, size: 16),
                                    label: const Text('Appeler'),
                                  ),
                                if (['pending', 'accepted'].contains(b['status']))
                                  TextButton(
                                    onPressed: () => _cancel(b['id']),
                                    child: const Text('Annuler', style: TextStyle(color: AppColors.red)),
                                  ),
                                if (b['status'] == 'done' && b['reviewed'] != true)
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(120, 38),
                                    ),
                                    onPressed: () async {
                                      final ok = await Navigator.push<bool>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ReviewScreen(
                                            bookingId: b['id'],
                                            targetName: b['driver_name'],
                                          ),
                                        ),
                                      );
                                      if (ok == true) setState(_reload);
                                    },
                                    icon: const Icon(Icons.star_outline, size: 16),
                                    label: const Text('Évaluer'),
                                  ),
                                if (b['status'] == 'done' && b['reviewed'] == true)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 6),
                                    child: Text(
                                      'Avis envoyé ✔',
                                      style: TextStyle(fontSize: 12, color: AppColors.green),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

class _DriverTab extends StatefulWidget {
  final int refreshTick;
  const _DriverTab({required this.refreshTick});
  @override
  State<_DriverTab> createState() => _DriverTabState();
}

class _DriverTabState extends State<_DriverTab> {
  late Future<List<dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(covariant _DriverTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      setState(_reload);
    }
  }

  void _reload() {
    _f = Api.get('/trips/mine/published').then((v) => v as List);
  }

  Future<void> _action(String tripId, String act) async {
    try {
      await Api.patch('/trips/$tripId/$act');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(act == 'complete' ? 'Trajet terminé ✔' : 'Trajet annulé')),
      );
      setState(_reload);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async => setState(_reload),
        child: FutureBuilder<List<dynamic>>(
          future: _f,
          builder: (c, s) {
            if (!s.hasData) {
              return s.hasError
                  ? Center(child: Text('${s.error}'))
                  : const Center(child: CircularProgressIndicator());
            }
            if (s.data!.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 160),
                  Center(child: Text("Tu n'as publié aucun trajet.")),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final t in s.data!)
                  _buildDriverCard(t as Map),
              ],
            );
          },
        ),
      );

  Widget _buildDriverCard(Map t) {
    final dt = DateTime.parse(t['departure_time']).toLocal();
    final pending = int.tryParse('${t['pending_count']}') ?? 0;
    final active = ['open', 'full'].contains(t['status']);
    final canComplete = active && DateTime.now().isAfter(dt);

    return Card(
      color: AppColors.cream,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${t['origin_label']} → ${t['destination_label']}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${DateFormat('EEE d MMM · HH:mm', 'fr').format(dt)} · ${t['seats_left']}/${t['seats_total']} pl. libres',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatusChip(t['status']),
                  const SizedBox(width: 8),
                  Badge(
                    isLabelVisible: pending > 0,
                    label: Text('$pending'),
                    child: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => RequestsScreen(tripId: t['id'])),
                );
                setState(_reload);
              },
            ),
            if (active)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (canComplete)
                    TextButton.icon(
                      onPressed: () => _action(t['id'], 'complete'),
                      icon: const Icon(Icons.check_circle_outline, size: 16, color: AppColors.green),
                      label: const Text('Terminer', style: TextStyle(color: AppColors.green)),
                    ),
                  TextButton.icon(
                    onPressed: () => _action(t['id'], 'cancel'),
                    icon: const Icon(Icons.cancel_outlined, size: 16, color: AppColors.red),
                    label: const Text('Annuler', style: TextStyle(color: AppColors.red)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Demandes reçues : accepter / refuser en un geste, puis évaluer les passagers une fois le trajet terminé.
class RequestsScreen extends StatefulWidget {
  final String tripId;
  const RequestsScreen({super.key, required this.tripId});
  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  late Future<List<dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _f = Api.get('/bookings/trip/${widget.tripId}').then((v) => v as List);
  }

  Future<void> _decide(String id, String decision) async {
    try {
      await Api.patch('/bookings/$id/decision', {'decision': decision});
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Demandes & passagers')),
        body: RefreshIndicator(
          onRefresh: () async => setState(_reload),
          child: FutureBuilder<List<dynamic>>(
            future: _f,
            builder: (c, s) {
              if (!s.hasData) {
                return s.hasError
                    ? Center(child: Text('${s.error}'))
                    : const Center(child: CircularProgressIndicator());
              }
              if (s.data!.isEmpty) {
                return const Center(child: Text('Aucune demande reçue pour ce trajet.'));
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final b in s.data!)
                    Card(
                      color: AppColors.cream,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PublicProfileScreen(userId: b['passenger_id']),
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: AppColors.petrol,
                                    child: Text(
                                      b['passenger_name'][0],
                                      style: const TextStyle(color: Colors.white),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${b['passenger_name']} · ${b['seats']} pl.',
                                          style: const TextStyle(fontWeight: FontWeight.w600),
                                        ),
                                        Text(
                                          '${b['institution']} · ★ ${b['rating']} (${b['reviews_count']} avis)',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        if (b['phone'] != null)
                                          Text(
                                            '📞 ${b['phone']}',
                                            style: const TextStyle(fontSize: 12, color: AppColors.green),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (b['status'] != 'pending') StatusChip(b['status']),
                                ],
                              ),
                            ),
                            if (b['status'] == 'pending') ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextButton(
                                      onPressed: () => _decide(b['id'], 'refused'),
                                      child: const Text('Refuser', style: TextStyle(color: AppColors.red)),
                                    ),
                                  ),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () => _decide(b['id'], 'accepted'),
                                      child: const Text('Accepter'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (b['status'] == 'done' && b['reviewed'] != true) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final ok = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ReviewScreen(
                                          bookingId: b['id'],
                                          targetName: b['passenger_name'],
                                        ),
                                      ),
                                    );
                                    if (ok == true) setState(_reload);
                                  },
                                  icon: const Icon(Icons.star_outline, size: 16),
                                  label: const Text('Évaluer ce passager'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );
}
