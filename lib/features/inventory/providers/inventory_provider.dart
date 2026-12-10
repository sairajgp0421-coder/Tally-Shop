import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/stock_adjustment_request.dart';
import '../../../core/models/stock_movement.dart';
import '../../../core/models/stock_summary.dart';
import '../../../core/models/voucher.dart';
import '../../masters/providers/masters_provider.dart';
import '../data/inventory_repository.dart';

final inventoryRepositoryProvider = Provider<IInventoryRepository>((ref) {
  final masterRepo = ref.watch(masterRepositoryProvider);
  return SupabaseInventoryRepository(masterRepository: masterRepo);
});

final stockSummaryListProvider = FutureProvider.family<List<StockSummary>, ({String? categoryId, String? search, StockStatus? status})>((ref, filter) async {
  final repo = ref.watch(inventoryRepositoryProvider);
  return repo.getStockSummary(
    categoryId: filter.categoryId,
    search: filter.search,
    status: filter.status,
  );
});

final allStockSummaryProvider = FutureProvider<List<StockSummary>>((ref) async {
  final repo = ref.watch(inventoryRepositoryProvider);
  return repo.getStockSummary();
});

final stockLedgerProvider = FutureProvider.family<List<StockMovement>, String>((ref, productId) async {
  final repo = ref.watch(inventoryRepositoryProvider);
  return repo.getStockLedger(productId);
});

final inventoryKpisProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repo = ref.watch(inventoryRepositoryProvider);
  return repo.getInventoryDashboardKpis();
});

class NegativeStockPolicyNotifier extends StateNotifier<AsyncValue<bool>> {
  final IInventoryRepository _repo;

  NegativeStockPolicyNotifier(this._repo) : super(const AsyncValue.loading()) {
    loadPolicy();
  }

  Future<void> loadPolicy() async {
    try {
      final allowed = await _repo.getNegativeStockAllowed();
      state = AsyncValue.data(allowed);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> togglePolicy(bool allowed) async {
    try {
      state = const AsyncValue.loading();
      await _repo.setNegativeStockAllowed(allowed);
      state = AsyncValue.data(allowed);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final negativeStockPolicyProvider = StateNotifierProvider<NegativeStockPolicyNotifier, AsyncValue<bool>>((ref) {
  final repo = ref.watch(inventoryRepositoryProvider);
  return NegativeStockPolicyNotifier(repo);
});

class StockAdjustmentNotifier extends StateNotifier<AsyncValue<Voucher?>> {
  final IInventoryRepository _repo;
  final Ref _ref;

  StockAdjustmentNotifier(this._repo, this._ref) : super(const AsyncValue.data(null));

  Future<Voucher?> postAdjustment(StockAdjustmentRequest request) async {
    try {
      state = const AsyncValue.loading();
      final voucher = await _repo.postStockAdjustment(request);
      state = AsyncValue.data(voucher);
      // Invalidate relevant providers to refresh UI
      _ref.invalidate(allStockSummaryProvider);
      _ref.invalidate(inventoryKpisProvider);
      _ref.invalidate(stockLedgerProvider(request.productId));
      return voucher;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final stockAdjustmentNotifierProvider = StateNotifierProvider<StockAdjustmentNotifier, AsyncValue<Voucher?>>((ref) {
  final repo = ref.watch(inventoryRepositoryProvider);
  return StockAdjustmentNotifier(repo, ref);
});
