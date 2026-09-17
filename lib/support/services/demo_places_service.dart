import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'referral_service.dart';

enum MapsMode { unavailable, demo, production }

/// Build configuration, not a secret vault. Never print this object or its key.
class ReferralMapsConfig {
  const ReferralMapsConfig({
    this.demoKey = const String.fromEnvironment('AUTISENSE_MAPS_DEMO_KEY'),
    this.requestedMode = const String.fromEnvironment(
      'AUTISENSE_MAPS_MODE',
      defaultValue: 'demo',
    ),
  });
  final String demoKey;
  final String requestedMode;
  MapsMode get mode => requestedMode == 'production'
      ? MapsMode.production
      : requestedMode == 'demo' && demoKey.trim().isNotEmpty
      ? MapsMode.demo
      : MapsMode.unavailable;
}

const referralSearchIntents = [
  'Autism support',
  'Developmental pediatrician',
  'Child psychologist',
  'Child psychiatrist',
  'Speech therapist',
  'Occupational therapist',
];

enum ReferralFailure {
  unavailable,
  invalidKey,
  quota,
  network,
  service,
  timeout,
}

class ReferralSearchException implements Exception {
  const ReferralSearchException(this.reason);
  final ReferralFailure reason;
}

/// Demo-only Places API (New). No Auth dependency, persistence, or health fields.
class DemoPlacesService implements PlacesService {
  DemoPlacesService({
    required this.config,
    http.Client? client,
    this.language = 'en',
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null;
  final ReferralMapsConfig config;
  final http.Client _client;
  final bool _ownsClient;
  final String language;
  @override
  bool get configured => config.mode == MapsMode.demo;
  void dispose() {
    if (_ownsClient) _client.close();
  }

  @override
  Future<List<Specialist>> search(
    String area,
    String specialty,
    double radius,
    double minimumRating, {
    Position? location,
  }) async {
    if (!configured) {
      throw const ReferralSearchException(ReferralFailure.unavailable);
    }
    try {
      final response = await _client
          .post(
            Uri.https('places.googleapis.com', '/v1/places:searchText'),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': config.demoKey.trim(),
              'X-Goog-FieldMask':
                  'places.id,places.displayName,places.formattedAddress,'
                  'places.location,places.nationalPhoneNumber,places.attributions',
            },
            body: jsonEncode({
              'textQuery': '$specialty ${area.trim()}'.trim(),
              'languageCode': language == 'ur' ? 'ur' : 'en',
              'pageSize': 10,
              if (location != null && area.trim().isEmpty)
                'locationBias': {
                  'circle': {
                    'center': {
                      'latitude': location.latitude,
                      'longitude': location.longitude,
                    },
                    'radius': (radius * 1000).clamp(1, 50000),
                  },
                },
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        // Never expose Google's error body: it may echo a key or search input.
        throw ReferralSearchException(switch (response.statusCode) {
          429 => ReferralFailure.quota,
          400 || 401 || 403 => ReferralFailure.invalidKey,
          _ => ReferralFailure.service,
        });
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final records = body['places'] as List? ?? const [];
      final found = <Specialist>[];
      for (final raw in records) {
        final p = raw as Map<String, dynamic>;
        final point = p['location'] as Map<String, dynamic>?;
        final lat = point?['latitude'], lng = point?['longitude'];
        final name = (p['displayName'] as Map?)?['text'];
        if (lat is! num ||
            lng is! num ||
            name is! String ||
            name.trim().isEmpty ||
            p['id'] is! String ||
            !lat.isFinite ||
            !lng.isFinite ||
            lat.abs() > 90 ||
            lng.abs() > 180) {
          continue; // Missing map data is not replaced with invented values.
        }
        final phone = p['nationalPhoneNumber'];
        found.add(
          Specialist.fromMap({
            'placeId': p['id'],
            'name': name,
            'specialty': '',
            'address': p['formattedAddress'] as String? ?? '',
            'lat': lat,
            'lng': lng,
            'phone': phone is String && phone.trim().isNotEmpty ? phone : null,
            'distanceKm': location == null
                ? null
                : Geolocator.distanceBetween(
                        location.latitude,
                        location.longitude,
                        lat.toDouble(),
                        lng.toDouble(),
                      ) /
                      1000,
            'attributions': p['attributions'] ?? const [],
          }),
        );
      }
      return found;
    } on ReferralSearchException {
      rethrow;
    } on TimeoutException {
      throw const ReferralSearchException(ReferralFailure.timeout);
    } catch (_) {
      throw const ReferralSearchException(ReferralFailure.network);
    }
  }
}
