import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../core/api.dart';
import '../core/locations.dart';
import '../core/theme.dart';
import 'trip_detail_screen.dart';

class NearbyTripsScreen extends StatefulWidget {
  const NearbyTripsScreen({super.key});
  @override
  State<NearbyTripsScreen> createState() => _NearbyTripsScreenState();
}

class _NearbyTripsScreenState extends State<NearbyTripsScreen> {
  final _map = MapController();
  LatLng _center = kSupcomPoint;
  double _radiusKm = 5;
  bool _loading = true, _usingFallback = false;
  List<dynamic> _trips = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _locateAndLoad();
  }

  Future<void> _locateAndLoad() async {
    HapticFeedback.selectionClick();
    setState(() {
      _loading = true;
      _error = null;
    });
    final gps = await getCurrentGpsPoint();
    if (!mounted) return;
    if (gps != null) {
      _center = gps;
      _usingFallback = false;
    } else {
      _usingFallback = true;
    }
    await _loadTrips();
  }

  Future<void> _loadTrips() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await Api.get('/trips/nearby', query: {
        'lat': _center.latitude.toStringAsFixed(5),
        'lng': _center.longitude.toStringAsFixed(5),
        'radiusKm': _radiusKm.toStringAsFixed(1),
      }) as List;
      if (mounted) setState(() => _trips = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Trajets près de moi'),
          actions: [
            IconButton(
              tooltip: 'Actualiser ma position GPS',
              onPressed: _locateAndLoad,
              icon: const Icon(Icons.my_location_rounded),
            ),
          ],
        ),
        body: Column(
          children: [
            if (_usingFallback)
              Container(
                width: double.infinity,
                color: AppColors.petrol.withValues(alpha: 0.08),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: AppColors.petrol),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'GPS inactif : centré sur SUP\'COM. Touche la carte pour déplacer le rayon.',
                        style: TextStyle(fontSize: 12, color: AppColors.petrol, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const Text('Rayon :', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(width: 10),
                    for (final r in [2.0, 5.0, 15.0])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${r.toInt()} km'),
                          selected: _radiusKm == r,
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            setState(() => _radiusKm = r);
                            _loadTrips();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 230,
                  child: FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: 12.2,
                      onTap: (_, pt) {
                        HapticFeedback.selectionClick();
                        setState(() => _center = pt);
                        _loadTrips();
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'tn.supcom.thniyti',
                      ),
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _center,
                            radius: _radiusKm * 1000,
                            useRadiusInMeter: true,
                            color: AppColors.petrol.withValues(alpha: 0.11),
                            borderColor: AppColors.petrol,
                            borderStrokeWidth: 1.8,
                          ),
                        ],
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _center,
                            width: 36,
                            height: 36,
                            child: const Icon(Icons.person_pin_circle, size: 36, color: AppColors.petrol),
                          ),
                          for (final t in _trips)
                            if (t['origin_lat'] != null && t['origin_lng'] != null)
                              Marker(
                                point: LatLng(
                                  (t['origin_lat'] as num).toDouble(),
                                  (t['origin_lng'] as num).toDouble(),
                                ),
                                width: 40,
                                height: 40,
                                child: GestureDetector(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: t['id'])),
                                  ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: AppColors.orange,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2.5),
                                      boxShadow: AppColors.cardShadow,
                                    ),
                                    child: const Icon(Icons.directions_car_rounded, color: Colors.white, size: 19),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? EmptyStateView(
                          icon: Icons.cloud_off_outlined,
                          title: 'Erreur réseau',
                          subtitle: _error!,
                        )
                      : _trips.isEmpty
                          ? const EmptyStateView(
                              icon: Icons.map_outlined,
                              title: 'Aucun départ dans ce rayon',
                              subtitle: 'Élargis le rayon à 15 km ou touche un autre quartier sur la carte.',
                            )
                          : ListView.separated(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.all(16),
                              itemCount: _trips.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final t = _trips[i] as Map;
                                final dt = DateTime.parse(t['departure_time']).toLocal();
                                return FadeSlideIn(
                                  index: i,
                                  child: PressableScale(
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: t['id'])),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: AppColors.border),
                                        boxShadow: AppColors.cardShadow,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${t['origin_label']} → ${t['destination_label']}',
                                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  '${DateFormat('EEE d MMM · HH:mm', 'fr').format(dt)} · à ~${t['distance_km']} km',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.petrol,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${t['driver_name']} · ★ ${t['rating']}',
                                                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                '${t['price_per_seat']} DT',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.orange,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              Text(
                                                '${t['seats_left']} pl.',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: AppColors.green,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      );
}
