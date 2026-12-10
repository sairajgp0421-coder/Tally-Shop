import '../../../core/constants/voucher_types.dart';
import '../../../core/database/database_exception.dart';
import '../../../core/database/supabase_config.dart';
import '../../../core/models/billwise_outstanding.dart';
import '../../../core/models/contact.dart';
import '../../../core/models/party_ledger.dart';
import '../../../core/models/register_models.dart';
import '../../../core/models/stock_movement.dart';
import '../../../core/models/voucher.dart';
import '../../../core/models/voucher_allocation.dart';
import '../../../core/models/voucher_item.dart';
import '../../../core/models/voucher_post_request.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../masters/data/master_repository.dart';

abstract class IVoucherRepository {
  Future<List<Voucher>> getVouchers({
    VoucherType? type,
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
    int limit = 100,
    int offset = 0,
  });

  Future<Voucher> getVoucherById(String id);

  Future<String> getNextVoucherNumber(VoucherType type);

  Future<Voucher> postVoucher(VoucherPostRequest request);

  Future<Voucher> postDraftVoucher(
    String voucherId, {
    List<LedgerEntryInput>? ledgerEntries,
    List<InventoryMovementInput>? inventoryMovements,
    List<VoucherItemInput>? voucherItems,
  });

  Future<void> cancelVoucher(String id, String reason);

  Future<dynamic> checkDuplicateSupplierInvoice(
    String companyId,
    String supplierId,
    String supplierInvoiceNo, {
    DateTime? supplierInvoiceDate,
    String? excludeVoucherId,
  });

  Future<List<BillWiseOutstandingItem>> getPendingBillsForParty(
    String companyId,
    String contactId, [
    String? voucherTypeFilter,
  ]);

  Future<PartyLedgerStatement> getPartyLedgerStatement({
    required String companyId,
    required String contactId,
    DateTime? fromDate,
    DateTime? toDate,
    String? voucherTypeFilter,
    bool? includeCancelled,
  });

  Future<List<PartyLedgerSummaryItem>> getPartyLedgerSummaries({
    required String companyId,
    String? search,
    String? roleFilter,
    String? partyTypeFilter,
    String? searchQuery,
  });

  Future<RegisterReportData> getPurchaseRegister({
    required String companyId,
    required DateTime fromDate,
    required DateTime toDate,
    String? contactId,
    String? statusFilter,
    String? searchQuery,
    int? limit,
    int? offset,
  });

  Future<RegisterReportData> getSalesRegister({
    required String companyId,
    required DateTime fromDate,
    required DateTime toDate,
    String? contactId,
    String? statusFilter,
    String? searchQuery,
    int? limit,
    int? offset,
  });

  Future<DayBookReportData> getDayBook({
    required String companyId,
    required DateTime fromDate,
    required DateTime toDate,
    String? contactId,
    String? voucherTypeFilter,
    String? statusFilter,
    String? searchQuery,
    int? limit,
    int? offset,
  });

  Future<OutstandingSummary> getOutstandingSummary({required String companyId});

  Future<List<BillWiseOutstandingItem>> getBillWiseOutstanding({
    required String companyId,
    String? partyType,
    String? contactId,
    String? voucherType,
    String? statusFilter,
  });

  Future<List<BillSettlementHistoryItem>> getBillSettlementHistory({
    required String voucherId,
    String? companyId,
  });
}

class SupabaseVoucherRepository implements IVoucherRepository {
  static const String defaultCompanyId = '00000000-0000-0000-0000-000000000001';
  static const String defaultFinancialYearId = '00000000-0000-0000-0000-000000000010';

  final IInventoryRepository? inventoryRepository;
  final IMasterRepository? masterRepository;

  // In-Memory Dev/Test store for offline execution
  final List<Voucher> _mockVouchers = [];
  final Map<String, int> _sequenceCounters = {};
  static int _mockVoucherCounter = 0;

  SupabaseVoucherRepository({
    this.inventoryRepository,
    this.masterRepository,
    bool seedSampleData = true,
  }) {
    if (seedSampleData) {
      _initMockData();
    }
  }

