import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../models/user_model.dart';
import '../../../providers/auth_provider.dart';
import 'auth_shell.dart';

class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpCtrl = TextEditingController();

  bool _isVerifying = false;
  bool _isResending = false;
  String? _errorText;
  Timer? _countdownTimer;
  int _secondsLeft = 0;

  @override
  void initState() {
    super.initState();
    _syncCountdown();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncCountdown(),
    );
  }

  void _syncCountdown() {
    final expiresAt = context.read<AuthProvider>().otpExpiresAt;
    if (expiresAt == null) return;
    final diff = expiresAt.difference(DateTime.now()).inSeconds;
    if (mounted) {
      setState(() => _secondsLeft = diff > 0 ? diff : 0);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _otpCtrl.dispose();
    super.dispose();
  }

  String _formatRemaining(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate() || _isVerifying) return;
    setState(() {
      _isVerifying = true;
      _errorText = null;
    });

    try {
      await context.read<AuthProvider>().verifyRegistration(_otpCtrl.text);
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = authErrorText(e));
      }
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  Future<void> _resend() async {
    if (_isResending) return;
    setState(() {
      _isResending = true;
      _errorText = null;
    });
    try {
      await context.read<AuthProvider>().resendVerification();
      _syncCountdown();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã gửi lại mã OTP mới!'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = authErrorText(e));
      }
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final email = auth.pendingEmail ?? '';

    return AuthShell(
      title: 'Xác minh Email bằng OTP',
      subtitle:
          'Nhập mã OTP tạm thời 6 chữ số đã gửi về $email để kích hoạt tài khoản (${auth.pendingRole.displayName}).',
      onBack: () => auth.cancelVerification(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OtpDeliveryBanner(email: email),
            const SizedBox(height: 16),
            if (_errorText != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.error.withOpacity(0.35)),
                ),
                child: Text(
                  _errorText!,
                  style: const TextStyle(
                    color: AppColors.error,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 8,
                fontFamily: 'monospace',
              ),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Mã OTP 6 chữ số',
                hintText: '••••••',
                counterText: '',
              ),
              validator: (v) {
                if ((v ?? '').trim().length != 6) {
                  return 'Vui lòng nhập đủ 6 chữ số OTP';
                }
                return null;
              },
              onFieldSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  auth.otpExpiresAt == null
                      ? 'Nhập mã đã nhận hoặc gửi lại mã'
                      : _secondsLeft > 0
                      ? 'Hết hạn sau: ${_formatRemaining(_secondsLeft)}'
                      : 'Mã OTP đã hết hạn',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: auth.otpExpiresAt == null || _secondsLeft > 0
                        ? AppColors.textSecondary
                        : AppColors.error,
                  ),
                ),
                TextButton.icon(
                  onPressed: _isResending ? null : _resend,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(
                    _isResending ? 'Đang gửi...' : 'Gửi lại mã OTP',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _isVerifying ? null : _verify,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isVerifying
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Xác minh & Hoàn tất đăng ký',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
