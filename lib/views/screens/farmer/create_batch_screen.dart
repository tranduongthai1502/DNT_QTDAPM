import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../models/batch_model.dart';
import '../../../providers/traceability_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../services/firebase_service.dart';
import '../../widgets/freshfarm_image.dart';

class CreateBatchScreen extends StatefulWidget {
  const CreateBatchScreen({super.key});

  @override
  State<CreateBatchScreen> createState() => _CreateBatchScreenState();
}

class _CreateBatchScreenState extends State<CreateBatchScreen> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedProductId;
  Uint8List? _imageBytes;
  XFile? _selectedImage;
  bool _isSaving = false;
  final ImagePicker _imagePicker = ImagePicker();
  String? _certType;
  DateTime? _harvestDate;
  DateTime? _expiryDate;
  late TextEditingController _certNumberController;
  late TextEditingController _certAuthorityController;
  late TextEditingController _inspectorController;
  late TextEditingController _testResultsController;
  late TextEditingController _yieldController;

  @override
  void initState() {
    super.initState();
    _certNumberController = TextEditingController();
    _certAuthorityController = TextEditingController();
    _inspectorController = TextEditingController();
    _testResultsController = TextEditingController();
    _yieldController = TextEditingController();
  }

  @override
  void dispose() {
    _certNumberController.dispose();
    _certAuthorityController.dispose();
    _inspectorController.dispose();
    _testResultsController.dispose();
    _yieldController.dispose();
    super.dispose();
  }

  Future<void> _handleSaveBatch() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isSaving) return;
    if (_harvestDate == null ||
        _expiryDate == null ||
        _expiryDate!.isBefore(_harvestDate!)) {
      _showError('Vui lòng chọn ngày thu hoạch và hạn sử dụng hợp lệ.');
      return;
    }

    setState(() => _isSaving = true);

    final prodProv = Provider.of<ProductProvider>(context, listen: false);
    final traceProv = Provider.of<TraceabilityProvider>(context, listen: false);

    final product = prodProv.getProductById(_selectedProductId ?? '');
    if (product == null) {
      _showError('Vui lòng chọn sản phẩm có trong danh mục.');
      setState(() => _isSaving = false);
      return;
    }

    final now = DateTime.now();
    final batchCode =
        'BATCH-${product.id.replaceAll('PROD-', '')}-${now.year}-${const Uuid().v4().substring(0, 12).toUpperCase()}';
    var imageUrl = product.imageUrl;

    if (_imageBytes != null) {
      String? uploadedUrl;
      if (FirebaseService.isInitialized &&
          FirebaseAuth.instance.currentUser != null) {
        uploadedUrl = await FirebaseService.uploadImageBytes(
          storagePath:
              'batches/${FirebaseAuth.instance.currentUser!.uid}/$batchCode.jpg',
          bytes: _imageBytes!,
        );
      }

      // Graceful fallback to embedded JPEG data URI when Firebase Storage is
      // unavailable or not enabled on the Spark project.
      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        imageUrl = uploadedUrl;
      } else if (_imageBytes!.length <= 500 * 1024) {
        imageUrl = 'data:image/jpeg;base64,${base64Encode(_imageBytes!)}';
      } else {
        _showError(
          'Không thể upload lên Firebase Storage và ảnh vượt quá 500KB để lưu trực tiếp. Vui lòng chọn ảnh nhỏ hơn.',
        );
        setState(() => _isSaving = false);
        return;
      }
    }

    final newBatch = BatchModel(
      id: batchCode,
      createdBy: FirebaseAuth.instance.currentUser?.uid ?? '',
      productId: product.id,
      productName: product.name,
      imageUrl: imageUrl,
      farmId: product.farmId,
      farmName: product.farmName,
      farmLocation: product.region,
      harvestDate: _formatDate(_harvestDate!),
      expiryDate: _formatDate(_expiryDate!),
      certType: _certType!,
      certNumber: _certNumberController.text.trim(),
      certAuthority: _certAuthorityController.text.trim(),
      inspectorName: _inspectorController.text.trim(),
      testResults: _testResultsController.text.trim(),
      totalYieldKg: int.parse(_yieldController.text.trim()),
      timeline: [
        TimelineStepModel(
          title: 'Khai báo lô hàng',
          description: _testResultsController.text.trim(),
          timestamp:
              '${now.day}/${now.month}/${now.year} ${now.hour}:${now.minute.toString().padLeft(2, '0')}',
          location: product.farmName,
          responsiblePerson: _inspectorController.text.trim(),
        ),
      ],
    );

    try {
      await traceProv.addNewBatch(newBatch);
    } catch (error) {
      _showError('Không tạo được lô hàng: $error');
      if (mounted) setState(() => _isSaving = false);
      return;
    }

    if (mounted) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã tạo thành công lô hàng mới: $batchCode!'),
          backgroundColor: AppColors.primary,
        ),
      );
      Navigator.of(context).pop();
    }
  }

  Future<void> _pickImage() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 900,
      imageQuality: 78,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _selectedImage = picked;
      _imageBytes = bytes;
    });
  }

  String _formatDate(DateTime date) => '${date.day}/${date.month}/${date.year}';

  Future<void> _pickDate({required bool expiry}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: expiry
          ? (_expiryDate ?? DateTime.now())
          : (_harvestDate ?? DateTime.now()),
      firstDate: DateTime(2020),
      lastDate: expiry ? DateTime(2100) : DateTime.now(),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (expiry) {
        _expiryDate = selected;
      } else {
        _harvestDate = selected;
      }
    });
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  Widget _buildImagePicker(String? currentImageUrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ảnh sản phẩm / lô hàng',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _pickImage,
          child: Container(
            height: 190,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_imageBytes != null)
                  Image.memory(_imageBytes!, fit: BoxFit.cover)
                else if (currentImageUrl != null && currentImageUrl.isNotEmpty)
                  FreshFarmImage(
                    imageUrl: currentImageUrl,
                    productId: _selectedProductId,
                    fit: BoxFit.cover,
                  )
                else
                  _emptyImageState(),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_camera_rounded,
                            color: Colors.white,
                            size: 17,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _selectedImage == null ? 'Chọn ảnh' : 'Đổi ảnh',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Ảnh lô hàng được lưu riêng, không thay đổi ảnh sản phẩm.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _emptyImageState() => const Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.add_photo_alternate_outlined,
          color: AppColors.primary,
          size: 42,
        ),
        SizedBox(height: 8),
        Text(
          'Chưa có ảnh sản phẩm',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final prodProv = Provider.of<ProductProvider>(context);

    if (_selectedProductId == null && prodProv.products.isNotEmpty) {
      _selectedProductId = prodProv.products.first.id;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Tạo lô hàng mới & Sinh tem QR')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thông tin nông sản & Mùa vụ thu hoạch',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedProductId,
                decoration: const InputDecoration(
                  labelText: 'Chọn nông sản thu hoạch',
                ),
                items: prodProv.products.map((p) {
                  return DropdownMenuItem(
                    value: p.id,
                    child: Text(
                      '${p.name} (${p.farmName})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _selectedProductId = val),
                validator: (value) =>
                    value == null ? 'Vui lòng chọn sản phẩm' : null,
              ),
              const SizedBox(height: 18),
              _buildImagePicker(
                _selectedProductId == null
                    ? null
                    : prodProv.getProductById(_selectedProductId!)?.imageUrl,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _certType,
                decoration: const InputDecoration(
                  labelText: 'Tiêu chuẩn chất lượng',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'VietGAP',
                    child: Text('VietGAP (Nông nghiệp tốt Việt Nam)'),
                  ),
                  DropdownMenuItem(
                    value: 'GlobalGAP',
                    child: Text('GlobalGAP (Chuẩn toàn cầu)'),
                  ),
                  DropdownMenuItem(
                    value: 'Organic USDA',
                    child: Text('Hữu cơ sinh học (Organic)'),
                  ),
                  DropdownMenuItem(
                    value: 'OCOP 4 Sao',
                    child: Text('OCOP 4 Sao Tỉnh'),
                  ),
                ],
                onChanged: (val) => setState(() => _certType = val),
                validator: (value) =>
                    value == null ? 'Vui lòng chọn tiêu chuẩn' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickDate(expiry: false),
                      child: Text(
                        _harvestDate == null
                            ? 'Chọn ngày thu hoạch'
                            : 'Thu hoạch: ${_formatDate(_harvestDate!)}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickDate(expiry: true),
                      child: Text(
                        _expiryDate == null
                            ? 'Chọn hạn sử dụng'
                            : 'Hạn dùng: ${_formatDate(_expiryDate!)}',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _certNumberController,
                decoration: const InputDecoration(
                  labelText: 'Số giấy chứng nhận kiểm định',
                ),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Vui lòng nhập số giấy phép' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _certAuthorityController,
                decoration: const InputDecoration(
                  labelText: 'Đơn vị cấp chứng nhận',
                ),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Vui lòng nhập đơn vị cấp' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _inspectorController,
                decoration: const InputDecoration(
                  labelText: 'Cán bộ kiểm định KCS',
                ),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Vui lòng nhập tên cán bộ KCS' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _testResultsController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Chỉ số xét nghiệm an toàn',
                ),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Vui lòng nhập kết quả' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _yieldController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Sản lượng lô hàng (kg)',
                ),
                validator: (v) => (int.tryParse(v!.trim()) ?? 0) <= 0
                    ? 'Sản lượng phải là số nguyên dương'
                    : null,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _handleSaveBatch,
                  icon: const Icon(Icons.qr_code_2),
                  label: Text(
                    _isSaving
                        ? 'Đang upload ảnh và tạo lô hàng...'
                        : 'Tạo lô hàng & Sinh mã QR truy xuất',
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
