import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/product_model.dart';
import '../services/mock_data_service.dart';
import '../services/storage_service.dart';
import '../services/firebase_service.dart';

enum ProductSortOption {
  featured,
  priceAsc,
  priceDesc,
  ratingDesc,
  discountDesc,
}

extension ProductSortOptionExtension on ProductSortOption {
  String get label {
    switch (this) {
      case ProductSortOption.featured:
        return 'Nổi bật nhất';
      case ProductSortOption.priceAsc:
        return 'Giá: Thấp → Cao';
      case ProductSortOption.priceDesc:
        return 'Giá: Cao → Thấp';
      case ProductSortOption.ratingDesc:
        return 'Đánh giá cao';
      case ProductSortOption.discountDesc:
        return 'Ưu đãi sâu';
    }
  }
}

class ProductProvider extends ChangeNotifier {
  List<ProductModel> _products = [];
  String _selectedCategory = 'Tất cả';
  String _selectedCertification = 'Tất cả';
  String? _selectedFarmId;
  String _searchQuery = '';
  ProductSortOption _sortOption = ProductSortOption.featured;
  bool _isLoading = false;
  String? _lastError;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _productsSubscription;

  List<ProductModel> get products => _products;
  String get selectedCategory => _selectedCategory;
  String get selectedCertification => _selectedCertification;
  String? get selectedFarmId => _selectedFarmId;
  String get searchQuery => _searchQuery;
  ProductSortOption get sortOption => _sortOption;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  bool get hasActiveFilters =>
      _selectedCategory != 'Tất cả' ||
      _selectedCertification != 'Tất cả' ||
      _selectedFarmId != null ||
      _searchQuery.isNotEmpty ||
      _sortOption != ProductSortOption.featured;

  ProductProvider() {
    loadProducts();
  }

  Future<void> loadProducts() async {
    _isLoading = true;
    notifyListeners();
    if (FirebaseService.isInitialized) {
      await _productsSubscription?.cancel();
      _productsSubscription = FirebaseFirestore.instance.collection('products').snapshots().listen(
        (snapshot) {
          _products = snapshot.docs.map((doc) => ProductModel.fromMap(doc.data())).toList();
          _lastError = null;
          _isLoading = false;
          notifyListeners();
        },
        onError: (Object error) {
          _lastError = 'Không tải được sản phẩm: $error';
          _isLoading = false;
          notifyListeners();
        },
      );
      return;
    }
    final cached = await StorageService.getProducts();
    _products = cached ?? MockDataService.getMockProducts();
    _isLoading = false;
    notifyListeners();
  }

  List<String> get categories {
    final Set<String> cats = {'Tất cả'};
    for (var p in _products) {
      cats.add(p.category);
    }
    return cats.toList();
  }

  List<String> get certifications {
    return ['Tất cả', 'VietGAP', 'GlobalGAP', 'Organic USDA', 'OCOP 4 Sao'];
  }

  List<ProductModel> get filteredProducts {
    final list = _products.where((p) {
      final matchCategory =
          _selectedCategory == 'Tất cả' || p.category == _selectedCategory;
      final matchCert =
          _selectedCertification == 'Tất cả' ||
          p.certification == _selectedCertification;
      final matchFarm =
          _selectedFarmId == null || p.farmId == _selectedFarmId;
      final q = _searchQuery.trim().toLowerCase();
      final matchQuery =
          q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.region.toLowerCase().contains(q) ||
          p.farmName.toLowerCase().contains(q) ||
          p.certification.toLowerCase().contains(q);
      return matchCategory && matchCert && matchFarm && matchQuery;
    }).toList();

    switch (_sortOption) {
      case ProductSortOption.featured:
        list.sort((a, b) {
          if (a.isFeatured != b.isFeatured) return a.isFeatured ? -1 : 1;
          return b.reviewCount.compareTo(a.reviewCount);
        });
        break;
      case ProductSortOption.priceAsc:
        list.sort((a, b) => a.price.compareTo(b.price));
        break;
      case ProductSortOption.priceDesc:
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case ProductSortOption.ratingDesc:
        list.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case ProductSortOption.discountDesc:
        double discountRate(ProductModel p) {
          if (p.originalPrice == null || p.originalPrice! <= p.price) return 0;
          return (p.originalPrice! - p.price) / p.originalPrice!;
        }
        list.sort((a, b) => discountRate(b).compareTo(discountRate(a)));
        break;
    }
    return list;
  }

  List<ProductModel> get featuredProducts {
    return _products.where((p) => p.isFeatured).toList();
  }

  void setCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setCertification(String cert) {
    _selectedCertification = cert;
    notifyListeners();
  }

  void setFarmFilter(String? farmId) {
    _selectedFarmId = _selectedFarmId == farmId ? null : farmId;
    notifyListeners();
  }

  void setSortOption(ProductSortOption option) {
    _sortOption = option;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void resetFilters() {
    _selectedCategory = 'Tất cả';
    _selectedCertification = 'Tất cả';
    _selectedFarmId = null;
    _searchQuery = '';
    _sortOption = ProductSortOption.featured;
    notifyListeners();
  }

  ProductModel? getProductById(String id) {
    try {
      return _products.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> addProduct(ProductModel product) async {
    if (FirebaseService.isInitialized) {
      await FirebaseFirestore.instance.collection('products').doc(product.id).set(product.toMap());
    }
    _products.insert(0, product);
    await StorageService.saveProducts(_products);
    notifyListeners();
  }

  Future<void> updateProduct(ProductModel product) async {
    final index = _products.indexWhere((p) => p.id == product.id);
    if (index != -1) {
      if (FirebaseService.isInitialized) {
        await FirebaseFirestore.instance.collection('products').doc(product.id).set(product.toMap());
      }
      _products[index] = product;
      await StorageService.saveProducts(_products);
      notifyListeners();
    }
  }

  Future<void> deleteProduct(String id) async {
    if (FirebaseService.isInitialized) {
      await FirebaseFirestore.instance.collection('products').doc(id).delete();
    }
    _products.removeWhere((p) => p.id == id);
    await StorageService.saveProducts(_products);
    notifyListeners();
  }

  Future<void> restockProduct(String productId, int quantity) async {
    if (quantity <= 0) throw ArgumentError.value(quantity, 'quantity');
    if (!FirebaseService.isInitialized) throw StateError('Firebase chưa sẵn sàng.');
    await FirebaseFirestore.instance.collection('products').doc(productId).update({
      'stockQuantity': FieldValue.increment(quantity),
    });
  }

  @override
  void dispose() {
    _productsSubscription?.cancel();
    super.dispose();
  }
}

