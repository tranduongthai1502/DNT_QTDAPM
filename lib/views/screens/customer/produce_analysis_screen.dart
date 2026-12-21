import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_colors.dart';

class ProduceAnalysisScreen extends StatefulWidget {
  const ProduceAnalysisScreen({super.key});

  @override
  State<ProduceAnalysisScreen> createState() => _ProduceAnalysisScreenState();
}

class _ProduceAnalysisScreenState extends State<ProduceAnalysisScreen> {
  static const _apiBase = String.fromEnvironment('OTP_API_BASE_URL');
  final _picker = ImagePicker();
  Uint8List? _image;
  String _mimeType = 'image/jpeg';
  Map<String, dynamic>? _result;
  String? _error;
  bool _busy = false;

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1000,
        imageQuality: 72,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 2 * 1024 * 1024) {
        setState(() => _error = 'Ảnh vượt quá 2 MB. Hãy chọn ảnh nhỏ hơn.');
        return;
      }
      final name = file.name.toLowerCase();
      setState(() {
        _image = bytes;
        _mimeType = name.endsWith('.png')
            ? 'image/png'
            : name.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
        _result = null;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Không mở được ảnh. Hãy kiểm tra quyền máy ảnh hoặc chọn từ thư viện.',
        );
      }
    }
  }

  Future<void> _analyze() async {
    final bytes = _image;
    final user = FirebaseAuth.instance.currentUser;
    if (bytes == null || user == null) return;
    if (_apiBase.isEmpty) {
      setState(() => _error = 'Ứng dụng chưa cấu hình địa chỉ API.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final response = await http
          .post(
            Uri.parse(
              '${_apiBase.replaceFirst(RegExp(r"/$"), "")}/analyzeProduce',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${await user.getIdToken()}',
            },
            body: jsonEncode({
              'mimeType': _mimeType,
              'imageBase64': base64Encode(bytes),
            }),
          )
          .timeout(const Duration(seconds: 30));
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) throw const FormatException();
      if (!mounted) return;
      setState(() {
        if (response.statusCode == 200) {
          _result = body;
        } else {
          _error = body['message']?.toString() ?? 'Không thể phân tích ảnh.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không kết nối được dịch vụ nhận diện ảnh.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signs = (_result?['visibleSigns'] as List<dynamic>?) ?? [];
    return Scaffold(
      appBar: AppBar(title: const Text('Nhận diện nông sản bằng AI')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Chụp hoặc chọn ảnh nông sản để nhận biết loại và dấu hiệu bên ngoài.',
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 16),
                Container(
                  height: 290,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _image == null
                      ? const Center(
                          child: Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 72,
                            color: AppColors.primary,
                          ),
                        )
                      : Image.memory(_image!, fit: BoxFit.contain),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Chụp ảnh'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Chọn từ thư viện'),
                    ),
                    FilledButton.icon(
                      onPressed: _busy || _image == null ? null : _analyze,
                      icon: _busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome_outlined),
                      label: Text(
                        _busy ? 'Đang phân tích...' : 'Phân tích ảnh',
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: const TextStyle(color: AppColors.error)),
                ],
                if (_result != null) ...[
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _result!['produceType']?.toString() ??
                                'Không xác định',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tình trạng quan sát: ${_result!['condition'] ?? 'Không đủ thông tin'}',
                          ),
                          Text(
                            'Mức tin cậy: ${_result!['confidence'] ?? 'Thấp'}',
                          ),
                          if (signs.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Dấu hiệu nhìn thấy:',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            ...signs.map((sign) => Text('• $sign')),
                          ],
                          const SizedBox(height: 12),
                          Text(
                            _result!['note']?.toString() ?? '',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Ảnh được gửi tới dịch vụ AI để phân tích. Kết quả chỉ dựa trên hình ảnh và không xác nhận an toàn thực phẩm.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
