import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// Shared responsive shell for FreshFarm authentication screens (Login,
/// Register, OTP Verification, and Forgot Password).
class AuthShell extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? footer;
  final VoidCallback? onBack;

  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 920;

    return Scaffold(
      backgroundColor: AppColors.warmCream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide ? 980 : 480),
              child: isWide
                  ? Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AppColors.softBorder),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x12000000),
                            blurRadius: 28,
                            offset: Offset(0, 12),
                          ),
                        ],
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 5, child: _buildBrandPanel()),
                            Expanded(
                              flex: 6,
                              child: Padding(
                                padding: const EdgeInsets.all(36),
                                child: _buildFormBody(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.softBorder),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x10000000),
                            blurRadius: 22,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildCompactLogo(),
                          const SizedBox(height: 18),
                          _buildFormBody(context),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBrandPanel() {
    return Container(
      padding: const EdgeInsets.all(34),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildBrandHeader(onDark: true),
          const SizedBox(height: 36),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'VIETGAP • GLOBALGAP • TRUY XUẤT QR',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Kết nối trực tiếp nông trại sạch đến bàn ăn.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Hệ sinh thái TMĐT nông sản minh bạch cho Người tiêu dùng, Nông hộ sản xuất, Kho vận phân phối và Quản trị viên.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),
          const Column(
            children: [
              _HighlightRow(
                icon: Icons.verified_user_outlined,
                text: 'Xác minh tài khoản bằng mã OTP qua Email',
              ),
              SizedBox(height: 10),
              _HighlightRow(
                icon: Icons.badge_outlined,
                text: 'Phân quyền đa vai trò theo nghiệp vụ chuỗi cung ứng',
              ),
              SizedBox(height: 10),
              _HighlightRow(
                icon: Icons.qr_code_scanner_rounded,
                text: 'Truy xuất nguồn gốc từng lô thu hoạch dưới 1.5 giây',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactLogo() => _buildBrandHeader(onDark: false);

  Widget _buildBrandHeader({required bool onDark}) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: onDark
                ? Colors.white.withOpacity(0.16)
                : AppColors.primaryDark,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.eco_rounded,
            color: AppColors.accent,
            size: 22,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'freshfarm',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: onDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              Text(
                'VKU • Nông sản sạch minh bạch',
                style: TextStyle(
                  fontSize: 11,
                  color: onDark ? Colors.white70 : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormBody(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onBack != null) ...[
          InkWell(
            onTap: onBack,
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_back_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Quay lại',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          title,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 22),
        child,
        if (footer != null) ...[const SizedBox(height: 18), footer!],
      ],
    );
  }
}

class _HighlightRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _HighlightRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.accent, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}

/// Confirms delivery without exposing the one-time code in the app.
class OtpDeliveryBanner extends StatelessWidget {
  final String email;
  const OtpDeliveryBanner({super.key, required this.email});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.mark_email_read_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Nếu email $email đã đăng ký, mã OTP sẽ đến hộp thư của bạn. Vui lòng kiểm tra Inbox hoặc Spam (hiệu lực 5 phút).',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? validateEmail(String? value) {
  final email = (value ?? '').trim();
  if (email.isEmpty) return 'Vui lòng nhập địa chỉ email';
  final regex = RegExp(r'^[\w.+-]+@([\w-]+\.)+[\w-]{2,}$');
  if (!regex.hasMatch(email)) return 'Email không đúng định dạng';
  return null;
}

String? validatePassword(String? value) {
  final pw = value ?? '';
  if (pw.isEmpty) return 'Vui lòng nhập mật khẩu';
  if (pw.length < 8) return 'Mật khẩu phải có ít nhất 8 ký tự';
  return null;
}
