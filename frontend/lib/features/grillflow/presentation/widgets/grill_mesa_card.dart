import 'dart:ui';
import 'package:flutter/material.dart';
import '../grill_theme.dart';
import '../../data/models/mesa_model.dart';

// ────────────────────────────────────────────────────────────────────────────
//  Constantes de cor GrillFlow
// ────────────────────────────────────────────────────────────────────────────
const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kTextSec = Color(0xFFC5C6C7);
const _kSurfaceHigh = Color(0xFF2A3644);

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

  Color get _borderColor {
    return switch (widget.mesa.status) {
      StatusMesa.livre => Colors.green.shade400,
      StatusMesa.ocupada => Colors.red.shade400,
      StatusMesa.fechando => grillPrimary(context),
      StatusMesa.agrupada => Colors.grey.shade700,
    };
  }

  Color get _statusBadgeColor {
    return switch (widget.mesa.status) {
      StatusMesa.livre => Colors.green.shade400,
      StatusMesa.ocupada => Colors.red.shade400,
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseAnim,
      builder: (context, child) {
        final pulseOpacity = widget.mesa.status == StatusMesa.fechando
            ? 0.1 + (_pulseAnim.value * 0.25)
            : 0.0;
        final borderWidth = widget.isSelected ? 2.5 : 1.5;
        final borderOpacity = widget.mesa.status == StatusMesa.fechando
            ? 0.5 + (_pulseAnim.value * 0.5)
            : 1.0;

        return GestureDetector(
          onTap: widget.mesa.status == StatusMesa.agrupada
              ? () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Esta mesa está agrupada a outra mesa.')),
                  );
                }
              : widget.onTap,
          child: RepaintBoundary(
            child: Stack(
              children: [
                // Efeito de brilho de fundo (Glow)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: RadialGradient(
                        center: Alignment.topLeft,
                        radius: 1.5,
                        colors: [
                          _statusBadgeColor.withValues(alpha: 0.15 + (pulseOpacity * 0.5)),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        splashColor: _statusBadgeColor.withValues(alpha: 0.1),
                        highlightColor: _statusBadgeColor.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(16),
                        onTap: widget.mesa.status == StatusMesa.agrupada
                            ? () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Esta mesa está agrupada a outra mesa.')),
                                );
                              }
                            : widget.onTap,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xFF09090B).withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: widget.isSelected
                                  ? grillPrimary(context).withValues(alpha: borderOpacity)
                                  : _borderColor.withValues(alpha: borderOpacity),
                              width: borderWidth,
                            ),
                            boxShadow: [
                              if (widget.isSelected)
                                BoxShadow(
                                  color: grillPrimary(context).withValues(alpha: 0.4),
                                  blurRadius: 16,
                                  spreadRadius: 2,
                                ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              // Ícone grande e desfocado no fundo (marca d'água)
                              Positioned(
                                right: -16,
                                bottom: -16,
                                child: Icon(
                                  _statusIcon,
                                  size: 72,
                                  color: _statusBadgeColor.withValues(alpha: 0.08 + (pulseOpacity * 0.1)),
                                ),
                              ),
                              // Selecionado overlay
                              if (widget.isSelected)
                                Positioned.fill(
                                  child: Container(
                                    color: grillPrimary(context).withValues(alpha: 0.08),
                                  ),
                                ),

                  // Conteúdo do card
                  Padding(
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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _statusBadgeColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _statusBadgeColor.withValues(alpha: 0.4),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(_statusIcon,
                                      size: 10, color: _statusBadgeColor),
                                  const SizedBox(width: 3),
                                  Text(
                                    _statusLabel,
                                    style: TextStyle(
                                      color: _statusBadgeColor,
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
                          
                          // Footer: valor e tempo
                          if (widget.mesa.nomeCliente != null)
                            Text(
                              widget.mesa.nomeCliente!,
                              style: TextStyle(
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
                                  'R\$ ${widget.mesa.valorAtual.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    color: widget.mesa.status == StatusMesa.fechando
                                        ? grillPrimary(context)
                                        : Colors.white,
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
                                  const Icon(Icons.access_time,
                                      size: 10, color: _kTextSec),
                                  const SizedBox(width: 2),
                                  Text(
                                    _tempoAberto,
                                    style: const TextStyle(
                                      color: _kTextSec,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ]
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  ],
),
          ),
        );
      },
    );
  }
}
