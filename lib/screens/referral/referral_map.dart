import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../core/l10n/app_localizations.dart';
import '../../support/services/demo_places_service.dart';
import '../../support/services/referral_service.dart';

class ReferralMapScene {
  const ReferralMapScene({required this.places, this.position, this.selected});
  final List<Specialist> places;
  final Position? position;
  final String? selected;
  Map<String, dynamic> toMap() => {
    'places': [
      for (final p in places)
        {'id': p.placeId, 'name': p.name, 'lat': p.lat, 'lng': p.lng},
    ],
    'position': position == null
        ? null
        : {'lat': position!.latitude, 'lng': position!.longitude},
    'selected': selected,
  };
}

typedef ReferralMapBuilder = Widget Function(
  BuildContext context,
  ReferralMapScene scene,
  ValueChanged<String> onSelect,
);

/// Isolated view adapter: a future native map receives the same scene/callback.
class ReferralMap extends StatefulWidget {
  const ReferralMap({
    super.key,
    required this.config,
    required this.scene,
    required this.onSelect,
    this.onExternal,
  });
  final ReferralMapsConfig config;
  final ReferralMapScene scene;
  final ValueChanged<String> onSelect;
  final VoidCallback? onExternal;
  @override
  State<ReferralMap> createState() => _ReferralMapState();
}

