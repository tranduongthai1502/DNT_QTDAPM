import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/auth_provider.dart';
import 'auth_shell.dart';

class PendingApprovalScreen extends StatelessWidget {
  const PendingApprovalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return AuthShell(
      title: 'Chờ phê duyệt kho vận',
      subtitle: 'Email ${auth.pendingEmail ?? ''} đã được xác minh.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.verified_user_outlined,
            size: 48,
            color: Colors.green,
          ),
          const SizedBox(height: 16),
          const Text(
            'Quản trị viên cần phê duyệt tài khoản trước khi bạn có thể quản lý kho vận và trả lời khách hàng. Màn hình sẽ tự cập nhật khi được phê duyệt.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => context.read<AuthProvider>().signOut(),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }
}
