import '../data/screening_questions.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'model_dates.dart';
import 'screening_question.dart';

class ScreeningAnswer {
  const ScreeningAnswer({
    required this.questionNumber,
    required this.domain,
    required this.questionText,
    required this.response,
    required this.answeredAt,
  });
  final int questionNumber;
  final ScreeningDomain domain;
  final String questionText;
  final bool response;
  final DateTime answeredAt;
  Map<String, dynamic> toMap() => {
    'questionNumber': questionNumber,
    'domain': domain.name,
    'questionText': questionText,
    'response': response,
    'answeredAt': Timestamp.fromDate(answeredAt),
  };
  factory ScreeningAnswer.fromMap(Map<String, dynamic> map) => ScreeningAnswer(
    questionNumber: map['questionNumber'] as int,
    domain: ScreeningDomain.values.byName(map['domain'] as String),
    questionText: map['questionText'] as String,
    response: map['response'] as bool,
    answeredAt: modelDate(map['answeredAt']),
  );
}

class ScreeningSession {
  ScreeningSession({
    required this.sessionId,
    required this.childId,
    required this.parentId,
    required this.startedAt,
    this.completedAt,
    this.isComplete = false,
    this.currentQuestionIndex = 0,
    List<ScreeningAnswer> answers = const [],
    this.totalScore,
    this.provisionalSeverity,
    this.questionnaireVersion = ScreeningQuestions.version,
    this.classifierVersion = 'unscored-v1',
  }) : answers = List.unmodifiable(answers);
  final String sessionId,
      childId,
      parentId,
      questionnaireVersion,
      classifierVersion;
  final DateTime startedAt;
  final DateTime? completedAt;
  final bool isComplete;
  final int currentQuestionIndex;
  final List<ScreeningAnswer> answers;
  final int? totalScore;
  final String? provisionalSeverity;
  ScreeningSession copyWith({
    int? currentQuestionIndex,
    List<ScreeningAnswer>? answers,
    bool? isComplete,
    DateTime? completedAt,
    int? totalScore,
    String? provisionalSeverity,
    String? classifierVersion,
  }) => ScreeningSession(
    sessionId: sessionId,
    childId: childId,
    parentId: parentId,
    startedAt: startedAt,
    completedAt: completedAt ?? this.completedAt,
    isComplete: isComplete ?? this.isComplete,
    currentQuestionIndex: currentQuestionIndex ?? this.currentQuestionIndex,
    answers: answers ?? this.answers,
    totalScore: totalScore ?? this.totalScore,
    provisionalSeverity: provisionalSeverity ?? this.provisionalSeverity,
    questionnaireVersion: questionnaireVersion,
    classifierVersion: classifierVersion ?? this.classifierVersion,
  );
  Map<String, dynamic> toMap() => {
    'sessionId': sessionId,
    'childId': childId,
    'parentId': parentId,
    'startedAt': Timestamp.fromDate(startedAt),
    'completedAt': completedAt == null
        ? null
        : Timestamp.fromDate(completedAt!),
    'isComplete': isComplete,
    'currentQuestionIndex': currentQuestionIndex,
    'answers': answers.map((a) => a.toMap()).toList(),
    'totalScore': totalScore,
    'provisionalSeverity': provisionalSeverity,
    'questionnaireVersion': questionnaireVersion,
    'classifierVersion': classifierVersion,
  };
  factory ScreeningSession.fromMap(Map<String, dynamic> map) =>
      ScreeningSession(
        sessionId: map['sessionId'] as String,
        childId: map['childId'] as String,
        parentId: map['parentId'] as String,
        startedAt: modelDate(map['startedAt']),
        completedAt: _optionalCompletion(map['completedAt']),
        isComplete: map['isComplete'] as bool,
        currentQuestionIndex: map['currentQuestionIndex'] as int,
        answers: (map['answers'] as List)
            .map(
              (a) =>
                  ScreeningAnswer.fromMap(Map<String, dynamic>.from(a as Map)),
            )
            .toList(),
        totalScore: map['totalScore'] as int?,
        provisionalSeverity: map['provisionalSeverity'] as String?,
        questionnaireVersion:
            map['questionnaireVersion'] as String? ?? 'development-v1',
        classifierVersion:
            map['classifierVersion'] as String? ?? 'development-v1',
      );

  static DateTime? _optionalCompletion(Object? value) {
    try {
      return modelDate(value);
    } on FormatException {
      return null;
    }
  }
}
