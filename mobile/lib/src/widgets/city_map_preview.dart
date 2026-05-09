import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class CityMapPreview extends StatelessWidget {
  const CityMapPreview({
    super.key,
    required this.city,
    this.exactLat,
    this.exactLng,
    this.handymanLat,
    this.handymanLng,
  });

  final String city;
  final double? exactLat;
  final double? exactLng;
  final double? handymanLat;
  final double? handymanLng;

  static const Map<String, List<double>> _cityCoords = {
    "Islamabad":  [33.6844, 73.0479],
    "Rawalpindi": [33.5651, 73.0169],
    "Lahore":     [31.5204, 74.3587],
    "Karachi":    [24.8607, 67.0011],
    "Peshawar":   [34.0151, 71.5249],
    "Faisalabad": [31.4504, 73.1350],
  };

  bool get _hasBothPins =>
      exactLat != null && exactLng != null &&
      handymanLat != null && handymanLng != null;

  static double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLon = (lon2 - lon1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) * cos(lat2 * pi / 180) *
            sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  String _buildUrl(String token) {
    // Two-pin mode: client (red) + handyman (blue), auto viewport.
    if (_hasBothPins) {
      final cLng = exactLng!;
      final cLat = exactLat!;
      final hLng = handymanLng!;
      final hLat = handymanLat!;
      return "https://api.mapbox.com/styles/v1/mapbox/streets-v12/static/"
          "pin-s-l+E31B1B($cLng,$cLat),"
          "pin-s-m+2563EB($hLng,$hLat)"
          "/auto/1200x420@2x"
          "?access_token=$token&padding=60";
    }

    // Single exact-pin mode.
    if (exactLat != null && exactLng != null) {
      final lat = exactLat!;
      final lng = exactLng!;
      return "https://api.mapbox.com/styles/v1/mapbox/streets-v12/static/"
          "pin-s-l+E31B1B($lng,$lat)/$lng,$lat,15,0/1200x420@2x"
          "?access_token=$token";
    }

    // City fallback.
    final coords = _cityCoords[city] ?? _cityCoords["Islamabad"]!;
    final lat = coords[0];
    final lng = coords[1];
    return "https://api.mapbox.com/styles/v1/mapbox/streets-v12/static/"
        "$lng,$lat,11,0/1200x420@2x"
        "?access_token=$token";
  }

  @override
  Widget build(BuildContext context) {
    final token = dotenv.env["MAPBOX_ACCESS_TOKEN"] ?? "";
    final url = _buildUrl(token);

    String label;
    if (_hasBothPins) {
      label = "Client location";
    } else if (exactLat != null) {
      label = "Exact location";
    } else {
      label = city;
    }

    // Compute distance string when both pins present.
    String? distanceLabel;
    if (_hasBothPins) {
      final km = _distanceKm(handymanLat!, handymanLng!, exactLat!, exactLng!);
      distanceLabel = km < 1.0
          ? "${(km * 1000).round()} m away"
          : "${km.toStringAsFixed(1)} km away";
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.bottomLeft,
        children: [
          AspectRatio(
            aspectRatio: 2.4,
            child: Image.network(
              url,
              fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) {
                if (progress == null) return child;
                return Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Center(child: CircularProgressIndicator()),
                );
              },
              errorBuilder: (ctx, err, stack) => Container(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Center(child: Text("Map unavailable for $city")),
              ),
            ),
          ),
          // Bottom-left: location label
          Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
          // Top-right: GPS badge OR distance badge
          if (_hasBothPins && distanceLabel != null)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.near_me_rounded, size: 11, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(distanceLabel, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            )
          else if (exactLat != null && !_hasBothPins)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.gps_fixed_rounded, size: 11, color: Colors.white),
                    SizedBox(width: 4),
                    Text("GPS", style: TextStyle(color: Colors.white, fontSize: 11)),
                  ],
                ),
              ),
            ),
          // Legend when two pins shown
          if (_hasBothPins)
            Positioned(
              bottom: 10,
              right: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PinLegend(color: const Color(0xFFE31B1B), label: "Client"),
                  const SizedBox(height: 4),
                  _PinLegend(color: const Color(0xFF2563EB), label: "You"),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PinLegend extends StatelessWidget {
  const _PinLegend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
