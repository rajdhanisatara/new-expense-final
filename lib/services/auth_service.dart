import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Admin email
  static const String adminEmail = 'admin@gmail.com';

  // Stream of auth state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Get current user UID
  String? get currentUserId => _auth.currentUser?.uid;

  // Check if current user is admin
  bool get isAdmin =>
      _auth.currentUser?.email?.toLowerCase() == adminEmail.toLowerCase();

  // Sign in with email and password
  Future<UserCredential?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    // Ensure profile exists in DB for admin visibility
    if (credential.user != null) {
      final uid = credential.user!.uid;
      final profileRef = FirebaseDatabase.instance.ref('users/$uid/profile');
      final snapshot = await profileRef.get();
      if (!snapshot.exists) {
        await profileRef.set({
          'displayName': credential.user!.displayName ?? '',
          'email': credential.user!.email ?? '',
          'createdAt': DateTime.now().toIso8601String(),
        });
      }
    }

    return credential;
  }

  // Register with email and password
  // Future<UserCredential?> registerWithEmail({
  //   required String email,
  //   required String password,
  //   required String displayName,
  // }) async {
  //   final credential = await _auth.createUserWithEmailAndPassword(
  //     email: email.trim(),
  //     password: password,
  //   );
  //   // Set display name
  //   await credential.user?.updateDisplayName(displayName.trim());

  //   // Save profile to Realtime Database for admin visibility
  //   if (credential.user != null) {
  //     final uid = credential.user!.uid;
  //     await FirebaseDatabase.instance.ref('users/$uid/profile').set({
  //       'displayName': displayName.trim(),
  //       'email': email.trim(),
  //       'createdAt': DateTime.now().toIso8601String(),
  //     });
  //   }

  //   return credential;
  // }
  //new method
  // Register with email and password
  Future<UserCredential?> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    // Set display name
    await credential.user?.updateDisplayName(displayName.trim());

    // SEND VERIFICATION EMAIL
    await credential.user?.sendEmailVerification();

    // Save profile to Realtime Database for admin visibility
    if (credential.user != null) {
      final uid = credential.user!.uid;

      await FirebaseDatabase.instance.ref('users/$uid/profile').set({
        'displayName': displayName.trim(),
        'email': email.trim(),
        'createdAt': DateTime.now().toIso8601String(),
      });
    }

    return credential;
  }

  //verification email
  // Check if email is verified
  bool get isEmailVerified => _auth.currentUser?.emailVerified ?? false;

  // Reload current user
  Future<void> reloadUser() async {
    await _auth.currentUser?.reload();
  }

  // Resend verification email
  Future<void> sendVerificationEmail() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Send password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }
}
