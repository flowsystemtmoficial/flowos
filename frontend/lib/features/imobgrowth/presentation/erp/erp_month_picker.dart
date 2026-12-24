import 'package:flutter/material.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// 'YYYY-MM' somado de [delta] meses.
String erpShiftMonth(String month, int delta) =>
    erpIso(DateTime(int.parse(month.substring(0, 4)), int.parse(month.substring(5, 7)) + delta)).substring(0, 7);

class ErpMonthPicker extends StatelessWidget {
  final String month;
  final ValueChanged<String> onChanged;
  const ErpMonthPicker({super.key, required this.month, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(
          tooltip: 'Mês anterior',
          onPressed: () => onChanged(erpShiftMonth(month, -1)),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Text(erpMonth(month), style: imobText(16, weight: FontWeight.w800)),
        IconButton(
          tooltip: 'Próximo mês',
          onPressed: () => onChanged(erpShiftMonth(month, 1)),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ]);
}
