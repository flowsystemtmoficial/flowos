import 'package:flutter/material.dart';
import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'business_cards.dart';
import 'business_forms.dart';
import 'business_widgets.dart';

class BizToolCatalog extends StatefulWidget {
  final BusinessData data;
  const BizToolCatalog({super.key, required this.data});

  @override
  State<BizToolCatalog> createState() => _BizToolCatalogState();
}

class _BizToolCatalogState extends State<BizToolCatalog> {
  String _filtro = 'todos'; // 'todos' | 'servidores' | 'ferramentas'

  @override
  Widget build(BuildContext context) {
    final serverTools = widget.data.tools.where((t) => t.category == 'servidor').toList();
    final softwareTools = widget.data.tools.where((t) => t.category != 'servidor').toList();

    final serversCost = serverTools.fold(0.0, (sum, t) => sum + t.costMonthly);
    final softwareCost = softwareTools.fold(0.0, (sum, t) => sum + t.costMonthly);
    final totalCost = serversCost + softwareCost;

    final exibidos = switch (_filtro) {
      'servidores' => serverTools,
      'ferramentas' => softwareTools,
      _ => widget.data.tools,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Barra de Ações Rápidas
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF00E5FF),
                foregroundColor: const Color(0xFF03222B),
              ),
              onPressed: () => showDialog(
                context: context,
                builder: (_) => const BizToolDialog(category: 'servidor'),
              ),
              icon: const Icon(Icons.dns_rounded, size: 18),
              label: const Text('Adicionar servidor / VPS', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
                foregroundColor: Colors.white,
              ),
              onPressed: () => showDialog(
                context: context,
                builder: (_) => const BizToolDialog(category: 'ferramenta'),
              ),
              icon: const Icon(Icons.handyman_rounded, size: 18),
              label: const Text('Adicionar ferramenta'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF00E5FF),
                side: const BorderSide(color: Color(0x5500E5FF)),
              ),
              onPressed: () => _abrirEscolhaAssistente(context),
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: const Text('Cadastrar com TRI'),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // KPIs Financeiros de Servidores vs Ferramentas
        LayoutBuilder(
          builder: (context, c) {
            final colunas = c.maxWidth >= 760 ? 3 : 1;
            final largura = (c.maxWidth - (colunas - 1) * 12) / colunas;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: largura,
                  child: _KpiCustoCard(
                    titulo: 'Servidores & VPS',
                    custo: serversCost,
                    quantidade: serverTools.length,
                    singular: 'servidor',
                    plural: 'servidores',
                    icone: Icons.dns_rounded,
                    cor: const Color(0xFF00E5FF),
                    onAdicionar: () => showDialog(
                      context: context,
                      builder: (_) => const BizToolDialog(category: 'servidor'),
                    ),
                  ),
                ),
                SizedBox(
                  width: largura,
                  child: _KpiCustoCard(
                    titulo: 'Ferramentas & Software',
                    custo: softwareCost,
                    quantidade: softwareTools.length,
                    singular: 'ferramenta',
                    plural: 'ferramentas',
                    icone: Icons.handyman_rounded,
                    cor: const Color(0xFF34D399),
                    onAdicionar: () => showDialog(
                      context: context,
                      builder: (_) => const BizToolDialog(category: 'ferramenta'),
                    ),
                  ),
                ),
                SizedBox(
                  width: largura,
                  child: _KpiCustoCard(
                    titulo: 'Custo Total de Recursos',
                    custo: totalCost,
                    quantidade: widget.data.tools.length,
                    singular: 'recurso',
                    plural: 'recursos',
                    icone: Icons.account_balance_wallet_rounded,
                    cor: const Color(0xFFFBBF24),
                    subtitulo: 'Soma de servidores + ferramentas',
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),

        // Filtro por Categoria de Recursos
        Row(
          children: [
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  selected: _filtro == 'todos',
                  showCheckmark: false,
                  avatar: const Icon(Icons.grid_view_rounded, size: 15),
                  label: Text('Todos (${widget.data.tools.length})'),
                  onSelected: (_) => setState(() => _filtro = 'todos'),
                ),
                ChoiceChip(
                  selected: _filtro == 'servidores',
                  showCheckmark: false,
                  avatar: const Icon(Icons.dns_rounded, size: 15),
                  label: Text('Servidores & VPS (${serverTools.length})'),
                  onSelected: (_) => setState(() => _filtro = 'servidores'),
                ),
                ChoiceChip(
                  selected: _filtro == 'ferramentas',
                  showCheckmark: false,
                  avatar: const Icon(Icons.handyman_rounded, size: 15),
                  label: Text('Ferramentas & APIs (${softwareTools.length})'),
                  onSelected: (_) => setState(() => _filtro = 'ferramentas'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Empty States
        if (exibidos.isEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white10),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _filtro == 'servidores'
                        ? Icons.dns_outlined
                        : (_filtro == 'ferramentas' ? Icons.handyman_outlined : Icons.inventory_2_outlined),
                    size: 40,
                    color: kAlnTextSec,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _filtro == 'servidores'
                        ? 'Nenhum servidor ou VPS cadastrado.'
                        : (_filtro == 'ferramentas'
                            ? 'Nenhuma ferramenta de IA ou software cadastrada.'
                            : 'Nenhum recurso cadastrado ainda.'),
                    textAlign: TextAlign.center,
                    style: alnText(15, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _filtro == 'servidores'
                        ? 'Cadastre suas VPS (Hostinger, Hetzner, AWS, etc.) para controlar custos de infraestrutura.'
                        : 'Adicione suas ferramentas e modelos para calcular custos das stacks.',
                    textAlign: TextAlign.center,
                    style: alnText(13, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _filtro == 'servidores' ? const Color(0xFF00E5FF) : const Color(0xFF8B5CF6),
                      foregroundColor: _filtro == 'servidores' ? const Color(0xFF03222B) : Colors.white,
                    ),
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) => BizToolDialog(category: _filtro == 'servidores' ? 'servidor' : 'ferramenta'),
                    ),
                    icon: Icon(_filtro == 'servidores' ? Icons.dns_rounded : Icons.add_rounded, size: 16),
                    label: Text(_filtro == 'servidores' ? 'Cadastrar servidor agora' : 'Cadastrar ferramenta agora'),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 900 ? 2 : 1;
              final width = (constraints.maxWidth - (columns - 1) * 14) / columns;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final tool in exibidos)
                    SizedBox(width: width, child: BizToolCard(key: ValueKey(tool.id), tool: tool)),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  void _abrirEscolhaAssistente(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Assistente TRI · Cadastrar Recurso', style: alnText(16, weight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Escolha o que deseja cadastrar com a ajuda passo a passo do assistente:', style: alnText(12.5, color: kAlnTextSec)),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                tileColor: kAlnSurface,
                leading: const Icon(Icons.dns_rounded, color: Color(0xFF00E5FF)),
                title: Text('Servidor / VPS de Hospedagem', style: alnText(14, weight: FontWeight.w700)),
                subtitle: Text('Cadastre VPS, instâncias cloud ou servidores dedicados com preço mensal.', style: alnText(11.5, color: kAlnTextSec)),
                onTap: () {
                  Navigator.pop(ctx);
                  abrirAssistente(context, fluxo: 'business_server');
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                tileColor: kAlnSurface,
                leading: const Icon(Icons.handyman_rounded, color: Color(0xFF34D399)),
                title: Text('Ferramenta de IA / Software', style: alnText(14, weight: FontWeight.w700)),
                subtitle: Text('Cadastre Claude, OpenAI, Evolution API ou ferramentas de IA.', style: alnText(11.5, color: kAlnTextSec)),
                onTap: () {
                  Navigator.pop(ctx);
                  abrirAssistente(context, fluxo: 'business_tool');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiCustoCard extends StatelessWidget {
  final String titulo;
  final double custo;
  final int quantidade;
  final String singular, plural;
  final IconData icone;
  final Color cor;
  final String? subtitulo;
  final VoidCallback? onAdicionar;

  const _KpiCustoCard({
    required this.titulo,
    required this.custo,
    required this.quantidade,
    required this.singular,
    required this.plural,
    required this.icone,
    required this.cor,
    this.subtitulo,
    this.onAdicionar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icone, color: cor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(12.5, weight: FontWeight.w700)),
              ),
              if (onAdicionar != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  color: cor,
                  tooltip: 'Adicionar $singular',
                  onPressed: onAdicionar,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            brl(custo),
            style: alnText(18, weight: FontWeight.w900, color: cor),
          ),
          const SizedBox(height: 4),
          Text(
            subtitulo ?? '$quantidade ${quantidade == 1 ? singular : plural} cadastrado${quantidade == 1 ? '' : 's'}',
            style: alnText(11.5, color: kAlnTextSec),
          ),
        ],
      ),
    );
  }
}
