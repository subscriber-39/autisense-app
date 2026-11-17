import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../widgets/info_card.dart';
import '../../widgets/primary_button.dart';
import '../screens/client_activity_library.dart';
import '../services/client_activity_catalog.dart';

/// Independent of saved-program/Firebase loading and approval state.
class OfflineActivityEntry extends StatefulWidget {
  const OfflineActivityEntry({super.key, this.catalogLoader});
  final Future<List<Map<String, dynamic>>> Function()? catalogLoader;
  @override
  State<OfflineActivityEntry> createState() => _OfflineActivityEntryState();
}

class _OfflineActivityEntryState extends State<OfflineActivityEntry> {
  late Future<List<Map<String, dynamic>>> request;
  @override
  void initState() {
    super.initState();
    request = load();
  }

  Future<List<Map<String, dynamic>>> load() =>
      widget.catalogLoader?.call() ?? ClientActivityCatalog.load();
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: request,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return InfoCard(
          title: 'Activities could not load',
          message: 'Please try loading the activities on this device again.',
          child: TextButton(
            onPressed: () => setState(() {
              request = load();
            }),
            child: const AppText('Retry activities'),
          ),
        );
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppText(
            '40 optional activities are available offline. Choose an activity that suits your child.',
          ),
          PrimaryButton(
            label: 'Activity library',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ClientActivityLibrary()),
            ),
          ),
        ],
      );
    },
  );
}
