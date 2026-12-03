import 'package:cloud_firestore/cloud_firestore.dart';

import 'model_dates.dart';

enum HistoryAnswer { yes, no, unknown }

enum ChildGender { male, female, other }

enum ChildLanguage { urdu, english, other }

class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.fullName,
    required this.dateOfBirth,
    required this.gender,
    required this.familyHistory,
    required this.previousDiagnosis,
    required this.primaryLanguage,
    this.medicalConditions = '',
    this.photoPath,
    this.parentId = '',
    this.createdAt,
    this.updatedAt,
    this.archived = false,
  });
  final String id, fullName, medicalConditions;
  final DateTime dateOfBirth;
  final ChildGender gender;
  final HistoryAnswer familyHistory, previousDiagnosis;
  final ChildLanguage primaryLanguage;
  final String? photoPath;
  final String parentId;
  final DateTime? createdAt, updatedAt;
  final bool archived;
  ChildProfile ownedBy(String uid) => ChildProfile(
    id: id,
    parentId: uid,
    fullName: fullName,
    dateOfBirth: dateOfBirth,
    gender: gender,
    familyHistory: familyHistory,
    previousDiagnosis: previousDiagnosis,
    primaryLanguage: primaryLanguage,
    medicalConditions: medicalConditions,
    createdAt: createdAt ?? DateTime.now(),
    updatedAt: DateTime.now(),
    archived: archived,
  );
  Map<String, dynamic> toMap({DateTime? now}) {
    final today = now ?? DateTime.now();
    final age = ageInMonths(dateOfBirth, today);
    return {
      'id': id,
      'parentId': parentId,
      'fullName': fullName,
      'dateOfBirth': Timestamp.fromDate(dateOfBirth),
      'ageYears': age ~/ 12,
      'ageMonths': age % 12,
      'gender': gender.name,
      'familyAsdHistory': familyHistory.name,
      'previousDiagnosis': previousDiagnosis.name,
      'primaryLanguage': primaryLanguage.name,
      'medicalConditions': medicalConditions,
      'createdAt': Timestamp.fromDate(createdAt ?? today),
      'updatedAt': Timestamp.fromDate(updatedAt ?? today),
    };
  }

  factory ChildProfile.fromMap(Map<String, dynamic> map) => ChildProfile(
    id: map['id'] as String,
    parentId: map['parentId'] as String,
    fullName: map['fullName'] as String,
    dateOfBirth: modelDate(map['dateOfBirth']),
    gender: ChildGender.values.byName(map['gender'] as String),
    familyHistory: HistoryAnswer.values.byName(
      map['familyAsdHistory'] as String,
    ),
    previousDiagnosis: HistoryAnswer.values.byName(
      map['previousDiagnosis'] as String,
    ),
    primaryLanguage: ChildLanguage.values.byName(
      map['primaryLanguage'] as String,
    ),
    medicalConditions: map['medicalConditions'] as String? ?? '',
    createdAt: modelDate(map['createdAt']),
    updatedAt: modelDate(map['updatedAt']),
    archived: map['archived'] == true,
  );
  static int ageInMonths(DateTime birth, DateTime today) {
    var months = (today.year - birth.year) * 12 + today.month - birth.month;
    if (today.day < birth.day) months--;
    return months;
  }

  static bool isEligible(DateTime birth, DateTime today) {
    final months = ageInMonths(birth, today);
    return months >= 24 && months <= 72;
  }

  static DateTime earliestEligibleBirthDate(DateTime today) =>
      _subtractMonths(today, 73).add(const Duration(days: 1));

  static DateTime latestEligibleBirthDate(DateTime today) =>
      _subtractMonths(today, 24);

  static DateTime _subtractMonths(DateTime date, int months) {
    final totalMonths = date.year * 12 + date.month - 1 - months;
    final year = totalMonths ~/ 12;
    final month = totalMonths % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, date.day > lastDay ? lastDay : date.day);
  }

  static String ageLabel(DateTime birth, DateTime today) {
    final months = ageInMonths(birth, today);
    return 'Age: ${months ~/ 12} years ${months % 12} months';
  }
}
