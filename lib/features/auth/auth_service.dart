import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../firebase_options.dart';
import '../../models/app_user.dart';

class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  static final Future<void> _googleSignInInitialization = kIsWeb
      ? Future<void>.value()
      : _googleSignIn.initialize(
          serverClientId: DefaultFirebaseOptions.googleServerClientId,
        );

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  bool get isGoogleLinked =>
      _auth.currentUser?.providerData.any(
        (provider) => provider.providerId == 'google.com',
      ) ??
      false;

  Future<void> signInWithEmail(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<bool> linkGoogleAccount() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before linking a Google account.');
    }
    if (isGoogleLinked) return true;
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw StateError('This Fade account does not have an email address.');
    }

    if (kIsWeb) {
      await user.linkWithPopup(GoogleAuthProvider());
      return true;
    }

    await _googleSignInInitialization;
    await _googleSignIn.signOut();
    try {
      final googleUser = await _googleSignIn.authenticate();
      if (googleUser.email.trim().toLowerCase() != email.trim().toLowerCase()) {
        throw StateError('Choose the Google account that uses $email.');
      }

      final idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError('Google did not return an ID token.');
      }
      await user.linkWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
      return true;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
  }

  Future<void> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
    required String phone,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError('Firebase did not return the new user account.');
    }

    await _ensureCustomerProfile(
      user,
      fullName: fullName.trim(),
      phone: phone.trim(),
    );
  }

  Future<bool> signInWithGoogle() async {
    if (kIsWeb) {
      final result = await _auth.signInWithPopup(GoogleAuthProvider());
      final user = result.user;
      if (user == null) {
        throw StateError('Firebase did not return the signed-in user.');
      }
      await _ensureCustomerProfile(user);
      return true;
    }

    await _googleSignInInitialization;
    await _googleSignIn.signOut();

    try {
      final googleUser = await _googleSignIn.authenticate();
      final googleAuth = googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError('Google did not return an ID token.');
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final result = await _auth.signInWithCredential(credential);
      final user = result.user;
      if (user == null) {
        throw StateError('Firebase did not return the signed-in user.');
      }
      await _ensureCustomerProfile(user);
      return true;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
  }

  Future<AppUser> ensureProfile(User user) async {
    await _ensureCustomerProfile(user);
    final snapshot = await _firestore.collection('users').doc(user.uid).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      throw StateError('Your Fade profile could not be loaded.');
    }
    return AppUser.fromMap(user.uid, data);
  }

  Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    await _auth.signOut();
    await _googleSignIn.signOut();
  }

  Future<void> _ensureCustomerProfile(
    User user, {
    String? fullName,
    String? phone,
  }) async {
    final profile = _firestore.collection('users').doc(user.uid);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(profile);
      if (snapshot.exists) return;

      final name = fullName?.trim().isNotEmpty == true
          ? fullName!.trim()
          : user.displayName?.trim() ?? '';
      transaction.set(profile, {
        'uid': user.uid,
        'fullName': name,
        'email': user.email ?? '',
        'phone': phone?.trim() ?? '',
        'profileImage': user.photoURL ?? '',
        'profileImagePublicId': '',
        'role': 'customer',
        'assignedBarbershopId': null,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static String errorMessage(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'That email address is not valid.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'The email or password is incorrect.';
        case 'email-already-in-use':
          return 'An account already exists for that email.';
        case 'account-exists-with-different-credential':
          return 'This email already uses another sign-in method. Sign in with '
              'that method, then link Google from your profile.';
        case 'credential-already-in-use':
          return 'That Google account is already linked to another Fade '
              'account.';
        case 'weak-password':
          return 'Choose a stronger password.';
        case 'network-request-failed':
          return 'Check your internet connection and try again.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait and try again.';
        case 'operation-not-allowed':
          return 'This sign-in method is not enabled in Firebase.';
        default:
          return error.message ?? 'Authentication failed. Please try again.';
      }
    }
    if (error is FirebaseException) {
      return error.message ?? 'Fade could not reach Firebase. Try again.';
    }
    if (error is GoogleSignInException) {
      return 'Google sign-in failed: ${error.description ?? error.code.name}.';
    }
    if (error is StateError) return error.message;
    return 'Something went wrong: $error';
  }
}
