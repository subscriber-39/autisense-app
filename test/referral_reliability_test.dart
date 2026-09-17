import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'referral_demo_test.dart' show pumpScreen;

class MapPlatform extends WebViewPlatform {
  final controllers = <MapController>[];
  bool stallSetup = false;
  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) {
    final c = MapController(params, stallSetup);
    controllers.add(c);
    return c;
  }

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => MapNavigation(params);
  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => MapView(params);
}

class MapController extends PlatformWebViewController {
  MapController(super.params, this.stall) : super.implementation();
  final bool stall;
  int stops = 0, removed = 0, blanks = 0, scripts = 0, loads = 0;
  JavaScriptChannelParams? channel;
  final setup = Completer<void>();
  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {
    if (stall) await setup.future;
  }

  @override
  Future<void> setOnConsoleMessage(
    void Function(JavaScriptConsoleMessage) callback,
  ) async {}
  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async {
    channel = params;
  }

  @override
  Future<void> removeJavaScriptChannel(String name) async {
    removed++;
  }

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {}
  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {
    loads++;
  }

  @override
  Future<void> loadRequest(LoadRequestParams params) async {
    if (params.uri.toString() == 'about:blank') blanks++;
  }

  @override
  Future<void> runJavaScript(String script) async {
    if (script == 'window.stop();') {
      stops++;
    } else {
      scripts++;
    }
  }

  void event(String json) =>
      channel?.onMessageReceived(JavaScriptMessage(message: json));
}

class MapNavigation extends PlatformNavigationDelegate {
  MapNavigation(super.params) : super.implementation();
  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback callback,
  ) async {}
  @override
  Future<void> setOnPageStarted(PageEventCallback callback) async {}
  @override
  Future<void> setOnPageFinished(PageEventCallback callback) async {}
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback callback) async {}
}

class MapView extends PlatformWebViewWidget {
  MapView(super.params) : super.implementation();
  @override
  Widget build(BuildContext context) =>
      const SizedBox(key: ValueKey('native-map-view'));
}

Future<void> tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pump();
  // Drain asynchronous setup without waiting for an intentionally unready map.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
}

void main() {
  late MapPlatform platform;
  setUp(() {
    platform = MapPlatform();
    WebViewPlatform.instance = platform;
  });

  testWidgets(
    'Referral stays list-first for 60 seconds; map requires explicit tap',
    (tester) async {
      await pumpScreen(tester, nativeMap: true);
      await tester.pump(const Duration(seconds: 61));
      expect(platform.controllers, isEmpty);
      await tap(tester, 'View Interactive Map');
      expect(platform.controllers, hasLength(1));
      platform.controllers.single.event('{"type":"ready"}');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('native-map-view')), findsOneWidget);
      await tap(tester, 'Close map');
      expect(platform.controllers.single.stops, 1);
      expect(platform.controllers.single.removed, 1);
      expect(platform.controllers.single.blanks, 1);
      expect(find.byKey(const ValueKey('native-map-view')), findsNothing);
    },
  );

  testWidgets(
    'Unready map times out, destroys view, never automatically retries; manual retry works',
    (tester) async {
      Uri? link;
      await pumpScreen(
        tester,
        nativeMap: true,
        open: (uri) async {
          link = uri;
        },
      );
      await tester.enterText(find.byType(TextField), 'Lahore');
      await tap(tester, 'View Interactive Map');
      final first = platform.controllers.single;
      await tester.pump(const Duration(seconds: 19));
      await tester.pumpAndSettle();
      expect(
        find.text('Interactive map is temporarily unavailable.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('native-map-view')), findsNothing);
      expect(first.stops, 1);
      await tester.pump(const Duration(minutes: 2));
      expect(platform.controllers, hasLength(1));
      first.event('{"type":"ready"}');
      expect(first.scripts, 0);
      await tap(tester, 'Open in Google Maps');
      expect(link?.queryParameters['query'], 'Autism support Lahore');
      await tap(tester, 'Try Again');
      expect(platform.controllers, hasLength(2));
      await tap(tester, 'Close map');
    },
  );

  testWidgets(
    'Tab switch during load tears down once and reopening does not prewarm',
    (tester) async {
      await pumpScreen(tester, nativeMap: true);
      await tap(tester, 'View Interactive Map');
      final first = platform.controllers.single;
      await pumpScreen(tester, nativeMap: true, active: false);
      expect(first.stops, 1);
      await pumpScreen(tester, nativeMap: true);
      await tester.pump(const Duration(seconds: 60));
      expect(platform.controllers, hasLength(1));
      expect(first.scripts, 0);
    },
  );

  testWidgets(
    'Background closes map; foreground requires another explicit tap',
    (tester) async {
      await pumpScreen(tester, nativeMap: true);
      await tap(tester, 'View Interactive Map');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(platform.controllers.single.stops, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(platform.controllers, hasLength(1));
      expect(find.text('View Interactive Map'), findsOneWidget);
    },
  );

  testWidgets(
    'Stalled platform call is bounded and late completion cannot load HTML',
    (tester) async {
      platform.stallSetup = true;
      await pumpScreen(tester, nativeMap: true);
      await tap(tester, 'View Interactive Map');
      final first = platform.controllers.single;
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(
        find.text('Interactive map is temporarily unavailable.'),
        findsOneWidget,
      );
      first.setup.complete();
      await tester.pumpAndSettle();
      expect(first.loads, 0);
      expect(first.stops, 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
      expect(first.scripts, 0);
      expect(platform.controllers, hasLength(1));
    },
  );

  testWidgets(
    'JS failure ignores repeated events and preserves external category search',
    (tester) async {
      Uri? link;
      await pumpScreen(
        tester,
        nativeMap: true,
        open: (uri) async {
          link = uri;
        },
      );
      await tester.enterText(find.byType(TextField), 'Karachi');
      await tap(tester, 'View Interactive Map');
      final first = platform.controllers.single;
      first.event('{"type":"error","id":"auth"}');
      await tester.pumpAndSettle();
      first.event('{"type":"error","id":"auth"}');
      first.event('{"type":"ready"}');
      await tester.pump(const Duration(minutes: 1));
      expect(first.stops, 1);
      expect(first.scripts, 0);
      expect(platform.controllers, hasLength(1));
      await tap(tester, 'Open in Google Maps');
      expect(link?.queryParameters['query'], 'Autism support Karachi');
    },
  );
}
