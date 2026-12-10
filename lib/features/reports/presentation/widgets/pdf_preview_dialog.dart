import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../../../core/constants/app_colors.dart';

class PdfPreviewDialog extends StatelessWidget {
  final String title;
  final Future<Uint8List> Function() onGeneratePdf;

  const PdfPreviewDialog({
    super.key,
    required this.title,
    required this.onGeneratePdf,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required Future<Uint8List> Function() onGeneratePdf,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 30),
        child: PdfPreviewDialog(
          title: title,
          onGeneratePdf: onGeneratePdf,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        backgroundColor: AppColors.primaryHeader,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Close Preview',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: PdfPreview(
        build: (format) => onGeneratePdf(),
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        pdfFileName: '${title.toLowerCase().replaceAll(' ', '_')}.pdf',
      ),
    );
  }
}
