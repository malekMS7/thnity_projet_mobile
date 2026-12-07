import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/theme.dart';

class TripDetailScreen extends StatefulWidget {
  final String tripId;
  const TripDetailScreen({super.key, required this.tripId});
  @override State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  late Future<Map> _future;
  bool _sending = false;

  @override void initState() { super.initState(); _load(); }
  void _load() => _future = Api.get('/trips/${widget.tripId}').then((v) => v as Map);

  Future<void> _request() async {
    setState(() => _sending = true);
    try {
      await Api.post('/bookings', {'tripId': widget.tripId, 'seats': 1});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Demande envoyée. Suis-la dans « Mes trajets ».')));
      setState(_load);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally { if (mounted) setState(() => _sending = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Détail du trajet')),
    body: FutureBuilder<Map>(future: _future, builder: (c, s) {
      if (!s.hasData) return s.hasError ? Center(child: Text('${s.error}')) : const Center(child: CircularProgressIndicator());
      final t = s.data!;
      final dt = DateTime.parse(t['departure_time']).toLocal();
      final v = t['vehicle'] as Map?;
      final status = t['my_booking_status'] as String?;
      return Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(DateFormat('EEEE d MMMM', 'fr').format(dt), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 12),
          Row(children: [
            CircleAvatar(radius: 24, backgroundColor: AppColors.petrol, child: Text(t['driver_name'][0], style: const TextStyle(color: Colors.white))),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['driver_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('${t['study_year'] ?? ''}e année · ${t['institution']}', style: const TextStyle(fontSize: 12)),
              Row(children: [const Icon(Icons.star, size: 14, color: AppColors.orange), Text(' ${t['rating']}')]),
            ]),
          ]),
          if (v != null) ...[const SizedBox(height: 12), Chip(avatar: const Icon(Icons.directions_car, size: 16), label: Text('${v['model']} · ${v['color'] ?? ''} · ${v['seats']} places'))],
          const Divider(height: 32),
          _stop(Icons.radio_button_unchecked, '${DateFormat('HH:mm').format(dt)} · ${t['origin_label']}', 'Zone approximative'),
          _stop(Icons.location_on, t['destination_label'], ''),
          const SizedBox(height: 12),
          // Vie privée : cadenas tant que la demande n'est pas acceptée
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Icon(t['exact_address_hidden'] ? Icons.lock : Icons.place, color: AppColors.petrol),
              const SizedBox(width: 12),
              Expanded(child: Text(t['exact_address_hidden']
                  ? 'Adresse exacte masquée. Le point de rencontre s\'affiche dès que le conducteur accepte ta demande.'
                  : 'Point de rencontre : ${t['exact_meeting_point'] ?? '—'}')),
            ]),
          ),
          const SizedBox(height: 12),
          Text('${t['price_per_seat']} DT par place · ${t['seats_left']}/${t['seats_total']} places libres'),
        ])),
        Padding(padding: const EdgeInsets.all(16), child: status != null
            ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Text('Ta demande : '), StatusChip(status)])
            : ElevatedButton(onPressed: _sending ? null : _request, child: const Text('Demander une place'))),
      ]);
    }),
  );

  Widget _stop(IconData i, String title, String sub) => ListTile(contentPadding: EdgeInsets.zero, leading: Icon(i, color: AppColors.petrol), title: Text(title), subtitle: sub.isEmpty ? null : Text(sub));
}
