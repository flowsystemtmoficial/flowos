import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/grill_finance_provider.dart';

void showAddTransactionModal(BuildContext context, WidgetRef ref, bool isIncome) {
  final amountController = TextEditingController();
  final descriptionController = TextEditingController();

  const kSurface = Color(0xFF1F2833);
  const kGreen = Color(0xFF00E676);

  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: kSurface,
        title: Text(isIncome ? 'Nova Receita' : 'Nova Despesa', style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Valor (R\$)',
                labelStyle: TextStyle(color: Colors.white70),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descriptionController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Descrição',
                labelStyle: TextStyle(color: Colors.white70),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: isIncome ? kGreen : Colors.redAccent),
            onPressed: () async {
              final amount = double.tryParse(amountController.text.replaceAll(',', '.')) ?? 0;
              final desc = descriptionController.text;
              if (amount > 0 && desc.isNotEmpty) {
                Navigator.pop(context);
                await ref.read(grillFinanceProvider.notifier).addTransaction(
                  type: isIncome ? 'income' : 'expense',
                  amount: amount,
                  description: desc,
                );
              }
            },
            child: const Text('Salvar', style: TextStyle(color: Colors.white)),
          ),
        ],
      );
    },
  );
}
