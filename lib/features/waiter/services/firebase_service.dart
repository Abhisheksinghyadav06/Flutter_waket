import 'package:firebase_auth/firebase_auth.dart';

class WaiterFirebaseService {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  /// Sign out the current user
  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
    } catch (e) {
      rethrow;
    }
  }

  /// Get the current user
  User? getCurrentUser() {
    return _firebaseAuth.currentUser;
  }

  /// Check if user is authenticated
  bool isUserAuthenticated() {
    return _firebaseAuth.currentUser != null;
  }
}
