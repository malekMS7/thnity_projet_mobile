import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../core/api.dart';
import '../core/locations.dart';
import '../core/theme.dart';
import '../widgets/trip_map.dart';
import 'profile_screen.dart';
import 'verify_email_screen.dart';

/// Publication en 3 étapes interactives : itinéraire -> horaire -> places & tarif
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
  double _price = 3.0;
  final _priceCtrl = TextEditingController(text: '3.0');
  bool _loading = false;

  @override
  void dispose() {
    _origin.dispose();
    _meeting.dispose();
    _dest.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  void _setPrice(double value, {bool syncText = true}) {
    final clamped = (value < 0 ? 0.0 : (value > 10000 ? 10000.0 : value));
    final clean = (clamped * 100).round() / 100.0;
    setState(() {
      _price = clean;
      if (syncText) {
        final txt = clean == clean.roundToDouble()
            ? clean.toStringAsFixed(1)
            : clean.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
        _priceCtrl.value = TextEditingValue(
          text: txt,
          selection: TextSelection.collapsed(offset: txt.length),
        );
      }
    });
  }

  void _goToStep(int target) {
    if (target == _step || target < 0 || target > 2) return;
    if (target > 0) {
      if (_origin.text.trim().length < 2 || _dest.text.trim().length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Renseigne le départ et l\'arrivée (2 caractères min.).')),
        );
        return;
      }
      _originPt ??= matchKnownPlace(_origin.text);
      _destPt ??= matchKnownPlace(_dest.text);
    }
    if (target > 1) {
      final dt = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
      if (dt.isBefore(DateTime.now())) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choisis une date et une heure dans le futur.')),
        );
        return;
      }
    }
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() => _step = target);
  }

  void _swapRoute() {
    HapticFeedback.lightImpact();
    setState(() {
      final txt = _origin.text;
      _origin.text = _dest.text;
      _dest.text = txt;
      final pt = _originPt;
      _originPt = _destPt;
      _destPt = pt;
    });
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
    final parsedPrice = double.tryParse(_priceCtrl.text.trim().replaceAll(',', '.'));
    if (parsedPrice == null || parsedPrice < 0 || parsedPrice > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saisis un tarif valide en DT (ex. 3.5 ou 25).')),
      );
      return;
    }
    _price = (parsedPrice * 100).round() / 100.0;
    final dt = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
    final oPt = _originPt ?? matchKnownPlace(_origin.text);
    final dPt = _destPt ?? matchKnownPlace(_dest.text);
    HapticFeedback.mediumImpact();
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
        const SnackBar(content: Text('Trajet publié avec succès ✔')),
      );
      setState(() {
        _step = 0;
        _origin.clear();
        _meeting.clear();
        _originPt = null;
        _price = 3.0;
        _priceCtrl.text = '3.0';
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
  Widget build(BuildContext context) {
    const stepTitles = ['Itinéraire', 'Horaire', 'Places & Tarif'];

    return Scaffold(
      appBar: AppBar(title: const Text('Publier un trajet')),
      body: Column(
        children: [
          // Barre d'étapes interactive (cliquable)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _goToStep(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                        decoration: BoxDecoration(
                          color: _step == i
                              ? AppColors.petrol
                              : (i < _step ? AppColors.petrol.withValues(alpha: 0.10) : AppColors.fieldBg),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 18,
                              height: 18,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _step == i
                                    ? Colors.white
                                    : (i < _step ? AppColors.petrol : AppColors.muted.withValues(alpha: 0.25)),
                              ),
                              child: i < _step
                                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                                  : Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: _step == i ? AppColors.petrol : AppColors.ink,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                stepTitles[i],
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _step == i
                                      ? Colors.white
                                      : (i < _step ? AppColors.petrol : AppColors.muted),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (i < 2) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: ListView(
                key: ValueKey(_step),
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  if (_step == 0) _buildRouteStep(),
                  if (_step == 1) _buildScheduleStep(),
                  if (_step == 2) _buildPricingStep(),
                ],
              ),
            ),
          ),
          // Barre de boutons Suivant / Retour / Publier
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _goToStep(_step - 1),
                        child: const Text('Retour'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _loading ? null : () => _step < 2 ? _goToStep(_step + 1) : _publish(),
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(_step < 2 ? Icons.arrow_forward_rounded : Icons.check_circle_outline),
                      label: Text(_step < 2 ? 'Continuer' : 'Publier mon trajet'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'DÉPART (ZONE PUBLIQUE)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: AppColors.petrol,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => _pickOnMap(isOrigin: true),
                      icon: Icon(
                        Icons.map_outlined,
                        size: 16,
                        color: _originPt != null ? AppColors.green : AppColors.petrol,
                      ),
                      label: Text(
                        _originPt != null ? 'Point GPS ✔' : 'Carte',
                        style: TextStyle(
                          fontSize: 12,
                          color: _originPt != null ? AppColors.green : AppColors.petrol,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _origin,
                  onChanged: (v) => setState(() => _originPt = matchKnownPlace(v)),
                  decoration: const InputDecoration(
                    hintText: 'Ex. Ennasr 2, Ariana',
                    prefixIcon: Icon(Icons.trip_origin, size: 18, color: AppColors.petrol),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final p in kTunisPlaces.take(5))
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(p.label.split(',').first, style: const TextStyle(fontSize: 11.5)),
                        onPressed: () => setState(() {
                          _origin.text = p.label;
                          _originPt = p.point;
                        }),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const Expanded(child: Divider(color: AppColors.border)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: _swapRoute,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.fieldBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.swap_vert_rounded, size: 16, color: AppColors.petrol),
                                SizedBox(width: 4),
                                Text(
                                  'Inverser',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.petrol,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Expanded(child: Divider(color: AppColors.border)),
                    ],
                  ),
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'ARRIVÉE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: AppColors.orange,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => _pickOnMap(isOrigin: false),
                      icon: Icon(
                        Icons.map_outlined,
                        size: 16,
                        color: _destPt != null ? AppColors.green : AppColors.petrol,
                      ),
                      label: Text(
                        _destPt != null ? 'Point GPS ✔' : 'Carte',
                        style: TextStyle(
                          fontSize: 12,
                          color: _destPt != null ? AppColors.green : AppColors.petrol,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _dest,
                  onChanged: (v) => setState(() => _destPt = matchKnownPlace(v)),
                  decoration: const InputDecoration(
                    hintText: "Ex. SUP'COM, El Ghazala",
                    prefixIcon: Icon(Icons.location_on, size: 20, color: AppColors.orange),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 17, color: AppColors.green),
                    SizedBox(width: 6),
                    Text(
                      'POINT DE RENCONTRE PRIVÉ',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Révélé uniquement aux étudiants que tu acceptes.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _meeting,
                  decoration: const InputDecoration(
                    hintText: 'Ex. Devant Kiosque Agil, Av. Hédi Nouira',
                    prefixIcon: Icon(Icons.lock_outline, size: 18),
                  ),
                ),
              ],
            ),
          ),
          if (_originPt != null || _destPt != null) ...[
            const SizedBox(height: 14),
            TripRouteMap(
              origin: _originPt,
              destination: _destPt,
              exactHidden: false,
              height: 165,
            ),
          ],
        ],
      );

  Widget _buildScheduleStep() {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quand pars-tu ?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choisis la date et l\'heure de départ ou utilise un créneau fréquent.',
          style: TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.wb_sunny_outlined, size: 16, color: AppColors.orange),
              label: const Text('Demain · 07:30'),
              onPressed: () => setState(() {
                _date = tomorrow;
                _time = const TimeOfDay(hour: 7, minute: 30);
              }),
            ),
            ActionChip(
              avatar: const Icon(Icons.schedule, size: 16, color: AppColors.petrol),
              label: const Text('Demain · 08:15'),
              onPressed: () => setState(() {
                _date = tomorrow;
                _time = const TimeOfDay(hour: 8, minute: 15);
              }),
            ),
            ActionChip(
              avatar: const Icon(Icons.nights_stay_outlined, size: 16, color: AppColors.petrol),
              label: const Text('Demain · 17:15'),
              onPressed: () => setState(() {
                _date = tomorrow;
                _time = const TimeOfDay(hour: 17, minute: 15);
              }),
            ),
          ],
        ),
        const SizedBox(height: 16),
        PressableScale(
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 90)),
            );
            if (d != null) setState(() => _date = d);
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.petrol.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.calendar_today_rounded, color: AppColors.petrol, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Date du départ', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      const SizedBox(height: 2),
                      Text(
                        DateFormat('EEEE d MMMM yyyy', 'fr').format(_date),
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.edit_calendar_outlined, color: AppColors.petrol),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        PressableScale(
          onTap: () async {
            final t = await showTimePicker(context: context, initialTime: _time);
            if (t != null) setState(() => _time = t);
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.access_time_filled_rounded, color: AppColors.orange, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Heure de départ', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      const SizedBox(height: 2),
                      Text(
                        _time.format(context),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPricingStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Places proposées', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var s = 1; s <= 5; s++) ...[
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _seats = s);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _seats == s ? AppColors.petrol : AppColors.fieldBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _seats == s ? AppColors.petrol : AppColors.border,
                              ),
                            ),
                            child: Text(
                              '$s',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: _seats == s ? Colors.white : AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (s < 5) const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Participation par place (DT)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Saisis librement le tarif souhaité ou choisis un montant rapide.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.fieldBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: IconButton(
                        tooltip: '-0.5 DT',
                        onPressed: _price >= 0.5
                            ? () {
                                HapticFeedback.selectionClick();
                                _setPrice(_price - 0.5);
                              }
                            : null,
                        icon: const Icon(Icons.remove_rounded, color: AppColors.petrol),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.orange,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Ex. 25',
                          suffixText: 'DT',
                          suffixStyle: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.petrol,
                          ),
                        ),
                        onChanged: (v) {
                          final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
                          if (parsed != null) {
                            _setPrice(parsed, syncText: false);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 48,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.fieldBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: IconButton(
                        tooltip: '+0.5 DT',
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          _setPrice(_price + 0.5);
                        },
                        icon: const Icon(Icons.add_rounded, color: AppColors.petrol),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in [0.0, 2.0, 3.0, 5.0, 10.0, 20.0, 35.0])
                      ChoiceChip(
                        label: Text(
                          p == 0 ? 'Gratuit' : '${p % 1 == 0 ? p.toInt() : p.toStringAsFixed(1)} DT',
                        ),
                        selected: (_price - p).abs() < 0.05,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          _setPrice(p);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Récapitulatif style billet
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.heroGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'RÉCAPITULATIF DU TRAJET',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${_origin.text.trim()} → ${_dest.text.trim()}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${DateFormat('EEE d MMM', 'fr').format(_date)} à ${_time.format(context)} · $_seats place(s) · ${_price.toStringAsFixed(1)} DT / place',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      );
}
