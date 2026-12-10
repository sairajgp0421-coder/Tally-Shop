import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/voucher_types.dart';
import '../../../core/models/account.dart';
import '../../../core/models/contact.dart';
import '../../../core/models/product.dart';
import '../../../core/models/tax_rate.dart';
import '../../../core/models/voucher_post_request.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/page_container.dart';
import '../../masters/providers/masters_provider.dart';
import '../../settings/providers/business_context_provider.dart';
import '../providers/voucher_provider.dart';

class VoucherEntryPage extends ConsumerStatefulWidget {
  final VoucherType initialType;
  final VoidCallback? onVoucherPosted;

  const VoucherEntryPage({
    super.key,
    this.initialType = VoucherType.sale,
    this.onVoucherPosted,
  });

  @override
  ConsumerState<VoucherEntryPage> createState() => _VoucherEntryPageState();
}

class _LineItemDraft {
  Product? product;
  double quantity = 1.0;
  double unitRate = 0.0;
  double discount = 0.0;
  TaxRate? taxRate;

  _LineItemDraft({this.taxRate});

  double get netAmount => (quantity * unitRate) - discount;
  double get taxAmount => netAmount * ((taxRate?.rate ?? 0.0) / 100.0);
  double get totalAmount => netAmount + taxAmount;
}

class _JournalRowDraft {
  Account? account;
  bool isDebit;
  double amount = 0.0;

  _JournalRowDraft({this.isDebit = true});
}

class _VoucherEntryPageState extends ConsumerState<VoucherEntryPage> {
  late VoucherType _currentType;
  final _formKey = GlobalKey<FormState>();

  DateTime _voucherDate = DateTime.now();
  String _voucherNo = '';
  final _referenceNoController = TextEditingController();
  final _narrationController = TextEditingController();
  final _amountController = TextEditingController(text: '0.00');

  // Party & Accounts Selection
  Contact? _selectedContact;
  Account? _selectedCashOrBankAccount;
  Account? _selectedExpenseAccount;
  Account? _contraFromAccount;
  Account? _contraToAccount;
  bool _isCreditTransaction = false;

  // Multi-line invoice items
  final List<_LineItemDraft> _lineItems = [];

  // Multi-line journal entries
  final List<_JournalRowDraft> _journalRows = [];

  @override
  void initState() {
    super.initState();
    _currentType = widget.initialType;
    _initializeDefaults();
  }

