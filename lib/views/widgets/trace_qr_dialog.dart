import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/utils/trace_qr.dart';

Future<void> showTraceQrDialog(BuildContext context, String batchId) async {
  final url = TraceQr.urlForBatch(batchId);
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Tem QR truy xuất'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          QrImageView(data: url, version: QrVersions.auto, size: 250),
          const SizedBox(height: 12),
          SelectableText(batchId, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          const Text(
            'Dùng camera điện thoại quét mã để mở hồ sơ lô hàng.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: url));
            if (dialogContext.mounted) Navigator.pop(dialogContext);
          },
          icon: const Icon(Icons.copy),
          label: const Text('Sao chép liên kết'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Đóng'),
        ),
      ],
    ),
  );
}
