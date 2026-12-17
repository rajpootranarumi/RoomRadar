import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/academic_profile_model.dart';

class AcademicProfileRepository {
  AcademicProfileRepository._();

  static final instance = AcademicProfileRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ==========================================
  // VERIFY CURRENT USER
  // ==========================================

  void verifyUser(String uid) {
    final user = _auth.currentUser;

    if (user == null || user.uid != uid) {
      throw Exception('Please log in to access your academic profile.');
    }
  }

  // ==========================================
  // PROFILE DOCUMENT REFERENCE
  // ==========================================

  DocumentReference<Map<String, dynamic>> profileReference(String uid) {
    verifyUser(uid);

    return _db.collection('academic_profiles').doc(uid);
  }

  // ==========================================
  // LOAD SAVED ACADEMIC PROFILE
  // ==========================================

  Future<AcademicProfileModel?> getProfile(String uid) async {
    final snapshot = await profileReference(uid)
        .get(const GetOptions(source: Source.server));

    verifyUser(uid);

    final data = snapshot.data();

    if (!snapshot.exists || data == null) {
      return null;
    }

    return AcademicProfileModel.fromMap(uid, data);
  }

  // ==========================================
  // WATCH PROFILE IN REAL TIME
  // ==========================================

  Stream<AcademicProfileModel?> watchProfile(String uid) {
    return profileReference(uid).snapshots().map((snapshot) {
      final data = snapshot.data();

      if (!snapshot.exists || data == null) {
        return null;
      }

      return AcademicProfileModel.fromMap(uid, data);
    });
  }

  // ==========================================
  // SAVE OR UPDATE PROFILE
  // ==========================================

  Future<void> saveProfile(AcademicProfileModel profile) async {
    verifyUser(profile.uid);

    profile.validate();

    await profileReference(profile.uid)
        .set({...profile.toMap(), 'updatedAt': FieldValue.serverTimestamp()});

    verifyUser(profile.uid);
  }
}
