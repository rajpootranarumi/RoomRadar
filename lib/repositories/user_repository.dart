import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';

class UserRepository {
  // Singleton repository
  static final UserRepository _instance = UserRepository._internal();

  factory UserRepository() => _instance;

  UserRepository._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Cache validity duration
  static const Duration cacheDuration = Duration(minutes: 1);

  // RAM cache
  final Map<String, UserModel> _cache = {};

  final Map<String, DateTime> _cacheTime = {};

  // Active database requests
  final Map<String, Future<UserModel>> _pending = {};

  // Session protection
  int _generation = 0;

  // ==========================================
  // GET USER PROFILE
  // ==========================================

  Future<UserModel> getProfile(String uid, {bool forceRefresh = false}) {
    // Validate current authentication session
    if (_auth.currentUser?.uid != uid) {
      return Future<UserModel>.error(StateError('Invalid user session.'));
    }

    // Reuse an existing database request
    final existingRequest = _pending[uid];

    if (existingRequest != null) {
      debugPrint('[CACHE] Reusing active profile request');

      return existingRequest;
    }

    // Return valid cached profile
    if (!forceRefresh && _isCacheValid(uid)) {
      debugPrint('[CACHE] Profile loaded from RAM');

      return Future.value(_cache[uid]!);
    }

    // Remove expired cache
    _cache.remove(uid);
    _cacheTime.remove(uid);

    final currentGeneration = _generation;

    late final Future<UserModel> request;

    request = _fetchProfile(uid, currentGeneration).whenComplete(() {
      if (identical(_pending[uid], request)) {
        _pending.remove(uid);
      }
    });

    _pending[uid] = request;

    return request;
  }

  // ==========================================
  // CHECK CACHE VALIDITY
  // ==========================================

  bool _isCacheValid(String uid) {
    if (!_cache.containsKey(uid)) {
      return false;
    }

    final cachedAt = _cacheTime[uid];

    if (cachedAt == null) {
      return false;
    }

    return DateTime.now().difference(cachedAt) < cacheDuration;
  }

  // ==========================================
  // FETCH PROFILE FROM FIRESTORE
  // ==========================================

  Future<UserModel> _fetchProfile(String uid, int generation) async {
    final stopwatch = Stopwatch()..start();

    debugPrint('[DATABASE] Fetching user profile');

    try {
      // Verify the Firebase project and requested UID
      debugPrint(
        '[DEBUG] Firebase project: '
        '${Firebase.app().options.projectId}',
      );

      debugPrint('[DEBUG] Auth UID: $uid');

      // Retrieve latest profile from Firestore
      final document = await _db
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.server));

      // Prevent old session data entering cache
      if (generation != _generation || _auth.currentUser?.uid != uid) {
        throw StateError('User session changed.');
      }

      final data = document.data();

      // ========================================
      // DEBUGGING BEFORE VALIDATION
      // ========================================

      debugPrint('[DEBUG] Document ID: ${document.id}');

      debugPrint('[DEBUG] Document exists: ${document.exists}');

      if (!document.exists || data == null) {
        debugPrint('[ERROR] Firestore profile does not exist');

        throw StateError('User profile not found.');
      }

      // Display actual Firestore field names
      debugPrint(
        '[DEBUG] Fields: '
        '${jsonEncode(data.keys.toList())}',
      );

      debugPrint(
        '[DEBUG] Name valid: '
        '${data['fullName'] is String}',
      );

      debugPrint(
        '[DEBUG] Email valid: '
        '${data['email'] is String}',
      );

      debugPrint(
        '[DEBUG] Role valid: '
        '${data['role'] is String}',
      );

      debugPrint('[DEBUG] Role: ${data['role']}');

      // ========================================
      // VALIDATE REQUIRED FIELDS
      // ========================================

      final invalidFields = <String>[
        'fullName',
        'email',
        'role',
      ].where((field) => data[field] is! String).toList();

      if (invalidFields.isNotEmpty) {
        for (final field in invalidFields) {
          debugPrint(
            '[ERROR] Invalid field: $field '
            '| Type: ${data[field]?.runtimeType} '
            '| Exists: ${data.containsKey(field)}',
          );
        }

        throw StateError(
          'Invalid user profile. Check fields: '
          '${invalidFields.join(', ')}',
        );
      }

      // ========================================
      // VALIDATE ACCOUNT ROLE
      // ========================================

      final role = data['role'] as String;

      const allowedRoles = ['student', 'faculty_pending', 'faculty', 'admin'];

      if (!allowedRoles.contains(role)) {
        throw StateError('Invalid account role: $role');
      }

      // ========================================
      // CREATE USER MODEL
      // ========================================

      final profile = UserModel(
        uid: document.id,
        fullName: data['fullName'] as String,
        email: data['email'] as String,
        role: role,
      );

      // Save profile in RAM
      _cache[uid] = profile;

      _cacheTime[uid] = DateTime.now();

      debugPrint('[SUCCESS] User profile loaded successfully');

      debugPrint('[SUCCESS] Account role: $role');

      debugPrint('[CACHE] User profile saved in RAM');

      return profile;
    } finally {
      stopwatch.stop();

      debugPrint(
        '[PERFORMANCE] Profile request: '
        '${stopwatch.elapsedMilliseconds} ms',
      );
    }
  }

  // ==========================================
  // GET CACHED PROFILE
  // ==========================================

  UserModel? getCachedProfile(String uid) {
    if (_auth.currentUser?.uid != uid) {
      return null;
    }

    if (!_isCacheValid(uid)) {
      return null;
    }

    return _cache[uid];
  }

  // ==========================================
  // CLEAR CACHE ON SESSION CHANGE
  // ==========================================

  void clearCache() {
    _generation++;

    _cache.clear();
    _cacheTime.clear();
    _pending.clear();

    debugPrint('[CACHE] User cache cleared');
  }
}
