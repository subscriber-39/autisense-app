import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/support_models.dart';

abstract interface class ExerciseContentService {
  Future<List<List<ExerciseItem>>> schedule(int phase);
  String get version;
}

class DevelopmentExerciseContentService implements ExerciseContentService {
  const DevelopmentExerciseContentService();
  @override
  String get version => 'development-v1';
  @override
  Future<List<List<ExerciseItem>>> schedule(int phase) async => List.generate(
    15,
    (day) => [
      for (var i = 0; i < 4; i++)
        ExerciseItem(
          id: 'exercise-${i + 1}',
          title:
              'Demo ${['communication', 'movement', 'matching', 'shared play'][i]} activity',
          domain: [
            'Speech and Language',
            'Motor Skills',
            'Cognitive Activities',
            'Social Interaction',
          ][i],
          description: 'Development placeholder only. Approved instructions and video have not been supplied. Do not use this card as therapy guidance.',
          minutes: 5,
        ),
    ],
  );
}

class FirestoreExerciseContentService implements ExerciseContentService {
  FirestoreExerciseContentService(this.child);
  final DocumentReference<Map<String, dynamic>> child;
  String _version = '';
  @override
  String get version => _version;
  @override
  Future<List<List<ExerciseItem>>> schedule(int phase) async {
    final doc = await child
        .collection('exercise_content')
        .doc('phase-$phase')
        .get(const GetOptions(source: Source.server));
    if (!doc.exists) throw StateError('Exercise content is not installed.');
    final d = doc.data()!;
    if (d['approved'] != true) {
      throw StateError('Exercise content is awaiting review.');
    }
    _version = d['version'] as String;
    final days = List.generate(
      15,
      (i) => (d['days']['${i + 1}'] as List)
          .map((e) => ExerciseItem.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
    if (_version.isEmpty ||
        days.length != 15 ||
        days.any(
          (items) =>
              items.length < 2 ||
              items.length > 4 ||
              items.map((e) => e.id).toSet().length != items.length ||
              items.any(
                (e) =>
                    e.development ||
                    e.title.isEmpty ||
                    e.id.contains('/') ||
                    !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(e.id) ||
                    e.minutes <= 0 ||
                    (e.videoUrl != null &&
                        Uri.tryParse(e.videoUrl!)?.scheme != 'https'),
              ),
        )) {
      throw StateError('Exercise content configuration is invalid.');
    }
    return days;
  }
}
