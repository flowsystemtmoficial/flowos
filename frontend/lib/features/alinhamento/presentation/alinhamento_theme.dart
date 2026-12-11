import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../data/visao.dart';

const kAlnPrimary = Color(0xFF8B5CF6);
const kAlnGold = Color(0xFFFBBF24);
const kAlnBackground = Color(0xFF0E0E13);
const kAlnSurface = Color(0xFF16161C);
const kAlnSurfaceAlt = Color(0xFF1C1C24);
const kAlnBorder = Color(0xFF2A2A35);
const kAlnTextSec = Color(0xFF9CA3AF);

final _dataLonga = DateFormat('dd/MM/yyyy', 'pt_BR');
String dataLonga(DateTime d) => _dataLonga.format(d);

TextStyle alnText(double size, {FontWeight weight = FontWeight.w500, Color color = Colors.white, double? spacing}) {
  // Escala tipográfica refinada para melhor densidade visual e leitura no monitor do PC.
  final adjustedSize = size > 13 ? (size * 0.92) : (size * 0.96);
  return GoogleFonts.inter(fontSize: adjustedSize, fontWeight: weight, color: color, letterSpacing: spacing);
}

Color tipoColor(TipoVisao t) => switch (t) {
  TipoVisao.idPessoal => kAlnPrimary,
  TipoVisao.pilar => const Color(0xFF22D3EE),
  TipoVisao.grandeSonho => const Color(0xFFF472B6),
};

IconData tipoIcon(TipoVisao t) => switch (t) {
  TipoVisao.idPessoal => Icons.fingerprint_rounded,
  TipoVisao.pilar => Icons.account_balance_rounded,
  TipoVisao.grandeSonho => Icons.rocket_launch_rounded,
};

Color statusColor(StatusJornada s) => switch (s) {
  StatusJornada.emJornada => const Color(0xFF60A5FA),
  StatusJornada.retaFinal => kAlnGold,
  StatusJornada.atrasada => const Color(0xFFF87171),
  StatusJornada.semPrazo => kAlnTextSec,
  StatusJornada.pausada => const Color(0xFF6B7280),
  StatusJornada.conquistada => const Color(0xFF10B981),
};

/// "3 anos e 2 meses", "45 dias", "hoje".
String duracaoLabel(int dias) {
  if (dias <= 0) return 'hoje';
  if (dias < 60) return '$dias ${dias == 1 ? 'dia' : 'dias'}';
  final anos = dias ~/ 365;
  final meses = (dias % 365) ~/ 30;
  if (anos == 0) return '$meses meses';
  final a = '$anos ${anos == 1 ? 'ano' : 'anos'}';
  return meses == 0 ? a : '$a e $meses ${meses == 1 ? 'mês' : 'meses'}';
}

/// Texto curto do tempo de jornada para o card.
String jornadaLabel(Visao v) {
  if (v.conquistada) return 'Conquistada em ${duracaoLabel(v.tempoJornadaDias)} de jornada';
  final base = 'Jornada de ${duracaoLabel(v.tempoJornadaDias)}';
  final dias = v.diasParaAlvo;
  if (dias == null) return base;
  if (dias < 0) return '$base · alvo passou há ${duracaoLabel(-dias)}';
  if (dias == 0) return '$base · alvo é hoje';
  return '$base · faltam ${duracaoLabel(dias)}';
}

class AlnPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const AlnPill({super.key, required this.label, required this.color, this.icon});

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
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
          Text(
            label,
            style: alnText(10.5, weight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

/// Cor de cada seção da página da visão (paleta dos títulos do vision board no Notion).
Color secaoColor(SecaoVisao s) => switch (s) {
  SecaoVisao.inspiracao => const Color(0xFFD8A73A),
  SecaoVisao.desafio => const Color(0xFFE05A4F),
  SecaoVisao.galeria => const Color(0xFF4A90E2),
};
