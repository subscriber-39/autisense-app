import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

String serviceError(Object error) {
  if (error is TimeoutException) {
    return 'We could not confirm the save. Check your connection and retry. Your current answers are still here.';
  }
  if (error is FirebaseException) {
    return switch (error.code) {
      'invalid-email' => 'Enter a valid email address.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'The email or password is incorrect.',
      'email-already-in-use' =>
        'An account already uses this email. Sign in or reset your password.',
      'weak-password' =>
        'Choose a stronger password with at least 8 characters.',
      'user-disabled' => 'This account is disabled. Please contact support.',
      'too-many-requests' => 'Too many attempts. Please wait and try again.',
      'network-request-failed' || 'unavailable' =>
        'We could not connect. Check your internet connection and retry.',
      'permission-denied' => 'Your account cannot access this data. Please contact support or sign in again.',
      'unauthenticated' => 'Please sign in again to continue.',
      'operation-not-allowed' =>
        'Email sign-in is not available yet. Please contact support.',
      _ => 'We could not complete that request. Please try again.',
    };
  }
  return 'We could not complete that request. Please try again.';
}
