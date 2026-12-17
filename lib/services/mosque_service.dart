import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class MosqueInfo {
  final String name;
  final double latitude;
  final double longitude;
  final double distanceMeters;

  const MosqueInfo({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
  });

  String get distanceLabel {
    if (distanceMeters < 1000) return '${distanceMeters.round()} م';
    return '${(distanceMeters / 1000).toStringAsFixed(1)} كم';
  }
}

class MosqueService {
  static const String _endpoint = 'https://overpass-api.de/api/interpreter';
  static const Duration _cacheTtl = Duration(minutes: 30);
  static final Map<String, Future<List<MosqueInfo>?>> _inFlight = {};

  static Future<List<MosqueInfo>?> fetchNearby({
    required double latitude,
    required double longitude,
    double radiusMeters = 3000,
  }) {
    final key =
        '${latitude.toStringAsFixed(3)}_${longitude.toStringAsFixed(3)}_${radiusMeters.round()}';
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final request = _fetchNearby(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      cacheKey: 'aqim_mosques_$key',
    );
    _inFlight[key] = request;
    return request.whenComplete(() => _inFlight.remove(key));
  }

  static Future<List<MosqueInfo>?> _fetchNearby({
    required double latitude,
    required double longitude,
    required double radiusMeters,
    required String cacheKey,
  }) async {
    List<MosqueInfo>? cached;
    try {
      final preferences = await SharedPreferences.getInstance();
      final cachedJson = preferences.getString('${cacheKey}_data');
      final cachedAt = preferences.getInt('${cacheKey}_at');
      if (cachedJson != null) {
        cached = _decodeMosques(cachedJson, latitude, longitude);
      }
      if (cached != null &&
          cachedAt != null &&
          DateTime.now().millisecondsSinceEpoch - cachedAt <
              _cacheTtl.inMilliseconds) {
        return cached;
      }

      final query = '''
[out:json][timeout:25];
(
  node["amenity"="mosque"](around:$radiusMeters,$latitude,$longitude);
  way["amenity"="mosque"](around:$radiusMeters,$latitude,$longitude);
  relation["amenity"="mosque"](around:$radiusMeters,$latitude,$longitude);
  node["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$latitude,$longitude);
  way["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$latitude,$longitude);
  relation["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$latitude,$longitude);
);
out center;
''';

      final response = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'User-Agent': 'AqimApp/1.0 (Android prayer app)',
          'Accept': 'application/json',
        },
        body: {'data': query},
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        debugPrint('Overpass request failed: ${response.statusCode}');
        return cached;
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final elements = decoded['elements'] as List?;
      if (elements == null) return cached ?? const [];

      final seen = <String>{};
      final records = <Map<String, dynamic>>[];
      for (final element in elements) {
        if (element is! Map<String, dynamic>) continue;
        final type = element['type']?.toString() ?? '';
        final id = element['id']?.toString() ?? '';
        final identity = '$type:$id';
        if (identity != ':' && !seen.add(identity)) continue;

        final tags = element['tags'];
        if (tags is! Map<String, dynamic>) continue;
        final coordinates = element['lat'] != null && element['lon'] != null
            ? element
            : element['center'];
        if (coordinates is! Map<String, dynamic>) continue;
        final lat = coordinates['lat'];
        final lon = coordinates['lon'];
        if (lat is! num || lon is! num) continue;

        final name = tags['name:ar'] ??
            tags['name'] ??
            tags['official_name'] ??
            tags['short_name'] ??
            'مسجد';
        records.add({
          'name': name is String && name.trim().isNotEmpty
              ? name.trim()
              : 'مسجد',
          'lat': lat.toDouble(),
          'lon': lon.toDouble(),
        });
      }

      await preferences.setString('${cacheKey}_data', jsonEncode(records));
      await preferences.setInt(
        '${cacheKey}_at',
        DateTime.now().millisecondsSinceEpoch,
      );
      return _decodeMosques(jsonEncode(records), latitude, longitude);
    } catch (error) {
      debugPrint('Nearby mosque lookup failed: $error');
      return cached;
    }
  }

  static List<MosqueInfo>? _decodeMosques(
    String raw,
    double latitude,
    double longitude,
  ) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      final mosques = <MosqueInfo>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final lat = item['lat'];
        final lon = item['lon'];
        final name = item['name'];
        if (lat is! num || lon is! num || name is! String) continue;
        mosques.add(MosqueInfo(
          name: name,
          latitude: lat.toDouble(),
          longitude: lon.toDouble(),
          distanceMeters: Geolocator.distanceBetween(
            latitude,
            longitude,
            lat.toDouble(),
            lon.toDouble(),
          ),
        ));
      }
      mosques.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
      return mosques;
    } catch (_) {
      return null;
    }
  }
}
