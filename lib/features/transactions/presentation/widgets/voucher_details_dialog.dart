import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/voucher.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../reports/presentation/widgets/pdf_preview_dialog.dart';
import '../../../reports/services/invoice_print_service.dart';

class VoucherDetailsDialog extends StatelessWidget {
  final Voucher voucher;

  const VoucherDetailsDialog({super.key, required this.voucher});

  static Future<void> show(BuildContext context, Voucher voucher) {
    return showDialog(
      context: context,
      builder: (_) => VoucherDetailsDialog(voucher: voucher),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        width: 800,
        height: 600,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryHeader,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    voucher.voucherType,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  voucher.voucherNo,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () {
                    PdfPreviewDialog.show(
                      context,
                      title: '${voucher.voucherType} — ${voucher.voucherNo}',
                      onGeneratePdf: () => InvoicePrintService.generateVoucherDocumentPdf(
                        voucher,
                        shopName: 'Tally Shop',
                      ),
                    );
                  },
                  icon: const Icon(Icons.print_outlined, size: 16),
                  label: const Text('Print Document'),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Metadata Row
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.backgroundLight,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _metaItem('Date', AppFormatters.formatDate(voucher.voucherDate)),
                  _metaItem('Party / Contact', voucher.contactName ?? '—'),
                  _metaItem('Ref #', voucher.referenceNo ?? '—'),
                  _metaItem('Status', voucher.status),
                  _metaItem(
                    'Total Amount',
                    AppFormatters.formatCurrency(voucher.totalAmount),
                    isHighlight: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Tabs for Ledger Postings, Item Lines, and Stock Movements
            Expanded(
              child: DefaultTabController(
                length: 3,
                child: Column(
                  children: [
                    const TabBar(
                      labelColor: AppColors.primaryHeader,
                      unselectedLabelColor: AppColors.textMuted,
                      indicatorColor: AppColors.primaryHeader,
                      tabs: [
                        Tab(text: 'Double-Entry Ledgers (Dr/Cr)'),
                        Tab(text: 'Invoice Line Items'),
                        Tab(text: 'Stock Movements'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildLedgerEntriesTab(),
                          _buildVoucherItemsTab(),
                          _buildInventoryMovementsTab(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (voucher.narration != null && voucher.narration!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Narration: ${voucher.narration}',
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metaItem(String label, String value, {bool isHighlight = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isHighlight ? FontWeight.bold : FontWeight.w600,
            color: isHighlight ? AppColors.primaryHeader : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildLedgerEntriesTab() {
    final entries = voucher.ledgerEntries ?? [];
    if (entries.isEmpty) {
      return const Center(
        child: Text('No ledger entries recorded for this voucher.'),
      );
    }

    final totalDr = entries.fold<double>(0, (s, e) => s + e.debit);
    final totalCr = entries.fold<double>(0, (s, e) => s + e.credit);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Table(
              border: TableBorder.all(color: AppColors.borderLight),
              columnWidths: const {
                0: FlexColumnWidth(4),
                1: FlexColumnWidth(2),
                2: FlexColumnWidth(2),
                3: FlexColumnWidth(3),
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
                  children: const [
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Account', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Debit (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Credit (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Narration', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ],
                ),
                ...entries.map((entry) {
                  return TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(entry.accountName ?? entry.accountId, style: const TextStyle(fontSize: 12)),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          entry.debit > 0 ? AppFormatters.formatCurrency(entry.debit) : '—',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          textAlign: TextAlign.right,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          entry.credit > 0 ? AppFormatters.formatCurrency(entry.credit) : '—',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          textAlign: TextAlign.right,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(entry.narration ?? '—', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Double-Entry Balancing Total:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              Row(
                children: [
                  Text('Dr: ${AppFormatters.formatCurrency(totalDr)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blueGrey)),
                  const SizedBox(width: 16),
                  Text('Cr: ${AppFormatters.formatCurrency(totalCr)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blueGrey)),
                  const SizedBox(width: 16),
                  Icon(
                    (totalDr - totalCr).abs() < 0.01 ? Icons.check_circle : Icons.error,
                    size: 16,
                    color: (totalDr - totalCr).abs() < 0.01 ? Colors.green : Colors.red,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVoucherItemsTab() {
    final items = voucher.voucherItems ?? [];
    if (items.isEmpty) {
      return const Center(
        child: Text('No item lines recorded for this voucher (Financial/Adjustment voucher).'),
      );
    }

    return SingleChildScrollView(
      child: Table(
        border: TableBorder.all(color: AppColors.borderLight),
        columnWidths: const {
          0: FlexColumnWidth(4),
          1: FlexColumnWidth(2),
          2: FlexColumnWidth(2),
          3: FlexColumnWidth(2),
          4: FlexColumnWidth(2),
        },
        children: [
          TableRow(
            decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
            children: const [
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Product / Item', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
              ),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Rate (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
              ),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Tax (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
              ),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Total (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
              ),
            ],
          ),
          ...items.map((item) {
            return TableRow(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(item.productName ?? item.productId, style: const TextStyle(fontSize: 12)),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(item.quantity.toStringAsFixed(2), style: const TextStyle(fontSize: 12), textAlign: TextAlign.right),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(AppFormatters.formatCurrency(item.unitRate), style: const TextStyle(fontSize: 12), textAlign: TextAlign.right),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(AppFormatters.formatCurrency(item.taxAmount), style: const TextStyle(fontSize: 12), textAlign: TextAlign.right),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    AppFormatters.formatCurrency(item.totalAmount),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildInventoryMovementsTab() {
    final movements = voucher.inventoryMovements ?? [];
    if (movements.isEmpty) {
      return const Center(
        child: Text('No stock movements generated for this voucher.'),
      );
    }

    return SingleChildScrollView(
      child: Table(
        border: TableBorder.all(color: AppColors.borderLight),
        columnWidths: const {
          0: FlexColumnWidth(4),
          1: FlexColumnWidth(2),
          2: FlexColumnWidth(2),
          3: FlexColumnWidth(2),
          4: FlexColumnWidth(2),
        },
        children: [
          TableRow(
            decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
            children: const [
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Product', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Movement', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Quantity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
              ),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Rate', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
              ),
              Padding(
                padding: EdgeInsets.all(8),
                child: Text('Total Value', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right),
              ),
            ],
          ),
          ...movements.map((m) {
            final isOut = m.quantity < 0;
            return TableRow(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(m.productName ?? m.productId, style: const TextStyle(fontSize: 12)),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    m.movementType,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isOut ? Colors.orange.shade800 : Colors.green.shade800,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    '${m.quantity > 0 ? '+' : ''}${m.quantity.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isOut ? Colors.red : Colors.green,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(AppFormatters.formatCurrency(m.unitRate), style: const TextStyle(fontSize: 12), textAlign: TextAlign.right),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(AppFormatters.formatCurrency(m.totalValue), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), textAlign: TextAlign.right),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}
