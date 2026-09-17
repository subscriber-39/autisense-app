import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/support_models.dart';

/// Versioned app-bundled materials. Approval metadata is an operator declaration,
/// not proof of clinical validation. Historical answers retain their own version.
class ReviewedContent {
  const ReviewedContent({
    this.assessmentVersion,
    this.questions = developmentQuestions,
    this.privacy,
  });
  final String? assessmentVersion, privacy;
  final List<String> questions;
  bool get assessmentApproved => assessmentVersion != null;
  factory ReviewedContent.fromMap(Map<String, dynamic> data) {
    if (data['schemaVersion'] != 1) {
      throw const FormatException('Unknown content schema');
    }
    final assessment = data['assessment'];
    List<String> questions = developmentQuestions;
    String? version, privacy;
    if (assessment != null) {
      if (assessment['approvalStatus'] != 'approved' ||
          assessment['reviewedBy'] is! String ||
          (assessment['reviewedBy'] as String).trim().isEmpty ||
          assessment['version'] is! String ||
          (assessment['version'] as String).trim().isEmpty ||
          (assessment['version'] as String).length > 80 ||
          assessment['version'] == 'development-v1') {
        throw const FormatException('Assessment review/version missing');
      }
      final rows = assessment['questions'] as List;
      if (rows.length != 10) {
        throw const FormatException('Current adapter requires 10 questions');
      }
      for (var i = 0; i < rows.length; i++) {
        if (rows[i]['domain'] != assessmentDomains[i ~/ 2] ||
            rows[i]['text'] is! String ||
            (rows[i]['text'] as String).trim().isEmpty) {
          throw const FormatException('Assessment domain/order/text invalid');
        }
      }
      version = assessment['version'];
      questions = List.unmodifiable(rows.map((row) => row['text'] as String));
    }
    final policy = data['privacy'];
    if (policy != null) {
      if (policy['approvalStatus'] != 'approved' ||
          policy['version'] is! String ||
          (policy['version'] as String).isEmpty ||
          policy['text'] is! String ||
          (policy['text'] as String).trim().isEmpty) {
        throw const FormatException('Privacy review/text missing');
      }
      privacy = policy['text'];
    }
    final progression = data['progression'];
    if (progression != null &&
        (progression['approvalStatus'] != 'approved' ||
            progression['strategy'] != 'manual-same-phase' ||
            progression['automatic'] != false)) {
      throw const FormatException(
        'Unsupported progression policy: requires reviewed implementation',
      );
    }
    return ReviewedContent(
      assessmentVersion: version,
      questions: questions,
      privacy: privacy,
    );
  }
  static Future<ReviewedContent> load() async => ReviewedContent.fromMap(
    Map<String, dynamic>.from(
      jsonDecode(
        await rootBundle.loadString('assets/support/reviewed_content.json'),
      ) as Map,
    ),
  );
}
