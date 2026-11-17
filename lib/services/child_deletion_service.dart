import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

/// Requires a separate reviewed backend+rules deployment and explicit new build.
/// Never enabled merely because an account is signed in.
const childDeletionEnabled = bool.fromEnvironment(
  'AUTISENSE_CHILD_DELETION_ENABLED',
  defaultValue: false,
);

class ChildDeletionService {
  Future<void> delete(String parentId, String childId) async {
    if (!childDeletionEnabled) {
      throw StateError('Secure deletion is not available.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != parentId) {
      throw StateError('Sign in again.');
    }
    final token = await user.getIdToken();
    final project = Firebase.app().options.projectId;
    final response = await http
        .post(
          Uri.https('us-central1-$project.cloudfunctions.net', '/deleteChild'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'data': {'childId': childId, 'confirmPermanent': true},
          }),
        )
        .timeout(const Duration(seconds: 60));
    final body = jsonDecode(response.body);
    if (response.statusCode != 200 ||
        body['result']?['deleted'] != true ||
        body['result']?['childId'] != childId) {
      throw StateError('Deletion is not confirmed. Retry to finish safely.');
    }
  }
}
