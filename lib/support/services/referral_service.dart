import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class Specialist {
  Specialist.fromMap(Map<String, dynamic> d)
    : name = d['name'],
      specialty = d['specialty'],
      address = d['address'],
      phone = d['phone'],
      placeId = d['placeId'],
      lat = (d['lat'] as num).toDouble(),
      lng = (d['lng'] as num).toDouble(),
      rating = (d['rating'] as num?)?.toDouble(),
      attributions = List<Map<String, dynamic>>.from(
        d['attributions'] ?? const [],
      ),
      distanceKm = (d['distanceKm'] as num?)?.toDouble();
  final String name, specialty, address, placeId;
  final String? phone;
  final double lat, lng;
  final double? rating, distanceKm;
  final List<Map<String, dynamic>> attributions;
}

enum ReferralLocationFailure { denied, permanentlyDenied, disabled, timeout }

class ReferralLocationException implements Exception {
  const ReferralLocationException(this.reason);
  final ReferralLocationFailure reason;
}

abstract interface class ReferralLocationService {
  Future<Position> locate();
}

class DeviceReferralLocation implements ReferralLocationService {
  bool _requested = false;
  @override
  Future<Position> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const ReferralLocationException(ReferralLocationFailure.disabled);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && !_requested) {
      _requested = true;
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw ReferralLocationException(
        permission == LocationPermission.deniedForever
            ? ReferralLocationFailure.permanentlyDenied
            : ReferralLocationFailure.denied,
      );
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (_) {
      throw const ReferralLocationException(ReferralLocationFailure.timeout);
    }
  }
}

abstract interface class PlacesService {
  bool get configured;
  Future<List<Specialist>> search(
    String area,
    String specialty,
    double radius,
    double minimumRating, {
    Position? location,
  });
}

/// Public endpoint configuration only. The actual Google Places key stays on the server.
class ProxyPlacesService implements PlacesService {
  ProxyPlacesService({
    this.endpoint = const String.fromEnvironment('PLACES_PROXY_URL'),
  });
  final String endpoint;
  @override
  bool get configured => Uri.tryParse(endpoint)?.scheme == 'https';
  @override
  Future<List<Specialist>> search(
    String area,
    String specialty,
    double radius,
    double minimumRating, {
    Position? location,
  }) async {
    if (!configured) {
      throw StateError(
        'Places search is not configured. Use the external map search below.',
      );
    }
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in to search.');
    final client = http.Client();
    try {
      final response = await client
          .post(
            Uri.parse(endpoint),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'area': area,
              'specialty': specialty,
              'radiusKm': radius,
              'minimumRating': minimumRating,
              if (location != null) 'latitude': location.latitude,
              if (location != null) 'longitude': location.longitude,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw StateError('Specialist search could not finish. Please retry.');
      }
      return (jsonDecode(response.body)['places'] as List)
          .map((d) => Specialist.fromMap(Map<String, dynamic>.from(d)))
          .where(
            (s) =>
                (minimumRating == 0 ||
                    (s.rating != null && s.rating! >= minimumRating)) &&
                (location == null ||
                    (s.distanceKm != null && s.distanceKm! <= radius)),
          )
          .toList();
    } finally {
      client.close();
    }
  }
}

class ReferralLinks {
  static Uri manual(String area, String specialty) => Uri.https(
    'www.google.com',
    '/maps/search/',
    {'api': '1', 'query': '$specialty $area'},
  );
  static Uri directions(Specialist s) =>
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': '${s.lat},${s.lng}',
        'destination_place_id': s.placeId,
      });
  static Uri? phone(Specialist s) {
    final number = s.phone?.replaceAll(RegExp(r'[\s().-]'), '');
    return number != null && RegExp(r'^\+?[0-9]{3,20}$').hasMatch(number)
        ? Uri(scheme: 'tel', path: number)
        : null;
  }

  static Future<void> open(Uri uri) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && uri.scheme == 'https') {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {}
    }
    if (!opened) {
      throw StateError('No compatible app could open this link.');
    }
  }
}
