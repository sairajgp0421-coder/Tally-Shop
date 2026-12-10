import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../masters/providers/master_providers.dart';
import 'general_ledger_page.dart';

class BankBookPage extends ConsumerWidget {
  const BankBookPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsNotifierProvider);

    return accountsAsync.when(
      data: (accounts) {
        final bankAccount = accounts.firstWhere(
          (a) => (a.code?.toUpperCase().startsWith('BANK') ?? false) || a.name.toLowerCase().contains('bank'),
          orElse: () => accounts.isNotEmpty ? accounts.first : throw Exception('No Bank account configured'),
        );
        return GeneralLedgerPage(initialAccountId: bankAccount.id);
      },
      loading: () => const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, stack) => Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: Text('Error finding bank account: $err', style: const TextStyle(color: AppColors.error))),
      ),
    );
  }
}
