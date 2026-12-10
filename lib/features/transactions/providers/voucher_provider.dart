import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/voucher_types.dart';
import '../../../core/models/voucher.dart';
import '../../../core/models/voucher_post_request.dart';
import '../data/voucher_repository.dart';

import '../../inventory/providers/inventory_provider.dart';
import '../../masters/providers/master_providers.dart';

/// Voucher Repository Provider
final voucherRepositoryProvider = Provider<IVoucherRepository>((ref) {
  final invRepo = ref.watch(inventoryRepositoryProvider);
  final masterRepo = ref.watch(masterRepositoryProvider);
  return SupabaseVoucherRepository(
    inventoryRepository: invRepo,
    masterRepository: masterRepo,
  );
});

/// Filter State Providers
final selectedVoucherTypeFilterProvider = StateProvider<VoucherType?>((ref) => null);
final voucherSearchQueryProvider = StateProvider<String>((ref) => '');
final voucherDateRangeProvider = StateProvider<DateTimeRange?>((ref) => null);

/// Filtered Vouchers List Provider
final vouchersListProvider = FutureProvider<List<Voucher>>((ref) async {
  final repo = ref.watch(voucherRepositoryProvider);
  final type = ref.watch(selectedVoucherTypeFilterProvider);
  final query = ref.watch(voucherSearchQueryProvider);
  final dateRange = ref.watch(voucherDateRangeProvider);

  return repo.getVouchers(
    type: type,
    startDate: dateRange?.start,
    endDate: dateRange?.end,
    searchQuery: query,
  );
});

/// Next Voucher Number Provider per VoucherType
final nextVoucherNumberProvider =
    FutureProvider.family<String, VoucherType>((ref, type) async {
  final repo = ref.watch(voucherRepositoryProvider);
  return repo.getNextVoucherNumber(type);
});

/// Specific Voucher Details Provider
final voucherDetailsProvider =
    FutureProvider.family<Voucher, String>((ref, id) async {
  final repo = ref.watch(voucherRepositoryProvider);
  return repo.getVoucherById(id);
});

/// Day Book Vouchers Provider (for a specific date or date range)
final dayBookDateProvider = StateProvider<DateTime>((ref) => DateTime.now());

final dayBookVouchersProvider = FutureProvider<List<Voucher>>((ref) async {
  final repo = ref.watch(voucherRepositoryProvider);
  final selectedDate = ref.watch(dayBookDateProvider);

  final start = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
  final end = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, 23, 59, 59);

  return repo.getVouchers(startDate: start, endDate: end);
});

/// Voucher Posting State
class VoucherPostingState {
  final bool isLoading;
  final String? errorMessage;
  final Voucher? postedVoucher;

  const VoucherPostingState({
    this.isLoading = false,
    this.errorMessage,
    this.postedVoucher,
  });

  VoucherPostingState copyWith({
    bool? isLoading,
    String? errorMessage,
    Voucher? postedVoucher,
  }) {
    return VoucherPostingState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      postedVoucher: postedVoucher,
    );
  }
}

/// Voucher Posting Notifier
class VoucherPostingNotifier extends StateNotifier<VoucherPostingState> {
  final IVoucherRepository _repository;
  final Ref _ref;

  VoucherPostingNotifier(this._repository, this._ref)
      : super(const VoucherPostingState());

  Future<Voucher?> postVoucher(VoucherPostRequest request) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final voucher = await _repository.postVoucher(request);
      state = state.copyWith(isLoading: false, postedVoucher: voucher);

      // Invalidate relevant providers to refresh UI
      _ref.invalidate(vouchersListProvider);
      _ref.invalidate(dayBookVouchersProvider);

      return voucher;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return null;
    }
  }

  void reset() {
    state = const VoucherPostingState();
  }
}

final voucherPostingNotifierProvider =
    StateNotifierProvider<VoucherPostingNotifier, VoucherPostingState>((ref) {
  final repo = ref.watch(voucherRepositoryProvider);
  return VoucherPostingNotifier(repo, ref);
});
