import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/constants/app_constants.dart';
import '../../../core/models/voucher.dart';

class InvoicePrintService {
  static final NumberFormat _inrPdfFormat = NumberFormat('#,##,##0.00', 'en_IN');

  static String formatAmount(double amount) {
    return 'Rs. ${_inrPdfFormat.format(amount)}';
  }

  static Future<Uint8List> generateVoucherDocumentPdf(
    Voucher voucher, {
    String shopName = 'Vijayrath Store',
    String businessAddress = 'Shop #4, Main Market, Indore, MP - 452001',
    String shopPhone = '+91 98260 12345',
    String shopGstin = '23AABCU9603R1ZM',
  }) async {
    final doc = pw.Document();
    final dateFormat = DateFormat('dd-MMM-yyyy');

    pw.MemoryImage? logoImage;
    try {
      final logoBytes = await rootBundle.load(AppConstants.logoAssetPath);
      logoImage = pw.MemoryImage(logoBytes.buffer.asUint8List());
    } catch (_) {
      // Gracefully fall back if running in test environment or offline asset missing
    }

    String docTitle;
    switch (voucher.voucherType.toUpperCase()) {
      case 'SALE':
        docTitle = 'TAX INVOICE';
        break;
      case 'PURCHASE':
        docTitle = 'PURCHASE VOUCHER';
        break;
      case 'RECEIPT':
        docTitle = 'OFFICIAL MONEY RECEIPT';
        break;
      case 'PAYMENT':
        docTitle = 'PAYMENT DISBURSEMENT VOUCHER';
        break;
      case 'EXPENSE':
        docTitle = 'EXPENSE VOUCHER';
        break;
      case 'CREDIT_NOTE':
        docTitle = 'CREDIT NOTE';
        break;
      case 'DEBIT_NOTE':
        docTitle = 'DEBIT NOTE';
        break;
      default:
        docTitle = '${voucher.voucherType} VOUCHER';
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (logoImage != null)
                        pw.Container(
                          width: 44,
                          height: 44,
                          margin: const pw.EdgeInsets.only(right: 10),
                          child: pw.Image(logoImage),
                        ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(shopName.toUpperCase(), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                          pw.SizedBox(height: 2),
                          pw.Text(businessAddress, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                          pw.Text('Phone: $shopPhone | GSTIN: $shopGstin', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                        ],
                      ),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.blue900, width: 1.5),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Text(
                      docTitle,
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 16),
              pw.Divider(color: PdfColors.grey400),

              // Metadata & Party details
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Party Box
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey100,
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('BILLED TO / PARTY DETAILS:', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                          pw.SizedBox(height: 4),
                          pw.Text(voucher.contactName ?? 'Cash / Counter Customer', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                          if (voucher.contactType != null)
                            pw.Text('Type: ${voucher.contactType}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                        ],
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 20),

                  // Voucher Meta Box
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey100,
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('VOUCHER NUMBER: ${voucher.voucherNo}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 2),
                          pw.Text('DATE: ${dateFormat.format(voucher.voucherDate)}', style: const pw.TextStyle(fontSize: 9)),
                          if (voucher.referenceNo != null && voucher.referenceNo!.isNotEmpty)
                            pw.Text('REFERENCE #: ${voucher.referenceNo}', style: const pw.TextStyle(fontSize: 9)),
                          pw.Text('STATUS: ${voucher.status}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 16),

              // Items Table (if any) or Ledger Entries
              if (voucher.voucherItems != null && voucher.voucherItems!.isNotEmpty) ...[
                pw.Text('TRANSACTION LINE ITEMS', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 6),
                pw.TableHelper.fromTextArray(
                  headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5),
                  cellStyle: const pw.TextStyle(fontSize: 8),
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  headers: ['#', 'PRODUCT / ITEM DESCRIPTION', 'QTY', 'RATE (Rs.)', 'TAX (Rs.)', 'TOTAL (Rs.)'],
                  data: voucher.voucherItems!.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final item = entry.value;
                    return [
                      '$idx',
                      item.productName ?? 'Item ${item.productId}',
                      '${item.quantity}',
                      formatAmount(item.unitRate),
                      formatAmount(item.taxAmount),
                      formatAmount(item.totalAmount),
                    ];
                  }).toList(),
                ),
                pw.SizedBox(height: 12),
              ],

              // Accounting Double-Entry Distribution
              if (voucher.ledgerEntries != null && voucher.ledgerEntries!.isNotEmpty) ...[
                pw.Text('DOUBLE-ENTRY LEDGER POSTING', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 6),
                pw.TableHelper.fromTextArray(
                  headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5),
                  cellStyle: const pw.TextStyle(fontSize: 8),
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  headers: ['ACCOUNT HEAD', 'PARTICULARS / NARRATION', 'DEBIT (Rs.)', 'CREDIT (Rs.)'],
                  data: voucher.ledgerEntries!.map((e) {
                    return [
                      e.accountName ?? e.accountId,
                      e.narration ?? voucher.narration ?? '-',
                      e.debit > 0 ? formatAmount(e.debit) : '-',
                      e.credit > 0 ? formatAmount(e.credit) : '-',
                    ];
                  }).toList(),
                ),
                pw.SizedBox(height: 12),
              ],

              // Total Summary Strip
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: const pw.BoxDecoration(
                  color: PdfColors.grey100,
                  border: pw.Border(top: pw.BorderSide(color: PdfColors.black, width: 1.5)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('TOTAL INVOICE / VOUCHER AMOUNT:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.Text(
                      formatAmount(voucher.totalAmount),
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14, color: PdfColors.blue900),
                    ),
                  ],
                ),
              ),

              if (voucher.narration != null && voucher.narration!.isNotEmpty) ...[
                pw.SizedBox(height: 10),
                pw.Text('Narration: ${voucher.narration}', style: const pw.TextStyle(fontSize: 9, fontStyle: pw.FontStyle.italic, color: PdfColors.grey700)),
              ],

              pw.Spacer(),

              // Signatures & Footer
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Container(width: 140, height: 1, color: PdfColors.grey600),
                      pw.SizedBox(height: 4),
                      pw.Text('Receiver Signature', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(width: 140, height: 1, color: PdfColors.grey600),
                      pw.SizedBox(height: 4),
                      pw.Text('Authorized Signatory ($shopName)', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Text('Thank you for your business! | Powered by Antigravity Tally Shop', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }
}
