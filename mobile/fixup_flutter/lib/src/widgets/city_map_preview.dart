import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class CityMapPreview extends StatefulWidget {
  const CityMapPreview({
    super.key,
    required this.city,
  });

  final String city;

  @override
  State<CityMapPreview> createState() => _CityMapPreviewState();
}

class _CityMapPreviewState extends State<CityMapPreview> {
  bool _googleFailed = false;
  bool _fallbackFailed = false;

  static const Map<String, String> _cityCoords = {
    "Islamabad": "33.6844,73.0479",
    "Rawalpindi": "33.5651,73.0169",
    "Lahore": "31.5204,74.3587",
    "Karachi": "24.8607,67.0011",
    "Peshawar": "34.0151,71.5249",
    "Faisalabad": "31.4504,73.1350",
  };

  String _googleUrl(String coords, String key) {
    return "https://maps.googleapis.com/maps/api/staticmap?center=$coords&zoom=11&size=1200x420&maptype=roadmap&markers=color:red%7C$coords&key=$key";
  }

  String _fallbackUrl(String coords) {
    return "https://staticmap.openstreetmap.de/staticmap.php?center=$coords&zoom=11&size=1200x420&markers=$coords,red-pushpin";
  }

  @override
  Widget build(BuildContext context) {
    final key = dotenv.env["GOOGLE_MAPS_API_KEY"] ?? "";
    final city = widget.city;
    final coords = _cityCoords[city] ?? _cityCoords["Islamabad"]!;
    final useFallback = key.isEmpty || _googleFailed;
    final url = useFallback ? _fallbackUrl(coords) : _googleUrl(coords, key);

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
              errorBuilder: (context, error, stackTrace) {
                if (!_googleFailed && key.isNotEmpty) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _googleFailed = true);
                  });
                } else {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _fallbackFailed = true);
                  });
                }

                return Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Center(
                    child: Text(
                      _fallbackFailed
                          ? "Map unavailable for $city"
                          : "Loading fallback map...",
                    ),
                  ),
                );
              },
              loadingBuilder: (_, child, progress) {
                if (progress == null) return child;
                return Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Center(child: CircularProgressIndicator()),
                );
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              city,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          if (useFallback)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  "Fallback map",
                  style: TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

