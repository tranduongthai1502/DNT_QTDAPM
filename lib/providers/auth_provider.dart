import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/firebase_service.dart';
import '../services/otp_email_service.dart';

enum AuthStatus { loading, signedOut, verifying, signedIn }

class AuthProvider extends ChangeNotifier {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _profileSubscription;
  AuthStatus _status = AuthStatus.loading;
  UserModel? _currentUser;
  String? _pendingEmail;
  String? _pendingName;
  UserRole _pendingRole = UserRole.customer;
  String? _pendingFarmName;
  DateTime? _otpExpiresAt;

  AuthStatus get status => _status;
  UserModel? get currentUser => _currentUser;
  UserRole get activeRole => _currentUser?.role ?? UserRole.customer;
  String? get pendingEmail => _pendingEmail;
  UserRole get pendingRole => _pendingRole;
  String? get pendingFarmName => _pendingFarmName;
  DateTime? get otpExpiresAt => _otpExpiresAt;

  AuthProvider() {
    unawaited(refreshSession());
  }

  void _requireFirebase() {
    if (!FirebaseService.isInitialized) {
      throw const AuthFlowException(
        'Dịch vụ xác thực chưa sẵn sàng. Vui lòng kết nối mạng.',
      );
    }
  }

  Future<void> refreshSession() async {
    if (!FirebaseService.isInitialized) {
      _status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      await _profileSubscription?.cancel();
      _profileSubscription = null;
      _currentUser = null;
      _status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    try {
      await _applyFirebaseUser(user);
      await _watchProfile(user);
    } catch (_) {
      _currentUser = null;
      _status = AuthStatus.signedOut;
      notifyListeners();
    }
  }

  Future<void> _watchProfile(User user) async {
    await _profileSubscription?.cancel();
    _profileSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((_) async {
          try {
            await _applyFirebaseUser(user);
          } catch (_) {
            await signOut();
          }
        });
  }

  Future<void> _applyFirebaseUser(User user) async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final profile = snap.data();
    if (profile == null) {
      throw const AuthFlowException(
        'Không tìm thấy hồ sơ tài khoản. Vui lòng liên hệ quản trị viên.',
      );
    }
    if (profile['accessDisabled'] == true) {
      throw const AuthFlowException(
        'Tài khoản đã bị khóa. Vui lòng liên hệ quản trị viên.',
      );
    }
    final role = UserRole.values.firstWhere(
      (r) => r.name == profile['role']?.toString(),
      orElse: () => UserRole.customer,
    );
    if ((role == UserRole.admin || role == UserRole.supplier) &&
        profile['staffApproved'] != true) {
      throw const AuthFlowException(
        'Tài khoản nhân sự chưa được quản trị hệ thống phê duyệt.',
      );
    }
    if (profile['emailVerified'] != true) {
      _currentUser = null;
      _pendingEmail = user.email;
      _pendingName = profile['name']?.toString();
      _pendingRole = role;
      _pendingFarmName = profile['farmName']?.toString();
      _status = AuthStatus.verifying;
    } else {
      _currentUser = UserModel(
        id: user.uid,
        name: profile['name']?.toString() ?? user.displayName ?? '',
        email: user.email ?? '',
        phone: profile['phone']?.toString() ?? '',
        role: role,
        address: profile['address']?.toString(),
        farmName: profile['farmName']?.toString(),
        avatarUrl: profile['avatarUrl']?.toString(),
      );
      _pendingEmail = null;
      _status = AuthStatus.signedIn;
    }
    notifyListeners();
  }

  Future<void> signIn(String email, String password) async {
    _requireFirebase();
    final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    try {
      await _applyFirebaseUser(credential.user!);
      await _watchProfile(credential.user!);
    } catch (_) {
      await FirebaseAuth.instance.signOut();
      rethrow;
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? farmName,
  }) async {
    _requireFirebase();
    if (role == UserRole.admin || role == UserRole.supplier) {
      throw const AuthFlowException(
        'Tài khoản nhà cung cấp và quản trị viên do quản trị hệ thống cấp.',
      );
    }
    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
    _pendingEmail = credential.user!.email;
    _pendingName = name.trim();
    _pendingRole = role;
    _pendingFarmName = farmName?.trim();
    try {
      final result = await OtpEmailService.sendRegistrationOtp(
        name: _pendingName!,
        role: role.name,
        farmName: _pendingFarmName,
      );
      _otpExpiresAt = result.expiresAt;
      _status = AuthStatus.verifying;
      notifyListeners();
    } catch (_) {
      // Keep the account so registration can be resumed by signing in.
      _status = AuthStatus.verifying;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> resendVerification() async {
    _requireFirebase();
    if (FirebaseAuth.instance.currentUser == null || _pendingName == null) {
      throw const AuthFlowException(
        'Vui lòng đăng nhập lại để gửi mã xác minh.',
      );
    }
    final result = await OtpEmailService.sendRegistrationOtp(
      name: _pendingName!,
      role: _pendingRole.name,
      farmName: _pendingFarmName,
    );
    _otpExpiresAt = result.expiresAt;
    notifyListeners();
  }

  Future<void> verifyRegistration(String code) async {
    _requireFirebase();
    await OtpEmailService.verifyRegistrationOtp(code.trim());
    await _applyFirebaseUser(FirebaseAuth.instance.currentUser!);
    await _watchProfile(FirebaseAuth.instance.currentUser!);
    _otpExpiresAt = null;
  }

  Future<void> cancelVerification() => signOut();

  Future<OtpDispatchResult> sendResetCode(String email) async {
    _requireFirebase();
    return OtpEmailService.sendResetOtp(email.trim());
  }

  Future<void> resetPassword(
    String email,
    String code,
    String newPassword,
  ) async {
    _requireFirebase();
    await OtpEmailService.resetPassword(
      email: email.trim(),
      code: code.trim(),
      newPassword: newPassword,
    );
    await signOut();
  }

  Future<void> signOut() async {
    await _profileSubscription?.cancel();
    _profileSubscription = null;
    if (FirebaseService.isInitialized) await FirebaseAuth.instance.signOut();
    _currentUser = null;
    _pendingEmail = null;
    _pendingName = null;
    _pendingFarmName = null;
    _otpExpiresAt = null;
    _status = AuthStatus.signedOut;
    notifyListeners();
  }

  @override
  void dispose() {
    _profileSubscription?.cancel();
    super.dispose();
  }
}

class AuthFlowException implements Exception {
  final String message;
  const AuthFlowException(this.message);
  @override
  String toString() => message;
}

String authErrorText(Object error) {
  if (error is AuthFlowException) return error.message;
  if (error is OtpValidationException) return error.message;
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'Email này đã được đăng ký. Hãy đăng nhập để tiếp tục xác minh.';
      case 'invalid-email':
        return 'Địa chỉ email không hợp lệ.';
      case 'weak-password':
        return 'Mật khẩu phải có ít nhất 6 ký tự.';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Email hoặc mật khẩu không đúng.';
      case 'too-many-requests':
        return 'Thao tác quá nhiều lần. Vui lòng thử lại sau.';
    }
    return error.message ?? 'Xác thực thất bại.';
  }
  return 'Đã xảy ra lỗi. Vui lòng thử lại.';
}
