import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/auth/auth_provider.dart';
import '../../../../core/auth/auth_service.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/widgets/glass_container.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;
import '../providers/grill_caixa_provider.dart';
import '../providers/grill_pdv_provider.dart';
import '../../data/models/mesa_model.dart';

String resolveGrillCaixaOperatorName(WidgetRef ref) {
  final user = ref.read(currentUserProvider);
  final ctxUser = ref.read(userContextProvider).valueOrNull?['user'] as Map<String, dynamic>?;

  final name = user?.name?.trim();
  if (name != null && name.isNotEmpty) return name;

  final username = (ctxUser?['username'] as String?)?.trim() ?? user?.username?.trim();
  if (username != null && username.isNotEmpty) return username;

  final email = user?.email.trim();
  if (email != null && email.isNotEmpty) {
    return email.split('@').first;
  }

  return 'Usuário';
}

Future<void> handleGrillAbrirCaixa(
  BuildContext context,
  WidgetRef ref, {
  required Color primary,
  Color? secondary,
  VoidCallback? onLoadingChanged,
}) async {
  final operatorName = resolveGrillCaixaOperatorName(ref);
  final accentSecondary = secondary ??
      (grill_config.ClientConfig.isCustomClient
          ? grill_config.ClientConfig.secondaryColor
          : const Color(0xFFFFB300));
  final valorController = TextEditingController(text: '0,00');

  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (ctx) => _GrillCaixaDialogShell(
      primary: primary,
      secondary: accentSecondary,
      title: 'Abrir Caixa',
      icon: Icons.lock_open_rounded,
      confirmLabel: 'Abrir turno',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _operatorBadge(primary: primary, operatorName: operatorName),
          const SizedBox(height: 18),
          TextField(
            controller: valorController,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: GoogleFonts.inter(color: Colors.white, fontSize: 16),
            decoration: _inputDecoration(
              primary: primary,
              label: 'Fundo de caixa (R\$)',
              hint: '0,00',
            ),
          ),
        ],
      ),
    ),
  );

  if (confirmed != true) return;

  onLoadingChanged?.call();
  try {
    final initialBalance = double.tryParse(valorController.text.replaceAll(',', '.')) ?? 0.0;
    await ref.read(grillCaixaProvider.notifier).abrirCaixa(operatorName, initialBalance);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Caixa aberto por $operatorName')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  } finally {
    onLoadingChanged?.call();
  }
}

Future<void> handleGrillFecharCaixa(
  BuildContext context,
  WidgetRef ref,
  String caixaId, {
  Color? primary,
  Color? secondary,
  VoidCallback? onLoadingChanged,
}) async {
  final config = ref.read(appConfigProvider);
  final accentPrimary = primary ?? config.primaryColor;
  final accentSecondary = secondary ??
      (grill_config.ClientConfig.isCustomClient
          ? grill_config.ClientConfig.secondaryColor
          : const Color(0xFFFFB300));

  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (ctx) => _GrillCaixaDialogShell(
      primary: accentPrimary,
      secondary: accentSecondary,
      title: 'Fechar Caixa',
      icon: Icons.lock_rounded,
      confirmLabel: 'Fechar turno',
      confirmColor: Colors.redAccent.shade700,
      content: Text(
        'Encerrar o turno atual? Novas vendas ficarão bloqueadas até abrir o caixa novamente.',
        style: GoogleFonts.inter(color: Colors.white70, fontSize: 14, height: 1.45),
      ),
    ),
  );

  if (confirmed != true) return;

  final mesas = ref.read(grillPdvProvider).valueOrNull?.mesas ?? const [];
  final openTables = mesas
      .where((m) =>
          m.status == StatusMesa.ocupada || m.status == StatusMesa.fechando)
      .length;
  if (openTables > 0) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Há $openTables mesa(s) aberta(s). Finalize ou cancele antes de fechar o caixa.',
          ),
        ),
      );
    }
    return;
  }

  onLoadingChanged?.call();
  try {
    await ref.read(grillCaixaProvider.notifier).fecharCaixa(caixaId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Caixa fechado com sucesso!')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  } finally {
    onLoadingChanged?.call();
  }
}

