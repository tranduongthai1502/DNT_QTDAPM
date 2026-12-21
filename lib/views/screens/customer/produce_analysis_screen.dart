import 'dart:convert';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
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
  final _tts = FlutterTts();
  CameraController? _camera;
  bool _openingCamera = false;
  Uint8List? _image;
  String _mimeType = 'image/jpeg';
  Map<String, dynamic>? _result;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _camera?.dispose();
    _tts.stop();
    super.dispose();
  }

  String? _imageMimeType(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }

  bool _setImage(Uint8List bytes) {
    final mimeType = _imageMimeType(bytes);
    if (bytes.length > 2 * 1024 * 1024 || mimeType == null) {
      setState(
        () => _error = 'Ảnh phải là JPEG, PNG hoặc WebP và nhỏ hơn 2 MB.',
      );
      return false;
    }
    setState(() {
      _image = bytes;
      _mimeType = mimeType;
      _result = null;
      _error = null;
    });
    return true;
  }

  Future<void> _stopCamera() async {
    final camera = _camera;
    if (camera == null) return;
    if (mounted) setState(() => _camera = null);
    await camera.dispose();
  }

  Future<void> _startCamera() async {
    setState(() {
      _openingCamera = true;
      _error = null;
    });
    CameraController? controller;
    try {
      await _tts.stop();
      await _stopCamera();
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _error = 'Không tìm thấy camera trên thiết bị.');
        return;
      }
      final selected = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) return;
      setState(() {
        _camera = controller;
        _image = null;
        _result = null;
      });
      controller = null;
    } on CameraException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.code == 'CameraAccessDenied'
              ? 'Bạn cần cho phép trình duyệt sử dụng camera.'
              : 'Không mở được camera. Hãy kiểm tra quyền truy cập và thử lại.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Không mở được camera. Hãy kiểm tra quyền truy cập và thử lại.',
        );
      }
    } finally {
      await controller?.dispose();
      if (mounted) setState(() => _openingCamera = false);
    }
  }

  Future<void> _captureAndAnalyze() async {
    final camera = _camera;
    if (camera == null || _busy) return;
    try {
      final photo = await camera.takePicture();
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      await _stopCamera();
      if (_setImage(bytes)) await _analyze();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Không chụp được ảnh từ camera. Vui lòng thử lại.',
        );
      }
    }
  }

  Future<void> _speakResult(Map<String, dynamic> result) async {
    final type = result['produceType']?.toString() ?? 'Không xác định';
    final condition = result['condition']?.toString() ?? 'Không đủ thông tin';
    final signs =
        (result['visibleSigns'] as List?)
            ?.whereType<String>()
            .where((sign) => sign.trim().isNotEmpty)
            .join('. ') ??
        '';
    final summary =
        'Kết quả nhận diện: $type. Tình trạng quan sát: $condition. '
        '${signs.isEmpty ? '' : 'Dấu hiệu nhìn thấy: $signs. '}'
        'Kết quả chỉ dựa trên hình ảnh.';
    try {
      await _tts.stop();
      await _tts.setLanguage('vi-VN');
      await _tts.speak(summary);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không phát được giọng đọc trên thiết bị này.');
      }
    }
  }

  Future<void> _pick(ImageSource source) async {
    try {
      await _tts.stop();
      await _stopCamera();
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1000,
        imageQuality: 72,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      _setImage(bytes);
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
      if (response.statusCode == 200) await _speakResult(body);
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
                  child: _camera?.value.isInitialized == true
                      ? Center(
                          child: AspectRatio(
                            aspectRatio: _camera!.value.aspectRatio,
                            child: CameraPreview(_camera!),
                          ),
                        )
                      : _image == null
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
                      onPressed: _busy || _openingCamera
                          ? null
                          : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Chụp ảnh'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy || _openingCamera
                          ? null
                          : () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Chọn từ thư viện'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy || _openingCamera || _camera != null
                          ? null
                          : _startCamera,
                      icon: const Icon(Icons.videocam_outlined),
                      label: Text(
                        _openingCamera ? 'Đang mở camera...' : 'Bật webcam',
                      ),
                    ),
                    if (_camera != null) ...[
                      FilledButton.icon(
                        onPressed: _busy ? null : _captureAndAnalyze,
                        icon: const Icon(Icons.camera_outlined),
                        label: const Text('Chụp & phân tích'),
                      ),
                      TextButton.icon(
                        onPressed: _busy ? null : _stopCamera,
                        icon: const Icon(Icons.videocam_off_outlined),
                        label: const Text('Tắt webcam'),
                      ),
                    ],
                    FilledButton.icon(
                      onPressed: _busy || _image == null || _camera != null
                          ? null
                          : _analyze,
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
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _speakResult(_result!),
                        icon: const Icon(Icons.volume_up_outlined),
                        label: const Text('Đọc lại kết quả'),
                      ),
                      TextButton.icon(
                        onPressed: _tts.stop,
                        icon: const Icon(Icons.volume_off_outlined),
                        label: const Text('Dừng đọc'),
                      ),
                    ],
                  ),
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
