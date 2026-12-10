import 'package:firebase_auth/firebase_auth.dart' as firebase;

class AuthUser {
  const AuthUser({
    required this.uid,
    required this.name,
    required this.email,
    this.phone,
  });
  final String uid, name, email;
  final String? phone;
}

abstract interface class AuthService {
  Stream<AuthUser?> get authChanges;
  Future<AuthUser> signIn({required String email, required String password});
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  });
  Future<void> resetPassword(String email);
  Future<void> signOut();
}

abstract interface class AccountReauthentication {
  Future<void> reauthenticate(String owner, String password);
}

class FirebaseAuthService implements AuthService, AccountReauthentication {
  FirebaseAuthService(this.auth);
  final firebase.FirebaseAuth auth;
  AuthUser _user(firebase.User user) => AuthUser(
    uid: user.uid,
    name: user.displayName ?? 'Parent',
    email: user.email ?? '',
  );
  @override
  Stream<AuthUser?> get authChanges =>
      auth.authStateChanges().map((user) => user == null ? null : _user(user));
  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async => _user(
    (await auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    )).user!,
  );
  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    final result = await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    // Parent metadata is written by AppState before the authenticated shell opens.
    return AuthUser(
      uid: result.user!.uid,
      name: name,
      email: email,
      phone: phone,
    );
  }

  @override
  Future<void> resetPassword(String email) =>
      auth.sendPasswordResetEmail(email: email);
  @override
  Future<void> signOut() => auth.signOut();

  @override
  Future<void> reauthenticate(String owner, String password) async {
    final user = auth.currentUser;
    final email = user?.email;
    if (user == null || user.uid != owner || email == null) {
      throw StateError('Account changed');
    }
    final verified = await user.reauthenticateWithCredential(
      firebase.EmailAuthProvider.credential(email: email, password: password),
    );
    if (verified.user?.uid != owner || auth.currentUser?.uid != owner) {
      throw StateError('Account changed');
    }
  }
}
