import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class PlacePreset {
  final String label;
  final LatLng point;
  PlacePreset(this.label, double lat, double lng) : point = LatLng(lat, lng);
}

/// Repères fréquents du Grand Tunis pour pré-remplir les coordonnées GPS sans saisie manuelle.
final kTunisPlaces = <PlacePreset>[
  PlacePreset("SUP'COM, El Ghazala", 36.8919, 10.1859),
  PlacePreset('Ennasr 2, Ariana', 36.8601, 10.1652),
  PlacePreset('Ariana Centre', 36.8625, 10.1956),
  PlacePreset('El Menzah 6', 36.8485, 10.1678),
  PlacePreset('La Marsa', 36.8782, 10.3247),
  PlacePreset('Tunis Centre', 36.8008, 10.1800),
  PlacePreset('Les Berges du Lac 1', 36.8350, 10.2360),
  PlacePreset('Le Bardo', 36.8092, 10.1406),
  PlacePreset('La Manouba', 36.8101, 10.0956),
  PlacePreset('Ben Arous', 36.7531, 10.2189),
  PlacePreset('Carthage', 36.8588, 10.3307),
  PlacePreset('Raoued', 36.9412, 10.1895),
];

final kSupcomPoint = LatLng(36.8919, 10.1859);

/// Cherche des coordonnées connues à partir d'un libellé libre (ex. "Ennasr" -> Ennasr 2).
LatLng? matchKnownPlace(String text) {
  final q = text.trim().toLowerCase();
  if (q.isEmpty) return null;
  for (final p in kTunisPlaces) {
    final l = p.label.toLowerCase();
    if (l.contains(q) || q.contains(l.split(',').first.trim())) {
      return p.point;
    }
  }
  return null;
}

/// Demande la position GPS uniquement au moment où l'utilisateur en a besoin (économie batterie & vie privée).
Future<LatLng?> getCurrentGpsPoint() async {
  try {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return null;
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 8),
      ),
    );
    return LatLng(pos.latitude, pos.longitude);
  } catch (_) {
    return null;
  }
}
