import 'package:flutter/material.dart';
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
              icon: const Icon(Icons.my_location),
            ),
          ],
        ),
        body: Column(
          children: [
            if (_usingFallback)
              Container(
                width: double.infinity,
                color: AppColors.cream,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: const Text(
                  'GPS inactif : position centrée sur SUP\'COM. Touche la carte pour déplacer la recherche.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Text('Rayon :', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(width: 8),
                  for (final r in [2.0, 5.0, 15.0])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('${r.toInt()} km'),
                        selected: _radiusKm == r,
                        onSelected: (_) {
                          setState(() => _radiusKm = r);
                          _loadTrips();
                        },
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 230,
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: _center,
                  initialZoom: 12.2,
                  onTap: (_, pt) {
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
                        color: AppColors.petrol.withValues(alpha: 0.10),
                        borderColor: AppColors.petrol,
                        borderStrokeWidth: 1.5,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _center,
                        width: 34,
                        height: 34,
                        child: const Icon(Icons.person_pin_circle, size: 34, color: AppColors.petrol),
                      ),
                      for (final t in _trips)
                        if (t['origin_lat'] != null && t['origin_lng'] != null)
                          Marker(
                            point: LatLng(
                              (t['origin_lat'] as num).toDouble(),
                              (t['origin_lng'] as num).toDouble(),
                            ),
                            width: 38,
                            height: 38,
                            child: GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: t['id'])),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.orange,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                                child: const Icon(Icons.directions_car, color: Colors.white, size: 18),
                              ),
                            ),
                          ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text(_error!))
                      : _trips.isEmpty
                          ? const Center(child: Text('Aucun départ trouvé dans ce rayon.'))
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _trips.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final t = _trips[i] as Map;
                                final dt = DateTime.parse(t['departure_time']).toLocal();
                                return Card(
                                  color: AppColors.cream,
                                  elevation: 0,
                                  child: ListTile(
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: t['id'])),
                                    ),
                                    title: Text(
                                      '${t['origin_label']} → ${t['destination_label']}',
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    subtitle: Text(
                                      '${DateFormat('EEE d MMM · HH:mm', 'fr').format(dt)} · à ~${t['distance_km']} km\n${t['driver_name']} · ★ ${t['rating']}',
                                    ),
                                    isThreeLine: true,
                                    trailing: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${t['price_per_seat']} DT',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.orange,
                                            fontSize: 16,
                                          ),
                                        ),
                                        Text('${t['seats_left']} pl.', style: const TextStyle(fontSize: 11)),
                                      ],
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
