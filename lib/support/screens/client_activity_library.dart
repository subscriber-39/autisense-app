import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../../state/app_state.dart';
import '../../widgets/info_card.dart';
import '../../core/l10n/app_localizations.dart';
import '../services/client_activity_catalog.dart';
import '../models/activity_guidance.dart';
import '../widgets/activity_guidance_view.dart';

class ClientActivityLibrary extends StatefulWidget {
  const ClientActivityLibrary({super.key, this.catalogLoader});
  final Future<List<Map<String, dynamic>>> Function()? catalogLoader;
  @override
  State<ClientActivityLibrary> createState() => _ClientActivityLibraryState();
}

class _ClientActivityLibraryState extends State<ClientActivityLibrary> {
  late Future<List<Map<String, dynamic>>> request;
  @override
  void initState() {
    super.initState();
    request = load();
  }

  Future<List<Map<String, dynamic>>> load() =>
      widget.catalogLoader?.call() ?? ClientActivityCatalog.load();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Activity library')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: request,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppText('Activities could not load. Please try again.'),
                TextButton(
                  onPressed: () => setState(() {
                    request = load();
                  }),
                  child: const AppText('Retry'),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final activities = snapshot.data!;
        return ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: AppText(
                'Optional, supervised activities. Follow your child’s choices; pause or stop if uncomfortable. Supplied guidance is in English.',
              ),
            ),
            for (final item in activities)
              ListTile(
                leading: Icon(
                  item['videoAsset'] == null
                      ? Icons.menu_book
                      : Icons.play_circle_outline,
                ),
                title: Text(
                  item['title'],
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${activityDomainLabel(item['domain'])} • Q${item['question']}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                onTap: () {
                  final app = AppScope.of(context);
                  final child = app.selectedChild;
                  if (child == null) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ClientActivityDetail(
                        item: item,
                        owner: '${app.user?.uid}/${child.id}',
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    ),
  );
}

class ClientActivityDetail extends StatefulWidget {
  const ClientActivityDetail({
    super.key,
    required this.item,
    required this.owner,
    this.participationLoader,
    this.participationSaver,
    this.participationReadOnly = false,
  });
  final Map<String, dynamic> item;
  final String owner;
  final Future<Map<String, dynamic>?> Function()? participationLoader;
  final Future<void> Function(String status, String comfort, String notes)?
  participationSaver;
  final bool participationReadOnly;
  @override
  State<ClientActivityDetail> createState() => _ClientActivityDetailState();
}

class _ClientActivityDetailState extends State<ClientActivityDetail>
    with WidgetsBindingObserver {
  VideoPlayerController? player;
  String? error, videoError;
  bool loading = false, saving = false, restoring = true, routineSaved = false;
  String participation = 'Offered', comfort = 'Uncertain';
  final notes = TextEditingController();
  File? record;
  final participationKey = GlobalKey();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadRecord();
    if (widget.item['videoAsset'] != null) loadVideo();
  }

  Future<void> loadRecord() async {
    try {
      if (widget.participationLoader != null) {
        final d = await widget.participationLoader!();
        if (mounted && d != null) {
          setState(() {
            participation = d['participation'];
            comfort = d['comfort'];
            notes.text = d['notes'];
          });
        }
        return;
      }
      final dir = await getApplicationSupportDirectory();
      final key = sha256.convert(
        utf8.encode('${widget.owner}/${widget.item['id']}'),
      );
      record = File('${dir.path}/activity-$key.json');
      if (await record!.exists()) {
        final d = jsonDecode(await record!.readAsString());
        if (mounted) {
          setState(() {
            participation = d['participation'];
            comfort = d['comfort'];
            notes.text = d['notes'];
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Activity record could not be restored.');
      }
    } finally {
      if (mounted) setState(() => restoring = false);
    }
  }

  Future<void> loadVideo() async {
    setState(() {
      loading = true;
      videoError = null;
    });
    await player?.dispose();
    final next = VideoPlayerController.asset(widget.item['videoAsset']);
    player = next;
    try {
      await next.initialize().timeout(const Duration(seconds: 20));
      if (mounted) setState(() => loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          videoError = 'Video unavailable. Written guidance remains available.';
        });
      }
    }
  }

  Future<void> save() async {
    if (saving || restoring) return;
    if (widget.participationSaver != null && participation == 'Offered') {
      setState(
        () => error = 'Choose Participated, Declined, Stopped early or Skipped to record a final response.',
      );
      return;
    }
    setState(() => saving = true);
    try {
      if (widget.participationReadOnly) {
        throw StateError('This day is read-only');
      }
      if (widget.participationSaver != null) {
        await widget.participationSaver!(participation, comfort, notes.text);
        final saved = await widget.participationLoader?.call();
        if (saved == null ||
            saved['participation'] != participation ||
            saved['comfort'] != comfort ||
            saved['notes'] != notes.text) {
          throw StateError('Participation readback did not match');
        }
        if (mounted) {
          setState(() {
            routineSaved = true;
            error = null;
          });
          Navigator.pop(context, true);
        }
        return;
      }
      if (record == null) throw StateError('Storage unavailable');
      final file = File('${record!.path}.tmp');
      await file.writeAsString(
        jsonEncode({
          'participation': participation,
          'comfort': comfort,
          'notes': notes.text,
          'updatedAt': DateTime.now().toIso8601String(),
        }),
        flush: true,
      );
      await file.rename(record!.path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('Saved on this device')),
        );
      }
    } catch (exception) {
      debugPrint(
        '[routine] Participation save/readback failed: ${exception.runtimeType}',
      );
      if (mounted) {
        setState(() => error = 'Participation could not save. Please retry.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) player?.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    player?.dispose();
    notes.dispose();
    super.dispose();
  }

  String videoTime(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = value.inHours;
    return hours == 0
        ? '$minutes:$seconds'
        : '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
  }

  Future<void> openFullscreen(VideoPlayerController p) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _ActivityFullscreenVideo(controller: p, controls: controls),
      ),
    );
    await p.pause();
  }

