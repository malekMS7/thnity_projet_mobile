import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/locations.dart';
import '../core/theme.dart';

/// Carte OpenStreetMap illustrant le trajet ("la route partagée" : départ bleu -> arrivée orange).
/// Tant que la réservation n'est pas acceptée, le départ est représenté par une zone approximative.
class TripRouteMap extends StatelessWidget {
  final LatLng? origin;
  final LatLng? destination;
  final bool exactHidden;
  final double height;

  const TripRouteMap({
    super.key,
    required this.origin,
    required this.destination,
    this.exactHidden = true,
    this.height = 200,
  });

  @override
  Widget build(BuildContext context) {
    final o = origin;
    final d = destination;
    if (o == null && d == null) return const SizedBox.shrink();
    final center = o != null && d != null
        ? LatLng((o.latitude + d.latitude) / 2, (o.longitude + d.longitude) / 2)
        : (o ?? d!);

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: height,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom: o != null && d != null ? 11.8 : 13.5,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'tn.supcom.thniyti',
            ),
            if (o != null && exactHidden)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: o,
                    radius: 750,
                    useRadiusInMeter: true,
                    color: AppColors.petrol.withValues(alpha: 0.18),
                    borderColor: AppColors.petrol,
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
            if (o != null && d != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [o, d],
                    strokeWidth: 4,
                    color: AppColors.petrol,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                if (o != null)
                  Marker(
                    point: o,
                    width: 38,
                    height: 38,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.petrol,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: Icon(
                        exactHidden ? Icons.lock : Icons.trip_origin,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                if (d != null)
                  Marker(
                    point: d,
                    width: 40,
                    height: 40,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: const Icon(Icons.flag, color: Colors.white, size: 18),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Écran de sélection d'un point sur OpenStreetMap (avec bouton GPS).
class LocationPickerScreen extends StatefulWidget {
  final String title;
  final LatLng? initial;
  const LocationPickerScreen({super.key, required this.title, this.initial});

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final _controller = MapController();
  late LatLng _selected;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial ?? kSupcomPoint;
  }

  Future<void> _useMyGps() async {
    setState(() => _locating = true);
    final pt = await getCurrentGpsPoint();
    if (!mounted) return;
    setState(() => _locating = false);
    if (pt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Position GPS indisponible : touche la carte pour choisir un point.')),
      );
      return;
    }
    setState(() => _selected = pt);
    _controller.move(pt, 15);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            IconButton(
              tooltip: 'Ma position GPS',
              onPressed: _locating ? null : _useMyGps,
              icon: _locating
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location),
            ),
          ],
        ),
        body: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: _selected,
                initialZoom: 13,
                onTap: (_, pt) => setState(() => _selected = pt),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'tn.supcom.thniyti',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _selected,
                      width: 44,
                      height: 44,
                      child: const Icon(Icons.location_pin, size: 44, color: AppColors.orange),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 20,
              child: Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Position : ${_selected.latitude.toStringAsFixed(4)}, ${_selected.longitude.toStringAsFixed(4)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: () => Navigator.pop(context, _selected),
                        icon: const Icon(Icons.check),
                        label: const Text('Confirmer ce point'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
