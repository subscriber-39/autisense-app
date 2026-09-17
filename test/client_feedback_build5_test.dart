import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:autism_care_app/services/local_child_photos.dart';
import 'package:autism_care_app/widgets/profile_photo_editor.dart';
import 'package:autism_care_app/widgets/child_avatar.dart';
import 'package:autism_care_app/state/app_state.dart';
import 'package:autism_care_app/screens/child_registration/child_registration_screen.dart';
import 'package:autism_care_app/widgets/app_text_field.dart';
import 'package:autism_care_app/screens/settings/settings_screen.dart';
import 'package:autism_care_app/screens/screening/project_rubric_screen.dart';
import 'package:autism_care_app/ai/models/domain_model_contract.dart';
import 'package:autism_care_app/models/screening_question.dart';
import 'package:autism_care_app/data/screening_questions.dart';

import 'fakes.dart';
import 'phase_five_test.dart' show host;
import 'client_reconciliation_test.dart' show rubricFixture;

class PickingFixture extends ProfilePhotoPicker {
  Uint8List? next;
  ImageSource? source;
  Object? failure;
  @override
  bool get cameraSupported => true;
  @override
  Future<Uint8List?> pick(ImageSource source) async {
    this.source = source;
    if (failure != null) throw failure!;
    return next;
  }
}

class DeniedPicker extends ImagePicker {
  DeniedPicker(this.code);
  final String code;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => throw PlatformException(code: code);
}

