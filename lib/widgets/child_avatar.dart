import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../core/l10n/app_localizations.dart';
import 'profile_photo_editor.dart';

class ChildAvatar extends StatelessWidget {
  const ChildAvatar({super.key, required this.childId, this.radius = 22});
  final String childId;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final owner = app.user?.uid;
    return ListenableBuilder(
      listenable: app.photos,
      builder: (context, _) => FutureBuilder<Uint8List?>(
        // Replacing the FutureBuilder prevents a previous child's image being
        // retained while the next file loads (including account switches).
        key: ValueKey('$owner/$childId'),
        future: owner == null ? null : app.photos.read(owner, childId),
        builder: (context, snapshot) => CircleAvatar(
          radius: radius,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          backgroundImage: snapshot.hasData
              ? MemoryImage(snapshot.data!)
              : null,
          child: snapshot.hasData
              ? null
              : Icon(
                  Icons.child_care_rounded,
                  color: Theme.of(context).colorScheme.primary,
                  size: radius,
                ),
        ),
      ),
    );
  }
}

class ChildPhotoScreen extends StatefulWidget {
  const ChildPhotoScreen({
    super.key,
    required this.childId,
    required this.owner,
  });
  final String childId, owner;
  @override
  State<ChildPhotoScreen> createState() => _ChildPhotoScreenState();
}

class _ChildPhotoScreenState extends State<ChildPhotoScreen> {
  Uint8List? photo;
  bool loaded = false, busy = false;
  String? error;
  bool authorized(AppState app) =>
      app.user?.uid == widget.owner &&
      app.children.any(
        (child) => child.id == widget.childId && child.parentId == widget.owner,
      );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (loaded) return;
    loaded = true;
    final app = AppScope.of(context);
    busy = true;
    app.photos
        .read(widget.owner, widget.childId)
        .then((value) {
          if (mounted && authorized(app)) {
            setState(() {
              photo = value;
              busy = false;
            });
          }
        })
        .catchError((Object _) {
          if (mounted) {
            setState(() {
              busy = false;
              error = 'Unable to load this photo. Please try again.';
            });
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const AppText('Profile photo (optional)')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            ProfilePhotoEditor(
              value: photo,
              enabled: !busy && authorized(app),
              isAuthorized: () => authorized(app),
              onChanged: (value) => setState(() => photo = value),
            ),
            if (error != null) AppText(error!),
            FilledButton(
              onPressed: busy || !authorized(app)
                  ? null
                  : () async {
                      setState(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await app.photos.save(
                          widget.owner,
                          widget.childId,
                          photo,
                        );
                        if (context.mounted) Navigator.pop(context);
                      } catch (_) {
                        if (mounted) {
                          setState(() {
                            busy = false;
                            error =
                                'Unable to save this photo. Please try again.';
                          });
                        }
                      }
                    },
              child: const AppText('Save photo'),
            ),
          ],
        ),
      ),
    );
  }
}
