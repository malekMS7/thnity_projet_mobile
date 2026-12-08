import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api.dart';
import '../core/locations.dart';
import '../core/theme.dart';
import '../widgets/trip_map.dart';
import 'my_trips_screen.dart';
import 'public_profile_screen.dart';
import 'review_screen.dart';
import 'verify_email_screen.dart';

class TripDetailScreen extends StatefulWidget {
  final String tripId;
  const TripDetailScreen({super.key, required this.tripId});
  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  late Future<Map> _future;
  bool _sending = false;
  int _wantedSeats = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = Api.get('/trips/${widget.tripId}').then((v) => v as Map);
  }

  Future<void> _request() async {
    setState(() => _sending = true);
    try {
      await Api.post('/bookings', {'tripId': widget.tripId, 'seats': _wantedSeats});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demande envoyée. Suis-la dans « Mes trajets ».')),
      );
      setState(_load);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'NOT_VERIFIED') {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const VerifyEmailScreen()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _driverAction(String action) async {
    setState(() => _sending = true);
    try {
      await Api.patch('/trips/${widget.tripId}/$action');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(action == 'complete' ? 'Trajet marqué comme terminé ✔' : 'Trajet annulé')),
      );
      setState(_load);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Détail du trajet')),
        body: FutureBuilder<Map>(
          future: _future,
          builder: (c, s) {
            if (!s.hasData) {
              return s.hasError
                  ? Center(child: Text('${s.error}'))
                  : const Center(child: CircularProgressIndicator());
            }
            final t = s.data!;
            final dt = DateTime.parse(t['departure_time']).toLocal();
            final v = t['vehicle'] as Map?;
            final status = t['my_booking_status'] as String?;
            final isDriver = t['is_driver'] == true;
            final seatsLeft = (t['seats_left'] as int?) ?? 0;
            if (_wantedSeats > seatsLeft && seatsLeft > 0) _wantedSeats = seatsLeft;

            final originPt = t['origin_lat'] != null && t['origin_lng'] != null
                ? LatLng((t['origin_lat'] as num).toDouble(), (t['origin_lng'] as num).toDouble())
                : matchKnownPlace(t['origin_label'] ?? '');
            final destPt = t['dest_lat'] != null && t['dest_lng'] != null
                ? LatLng((t['dest_lat'] as num).toDouble(), (t['dest_lng'] as num).toDouble())
                : matchKnownPlace(t['destination_label'] ?? '');

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              DateFormat('EEEE d MMMM', 'fr').format(dt),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                            ),
                          ),
                          StatusChip(t['status']),
                        ],
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PublicProfileScreen(
                              userId: t['driver_id'],
                              isSelf: isDriver,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: AppColors.petrol,
                                child: Text(
                                  t['driver_name'][0],
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${t['driver_name']}${t['driver_verified'] == true ? ' ✔' : ''}',
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      '${t['study_year'] != null ? '${t['study_year']}e année · ' : ''}${t['institution']}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    Row(
                                      children: [
                                        const Icon(Icons.star, size: 14, color: AppColors.orange),
                                        Text(' ${t['rating']} (${t['reviews_count'] ?? 0} avis)'),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ),
                      if (v != null) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Chip(
                            avatar: const Icon(Icons.directions_car, size: 16),
                            label: Text('${v['model']} · ${v['color'] ?? ''} · ${v['seats']} places'),
                          ),
                        ),
                      ],
                      const Divider(height: 28),
                      _stop(
                        Icons.radio_button_unchecked,
                        '${DateFormat('HH:mm').format(dt)} · ${t['origin_label']}',
                        t['exact_address_hidden'] == true ? 'Zone approximative' : 'Départ confirmé',
                      ),
                      _stop(Icons.location_on, t['destination_label'], ''),
                      if (originPt != null || destPt != null) ...[
                        const SizedBox(height: 10),
                        TripRouteMap(
                          origin: originPt,
                          destination: destPt,
                          exactHidden: t['exact_address_hidden'] == true,
                          height: 190,
                        ),
                      ],
                      const SizedBox(height: 12),
                      // Vie privée : cadenas tant que la demande n'est pas acceptée
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.cream,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              t['exact_address_hidden'] ? Icons.lock : Icons.place,
                              color: AppColors.petrol,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                t['exact_address_hidden']
                                    ? 'Adresse exacte masquée. Le point de rencontre s\'affiche dès que le conducteur accepte ta demande.'
                                    : 'Point de rencontre : ${t['exact_meeting_point'] ?? t['origin_label']}',
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (t['driver_phone'] != null && !isDriver) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => launchUrl(Uri.parse('tel:${t['driver_phone']}')),
                          icon: const Icon(Icons.phone_outlined),
                          label: Text('Contacter : ${t['driver_phone']}'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        '${t['price_per_seat']} DT par place · ${t['seats_left']}/${t['seats_total']} places libres',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (!isDriver)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => showReportDialog(
                              context,
                              targetId: t['driver_id'],
                              targetName: t['driver_name'],
                              tripId: widget.tripId,
                            ),
                            icon: const Icon(Icons.flag_outlined, size: 16, color: AppColors.red),
                            label: const Text('Signaler', style: TextStyle(color: AppColors.red, fontSize: 12)),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: _buildBottomAction(t, dt, isDriver, status, seatsLeft),
                ),
              ],
            );
          },
        ),
      );

  Widget _buildBottomAction(Map t, DateTime dt, bool isDriver, String? status, int seatsLeft) {
    if (isDriver) {
      final active = ['open', 'full'].contains(t['status']);
      final canComplete = active && DateTime.now().isAfter(dt);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ElevatedButton.icon(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => RequestsScreen(tripId: widget.tripId)),
              );
              setState(_load);
            },
            icon: const Icon(Icons.people_outline),
            label: const Text('Voir les demandes reçues'),
          ),
          if (active) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (canComplete)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _sending ? null : () => _driverAction('complete'),
                      icon: const Icon(Icons.check_circle_outline, color: AppColors.green),
                      label: const Text('Terminer', style: TextStyle(color: AppColors.green)),
                    ),
                  ),
                if (canComplete) const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _sending ? null : () => _driverAction('cancel'),
                    icon: const Icon(Icons.cancel_outlined, color: AppColors.red),
                    label: const Text('Annuler le trajet', style: TextStyle(color: AppColors.red)),
                  ),
                ),
              ],
            ),
          ],
        ],
      );
    }

    if (status == 'done' && t['my_booking_id'] != null) {
      return ElevatedButton.icon(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ReviewScreen(
                bookingId: t['my_booking_id'],
                targetName: t['driver_name'],
              ),
            ),
          );
          setState(_load);
        },
        icon: const Icon(Icons.star_outline),
        label: const Text('Évaluer le conducteur'),
      );
    }

    if (status != null && status != 'cancelled') {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('Ta demande : '),
          StatusChip(status),
        ],
      );
    }

    if (t['status'] != 'open' || seatsLeft <= 0) {
      return const Text('Ce trajet n\'accepte plus de demandes.');
    }

    return Row(
      children: [
        if (seatsLeft > 1) ...[
          DropdownButton<int>(
            value: _wantedSeats,
            items: [
              for (var i = 1; i <= seatsLeft && i <= 4; i++)
                DropdownMenuItem(value: i, child: Text('$i pl.')),
            ],
            onChanged: (v) => setState(() => _wantedSeats = v ?? 1),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: ElevatedButton(
            onPressed: _sending ? null : _request,
            child: const Text('Demander une place'),
          ),
        ),
      ],
    );
  }

  Widget _stop(IconData i, String title, String sub) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(i, color: AppColors.petrol),
        title: Text(title),
        subtitle: sub.isEmpty ? null : Text(sub),
      );
}
