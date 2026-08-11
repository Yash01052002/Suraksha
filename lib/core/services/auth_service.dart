import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../models/app_user.dart';

/// Authentication + user profile service.
///
/// Supports:
/// - Phone OTP authentication for the full version
/// - Anonymous authentication for Demo Mode
/// - Firestore user profiles
/// - FCM device-token registration
class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? db,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Stream<User?> authState() {
    return _auth.authStateChanges();
  }

  User? get current => _auth.currentUser;

  bool get isAnonymous {
    return _auth.currentUser?.isAnonymous ?? false;
  }

  // ============================================================
  // FULL VERSION — PHONE OTP AUTHENTICATION
  // ============================================================

  Future<void> startPhoneAuth({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(UserCredential cred) onVerified,
    required void Function(FirebaseAuthException e) onError,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted:
          (PhoneAuthCredential credential) async {
        try {
          final result =
              await _auth.signInWithCredential(
            credential,
          );

          onVerified(result);
        } on FirebaseAuthException catch (e) {
          onError(e);
        }
      },
      verificationFailed: onError,
      codeSent: (
        String verificationId,
        int? resendToken,
      ) {
        onCodeSent(
          verificationId,
        );
      },
      codeAutoRetrievalTimeout:
          (String verificationId) {},
      timeout: const Duration(
        seconds: 60,
      ),
    );
  }

  Future<UserCredential> confirmCode({
    required String verificationId,
    required String smsCode,
  }) {
    final credential =
        PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );

    return _auth.signInWithCredential(
      credential,
    );
  }

  // ============================================================
  // DEMO MODE — ANONYMOUS AUTHENTICATION
  // ============================================================

  Future<UserCredential?> signInDemo() async {
    final existingUser =
        _auth.currentUser;

    if (existingUser != null) {
      return null;
    }

    return _auth.signInAnonymously();
  }

  // ============================================================
  // USER PROFILE
  // ============================================================

  Future<AppUser> ensureProfile({
    required String name,
    String? medicalNote,
  }) async {
    final user =
        _auth.currentUser;

    if (user == null) {
      throw StateError(
        'No authenticated Firebase user.',
      );
    }

    final ref = _db
        .collection('users')
        .doc(user.uid);

    final snap =
        await ref.get();

    if (!snap.exists) {
      final profile =
          AppUser(
        id: user.uid,
        phone:
            user.phoneNumber ?? '',
        name: name.trim().isEmpty
            ? 'Friend'
            : name.trim(),
        medicalNote:
            medicalNote,
        createdAt:
            DateTime.now(),
      );

      await ref.set(
        profile.toMap(),
      );
    } else {
      final trimmedName =
          name.trim();

      if (trimmedName.isNotEmpty) {
        await ref.set(
          {
            'name':
                trimmedName,
          },
          SetOptions(
            merge: true,
          ),
        );
      }
    }

    await _registerToken(
      ref,
    );

    final updated =
        await ref.get();

    final data =
        updated.data();

    if (data == null) {
      throw StateError(
        'Could not load user profile.',
      );
    }

    return AppUser.fromMap(
      user.uid,
      data,
    );
  }

  // ============================================================
  // PUSH TOKEN
  // ============================================================

  Future<void> _registerToken(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      final token =
          await FirebaseMessaging.instance
              .getToken();

      if (token != null) {
        await ref.set(
          {
            'fcmToken':
                token,
          },
          SetOptions(
            merge: true,
          ),
        );
      }
    } catch (_) {
      // Non-fatal.
    }
  }

  // ============================================================
  // SIGN OUT
  // ============================================================

  Future<void> signOut() {
    return _auth.signOut();
  }
}