class _ReferralMapState extends State<ReferralMap> {
  WebViewController? _controller;
  Timer? _deadline;
  bool _ready = false, _failed = false;
  int _generation = 0;
  String? _appearance;
  final _timing = Stopwatch();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appearance =
        '${Theme.of(context).brightness}/${Localizations.localeOf(context).languageCode}/${MediaQuery.disableAnimationsOf(context)}';
    if (_appearance == null) {
      _appearance = appearance;
      _load();
    }
  }

  Future<void> _load() async {
    _releaseController();
    final generation = ++_generation;
    _timing.reset();
    _timing.start();
    _deadline?.cancel();
    _ready = false;
    _failed = false;
    _controller = null;
    final settings = {
      'key': widget.config.demoKey.trim(),
      'dark': Theme.of(context).brightness == Brightness.dark,
      'language': Localizations.localeOf(context).languageCode == 'ur'
          ? 'ur'
          : 'en',
      'reducedMotion': MediaQuery.disableAnimationsOf(context),
      'locationLabel': context.tr('Your approximate location'),
    };
    _deadline = Timer(
      const Duration(seconds: 18),
      () => _fail(generation, 'timeout'),
    );
    try {
      final template = await rootBundle.loadString(
        'assets/referral/map.html',
        cache: false,
      );
      if (!mounted || generation != _generation) return;
      final controller = WebViewController();
      _controller = controller;
      bool valid() => mounted && generation == _generation && !_failed;
      Future<void> step(Future<void> work) async {
        await work.timeout(const Duration(seconds: 4));
        if (!valid()) throw StateError('Map attempt ended');
      }

      _stage('controller-created');
      if (controller.platform is AndroidWebViewController) {
        // Keep SDK controls/attribution inside the map. Accessible Flutter
        // search controls and results continue to follow system text scaling.
        await step(
          (controller.platform as AndroidWebViewController).setTextZoom(100),
        );
      }
      await step(controller.setJavaScriptMode(JavaScriptMode.unrestricted));
      await step(controller.setOnConsoleMessage((_) {}));
      await step(
        controller.addJavaScriptChannel(
          'AutiSenseMap',
          onMessageReceived: (message) {
            if (!mounted || generation != _generation || _failed) return;
            try {
              final data = jsonDecode(message.message) as Map<String, dynamic>;
              if (data['type'] == 'stage') {
                const allowed = {
                  'bridge',
                  'script-request',
                  'script-loaded',
                  'marker-ready',
                  'map-created',
                };
                if (allowed.contains(data['id'])) _stage(data['id'] as String);
                return;
              }
              if (data['type'] == 'error') {
                const stages = {'auth', 'scene', 'initialization', 'script'};
                _fail(
                  generation,
                  stages.contains(data['id'])
                      ? data['id'] as String
                      : 'javascript',
                );
                return;
              }
              if (data['type'] == 'ready') {
                if (kDebugMode) {
                  debugPrint(
                    '[referral-map] Ready: ${_timing.elapsedMilliseconds} ms',
                  );
                }
                _deadline?.cancel();
                setState(() => _ready = true);
                _update();
              }
              if (data['type'] == 'select' &&
                  widget.scene.places.any((p) => p.placeId == data['id'])) {
                widget.onSelect(data['id'] as String);
              }
            } catch (_) {
              _fail(generation);
            }
          },
        ),
      );
      await step(
        controller.setNavigationDelegate(
          NavigationDelegate(
            onPageStarted: (_) {
              if (mounted && generation == _generation) _stage('page-started');
            },
            onPageFinished: (_) {
              if (mounted && generation == _generation) _stage('page-finished');
            },
            onNavigationRequest: (request) {
              // Keep the JS bridge on our generated page. Attribution links open externally.
              final uri = Uri.tryParse(request.url);
              if (request.url == 'https://autisense.invalid/' ||
                  request.url == 'about:blank') {
                return NavigationDecision.navigate;
              }
              if (request.isMainFrame &&
                  uri?.scheme == 'https' &&
                  (uri!.host == 'www.google.com' ||
                      uri.host == 'maps.google.com' ||
                      uri.host == 'policies.google.com')) {
                unawaited(ReferralLinks.open(uri).catchError((Object _) {}));
              }
              return NavigationDecision.prevent;
            },
            onWebResourceError: (error) {
              if (error.isForMainFrame == true) _fail(generation);
            },
          ),
        ),
      );
      // Escaping '<' prevents even a malformed local value ending the script element.
      final html = template.replaceFirst(
        '__AUTISENSE_CONFIG__',
        jsonEncode(settings).replaceAll('<', r'\u003c'),
      );
      if (!valid()) return;
      setState(() {});
      await step(
        controller.loadHtmlString(html, baseUrl: 'https://autisense.invalid/'),
      );
      if (!mounted || generation != _generation || _failed) return;
      setState(() => _controller = controller);
      _update();
    } catch (_) {
      _fail(generation, 'setup');
    }
  }

  void _fail(int generation, [String stage = 'webview']) {
    if (!mounted || generation != _generation || _failed) return;
    _deadline?.cancel();
    _generation++;
    _releaseController();
    if (kDebugMode) {
      debugPrint(
        '[referral-map] Failed ($stage): ${_timing.elapsedMilliseconds} ms',
      );
    }
    setState(() {
      _failed = true;
      _ready = false;
      _controller = null;
    });
  }

  void _releaseController() {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    // Removing WebViewWidget disposes the platform view. Best-effort shutdown
    // is bounded and never awaited by navigation; stale callbacks are invalid.
    unawaited(() async {
      for (final action in <Future<void> Function()>[
        () => controller.runJavaScript('window.stop();'),
        () => controller.removeJavaScriptChannel('AutiSenseMap'),
        () => controller.loadRequest(Uri.parse('about:blank')),
      ]) {
        try {
          await action().timeout(const Duration(seconds: 2));
        } catch (_) {
          // A stalled/destroyed platform view must not hold up its owner.
        }
      }
    }());
  }

  void _stage(String stage) {
    if (kDebugMode) {
      debugPrint('[referral-map] $stage: ${_timing.elapsedMilliseconds} ms');
    }
  }

  Future<void> _update() async {
    final generation = _generation;
    if (!_ready || _controller == null) return;
    try {
      await _controller!
          .runJavaScript(
            'window.updateScene(${jsonEncode(widget.scene.toMap())});',
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      _fail(generation, 'scene-bridge');
    }
  }

  @override
  void didUpdateWidget(ReferralMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (jsonEncode(oldWidget.scene.toMap()) !=
        jsonEncode(widget.scene.toMap())) {
      _update();
    }
  }

  @override
  void dispose() {
    _generation++;
    _deadline?.cancel();
    _releaseController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(
      height: _failed ? null : 300,
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: _failed
            ? Center(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.map_outlined, size: 32),
                        const AppText(
                          'Interactive map is temporarily unavailable.',
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _load();
                            });
                          },
                          child: const AppText('Try Again'),
                        ),
                        if (widget.onExternal != null)
                          TextButton(
                            onPressed: widget.onExternal,
                            child: const AppText('Open in Google Maps'),
                          ),
                      ],
                    ),
                  ),
                ),
              )
            : Stack(
                children: [
                  if (_controller != null)
                    WebViewWidget(
                      controller: _controller!,
                      gestureRecognizers: {
                        Factory<OneSequenceGestureRecognizer>(
                          () => EagerGestureRecognizer(),
                        ),
                      },
                    ),
                  if (!_ready) const Center(child: CircularProgressIndicator()),
                ],
              ),
      ),
    ),
  );
}
