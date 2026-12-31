import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../grill_theme.dart';
import '../../data/models/mesa_model.dart';

// ────────────────────────────────────────────────────────────────────────────
//  Constantes de cor GrillFlow
// ────────────────────────────────────────────────────────────────────────────
const _kTextSec = Color(0xFFC5C6C7);
const _kCardBg = Color(0xCC09090B);
const _kOcupada = Color(0xFFFFB300);

final _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

// ────────────────────────────────────────────────────────────────────────────
//  Card de Mesa — "GrillMesaCard"
// ────────────────────────────────────────────────────────────────────────────
class GrillMesaCard extends StatefulWidget {
  final MesaModel mesa;
  final bool isSelected;
  final VoidCallback onTap;

  const GrillMesaCard({
    super.key,
    required this.mesa,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<GrillMesaCard> createState() => _GrillMesaCardState();
}

class _GrillMesaCardState extends State<GrillMesaCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    if (widget.mesa.status == StatusMesa.fechando) {
      _pulseCtrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(GrillMesaCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mesa.status == StatusMesa.fechando && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    } else if (widget.mesa.status != StatusMesa.fechando && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Color get _statusColor {
    return switch (widget.mesa.status) {
      StatusMesa.livre => Colors.green.shade400,
      StatusMesa.ocupada => _kOcupada,
      StatusMesa.fechando => grillPrimary(context),
      StatusMesa.agrupada => Colors.grey.shade600,
    };
  }

  String get _statusLabel {
    return switch (widget.mesa.status) {
      StatusMesa.livre => 'Livre',
      StatusMesa.ocupada => 'Ocupada',
      StatusMesa.fechando => 'Pediu Conta',
      StatusMesa.agrupada => 'Agrupada',
    };
  }

  IconData get _statusIcon {
    return switch (widget.mesa.status) {
      StatusMesa.livre => Icons.check_circle_outline,
      StatusMesa.ocupada => Icons.people_alt_outlined,
      StatusMesa.fechando => Icons.receipt_long_outlined,
      StatusMesa.agrupada => Icons.link,
    };
  }

  /// Tempo decorrido desde abertura
  String get _tempoAberto {
    if (widget.mesa.horaAbertura == null) return '';
    final diff = DateTime.now().difference(widget.mesa.horaAbertura!);
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    if (h > 0) return '${h}h ${m}min';
    return '${m}min';
  }

  /// Nome do cliente ou, sem ele, do garçom.
  String? get _quem {
    for (final nome in [widget.mesa.nomeCliente, widget.mesa.garcom]) {
      if (nome != null && nome.trim().isNotEmpty) return nome.trim();
    }
    return null;
  }

  void _onTap() {
    if (widget.mesa.status == StatusMesa.agrupada) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Esta mesa está agrupada a outra mesa.')),
      );
      return;
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < 600;
    return AnimatedBuilder(
      animation: _pulseAnim,
      builder: (context, child) {
        final status = widget.mesa.status;
        final fechando = status == StatusMesa.fechando;
        final livre = status == StatusMesa.livre;

        // Só a mesa que pediu a conta tem o fundo preenchido.
        final fundo = fechando
            ? Color.alphaBlend(
                grillPrimary(context).withValues(alpha: 0.3 + (_pulseAnim.value * 0.2)),
                _kCardBg,
              )
            : _kCardBg;

        final Color borda;
        if (widget.isSelected) {
          borda = grillPrimary(context);
        } else if (fechando) {
          borda = _statusColor.withValues(alpha: 0.6 + (_pulseAnim.value * 0.4));
        } else if (livre) {
          borda = Colors.white.withValues(alpha: 0.18);
        } else {
          borda = _statusColor;
        }

        return RepaintBoundary(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _onTap,
              borderRadius: BorderRadius.circular(16),
              splashColor: _statusColor.withValues(alpha: 0.1),
              highlightColor: _statusColor.withValues(alpha: 0.05),
              child: Ink(
                decoration: BoxDecoration(
                  color: fundo,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borda, width: widget.isSelected ? 2.5 : 1.5),
                  boxShadow: [
                    if (widget.isSelected)
                      BoxShadow(
                        color: grillPrimary(context).withValues(alpha: 0.4),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                  ],
                ),
                child: compacto ? _conteudoCompacto() : _conteudoAmplo(),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Texto de situação: branco sobre o fundo preenchido, colorido nos demais.
  Color get _statusTextColor =>
      widget.mesa.status == StatusMesa.fechando ? Colors.white : _statusColor;

  Widget _conteudoCompacto() {
    final livre = widget.mesa.status == StatusMesa.livre;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.mesa.numero.toString().padLeft(2, '0'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          Row(
            children: [
              Icon(_statusIcon, size: 12, color: _statusTextColor),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  _statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _statusTextColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (!livre)
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => FittedBox(
                  // Encolhe em vez de estourar com a fonte grande do sistema.
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_quem != null)
                          Text(
                            _quem!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _kTextSec, fontSize: 11),
                          ),
                        Text(
                          _moeda.format(widget.mesa.valorAtual),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _tempoAberto,
                          style: const TextStyle(color: _kTextSec, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _conteudoAmplo() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: número + badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MESA',
                      style: TextStyle(
                        color: _kTextSec,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(
                      widget.mesa.numero.toString().padLeft(2, '0'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _statusColor.withValues(alpha: 0.4), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_statusIcon, size: 10, color: _statusTextColor),
                    const SizedBox(width: 3),
                    Text(
                      _statusLabel,
                      style: TextStyle(
                        color: _statusTextColor,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (widget.mesa.status != StatusMesa.livre) ...[
            const Spacer(),

            // Divisor sutil
            Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.06),
              margin: const EdgeInsets.symmetric(vertical: 4),
            ),

            // Footer: quem, valor e tempo
            if (_quem != null)
              Text(
                _quem!,
                style: const TextStyle(
                  color: _kTextSec,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    _moeda.format(widget.mesa.valorAtual),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.access_time, size: 10, color: _kTextSec),
                    const SizedBox(width: 2),
                    Text(
                      _tempoAberto,
                      style: const TextStyle(color: _kTextSec, fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
