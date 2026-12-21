import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;

import '../models/product_model.dart';
import '../models/batch_model.dart';
import '../firebase_options.dart';
import 'mock_data_service.dart';

class FirebaseService {
  static bool _isInitialized = false;
  static bool get isInitialized => _isInitialized;

  static Future<void> initialize() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _isInitialized = true;
      if (kDebugMode) {
        print('Firebase successfully initialized for project: dnt-q-90cae');
      }
    } catch (e) {
      _isInitialized = false;
      if (kDebugMode) {
        print('Firebase running in local offline mode: $e');
      }
    }
  }

  // --- Firestore Integration with Safe Fallback ---

  static Future<List<ProductModel>?> getProductsFromFirestore() async {
    if (!_isInitialized) return null;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('products')
          .get();
      if (snapshot.docs.isEmpty) return null;
      return snapshot.docs
          .map((doc) => ProductModel.fromMap(doc.data()))
          .toList();
    } catch (e) {
      if (kDebugMode) print('Firestore read products error: $e');
      return null;
    }
  }

  static Future<void> syncBatchToFirestore(BatchModel batch) async {
    if (!_isInitialized) throw StateError('Firebase chưa sẵn sàng.');
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Vui lòng đăng nhập lại.');
    await FirebaseFirestore.instance.collection('batches').doc(batch.id).set({
      ...batch.toMap(),
      'createdBy': uid,
    });
  }

  static Future<void> syncNewProductAndBatch(
    ProductModel product,
    BatchModel batch,
  ) async {
    if (!_isInitialized) throw StateError('Firebase chưa sẵn sàng.');
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || product.createdBy != uid || batch.createdBy != uid) {
      throw StateError('Vui lòng đăng nhập lại bằng tài khoản nông hộ.');
    }
    final db = FirebaseFirestore.instance;
    final write = db.batch();
    write.set(db.collection('products').doc(product.id), product.toMap());
    write.set(db.collection('batches').doc(batch.id), batch.toMap());
    await write.commit();
  }

  /// Uploads a product image from a local asset or external URL to Firebase Storage.
  /// Returns the permanent Firebase download URL, or null if the upload fails.
  static Future<String?> uploadProductImage({
    required String productId,
    required String imageUrl,
  }) async {
    if (!_isInitialized || imageUrl.isEmpty) return null;
    if (imageUrl.contains('firebasestorage.googleapis.com')) return imageUrl;

    try {
      Uint8List bytes;
      String contentType;
      String extension;

      if (imageUrl.startsWith('assets/')) {
        final data = await rootBundle.load(imageUrl);
        bytes = data.buffer.asUint8List();
        final isPng = imageUrl.toLowerCase().endsWith('.png');
        extension = isPng ? 'png' : 'jpg';
        contentType = isPng ? 'image/png' : 'image/jpeg';
      } else {
        final response = await http.get(Uri.parse(imageUrl));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          return null;
        }
        bytes = response.bodyBytes;
        extension = imageUrl.toLowerCase().contains('.png') ? 'png' : 'jpg';
        contentType = response.headers['content-type'] ?? 'image/jpeg';
      }

      final reference = FirebaseStorage.instance.ref(
        'products/$productId.$extension',
      );
      await reference.putData(
        bytes,
        SettableMetadata(
          contentType: contentType,
          cacheControl: 'public,max-age=86400',
        ),
      );
      return await reference.getDownloadURL();
    } catch (e) {
      if (kDebugMode) print('Firebase Storage image upload error: $e');
      return null;
    }
  }

  static Future<String?> uploadImageBytes({
    required String storagePath,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    if (!_isInitialized || bytes.isEmpty) return null;
    try {
      final reference = FirebaseStorage.instance.ref(storagePath);
      await reference.putData(
        bytes,
        SettableMetadata(
          contentType: contentType,
          cacheControl: 'public,max-age=86400',
        ),
      );
      return await reference.getDownloadURL();
    } catch (e) {
      if (kDebugMode) print('Firebase Storage local image upload error: $e');
      return null;
    }
  }

  static Future<BatchModel?> getBatchByCode(String code) async {
    if (!_isInitialized) return null;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('batches')
          .doc(code)
          .get();
      if (doc.exists && doc.data() != null) {
        return BatchModel.fromMap(doc.data()!);
      }
    } catch (e) {
      if (kDebugMode) print('Firestore fetch batch error: $e');
    }
    return null;
  }

  /// Pushes demo products, traceability batches and farms into Cloud Firestore.
  static Future<bool> seedAllDataToFirestore() async {
    if (!_isInitialized) return false;
    try {
      final firestore = FirebaseFirestore.instance;

      for (final p in MockDataService.getMockProducts()) {
        final productRef = firestore.collection('products').doc(p.id);
        if ((await productRef.get()).exists) continue;
        final imageUrl = await uploadProductImage(
          productId: p.id,
          imageUrl: p.imageUrl,
        );
        final productData = p.toMap();
        if (imageUrl != null) productData['imageUrl'] = imageUrl;
        productData['imageStoragePath'] = 'products/${p.id}';
        productData['updatedAt'] = FieldValue.serverTimestamp();
        await productRef.set(productData);
      }
      for (final b in MockDataService.getMockBatches()) {
        final batchRef = firestore.collection('batches').doc(b.id);
        if (!(await batchRef.get()).exists) await batchRef.set(b.toMap());
      }
      for (final f in MockDataService.getMockFarms()) {
        final farmRef = firestore.collection('farms').doc(f.id);
        if (!(await farmRef.get()).exists) await farmRef.set(f.toMap());
      }
      return true;
    } catch (e) {
      if (kDebugMode) print('Error seeding data to Firestore: $e');
      return false;
    }
  }
}