  Widget controls(VideoPlayerController p, {bool fullscreen = false}) =>
      ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: p,
        builder: (context, v, _) {
          final surface = AspectRatio(
            aspectRatio: v.aspectRatio == 0 ? 16 / 9 : v.aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: [
                ColoredBox(color: Colors.black, child: VideoPlayer(p)),
                if (v.isBuffering)
                  const Center(child: CircularProgressIndicator()),
                Center(
                  child: IconButton.filledTonal(
                    key: const ValueKey('activity-video-play-pause'),
                    iconSize: 42,
                    tooltip: v.isPlaying ? 'Pause video' : 'Play video',
                    onPressed: () => v.isPlaying ? p.pause() : p.play(),
                    icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
                  ),
                ),
              ],
            ),
          );
          return Column(
            mainAxisSize: fullscreen ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (fullscreen)
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: surface,
                    ),
                  ),
                )
              else
                surface,
              VideoProgressIndicator(
                p,
                key: const ValueKey('activity-video-progress'),
                allowScrubbing: true,
                padding: const EdgeInsets.all(16),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${videoTime(v.position)} / ${videoTime(v.duration)}',
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('activity-video-replay'),
                    onPressed: () async {
                      await p.seekTo(Duration.zero);
                      await p.play();
                    },
                    child: const AppText('Replay'),
                  ),
                  if (!fullscreen)
                    IconButton(
                      key: const ValueKey('activity-video-fullscreen'),
                      tooltip: 'Fullscreen',
                      onPressed: () => openFullscreen(p),
                      icon: const Icon(Icons.fullscreen),
                    ),
                ],
              ),
            ],
          );
        },
      );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.item['title'],
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    ),
    body: ScreenContent(
      children: [
        Text(
          '${activityDomainLabel(widget.item['domain'])} • Q${widget.item['question']}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (restoring)
          const LinearProgressIndicator(
            key: ValueKey('restoring-participation'),
          ),
        if (loading) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        if (videoError != null) ...[
          Text(videoError!),
          TextButton.icon(
            onPressed: loading ? null : loadVideo,
            icon: const Icon(Icons.refresh),
            label: const AppText('Retry video'),
          ),
        ],
        if (widget.participationSaver != null && !widget.participationReadOnly)
          FilledButton.tonalIcon(
            icon: const Icon(Icons.edit_note),
            label: const AppText('Record participation'),
            onPressed: restoring
                ? null
                : () => Scrollable.ensureVisible(
                    participationKey.currentContext!,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    alignment: 0,
                  ),
          ),
        if (player?.value.isInitialized == true) controls(player!),
        ActivityGuidanceView(
          guidance: ActivityGuidance.fromActivity(widget.item),
        ),
        SizedBox(key: participationKey, height: 16),
        AppText(
          'Participation',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        Wrap(
          children: [
            for (final value in [
              if (widget.participationSaver == null) 'Offered',
              'Participated',
              'Declined',
              'Stopped early',
              if (widget.participationSaver != null) 'Skipped',
            ])
              ChoiceChip(
                label: AppText(value),
                selected: participation == value,
                onSelected: widget.participationReadOnly
                    ? null
                    : (_) => setState(() {
                        participation = value;
                        routineSaved = false;
                      }),
              ),
          ],
        ),
        AppText(
          'Comfort',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        Wrap(
          children: [
            for (final value in ['Comfortable', 'Uncertain', 'Distressed'])
              ChoiceChip(
                label: AppText(value),
                selected: comfort == value,
                onSelected: widget.participationReadOnly
                    ? null
                    : (_) => setState(() {
                        comfort = value;
                        routineSaved = false;
                      }),
              ),
          ],
        ),
        TextField(
          enabled: !restoring && !widget.participationReadOnly,
          controller: notes,
          onChanged: (_) {
            if (routineSaved) setState(() => routineSaved = false);
          },
          maxLength: 2000,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Optional notes'),
        ),
        const AppText(
          'Private participation notes are stored on this device for this child. Declining does not reduce any score.',
        ),
        if (routineSaved) const AppText('Saved on this device'),
        FilledButton(
          onPressed:
              saving ||
                  restoring ||
                  widget.participationReadOnly ||
                  (widget.participationSaver != null &&
                      participation == 'Offered')
              ? null
              : save,
          child: AppText(saving ? 'Saving...' : 'Save participation'),
        ),
      ],
    ),
  );
}

class _ActivityFullscreenVideo extends StatefulWidget {
  const _ActivityFullscreenVideo({
    required this.controller,
    required this.controls,
  });
  final VideoPlayerController controller;
  final Widget Function(VideoPlayerController, {bool fullscreen}) controls;

  @override
  State<_ActivityFullscreenVideo> createState() =>
      _ActivityFullscreenVideoState();
}

class _ActivityFullscreenVideoState extends State<_ActivityFullscreenVideo> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    widget.controller.pause();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (_, result) => widget.controller.pause(),
    child: Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const AppText('Supporting video'),
      ),
      body: SafeArea(
        child: SizedBox.expand(
          child: widget.controls(widget.controller, fullscreen: true),
        ),
      ),
    ),
  );
}
