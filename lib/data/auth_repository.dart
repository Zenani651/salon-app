import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Thrown with a message that is safe to show on the login screen.
class LoginException implements Exception {
  const LoginException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Who is using the app: a customer (anonymous) or the salon owner.
///
/// Customers are signed in silently without a password. The owner signs in
/// with email and password, and counts as the owner only if a document with
/// their user id exists in the `admins` collection (created in the Firebase
/// console).
class AuthRepository {
  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Quick guest session without an account (bookings stay on this device).
  Future<void> signInAsCustomer() async {
    if (_auth.currentUser == null) await _auth.signInAnonymously();
  }

  /// Email + password login for anyone. The app decides what to show from
  /// the account's role (see [watchIsOwner]).
  Future<void> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw LoginException(_message(e));
    }
  }

  /// Creates a customer account and saves their name and phone so the
  /// booking form can be filled in for them.
  Future<void> registerCustomer({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      await user.updateDisplayName(name.trim());
      await _db.collection('users').doc(user.uid).set({
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseAuthException catch (e) {
      throw LoginException(_message(e));
    } on FirebaseException catch (e) {
      throw LoginException(_dbMessage(e));
    }
  }

  /// Creates the salon owner's account. The owner must type the secret
  /// "owner code" that you save once in the Firebase console
  /// (config/ownerSetup, field `code`). The security rules check the code, so
  /// nobody can make themselves the owner without it.
  Future<void> registerOwner({
    required String name,
    required String email,
    required String password,
    required String ownerCode,
  }) async {
    UserCredential? cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      await user.updateDisplayName(name.trim());
      await _db.collection('admins').doc(user.uid).set({
        'code': ownerCode.trim(),
        'email': email.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseAuthException catch (e) {
      throw LoginException(_message(e));
    } on FirebaseException catch (e) {
      // Wrong code (or rules/config missing): undo the account we just made
      // so the email can be used again.
      try {
        await cred?.user?.delete();
      } catch (_) {
        await _auth.signOut();
      }
      if (e.code == 'permission-denied') {
        throw const LoginException(
          'Wrong owner code. Ask the salon for the owner code, or check that '
          'config/ownerSetup exists in Firestore.',
        );
      }
      throw LoginException(_dbMessage(e));
    }
  }

  /// Live "is this user the salon owner?". Flips to true the moment the
  /// owner's /admins document appears, so there is no sign-up race.
  Stream<bool> watchIsOwner(String uid) {
    return _db
        .collection('admins')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists)
        .handleError((Object _) {}); // errors: treat as "not owner"
  }

  /// The customer's saved name and phone, used to pre-fill the booking form.
  Future<({String name, String phone})> loadProfile() async {
    final user = _auth.currentUser;
    var name = user?.displayName ?? '';
    var phone = '';
    if (user != null && !user.isAnonymous) {
      try {
        final doc = await _db.collection('users').doc(user.uid).get();
        final d = doc.data();
        if (d != null) {
          name = (d['name'] as String?) ?? name;
          phone = (d['phone'] as String?) ?? '';
        }
      } catch (_) {}
    }
    return (name: name, phone: phone);
  }

  /// Whether [uid] is the salon owner.
  Future<bool> isOwner(String uid) async {
    try {
      final doc = await _db.collection('admins').doc(uid).get();
      return doc.exists;
    } on FirebaseException {
      return false;
    }
  }

  /// Signs the owner in. Signs back out and throws if the account is not an
  /// owner account.
  Future<void> signInAsOwner(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null || !await isOwner(user.uid)) {
        await _auth.signOut();
        throw const LoginException(
          'This account is not set up as the salon owner.',
        );
      }
    } on FirebaseAuthException catch (e) {
      throw LoginException(_message(e));
    }
  }

  Future<void> signOut() => _auth.signOut();

  String _dbMessage(FirebaseException e) {
    if (e.code == 'permission-denied') {
      return 'Permission denied. Deploy the latest firestore.rules '
          '(firebase deploy --only firestore:rules).';
    }
    return 'Database error (${e.code}). Please try again.';
  }

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'That email is already registered. Try signing in.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'invalid-email':
        return 'That email address does not look right.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is not enabled. In the Firebase '
            'console open Authentication > Sign-in method and enable '
            '"Email/Password".';
      case 'network-request-failed':
        return 'No connection. Check your internet and try again.';
      default:
        return 'Could not sign in (${e.code}).';
    }
  }
}
