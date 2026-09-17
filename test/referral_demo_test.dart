import 'dart:async';
import 'dart:convert';

import 'package:autism_care_app/core/l10n/app_localizations.dart';
import 'package:autism_care_app/core/theme/app_theme.dart';
import 'package:autism_care_app/screens/referral/referral_map.dart';
import 'package:autism_care_app/screens/referral/referral_screen.dart';
import 'package:autism_care_app/support/services/demo_places_service.dart';
import 'package:autism_care_app/support/services/referral_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// Explicitly synthetic fixtures used only in offline tests, never application assets.
const demo = ReferralMapsConfig(demoKey: 'test-placeholder');
final point = Position(
  latitude: 31.52,
  longitude: 74.35,
  timestamp: DateTime(2026),
  accuracy: 100,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);
Specialist fixture({String id = 'fixture-a', String? phone}) =>
    Specialist.fromMap({
      'placeId': id,
      'name': 'Test-only place $id',
      'specialty': '',
      'address': 'Test-only address',
      'lat': 31.52,
      'lng': 74.35,
      'phone': phone,
    });

class TestLocation implements ReferralLocationService {
  TestLocation([this.failure]);
  final ReferralLocationFailure? failure;
  int calls = 0;
  @override
  Future<Position> locate() async {
    calls++;
    if (failure != null) throw ReferralLocationException(failure!);
    return point;
  }
}

class TestPlaces implements PlacesService {
  List<Specialist> records = [];
  Completer<List<Specialist>>? gate;
  ReferralFailure? failure;
  Position? sentLocation;
  String? sentArea;
  int calls = 0;
  @override
  bool get configured => true;
  @override
  Future<List<Specialist>> search(
    String area,
    String specialty,
    double radius,
    double minimumRating, {
    Position? location,
  }) async {
    calls++;
    sentArea = area;
    sentLocation = location;
    if (failure != null) throw ReferralSearchException(failure!);
    return gate?.future ?? records;
  }
}

