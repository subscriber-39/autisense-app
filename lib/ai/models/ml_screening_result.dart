import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/model_dates.dart';
import '../../models/screening_question.dart';
import '../../data/screening_questions.dart';
import 'domain_models.dart';
import 'ai_errors.dart';

const severityLabels = ['No ASD Indicators', 'Mild', 'Moderate', 'Severe'];

class MLScreeningResult {
  const MLScreeningResult({
    required this.sessionId,
    required this.childId,
    required this.parentId,
    required this.modelName,
    required this.modelVersion,
    required this.predictedSeverity,
    required this.createdAt,
    required this.isDevelopmentResult,
    required this.questionnaireVersion,
    required this.metadataVersion,
    this.confidenceScore,
    this.developmentScore,
    this.id = 'questionnaire',
    this.confidenceInterpretation = 'not-provided',
    this.domains = const {},
  });
  final String id,
      sessionId,
      childId,
      parentId,
      modelName,
      modelVersion,
      predictedSeverity,
      questionnaireVersion,
      metadataVersion,
      confidenceInterpretation;
  final bool isDevelopmentResult;
  final double? confidenceScore;
  final int? developmentScore;
  final DateTime createdAt;
  final Map<ScreeningDomain, DomainPrediction> domains;
  bool get isDomainML =>
      domains.length == 4 &&
      !isDevelopmentResult &&
      questionnaireVersion == ScreeningQuestions.version;
  bool get referralRecommended =>
      isDomainML && domains.values.any((d) => d.predictedClass == 'Severe');
  factory MLScreeningResult.domainResult({
    required String sessionId,
    required String childId,
    required String parentId,
    required DateTime createdAt,
    required Map<ScreeningDomain, DomainPrediction> domains,
  }) {
    if (domains.length != 4 ||
        ScreeningDomain.values.any((d) => domains[d]?.domain != d)) {
      throw const ModelConfigurationException();
    }
    return MLScreeningResult(
      sessionId: sessionId,
      childId: childId,
      parentId: parentId,
      createdAt: createdAt,
      modelName: '',
      modelVersion: '',
      predictedSeverity: '',
      isDevelopmentResult: false,
      questionnaireVersion: ScreeningQuestions.version,
      metadataVersion: DomainModels.sessionMethod,
      domains: Map.unmodifiable(domains),
    );
  }
  Map<String, dynamic> toMap() => isDomainML
      ? {
          'id': id,
          'sessionId': sessionId,
          'childId': childId,
          'parentId': parentId,
          'createdAt': Timestamp.fromDate(createdAt),
          'questionnaireVersion': questionnaireVersion,
          'resultMethod': DomainModels.resultMethod,
          'domains': {
            for (final entry in domains.entries)
              entry.key.name: entry.value.toMap(),
          },
        }
      : {
          'id': id,
          'sessionId': sessionId,
          'childId': childId,
          'parentId': parentId,
          'modelName': modelName,
          'modelVersion': modelVersion,
          'predictedSeverity': predictedSeverity,
          'confidenceScore': confidenceScore,
          'isDevelopmentResult': isDevelopmentResult,
          'createdAt': Timestamp.fromDate(createdAt),
          'questionnaireVersion': questionnaireVersion,
          'metadataVersion': metadataVersion,
          'confidenceInterpretation': confidenceInterpretation,
          'developmentScore': developmentScore,
        };
  factory MLScreeningResult.fromMap(Map<String, dynamic> d) {
    if (d['resultMethod'] == DomainModels.resultMethod) {
      if (d['questionnaireVersion'] != ScreeningQuestions.version ||
          d['domains'] is! Map ||
          (d['domains'] as Map).length != 4 ||
          d['id'] != 'questionnaire') {
        throw const ModelConfigurationException();
      }
      return MLScreeningResult.domainResult(
        sessionId: d['sessionId'] as String,
        childId: d['childId'] as String,
        parentId: d['parentId'] as String,
        createdAt: modelDate(d['createdAt']),
        domains: {
          for (final domain in ScreeningDomain.values)
            domain: DomainPrediction.fromMap(
              domain,
              Map<String, dynamic>.from(
                (d['domains'] as Map)[domain.name] as Map,
              ),
            ),
        },
      );
    }
    return MLScreeningResult(
      id: d['id'] as String,
      sessionId: d['sessionId'] as String,
      childId: d['childId'] as String,
      parentId: d['parentId'] as String,
      modelName: d['modelName'] as String,
      modelVersion: d['modelVersion'] as String,
      predictedSeverity: d['predictedSeverity'] as String,
      confidenceScore: (d['confidenceScore'] as num?)?.toDouble(),
      isDevelopmentResult: d['isDevelopmentResult'] as bool,
      createdAt: modelDate(d['createdAt']),
      questionnaireVersion: d['questionnaireVersion'] as String,
      metadataVersion: d['metadataVersion'] as String,
      confidenceInterpretation: d['confidenceInterpretation'] as String,
      developmentScore: d['developmentScore'] as int?,
    );
  }
}
