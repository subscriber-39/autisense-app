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

class ClientActivityLibrary extends StatelessWidget {
  const ClientActivityLibrary({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Activity library')),
    body: FutureBuilder<String>(
      future: rootBundle.loadString('assets/exercises/catalog.json'),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: AppText(
              'Activities could not load. Please reopen the library.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final activities = (jsonDecode(snapshot.data!)['activities'] as List)
            .cast<Map<String, dynamic>>();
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
                title: Text(item['title']),
                subtitle: Text('${item['domain']} · Q${item['question']}'),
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
  });
  final Map<String, dynamic> item;
  final String owner;
  @override
  State<ClientActivityDetail> createState() => _ClientActivityDetailState();
}

class _ClientActivityDetailState extends State<ClientActivityDetail>
    with WidgetsBindingObserver {
  VideoPlayerController? player;
  String? error;
  bool loading = false, saving = false, restoring = true;
  String participation = 'Offered', comfort = 'Uncertain';
  final notes = TextEditingController();
  File? record;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadRecord();
    if (widget.item['videoAsset'] != null) loadVideo();
  }

  Future<void> loadRecord() async {
    try {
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
    setState(() => loading = true);
    final next = VideoPlayerController.asset(widget.item['videoAsset']);
    player = next;
    try {
      await next.initialize().timeout(const Duration(seconds: 20));
      if (mounted) setState(() => loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'Video unavailable. Written guidance remains available.';
        });
      }
    }
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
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
    } catch (_) {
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

  Widget controls(VideoPlayerController p, {bool fullscreen = false}) =>
      ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: p,
        builder: (context, v, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fullscreen)
              SizedBox(
                height: MediaQuery.sizeOf(context).height * .45,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: v.aspectRatio,
                    child: VideoPlayer(p),
                  ),
                ),
              )
            else
              AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(p)),
            VideoProgressIndicator(
              p,
              allowScrubbing: true,
              padding: const EdgeInsets.all(16),
            ),
            Text('${v.position.inSeconds}s / ${v.duration.inSeconds}s'),
            Wrap(
              children: [
                TextButton(
                  onPressed: () => v.isPlaying ? p.pause() : p.play(),
                  child: AppText(v.isPlaying ? 'Pause' : 'Play'),
                ),
                TextButton(
                  onPressed: () async {
                    await p.seekTo(Duration.zero);
                    await p.play();
                  },
                  child: const AppText('Replay'),
                ),
                if (!fullscreen)
                  TextButton(
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const AppText('Video')),
                            body: SingleChildScrollView(
                              child: controls(p, fullscreen: true),
                            ),
                          ),
                        ),
                      );
                      await p.pause();
                    },
                    child: const AppText('Fullscreen'),
                  ),
              ],
            ),
          ],
        ),
      );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.item['title'])),
    body: ScreenContent(
      children: [
        Text('${widget.item['domain']} · Q${widget.item['question']}'),
        if (restoring)
          const LinearProgressIndicator(
            key: ValueKey('restoring-participation'),
          ),
        if (loading) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        if (player?.value.isInitialized == true) controls(player!),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            widget.item['guidance'] ?? 'Client-supplied supporting video. Watch together if your child is interested. Participation is optional.',
          ),
        ),
        const SizedBox(height: 16),
        const AppText('Participation'),
        Wrap(
          children: [
            for (final value in [
              'Offered',
              'Participated',
              'Declined',
              'Stopped early',
            ])
              ChoiceChip(
                label: AppText(value),
                selected: participation == value,
                onSelected: (_) => setState(() => participation = value),
              ),
          ],
        ),
        const AppText('Comfort'),
        Wrap(
          children: [
            for (final value in ['Comfortable', 'Uncertain', 'Distressed'])
              ChoiceChip(
                label: AppText(value),
                selected: comfort == value,
                onSelected: (_) => setState(() => comfort = value),
              ),
          ],
        ),
        TextField(
          enabled: !restoring,
          controller: notes,
          maxLength: 2000,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Optional notes'),
        ),
        const AppText(
          'Private participation notes are stored on this device for this child. Declining does not reduce any score.',
        ),
        FilledButton(
          onPressed: saving || restoring ? null : save,
          child: AppText(saving ? 'Saving...' : 'Save participation'),
        ),
      ],
    ),
  );
}
