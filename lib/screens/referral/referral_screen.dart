import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/l10n/app_localizations.dart';
import '../../support/services/demo_places_service.dart';
import '../../support/services/referral_service.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import 'referral_map.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({
    super.key,
    this.places,
    this.location,
    this.config = const ReferralMapsConfig(),
    this.mapBuilder,
    this.openLink = ReferralLinks.open,
    this.active = true,
    this.openSettings = Geolocator.openAppSettings,
  });
  final PlacesService? places;
  final ReferralLocationService? location;
  final ReferralMapsConfig config;
  final ReferralMapBuilder? mapBuilder;
  final Future<void> Function(Uri) openLink;
  final Future<bool> Function() openSettings;
  final bool active;
  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen>
    with WidgetsBindingObserver {
  bool _mapOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(ReferralScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) _mapOpen = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _mapOpen) {
      setState(() => _mapOpen = false);
    }
  }

  final area = TextEditingController();
  late final location = widget.location ?? DeviceReferralLocation();
  DemoPlacesService? _demo;
  PlacesService get places =>
      widget.places ??
      (_demo ??= DemoPlacesService(
        config: widget.config,
        language: Localizations.localeOf(context).languageCode,
      ));
  Position? position;
  List<Specialist> results = [];
  bool busy = false, searched = false, locating = false, settingsNeeded = false;
  String? error, locationMessage, selected;
  String specialty = referralSearchIntents.first;
  int _searchEpoch = 0, _locationEpoch = 0;
  final _cards = <String, GlobalKey>{};
  String? _language;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (_language != language) {
      _language = language;
      _searchEpoch++;
      busy = false;
      _demo?.dispose();
      _demo = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchEpoch++;
    _locationEpoch++;
    area.dispose();
    _demo?.dispose();
    super.dispose();
  }

  void _invalidate() {
    _searchEpoch++;
    _locationEpoch++;
    setState(() {
      busy = false;
      locating = false;
      results = [];
      selected = null;
      searched = false;
      error = null;
    });
  }

  Future<void> search() async {
    if (busy) return;
    if (area.text.trim().isEmpty && position == null) {
      setState(() => error = 'Enter a city/area or choose current location.');
      return;
    }
    final epoch = ++_searchEpoch;
    setState(() {
      busy = true;
      error = null;
      results = [];
      selected = null;
      searched = false;
    });
    try {
      final found = await places
          .search(area.text.trim(), specialty, 10, 0, location: position)
          .timeout(const Duration(seconds: 18));
      if (!mounted || epoch != _searchEpoch) return;
      setState(() {
        results = found;
        searched = true;
        _cards.clear();
      });
    } catch (e) {
      if (!mounted || epoch != _searchEpoch) return;
      setState(
        () => error = e is ReferralSearchException
            ? switch (e.reason) {
                ReferralFailure.invalidKey => 'Map search could not authorize this review key. Use external Maps or check the local configuration.',
                ReferralFailure.quota => 'Review search quota is exhausted. Try later or use external Google Maps.',
                ReferralFailure.unavailable =>
                  'In-app search is not configured. Use external Google Maps.',
                _ =>
                  'Search could not finish. Retry or use external Google Maps.',
              }
            : 'Search could not finish. Retry or use external Google Maps.',
      );
    } finally {
      if (mounted && epoch == _searchEpoch) setState(() => busy = false);
    }
  }

  Future<void> locate() async {
    if (locating) return;
    final epoch = ++_locationEpoch;
    setState(() {
      locating = true;
      locationMessage = null;
      settingsNeeded = false;
    });
    try {
      final found = await location.locate().timeout(
        const Duration(seconds: 15),
      );
      if (!mounted || epoch != _locationEpoch) return;
      _invalidate();
      setState(() {
        position = found;
        area.clear();
      });
      await search();
    } catch (e) {
      if (!mounted || epoch != _locationEpoch) return;
      setState(() {
        final reason = e is ReferralLocationException
            ? e.reason
            : e is TimeoutException
            ? ReferralLocationFailure.timeout
            : ReferralLocationFailure.denied;
        settingsNeeded = reason == ReferralLocationFailure.permanentlyDenied;
        locationMessage = switch (reason) {
          ReferralLocationFailure.disabled =>
            'Location is off. Enter a city or area instead.',
          ReferralLocationFailure.permanentlyDenied => 'Location permission is blocked. Enable it in Settings, or enter a city or area.',
          ReferralLocationFailure.timeout => 'Location could not be obtained in time. Enter a city or area instead.',
          ReferralLocationFailure.denied => 'Location permission was not granted. Enter a city or area instead.',
        };
      });
    } finally {
      if (mounted && epoch == _locationEpoch) setState(() => locating = false);
    }
  }

  Future<void> open(Uri uri) async {
    try {
      await widget.openLink(uri);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'No compatible app could open this link.');
      }
    }
  }

  void externalSearch() {
    final query = area.text.trim().isNotEmpty
        ? area.text.trim()
        : position == null
        ? ''
        : '${position!.latitude},${position!.longitude}';
    if (query.isEmpty) {
      setState(() => error = 'Enter a city/area first.');
      return;
    }
    unawaited(open(ReferralLinks.manual(query, specialty)));
  }

  void select(String id, {bool fromMap = false}) {
    if (!results.any((p) => p.placeId == id)) return;
    setState(() => selected = id);
    final cardContext = _cards[id]?.currentContext;
    if (fromMap && cardContext != null) {
      Scrollable.ensureVisible(
        cardContext,
        alignment: .4,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scene = ReferralMapScene(
      places: results,
      position: position,
      selected: selected,
    );
    final scheme = Theme.of(context).colorScheme;
    return ScreenContent(
      children: [
        AppText(
          'Nearby referral options',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const AppText(
          'Search local services. A search match does not verify clinical qualifications or autism specialization. Confirm suitability directly.',
        ),
        if (widget.config.mode == MapsMode.demo) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: AppText('Explore nearby services with Google Maps.'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: area,
          maxLength: 160,
          decoration: InputDecoration(
            labelText: context.tr('City, area or referral query'),
            prefixIcon: const Icon(Icons.search),
          ),
          onChanged: (_) {
            _invalidate();
            setState(() => position = null);
          },
          onSubmitted: (_) => search(),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: locating ? null : locate,
            icon: locating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: const AppText('Use current location'),
          ),
        ),
        if (locationMessage != null)
          InfoCard(
            title: 'Location',
            message: locationMessage!,
            child: settingsNeeded
                ? TextButton(
                    onPressed: () async {
                      try {
                        if (!await widget.openSettings() && mounted) {
                          setState(
                            () => error =
                                'No compatible app could open this link.',
                          );
                        }
                      } catch (_) {
                        if (mounted) {
                          setState(
                            () => error =
                                'No compatible app could open this link.',
                          );
                        }
                      }
                    },
                    child: const AppText('Open Settings'),
                  )
                : null,
          ),
        if (position != null)
          const AppText(
            'Location selected for this search. It is not stored in your child’s record.',
          ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final intent in referralSearchIntents)
                ChoiceChip(
                  showCheckmark: false,
                  label: ConstrainedBox(
                    // Reserve chip padding before measuring wrapped label height.
                    constraints: BoxConstraints(
                      maxWidth: (constraints.maxWidth - 80).clamp(1, 680),
                    ),
                    child: AppText(
                      intent,
                      softWrap: true,
                      maxLines: 10,
                      overflow: TextOverflow.visible,
                    ),
                  ),
                  selected: specialty == intent,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) {
                    _invalidate();
                    setState(() => specialty = intent);
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Find nearby options',
          loading: busy,
          onPressed: search,
        ),
        TextButton.icon(
          onPressed: externalSearch,
          icon: const Icon(Icons.open_in_new),
          label: const AppText('Search in external Google Maps'),
        ),
        if (!places.configured)
          const InfoCard(
            title: 'In-app map search unavailable',
            message:
                'In-app search is not configured. Use external Google Maps.',
          ),
        if (error != null)
          InfoCard(
            title: 'Search unavailable',
            message: error!,
            child: TextButton(
              onPressed: busy ? null : search,
              child: const AppText('Retry'),
            ),
          ),
        const SizedBox(height: 16),
        if (widget.active && widget.config.mode == MapsMode.demo) ...[
          TextButton.icon(
            onPressed: () => setState(() => _mapOpen = !_mapOpen),
            icon: Icon(_mapOpen ? Icons.close : Icons.map_outlined),
            label: AppText(_mapOpen ? 'Close map' : 'View Interactive Map'),
          ),
        ],
        if (_mapOpen && widget.active && widget.config.mode == MapsMode.demo)
          widget.mapBuilder?.call(
                context,
                scene,
                (id) => select(id, fromMap: true),
              ) ??
              ReferralMap(
                key: const ValueKey('referral-map'),
                config: widget.config,
                scene: scene,
                onSelect: (id) => select(id, fromMap: true),
                onExternal: externalSearch,
              ),
        if (searched && results.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: InfoCard(
              title: 'No matching places',
              message: 'Try a different category or city. No providers were added to these results.',
            ),
          ),
        if (results.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text(
            'Google Maps',
            style: TextStyle(fontWeight: FontWeight.w600),
            textDirection: TextDirection.ltr,
          ),
          const AppText(
            'Place information from Google Maps. Results are not endorsements.',
          ),
          const SizedBox(height: 8),
        ],
        for (final place in results)
          Padding(
            key: _cards.putIfAbsent(place.placeId, GlobalKey.new),
            padding: const EdgeInsets.only(bottom: 12),
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              decoration: BoxDecoration(
                color: selected == place.placeId
                    ? scheme.primaryContainer
                    : scheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected == place.placeId
                      ? scheme.primary
                      : scheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    selected: selected == place.placeId,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => select(place.placeId),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Google's names/addresses are displayed verbatim, never run through our catalog.
                            Text(
                              place.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (place.address.isNotEmpty) Text(place.address),
                            if (place.distanceKm != null)
                              AppText(
                                'Approx. ${place.distanceKm!.toStringAsFixed(1)} km straight-line distance',
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 8),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: () =>
                              open(ReferralLinks.directions(place)),
                          icon: const Icon(Icons.directions_outlined),
                          label: const AppText('Directions'),
                        ),
                        if (ReferralLinks.phone(place) case final Uri phone)
                          TextButton.icon(
                            onPressed: () => open(phone),
                            icon: const Icon(Icons.call_outlined),
                            label: const AppText('Call'),
                          ),
                        for (final a in place.attributions)
                          if (a['provider'] is String)
                            TextButton(
                              onPressed: () {
                                final uri = Uri.tryParse(
                                  a['providerUri'] as String? ?? '',
                                );
                                if (uri?.scheme == 'https') open(uri!);
                              },
                              child: Text(a['provider'] as String),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