  @override
  void dispose() {
    _referenceNoController.dispose();
    _narrationController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _initializeDefaults() {
    _lineItems.clear();
    _journalRows.clear();
    _amountController.text = '0.00';
    _isCreditTransaction = false;

    if (_isItemBasedVoucher) {
      _lineItems.add(_LineItemDraft());
    } else if (_currentType == VoucherType.journal) {
      _journalRows.add(_JournalRowDraft(isDebit: true));
      _journalRows.add(_JournalRowDraft(isDebit: false));
    }

    _fetchNextVoucherNumber();
  }

  bool get _isItemBasedVoucher =>
      _currentType == VoucherType.sale ||
      _currentType == VoucherType.purchase ||
      _currentType == VoucherType.creditNote ||
      _currentType == VoucherType.debitNote;

  Future<void> _fetchNextVoucherNumber() async {
    final nextNo = await ref.read(nextVoucherNumberProvider(_currentType).future);
    if (mounted) {
      setState(() {
        _voucherNo = nextNo;
      });
    }
  }

  void _onTypeChanged(VoucherType newType) {
    setState(() {
      _currentType = newType;
      _initializeDefaults();
    });
  }

  Future<void> _showInlinePartyCreationDialog() async {
    final companyAsync = ref.read(activeCompanyProvider);
    final effectiveCompanyId = companyAsync.value?.id ?? '00000000-0000-0000-0000-000000000001';

    final defaultRole = (_currentType == VoucherType.sale ||
            _currentType == VoucherType.receipt ||
            _currentType == VoucherType.creditNote)
        ? ContactType.customer
        : ContactType.supplier;

    final newContact = await showDialog<Contact>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => _InlinePartyCreationDialog(
        companyId: effectiveCompanyId,
        defaultRole: defaultRole,
        currentVoucherType: _currentType,
      ),
    );

    if (newContact != null && mounted) {
      ref.invalidate(contactsListProvider);
      ref.invalidate(partiesNotifierProvider);

      setState(() {
        _selectedContact = newContact;
        if (_currentType == VoucherType.sale || _currentType == VoucherType.purchase) {
          _isCreditTransaction = true; // Auto-enable credit mode for named party
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Party "${newContact.name}" created and selected! All entered line items & amounts preserved.'),
          backgroundColor: AppColors.success,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  // --- Double-Entry Calculation Helpers ---

  double get _totalDebit {
    switch (_currentType) {
      case VoucherType.sale:
        return _lineItems.fold(0.0, (s, i) => s + i.totalAmount);
      case VoucherType.purchase:
        return _lineItems.fold(0.0, (s, i) => s + i.totalAmount);
      case VoucherType.receipt:
      case VoucherType.payment:
      case VoucherType.expense:
      case VoucherType.contra:
        return double.tryParse(_amountController.text) ?? 0.0;
      case VoucherType.journal:
        return _journalRows.where((r) => r.isDebit).fold(0.0, (s, r) => s + r.amount);
      case VoucherType.creditNote:
        return _lineItems.fold(0.0, (s, i) => s + i.totalAmount);
      case VoucherType.debitNote:
        return _lineItems.fold(0.0, (s, i) => s + i.totalAmount);
      case VoucherType.stockAdjustment:
        return 0.0;
    }
  }

  double get _totalCredit {
    switch (_currentType) {
      case VoucherType.sale:
        return _lineItems.fold(0.0, (s, i) => s + i.totalAmount);
      case VoucherType.purchase:
        return _lineItems.fold(0.0, (s, i) => s + i.totalAmount);
      case VoucherType.receipt:
      case VoucherType.payment:
      case VoucherType.expense:
      case VoucherType.contra:
        return double.tryParse(_amountController.text) ?? 0.0;
      case VoucherType.journal:
        return _journalRows.where((r) => !r.isDebit).fold(0.0, (s, r) => s + r.amount);
      case VoucherType.creditNote:
        return _lineItems.fold(0.0, (s, i) => s + i.totalAmount);
      case VoucherType.debitNote:
        return _lineItems.fold(0.0, (s, i) => s + i.totalAmount);
      case VoucherType.stockAdjustment:
        return 0.0;
    }
  }

  double get _balanceDifference => (_totalDebit - _totalCredit).abs();
  bool get _isBalanced => _totalDebit > 0 && _balanceDifference < 0.01;

  // --- Submission Handler ---

  Future<void> _submitVoucher({bool isDraft = false}) async {
    if (!isDraft && !_formKey.currentState!.validate()) return;

    if (!isDraft && !_isBalanced) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voucher is unbalanced! Total Debit must equal Total Credit.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final accountsAsync = ref.read(accountsListProvider);
    final accounts = accountsAsync.value ?? [];

    Account findAccount(String code, String fallbackName) {
      return accounts.firstWhere(
        (a) => a.code == code || a.name.toLowerCase() == fallbackName.toLowerCase(),
        orElse: () => accounts.isNotEmpty ? accounts.first : Account(
          id: '00000000-0000-0000-0000-000000000201',
          companyId: '00000000-0000-0000-0000-000000000001',
          accountGroupId: '00000000-0000-0000-0000-000000000112',
          name: fallbackName,
          code: code,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    }

    final cashAccount = findAccount('CASH', 'Cash');
    final salesAccount = findAccount('SALES', 'Sales Account');
    final purchaseAccount = findAccount('PURCHASE', 'Purchase Account');
    final outputCgst = findAccount('CGST_OUT', 'Output CGST');
    final outputSgst = findAccount('SGST_OUT', 'Output SGST');
    final inputCgst = findAccount('CGST_IN', 'Input CGST');
    final inputSgst = findAccount('SGST_IN', 'Input SGST');
    final salesReturnAccount = findAccount('SALES_RET', 'Sales Return Account');
    final purchaseReturnAccount = findAccount('PUR_RET', 'Purchase Return Account');

    final ledgerEntries = <LedgerEntryInput>[];
    final voucherItems = <VoucherItemInput>[];
    final inventoryMovements = <InventoryMovementInput>[];

    final companyId = '00000000-0000-0000-0000-000000000001';
    final financialYearId = '00000000-0000-0000-0000-000000000010';
    final totalAmount = _totalDebit;

    if (_isItemBasedVoucher) {
      final subtotal = _lineItems.fold<double>(0.0, (s, i) => s + i.netAmount);
      final totalTax = _lineItems.fold<double>(0.0, (s, i) => s + i.taxAmount);
      final halfTax = totalTax / 2.0;

      for (final item in _lineItems) {
        if (item.product == null) continue;
        voucherItems.add(VoucherItemInput(
          productId: item.product!.id,
          quantity: item.quantity,
          unitRate: item.unitRate,
          discountAmount: item.discount,
          taxRateId: item.taxRate?.id,
          taxAmount: item.taxAmount,
          totalAmount: item.totalAmount,
        ));
      }

      if (_currentType == VoucherType.sale) {
        // Sales Voucher: Dr Customer / Cash, Cr Sales, Cr Output CGST, Cr Output SGST
        final partyAccountId = (_isCreditTransaction && _selectedContact?.ledgerAccountId != null)
            ? _selectedContact!.ledgerAccountId!
            : (_selectedCashOrBankAccount?.id ?? cashAccount.id);

        ledgerEntries.add(LedgerEntryInput(
          accountId: partyAccountId,
          debit: totalAmount,
          credit: 0.0,
          narration: _isCreditTransaction ? 'Credit Sale to ${_selectedContact?.name ?? "Party"}' : 'Cash Sale',
        ));
        ledgerEntries.add(LedgerEntryInput(
          accountId: salesAccount.id,
          debit: 0.0,
          credit: subtotal,
          narration: 'Taxable Sales Net',
        ));
        if (halfTax > 0) {
          ledgerEntries.add(LedgerEntryInput(
            accountId: outputCgst.id,
            debit: 0.0,
            credit: halfTax,
            narration: 'Output CGST',
          ));
          ledgerEntries.add(LedgerEntryInput(
            accountId: outputSgst.id,
            debit: 0.0,
            credit: halfTax,
            narration: 'Output SGST',
          ));
        }

        // Stock Out
        for (final item in _lineItems) {
          if (item.product == null) continue;
          inventoryMovements.add(InventoryMovementInput(
            productId: item.product!.id,
            movementType: 'SALE',
            quantity: -item.quantity, // Negative for reduction
            unitRate: item.unitRate,
            totalValue: item.netAmount,
          ));
        }
      } else if (_currentType == VoucherType.purchase) {
        // Purchase Voucher: Dr Purchase, Dr Input CGST, Dr Input SGST, Cr Supplier / Cash
        final partyAccountId = (_isCreditTransaction && _selectedContact?.ledgerAccountId != null)
            ? _selectedContact!.ledgerAccountId!
            : (_selectedCashOrBankAccount?.id ?? cashAccount.id);

        ledgerEntries.add(LedgerEntryInput(
          accountId: purchaseAccount.id,
          debit: subtotal,
          credit: 0.0,
          narration: 'Purchases (Taxable)',
        ));
        if (halfTax > 0) {
          ledgerEntries.add(LedgerEntryInput(
            accountId: inputCgst.id,
            debit: halfTax,
            credit: 0.0,
            narration: 'Input CGST',
          ));
          ledgerEntries.add(LedgerEntryInput(
            accountId: inputSgst.id,
            debit: halfTax,
            credit: 0.0,
            narration: 'Input SGST',
          ));
        }
        ledgerEntries.add(LedgerEntryInput(
          accountId: partyAccountId,
          debit: 0.0,
          credit: totalAmount,
          narration: _isCreditTransaction ? 'Credit Purchase from ${_selectedContact?.name ?? "Party"}' : 'Cash Purchase',
        ));

        // Stock In
        for (final item in _lineItems) {
          if (item.product == null) continue;
          inventoryMovements.add(InventoryMovementInput(
            productId: item.product!.id,
            movementType: 'PURCHASE',
            quantity: item.quantity, // Positive for addition
            unitRate: item.unitRate,
            totalValue: item.netAmount,
          ));
        }
      } else if (_currentType == VoucherType.creditNote) {
        // Credit Note (Sales Return): Dr Sales Return, Dr Output Taxes, Cr Customer
        final customerAccountId = _selectedContact?.ledgerAccountId ?? cashAccount.id;
        ledgerEntries.add(LedgerEntryInput(
          accountId: salesReturnAccount.id,
          debit: subtotal,
          credit: 0.0,
          narration: 'Sales Return',
        ));
        if (halfTax > 0) {
          ledgerEntries.add(LedgerEntryInput(
            accountId: outputCgst.id,
            debit: halfTax,
            credit: 0.0,
            narration: 'Output CGST Reversal',
          ));
          ledgerEntries.add(LedgerEntryInput(
            accountId: outputSgst.id,
            debit: halfTax,
            credit: 0.0,
            narration: 'Output SGST Reversal',
          ));
        }
        ledgerEntries.add(LedgerEntryInput(
          accountId: customerAccountId,
          debit: 0.0,
          credit: totalAmount,
          narration: 'Credit Note issued to ${_selectedContact?.name ?? "Customer"}',
        ));

        // Restock In
        for (final item in _lineItems) {
          if (item.product == null) continue;
          inventoryMovements.add(InventoryMovementInput(
            productId: item.product!.id,
            movementType: 'SALES_RETURN',
            quantity: item.quantity,
            unitRate: item.unitRate,
            totalValue: item.netAmount,
          ));
        }
      } else if (_currentType == VoucherType.debitNote) {
        // Debit Note (Purchase Return): Dr Supplier, Cr Purchase Return, Cr Input Taxes
        final supplierAccountId = _selectedContact?.ledgerAccountId ?? cashAccount.id;
        ledgerEntries.add(LedgerEntryInput(
          accountId: supplierAccountId,
          debit: totalAmount,
          credit: 0.0,
          narration: 'Debit Note issued to ${_selectedContact?.name ?? "Supplier"}',
        ));
        ledgerEntries.add(LedgerEntryInput(
          accountId: purchaseReturnAccount.id,
          debit: 0.0,
          credit: subtotal,
          narration: 'Purchase Return',
        ));
        if (halfTax > 0) {
          ledgerEntries.add(LedgerEntryInput(
            accountId: inputCgst.id,
            debit: 0.0,
            credit: halfTax,
            narration: 'Input CGST Reversal',
          ));
          ledgerEntries.add(LedgerEntryInput(
            accountId: inputSgst.id,
            debit: 0.0,
            credit: halfTax,
            narration: 'Input SGST Reversal',
          ));
        }

        // Return Stock Out
        for (final item in _lineItems) {
          if (item.product == null) continue;
          inventoryMovements.add(InventoryMovementInput(
            productId: item.product!.id,
            movementType: 'PURCHASE_RETURN',
            quantity: -item.quantity,
            unitRate: item.unitRate,
            totalValue: item.netAmount,
          ));
        }
      }
    } else if (_currentType == VoucherType.receipt) {
      // Receipt: Dr Cash/Bank, Cr Customer
      final depositAccountId = _selectedCashOrBankAccount?.id ?? cashAccount.id;
      final customerAccountId = _selectedContact?.ledgerAccountId ?? findAccount('SUNDRY_DEBTORS', 'Sundry Debtors').id;

      ledgerEntries.add(LedgerEntryInput(
        accountId: depositAccountId,
        debit: totalAmount,
        credit: 0.0,
        narration: 'Payment received via ${_selectedCashOrBankAccount?.name ?? "Cash"}',
      ));
      ledgerEntries.add(LedgerEntryInput(
        accountId: customerAccountId,
        debit: 0.0,
        credit: totalAmount,
        narration: 'Receipt from ${_selectedContact?.name ?? "Customer"}',
      ));
    } else if (_currentType == VoucherType.payment) {
      // Payment: Dr Supplier, Cr Cash/Bank
      final payFromAccountId = _selectedCashOrBankAccount?.id ?? cashAccount.id;
      final supplierAccountId = _selectedContact?.ledgerAccountId ?? findAccount('SUNDRY_CREDITORS', 'Sundry Creditors').id;

      ledgerEntries.add(LedgerEntryInput(
        accountId: supplierAccountId,
        debit: totalAmount,
        credit: 0.0,
        narration: 'Payment to ${_selectedContact?.name ?? "Supplier"}',
      ));
      ledgerEntries.add(LedgerEntryInput(
        accountId: payFromAccountId,
        debit: 0.0,
        credit: totalAmount,
        narration: 'Paid via ${_selectedCashOrBankAccount?.name ?? "Cash"}',
      ));
    } else if (_currentType == VoucherType.expense) {
      // Expense: Dr Expense Ledger, Cr Cash/Bank
      final expenseAccountId = _selectedExpenseAccount?.id ?? findAccount('EXP_RENT', 'Shop Rent Expense').id;
      final payFromAccountId = _selectedCashOrBankAccount?.id ?? cashAccount.id;

      ledgerEntries.add(LedgerEntryInput(
        accountId: expenseAccountId,
        debit: totalAmount,
        credit: 0.0,
        narration: _narrationController.text.isNotEmpty ? _narrationController.text : 'Direct Business Expense',
      ));
      ledgerEntries.add(LedgerEntryInput(
        accountId: payFromAccountId,
        debit: 0.0,
        credit: totalAmount,
        narration: 'Paid via ${_selectedCashOrBankAccount?.name ?? "Cash"}',
      ));
    } else if (_currentType == VoucherType.contra) {
      // Contra: Dr Transfer To, Cr Transfer From
      final fromId = _contraFromAccount?.id ?? cashAccount.id;
      final toId = _contraToAccount?.id ?? findAccount('BANK_HDFC', 'HDFC Current Bank A/c').id;

      ledgerEntries.add(LedgerEntryInput(
        accountId: toId,
        debit: totalAmount,
        credit: 0.0,
        narration: 'Transfer into ${_contraToAccount?.name ?? "Account"}',
      ));
      ledgerEntries.add(LedgerEntryInput(
        accountId: fromId,
        debit: 0.0,
        credit: totalAmount,
        narration: 'Transfer out of ${_contraFromAccount?.name ?? "Account"}',
      ));
    } else if (_currentType == VoucherType.journal) {
      for (final row in _journalRows) {
        if (row.account == null || row.amount <= 0) continue;
        ledgerEntries.add(LedgerEntryInput(
          accountId: row.account!.id,
          debit: row.isDebit ? row.amount : 0.0,
          credit: row.isDebit ? 0.0 : row.amount,
          narration: _narrationController.text,
        ));
      }
    }

    final totalDiscount = _lineItems.fold<double>(0.0, (s, i) => s + i.discount);
    final totalSubtotal = _lineItems.fold<double>(0.0, (s, i) => s + i.netAmount);
    final totalTax = _lineItems.fold<double>(0.0, (s, i) => s + i.taxAmount);

    final request = VoucherPostRequest(
      companyId: companyId,
      financialYearId: financialYearId,
      voucherType: _currentType.code,
      voucherNo: _voucherNo,
      voucherDate: _voucherDate,
      supplierInvoiceDate: _currentType == VoucherType.purchase ? _voucherDate : null,
      referenceNo: _referenceNoController.text.trim().isNotEmpty ? _referenceNoController.text.trim() : null,
      contactId: _selectedContact?.id,
      salesType: _currentType == VoucherType.sale
          ? (_isCreditTransaction
              ? 'CREDIT'
              : (_selectedCashOrBankAccount?.code?.contains('BANK') == true ? 'BANK' : 'CASH'))
          : null,
      purchaseType: _currentType == VoucherType.purchase ? (_isCreditTransaction ? 'CREDIT' : 'CASH') : null,
      paymentMode: _isCreditTransaction
          ? 'CREDIT'
          : (_selectedCashOrBankAccount?.code?.contains('BANK') == true ? 'BANK' : 'CASH'),
      paymentAccountId: _isCreditTransaction ? null : (_selectedCashOrBankAccount?.id ?? cashAccount.id),
      narration: _narrationController.text.trim().isNotEmpty ? _narrationController.text.trim() : null,
      totalAmount: totalAmount,
      subtotal: _isItemBasedVoucher ? totalSubtotal : totalAmount,
      discountAmount: totalDiscount,
      taxAmount: totalTax,
      status: isDraft ? 'DRAFT' : 'POSTED',
      ledgerEntries: ledgerEntries,
      inventoryMovements: inventoryMovements,
      voucherItems: voucherItems,
    );

    final posted = await ref.read(voucherPostingNotifierProvider.notifier).postVoucher(request);

    if (posted != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isDraft
              ? 'Draft Voucher ${posted.voucherNo} saved successfully!'
              : 'Voucher ${posted.voucherNo} posted successfully!'),
          backgroundColor: AppColors.success,
        ),
      );
      widget.onVoucherPosted?.call();
      _initializeDefaults();
    } else if (mounted) {
      final err = ref.read(voucherPostingNotifierProvider).errorMessage ?? 'Failed to post voucher.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final postingState = ref.watch(voucherPostingNotifierProvider);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyC, alt: true): _showInlinePartyCreationDialog,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
          if (_isBalanced && !postingState.isLoading) {
            _submitVoucher(isDraft: false);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: PageContainer(
          title: '${_currentType.displayName} (${_currentType.shortcutHint})',
          subtitle: 'Centralized Double-Entry Accounting Posting Engine',
          isScrollable: false,
          actions: [
            AppButton(
              label: 'Clear Form',
              icon: Icons.refresh,
              variant: AppButtonVariant.secondary,
              onPressed: _initializeDefaults,
            ),
            const SizedBox(width: 8),
            AppButton(
              label: 'Save Draft',
              icon: Icons.save_outlined,
              variant: AppButtonVariant.secondary,
              isLoading: postingState.isLoading,
              onPressed: !postingState.isLoading ? () => _submitVoucher(isDraft: true) : null,
            ),
            const SizedBox(width: 8),
            AppButton(
              label: postingState.isLoading ? 'Posting...' : 'Post Voucher (Ctrl+S)',
              icon: Icons.check,
              variant: AppButtonVariant.primary,
              isLoading: postingState.isLoading,
              onPressed: _isBalanced && !postingState.isLoading ? () => _submitVoucher(isDraft: false) : null,
            ),
          ],
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Voucher Type Quick Switcher Bar
                _buildVoucherTypeTabs(),
                const SizedBox(height: 16),

                // 2. Voucher Header (Voucher #, Date, Ref #, Payment Mode)
                _buildVoucherHeaderCard(),
                const SizedBox(height: 16),

                // 3. Dynamic Voucher Body (Items, Amount, or Journal Rows)
                Expanded(
                  child: Card(
                    elevation: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: _buildDynamicVoucherContent(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Live Double-Entry Balancing Strip & Narration
                _buildDoubleEntryStrip(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVoucherTypeTabs() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: VoucherType.values.map((type) {
          final isSelected = type == _currentType;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('${type.displayName} (${type.shortcutHint})'),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) _onTypeChanged(type);
              },
              selectedColor: AppColors.primaryHeader,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildVoucherHeaderCard() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // Voucher Number
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('VOUCHER NUMBER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundLight,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Text(
                      _voucherNo.isNotEmpty ? _voucherNo : 'Generating...',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryHeader),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Date Picker
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('VOUCHER DATE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _voucherDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) setState(() => _voucherDate = picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.calendar_today, size: 14, color: AppColors.textMuted),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              AppFormatters.formatDate(_voucherDate),
                              style: const TextStyle(fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Reference #
            Expanded(
              flex: 2,
              child: AppTextField(
                controller: _referenceNoController,
                label: 'REFERENCE / BILL #',
                hint: 'e.g. INV-1002, CHQ-44',
              ),
            ),
            const SizedBox(width: 12),

            // Party Contact Selector (if applicable)
            if (_currentType != VoucherType.contra && _currentType != VoucherType.journal && _currentType != VoucherType.expense)
              Expanded(
                flex: 3,
                child: _buildContactSelector(),
              ),

            // Payment Mode / Cash-Credit toggle for Sales/Purchase
            if (_currentType == VoucherType.sale || _currentType == VoucherType.purchase) ...[
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('PAYMENT MODE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Cash / Bank', style: TextStyle(fontSize: 11)),
                        selected: !_isCreditTransaction,
                        onSelected: (val) => setState(() => _isCreditTransaction = !val),
                      ),
                      const SizedBox(width: 4),
                      ChoiceChip(
                        label: const Text('Credit (Udhar)', style: TextStyle(fontSize: 11)),
                        selected: _isCreditTransaction,
                        onSelected: (val) => setState(() => _isCreditTransaction = val),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildContactSelector() {
    final contactsAsync = ref.watch(contactsListProvider);
    return contactsAsync.when(
      data: (contacts) {
        final filtered = contacts
            .where((c) => c.isActive && c.isEligibleForTransaction(_currentType.code))
            .toList();

        // If newly created contact is not yet in filtered list (due to async lag), insert it
        if (_selectedContact != null && !filtered.any((c) => c.id == _selectedContact!.id)) {
          filtered.insert(0, _selectedContact!);
        }

        final selectedContactValue = _selectedContact != null
            ? filtered.firstWhere((c) => c.id == _selectedContact!.id, orElse: () => _selectedContact!)
            : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _currentType == VoucherType.sale || _currentType == VoucherType.receipt ? 'CUSTOMER / PARTY' : 'SUPPLIER / PARTY',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                ),
                InkWell(
                  onTap: _showInlinePartyCreationDialog,
                  borderRadius: BorderRadius.circular(4),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_circle, size: 13, color: AppColors.primary),
                        SizedBox(width: 4),
                        Text(
                          '+ New Party (Alt+C)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            DropdownButtonFormField<Contact>(
              isExpanded: true,
              value: selectedContactValue,
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(),
              ),
              hint: const Text('Select Party...', style: TextStyle(fontSize: 13)),
              items: filtered.map((c) {
                return DropdownMenuItem(
                  value: c,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          c.name,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.isBoth
                              ? const Color(0xFFF3E8FF)
                              : (c.isCustomer ? const Color(0xFFE0F2FE) : const Color(0xFFFEF3C7)),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          c.isBoth ? 'BOTH' : (c.isCustomer ? 'CUSTOMER' : 'SUPPLIER'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: c.isBoth
                                ? const Color(0xFF6B21A8)
                                : (c.isCustomer ? const Color(0xFF0369A1) : const Color(0xFFB45309)),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (val) => setState(() => _selectedContact = val),
            ),
          ],
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => const Text('Failed to load contacts'),
    );
  }

  Widget _buildDynamicVoucherContent() {
    if (_isItemBasedVoucher) {
      return _buildItemLinesTable();
    } else if (_currentType == VoucherType.journal) {
      return _buildJournalEntriesTable();
    } else if (_currentType == VoucherType.contra) {
      return _buildContraForm();
    } else if (_currentType == VoucherType.expense) {
      return _buildExpenseForm();
    } else {
      return _buildPaymentReceiptForm();
    }
  }

  Widget _buildItemLinesTable() {
    final productsAsync = ref.watch(productsListProvider);
    final taxRatesAsync = ref.watch(taxRatesListProvider);

    final products = productsAsync.value ?? [];
    final taxRates = taxRatesAsync.value ?? [];

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'INVOICE LINE ITEMS (TRANSACTION-DRIVEN STOCK)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryHeader),
            ),
            AppButton(
              label: 'Add Item Row',
              icon: Icons.add,
              variant: AppButtonVariant.secondary,
              onPressed: () {
                setState(() {
                  _lineItems.add(_LineItemDraft(
                    taxRate: taxRates.isNotEmpty ? taxRates.firstWhere((t) => t.rate == 18.0, orElse: () => taxRates.first) : null,
                  ));
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Divider(),
        Expanded(
          child: ListView.separated(
            itemCount: _lineItems.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = _lineItems[index];
              return Row(
                children: [
                  // Product Selector
                  Expanded(
                    flex: 4,
                    child: DropdownButtonFormField<Product>(
                      isExpanded: true,
                      initialValue: item.product,
                      hint: const Text('Select Product...', style: TextStyle(fontSize: 12)),
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                      items: products.map((p) {
                        return DropdownMenuItem(
                          value: p,
                          child: Text('${p.name} (₹${p.sellingPrice})', style: const TextStyle(fontSize: 12)),
                        );
                      }).toList(),
                      onChanged: (p) {
                        if (p != null) {
                          setState(() {
                            item.product = p;
                            item.unitRate = _currentType == VoucherType.purchase ? p.purchasePrice : p.sellingPrice;
                            if (p.taxRateId != null) {
                              item.taxRate = taxRates.firstWhere((t) => t.id == p.taxRateId, orElse: () => taxRates.first);
                            }
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Quantity
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      initialValue: item.quantity.toString(),
                      decoration: const InputDecoration(labelText: 'Qty', contentPadding: EdgeInsets.all(8)),
                      keyboardType: TextInputType.number,
                      onChanged: (val) {
                        setState(() {
                          item.quantity = double.tryParse(val) ?? 0.0;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Unit Rate
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      key: ValueKey('rate_${item.unitRate}'),
                      initialValue: item.unitRate.toStringAsFixed(2),
                      decoration: const InputDecoration(labelText: 'Rate (₹)', contentPadding: EdgeInsets.all(8)),
                      keyboardType: TextInputType.number,
                      onChanged: (val) {
                        setState(() {
                          item.unitRate = double.tryParse(val) ?? 0.0;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Discount
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      key: ValueKey('disc_${item.discount}'),
                      initialValue: item.discount > 0 ? item.discount.toStringAsFixed(2) : '',
                      decoration: const InputDecoration(labelText: 'Disc (₹)', contentPadding: EdgeInsets.all(8)),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (val) {
                        setState(() {
                          item.discount = double.tryParse(val) ?? 0.0;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Tax Rate
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<TaxRate>(
                      isExpanded: true,
                      initialValue: item.taxRate,
                      hint: const Text('Tax', style: TextStyle(fontSize: 12)),
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                      items: taxRates.map((t) {
                        return DropdownMenuItem(
                          value: t,
                          child: Text(t.name, style: const TextStyle(fontSize: 12)),
                        );
                      }).toList(),
                      onChanged: (t) => setState(() => item.taxRate = t),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Line Total Display
                  Expanded(
                    flex: 2,
                    child: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                      child: Text(
                        AppFormatters.formatCurrency(item.totalAmount),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ),

                  // Delete Row
                  if (_lineItems.length > 1)
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
                      onPressed: () => setState(() => _lineItems.removeAt(index)),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildJournalEntriesTable() {
    final accountsAsync = ref.watch(accountsListProvider);
    final accounts = accountsAsync.value ?? [];

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'JOURNAL ADJUSTMENTS (SUM DEBIT == SUM CREDIT)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryHeader),
            ),
            AppButton(
              label: 'Add Entry Row',
              icon: Icons.add,
              variant: AppButtonVariant.secondary,
              onPressed: () => setState(() => _journalRows.add(_JournalRowDraft())),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Divider(),
        Expanded(
          child: ListView.separated(
            itemCount: _journalRows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final row = _journalRows[index];
              return Row(
                children: [
                  // Dr / Cr Selector
                  SizedBox(
                    width: 90,
                    child: DropdownButtonFormField<bool>(
                      isExpanded: true,
                      initialValue: row.isDebit,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.all(8)),
                      items: const [
                        DropdownMenuItem(value: true, child: Text('Dr (By)')),
                        DropdownMenuItem(value: false, child: Text('Cr (To)')),
                      ],
                      onChanged: (val) => setState(() => row.isDebit = val ?? true),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Account Selector
                  Expanded(
                    flex: 5,
                    child: DropdownButtonFormField<Account>(
                      isExpanded: true,
                      initialValue: row.account,
                      hint: const Text('Select Ledger Account...'),
                      decoration: const InputDecoration(contentPadding: EdgeInsets.all(8)),
                      items: accounts.map((a) {
                        return DropdownMenuItem(
                          value: a,
                          child: Text('${a.name} (${a.code ?? a.accountType})'),
                        );
                      }).toList(),
                      onChanged: (a) => setState(() => row.account = a),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Amount
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      initialValue: row.amount.toString(),
                      decoration: InputDecoration(
                        labelText: row.isDebit ? 'Debit Amount (₹)' : 'Credit Amount (₹)',
                        contentPadding: const EdgeInsets.all(8),
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (val) => setState(() => row.amount = double.tryParse(val) ?? 0.0),
                    ),
                  ),

                  // Delete
                  if (_journalRows.length > 2)
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
                      onPressed: () => setState(() => _journalRows.removeAt(index)),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildContraForm() {
    final accountsAsync = ref.watch(accountsListProvider);
    final accounts = accountsAsync.value ?? [];
    final bankAndCashAccounts = accounts.where((a) => a.accountType == 'CASH' || a.accountType == 'BANK').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CONTRA TRANSFER (INTERNAL FUNDS FLOW)',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryHeader),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TRANSFER FROM (Source Cr)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<Account>(
                    isExpanded: true,
                    initialValue: _contraFromAccount,
                    hint: const Text('Select Source (Cash / Bank)'),
                    items: bankAndCashAccounts.map((a) => DropdownMenuItem(value: a, child: Text(a.name))).toList(),
                    onChanged: (val) => setState(() => _contraFromAccount = val),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            const Icon(Icons.arrow_forward, color: AppColors.primaryHeader),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TRANSFER TO (Destination Dr)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<Account>(
                    isExpanded: true,
                    initialValue: _contraToAccount,
                    hint: const Text('Select Destination (Cash / Bank)'),
                    items: bankAndCashAccounts.map((a) => DropdownMenuItem(value: a, child: Text(a.name))).toList(),
                    onChanged: (val) => setState(() => _contraToAccount = val),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 300,
          child: AppTextField(
            controller: _amountController,
            label: 'TRANSFER AMOUNT (₹)',
            hint: '0.00',
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }

  Widget _buildExpenseForm() {
    final accountsAsync = ref.watch(accountsListProvider);
    final accounts = accountsAsync.value ?? [];
    final bankAndCashAccounts = accounts.where((a) => a.accountType == 'CASH' || a.accountType == 'BANK').toList();
    final expenseAccounts = accounts.where((a) => a.code?.startsWith('EXP') == true || a.name.toLowerCase().contains('expense')).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'RECORD DIRECT SHOP EXPENSE',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryHeader),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('EXPENSE CATEGORY / LEDGER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<Account>(
                    isExpanded: true,
                    initialValue: _selectedExpenseAccount,
                    hint: const Text('Select Expense Ledger (Rent, Power, Tea, etc.)'),
                    items: expenseAccounts.map((a) => DropdownMenuItem(value: a, child: Text(a.name))).toList(),
                    onChanged: (val) => setState(() => _selectedExpenseAccount = val),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('PAID FROM (Account)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<Account>(
                    isExpanded: true,
                    initialValue: _selectedCashOrBankAccount,
                    hint: const Text('Select Paid From (Cash / Bank)'),
                    items: bankAndCashAccounts.map((a) => DropdownMenuItem(value: a, child: Text(a.name))).toList(),
                    onChanged: (val) => setState(() => _selectedCashOrBankAccount = val),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 300,
          child: AppTextField(
            controller: _amountController,
            label: 'EXPENSE AMOUNT (₹)',
            hint: '0.00',
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentReceiptForm() {
    final accountsAsync = ref.watch(accountsListProvider);
    final accounts = accountsAsync.value ?? [];
    final bankAndCashAccounts = accounts.where((a) => a.accountType == 'CASH' || a.accountType == 'BANK').toList();

    final isReceipt = _currentType == VoucherType.receipt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isReceipt ? 'CUSTOMER RECEIPT SETTLEMENT' : 'SUPPLIER PAYMENT SETTLEMENT',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryHeader),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isReceipt ? 'DEPOSITED INTO (Account)' : 'PAID FROM (Account)',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<Account>(
                    isExpanded: true,
                    initialValue: _selectedCashOrBankAccount,
                    hint: const Text('Select Cash / Bank Account'),
                    items: bankAndCashAccounts.map((a) => DropdownMenuItem(value: a, child: Text(a.name))).toList(),
                    onChanged: (val) => setState(() => _selectedCashOrBankAccount = val),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: AppTextField(
                controller: _amountController,
                label: 'TRANSACTION AMOUNT (₹)',
                hint: '0.00',
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDoubleEntryStrip() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _isBalanced ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _isBalanced ? Colors.green.shade300 : Colors.red.shade300),
      ),
      child: Row(
        children: [
          // Live Balancing Indicator Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _isBalanced ? Colors.green.shade700 : Colors.red.shade700,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _isBalanced ? Icons.check_circle : Icons.warning_amber_rounded,
                  size: 14,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  _isBalanced ? 'BALANCED' : 'UNBALANCED',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),

          // Total Debit
          Text(
            'Total Debit: ${AppFormatters.formatCurrency(_totalDebit)}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(width: 16),

          // Total Credit
          Text(
            'Total Credit: ${AppFormatters.formatCurrency(_totalCredit)}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(width: 16),

          // Difference
          if (!_isBalanced && (_totalDebit > 0 || _totalCredit > 0))
            Text(
              'Diff: ${AppFormatters.formatCurrency(_balanceDifference)}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.error),
            ),

          const Spacer(),

          // Narration Input Box
          SizedBox(
            width: 320,
            child: TextField(
              controller: _narrationController,
              decoration: const InputDecoration(
                hintText: 'Enter voucher narration / accounting notes...',
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
              ),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlinePartyCreationDialog extends ConsumerStatefulWidget {
  final String companyId;
  final ContactType defaultRole;
  final VoucherType currentVoucherType;

  const _InlinePartyCreationDialog({
    required this.companyId,
    required this.defaultRole,
    required this.currentVoucherType,
  });

  @override
  ConsumerState<_InlinePartyCreationDialog> createState() => _InlinePartyCreationDialogState();
}

class _InlinePartyCreationDialogState extends ConsumerState<_InlinePartyCreationDialog> {
  final _formKey = GlobalKey<FormState>();
  late ContactType _selectedRole;

  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _gstinController = TextEditingController();
  final _panController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController(text: 'Maharashtra');
  final _addressController = TextEditingController();
  final _openingBalanceController = TextEditingController(text: '0');
  final _creditLimitController = TextEditingController(text: '0');

  String _openingType = 'DR';
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.defaultRole;
    _openingType = widget.defaultRole == ContactType.supplier ? 'CR' : 'DR';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _gstinController.dispose();
    _panController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _addressController.dispose();
    _openingBalanceController.dispose();
    _creditLimitController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final newContact = Contact(
        id: '',
        companyId: widget.companyId,
        name: _nameController.text.trim(),
        contactType: _selectedRole,
        mobile: _mobileController.text.trim().isEmpty ? null : _mobileController.text.trim(),
        email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
        address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
        city: _cityController.text.trim().isEmpty ? null : _cityController.text.trim(),
        state: _stateController.text.trim().isEmpty ? null : _stateController.text.trim(),
        gstin: _gstinController.text.trim().isEmpty ? null : _gstinController.text.trim().toUpperCase(),
        pan: _panController.text.trim().isEmpty ? null : _panController.text.trim().toUpperCase(),
        creditLimit: double.tryParse(_creditLimitController.text.trim()) ?? 0.0,
        openingBalance: double.tryParse(_openingBalanceController.text.trim()) ?? 0.0,
        openingBalanceType: _openingType,
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final savedContact = await ref.read(partiesNotifierProvider.notifier).save(newContact);

      if (mounted) {
        Navigator.of(context).pop(savedContact);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '').replaceAll('ValidationException: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: EdgeInsets.zero,
      title: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: const BoxDecoration(
          color: AppColors.primaryHeader,
          borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
        ),
        child: Row(
          children: [
            const Icon(Icons.person_add_alt_1, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.currentVoucherType == VoucherType.purchase || widget.currentVoucherType == VoucherType.payment
                        ? '+ Quick Create Supplier Party & Ledger'
                        : '+ Quick Create Customer Party & Ledger',
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'One Party = One Ledger Master Provisioning (All voucher entries preserved)',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white70, size: 20),
              onPressed: () => Navigator.of(context).pop(null),
              splashRadius: 18,
            ),
          ],
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_errorMessage!, style: const TextStyle(fontSize: 12, color: Colors.red)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Role Selector Chips
                const Text('PARTY ROLE / NATURE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Customer (Sundry Debtor)'),
                      selected: _selectedRole == ContactType.customer,
                      onSelected: (val) {
                        if (val) {
                          setState(() {
                            _selectedRole = ContactType.customer;
                            _openingType = 'DR';
                          });
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Supplier (Sundry Creditor)'),
                      selected: _selectedRole == ContactType.supplier,
                      onSelected: (val) {
                        if (val) {
                          setState(() {
                            _selectedRole = ContactType.supplier;
                            _openingType = 'CR';
                          });
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Both (Debtor & Creditor)'),
                      selected: _selectedRole == ContactType.both,
                      onSelected: (val) {
                        if (val) {
                          setState(() {
                            _selectedRole = ContactType.both;
                          });
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Party Name
                AppTextField(
                  controller: _nameController,
                  label: 'PARTY LEGAL / TRADE NAME *',
                  hint: 'e.g. Shree Ganesh Steels, Ramesh Kumar',
                  validator: (val) => Validators.required(val, 'Party name is required'),
                ),
                const SizedBox(height: 12),

                // Mobile & GSTIN
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _mobileController,
                        label: 'MOBILE NUMBER',
                        hint: '10-digit mobile number',
                        keyboardType: TextInputType.phone,
                        validator: Validators.phone,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        controller: _gstinController,
                        label: 'GSTIN (TAX ID)',
                        hint: 'e.g. 27AAAAA0000A1Z5',
                        textCapitalization: TextCapitalization.characters,
                        validator: Validators.gstin,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // City & State
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _cityController,
                        label: 'CITY / DISTRICT',
                        hint: 'e.g. Mumbai, Pune',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        controller: _stateController,
                        label: 'STATE',
                        hint: 'e.g. Maharashtra',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Opening Balance & Dr/Cr
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _openingBalanceController,
                        label: 'OPENING BALANCE (₹)',
                        hint: '0.00',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (val) => val == null || val.trim().isEmpty ? null : Validators.positiveAmount(val),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 100,
                      child: DropdownButtonFormField<String>(
                        value: _openingType,
                        decoration: const InputDecoration(
                          labelText: 'DR / CR',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'DR', child: Text('DR (Debit)')),
                          DropdownMenuItem(value: 'CR', child: Text('CR (Credit)')),
                        ],
                        onChanged: (val) => setState(() => _openingType = val ?? 'DR'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Single Ledger Rule Info Notice
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.link, color: AppColors.primaryHeader, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selectedRole == ContactType.supplier
                              ? 'Single Ledger Rule: Provisions 1 linked General Ledger under Sundry Creditors (Current Liabilities).'
                              : (_selectedRole == ContactType.customer
                                  ? 'Single Ledger Rule: Provisions 1 linked General Ledger under Sundry Debtors (Current Assets).'
                                  : 'Single Ledger Rule: Customer & Supplier operations will use the same authoritative Ledger ID.'),
                          style: const TextStyle(fontSize: 11, color: Color(0xFF334155)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(null),
          child: const Text('Cancel & Return'),
        ),
        ElevatedButton.icon(
          onPressed: _isSaving ? null : _handleSave,
          icon: _isSaving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.check, size: 16),
          label: Text(_isSaving ? 'Creating...' : 'Save & Select Party'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryHeader,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

