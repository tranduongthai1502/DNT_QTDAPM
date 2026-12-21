import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/batch_model.dart';
import '../services/mock_data_service.dart';
import '../services/storage_service.dart';
import '../services/firebase_service.dart';

class TraceabilityProvider extends ChangeNotifier {
  List<BatchModel> _batches = [];
  BatchModel? _selectedBatch;
  bool _isLoading = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _batchesSubscription;

  List<BatchModel> get batches => _batches;
  BatchModel? get selectedBatch => _selectedBatch;
  bool get isLoading => _isLoading;

  TraceabilityProvider() {
    loadBatches();
  }

  Future<void> loadBatches() async {
    _isLoading = true;
    notifyListeners();
    if (FirebaseService.isInitialized) {
      await _batchesSubscription?.cancel();
      _batchesSubscription = FirebaseFirestore.instance
          .collection('batches')
          .snapshots()
          .listen(
            (snapshot) {
              _batches = snapshot.docs
                  .map((doc) => BatchModel.fromMap(doc.data()))
                  .toList();
              _isLoading = false;
              notifyListeners();
            },
            onError: (Object error) {
              _isLoading = false;
              notifyListeners();
            },
          );
      return;
    }
    final cached = await StorageService.getBatches();
    _batches = cached ?? MockDataService.getMockBatches();
    _isLoading = false;
    notifyListeners();
  }

  /// Searches for a batch by code, batchId, or scanned QR content
  Future<BatchModel?> findBatch(String query) async {
    final input = query.trim().toUpperCase();
    final clean = input.startsWith('FRESHFARM-TRACE:')
        ? input.substring('FRESHFARM-TRACE:'.length).trim()
        : input;
    if (clean.isEmpty) return null;

    // 1. Check local list
    try {
      final found = _batches.firstWhere((b) => b.id.toUpperCase() == clean);
      _selectedBatch = found;
      notifyListeners();
      return found;
    } catch (_) {}

    // 2. Check Firestore
    final cloudBatch = await FirebaseService.getBatchByCode(clean);
    if (cloudBatch != null) {
      _selectedBatch = cloudBatch;
      notifyListeners();
      return cloudBatch;
    }

    _selectedBatch = null;
    notifyListeners();
    return null;
  }

  Future<void> addNewBatch(BatchModel batch) async {
    if (FirebaseService.isInitialized) {
      await FirebaseService.syncBatchToFirestore(batch);
    } else {
      _batches.insert(0, batch);
      await StorageService.saveBatches(_batches);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _batchesSubscription?.cancel();
    super.dispose();
  }
}