  void _initMockData() {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));

    // 1. Initial Sample Sales Voucher
    final salVoucher = Voucher(
      id: '00000000-0000-0000-0000-000000000501',
      companyId: defaultCompanyId,
      financialYearId: defaultFinancialYearId,
      voucherNo: 'SAL-000001',
      voucherType: 'SALE',
      voucherDate: yesterday,
      referenceNo: 'INV-1001',
      contactId: '00000000-0000-0000-0000-000000000301',
      contactName: 'Rahul General Store',
      contactType: 'CUSTOMER',
      narration: 'Cash sale of basmati rice and cooking oil',
      totalAmount: 4720.00,
      status: 'POSTED',
      createdAt: yesterday,
      updatedAt: yesterday,
      ledgerEntries: [
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000601',
          voucherId: '00000000-0000-0000-0000-000000000501',
          accountId: '00000000-0000-0000-0000-000000000201',
          accountName: 'Cash',
          accountCode: 'CASH',
          entryDate: yesterday,
          debit: 4720.00,
          credit: 0.0,
          narration: 'Cash Received',
          createdAt: yesterday,
        ),
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000602',
          voucherId: '00000000-0000-0000-0000-000000000501',
          accountId: '00000000-0000-0000-0000-000000000202',
          accountName: 'Sales Account',
          accountCode: 'SALES',
          entryDate: yesterday,
          debit: 0.0,
          credit: 4000.00,
          narration: 'Taxable Sales',
          createdAt: yesterday,
        ),
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000603',
          voucherId: '00000000-0000-0000-0000-000000000501',
          accountId: '00000000-0000-0000-0000-000000000204',
          accountName: 'Output CGST',
          accountCode: 'CGST_OUT',
          entryDate: yesterday,
          debit: 0.0,
          credit: 360.00,
          narration: 'CGST 9%',
          createdAt: yesterday,
        ),
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000604',
          voucherId: '00000000-0000-0000-0000-000000000501',
          accountId: '00000000-0000-0000-0000-000000000205',
          accountName: 'Output SGST',
          accountCode: 'SGST_OUT',
          entryDate: yesterday,
          debit: 0.0,
          credit: 360.00,
          narration: 'SGST 9%',
          createdAt: yesterday,
        ),
      ],
      voucherItems: [
        VoucherItem(
          id: '00000000-0000-0000-0000-000000000701',
          voucherId: '00000000-0000-0000-0000-000000000501',
          productId: '00000000-0000-0000-0000-000000000401',
          productName: 'Royal Basmati Rice 5kg',
          quantity: 8,
          unitRate: 500.00,
          taxAmount: 720.00,
          totalAmount: 4720.00,
          createdAt: yesterday,
        ),
      ],
      inventoryMovements: [
        InventoryMovement(
          id: '00000000-0000-0000-0000-000000000801',
          companyId: defaultCompanyId,
          productId: '00000000-0000-0000-0000-000000000401',
          productName: 'Royal Basmati Rice 5kg',
          voucherId: '00000000-0000-0000-0000-000000000501',
          movementType: 'SALE',
          quantity: -8,
          unitRate: 500.00,
          totalValue: 4000.00,
          movementDate: yesterday,
          createdAt: yesterday,
        ),
      ],
    );

    // 2. Initial Sample Purchase Voucher
    final purVoucher = Voucher(
      id: '00000000-0000-0000-0000-000000000502',
      companyId: defaultCompanyId,
      financialYearId: defaultFinancialYearId,
      voucherNo: 'PUR-000001',
      voucherType: 'PURCHASE',
      voucherDate: yesterday,
      referenceNo: 'BILL-889',
      contactId: '00000000-0000-0000-0000-000000000302',
      contactName: 'Apex Agro Suppliers',
      contactType: 'SUPPLIER',
      narration: 'Stock purchase from Apex Agro',
      totalAmount: 11800.00,
      status: 'POSTED',
      createdAt: yesterday,
      updatedAt: yesterday,
      ledgerEntries: [
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000605',
          voucherId: '00000000-0000-0000-0000-000000000502',
          accountId: '00000000-0000-0000-0000-000000000203',
          accountName: 'Purchase Account',
          accountCode: 'PURCHASE',
          entryDate: yesterday,
          debit: 10000.00,
          credit: 0.0,
          narration: 'Purchases (Taxable)',
          createdAt: yesterday,
        ),
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000606',
          voucherId: '00000000-0000-0000-0000-000000000502',
          accountId: '00000000-0000-0000-0000-000000000206',
          accountName: 'Input CGST',
          accountCode: 'CGST_IN',
          entryDate: yesterday,
          debit: 900.00,
          credit: 0.0,
          narration: 'Input CGST 9%',
          createdAt: yesterday,
        ),
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000607',
          voucherId: '00000000-0000-0000-0000-000000000502',
          accountId: '00000000-0000-0000-0000-000000000207',
          accountName: 'Input SGST',
          accountCode: 'SGST_IN',
          entryDate: yesterday,
          debit: 900.00,
          credit: 0.0,
          narration: 'Input SGST 9%',
          createdAt: yesterday,
        ),
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000608',
          voucherId: '00000000-0000-0000-0000-000000000502',
          accountId: '00000000-0000-0000-0000-000000000210',
          accountName: 'HDFC Current Bank A/c',
          accountCode: 'BANK_HDFC',
          entryDate: yesterday,
          debit: 0.0,
          credit: 11800.00,
          narration: 'Paid via Bank Transfer',
          createdAt: yesterday,
        ),
      ],
      inventoryMovements: [
        InventoryMovement(
          id: '00000000-0000-0000-0000-000000000802',
          companyId: defaultCompanyId,
          productId: '00000000-0000-0000-0000-000000000401',
          productName: 'Royal Basmati Rice 5kg',
          voucherId: '00000000-0000-0000-0000-000000000502',
          movementType: 'PURCHASE',
          quantity: 25,
          unitRate: 400.00,
          totalValue: 10000.00,
          movementDate: yesterday,
          createdAt: yesterday,
        ),
      ],
    );

    // 3. Initial Sample Receipt Voucher
    final recVoucher = Voucher(
      id: '00000000-0000-0000-0000-000000000503',
      companyId: defaultCompanyId,
      financialYearId: defaultFinancialYearId,
      voucherNo: 'REC-000001',
      voucherType: 'RECEIPT',
      voucherDate: now,
      referenceNo: 'UPI-7788',
      contactId: '00000000-0000-0000-0000-000000000301',
      contactName: 'Rahul General Store',
      contactType: 'CUSTOMER',
      narration: 'Payment received via UPI for previous balance',
      totalAmount: 2500.00,
      status: 'POSTED',
      createdAt: now,
      updatedAt: now,
      ledgerEntries: [
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000609',
          voucherId: '00000000-0000-0000-0000-000000000503',
          accountId: '00000000-0000-0000-0000-000000000210',
          accountName: 'HDFC Current Bank A/c',
          accountCode: 'BANK_HDFC',
          entryDate: now,
          debit: 2500.00,
          credit: 0.0,
          narration: 'Bank UPI Credit',
          createdAt: now,
        ),
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000610',
          voucherId: '00000000-0000-0000-0000-000000000503',
          accountId: '00000000-0000-0000-0000-000000000201',
          accountName: 'Rahul General Store (Customer)',
          entryDate: now,
          debit: 0.0,
          credit: 2500.00,
          narration: 'Settlement towards customer balance',
          createdAt: now,
        ),
      ],
    );

    // 4. Initial Sample Expense Voucher
    final expVoucher = Voucher(
      id: '00000000-0000-0000-0000-000000000504',
      companyId: defaultCompanyId,
      financialYearId: defaultFinancialYearId,
      voucherNo: 'EXP-000001',
      voucherType: 'EXPENSE',
      voucherDate: now,
      referenceNo: 'RENT-SEP-26',
      narration: 'Shop monthly rent paid for September 2026',
      totalAmount: 8500.00,
      status: 'POSTED',
      createdAt: now,
      updatedAt: now,
      ledgerEntries: [
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000611',
          voucherId: '00000000-0000-0000-0000-000000000504',
          accountId: '00000000-0000-0000-0000-000000000220',
          accountName: 'Shop Rent Expense',
          accountCode: 'EXP_RENT',
          entryDate: now,
          debit: 8500.00,
          credit: 0.0,
          narration: 'September Shop Rent',
          createdAt: now,
        ),
        LedgerEntry(
          id: '00000000-0000-0000-0000-000000000612',
          voucherId: '00000000-0000-0000-0000-000000000504',
          accountId: '00000000-0000-0000-0000-000000000210',
          accountName: 'HDFC Current Bank A/c',
          accountCode: 'BANK_HDFC',
          entryDate: now,
          debit: 0.0,
          credit: 8500.00,
          narration: 'Paid via Net Banking',
          createdAt: now,
        ),
      ],
    );

    _mockVouchers.addAll([salVoucher, purVoucher, recVoucher, expVoucher]);

    _sequenceCounters['SALE'] = 1;
    _sequenceCounters['PURCHASE'] = 1;
    _sequenceCounters['RECEIPT'] = 1;
    _sequenceCounters['EXPENSE'] = 1;
  }

  String _getPrefixForType(String type) {
    switch (type) {
      case 'SALE':
        return 'SAL';
      case 'PURCHASE':
        return 'PUR';
      case 'RECEIPT':
        return 'REC';
      case 'PAYMENT':
        return 'PAY';
      case 'EXPENSE':
        return 'EXP';
      case 'CONTRA':
        return 'CTR';
      case 'JOURNAL':
        return 'JRN';
      case 'CREDIT_NOTE':
        return 'CRN';
      case 'DEBIT_NOTE':
        return 'DBN';
      case 'STOCK_ADJUSTMENT':
        return 'STK';
      default:
        return 'VCH';
    }
  }

  @override
  Future<String> getNextVoucherNumber(VoucherType type) async {
    String dbType = 'SALE';
    switch (type) {
      case VoucherType.sale:
        dbType = 'SALE';
        break;
      case VoucherType.purchase:
        dbType = 'PURCHASE';
        break;
      case VoucherType.receipt:
        dbType = 'RECEIPT';
        break;
      case VoucherType.payment:
        dbType = 'PAYMENT';
        break;
      case VoucherType.expense:
        dbType = 'EXPENSE';
        break;
      case VoucherType.contra:
        dbType = 'CONTRA';
        break;
      case VoucherType.journal:
        dbType = 'JOURNAL';
        break;
      case VoucherType.creditNote:
        dbType = 'CREDIT_NOTE';
        break;
      case VoucherType.debitNote:
        dbType = 'DEBIT_NOTE';
        break;
      case VoucherType.stockAdjustment:
        dbType = 'STOCK_ADJUSTMENT';
        break;
    }

    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('generate_next_voucher_no', params: {
            'p_company_id': defaultCompanyId,
            'p_financial_year_id': defaultFinancialYearId,
            'p_voucher_type': dbType,
          });
          if (res != null) return res as String;
        }
      } catch (_) {
        // Fallback to local sequence
      }
    }

    final curr = _sequenceCounters[dbType] ?? 0;
    final next = curr + 1;
    final prefix = _getPrefixForType(dbType);
    return '$prefix-${next.toString().padLeft(6, '0')}';
  }

  @override
  Future<List<Voucher>> getVouchers({
    VoucherType? type,
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
    int limit = 100,
    int offset = 0,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          var query = client.from('vouchers').select('''
            *,
            contacts(name, contact_type),
            ledger_entries(*, accounts(name, code)),
            voucher_items(*, products(name, sku)),
            inventory_movements(*, products(name))
          ''');

          if (type != null) {
            query = query.eq('voucher_type', _mapVoucherTypeToDb(type));
          }
          if (startDate != null) {
            query = query.gte('voucher_date', startDate.toIso8601String().split('T').first);
          }
          if (endDate != null) {
            query = query.lte('voucher_date', endDate.toIso8601String().split('T').first);
          }
          if (searchQuery != null && searchQuery.trim().isNotEmpty) {
            query = query.or('voucher_no.ilike.%$searchQuery%,reference_no.ilike.%$searchQuery%,narration.ilike.%$searchQuery%');
          }

          final response = await query
              .order('voucher_date', ascending: false)
              .order('created_at', ascending: false)
              .range(offset, offset + limit - 1);

          return (response as List<dynamic>).map((e) => Voucher.fromJson(e)).toList();
        }
      } catch (e) {
        // Fallback gracefully to mock data
      }
    }

    var list = List<Voucher>.from(_mockVouchers);

    if (type != null) {
      final dbType = _mapVoucherTypeToDb(type);
      list = list.where((v) => v.voucherType == dbType).toList();
    }

    if (startDate != null) {
      list = list.where((v) => v.voucherDate.isAfter(startDate.subtract(const Duration(days: 1)))).toList();
    }

    if (endDate != null) {
      list = list.where((v) => v.voucherDate.isBefore(endDate.add(const Duration(days: 1)))).toList();
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.toLowerCase();
      list = list.where((v) =>
          v.voucherNo.toLowerCase().contains(q) ||
          (v.referenceNo?.toLowerCase().contains(q) ?? false) ||
          (v.narration?.toLowerCase().contains(q) ?? false) ||
          (v.contactName?.toLowerCase().contains(q) ?? false)).toList();
    }

    list.sort((a, b) => b.voucherDate.compareTo(a.voucherDate));
    return list.skip(offset).take(limit).toList();
  }

  @override
  Future<Voucher> getVoucherById(String id) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client
              .from('vouchers')
              .select('''
                *,
                contacts(name, contact_type),
                ledger_entries(*, accounts(name, code)),
                voucher_items(*, products(name, sku)),
                inventory_movements(*, products(name))
              ''')
              .eq('id', id)
              .single();
          return Voucher.fromJson(res);
        }
      } catch (e) {
        // Fallback to local
      }
    }

    final match = _mockVouchers.firstWhere(
      (v) => v.id == id,
      orElse: () => throw DatabaseException('Voucher not found with ID: $id'),
    );
    return match;
  }

  @override
  Future<Voucher> postVoucher(VoucherPostRequest request) async {
    // 1. Strict pre-flight double-entry validation
    try {
      request.validate();
    } catch (e) {
      if (e is ArgumentError) {
        throw ValidationException(e.message?.toString() ?? e.toString());
      }
      rethrow;
    }

    // Duplicate Voucher Number Check
    if (request.voucherNo != null && request.voucherNo!.trim().isNotEmpty) {
      final dupVoucherNo = _mockVouchers.any(
        (v) => v.companyId == request.companyId &&
               v.voucherNo.trim().toLowerCase() == request.voucherNo!.trim().toLowerCase(),
      );
      if (dupVoucherNo) {
        throw ValidationException('Duplicate voucher number "${request.voucherNo}" already exists.');
      }
    }

    // Contact Role & Active State Validation
    if (masterRepository != null && request.contactId != null && request.contactId!.isNotEmpty) {
      await masterRepository!.validatePartyEligibility(
        companyId: request.companyId,
        partyId: request.contactId!,
        voucherType: request.voucherType,
      );
    }

    // Product Existence & Business Isolation Check
    if (masterRepository != null && request.voucherItems.isNotEmpty) {
      final products = await masterRepository!.getProducts(companyId: request.companyId);
      for (final item in request.voucherItems) {
        final exists = products.any((p) => p.id == item.productId);
        if (!exists) {
          throw ValidationException('Product with ID "${item.productId}" does not exist in the business catalog.');
        }
      }
    }

    // Credit Purchase Contact Check
    if ((request.voucherType == 'PURCHASE' || request.purchaseType == 'CREDIT') &&
        (request.paymentAccountId == null || request.paymentAccountId!.isEmpty) &&
        (request.paymentMode == null || request.paymentMode == 'CREDIT' || request.paymentMode!.isEmpty)) {
      if (request.contactId == null || request.contactId!.trim().isEmpty) {
        throw const ValidationException('Credit purchase requires a valid supplier contact.');
      }
    }

    // Credit Sale Contact Check
    if ((request.voucherType == 'SALE' || request.voucherType == 'SALES' || request.salesType == 'CREDIT') &&
        (request.salesType == 'CREDIT' || request.paymentMode == 'CREDIT' || (request.paymentMode == null && request.paymentAccountId == null))) {
      if (request.contactId == null || request.contactId!.trim().isEmpty) {
        throw const ValidationException('Credit sale requires a valid customer contact.');
      }
    }

    // Payment / Receipt Party & Amount Validation
    if (request.voucherType == 'PAYMENT' || request.voucherType == 'RECEIPT') {
      if (request.contactId == null || request.contactId!.trim().isEmpty) {
        throw ValidationException('${request.voucherType == "PAYMENT" ? "Payment" : "Receipt"} voucher requires a valid party.');
      }
      if (request.totalAmount <= 0) {
        throw const ValidationException('Voucher amount must be greater than zero.');
      }
    }

    // Allocation Validations (A8 Rules)
    if (request.allocations != null && request.allocations!.isNotEmpty) {
      double allocSum = 0.0;
      final Set<String> targetIds = {};
      for (final rawAlloc in request.allocations!) {
        final double allocAmt = (rawAlloc is VoucherAllocationInput)
            ? rawAlloc.amount
            : (rawAlloc is Map)
                ? ((rawAlloc['amount'] as num?)?.toDouble() ?? 0.0)
                : ((rawAlloc as dynamic).amount as num).toDouble();
        final String againstId = (rawAlloc is VoucherAllocationInput)
            ? rawAlloc.againstVoucherId
            : (rawAlloc is Map)
                ? ((rawAlloc['against_voucher_id'] ?? rawAlloc['againstVoucherId'])?.toString() ?? '')
                : ((rawAlloc as dynamic).againstVoucherId?.toString() ?? '');

        if (allocAmt <= 0) {
          throw const ValidationException('Allocation amount must be greater than zero.');
        }
        if (targetIds.contains(againstId)) {
          throw const ValidationException('Duplicate allocation against the same bill is not allowed in a single voucher.');
        }
        targetIds.add(againstId);

        allocSum += allocAmt;
        if (againstId.isNotEmpty) {
          final pendingBills = await getBillWiseOutstanding(
            companyId: request.companyId,
            statusFilter: 'ALL',
          );
          final match = pendingBills.where((b) => b.voucherId == againstId).toList();
          if (match.isEmpty) {
            throw ValidationException('Target bill with ID "$againstId" was not found in company catalog, or belongs to another business, or is invalid.');
          }
          final targetBill = match.first;
          if (request.contactId != null && targetBill.contactId.isNotEmpty && targetBill.contactId != request.contactId) {
            throw const ValidationException('Allocation against bill belonging to a different party is disallowed.');
          }
          if (request.voucherType == 'PAYMENT' && targetBill.voucherType != 'PURCHASE') {
            throw const ValidationException('Payment voucher can only be allocated against Purchase bills.');
          }
          if (request.voucherType == 'RECEIPT' && targetBill.voucherType != 'SALE') {
            throw const ValidationException('Receipt voucher can only be allocated against Sales invoices.');
          }
          if (targetBill.outstandingAmount <= 0.001) {
            throw ValidationException('Bill "${targetBill.voucherNo}" is already fully settled.');
          }
          if (allocAmt > targetBill.outstandingAmount + 0.001) {
            throw ValidationException(
              'Overpayment violation: Allocation amount (₹$allocAmt) exceeds bill pending balance (₹${targetBill.outstandingAmount}).',
            );
          }
        }
      }
      if (allocSum > request.totalAmount + 0.001) {
        throw ValidationException(
          'Over-allocation violation: Total allocation amount (₹$allocSum) exceeds voucher amount (₹${request.totalAmount}).',
        );
      }
    }

    // Duplicate Supplier Invoice Check
    if (request.voucherType == 'PURCHASE' && request.contactId != null && request.contactId!.isNotEmpty) {
      final invNo = request.referenceNo?.trim();
      if (invNo != null && invNo.isNotEmpty) {
        final existing = _mockVouchers.firstWhere(
          (v) => v.companyId == request.companyId &&
                 v.contactId == request.contactId &&
                 v.status != 'CANCELLED' &&
                 v.voucherType == 'PURCHASE' &&
                 v.referenceNo != null &&
                 v.referenceNo!.trim().toLowerCase() == invNo.toLowerCase(),
          orElse: () => Voucher(
            id: '',
            companyId: '',
            financialYearId: '',
            voucherNo: '',
            voucherType: '',
            voucherDate: DateTime.now(),
            totalAmount: 0,
            status: '',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
        if (existing.id.isNotEmpty) {
          throw ValidationException('Duplicate supplier invoice number "$invNo" for supplier.');
        }
      }
    }

    // 2. Pre-flight Negative Stock Validation (Phase 6 requirement)
    if (inventoryRepository != null) {
      final allowNegative = await inventoryRepository!.getNegativeStockAllowed();
      if (!allowNegative) {
        for (final m in request.inventoryMovements) {
          final isOutward = m.quantity < 0 ||
              m.movementType == 'SALE' ||
              m.movementType == 'SALE_OUT' ||
              m.movementType == 'PURCHASE_RETURN' ||
              m.movementType == 'PURCHASE_RETURN_OUT' ||
              m.movementType == 'ADJUSTMENT_OUT';
          if (isOutward) {
            final available = await inventoryRepository!.getProductCurrentStock(m.productId);
            if (available < m.quantity.abs()) {
              throw DatabaseException(
                'Insufficient stock available. Product has $available in stock, but ${m.quantity.abs()} was requested.',
              );
            }
          }
        }
      }
    }

    final now = DateTime.now();

    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          String? voucherId;
          try {
            if (request.voucherType == 'SALE' || request.voucherType == 'SALES') {
              final res = await client.rpc('post_sales_voucher_v3', params: request.toSalesRpcParams());
              voucherId = res as String?;
            } else if (request.voucherType == 'PURCHASE' || request.voucherType == 'PURCHASES') {
              final res = await client.rpc('post_purchase_voucher_v3', params: request.toPurchaseRpcParams());
              voucherId = res as String?;
            } else if (request.voucherType == 'PAYMENT') {
              final res = await client.rpc('post_payment_voucher_v3', params: request.toPaymentRpcParams());
              voucherId = res as String?;
            } else if (request.voucherType == 'RECEIPT') {
              final res = await client.rpc('post_receipt_voucher_v3', params: request.toReceiptRpcParams());
              voucherId = res as String?;
            } else {
              final res = await client.rpc('post_voucher_v2', params: request.toRpcParams());
              voucherId = res as String?;
            }
          } catch (_) {
            final params = Map<String, dynamic>.from(request.toRpcParams());
            params.remove('p_voucher_items');
            final res = await client.rpc('post_voucher', params: params);
            voucherId = res as String?;
          }

          if (voucherId != null) {
            return await getVoucherById(voucherId);
          }
        }
      } catch (e) {
        throw DatabaseException('Failed to post voucher atomically: ${e.toString()}');
      }
    }

    // Dev/Test atomic in-memory posting
    final timestamp = now.microsecondsSinceEpoch;
    final voucherId = 'vch-$timestamp-${++_mockVoucherCounter}';
    final nextSeq = (_sequenceCounters[request.voucherType] ?? 0) + 1;
    _sequenceCounters[request.voucherType] = nextSeq;

    final voucherNo = request.voucherNo?.isNotEmpty == true
        ? request.voucherNo!
        : '${_getPrefixForType(request.voucherType)}-${nextSeq.toString().padLeft(6, '0')}';

    var ledgerIdx = 0;
    final ledgerEntries = request.ledgerEntries.map((e) {
      ledgerIdx++;
      return LedgerEntry(
        id: 'led-$timestamp-$ledgerIdx',
        voucherId: voucherId,
        accountId: e.accountId,
        entryDate: request.voucherDate,
        debit: e.debit,
        credit: e.credit,
        narration: e.narration ?? request.narration,
        createdAt: now,
      );
    }).toList();

    var itemIdx = 0;
    final voucherItems = request.voucherItems.map((item) {
      itemIdx++;
      return VoucherItem(
        id: 'item-$timestamp-$itemIdx',
        voucherId: voucherId,
        productId: item.productId,
        quantity: item.quantity,
        unitRate: item.unitRate,
        discountAmount: item.discountAmount,
        taxRateId: item.taxRateId,
        taxAmount: item.taxAmount,
        totalAmount: item.totalAmount,
        createdAt: now,
      );
    }).toList();

    var movIdx = 0;
    final inventoryMovements = request.inventoryMovements.map((m) {
      movIdx++;
      return InventoryMovement(
        id: 'mov-$timestamp-$movIdx',
        companyId: request.companyId,
        productId: m.productId,
        voucherId: voucherId,
        movementType: m.movementType,
        quantity: m.quantity,
        unitRate: m.unitRate,
        totalValue: m.totalValue,
        movementDate: request.voucherDate,
        createdAt: now,
      );
    }).toList();

    final createdVoucher = Voucher(
      id: voucherId,
      companyId: request.companyId,
      financialYearId: request.financialYearId,
      voucherNo: voucherNo,
      voucherType: request.voucherType,
      voucherDate: request.voucherDate,
      referenceNo: request.referenceNo,
      contactId: request.contactId,
      salesType: request.salesType,
      purchaseType: request.purchaseType,
      paymentMode: request.paymentMode,
      paymentAccountId: request.paymentAccountId,
      narration: request.narration,
      subtotal: request.subtotal,
      discountAmount: request.discountAmount,
      taxAmount: request.taxAmount,
      totalAmount: request.totalAmount,
      dueDate: request.dueDate,
      allocations: request.allocations,
      status: request.status ?? 'POSTED',
      createdAt: now,
      updatedAt: now,
      ledgerEntries: ledgerEntries,
      voucherItems: voucherItems,
      inventoryMovements: inventoryMovements,
    );

    _mockVouchers.insert(0, createdVoucher);

    if (createdVoucher.status != 'DRAFT') {
      if (createdVoucher.contactId != null && createdVoucher.contactId!.isNotEmpty) {
        SupabaseMasterRepository.recordMockVoucher(
          partyId: createdVoucher.contactId!,
          voucherType: createdVoucher.voucherType,
          companyId: createdVoucher.companyId,
        );
      }

      // Record stock movements in inventory repository
      if (inventoryRepository != null && createdVoucher.inventoryMovements != null) {
        for (final m in createdVoucher.inventoryMovements!) {
          await inventoryRepository!.recordMovement(StockMovement(
            id: m.id,
            companyId: createdVoucher.companyId,
            productId: m.productId,
            productName: m.productName,
            voucherId: createdVoucher.id,
            voucherNo: createdVoucher.voucherNo,
            voucherType: createdVoucher.voucherType,
            movementType: m.movementType,
            quantity: m.quantity,
            unitRate: m.unitRate,
            totalValue: m.totalValue,
            movementDate: m.movementDate,
            reference: createdVoucher.referenceNo ?? createdVoucher.voucherNo,
            narration: createdVoucher.narration,
            createdAt: now,
          ));
        }
      }
    }

    return createdVoucher;
  }

  @override
  Future<Voucher> postDraftVoucher(
    String voucherId, {
    List<LedgerEntryInput>? ledgerEntries,
    List<InventoryMovementInput>? inventoryMovements,
    List<VoucherItemInput>? voucherItems,
  }) async {
    final index = _mockVouchers.indexWhere((v) => v.id == voucherId);
    if (index == -1) {
      throw DatabaseException('Draft voucher not found with ID: $voucherId');
    }

    final draft = _mockVouchers[index];
    if (draft.status != 'DRAFT') {
      throw ValidationException('Voucher "${draft.voucherNo}" is in ${draft.status} status and cannot be posted from draft.');
    }
    final now = DateTime.now();

    List<LedgerEntry>? newLedgerEntries;
    if (ledgerEntries != null && ledgerEntries.isNotEmpty) {
      var lIdx = 0;
      newLedgerEntries = ledgerEntries.map((e) {
        lIdx++;
        return LedgerEntry(
          id: 'led-${now.microsecondsSinceEpoch}-${++_mockVoucherCounter}-$lIdx',
          voucherId: voucherId,
          accountId: e.accountId,
          entryDate: draft.voucherDate,
          debit: e.debit,
          credit: e.credit,
          narration: e.narration ?? draft.narration,
          createdAt: now,
        );
      }).toList();
    } else {
      newLedgerEntries = draft.ledgerEntries;
    }

    List<InventoryMovement>? newMovements;
    if (inventoryMovements != null && inventoryMovements.isNotEmpty) {
      var mIdx = 0;
      newMovements = inventoryMovements.map((m) {
        mIdx++;
        return InventoryMovement(
          id: 'mov-${now.microsecondsSinceEpoch}-${++_mockVoucherCounter}-$mIdx',
          companyId: draft.companyId,
          productId: m.productId,
          voucherId: voucherId,
          movementType: m.movementType,
          quantity: m.quantity,
          unitRate: m.unitRate,
          totalValue: m.totalValue,
          movementDate: draft.voucherDate,
          createdAt: now,
        );
      }).toList();
    } else {
      newMovements = draft.inventoryMovements;
    }

    // Stock availability validation for outward movements
    if (inventoryRepository != null && newMovements != null) {
      final allowNegative = await inventoryRepository!.getNegativeStockAllowed();
      if (!allowNegative) {
        for (final m in newMovements) {
          final isOutward = m.quantity < 0 ||
              m.movementType == 'SALE' ||
              m.movementType == 'SALE_OUT' ||
              m.movementType == 'PURCHASE_RETURN' ||
              m.movementType == 'PURCHASE_RETURN_OUT' ||
              m.movementType == 'ADJUSTMENT_OUT';
          if (isOutward) {
            final available = await inventoryRepository!.getProductCurrentStock(m.productId);
            if (available < m.quantity.abs()) {
              throw DatabaseException(
                'Insufficient stock available. Product has $available in stock, but ${m.quantity.abs()} was requested.',
              );
            }
          }
        }
      }
    }

    final promoted = draft.copyWith(
      status: 'POSTED',
      updatedAt: now,
      ledgerEntries: newLedgerEntries,
      inventoryMovements: newMovements,
    );

    _mockVouchers[index] = promoted;

    if (promoted.contactId != null && promoted.contactId!.isNotEmpty) {
      SupabaseMasterRepository.recordMockVoucher(
        partyId: promoted.contactId!,
        voucherType: promoted.voucherType,
        companyId: promoted.companyId,
      );
    }

    if (inventoryRepository != null && newMovements != null) {
      for (final m in newMovements) {
        await inventoryRepository!.recordMovement(StockMovement(
          id: m.id,
          companyId: promoted.companyId,
          productId: m.productId,
          productName: m.productName,
          voucherId: promoted.id,
          voucherNo: promoted.voucherNo,
          voucherType: promoted.voucherType,
          movementType: m.movementType,
          quantity: m.quantity,
          unitRate: m.unitRate,
          totalValue: m.totalValue,
          movementDate: m.movementDate,
          reference: promoted.referenceNo ?? promoted.voucherNo,
          narration: promoted.narration,
          createdAt: now,
        ));
      }
    }

    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          if (promoted.voucherType == 'SALE' || promoted.voucherType == 'SALES') {
            await client.rpc('post_draft_sales_voucher', params: {
              'p_voucher_id': voucherId,
              'p_ledger_entries': newLedgerEntries?.map((e) => e.toJson()).toList() ?? [],
              'p_inventory_movements': newMovements?.map((m) => m.toJson()).toList() ?? [],
            });
          } else if (promoted.voucherType == 'PURCHASE' || promoted.voucherType == 'PURCHASES') {
            await client.rpc('post_draft_purchase_voucher', params: {
              'p_voucher_id': voucherId,
              'p_ledger_entries': newLedgerEntries?.map((e) => e.toJson()).toList() ?? [],
              'p_inventory_movements': newMovements?.map((m) => m.toJson()).toList() ?? [],
            });
          } else if (promoted.voucherType == 'PAYMENT' || promoted.voucherType == 'RECEIPT') {
            await client.rpc('post_draft_payment_receipt_voucher', params: {
              'p_voucher_id': voucherId,
              'p_ledger_entries': newLedgerEntries?.map((e) => e.toJson()).toList() ?? [],
              'p_allocations': promoted.allocations?.map((a) {
                if (a is Map) return a;
                if (a is VoucherAllocationInput) return a.toJson();
                return (a as dynamic).toJson();
              }).toList() ?? [],
            });
          }
        }
      } catch (e) {
        throw DatabaseException('Failed to post draft voucher: ${e.toString()}');
      }
    }

    return promoted;
  }

  @override
  Future<void> cancelVoucher(String id, String reason) async {
    final index = _mockVouchers.indexWhere((v) => v.id == id);
    Voucher? old;
    if (index != -1) {
      old = _mockVouchers[index];
      if (old.status == 'CANCELLED') {
        throw const ValidationException('Voucher is already cancelled.');
      }
      // A8 Protection: Cannot cancel a Purchase Bill or Sales Invoice with active allocations
      final vType = old.voucherType.toUpperCase();
      if (vType == 'PURCHASE' || vType == 'PURCHASES' || vType == 'SALE' || vType == 'SALES') {
        final history = await getBillSettlementHistory(voucherId: id, companyId: old.companyId);
        if (history.isNotEmpty) {
          throw ValidationException(
            'Cannot cancel document "${old.voucherNo}" because it has ${history.length} active settlement allocation(s). Cancel the payment/receipt vouchers first.',
          );
        }
      }
      _mockVouchers[index] = old.copyWith(
        status: 'CANCELLED',
        cancellationReason: reason,
        cancelledAt: DateTime.now(),
        narration: 'CANCELLED: $reason | ${old.narration ?? ''}',
      );
      if (inventoryRepository != null && old.inventoryMovements != null && old.status == 'POSTED') {
        for (final m in old.inventoryMovements!) {
          final isPurchase = old.voucherType == 'PURCHASE' || m.movementType.toUpperCase().startsWith('PURCHASE');
          final reverseType = isPurchase ? 'PURCHASE_RETURN' : 'SALES_RETURN';
          final reverseQty = m.quantity.abs();
          await inventoryRepository!.recordMovement(StockMovement(
            id: 'mov-cancel-${DateTime.now().microsecondsSinceEpoch}-${++_mockVoucherCounter}',
            companyId: old.companyId,
            productId: m.productId,
            productName: m.productName,
            voucherId: old.id,
            voucherNo: old.voucherNo,
            voucherType: old.voucherType,
            movementType: reverseType,
            quantity: reverseQty,
            unitRate: m.unitRate,
            totalValue: m.totalValue,
            movementDate: DateTime.now(),
            reference: 'CANCELLED: ${old.voucherNo}',
            narration: reason,
            createdAt: DateTime.now(),
          ));
        }
      }
    }
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final vType = old?.voucherType.toUpperCase();
          if (vType == 'SALE' || vType == 'SALES') {
            await client.rpc('cancel_sales_voucher', params: {
              'p_voucher_id': id,
              'p_reason': reason,
            });
          } else if (vType == 'PURCHASE' || vType == 'PURCHASES') {
            await client.rpc('cancel_purchase_voucher', params: {
              'p_voucher_id': id,
              'p_reason': reason,
            });
          } else if (vType == 'PAYMENT' || vType == 'RECEIPT') {
            await client.rpc('cancel_payment_receipt_voucher', params: {
              'p_voucher_id': id,
              'p_reason': reason,
            });
          } else {
            await client
                .from('vouchers')
                .update({'status': 'CANCELLED', 'cancellation_reason': reason, 'narration': 'CANCELLED: $reason'})
                .eq('id', id);
          }
        }
      } catch (e) {
        // Fallback
      }
    }
        throw DatabaseException('Failed to cancel voucher: ${e.toString()}');
      }
    }
  }

  String _mapVoucherTypeToDb(VoucherType type) {
    switch (type) {
      case VoucherType.sale:
        return 'SALE';
      case VoucherType.purchase:
        return 'PURCHASE';
      case VoucherType.receipt:
        return 'RECEIPT';
      case VoucherType.payment:
        return 'PAYMENT';
      case VoucherType.expense:
        return 'EXPENSE';
      case VoucherType.contra:
        return 'CONTRA';
      case VoucherType.journal:
        return 'JOURNAL';
      case VoucherType.creditNote:
        return 'CREDIT_NOTE';
      case VoucherType.debitNote:
        return 'DEBIT_NOTE';
      case VoucherType.stockAdjustment:
        return 'STOCK_ADJUSTMENT';
    }
  }

  @override
  Future<PartyLedgerStatement> getPartyLedgerStatement({
    required String companyId,
    required String contactId,
    DateTime? fromDate,
    DateTime? toDate,
    String? voucherTypeFilter,
    bool? includeCancelled,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_party_ledger_statement', params: {
            'p_company_id': companyId,
            'p_contact_id': contactId,
            'p_from_date': (fromDate ?? DateTime(2000, 1, 1)).toIso8601String().split('T').first,
            'p_to_date': (toDate ?? DateTime(2099, 12, 31)).toIso8601String().split('T').first,
            'p_voucher_type': voucherTypeFilter ?? 'ALL',
            'p_include_cancelled': includeCancelled ?? false,
          });
          if (res is List) {
            final entries = res.map((item) => PartyLedgerEntry.fromJson(item as Map<String, dynamic>)).toList();
            final contacts = await masterRepository?.getContacts(companyId: companyId) ?? [];
            final contactMatch = contacts.where((c) => c.id == contactId).toList();
            final c = contactMatch.isNotEmpty ? contactMatch.first : null;
            final totalDr = entries.where((e) => e.status != 'CANCELLED').fold<double>(0.0, (s, e) => s + e.debit);
            final totalCr = entries.where((e) => e.status != 'CANCELLED').fold<double>(0.0, (s, e) => s + e.credit);
            final closing = entries.isNotEmpty ? entries.last.runningBalance : (c?.openingBalance ?? 0.0);
            final closingType = entries.isNotEmpty ? entries.last.runningBalanceType : (c?.openingBalanceType ?? 'DR');
            return PartyLedgerStatement(
              contactId: contactId,
              contactName: c?.name ?? 'Party',
              contactType: c?.contactType.name.toUpperCase() ?? 'CUSTOMER',
              mobile: c?.mobile,
              email: c?.email,
              gstin: c?.gstin,
              ledgerAccountId: c?.ledgerAccountId,
              dateFrom: fromDate ?? DateTime(2000, 1, 1),
              dateTo: toDate ?? DateTime(2099, 12, 31),
              openingBalance: c?.openingBalance ?? 0.0,
              openingBalanceType: c?.openingBalanceType ?? 'DR',
              entries: entries,
              totalDebit: totalDr,
              totalCredit: totalCr,
              closingBalance: closing,
              closingBalanceType: closingType,
            );
          }
        }
      } catch (_) {
        // Fallback to local
      }
    }

    Contact? contact;
    if (masterRepository != null) {
      try {
        final contacts = await masterRepository!.getContacts(companyId: companyId, includeInactive: true);
        final match = contacts.where((c) => c.id == contactId).toList();
        if (match.isNotEmpty) {
          contact = match.first;
        }
      } catch (_) {}
    }

    if (contact == null) {
      throw ValidationException('Contact not found with ID: $contactId');
    }

    final start = fromDate ?? DateTime(2000, 1, 1);
    final end = toDate ?? DateTime(2099, 12, 31);

    // 1. Calculate prior movements (before `start`) to find effective opening balance at `start`
    final priorVouchers = _mockVouchers.where((v) {
      if (v.companyId != companyId) return false;
      if (v.contactId != contactId) return false;
      if (v.status == 'DRAFT' || v.status == 'CANCELLED') return false;
      return v.voucherDate.isBefore(start);
    }).toList();

    double priorDr = 0.0;
    double priorCr = 0.0;
    for (final v in priorVouchers) {
      double dr = 0.0;
      double cr = 0.0;
      if (v.ledgerEntries != null && contact.ledgerAccountId != null) {
        final match = v.ledgerEntries!.where((l) => l.accountId == contact!.ledgerAccountId).toList();
        if (match.isNotEmpty) {
          dr = match.fold(0.0, (s, l) => s + l.debit);
          cr = match.fold(0.0, (s, l) => s + l.credit);
        } else {
          final isDr = v.voucherType == 'SALE' || v.voucherType == 'SALES' || v.voucherType == 'PAYMENT' || v.voucherType == 'DEBIT_NOTE';
          dr = isDr ? v.totalAmount : 0.0;
          cr = isDr ? 0.0 : v.totalAmount;
        }
      } else {
        final isDr = v.voucherType == 'SALE' || v.voucherType == 'SALES' || v.voucherType == 'PAYMENT' || v.voucherType == 'DEBIT_NOTE';
        dr = isDr ? v.totalAmount : 0.0;
        cr = isDr ? 0.0 : v.totalAmount;
      }
      priorDr += dr;
      priorCr += cr;
    }

    final masterOpBal = contact.openingBalance;
    final masterOpType = contact.openingBalanceType.toUpperCase();
    final masterSigned = masterOpType == 'DR' ? masterOpBal : -masterOpBal;
    final effectiveSignedOp = masterSigned + (priorDr - priorCr);

    final openingBalance = effectiveSignedOp.abs();
    final openingBalanceType = effectiveSignedOp >= 0 ? 'DR' : 'CR';

    // 2. Statement period vouchers
    final vouchers = _mockVouchers.where((v) {
      if (v.companyId != companyId) return false;
      if (v.contactId != contactId) return false;
      if (v.status == 'DRAFT') return false;
      if (includeCancelled != true && v.status == 'CANCELLED') return false;
      if (v.voucherDate.isBefore(start) || v.voucherDate.isAfter(end)) return false;
      if (voucherTypeFilter != null && voucherTypeFilter != 'ALL' && v.voucherType != voucherTypeFilter) return false;
      return true;
    }).toList();

    // Sort chronologically
    vouchers.sort((a, b) {
      final c = a.voucherDate.compareTo(b.voucherDate);
      return c != 0 ? c : a.id.compareTo(b.id);
    });

    List<PartyLedgerEntry> entries = [];
    double runningSigned = effectiveSignedOp;

    for (final v in vouchers) {
      double dr = 0.0;
      double cr = 0.0;
      String opposingAccount = '';
      if (v.ledgerEntries != null && contact.ledgerAccountId != null) {
        final match = v.ledgerEntries!.where((l) => l.accountId == contact!.ledgerAccountId).toList();
        if (match.isNotEmpty) {
          dr = match.fold(0.0, (s, l) => s + l.debit);
          cr = match.fold(0.0, (s, l) => s + l.credit);
        } else {
          final isDr = v.voucherType == 'SALE' || v.voucherType == 'SALES' || v.voucherType == 'PAYMENT' || v.voucherType == 'DEBIT_NOTE';
          dr = isDr ? v.totalAmount : 0.0;
          cr = isDr ? 0.0 : v.totalAmount;
        }
        final others = v.ledgerEntries!.where((l) => l.accountId != contact!.ledgerAccountId).toList();
        if (others.isNotEmpty) {
          opposingAccount = others.map((l) => l.accountName).where((n) => n != null && n.isNotEmpty).toSet().join(', ');
        }
      } else {
        final isDr = v.voucherType == 'SALE' || v.voucherType == 'SALES' || v.voucherType == 'PAYMENT' || v.voucherType == 'DEBIT_NOTE';
        dr = isDr ? v.totalAmount : 0.0;
        cr = isDr ? 0.0 : v.totalAmount;
      }

      if (v.status != 'CANCELLED') {
        runningSigned += (dr - cr);
      }

      // Bill-wise settled and outstanding amounts for SALE / PURCHASE
      double settled = 0.0;
      double outstanding = 0.0;
      if (v.voucherType == 'SALE' || v.voucherType == 'SALES' || v.voucherType == 'PURCHASE' || v.voucherType == 'PURCHASES') {
        final outstandings = await getBillWiseOutstanding(companyId: companyId, contactId: contactId, statusFilter: 'ALL');
        final match = outstandings.where((o) => o.voucherId == v.id).toList();
        if (match.isNotEmpty) {
          settled = match.first.settledAmount;
          outstanding = match.first.outstandingAmount;
        } else {
          settled = v.totalAmount;
          outstanding = 0.0;
        }
      }

      final particularsText = opposingAccount.isNotEmpty
          ? opposingAccount
          : (v.narration?.isNotEmpty == true
              ? v.narration!
              : (v.referenceNo?.isNotEmpty == true ? v.referenceNo! : v.voucherType));

      entries.add(PartyLedgerEntry(
        entryId: v.id,
        voucherId: v.id,
        voucherNo: v.voucherNo,
        voucherType: v.voucherType,
        date: v.voucherDate,
        particulars: particularsText,
        referenceNo: v.referenceNo,
        debit: dr,
        credit: cr,
        runningBalance: runningSigned.abs(),
        runningBalanceType: runningSigned >= 0 ? 'DR' : 'CR',
        status: v.status,
        narration: v.narration,
        settledAmount: settled,
        outstandingAmount: outstanding,
      ));
    }

    final totalDr = entries.where((e) => e.status != 'CANCELLED').fold<double>(0.0, (sum, e) => sum + e.debit);
    final totalCr = entries.where((e) => e.status != 'CANCELLED').fold<double>(0.0, (sum, e) => sum + e.credit);

    final closingSigned = effectiveSignedOp + totalDr - totalCr;

    final outstandings = await getBillWiseOutstanding(companyId: companyId, contactId: contactId, statusFilter: 'POSTED');
    final totalOutstanding = outstandings.fold<double>(0.0, (sum, o) => sum + o.outstandingAmount);

    return PartyLedgerStatement(
      contactId: contactId,
      contactName: contact.name,
      contactType: contact.contactType.name.toUpperCase(),
      mobile: contact.mobile,
      email: contact.email,
      gstin: contact.gstin,
      ledgerAccountId: contact.ledgerAccountId,
      dateFrom: start,
      dateTo: end,
      openingBalance: openingBalance,
      openingBalanceType: openingBalanceType,
      entries: entries,
      totalDebit: totalDr,
      totalCredit: totalCr,
      closingBalance: closingSigned.abs(),
      closingBalanceType: closingSigned >= 0 ? 'DR' : 'CR',
      totalOutstanding: totalOutstanding,
    );
  }

  @override
  Future<List<PartyLedgerSummaryItem>> getPartyLedgerSummaries({
    required String companyId,
    String? search,
    String? roleFilter,
    String? partyTypeFilter,
    String? searchQuery,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_party_ledger_summaries', params: {
            'p_company_id': companyId,
            'p_contact_type': roleFilter ?? partyTypeFilter,
            'p_search_query': search ?? searchQuery,
          });
          if (res is List) {
            return res.map((item) => PartyLedgerSummaryItem.fromJson(item as Map<String, dynamic>)).toList();
          }
        }
      } catch (_) {
        // Fallback to local
      }
    }

    List<Contact> contacts = [];
    if (masterRepository != null) {
      try {
        contacts = await masterRepository!.getContacts(companyId: companyId);
      } catch (_) {}
    }

    final query = (search ?? searchQuery ?? '').trim().toLowerCase();
    final rFilter = (roleFilter ?? partyTypeFilter ?? '').trim().toUpperCase();

    List<PartyLedgerSummaryItem> summaries = [];
    for (final c in contacts) {
      if (rFilter.isNotEmpty && rFilter != 'ALL') {
        final cType = c.contactType.name.toUpperCase();
        if (cType != rFilter) {
          continue;
        }
      }

      if (query.isNotEmpty) {
        final matchName = c.name.toLowerCase().contains(query);
        final matchPhone = (c.mobile ?? '').toLowerCase().contains(query);
        final matchGst = (c.gstin ?? '').toLowerCase().contains(query);
        if (!matchName && !matchPhone && !matchGst) continue;
      }

      final statement = await getPartyLedgerStatement(
        companyId: companyId,
        contactId: c.id,
      );

      summaries.add(PartyLedgerSummaryItem(
        contactId: c.id,
        contactName: c.name,
        contactType: c.contactType.name.toUpperCase(),
        mobile: c.mobile,
        email: c.email,
        gstin: c.gstin,
        openingBalance: statement.openingBalance,
        openingBalanceType: statement.openingBalanceType,
        totalDebit: statement.totalDebit,
        totalCredit: statement.totalCredit,
        closingBalance: statement.closingBalance,
        closingBalanceType: statement.closingBalanceType,
        billwiseOutstanding: statement.totalOutstanding,
      ));
    }

    return summaries;
  }

  @override
  Future<RegisterReportData> getPurchaseRegister({
    required String companyId,
    required DateTime fromDate,
    required DateTime toDate,
    String? contactId,
    String? statusFilter,
    String? searchQuery,
    int? limit,
    int? offset,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_purchase_register', params: {
            'p_company_id': companyId,
            'p_from_date': fromDate.toIso8601String().split('T')[0],
            'p_to_date': toDate.toIso8601String().split('T')[0],
            'p_contact_id': contactId,
            'p_status': statusFilter ?? 'POSTED',
            'p_search_query': searchQuery,
            'p_limit': limit ?? 100,
            'p_offset': offset ?? 0,
          });
          if (res is List) {
            final entries = res.map((item) => RegisterEntry.fromJson(item as Map<String, dynamic>)).toList();
            final postedEntries = entries.where((e) => e.status == 'POSTED').toList();
            return RegisterReportData(
              registerType: 'PURCHASE',
              fromDate: fromDate,
              toDate: toDate,
              entries: entries,
              totalDocuments: entries.length,
              totalTaxable: postedEntries.fold(0.0, (s, e) => s + e.taxableAmount),
              totalDiscount: postedEntries.fold(0.0, (s, e) => s + e.discountAmount),
              totalTax: postedEntries.fold(0.0, (s, e) => s + e.taxAmount),
              totalValue: postedEntries.fold(0.0, (s, e) => s + e.totalAmount),
              totalOutstanding: postedEntries.fold(0.0, (s, e) => s + e.outstandingAmount),
            );
          }
        }
      } catch (_) {
        // Fallback to local
      }
    }

    final start = DateTime(fromDate.year, fromDate.month, fromDate.day);
    final end = DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59, 999);
    final status = statusFilter ?? 'POSTED';
    final vouchers = _mockVouchers.where((v) {
      if (v.companyId != companyId) return false;
      final type = v.voucherType.toUpperCase();
      if (type != 'PURCHASE' && type != 'PURCHASES') return false;
      if (v.voucherDate.isBefore(start) || v.voucherDate.isAfter(end)) return false;
      if (contactId != null && v.contactId != contactId) return false;
      if (status != 'ALL' && v.status != status) return false;
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.trim().toLowerCase();
        final matchNo = v.voucherNo.toLowerCase().contains(q);
        final matchRef = (v.referenceNo ?? '').toLowerCase().contains(q);
        final matchParty = (v.contactName ?? '').toLowerCase().contains(q);
        if (!matchNo && !matchRef && !matchParty) return false;
      }
      return true;
    }).toList();

    vouchers.sort((a, b) {
      final c = b.voucherDate.compareTo(a.voucherDate);
      if (c != 0) return c;
      final d = b.voucherNo.compareTo(a.voucherNo);
      return d != 0 ? d : a.id.compareTo(b.id);
    });

    List<Contact> contacts = [];
    if (masterRepository != null) {
      try {
        contacts = await masterRepository!.getContacts(companyId: companyId);
      } catch (_) {}
    }
    final contactMap = {for (final c in contacts) c.id: c.name};

    var paginated = vouchers;
    if (offset != null && limit != null) {
      paginated = vouchers.skip(offset).take(limit).toList();
    } else if (limit != null) {
      paginated = vouchers.take(limit).toList();
    }

    RegisterEntry mapToEntry(Voucher v) {
      final name = (v.contactName != null && v.contactName!.isNotEmpty)
          ? v.contactName!
          : (contactMap[v.contactId] ?? 'Supplier');
      double settled = 0.0;
      for (final other in _mockVouchers) {
        if (other.status == 'CANCELLED') continue;
        if (other.allocations != null) {
          for (final a in other.allocations!) {
            if (a is Map) {
              final target = a['against_voucher_id'] ?? a['againstVoucherId'];
              if (target == v.id) {
                settled += (a['amount'] as num?)?.toDouble() ?? (a['allocated_amount'] as num?)?.toDouble() ?? 0.0;
              }
            } else {
              try {
                if ((a as dynamic).againstVoucherId == v.id) {
                  settled += ((a as dynamic).amount as num).toDouble();
                }
              } catch (_) {}
            }
          }
        }
      }

      return RegisterEntry(
        id: v.id,
        voucherNo: v.voucherNo,
        voucherDate: v.voucherDate,
        partyId: v.contactId,
        partyName: name,
        referenceNo: v.referenceNo,
        taxableAmount: v.subtotal ?? v.totalAmount,
        discountAmount: v.discountAmount ?? 0.0,
        taxAmount: v.taxAmount ?? 0.0,
        totalAmount: v.totalAmount,
        status: v.status,
        dueDate: v.dueDate,
        settledAmount: settled,
        outstandingAmount: (v.totalAmount - settled).clamp(0.0, v.totalAmount),
      );
    }

    final entries = paginated.map(mapToEntry).toList();
    final allEntries = vouchers.map(mapToEntry).toList();
    final postedEntries = allEntries.where((e) => e.status == 'POSTED').toList();

    return RegisterReportData(
      registerType: 'PURCHASE',
      fromDate: fromDate,
      toDate: toDate,
      entries: entries,
      totalDocuments: allEntries.length,
      totalTaxable: postedEntries.fold(0.0, (s, e) => s + e.taxableAmount),
      totalDiscount: postedEntries.fold(0.0, (s, e) => s + e.discountAmount),
      totalTax: postedEntries.fold(0.0, (s, e) => s + e.taxAmount),
      totalValue: postedEntries.fold(0.0, (s, e) => s + e.totalAmount),
      totalOutstanding: postedEntries.fold(0.0, (s, e) => s + e.outstandingAmount),
    );
  }

  @override
  Future<RegisterReportData> getSalesRegister({
    required String companyId,
    required DateTime fromDate,
    required DateTime toDate,
    String? contactId,
    String? statusFilter,
    String? searchQuery,
    int? limit,
    int? offset,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_sales_register', params: {
            'p_company_id': companyId,
            'p_from_date': fromDate.toIso8601String().split('T')[0],
            'p_to_date': toDate.toIso8601String().split('T')[0],
            'p_contact_id': contactId,
            'p_status': statusFilter ?? 'POSTED',
            'p_search_query': searchQuery,
            'p_limit': limit ?? 100,
            'p_offset': offset ?? 0,
          });
          if (res is List) {
            final entries = res.map((item) => RegisterEntry.fromJson(item as Map<String, dynamic>)).toList();
            final postedEntries = entries.where((e) => e.status == 'POSTED').toList();
            return RegisterReportData(
              registerType: 'SALE',
              fromDate: fromDate,
              toDate: toDate,
              entries: entries,
              totalDocuments: entries.length,
              totalTaxable: postedEntries.fold(0.0, (s, e) => s + e.taxableAmount),
              totalDiscount: postedEntries.fold(0.0, (s, e) => s + e.discountAmount),
              totalTax: postedEntries.fold(0.0, (s, e) => s + e.taxAmount),
              totalValue: postedEntries.fold(0.0, (s, e) => s + e.totalAmount),
              totalOutstanding: postedEntries.fold(0.0, (s, e) => s + e.outstandingAmount),
            );
          }
        }
      } catch (_) {
        // Fallback to local
      }
    }

    final start = DateTime(fromDate.year, fromDate.month, fromDate.day);
    final end = DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59, 999);
    final status = statusFilter ?? 'POSTED';
    final vouchers = _mockVouchers.where((v) {
      if (v.companyId != companyId) return false;
      final type = v.voucherType.toUpperCase();
      if (type != 'SALE' && type != 'SALES') return false;
      if (v.voucherDate.isBefore(start) || v.voucherDate.isAfter(end)) return false;
      if (contactId != null && v.contactId != contactId) return false;
      if (status != 'ALL' && v.status != status) return false;
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.trim().toLowerCase();
        final matchNo = v.voucherNo.toLowerCase().contains(q);
        final matchRef = (v.referenceNo ?? '').toLowerCase().contains(q);
        final matchParty = (v.contactName ?? '').toLowerCase().contains(q);
        if (!matchNo && !matchRef && !matchParty) return false;
      }
      return true;
    }).toList();

    vouchers.sort((a, b) {
      final c = b.voucherDate.compareTo(a.voucherDate);
      if (c != 0) return c;
      final d = b.voucherNo.compareTo(a.voucherNo);
      return d != 0 ? d : a.id.compareTo(b.id);
    });

    List<Contact> contacts = [];
    if (masterRepository != null) {
      try {
        contacts = await masterRepository!.getContacts(companyId: companyId);
      } catch (_) {}
    }
    final contactMap = {for (final c in contacts) c.id: c.name};

    var paginated = vouchers;
    if (offset != null && limit != null) {
      paginated = vouchers.skip(offset).take(limit).toList();
    } else if (limit != null) {
      paginated = vouchers.take(limit).toList();
    }

    RegisterEntry mapToEntry(Voucher v) {
      final name = (v.contactName != null && v.contactName!.isNotEmpty)
          ? v.contactName!
          : (contactMap[v.contactId] ?? 'Customer');
      double settled = 0.0;
      for (final other in _mockVouchers) {
        if (other.status == 'CANCELLED') continue;
        if (other.allocations != null) {
          for (final a in other.allocations!) {
            if (a is Map) {
              final target = a['against_voucher_id'] ?? a['againstVoucherId'];
              if (target == v.id) {
                settled += (a['amount'] as num?)?.toDouble() ?? (a['allocated_amount'] as num?)?.toDouble() ?? 0.0;
              }
            } else {
              try {
                if ((a as dynamic).againstVoucherId == v.id) {
                  settled += ((a as dynamic).amount as num).toDouble();
                }
              } catch (_) {}
            }
          }
        }
      }

      return RegisterEntry(
        id: v.id,
        voucherNo: v.voucherNo,
        voucherDate: v.voucherDate,
        partyId: v.contactId,
        partyName: name,
        referenceNo: v.referenceNo,
        taxableAmount: v.subtotal ?? v.totalAmount,
        discountAmount: v.discountAmount ?? 0.0,
        taxAmount: v.taxAmount ?? 0.0,
        totalAmount: v.totalAmount,
        status: v.status,
        dueDate: v.dueDate,
        settledAmount: settled,
        outstandingAmount: (v.totalAmount - settled).clamp(0.0, v.totalAmount),
      );
    }

    final entries = paginated.map(mapToEntry).toList();
    final allEntries = vouchers.map(mapToEntry).toList();
    final postedEntries = allEntries.where((e) => e.status == 'POSTED').toList();

    return RegisterReportData(
      registerType: 'SALE',
      fromDate: fromDate,
      toDate: toDate,
      entries: entries,
      totalDocuments: allEntries.length,
      totalTaxable: postedEntries.fold(0.0, (s, e) => s + e.taxableAmount),
      totalDiscount: postedEntries.fold(0.0, (s, e) => s + e.discountAmount),
      totalTax: postedEntries.fold(0.0, (s, e) => s + e.taxAmount),
      totalValue: postedEntries.fold(0.0, (s, e) => s + e.totalAmount),
      totalOutstanding: postedEntries.fold(0.0, (s, e) => s + e.outstandingAmount),
    );
  }

  @override
  Future<DayBookReportData> getDayBook({
    required String companyId,
    required DateTime fromDate,
    required DateTime toDate,
    String? contactId,
    String? voucherTypeFilter,
    String? statusFilter,
    String? searchQuery,
    int? limit,
    int? offset,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_day_book', params: {
            'p_company_id': companyId,
            'p_from_date': fromDate.toIso8601String().split('T')[0],
            'p_to_date': toDate.toIso8601String().split('T')[0],
            'p_voucher_type': voucherTypeFilter ?? 'ALL',
            'p_contact_id': contactId,
            'p_status': statusFilter ?? 'POSTED',
            'p_search_query': searchQuery,
            'p_limit': limit ?? 200,
            'p_offset': offset ?? 0,
          });
          if (res is List) {
            final entries = res.map((item) => DayBookEntry.fromJson(item as Map<String, dynamic>)).toList();
            final validEntries = entries.where((e) => e.status != 'CANCELLED' && e.status != 'DRAFT').toList();
            return DayBookReportData(
              fromDate: fromDate,
              toDate: toDate,
              entries: entries,
              totalCount: entries.length,
              totalDebit: validEntries.fold(0.0, (s, e) => s + e.debitAmount),
              totalCredit: validEntries.fold(0.0, (s, e) => s + e.creditAmount),
            );
          }
        }
      } catch (_) {
        // Fallback to local
      }
    }

    final start = DateTime(fromDate.year, fromDate.month, fromDate.day);
    final end = DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59, 999);
    final status = statusFilter ?? 'POSTED';
    final vTypeFilter = (voucherTypeFilter ?? 'ALL').toUpperCase();
    final vouchers = _mockVouchers.where((v) {
      if (v.companyId != companyId) return false;
      if (v.voucherDate.isBefore(start) || v.voucherDate.isAfter(end)) return false;
      if (contactId != null && v.contactId != contactId) return false;
      if (vTypeFilter != 'ALL') {
        final vType = v.voucherType.toUpperCase();
        if (vTypeFilter == 'SALE' || vTypeFilter == 'SALES') {
          if (vType != 'SALE' && vType != 'SALES') return false;
        } else if (vTypeFilter == 'PURCHASE' || vTypeFilter == 'PURCHASES') {
          if (vType != 'PURCHASE' && vType != 'PURCHASES') return false;
        } else {
          if (vType != vTypeFilter) return false;
        }
      }
      if (status != 'ALL' && v.status != status) return false;
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.trim().toLowerCase();
        final matchNo = v.voucherNo.toLowerCase().contains(q);
        final matchRef = (v.referenceNo ?? '').toLowerCase().contains(q);
        final matchParty = (v.contactName ?? '').toLowerCase().contains(q);
        final matchNarr = (v.narration ?? '').toLowerCase().contains(q);
        if (!matchNo && !matchRef && !matchParty && !matchNarr) return false;
      }
      return true;
    }).toList();

    vouchers.sort((a, b) {
      final c = b.voucherDate.compareTo(a.voucherDate);
      if (c != 0) return c;
      final d = b.voucherNo.compareTo(a.voucherNo);
      return d != 0 ? d : a.id.compareTo(b.id);
    });

    List<Contact> contacts = [];
    if (masterRepository != null) {
      try {
        contacts = await masterRepository!.getContacts(companyId: companyId);
      } catch (_) {}
    }
    final contactMap = {for (final c in contacts) c.id: c.name};

    var paginated = vouchers;
    if (offset != null && limit != null) {
      paginated = vouchers.skip(offset).take(limit).toList();
    } else if (limit != null) {
      paginated = vouchers.take(limit).toList();
    }

    final entries = paginated.map((v) {
      final name = (v.contactName != null && v.contactName!.isNotEmpty)
          ? v.contactName
          : contactMap[v.contactId];
      double dr = 0.0;
      double cr = 0.0;
      if (v.ledgerEntries != null && v.ledgerEntries!.isNotEmpty) {
        dr = v.ledgerEntries!.fold<double>(0.0, (s, l) => s + l.debit);
        cr = v.ledgerEntries!.fold<double>(0.0, (s, l) => s + l.credit);
      }
      if (dr == 0.0 && cr == 0.0) {
        dr = v.totalAmount;
        cr = v.totalAmount;
      }
      return DayBookEntry(
        id: v.id,
        voucherNo: v.voucherNo,
        voucherType: v.voucherType,
        voucherDate: v.voucherDate,
        contactId: v.contactId,
        contactName: name,
        referenceNo: v.referenceNo,
        particulars: name ?? v.narration ?? v.voucherType,
        totalAmount: v.totalAmount,
        debitAmount: dr,
        creditAmount: cr,
        status: v.status,
      );
    }).toList();

    final validVouchers = vouchers.where((v) => v.status != 'CANCELLED' && v.status != 'DRAFT').toList();
    final totalDr = validVouchers.fold<double>(0.0, (s, v) {
      if (v.ledgerEntries != null && v.ledgerEntries!.isNotEmpty) {
        return s + v.ledgerEntries!.fold<double>(0.0, (ls, l) => ls + l.debit);
      }
      return s + v.totalAmount;
    });
    final totalCr = validVouchers.fold<double>(0.0, (s, v) {
      if (v.ledgerEntries != null && v.ledgerEntries!.isNotEmpty) {
        return s + v.ledgerEntries!.fold<double>(0.0, (ls, l) => ls + l.credit);
      }
      return s + v.totalAmount;
    });

    return DayBookReportData(
      fromDate: fromDate,
      toDate: toDate,
      entries: entries,
      totalCount: vouchers.length,
      totalDebit: totalDr,
      totalCredit: totalCr,
    );
  }

  @override
  Future<OutstandingSummary> getOutstandingSummary({required String companyId}) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_outstanding_dashboard_summary', params: {
            'p_company_id': companyId,
          });
          if (res is List && res.isNotEmpty) {
            return OutstandingSummary.fromJson(res.first as Map<String, dynamic>);
          }
        }
      } catch (_) {
        // Fallback to local
      }
    }

    final sales = await getBillWiseOutstanding(companyId: companyId, voucherType: 'SALE');
    final purchases = await getBillWiseOutstanding(companyId: companyId, voucherType: 'PURCHASE');

    final rec = sales.fold<double>(0.0, (sum, i) => sum + i.outstandingAmount);
    final pay = purchases.fold<double>(0.0, (sum, i) => sum + i.outstandingAmount);
    final overdueRec = sales.where((i) => i.isOverdue).fold<double>(0.0, (sum, i) => sum + i.outstandingAmount);
    final overduePay = purchases.where((i) => i.isOverdue).fold<double>(0.0, (sum, i) => sum + i.outstandingAmount);

    return OutstandingSummary(
      totalCustomerReceivable: rec,
      totalSupplierPayable: pay,
      overdueCustomerReceivable: overdueRec,
      overdueSupplierPayable: overduePay,
      unpaidInvoicesCount: sales.where((i) => i.outstandingAmount > 0.001).length,
      unpaidBillsCount: purchases.where((i) => i.outstandingAmount > 0.001).length,
      overdueInvoicesCount: sales.where((i) => i.isOverdue && i.outstandingAmount > 0.001).length,
      overdueBillsCount: purchases.where((i) => i.isOverdue && i.outstandingAmount > 0.001).length,
    );
  }

  @override
  Future<List<BillWiseOutstandingItem>> getBillWiseOutstanding({
    required String companyId,
    String? partyType,
    String? contactId,
    String? voucherType,
    String? statusFilter,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_billwise_outstanding', params: {
            'p_company_id': companyId,
            'p_voucher_type': voucherType ?? 'SALE',
            'p_contact_id': contactId,
            'p_status_filter': statusFilter ?? 'ALL',
          });
          if (res is List) {
            return res.map((item) => BillWiseOutstandingItem.fromJson(item as Map<String, dynamic>)).toList();
          }
        }
      } catch (_) {
        // Fallback to local
      }
    }

    final now = DateTime.now();

    final bills = _mockVouchers.where((v) {
      if (v.companyId != companyId) return false;
      if (v.status == 'CANCELLED' || v.status == 'DRAFT') return false;
      if (contactId != null && v.contactId != contactId) return false;
      if (voucherType != null && voucherType != 'ALL') {
        final reqType = voucherType.toUpperCase();
        final vType = v.voucherType.toUpperCase();
        if (reqType == 'SALE' || reqType == 'SALES') {
          if (vType != 'SALE' && vType != 'SALES') return false;
        } else if (reqType == 'PURCHASE' || reqType == 'PURCHASES') {
          if (vType != 'PURCHASE' && vType != 'PURCHASES') return false;
        } else if (vType != reqType) {
          return false;
        }
      }
      if (v.voucherType != 'SALE' && v.voucherType != 'SALES' && v.voucherType != 'PURCHASE' && v.voucherType != 'PURCHASES') return false;
      // Genuine cash or bank sales/purchases do not create unsettled customer receivables or supplier payables
      final sType = (v.salesType ?? v.paymentMode ?? '').toUpperCase();
      if ((sType == 'CASH' || sType == 'BANK') && (v.voucherType == 'SALE' || v.voucherType == 'SALES')) {
        return false;
      }
      final pType = (v.purchaseType ?? v.paymentMode ?? '').toUpperCase();
      if ((pType == 'CASH' || pType == 'BANK') && (v.voucherType == 'PURCHASE' || v.voucherType == 'PURCHASES')) {
        return false;
      }
      return true;
    }).toList();

    List<BillWiseOutstandingItem> result = [];
    for (final b in bills) {
      double settled = 0.0;
      for (final other in _mockVouchers) {
        if (other.status == 'CANCELLED' || other.status == 'DRAFT') continue;
        if (other.companyId != companyId) continue;
        if (other.allocations != null) {
          for (final a in other.allocations!) {
            if (a is Map) {
              final target = a['against_voucher_id'] ?? a['againstVoucherId'];
              if (target == b.id) {
                settled += (a['amount'] as num?)?.toDouble() ?? (a['allocated_amount'] as num?)?.toDouble() ?? 0.0;
              }
            } else if (a is VoucherAllocationInput) {
              if (a.againstVoucherId == b.id) {
                settled += a.amount;
              }
            } else if (a is VoucherAllocation) {
              if (a.againstVoucherId == b.id) {
                settled += a.amount;
              }
            } else {
              try {
                if ((a as dynamic).againstVoucherId == b.id) {
                  settled += ((a as dynamic).amount as num).toDouble();
                }
              } catch (_) {}
            }
          }
        }
      }
      final pending = b.totalAmount - settled;
      final isFullyPaid = pending <= 0.001;
      final effectivePending = isFullyPaid ? 0.0 : pending;
      final statusString = isFullyPaid
          ? 'FULLY_PAID'
          : (settled > 0.001 ? 'PARTIALLY_PAID' : 'UNPAID');

      final sf = (statusFilter == null || statusFilter.isEmpty) ? 'ALL' : statusFilter.toUpperCase();
      if (sf == 'PENDING' && isFullyPaid) continue;
      if (sf == 'UNPAID' && (isFullyPaid || settled > 0.001)) continue;
      if (sf == 'PARTIALLY_PAID' && statusString != 'PARTIALLY_PAID') continue;
      if (sf == 'FULLY_PAID' && !isFullyPaid) continue;

      final isOverdue = b.dueDate != null && now.isAfter(b.dueDate!);
      final daysOverdue = isOverdue ? now.difference(b.dueDate!).inDays : 0;

      if (sf == 'OVERDUE' && (!isOverdue || isFullyPaid)) {
        continue;
      }

      result.add(BillWiseOutstandingItem(
        voucherId: b.id,
        voucherNo: b.voucherNo,
        voucherType: b.voucherType,
        voucherDate: b.voucherDate,
        dueDate: b.dueDate,
        contactId: b.contactId ?? '',
        contactName: b.contactName ?? 'Party',
        referenceNo: b.referenceNo,
        originalAmount: b.totalAmount,
        settledAmount: settled,
        outstandingAmount: effectivePending,
        status: statusString,
        isOverdue: isOverdue,
        daysOverdue: daysOverdue,
      ));
    }
    return result;
  }

  @override
  Future<List<BillSettlementHistoryItem>> getBillSettlementHistory({
    required String voucherId,
    String? companyId,
  }) async {
    if (SupabaseConfig.isInitialized) {
      try {
        final client = SupabaseConfig.client;
        if (client != null) {
          final res = await client.rpc('get_bill_settlement_history', params: {
            'p_company_id': companyId ?? defaultCompanyId,
            'p_voucher_id': voucherId,
          });
          if (res is List) {
            return res.map((item) => BillSettlementHistoryItem.fromJson(item as Map<String, dynamic>)).toList();
          }
        }
      } catch (_) {
        // Fallback to local
      }
    }

    List<BillSettlementHistoryItem> history = [];
    var idx = 0;
    for (final v in _mockVouchers) {
      if (v.status == 'CANCELLED' || v.status == 'DRAFT') continue;
      if (companyId != null && v.companyId != companyId) continue;
      if (v.allocations != null) {
        for (final a in v.allocations!) {
          String? target;
          double amt = 0.0;
          if (a is Map) {
            target = a['against_voucher_id'] ?? a['againstVoucherId'];
            amt = (a['amount'] as num?)?.toDouble() ?? 0.0;
          } else if (a is VoucherAllocationInput) {
            target = a.againstVoucherId;
            amt = a.amount;
          } else if (a is VoucherAllocation) {
            target = a.againstVoucherId;
            amt = a.amount;
          }
          if (target == voucherId) {
            idx++;
            history.add(BillSettlementHistoryItem(
              allocationId: 'alloc-hist-$idx',
              settlementVoucherId: v.id,
              settlementVoucherNo: v.voucherNo,
              settlementDate: v.voucherDate,
              settlementType: v.voucherType,
              paymentMode: v.paymentMode ?? 'CASH',
              referenceNo: v.referenceNo,
              allocatedAmount: amt,
              narration: v.narration,
            ));
          }
        }
      }
    }
    return history;
  }

  @override
  Future<dynamic> checkDuplicateSupplierInvoice(
    String companyId,
    String supplierId,
    String supplierInvoiceNo, {
    DateTime? supplierInvoiceDate,
    String? excludeVoucherId,
  }) async {
    final target = supplierInvoiceNo.trim().toLowerCase();
    final matches = _mockVouchers.where((v) {
      if (v.id == excludeVoucherId) return false;
      if (v.contactId != supplierId) return false;
      if (v.status == 'CANCELLED') return false;
      final ref = (v.referenceNo ?? '').trim().toLowerCase();
      return ref == target;
    }).toList();

    return {
      'is_duplicate': matches.isNotEmpty,
      'isDuplicate': matches.isNotEmpty,
      'existing_voucher_no': matches.isNotEmpty ? matches.first.voucherNo : null,
      'existingVoucherNo': matches.isNotEmpty ? matches.first.voucherNo : null,
      'existing_voucher_id': matches.isNotEmpty ? matches.first.id : null,
      'existingVoucherId': matches.isNotEmpty ? matches.first.id : null,
      'matching_vouchers': matches,
    };
  }

  @override
  Future<List<BillWiseOutstandingItem>> getPendingBillsForParty(
    String companyId,
    String contactId, [
    String? voucherTypeFilter,
  ]) async {
    return getBillWiseOutstanding(
      companyId: companyId,
      contactId: contactId,
      voucherType: voucherTypeFilter,
      statusFilter: 'PENDING',
    );
  }
}
