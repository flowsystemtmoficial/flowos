import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/screens/screen_access.dart';
import '../../core/grill_date_utils.dart';
import '../../data/models/caixa_model.dart';
import '../providers/grill_caixa_provider.dart';
import 'grill_caixa_dialogs.dart';

class GrillCaixaCarouselCard extends ConsumerStatefulWidget {
  final Color primary;
  final Color secondary;

  const GrillCaixaCarouselCard({
    super.key,
    required this.primary,
    required this.secondary,
  });

  @override
  ConsumerState<GrillCaixaCarouselCard> createState() => _GrillCaixaCarouselCardState();
}

class _GrillCaixaCarouselCardState extends ConsumerState<GrillCaixaCarouselCard> {
  bool _actionLoading = false;

  void _toggleLoading() => setState(() => _actionLoading = !_actionLoading);

  @override
  Widget build(BuildContext context) {
    final caixaAsync = ref.watch(grillCaixaProvider);
    final currency = NumberFormat.simpleCurrency(locale: 'pt_BR');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: widget.primary.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: widget.primary.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: caixaAsync.when(
        loading: () => _content(
          isOpen: false,
          loading: true,
          currency: currency,
          caixa: null,
        ),
        error: (_, __) => _content(
          isOpen: false,
          currency: currency,
          caixa: null,
        ),
        data: (caixa) {
          final isOpen = caixa != null && caixa.status == 'aberto';
          return _content(
            isOpen: isOpen,
            currency: currency,
            caixa: caixa,
          );
        },
      ),
    );
  }

  Widget _content({
    required bool isOpen,
    required NumberFormat currency,
    CaixaModel? caixa,
    bool loading = false,
  }) {
    final vendasTurno = isOpen && caixa != null ? caixa.vendasTurno : 0.0;
    final turnoLabel = isOpen && caixa?.openedAt != null ? _formatTurnoDuration(caixa!.openedAt!) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.point_of_sale_outlined, color: widget.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Caixa',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _statusChip(isOpen: isOpen, loading: loading),
          ],
        ),
        const SizedBox(height: 10),
        if (loading)
          Text(
            '...',
            style: GoogleFonts.inter(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          )
        else if (!isOpen) ...[
          Text(
            'Fechado',
            style: GoogleFonts.inter(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Abra o turno para liberar vendas',
            style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
          ),
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _metric(
                  label: 'Saldo',
                  value: currency.format(caixa!.currentBalance),
                  subtitle: caixa.openedBy != null ? caixa.openedBy : null,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: Colors.white.withValues(alpha: 0.12),
              ),
              Expanded(
                child: _metric(
                  label: 'Vendas',
                  value: currency.format(vendasTurno),
                  subtitle: turnoLabel != null && caixa.openedAt != null
                      ? '${formatGrillTime(caixa.openedAt)} · $turnoLabel'
                      : null,
                ),
              ),
            ],
          ),
        ],
        const Spacer(),
        if (_actionLoading)
          Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: widget.primary),
            ),
          )
        else if (!loading)
          Row(
            children: [
              if (isOpen) ...[
                if (ref.watch(screenGateProvider)('/grillflow/balcao')) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.go('/grillflow/balcao'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      'Vender',
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ],
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: caixa == null
                        ? null
                        : () => handleGrillFecharCaixa(
                              context,
                              ref,
                              caixa.id,
                              primary: widget.primary,
                              secondary: widget.secondary,
                              onLoadingChanged: _toggleLoading,
                            ),
                    icon: const Icon(Icons.lock, size: 14),
                    label: Text(
                      'Fechar',
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ] else
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => handleGrillAbrirCaixa(
                      context,
                      ref,
                      primary: widget.primary,
                      secondary: widget.secondary,
                      onLoadingChanged: _toggleLoading,
                    ),
                    icon: const Icon(Icons.lock_open, size: 14),
                    label: Text(
                      'Abrir caixa',
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _statusChip({required bool isOpen, bool loading = false}) {
    if (loading) {
      return Text('...', style: GoogleFonts.inter(color: Colors.white38, fontSize: 9));
    }

    final color = isOpen ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
    final label = isOpen ? 'ABERTO' : 'FECHADO';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: isOpen
            ? LinearGradient(
                colors: [
                  widget.primary.withValues(alpha: 0.35),
                  widget.secondary.withValues(alpha: 0.25),
                ],
              )
            : null,
        color: isOpen ? null : color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: (isOpen ? widget.primary : color).withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: isOpen ? const Color(0xFF10B981) : color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric({required String label, required String value, String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(color: Colors.white54, fontSize: 9, fontWeight: FontWeight.w600),
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.inter(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: GoogleFonts.inter(color: Colors.white38, fontSize: 8),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ],
      ],
    );
  }

  String _formatTurnoDuration(DateTime openedAt) {
    final diff = DateTime.now().difference(openedAt);
    if (diff.inHours >= 1) return '${diff.inHours}h ${diff.inMinutes % 60}min';
    if (diff.inMinutes >= 1) return '${diff.inMinutes} min';
    return 'agora';
  }
}
