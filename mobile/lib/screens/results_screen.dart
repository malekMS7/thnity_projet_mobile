import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'trip_detail_screen.dart';

class ResultsScreen extends StatefulWidget {
  final String from, to; final DateTime date; final int seats;
  const ResultsScreen({super.key, required this.from, required this.to, required this.date, required this.seats});
  @override State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late Future<List<dynamic>> _future;
  bool _myInstitution = false;

  @override void initState() { super.initState(); _load(); }
  void _load() => _future = Api.get('/trips/search', query: {
    'from': widget.from, 'to': widget.to, 'seats': '${widget.seats}',
    'date': DateFormat('yyyy-MM-dd').format(widget.date),
    if (_myInstitution) 'institution': "SUP'COM",
  }).then((v) => v as List);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${widget.from} → ${widget.to}', style: const TextStyle(fontSize: 18))),
    body: Column(children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
        FilterChip(label: const Text('Mon établissement'), selected: _myInstitution, onSelected: (v) => setState(() { _myInstitution = v; _load(); })),
      ])),
      Expanded(child: FutureBuilder<List<dynamic>>(future: _future, builder: (c, s) {
        if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (s.hasError) return Center(child: Text('${s.error}'));
        final trips = s.data!;
        if (trips.isEmpty) return const Center(child: Text('Aucun trajet trouvé pour cette date.'));
        return ListView.separated(padding: const EdgeInsets.all(16), itemCount: trips.length, separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _TripCard(trips[i]));
      })),
    ]),
  );
}

class _TripCard extends StatelessWidget {
  final Map t; const _TripCard(this.t);
  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm').format(DateTime.parse(t['departure_time']).toLocal());
    final name = t['driver_name'] as String;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: t['id']))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(time, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.petrol)),
            Text('${t['origin_label']} → ${t['destination_label']}', style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Row(children: [
              CircleAvatar(radius: 14, backgroundColor: AppColors.petrol, child: Text(name[0], style: const TextStyle(color: Colors.white, fontSize: 12))),
              const SizedBox(width: 8), Text('$name${t['driver_verified'] == true ? ' ✔' : ''}'),
              const SizedBox(width: 8), const Icon(Icons.star, size: 14, color: AppColors.orange),
              Text(' ${t['rating']} (${t['reviews_count']} avis)', style: const TextStyle(fontSize: 11)),
            ]),
          ])),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${t['price_per_seat']} DT', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.orange)),
            const Text('par place', style: TextStyle(fontSize: 11)),
            Text('${t['seats_left']} places', style: const TextStyle(fontSize: 12)),
          ]),
        ]),
      ),
    );
  }
}
