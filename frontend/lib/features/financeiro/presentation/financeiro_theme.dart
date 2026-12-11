import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../data/saida.dart';

const kFinPrimary = Color(0xFF10B981);
const kFinSurface = Color(0xFF16161C);
const kFinSurfaceAlt = Color(0xFF1C1C24);
const kFinBorder = Color(0xFF2A2A35);
const kFinTextSec = Color(0xFF9CA3AF);

const kFinPago = Color(0xFF10B981);
const kFinPendente = Color(0xFF60A5FA);
const kFinVenceHoje = Color(0xFFFBBF24);
const kFinAtrasado = Color(0xFFF87171);
const kFinQuitado = Color(0xFFA78BFA);

final _brl = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
final _dataCurta = DateFormat('dd/MM', 'pt_BR');
final _dataLonga = DateFormat('dd/MM/yyyy', 'pt_BR');
final _mesAno = DateFormat("MMMM 'de' yyyy", 'pt_BR');

String brl(num v) => _brl.format(v);
String dataCurta(DateTime d) => _dataCurta.format(d);
String dataLonga(DateTime d) => _dataLonga.format(d);
String mesAno(DateTime d) {
  final s = _mesAno.format(d);
  return s[0].toUpperCase() + s.substring(1);
}

Color statusColor(StatusPagamento s) => switch (s) {
      StatusPagamento.pago => kFinPago,
      StatusPagamento.pendente => kFinPendente,
      StatusPagamento.venceHoje => kFinVenceHoje,
      StatusPagamento.atrasado => kFinAtrasado,
      StatusPagamento.quitado => kFinQuitado,
    };

IconData statusIcon(StatusPagamento s) => switch (s) {
      StatusPagamento.pago => Icons.check_circle_rounded,
      StatusPagamento.pendente => Icons.schedule_rounded,
      StatusPagamento.venceHoje => Icons.notification_important_rounded,
      StatusPagamento.atrasado => Icons.error_rounded,
      StatusPagamento.quitado => Icons.verified_rounded,
    };

Color progressoColor(ProgressoParcelamento p) => switch (p) {
      ProgressoParcelamento.naoIniciado => kFinTextSec,
      ProgressoParcelamento.emAndamento => kFinPendente,
      ProgressoParcelamento.retaFinal => kFinVenceHoje,
      ProgressoParcelamento.quitado => kFinQuitado,
    };

/// Texto curto de vencimento ("Vence em 3 dias", "Atrasada há 2 dias"...).
String vencimentoLabel(Saida s) {
  if (s.quitado) return 'Quitada';
  final dias = s.diasParaVencimento;
  final prox = s.proximoVencimento;
  if (prox == null || dias == null) return 'Sem vencimento';
  if (dias < 0) return 'Atrasada há ${-dias} ${-dias == 1 ? 'dia' : 'dias'}';
  if (dias == 0) return 'Vence hoje';
  if (dias == 1) return 'Vence amanhã';
  if (dias <= 30) return 'Vence em $dias dias · ${dataCurta(prox)}';
  return 'Vence em ${dataLonga(prox)}';
}

IconData categoriaIcon(String categoria) {
  final c = categoria.toLowerCase();
  if (c.contains('moradia') || c.contains('aluguel')) return Icons.home_rounded;
  if (c.contains('consumo') || c.contains('luz') || c.contains('água')) return Icons.bolt_rounded;
  if (c.contains('internet') || c.contains('telefone')) return Icons.wifi_rounded;
  if (c.contains('transporte') || c.contains('carro')) return Icons.directions_car_rounded;
  if (c.contains('alimenta') || c.contains('mercado')) return Icons.shopping_basket_rounded;
  if (c.contains('saúde') || c.contains('saude')) return Icons.favorite_rounded;
  if (c.contains('educa')) return Icons.school_rounded;
  if (c.contains('assinatura')) return Icons.subscriptions_rounded;
  if (c.contains('cartão') || c.contains('cartao')) return Icons.credit_card_rounded;
  if (c.contains('empréstimo') || c.contains('financiamento')) return Icons.account_balance_rounded;
  if (c.contains('imposto') || c.contains('taxa')) return Icons.receipt_long_rounded;
  if (c.contains('seguro')) return Icons.shield_rounded;
  if (c.contains('lazer')) return Icons.celebration_rounded;
  if (c.contains('pessoal')) return Icons.person_rounded;
  if (c.contains('fornecedor')) return Icons.local_shipping_rounded;
  return Icons.category_rounded;
}

/// Paleta fixa e estável por categoria (mesma categoria → mesma cor).
Color categoriaColor(String categoria) {
  const palette = [
    Color(0xFF10B981),
    Color(0xFF60A5FA),
    Color(0xFFF472B6),
    Color(0xFFFBBF24),
    Color(0xFFA78BFA),
    Color(0xFF22D3EE),
    Color(0xFFFB923C),
    Color(0xFF34D399),
  ];
  final hash = categoria.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) & 0x7fffffff);
  return palette[hash % palette.length];
}

TextStyle finText(double size, {FontWeight weight = FontWeight.w500, Color color = Colors.white, double? spacing}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color, letterSpacing: spacing);

/// Cartão de vidro escuro padrão do ecossistema (mesmo visual do Command Center).
class FinGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double radius;

  const FinGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderColor,
    this.onTap,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: kFinSurface.withValues(alpha: 0.85),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: BorderSide(color: borderColor ?? Colors.white.withValues(alpha: 0.06)),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class FinStatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const FinStatusPill({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(label, style: finText(10.5, weight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class FinEyebrow extends StatelessWidget {
  final String text;
  final Color color;
  const FinEyebrow(this.text, {super.key, this.color = kFinPrimary});

  @override
  Widget build(BuildContext context) {
    return Text(text.toUpperCase(), style: finText(9.5, weight: FontWeight.w800, color: color, spacing: 1.4));
  }
}

void finPopOrHome(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/financeiro/saidas');
  }
}

/// AppBar translúcida usada nas telas internas do Financeiro.
PreferredSizeWidget finAppBar(BuildContext context, String title, {List<Widget>? actions, VoidCallback? onBack}) {
  return AppBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    centerTitle: false,
    leading: IconButton(
      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Colors.white),
      onPressed: onBack ?? () => finPopOrHome(context),
    ),
    title: Text(title, style: finText(17, weight: FontWeight.w800, spacing: -0.3)),
    actions: actions,
  );
}
