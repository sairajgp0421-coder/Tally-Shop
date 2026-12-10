import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../masters/providers/master_providers.dart';
import 'general_ledger_page.dart';

class CashBookPage extends ConsumerWidget {
  const CashBookPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsNotifierProvider);

    return accountsAsync.when(
      data: (accounts) {
        final cashAccount = accounts.firstWhere(
          (a) => (a.code?.toUpperCase() == 'CASH') || a.name.toLowerCase().contains('cash'),
          orElse: () => accounts.isNotEmpty ? accounts.first : throw Exception('No Cash account configured'),
        );
        return GeneralLedgerPage(initialAccountId: cashAccount.id);
      },
      loading: () => const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, stack) => Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: Text('Error finding cash account: $err', style: const TextStyle(color: AppColors.error))),
      ),
    );
  }
}