Future<Uint8List> picture(Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
      .drawRect(const Rect.fromLTWH(0, 0, 8, 8), Paint()..color = color);
  final drawing = recorder.endRecording();
  final image = await drawing.toImage(8, 8);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
      .asUint8List();
  image.dispose();
  drawing.dispose();
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List red, blue;
  setUpAll(() async {
    red = await picture(Colors.red);
    blue = await picture(Colors.blue);
  });

  test('Local photos persist per owner/child; replacement and removal preserve other profiles', () async {
    final dir = await Directory.systemTemp.createTemp('autisense-photo-test-');
    String? owner = 'parent-a';
    final photos = LocalChildPhotos(
      currentOwner: () => owner,
      directory: () async => dir,
    );
    try {
      await photos.save('parent-a', 'child-a', red);
      await photos.save('parent-a', 'child-b', blue);
      expect(
        await photos.read('parent-a', 'child-a'),
        await LocalChildPhotos.normalize(red),
      );
      expect(
        await photos.read('parent-a', 'child-b'),
        await LocalChildPhotos.normalize(blue),
      );
      await photos.save('parent-a', 'child-a', blue);
      expect(
        await photos.read('parent-a', 'child-a'),
        await LocalChildPhotos.normalize(blue),
      );
      expect(dir.listSync(recursive: true).whereType<File>().length, 2);
      await photos.save('parent-a', 'child-a', null);
      expect(await photos.read('parent-a', 'child-a'), isNull);
      owner = 'parent-b';
      await expectLater(
        photos.read('parent-a', 'child-b'),
        throwsA(isA<ProfilePhotoException>()),
      );
      await expectLater(
        photos.save('parent-a', 'child-b', null),
        throwsA(isA<ProfilePhotoException>()),
      );
      expect(await photos.read('parent-b', 'child-b'), isNull);
      owner = null;
      await expectLater(
        photos.read('parent-b', 'child-b'),
        throwsA(isA<ProfilePhotoException>()),
      );
      owner = 'parent-a';
      final reopened = LocalChildPhotos(
        currentOwner: () => owner,
        directory: () async => dir,
      );
      expect(
        await reopened.read('parent-a', 'child-b'),
        await LocalChildPhotos.normalize(blue),
      );
      reopened.dispose();
    } finally {
      photos.dispose();
      await dir.delete(recursive: true);
    }
  });
  test('Photo write cannot finish after owner switches', () async {
    final dir = await Directory.systemTemp.createTemp('autisense-photo-race-');
    String? owner = 'a';
    final gate = Completer<Directory>();
    final photos = LocalChildPhotos(
      currentOwner: () => owner,
      directory: () => gate.future,
    );
    final pending = photos.save('a', 'child', null);
    owner = 'b';
    gate.complete(dir);
    await expectLater(pending, throwsA(isA<ProfilePhotoException>()));
    expect(dir.listSync(recursive: true), isEmpty);
    photos.dispose();
    await dir.delete(recursive: true);
  });
  test('Non-images and oversized inputs are rejected', () async {
    await expectLater(
      LocalChildPhotos.normalize(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<ProfilePhotoException>()),
    );
    await expectLater(
      LocalChildPhotos.normalize(Uint8List(8 * 1024 * 1024 + 1)),
      throwsA(isA<ProfilePhotoException>()),
    );
  });
  for (final code in [
    'camera_access_denied',
    'camera_access_denied_without_prompt',
    'photo_access_denied',
    'photo_access_restricted',
  ]) {
    test('Photo permission failure $code remains optional', () async {
      await expectLater(
        ProfilePhotoPicker(picker: DeniedPicker(code))
            .pick(ImageSource.gallery),
        throwsA(
          isA<ProfilePhotoException>().having(
            (e) => e.message,
            'message',
            contains('without a photo'),
          ),
        ),
      );
    });
  }
  testWidgets(
    'Photo editor: skip, gallery, replace via camera, cancel, remove and denial',
    (tester) async {
      final picker = PickingFixture();
      Uint8List? value;
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => ProfilePhotoEditor(
              value: value,
              picker: picker,
              isAuthorized: () => true,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );
      expect(value, isNull);
      Future<void> select(String source) async {
        await tester.tap(
          find.text(value == null ? 'Add profile photo' : 'Change photo'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(source));
        await tester.pumpAndSettle();
      }

      picker.next = red;
      await select('Choose from gallery');
      expect(value, red);
      expect(picker.source, ImageSource.gallery);
      picker.next = blue;
      await select('Take photo');
      expect(value, blue);
      expect(picker.source, ImageSource.camera);
      picker.next = null;
      await select('Choose from gallery');
      expect(value, blue);
      await tester.tap(find.text('Remove photo'));
      await tester.pumpAndSettle();
      expect(value, isNull);
      picker.failure = const ProfilePhotoException(
        'Photo access was denied. You can allow access in Settings or continue without a photo.',
      );
      await select('Take photo');
      expect(find.textContaining('continue without a photo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Switching child clears the old avatar before loading the next photo',
    (tester) async {
      final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('autisense-avatar-test-'),
      ))!;
      final state = AppState(
        authService: FakeAuthService(current: parent),
        store: FakeFirestoreService(),
        photoDirectory: () async => dir,
      );
      state.start();
      await flush();
      await state.addChild(testChild(id: 'a'));
      await state.addChild(testChild(id: 'b'));
      await flush();
      await tester.runAsync(() async {
        await state.photos.save('parent-a', 'a', red);
        await state.photos.save('parent-a', 'b', blue);
      });
      state.selectChild('a');
      await tester.pumpWidget(
        host(
          AppScope(
            state: state,
            child: Builder(
              builder: (context) =>
                  ChildAvatar(childId: AppScope.of(context).selectedChild!.id),
            ),
          ),
        ),
      );
      for (var attempt = 0; attempt < 20; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (tester
                .widget<CircleAvatar>(find.byType(CircleAvatar))
                .backgroundImage !=
            null) {
          break;
        }
      }
      await tester.pumpAndSettle();
      final first =
          tester
                  .widget<CircleAvatar>(find.byType(CircleAvatar))
                  .backgroundImage!
              as MemoryImage;
      state.selectChild('b');
      await tester.pump();
      expect(
        tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundImage,
        isNull,
      );
      for (var attempt = 0; attempt < 20; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (tester
                .widget<CircleAvatar>(find.byType(CircleAvatar))
                .backgroundImage !=
            null) {
          break;
        }
      }
      await tester.pumpAndSettle();
      final second =
          tester
                  .widget<CircleAvatar>(find.byType(CircleAvatar))
                  .backgroundImage!
              as MemoryImage;
      expect(second.bytes, isNot(equals(first.bytes)));
      expect(state.sessions, isEmpty); // Photos never create screening records.
      await tester.pumpWidget(const SizedBox());
      state.dispose();
      await tester.runAsync(() => dir.delete(recursive: true));
    },
  );
  for (final locale in ['en', 'ur']) {
    testWidgets('DOB includes year; registration fits large RTL/text $locale', (
      tester,
    ) async {
      final state = await signedInState();
      tester.view.physicalSize = const Size(360, 850);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        host(
          AppScope(state: state, child: const ChildRegistrationScreen()),
          locale: Locale(locale),
          dark: locale == 'ur',
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byWidgetPredicate(
        (w) => w is AppTextField && w.label == 'Date of Birth',
      );
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
      final dialog = find.byType(DatePickerDialog);
      final ok = MaterialLocalizations.of(tester.element(dialog)).okButtonLabel;
      await tester.tap(find.text(ok));
      await tester.pumpAndSettle();
      final text = tester.widget<AppTextField>(field).controller.text;
      expect(text, contains('${DateTime.now().year - 3}'));
      await tester.ensureVisible(find.byType(ProfilePhotoEditor));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    });
  }
  testWidgets(
    'Settings uses non-diagnostic product copy, not internal architecture',
    (tester) async {
      final state = await signedInState();
      await tester.pumpWidget(
        host(AppScope(state: state, child: const SettingsScreen())),
      );
      await tester.pumpAndSettle();
      final all = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? '')
          .join(' ');
      for (final term in [
        'Phase 5',
        'Firebase',
        'Firestore',
        'cache',
        'server-side',
      ]) {
        expect(all, isNot(contains(term)));
      }
      expect(all, contains('AutiSense is a screening and support app'));
      expect(all, contains('does not provide a medical diagnosis'));
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );
  for (var domain = 0; domain < 4; domain++) {
    testWidgets('Clean result retains Severe referral for domain $domain', (
      tester,
    ) async {
      int? destination;
      final scores = [0, 0, 0, 0]..[domain] = 8;
      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                destination = await Navigator.push<int>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProjectRubricScreen(
                      session: rubricFixture(scores),
                      childName: 'Fixture',
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Screening results'), findsOneWidget);
      expect(find.text('8/10'), findsOneWidget);
      expect(find.text('Severe'), findsOneWidget);
      expect(find.text('Low'), findsNWidgets(3));
      expect(find.text('Project screening rubric'), findsNothing);
      expect(find.textContaining('trained'), findsNothing);
      await tester.ensureVisible(find.text('Find professional support'));
      await tester.tap(find.text('Find professional support'));
      await tester.pumpAndSettle();
      expect(destination, 3);
    });
  }
  test(
    'Four domain handoff paths and stable ten-feature contracts; no activation',
    () {
      expect(DomainModelContract.inferenceEnabled, false);
      for (final domain in ScreeningDomain.values) {
        expect(
          DomainModelContract.assetPath(domain),
          'assets/models/${domain.name}_model.tflite',
        );
        expect(DomainModelContract.featureIds(domain).length, 10);
        expect(File(DomainModelContract.assetPath(domain)).existsSync(), false);
        final metadata = <String, Object?>{
          'domain': domain.name,
          'modelVersion': 'fixture-only',
          'questionnaireVersion': ScreeningQuestions.version,
          'inputShape': [1, 15],
        };
        expect(
          () => DomainModelContract.fromMap(domain, metadata),
          throwsFormatException,
        );
      }
    },
  );
}
