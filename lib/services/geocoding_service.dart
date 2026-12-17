import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Converts coordinates to a city name using Nominatim. Results are cached
/// per nearby location to avoid repeating reverse-geocoding requests on every
/// app launch.
class GeocodingService {
  static const _endpoint = 'https://nominatim.openstreetmap.org/reverse';
  static const _cacheTtl = Duration(days: 30);
  static final Map<String, Future<String?>> _inFlight = {};

  static Future<String?> cityFor({
    required double latitude,
    required double longitude,
  }) {
    final key =
        '${latitude.toStringAsFixed(3)}_${longitude.toStringAsFixed(3)}';
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final request = _resolveCity(
      latitude: latitude,
      longitude: longitude,
      cacheKey: 'aqim_geocoding_$key',
    );
    _inFlight[key] = request;
    return request.whenComplete(() => _inFlight.remove(key));
  }

  static Future<String?> _resolveCity({
    required double latitude,
    required double longitude,
    required String cacheKey,
  }) async {
    String? fallbackCity;
    try {
      final preferences = await SharedPreferences.getInstance();
      final cachedCity = preferences.getString('${cacheKey}_city');
      fallbackCity = cachedCity;
      final cachedAt = preferences.getInt('${cacheKey}_at');
      final now = DateTime.now().millisecondsSinceEpoch;
      if (cachedCity != null &&
          cachedCity.isNotEmpty &&
          cachedAt != null &&
          now - cachedAt < _cacheTtl.inMilliseconds) {
        return cachedCity;
      }

      final uri = Uri.parse(
        '$_endpoint?format=jsonv2&lat=$latitude&lon=$longitude&accept-language=ar',
      );
      final response = await http.get(
        uri,
        // Nominatim requires an application-identifying User-Agent.
        headers: {'User-Agent': 'AqimApp/1.0 (aqim prayer habit app)'},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return cachedCity;
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final address = json['address'] as Map<String, dynamic>?;
      if (address == null) return cachedCity;

      final value = address['city'] ??
          address['town'] ??
          address['village'] ??
          address['municipality'] ??
          address['county'] ??
          address['state'];
      final city = (value as String?)?.trim();
      if (city == null || city.isEmpty) return cachedCity;

      await preferences.setString('${cacheKey}_city', city);
      await preferences.setInt(
        '${cacheKey}_at',
        DateTime.now().millisecondsSinceEpoch,
      );
      return city;
    } catch (_) {
      return fallbackCity;
    }
  }
}
