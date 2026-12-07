import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';

/// Publication en 3 étapes : itinéraire -> horaire -> places & prix
class PublishScreen extends StatefulWidget {
  const PublishScreen({super.key});
  @override State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen> {
  int _step = 0;
  final _origin = TextEditingController(), _meeting = TextEditingController(), _dest = TextEditingController(text: "SUP'COM, El Ghazala");
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 30);
  int _seats = 3; double _price = 3; bool _loading = false;

  Future<void> _publish() async {
    final dt = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
    setState(() => _loading = true);
    try {
      await Api.post('/trips', {
        'originLabel': _origin.text.trim(), 'exactMeetingPoint': _meeting.text.trim(), 'destinationLabel': _dest.text.trim(),
        'departureTime': dt.toUtc().toIso8601String(), 'seats': _seats, 'pricePerSeat': _price,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Trajet publié ✔')));
      setState(() => _step = 0);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Publier un trajet · ${_step + 1}/3', style: const TextStyle(fontSize: 18))),
    body: Column(children: [
      LinearProgressIndicator(value: (_step + 1) / 3, color: AppColors.petrol, backgroundColor: AppColors.cream),
      Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
        if (_step == 0) ...[
          TextField(controller: _origin, decoration: const InputDecoration(labelText: 'Départ (visible par tous)', hintText: 'Ennasr 2, Ariana')),
          const SizedBox(height: 12),
          TextField(controller: _meeting, decoration: const InputDecoration(labelText: 'Point de rencontre exact', prefixIcon: Icon(Icons.lock_outline),
              helperText: 'Affiché seulement aux passagers acceptés')),
          const SizedBox(height: 12),
          TextField(controller: _dest, decoration: const InputDecoration(labelText: 'Arrivée')),
        ],
        if (_step == 1) ...[
          ListTile(tileColor: AppColors.cream, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: const Icon(Icons.calendar_today), title: Text('${_date.day}/${_date.month}/${_date.year}'),
              onTap: () async { final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90))); if (d != null) setState(() => _date = d); }),
          const SizedBox(height: 12),
          ListTile(tileColor: AppColors.cream, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              leading: const Icon(Icons.schedule), title: Text(_time.format(context)),
              onTap: () async { final t = await showTimePicker(context: context, initialTime: _time); if (t != null) setState(() => _time = t); }),
        ],
        if (_step == 2) ...[
          const Text('Places disponibles', style: TextStyle(fontWeight: FontWeight.w600)),
          Slider(value: _seats.toDouble(), min: 1, max: 4, divisions: 3, label: '$_seats', onChanged: (v) => setState(() => _seats = v.round())),
          const Text('Prix par place (DT)', style: TextStyle(fontWeight: FontWeight.w600)),
          Slider(value: _price, min: 0, max: 10, divisions: 20, label: _price.toStringAsFixed(1), onChanged: (v) => setState(() => _price = v)),
          Text('$_seats place(s) · ${_price.toStringAsFixed(1)} DT'),
        ],
      ])),
      Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        if (_step > 0) Expanded(child: OutlinedButton(onPressed: () => setState(() => _step--), child: const Text('Retour'))),
        if (_step > 0) const SizedBox(width: 12),
        Expanded(child: ElevatedButton(
          onPressed: _loading ? null : () => _step < 2 ? setState(() => _step++) : _publish(),
          child: Text(_step < 2 ? 'Suivant' : 'Publier'))),
      ])),
    ]),
  );
}