Future<void> handleGrillCaixaMovimento(
  BuildContext context,
  WidgetRef ref, {
  required bool isSangria,
  required Color primary,
  Color? secondary,
}) async {
  final operatorName = resolveGrillCaixaOperatorName(ref);
  final accentSecondary = secondary ??
      (grill_config.ClientConfig.isCustomClient
          ? grill_config.ClientConfig.secondaryColor
          : const Color(0xFFFFB300));
  final valorCtrl = TextEditingController();
  final descCtrl = TextEditingController();

  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (ctx) => _GrillCaixaDialogShell(
      primary: primary,
      secondary: accentSecondary,
      title: isSangria ? 'Sangria' : 'Suprimento',
      icon: isSangria ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
      confirmLabel: isSangria ? 'Registrar sangria' : 'Registrar suprimento',
      confirmColor: isSangria ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isSangria
                ? 'Retirada de valor do caixa para depósito ou uso externo.'
                : 'Entrada de valor no caixa para reforço do turno.',
            style: GoogleFonts.inter(color: Colors.white60, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 16),
          _operatorBadge(primary: primary, operatorName: operatorName),
          const SizedBox(height: 16),
          TextField(
            controller: valorCtrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: GoogleFonts.inter(color: Colors.white, fontSize: 16),
            decoration: _inputDecoration(
              primary: primary,
              label: 'Valor (R\$)',
              hint: '0,00',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: descCtrl,
            style: GoogleFonts.inter(color: Colors.white, fontSize: 16),
            maxLines: 2,
            decoration: _inputDecoration(
              primary: primary,
              label: 'Descrição (opcional)',
              hint: isSangria ? 'Ex.: Depósito bancário' : 'Ex.: Reforço de troco',
            ),
          ),
        ],
      ),
    ),
  );

  if (confirmed != true) return;

  final amount = double.tryParse(valorCtrl.text.replaceAll(',', '.')) ?? 0;
  if (amount <= 0) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um valor maior que zero.')),
      );
    }
    return;
  }

  try {
    if (isSangria) {
      await ref.read(grillCaixaProvider.notifier).sangria(amount, description: descCtrl.text.trim());
    } else {
      await ref.read(grillCaixaProvider.notifier).suprimento(amount, description: descCtrl.text.trim());
    }
    ref.invalidate(grillCaixaMovementsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${isSangria ? 'Sangria' : 'Suprimento'} registrado com sucesso')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }
}

Widget _operatorBadge({required Color primary, required String operatorName}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: primary.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: primary.withValues(alpha: 0.28)),
    ),
    child: Row(
      children: [
        Icon(Icons.person_outline_rounded, color: primary, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Operador',
                style: GoogleFonts.inter(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                operatorName,
                style: GoogleFonts.inter(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

InputDecoration _inputDecoration({
  required Color primary,
  required String label,
  String? hint,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: GoogleFonts.inter(color: Colors.white54),
    hintStyle: GoogleFonts.inter(color: Colors.white24),
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.05),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: primary.withValues(alpha: 0.7), width: 1.5),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  );
}

class _GrillCaixaDialogShell extends StatelessWidget {
  final Color primary;
  final Color secondary;
  final String title;
  final IconData icon;
  final Widget content;
  final String confirmLabel;
  final Color? confirmColor;

  const _GrillCaixaDialogShell({
    required this.primary,
    required this.secondary,
    required this.title,
    required this.icon,
    required this.content,
    required this.confirmLabel,
    this.confirmColor,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: primary.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
        mobileWebBgColor: const Color(0xFF16161C).withValues(alpha: 0.97),
        nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.9),
        blurSigma: 18,
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primary, secondary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            content,
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white60,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      'Cancelar',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: confirmColor ?? primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    child: Text(
                      confirmLabel,
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