Future<void> pumpScreen(
  WidgetTester tester, {
  TestPlaces? places,
  TestLocation? location,
  ReferralMapsConfig config = demo,
  bool active = true,
  bool nativeMap = false,
  ReferralMapBuilder? mapBuilder,
  Future<void> Function(Uri)? open,
  Future<bool> Function()? settings,
  String language = 'en',
  double scale = 1,
  bool dark = false,
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      supportedLocales: const [Locale('en'), Locale('ur')],
      localizationsDelegates: const [
        CareLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: dark ? AppTheme.dark : AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: ReferralScreen(
          places: places,
          location: location,
          config: config,
          active: active,
          openLink: open ?? (_) async {},
          openSettings: settings ?? () async => true,
          mapBuilder: nativeMap
              ? null
              : mapBuilder ??
                    (context, scene, select) => const SizedBox(
                      height: 100,
                      child: Text('Offline map fixture'),
                    ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> search(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'Lahore');
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Find nearby options'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Find nearby options'));
  await tester.pump();
}

Future<void> showMap(WidgetTester tester) async {
  await tester.ensureVisible(find.text('View Interactive Map'));
  await tester.tap(find.text('View Interactive Map'));
  await tester.pumpAndSettle();
}

void main() {
  test('Demo key present, missing and production are distinct modes', () {
    expect(demo.mode, MapsMode.demo);
    expect(const ReferralMapsConfig(demoKey: '').mode, MapsMode.unavailable);
    expect(const ReferralMapsConfig(demoKey: '  ').mode, MapsMode.unavailable);
    expect(
      const ReferralMapsConfig(
        demoKey: 'test-placeholder',
        requestedMode: 'production',
      ).mode,
      MapsMode.production,
    );
  });
  test('Missing key never sends a Places request', () async {
    var calls = 0;
    final service = DemoPlacesService(
      config: const ReferralMapsConfig(demoKey: ''),
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );
    await expectLater(
      service.search('Lahore', referralSearchIntents.first, 10, 0),
      throwsA(isA<ReferralSearchException>()),
    );
    expect(calls, 0);
  });
  test(
    'Places request is minimal, HTTPS, localized, no Auth or health fields',
    () async {
      final service = DemoPlacesService(
        config: demo,
        language: 'ur',
        client: MockClient((r) async {
          expect(
            r.url,
            Uri.parse('https://places.googleapis.com/v1/places:searchText'),
          );
          expect(r.headers.containsKey('Authorization'), false);
          expect(r.headers['X-Goog-FieldMask'], isNot(contains('rating')));
          expect(r.headers['X-Goog-FieldMask'], isNot(contains('review')));
          final body = jsonDecode(r.body) as Map;
          expect(body.keys.toSet(), {
            'textQuery',
            'languageCode',
            'pageSize',
            'locationBias',
          });
          expect(body['textQuery'], 'Autism support');
          expect(body['languageCode'], 'ur');
          return http.Response(
            jsonEncode({
              'places': [
                {
                  'id': 'genuine-response-id',
                  'displayName': {'text': 'Returned name'},
                  'formattedAddress': 'Returned address',
                  'location': {'latitude': 31.52, 'longitude': 74.35},
                  'nationalPhoneNumber': '+92 123 4567',
                },
              ],
            }),
            200,
          );
        }),
      );
      final results = await service.search(
        '',
        'Autism support',
        10,
        0,
        location: point,
      );
      expect(results.single.name, 'Returned name');
      expect(results.single.distanceKm, closeTo(0, .001));
      expect(results.single.phone, '+92 123 4567');
      expect(results.single.rating, null);
      expect(results.single.specialty, isEmpty);
    },
  );
  test(
    'Manual city has no coordinates; missing values are not fabricated',
    () async {
      final service = DemoPlacesService(
        config: demo,
        client: MockClient((r) async {
          expect(jsonDecode(r.body).containsKey('locationBias'), false);
          return http.Response(
            '{"places":[{"id":"missing-location","displayName":{"text":"Incomplete response"}}]}',
            200,
          );
        }),
      );
      expect(
        await service.search('Lahore', 'Speech therapist', 10, 0),
        isEmpty,
      );
    },
  );
  test('Empty Google response stays empty', () async {
    final service = DemoPlacesService(
      config: demo,
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    expect(await service.search('Lahore', 'Autism support', 10, 0), isEmpty);
  });
  for (final status in [400, 403, 429, 500]) {
    test('HTTP $status is sanitized into a bounded failure', () async {
      final service = DemoPlacesService(
        config: demo,
        client: MockClient(
          (_) async => http.Response('sensitive server detail', status),
        ),
      );
      await expectLater(
        service.search('Lahore', 'Autism support', 10, 0),
        throwsA(
          isA<ReferralSearchException>().having(
            (e) => e.reason,
            'reason',
            status == 429
                ? ReferralFailure.quota
                : status == 500
                ? ReferralFailure.service
                : ReferralFailure.invalidKey,
          ),
        ),
      );
    });
  }
  test('Offline request returns safe network failure', () async {
    final service = DemoPlacesService(
      config: demo,
      client: MockClient(
        (_) async => throw http.ClientException('private detail'),
      ),
    );
    await expectLater(
      service.search('Lahore', 'Autism support', 10, 0),
      throwsA(
        isA<ReferralSearchException>().having(
          (e) => e.reason,
          'reason',
          ReferralFailure.network,
        ),
      ),
    );
  });
  test(
    'Directions use coordinates and Place ID; tel numbers reject injection',
    () {
      final p = fixture(phone: '+92 (123) 456-789');
      expect(
        ReferralLinks.directions(p).queryParameters['destination_place_id'],
        p.placeId,
      );
      expect(
        ReferralLinks.directions(p).queryParameters['destination'],
        '31.52,74.35',
      );
      expect(ReferralLinks.phone(p).toString(), 'tel:+92123456789');
      expect(ReferralLinks.phone(fixture(phone: '123;malicious')), null);
      expect(ReferralLinks.phone(fixture()), null);
    },
  );
  testWidgets(
    'Inactive Referral never creates a WebView or requests location',
    (tester) async {
      var maps = 0;
      final location = TestLocation();
      await pumpScreen(
        tester,
        active: false,
        location: location,
        mapBuilder: (c, s, onSelect) {
          maps++;
          return const SizedBox();
        },
      );
      expect(maps, 0);
      expect(location.calls, 0);
    },
  );
  testWidgets('Missing key preserves manual external fallback', (tester) async {
    Uri? link;
    await pumpScreen(
      tester,
      config: const ReferralMapsConfig(demoKey: ''),
      open: (u) async {
        link = u;
      },
    );
    expect(find.text('In-app map search unavailable'), findsOneWidget);
    expect(find.text('Map search is running in review mode.'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Lahore');
    await tester.ensureVisible(find.text('Search in external Google Maps'));
    await tester.tap(find.text('Search in external Google Maps'));
    await tester.pumpAndSettle();
    expect(link?.queryParameters['query'], 'Autism support Lahore');
  });
  for (final failure in ReferralLocationFailure.values) {
    testWidgets('Location $failure retains manual search', (tester) async {
      final places = TestPlaces(), location = TestLocation(failure);
      var settings = 0;
      await pumpScreen(
        tester,
        places: places,
        location: location,
        settings: () async {
          settings++;
          return true;
        },
      );
      expect(location.calls, 0);
      await tester.ensureVisible(find.text('Use current location'));
      await tester.tap(find.text('Use current location'));
      await tester.pumpAndSettle();
      expect(location.calls, 1);
      if (failure == ReferralLocationFailure.permanentlyDenied) {
        await tester.ensureVisible(find.text('Open Settings'));
        await tester.tap(find.text('Open Settings'));
        expect(settings, 1);
      }
      await search(tester);
      await tester.pumpAndSettle();
      expect(places.sentArea, 'Lahore');
      expect(places.sentLocation, null);
    });
  }
  testWidgets('Granted location centers scene and searches automatically', (
    tester,
  ) async {
    final places = TestPlaces();
    ReferralMapScene? scene;
    await pumpScreen(
      tester,
      places: places,
      location: TestLocation(),
      mapBuilder: (c, s, onSelect) {
        scene = s;
        return const SizedBox();
      },
    );
    await tester.ensureVisible(find.text('Use current location'));
    await tester.tap(find.text('Use current location'));
    await tester.pumpAndSettle();
    expect(places.sentLocation, point);
    await showMap(tester);
    expect(scene?.position, point);
    expect(places.calls, 1);
  });
  testWidgets(
    'Loading, real results, marker/list sync, directions and conditional call',
    (tester) async {
      final places = TestPlaces()..gate = Completer<List<Specialist>>();
      ReferralMapScene? scene;
      ValueChanged<String>? select;
      final links = <Uri>[];
      await pumpScreen(
        tester,
        places: places,
        open: (u) async {
          links.add(u);
        },
        mapBuilder: (c, s, onSelect) {
          scene = s;
          select = onSelect;
          return const SizedBox(height: 80);
        },
      );
      await search(tester);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      places.gate!.complete([
        fixture(phone: '+92 123 4567'),
        fixture(id: 'fixture-b'),
      ]);
      await tester.pumpAndSettle();
      await showMap(tester);
      expect(scene?.places.length, 2);
      expect(find.text('Call'), findsOneWidget);
      select!('fixture-b');
      await tester.pumpAndSettle();
      expect(scene?.selected, 'fixture-b');
      await tester.ensureVisible(find.text('Test-only place fixture-a'));
      await tester.tap(find.text('Test-only place fixture-a'));
      await tester.pumpAndSettle();
      expect(scene?.selected, 'fixture-a');
      await tester.ensureVisible(find.text('Directions').first);
      await tester.tap(find.text('Directions').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Call'));
      await tester.tap(find.text('Call'));
      await tester.pumpAndSettle();
      expect(links.first.path, '/maps/dir/');
      expect(links.last.scheme, 'tel');
    },
  );
  testWidgets('Empty result has no providers or call action', (tester) async {
    await pumpScreen(tester, places: TestPlaces());
    await search(tester);
    await tester.pumpAndSettle();
    expect(find.text('No matching places'), findsOneWidget);
    expect(find.text('Call'), findsNothing);
    expect(find.text('Directions'), findsNothing);
  });
  for (final failure in [
    ReferralFailure.invalidKey,
    ReferralFailure.quota,
    ReferralFailure.service,
    ReferralFailure.network,
  ]) {
    testWidgets('$failure leaves retry and manual external search available', (
      tester,
    ) async {
      await pumpScreen(tester, places: TestPlaces()..failure = failure);
      await search(tester);
      await tester.pumpAndSettle();
      expect(find.text('Search unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Search in external Google Maps'), findsOneWidget);
      expect(find.text('Call'), findsNothing);
    });
  }
  testWidgets(
    'Late search completion after area change cannot replace results',
    (tester) async {
      final places = TestPlaces()..gate = Completer<List<Specialist>>();
      await pumpScreen(tester, places: places);
      await search(tester);
      await tester.enterText(find.byType(TextField), 'Karachi');
      places.gate!.complete([fixture()]);
      await tester.pumpAndSettle();
      expect(find.text('Test-only place fixture-a'), findsNothing);
    },
  );
  testWidgets('Search timeout ignores a later completion', (tester) async {
    final places = TestPlaces()..gate = Completer<List<Specialist>>();
    await pumpScreen(tester, places: places);
    await search(tester);
    await tester.pump(const Duration(seconds: 19));
    expect(find.text('Search unavailable'), findsOneWidget);
    places.gate!.complete([fixture()]);
    await tester.pumpAndSettle();
    expect(find.text('Test-only place fixture-a'), findsNothing);
  });
  testWidgets('Map platform failure preserves list and external fallback', (
    tester,
  ) async {
    final places = TestPlaces()..records = [fixture()];
    await pumpScreen(
      tester,
      places: places,
      mapBuilder: (c, s, select) =>
          ReferralMap(config: demo, scene: s, onSelect: select),
    );
    await showMap(tester);
    // Platform failure is bounded; retry is explicit only.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Try Again'), findsOneWidget);
    await search(tester);
    await tester.pumpAndSettle();
    expect(find.text('Test-only place fixture-a'), findsOneWidget);
    expect(find.text('Search in external Google Maps'), findsOneWidget);
  });
  testWidgets('Location and results do not recreate the map platform view', (
    tester,
  ) async {
    final places = TestPlaces()..records = [fixture()];
    await pumpScreen(
      tester,
      places: places,
      location: TestLocation(),
      nativeMap: true,
    );
    await showMap(tester);
    final mapState = tester.state(find.byType(ReferralMap));
    await tester.ensureVisible(find.text('Use current location'));
    await tester.tap(find.text('Use current location'));
    await tester.pumpAndSettle();
    expect(identical(mapState, tester.state(find.byType(ReferralMap))), true);
    await search(tester);
    await tester.pumpAndSettle();
    expect(identical(mapState, tester.state(find.byType(ReferralMap))), true);
  });
  for (final width in [360.0, 390.0, 430.0]) {
    for (final urdu in [false, true]) {
      testWidgets(
        'Referral $width dp ${urdu ? 'Urdu dark' : 'English light'} large text',
        (tester) async {
          await pumpScreen(
            tester,
            places: TestPlaces()..records = [fixture(phone: '+92 123 4567')],
            width: width,
            language: urdu ? 'ur' : 'en',
            dark: urdu,
            scale: 2,
          );
          expect(tester.takeException(), null);
          for (final label
              in find
                  .descendant(
                    of: find.byType(ChoiceChip),
                    matching: find.byType(Text),
                  )
                  .evaluate()) {
            final paragraph = label.renderObject! as RenderParagraph;
            final text = (label.widget as Text).data!;
            for (var i = 0; i < text.length; i++) {
              if (text[i].trim().isEmpty) continue;
              for (final box in paragraph.getBoxesForSelection(
                TextSelection(baseOffset: i, extentOffset: i + 1),
              )) {
                expect(box.left, greaterThanOrEqualTo(-1), reason: text);
                expect(
                  box.right,
                  lessThanOrEqualTo(paragraph.size.width + 1),
                  reason: text,
                );
              }
            }
          }
          await tester.enterText(find.byType(TextField), 'Lahore');
          tester.widget<TextField>(find.byType(TextField)).onSubmitted!(
            'Lahore',
          );
          await tester.pumpAndSettle();
          expect(find.text('Test-only place fixture-a'), findsOneWidget);
          expect(
            Directionality.of(tester.element(find.byType(TextField))),
            urdu ? TextDirection.rtl : TextDirection.ltr,
          );
          await tester.drag(
            find.byType(SingleChildScrollView).first,
            const Offset(0, -1200),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), null);
        },
      );
    }
  }
  test('Device location denial is requested once, permanent denial and disabled are distinct', () async {
    const channel = MethodChannel('flutter.baseflow.com/geolocator');
    var requested = 0, permission = 0;
    var enabled = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'isLocationServiceEnabled') return enabled;
          if (call.method == 'checkPermission') return permission;
          if (call.method == 'requestPermission') {
            requested++;
            return 0;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final service = DeviceReferralLocation();
    for (var i = 0; i < 2; i++) {
      await expectLater(
        service.locate(),
        throwsA(
          isA<ReferralLocationException>().having(
            (e) => e.reason,
            'reason',
            ReferralLocationFailure.denied,
          ),
        ),
      );
    }
    expect(requested, 1);
    permission = 1;
    await expectLater(
      service.locate(),
      throwsA(
        isA<ReferralLocationException>().having(
          (e) => e.reason,
          'reason',
          ReferralLocationFailure.permanentlyDenied,
        ),
      ),
    );
    enabled = false;
    await expectLater(
      service.locate(),
      throwsA(
        isA<ReferralLocationException>().having(
          (e) => e.reason,
          'reason',
          ReferralLocationFailure.disabled,
        ),
      ),
    );
  });
}
