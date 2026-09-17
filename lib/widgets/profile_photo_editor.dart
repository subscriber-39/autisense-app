import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/l10n/app_localizations.dart';
import '../services/local_child_photos.dart';

class ProfilePhotoEditor extends StatefulWidget {
  const ProfilePhotoEditor({
    super.key,
    required this.value,
    required this.onChanged,
    required this.isAuthorized,
    this.picker,
    this.enabled = true,
  });
  final Uint8List? value;
  final ValueChanged<Uint8List?> onChanged;
  final bool Function() isAuthorized;
  final ProfilePhotoPicker? picker;
  final bool enabled;
  @override
  State<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends State<ProfilePhotoEditor> {
  late final picker = widget.picker ?? ProfilePhotoPicker();
  bool busy = false;
  String? error;
  Future<void> choose(ImageSource source) async {
    if (!widget.isAuthorized()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final bytes = await picker.pick(source);
      if (mounted && widget.isAuthorized() && bytes != null) {
        widget.onChanged(bytes);
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ProfilePhotoException ? e.message : 'Unable to open photos. Please try again or continue without a photo.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const AppText('Profile photo (optional)'),
      const SizedBox(height: 8),
      Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundImage: widget.value == null
                ? null
                : MemoryImage(widget.value!),
            child: widget.value == null
                ? const Icon(Icons.child_care_rounded)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AppText(
              'Stored on this device only. Never used for screening.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: busy || !widget.enabled
                ? null
                : () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    builder: (sheet) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.photo_library_outlined),
                            title: const AppText('Choose from gallery'),
                            onTap: () {
                              Navigator.pop(sheet);
                              choose(ImageSource.gallery);
                            },
                          ),
                          if (picker.cameraSupported)
                            ListTile(
                              leading: const Icon(Icons.camera_alt_outlined),
                              title: const AppText('Take photo'),
                              onTap: () {
                                Navigator.pop(sheet);
                                choose(ImageSource.camera);
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: AppText(
              widget.value == null ? 'Add profile photo' : 'Change photo',
            ),
          ),
          if (widget.value != null)
            TextButton(
              onPressed: busy || !widget.enabled
                  ? null
                  : () => widget.onChanged(null),
              child: const AppText('Remove photo'),
            ),
        ],
      ),
      if (busy) const LinearProgressIndicator(),
      if (error != null) AppText(error!),
    ],
  );
}
