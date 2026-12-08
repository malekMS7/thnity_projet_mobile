import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../core/api.dart';
import '../core/locations.dart';
import '../core/theme.dart';
import '../widgets/trip_map.dart';
import 'profile_screen.dart';
import 'verify_email_screen.dart';

/// Publication en 3 étapes : itinéraire -> horaire -> places & prix
class PublishScreen extends StatefulWidget {
  final VoidCallback? onPublished;
  const PublishScreen({super.key, this.onPublished});
  @override
  State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen> {
  int _step = 0;
  final _origin = TextEditingController();
  final _meeting = TextEditingController();
  final _dest = TextEditingController(text: "SUP'COM, El Ghazala");
  LatLng? _originPt;
  LatLng? _destPt = kSupcomPoint;
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 30);
  int _seats = 3;
  double _price = 3;
  bool _loading = false;

  @override
  void dispose() {
    _origin.dispose();
    _meeting.dispose();
    _dest.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_step == 0) {
      if (_origin.text.trim().length < 2 || _dest.text.trim().length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Renseigne le départ et l\'arrivée (2 caractères min.).')),
        );
        return;
      }
      _originPt ??= matchKnownPlace(_origin.text);
      _destPt ??= matchKnownPlace(_dest.text);
    }
    if (_step == 1) {
      final dt = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
      if (dt.isBefore(DateTime.now())) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choisis une date et une heure dans le futur.')),
        );
        return;
      }
    }
    setState(() => _step++);
  }

  Future<void> _pickOnMap({required bool isOrigin}) async {
    final initial = isOrigin
        ? (_originPt ?? matchKnownPlace(_origin.text) ?? kSupcomPoint)
        : (_destPt ?? matchKnownPlace(_dest.text) ?? kSupcomPoint);
    final pt = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          title: isOrigin ? 'Point de départ' : 'Point d\'arrivée',
          initial: initial,
        ),
      ),
    );
    if (pt != null) {
      setState(() {
        if (isOrigin) {
          _originPt = pt;
        } else {
          _destPt = pt;
        }
      });
    }
  }

  Future<void> _publish() async {
    final dt = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
    final oPt = _originPt ?? matchKnownPlace(_origin.text);
    final dPt = _destPt ?? matchKnownPlace(_dest.text);
    setState(() => _loading = true);
    try {
      await Api.post('/trips', {
        'originLabel': _origin.text.trim(),
        if (_meeting.text.trim().isNotEmpty) 'exactMeetingPoint': _meeting.text.trim(),
        'destinationLabel': _dest.text.trim(),
        'departureTime': dt.toUtc().toIso8601String(),
        'seats': _seats,
        'pricePerSeat': _price,
        if (oPt != null) ...{'originLat': oPt.latitude, 'originLng': oPt.longitude},
        if (dPt != null) ...{'destLat': dPt.latitude, 'destLng': dPt.longitude},
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Trajet publié ✔')),
      );
      setState(() {
        _step = 0;
        _origin.clear();
        _meeting.clear();
        _originPt = null;
      });
      widget.onPublished?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'NOT_VERIFIED') {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const VerifyEmailScreen()),
        );
      } else if (e.code == 'NO_VEHICLE') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        await showVehicleSheet(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text('Publier un trajet · ${_step + 1}/3', style: const TextStyle(fontSize: 18)),
        ),
        body: Column(
          children: [
            LinearProgressIndicator(
              value: (_step + 1) / 3,
              color: AppColors.petrol,
              backgroundColor: AppColors.cream,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_step == 0) ...[
                    TextField(
                      controller: _origin,
                      onChanged: (v) => _originPt = matchKnownPlace(v),
                      decoration: InputDecoration(
                        labelText: 'Départ (zone visible par tous)',
                        hintText: 'Ennasr 2, Ariana',
                        suffixIcon: IconButton(
                          tooltip: 'Choisir sur la carte',
                          icon: Icon(
                            Icons.map_outlined,
                            color: _originPt != null ? AppColors.green : AppColors.petrol,
                          ),
                          onPressed: () => _pickOnMap(isOrigin: true),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final p in kTunisPlaces.take(5))
                          ActionChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(p.label.split(',').first, style: const TextStyle(fontSize: 11)),
                            onPressed: () => setState(() {
                              _origin.text = p.label;
                              _originPt = p.point;
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _meeting,
                      decoration: const InputDecoration(
                        labelText: 'Point de rencontre exact',
                        prefixIcon: Icon(Icons.lock_outline),
                        helperText: 'Affiché seulement aux passagers acceptés',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _dest,
                      onChanged: (v) => _destPt = matchKnownPlace(v),
                      decoration: InputDecoration(
                        labelText: 'Arrivée',
                        suffixIcon: IconButton(
                          tooltip: 'Choisir sur la carte',
                          icon: Icon(
                            Icons.map_outlined,
                            color: _destPt != null ? AppColors.green : AppColors.petrol,
                          ),
                          onPressed: () => _pickOnMap(isOrigin: false),
                        ),
                      ),
                    ),
                    if (_originPt != null || _destPt != null) ...[
                      const SizedBox(height: 16),
                      TripRouteMap(
                        origin: _originPt,
                        destination: _destPt,
                        exactHidden: false,
                        height: 160,
                      ),
                    ],
                  ],
                  if (_step == 1) ...[
                    ListTile(
                      tileColor: AppColors.cream,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: const Icon(Icons.calendar_today),
                      title: Text('${_date.day}/${_date.month}/${_date.year}'),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 90)),
                        );
                        if (d != null) setState(() => _date = d);
                      },
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      tileColor: AppColors.cream,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: const Icon(Icons.schedule),
                      title: Text(_time.format(context)),
                      onTap: () async {
                        final t = await showTimePicker(context: context, initialTime: _time);
                        if (t != null) setState(() => _time = t);
                      },
                    ),
                  ],
                  if (_step == 2) ...[
                    const Text('Places disponibles', style: TextStyle(fontWeight: FontWeight.w600)),
                    Slider(
                      value: _seats.toDouble(),
                      min: 1,
                      max: 6,
                      divisions: 5,
                      label: '$_seats',
                      onChanged: (v) => setState(() => _seats = v.round()),
                    ),
                    const Text('Prix par place (DT)', style: TextStyle(fontWeight: FontWeight.w600)),
                    Slider(
                      value: _price,
                      min: 0,
                      max: 15,
                      divisions: 30,
                      label: _price.toStringAsFixed(1),
                      onChanged: (v) => setState(() => _price = v),
                    ),
                    Card(
                      color: AppColors.cream,
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          '${_origin.text} → ${_dest.text}\n$_seats place(s) · ${_price.toStringAsFixed(1)} DT / place',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (_step > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _step--),
                        child: const Text('Retour'),
                      ),
                    ),
                  if (_step > 0) const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _loading ? null : () => _step < 2 ? _nextStep() : _publish(),
                      child: Text(_step < 2 ? 'Suivant' : 'Publier'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
