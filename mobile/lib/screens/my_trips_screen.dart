import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/theme.dart';

class MyTripsScreen extends StatelessWidget {
  const MyTripsScreen({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(length: 2, child: Scaffold(
    appBar: AppBar(title: const Text('Mes trajets'), bottom: const TabBar(tabs: [Tab(text: 'Passager'), Tab(text: 'Conducteur')])),
    body: const TabBarView(children: [_PassengerTab(), _DriverTab()]),
  ));
}

class _PassengerTab extends StatefulWidget {
  const _PassengerTab();
  @override State<_PassengerTab> createState() => _PassengerTabState();
}

class _PassengerTabState extends State<_PassengerTab> {
  late Future<List<dynamic>> _f;
  @override void initState() { super.initState(); _reload(); }
  void _reload() => _f = Api.get('/bookings/mine').then((v) => v as List);

  Future<void> _cancel(String id) async {
    await Api.patch('/bookings/$id/cancel');
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async => setState(_reload),
    child: FutureBuilder<List<dynamic>>(future: _f, builder: (c, s) {
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      if (s.data!.isEmpty) return const Center(child: Text('Aucune réservation pour le moment.'));
      return ListView(padding: const EdgeInsets.all(16), children: [for (final b in s.data!) Card(
        color: AppColors.cream, elevation: 0, child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(DateFormat('EEE d MMM · HH:mm', 'fr').format(DateTime.parse(b['departure_time']).toLocal()), style: const TextStyle(fontWeight: FontWeight.bold)),
            const Spacer(), StatusChip(b['status']),
          ]),
          Text('${b['origin_label']} → ${b['destination_label']}'),
          Text('avec ${b['driver_name']}', style: const TextStyle(fontSize: 12)),
          if (b['meeting_point'] != null) Text('📍 Point de rencontre : ${b['meeting_point']}', style: const TextStyle(color: AppColors.green)),
          if (['pending', 'accepted'].contains(b['status'])) Align(alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => _cancel(b['id']), child: const Text('Annuler', style: TextStyle(color: AppColors.red)))),
        ])))]);
    }),
  );
}

class _DriverTab extends StatefulWidget {
  const _DriverTab();
  @override State<_DriverTab> createState() => _DriverTabState();
}

class _DriverTabState extends State<_DriverTab> {
  late Future<List<dynamic>> _f;
  @override void initState() { super.initState(); _f = Api.get('/trips/mine/published').then((v) => v as List); }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(future: _f, builder: (c, s) {
    if (!s.hasData) return const Center(child: CircularProgressIndicator());
    if (s.data!.isEmpty) return const Center(child: Text('Tu n\'as publié aucun trajet.'));
    return ListView(padding: const EdgeInsets.all(16), children: [for (final t in s.data!) Card(color: AppColors.cream, elevation: 0, child: ListTile(
      title: Text('${t['origin_label']} → ${t['destination_label']}'),
      subtitle: Text(DateFormat('EEE d MMM · HH:mm', 'fr').format(DateTime.parse(t['departure_time']).toLocal())),
      trailing: Badge(isLabelVisible: int.parse('${t['pending_count']}') > 0, label: Text('${t['pending_count']}'), child: const Icon(Icons.chevron_right)),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RequestsScreen(tripId: t['id'])))))]);
  });
}

/// Demandes reçues : accepter / refuser en un geste
class RequestsScreen extends StatefulWidget {
  final String tripId;
  const RequestsScreen({super.key, required this.tripId});
  @override State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  late Future<List<dynamic>> _f;
  @override void initState() { super.initState(); _reload(); }
  void _reload() => _f = Api.get('/bookings/trip/${widget.tripId}').then((v) => v as List);

  Future<void> _decide(String id, String decision) async {
    try { await Api.patch('/bookings/$id/decision', {'decision': decision}); }
    on ApiException catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message))); }
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Demandes reçues')),
    body: FutureBuilder<List<dynamic>>(future: _f, builder: (c, s) {
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      if (s.data!.isEmpty) return const Center(child: Text('Aucune demande.'));
      return ListView(padding: const EdgeInsets.all(16), children: [for (final b in s.data!) Card(color: AppColors.cream, elevation: 0, child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
        Row(children: [
          CircleAvatar(backgroundColor: AppColors.petrol, child: Text(b['passenger_name'][0], style: const TextStyle(color: Colors.white))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b['passenger_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${b['institution']} · ★ ${b['rating']} (${b['reviews_count']} avis)', style: const TextStyle(fontSize: 12)),
          ])),
          if (b['status'] != 'pending') StatusChip(b['status']),
        ]),
        if (b['status'] == 'pending') Row(children: [
          Expanded(child: TextButton(onPressed: () => _decide(b['id'], 'refused'), child: const Text('Refuser', style: TextStyle(color: AppColors.red)))),
          Expanded(child: ElevatedButton(onPressed: () => _decide(b['id'], 'accepted'), child: const Text('Accepter'))),
        ]),
      ])))]);
    }),
  );
}
