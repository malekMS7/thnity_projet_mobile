import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    HapticFeedback.mediumImpact();
    setState(() => _sending = true);
    try {
      await Api.post('/bookings', {'tripId': widget.tripId, 'seats': _wantedSeats});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demande envoyée ✔ Suis-la dans « Mes trajets ».')),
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
    HapticFeedback.mediumImpact();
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
                  ? EmptyStateView(
                      icon: Icons.error_outline,
                      title: 'Trajet indisponible',
                      subtitle: '${s.error}',
                    )
                  : const Center(child: CircularProgressIndicator());
            }
            final t = s.data!;
            final dt = DateTime.parse(t['departure_time']).toLocal();
            final v = t['vehicle'] as Map?;
            final status = t['my_booking_status'] as String?;
            final isDriver = t['is_driver'] == true;
            final seatsLeft = (t['seats_left'] as int?) ?? 0;
            final hidden = t['exact_address_hidden'] == true;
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
                  child: RefreshIndicator(
                    color: AppColors.petrol,
                    onRefresh: () async => setState(_load),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      children: [
                        // --- Carte En-tête Date / Tarif / Statut ---
                        FadeSlideIn(
                          index: 0,
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: AppColors.heroGradient,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: AppColors.cardShadow,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        DateFormat('EEEE d MMMM', 'fr').format(dt),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '${t['seats_left']}/${t['seats_total']} pl. libres',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      DateFormat('HH:mm').format(dt),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 30,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.6,
                                      ),
                                    ),
                                    const Spacer(),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${t['price_per_seat']} DT',
                                          style: const TextStyle(
                                            color: AppColors.orangeLight,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const Text(
                                          'par place',
                                          style: TextStyle(color: Colors.white70, fontSize: 11.5),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // --- Carte Itinéraire + Carte OpenStreetMap + Confidentialité ---
                        FadeSlideIn(
                          index: 1,
                          child: Container(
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
                                    const Text(
                                      'Itinéraire',
                                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                    ),
                                    const Spacer(),
                                    StatusChip(t['status']),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Column(
                                      children: [
                                        Container(
                                          width: 14,
                                          height: 14,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(color: AppColors.petrol, width: 3),
                                          ),
                                        ),
                                        Container(
                                          width: 2,
                                          height: 38,
                                          margin: const EdgeInsets.symmetric(vertical: 4),
                                          color: AppColors.border,
                                        ),
                                        const Icon(Icons.location_on, color: AppColors.orange, size: 18),
                                      ],
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${t['origin_label']}',
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                                          ),
                                          Text(
                                            hidden ? 'Zone approximative (~1 km)' : 'Point de départ confirmé',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: hidden ? AppColors.muted : AppColors.green,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 18),
                                          Text(
                                            '${t['destination_label']}',
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                                          ),
                                          const Text(
                                            'Destination',
                                            style: TextStyle(fontSize: 12, color: AppColors.muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (originPt != null || destPt != null) ...[
                                  const SizedBox(height: 14),
                                  TripRouteMap(
                                    origin: originPt,
                                    destination: destPt,
                                    exactHidden: hidden,
                                    height: 185,
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(13),
                                  decoration: BoxDecoration(
                                    color: hidden
                                        ? AppColors.petrol.withValues(alpha: 0.06)
                                        : AppColors.green.withValues(alpha: 0.09),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: hidden
                                          ? AppColors.petrol.withValues(alpha: 0.18)
                                          : AppColors.green.withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        hidden ? Icons.lock_outline_rounded : Icons.place_rounded,
                                        color: hidden ? AppColors.petrol : AppColors.green,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          hidden
                                              ? 'Adresse exacte protégée : le point de rencontre précis s\'affiche dès que le conducteur accepte ta demande.'
                                              : 'Point de rencontre : ${t['exact_meeting_point'] ?? t['origin_label']}',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            height: 1.35,
                                            fontWeight: hidden ? FontWeight.w500 : FontWeight.w700,
                                            color: hidden ? AppColors.ink : AppColors.green,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // --- Carte Conducteur & Véhicule ---
                        FadeSlideIn(
                          index: 2,
                          child: PressableScale(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PublicProfileScreen(
                                  userId: t['driver_id'],
                                  isSelf: isDriver,
                                ),
                              ),
                            ),
                            child: Container(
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
                                      CircleAvatar(
                                        radius: 24,
                                        backgroundColor: AppColors.petrol,
                                        child: Text(
                                          t['driver_name'][0],
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 18,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    '${t['driver_name']}',
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.w700,
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                ),
                                                if (t['driver_verified'] == true) ...[
                                                  const SizedBox(width: 5),
                                                  const Icon(Icons.verified_rounded, size: 17, color: AppColors.green),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${t['study_year'] != null ? '${t['study_year']}e année · ' : ''}${t['institution']}',
                                              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                const Icon(Icons.star_rounded, size: 15, color: AppColors.orange),
                                                Text(
                                                  ' ${t['rating']} (${t['reviews_count'] ?? 0} avis)',
                                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                                    ],
                                  ),
                                  if (v != null) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: AppColors.fieldBg,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.directions_car_outlined, size: 16, color: AppColors.petrol),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              '${v['model']}${v['color'] != null ? ' · ${v['color']}' : ''} · ${v['seats']} places',
                                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (t['driver_phone'] != null && !isDriver) ...[
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.green,
                                        side: BorderSide(color: AppColors.green.withValues(alpha: 0.4)),
                                      ),
                                      onPressed: () => launchUrl(Uri.parse('tel:${t['driver_phone']}')),
                                      icon: const Icon(Icons.phone_outlined, size: 18),
                                      label: Text('Appeler ${t['driver_phone']}'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),

                        if (!isDriver) ...[
                          const SizedBox(height: 10),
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
                              label: const Text(
                                'Signaler ce conducteur',
                                style: TextStyle(color: AppColors.red, fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // --- Barre d'action inférieure ancrée ---
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: const Border(top: BorderSide(color: AppColors.border)),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.petrol.withValues(alpha: 0.06),
                        blurRadius: 16,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: _buildBottomAction(t, dt, isDriver, status, seatsLeft),
                  ),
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
            icon: const Icon(Icons.people_outline_rounded),
            label: const Text('Gérer les demandes reçues'),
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
        icon: const Icon(Icons.star_outline_rounded),
        label: const Text('Évaluer le conducteur'),
      );
    }

    if (status != null && status != 'cancelled') {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.fieldBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Statut de ta réservation : ', style: TextStyle(fontWeight: FontWeight.w600)),
            StatusChip(status),
          ],
        ),
      );
    }

    if (t['status'] != 'open' || seatsLeft <= 0) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Ce trajet est complet ou clôturé.',
            style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    final unitPrice = double.tryParse('${t['price_per_seat']}') ?? 0;
    final total = (unitPrice * _wantedSeats).toStringAsFixed(1);

    return Row(
      children: [
        if (seatsLeft > 1) ...[
          Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: AppColors.fieldBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: _wantedSeats > 1 ? () => setState(() => _wantedSeats--) : null,
                  icon: const Icon(Icons.remove_rounded, size: 18),
                ),
                Text('$_wantedSeats pl.', style: const TextStyle(fontWeight: FontWeight.w700)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: _wantedSeats < seatsLeft && _wantedSeats < 4
                      ? () => setState(() => _wantedSeats++)
                      : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: ElevatedButton(
            onPressed: _sending ? null : _request,
            child: _sending
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text('Réserver · $total DT'),
          ),
        ),
      ],
    );
  }
}
