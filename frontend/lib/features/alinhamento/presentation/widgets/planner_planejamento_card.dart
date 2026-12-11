import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl, invalidarVida;
import 'planner_planejamento_dialog.dart';

/// Card executivo de Planejamento Financeiro (Desejos & Metas Notion DB).
/// Exibe a lista completa de aquisições planejadas, progresso acumulado,
/// reserva mensal necessária, parcelamento e todas as 21 propriedades Notion.
class PlannerPlanejamentoCard extends ConsumerStatefulWidget {
  final PlannerFinanceiro planner;

  const PlannerPlanejamentoCard({
    super.key,
    required this.planner,
  });

  @override
  ConsumerState<PlannerPlanejamentoCard> createState() => _PlannerPlanejamentoCardState();
}

class _PlannerPlanejamentoCardState extends ConsumerState<PlannerPlanejamentoCard> {
  String _filtroStatus = 'ativos'; // 'todos', 'ativos', 'concluidos'
  String? _filtroPrioridade; // null, 'urgente', 'alta', 'media', 'baixa'
  final Set<String> _itensExpandidos = {};

  Future<void> _abrirUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _dialogAporteRapido(PlanejamentoItem item) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F23),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF34D399), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Aporte Rápido: ${item.desejoPrincipal}',
                style: alnText(15, weight: FontWeight.w700, color: Colors.white),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quanto deseja somar às economias guardadas deste plano?', style: alnText(12, color: kAlnTextSec)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'R\$ 0,00',
                hintStyle: const TextStyle(color: Color(0xFF71717A)),
                filled: true,
                fillColor: const Color(0xFF27272A),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancelar', style: alnText(13, color: const Color(0xFF9CA3AF))),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF34D399)),
            onPressed: () async {
              final val = double.tryParse(ctrl.text.replaceAll(',', '.')) ?? 0.0;
              if (val > 0) {
                Navigator.of(ctx).pop();
                await ref.read(alinhamentoRepositoryProvider).adicionarAportePlanejamento(item.id, val);
                ref.invalidate(plannerFinanceiroProvider);
                invalidarVida(ref);
              }
            },
            child: const Text('Confirmar Aporte', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.black)),
          ),
        ],
      ),
    );
  }

  Future<void> _excluirItem(PlanejamentoItem item) async {
    final conf = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F23),
        title: Text('Excluir Planejamento?', style: alnText(15, weight: FontWeight.w700, color: Colors.white)),
        content: Text('Deseja realmente excluir "${item.desejoPrincipal}"?', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (conf == true) {
      await ref.read(alinhamentoRepositoryProvider).deletePlanejamento(item.id);
      ref.invalidate(plannerFinanceiroProvider);
      invalidarVida(ref);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.planner.planejamentos;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    // Filtros aplicados
    var listaFiltrada = plan.itens;
    if (_filtroStatus == 'ativos') {
      listaFiltrada = listaFiltrada.where((x) => !x.concluido).toList();
    } else if (_filtroStatus == 'concluidos') {
      listaFiltrada = listaFiltrada.where((x) => x.concluido).toList();
    }

    if (_filtroPrioridade != null) {
      listaFiltrada = listaFiltrada.where((x) => x.prioridade == _filtroPrioridade).toList();
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF191919),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header do Card
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEC4899).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFEC4899).withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.track_changes_rounded, color: Color(0xFFEC4899), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Planejamento Financeiro & Desejos',
                      style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Metas de Aquisição • 21 Propriedades Notion DB & Reservas Mensais',
                      style: alnText(12, color: kAlnTextSec),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFEC4899),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => PlannerPlanejamentoDialog.show(context),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text(
                  isDesktop ? 'Novo Planejamento' : 'Novo',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // KPIs em Cards Resumidos (Total Planejado, Guardado, Reserva Mensal)
          Row(
            children: [
              Expanded(
                child: _buildKpiCard(
                  titulo: 'Total Planejado',
                  valor: brl(plan.totalPlanejado),
                  cor: Colors.white,
                  icone: Icons.receipt_long_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildKpiCard(
                  titulo: 'Total Guardado',
                  valor: brl(plan.totalGuardado),
                  cor: const Color(0xFF34D399),
                  icone: Icons.savings_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildKpiCard(
                  titulo: 'Reserva Mensal',
                  valor: '${brl(plan.totalReservaMensalNecessaria)}/mês',
                  cor: const Color(0xFFFBBF24),
                  icone: Icons.lock_outline_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Barra de Filtros (Status e Prioridade)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _filtroChip(
                rotulo: 'Em Andamento (${plan.totalAtivos})',
                ativo: _filtroStatus == 'ativos',
                onTap: () => setState(() => _filtroStatus = 'ativos'),
              ),
              _filtroChip(
                rotulo: 'Todos (${plan.totalItens})',
                ativo: _filtroStatus == 'todos',
                onTap: () => setState(() => _filtroStatus = 'todos'),
              ),
              _filtroChip(
                rotulo: 'Concluídos (${plan.totalConcluidos})',
                ativo: _filtroStatus == 'concluidos',
                onTap: () => setState(() => _filtroStatus = 'concluidos'),
              ),
              const SizedBox(width: 8),
              // Filtro rápido por prioridade
              PopupMenuButton<String?>(
                color: const Color(0xFF27272A),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                onSelected: (p) => setState(() => _filtroPrioridade = p),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: null, child: Text('Todas as Prioridades', style: TextStyle(color: Colors.white))),
                  const PopupMenuItem(value: 'urgente', child: Text('🔴 Urgente', style: TextStyle(color: Colors.white))),
                  const PopupMenuItem(value: 'alta', child: Text('🟠 Alta', style: TextStyle(color: Colors.white))),
                  const PopupMenuItem(value: 'media', child: Text('🟡 Média', style: TextStyle(color: Colors.white))),
                  const PopupMenuItem(value: 'baixa', child: Text('🟢 Baixa', style: TextStyle(color: Colors.white))),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _filtroPrioridade != null ? const Color(0xFF8B5CF6).withValues(alpha: 0.2) : const Color(0xFF27272A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _filtroPrioridade != null ? const Color(0xFF8B5CF6) : Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.filter_list_rounded, size: 14, color: _filtroPrioridade != null ? const Color(0xFF8B5CF6) : const Color(0xFF9CA3AF)),
                      const SizedBox(width: 4),
                      Text(
                        _filtroPrioridade != null ? 'Prioridade: ${_filtroPrioridade!.toUpperCase()}' : 'Filtrar Prioridade',
                        style: alnText(11, color: _filtroPrioridade != null ? const Color(0xFF8B5CF6) : const Color(0xFF9CA3AF), weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFF27272A)),
          const SizedBox(height: 14),

          // Lista de Itens do Planejamento
          if (listaFiltrada.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 32),
              alignment: Alignment.center,
              child: Column(
                children: [
                  const Icon(Icons.track_changes_outlined, size: 36, color: Color(0xFF52525B)),
                  const SizedBox(height: 8),
                  Text('Nenhum planejamento encontrado.', style: alnText(14, color: const Color(0xFF71717A), weight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('Clique em "+ Novo Planejamento" para cadastrar seu primeiro desejo ou meta.', style: alnText(12, color: const Color(0xFF52525B))),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: listaFiltrada.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (ctx, i) => _buildItemCard(listaFiltrada[i]),
            ),
        ],
      ),
    );
  }

  Widget _buildKpiCard({
    required String titulo,
    required String valor,
    required Color cor,
    required IconData icone,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF27272A).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, size: 13, color: const Color(0xFF9CA3AF)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  titulo,
                  style: alnText(11, color: const Color(0xFF9CA3AF), weight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(valor, style: alnText(14, weight: FontWeight.w800, color: cor)),
        ],
      ),
    );
  }

  Widget _filtroChip({required String rotulo, required bool ativo, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: ativo ? const Color(0xFFEC4899).withValues(alpha: 0.2) : const Color(0xFF27272A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ativo ? const Color(0xFFEC4899) : Colors.white.withValues(alpha: 0.1),
          ),
        ),
        child: Text(
          rotulo,
          style: alnText(11, color: ativo ? const Color(0xFFEC4899) : const Color(0xFF9CA3AF), weight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _buildItemCard(PlanejamentoItem it) {
    final expandido = _itensExpandidos.contains(it.id);
    final totalGuardado = it.totalEconomizado + it.investimento;

    Color corPrioridade;
    switch (it.prioridade) {
      case 'urgente':
        corPrioridade = const Color(0xFFDC2626);
        break;
      case 'alta':
        corPrioridade = const Color(0xFFEF4444);
        break;
      case 'media':
        corPrioridade = const Color(0xFFF59E0B);
        break;
      default:
        corPrioridade = const Color(0xFF10B981);
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF222226),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: it.concluido
              ? const Color(0xFF10B981).withValues(alpha: 0.3)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Linha Superior: Checkbox, Título, Badges e Valor
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Checkbox de conclusão
              InkWell(
                onTap: () async {
                  await ref.read(alinhamentoRepositoryProvider).togglePlanejamentoConcluido(it.id);
                  ref.invalidate(plannerFinanceiroProvider);
                  invalidarVida(ref);
                },
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsets.only(top: 2, right: 10),
                  decoration: BoxDecoration(
                    color: it.concluido ? const Color(0xFF10B981) : Colors.transparent,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: it.concluido ? const Color(0xFF10B981) : const Color(0xFF6B7280),
                      width: 1.5,
                    ),
                  ),
                  child: it.concluido ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
                ),
              ),

              // Título do Desejo Principal e Badges
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      it.desejoPrincipal,
                      style: alnText(
                        14,
                        weight: FontWeight.w700,
                        color: it.concluido ? const Color(0xFF9CA3AF) : Colors.white,
                      ).copyWith(
                        decoration: it.concluido ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        // Badge de Tipo
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3F3F46),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            it.tipo.toUpperCase(),
                            style: alnText(10, color: const Color(0xFFE4E4E7), weight: FontWeight.w600),
                          ),
                        ),
                        // Badge de Prioridade com Termômetro
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: corPrioridade.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: corPrioridade.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.device_thermostat_rounded, size: 11, color: corPrioridade),
                              const SizedBox(width: 2),
                              Text(
                                it.prioridade.toUpperCase(),
                                style: alnText(10, color: corPrioridade, weight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                        // Significado
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFBBF24).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '⭐ ${it.significado}/10',
                            style: alnText(10, color: const Color(0xFFFBBF24), weight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Valor Total e Guardado
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(brl(it.valor), style: alnText(15, weight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(
                    'Guardado: ${brl(totalGuardado)}',
                    style: alnText(11, color: const Color(0xFF34D399), weight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Barra de Progresso
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: (it.progresso / 100).clamp(0, 1),
              minHeight: 6,
              backgroundColor: const Color(0xFF27272A),
              valueColor: AlwaysStoppedAnimation(
                it.concluido ? const Color(0xFF10B981) : (it.progresso >= 100 ? const Color(0xFF10B981) : const Color(0xFFEC4899)),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Pílula Informativa de Info Economias (Notion style)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A30),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Text(
              it.infoEconomias,
              style: alnText(11, color: const Color(0xFFE4E4E7), weight: FontWeight.w600),
            ),
          ),

          // Bloco Detalhado das 21 Propriedades (Expansível)
          if (expandido) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFF2E2E34)),
            const SizedBox(height: 10),

            _buildPropriedadeItem(
              icone: Icons.savings_outlined,
              rotulo: 'Investimento Alocado',
              valor: brl(it.investimento),
            ),
            _buildPropriedadeItem(
              icone: Icons.calendar_today_outlined,
              rotulo: 'Expectativa (Prazo)',
              valor: it.expectativa != null ? DateFormat('dd/MM/yyyy').format(it.expectativa!) : 'Não definida',
            ),
            _buildPropriedadeItem(
              icone: Icons.hourglass_empty_rounded,
              rotulo: 'Meses Restantes',
              valor: '${it.mesesRestantes} meses',
            ),
            _buildPropriedadeItem(
              icone: Icons.lock_outline_rounded,
              rotulo: 'Reserva Mensal Necessária',
              valor: '${brl(it.reservaMensalNecessaria)}/mês',
              corValor: const Color(0xFFFBBF24),
            ),
            if (it.totalParcelas > 1) ...[
              _buildPropriedadeItem(
                icone: Icons.credit_card_outlined,
                rotulo: 'Parcelamento',
                valor: '${it.totalParcelas}x de ${brl(it.valorDaParcela)}',
              ),
            ],
            if (it.janelaOportunidade != null && it.janelaOportunidade!.isNotEmpty)
              _buildPropriedadeItem(
                icone: Icons.hourglass_top_rounded,
                rotulo: 'Janela de Oportunidade',
                valor: it.janelaOportunidade!,
              ),
            if (it.objetivo != null && it.objetivo!.isNotEmpty)
              _buildPropriedadeItem(
                icone: Icons.track_changes_outlined,
                rotulo: 'Objetivo Conectado',
                valor: it.objetivo!,
              ),
            if (it.opcoes != null && it.opcoes!.isNotEmpty)
              _buildPropriedadeItem(
                icone: Icons.lightbulb_outline_rounded,
                rotulo: 'Opções Consideradas',
                valor: it.opcoes!,
              ),
            if (it.observacoes != null && it.observacoes!.isNotEmpty)
              _buildPropriedadeItem(
                icone: Icons.edit_note_rounded,
                rotulo: 'Observações',
                valor: it.observacoes!,
              ),
            if (it.url != null && it.url!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.link_rounded, size: 14, color: Color(0xFF9CA3AF)),
                    const SizedBox(width: 8),
                    Text('URL da Loja: ', style: alnText(12, color: const Color(0xFF9CA3AF))),
                    InkWell(
                      onTap: () => _abrirUrl(it.url!),
                      child: Text(
                        'Abrir Link ↗',
                        style: alnText(12, color: const Color(0xFF60A5FA), weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
          ],

          const SizedBox(height: 10),
          // Barra Inferior de Ações (Aporte Rápido, Editar, Expandir/Recolher, Excluir)
          Row(
            children: [
              // Botão Aporte Rápido
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  foregroundColor: const Color(0xFF34D399),
                ),
                onPressed: () => _dialogAporteRapido(it),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 15),
                label: const Text('Aporte (+R\$)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 4),
              // Botão Editar
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  foregroundColor: const Color(0xFFE4E4E7),
                ),
                onPressed: () => PlannerPlanejamentoDialog.show(context, item: it),
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('Editar', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ),
              const Spacer(),
              // Botão Excluir
              IconButton(
                onPressed: () => _excluirItem(it),
                icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Color(0xFF71717A)),
                tooltip: 'Excluir planejamento',
              ),
              // Toggle Expandir / Recolher
              InkWell(
                onTap: () {
                  setState(() {
                    if (expandido) {
                      _itensExpandidos.remove(it.id);
                    } else {
                      _itensExpandidos.add(it.id);
                    }
                  });
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Text(
                        expandido ? 'Menos' : 'Ver 21 propriedades',
                        style: alnText(11, color: const Color(0xFF9CA3AF), weight: FontWeight.w600),
                      ),
                      Icon(
                        expandido ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: const Color(0xFF9CA3AF),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPropriedadeItem({
    required IconData icone,
    required String rotulo,
    required String valor,
    Color? corValor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Row(
              children: [
                Icon(icone, size: 13, color: const Color(0xFF71717A)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    rotulo,
                    style: alnText(11, color: const Color(0xFF9CA3AF), weight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              valor,
              style: alnText(12, color: corValor ?? Colors.white, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
