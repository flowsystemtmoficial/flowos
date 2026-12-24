import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kIptvCiano = Color(0xFF38BDF8);
const _kIptvRoxo = Color(0xFF8B5CF6);
const _kIptvMenta = Color(0xFF10B981);
const _kIptvOuro = Color(0xFFF5C542);
const _kIptvAlerta = Color(0xFFF97316);

const _kAppsIptv = [
  'IPTV Smarters',
  'XCIPTV',
  'IBO Player',
  'DuplexPlay',
  'SmartOne',
  'ConectaPlay',
  'TiviMate',
  'Outro',
];

/// Central de Gestão da Revenda IPTV dentro de Negócio.
class BusinessIptvScreen extends ConsumerStatefulWidget {
  final String secao; // 'clientes' | 'paineis'
  const BusinessIptvScreen({super.key, this.secao = 'clientes'});

  @override
  ConsumerState<BusinessIptvScreen> createState() => _BusinessIptvScreenState();
}

class _BusinessIptvScreenState extends ConsumerState<BusinessIptvScreen> {
  final _buscaCtrl = TextEditingController();
  String _filtroCliente = 'todos'; // todos | ativos | vencendo | vencidos | testes | cancelados

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(iptvDashboardProvider);
    ref.invalidate(lembretesProvider);
  }

  String _formatDateBr(String iso) {
    final parts = iso.split('-');
    if (parts.length != 3) return iso;
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }

  Future<void> _copiarCobranca(IptvCliente c) async {
    final venc = _formatDateBr(c.dataVencimento);
    final msg = c.diasParaVencer < 0
        ? 'Olá ${c.nome}! Tudo bem? Passando para avisar que seu acesso *${c.planoNome}* (${c.telas} tela${c.telas > 1 ? 's' : ''}) venceu em $venc. Valor para renovação: *${brl(c.valorMensal)}*. Quer que eu já envie o Pix para reativar?'
        : 'Olá ${c.nome}! Tudo bem? Seu acesso *${c.planoNome}* (${c.telas} tela${c.telas > 1 ? 's' : ''}) vence em *$venc*. Valor da renovação: *${brl(c.valorMensal)}*. Deseja renovar agora para continuar sem interrupções?';
    await Clipboard.setData(ClipboardData(text: msg));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Mensagem de cobrança copiada para o WhatsApp!'), duration: Duration(seconds: 2)),
    );
  }

  Future<void> _copiarTabelaPrecos(List<IptvPlano> planos) async {
    final ativos = planos.where((p) => p.ativo).toList();
    if (ativos.isEmpty) return;
    final buf = StringBuffer('📺 *TABELA DE PLANOS IPTV*\n\n');
    for (final p in ativos) {
      buf.writeln('• *${p.nome}* (${p.telas} tela${p.telas > 1 ? 's' : ''} · ${p.duracaoMeses} ${p.duracaoMeses == 1 ? 'mês' : 'meses'}) — *${brl(p.preco)}*');
    }
    buf.writeln('\n✅ Teste grátis disponível! Me chame para ativar.');
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tabela de preços copiada para enviar no WhatsApp!'), duration: Duration(seconds: 2)),
    );
  }

  Future<void> _renovarCliente(IptvCliente c, int meses) async {
    await ref.read(alinhamentoRepositoryProvider).renovarIptvCliente(c.id, meses: meses, descontarCreditos: true);
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${c.nome} renovado por +$meses ${meses == 1 ? 'mês' : 'meses'}!')),
    );
  }

  Future<void> _confirmarExclusao(String titulo, String msg, Future<void> Function() onDelete) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(titulo, style: alnText(16, weight: FontWeight.w800)),
        content: Text(msg, style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await onDelete();
    _refresh();
  }

  void _abrirDialogCliente(IptvDashboardPayload d, {IptvCliente? cliente}) {
    final apps = <String>{
      ..._kAppsIptv.where((a) => a != 'Outro'),
      for (final c in d.clientes)
        if (c.appDispositivo.trim().isNotEmpty) c.appDispositivo.trim(),
    }.toList();
    showDialog<void>(
      context: context,
      builder: (_) => _DialogIptvCliente(
        cliente: cliente,
        paineis: d.paineis,
        planos: d.planos,
        appsDisponiveis: apps,
        onSaved: _refresh,
      ),
    );
  }

  void _abrirDialogPainel({IptvPainel? painel}) {
    showDialog<void>(
      context: context,
      builder: (_) => _DialogIptvPainel(painel: painel, onSaved: _refresh),
    );
  }

  void _abrirDialogPlano({IptvPlano? plano}) {
    showDialog<void>(
      context: context,
      builder: (_) => _DialogIptvPlano(plano: plano, onSaved: _refresh),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncDados = ref.watch(iptvDashboardProvider);

    return AlnScaffold(
      navIndex: AlnBottomNav.iptv,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kIptvCiano.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kIptvCiano.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.live_tv_rounded, color: _kIptvCiano, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.secao == 'paineis' ? 'IPTV · Painéis & Planos' : 'IPTV · Clientes & Renovações',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (widget.secao == 'paineis')
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: _kIptvCiano, side: BorderSide(color: _kIptvCiano.withValues(alpha: 0.45))),
                    onPressed: () => _abrirDialogPlano(),
                    icon: const Icon(Icons.sell_rounded, size: 16),
                    label: const Text('Novo Plano', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _kIptvCiano, foregroundColor: const Color(0xFF041421)),
                    onPressed: () => _abrirDialogPainel(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Novo Painel', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: _kIptvCiano,
        onRefresh: () async => _refresh(),
        child: asyncDados.when(
          loading: () => const Center(child: CircularProgressIndicator(color: _kIptvCiano)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(iptvDashboardProvider)),
          data: (d) => widget.secao == 'paineis' ? _buildPaineisEPlanosTab(d) : _buildClientesTab(d),
        ),
      ),
    );
  }

  Widget _buildKpis(IptvDashboardPayload d) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard('MRR (Receita/mês)', brl(d.mrr), '${d.ativos} clientes ativos', _kIptvMenta, Icons.payments_rounded),
        _kpiCard('Lucro Líquido Est.', brl(d.lucroEstimado), 'Custo créditos: ${brl(d.custoEstimado)}', _kIptvCiano, Icons.trending_up_rounded),
        _kpiCard('Vencendo (7 dias)', '${d.vencendo7d}', 'Prioridade de renovação', _kIptvOuro, Icons.schedule_rounded),
        _kpiCard('Vencidos', '${d.vencidos}', 'Cobrar reativação agora', Colors.redAccent, Icons.warning_amber_rounded),
        _kpiCard('Testes Ativos', '${d.testes}', 'Leads em avaliação', _kIptvRoxo, Icons.science_rounded),
        _kpiCard('Estoque Créditos', '${d.totalCreditos}', '${d.paineis.length} painel(is)', _kIptvAlerta, Icons.confirmation_number_outlined),
      ],
    );
  }

  Widget _kpiCard(String label, String valor, String sub, Color cor, IconData icon) {
    return Container(
      width: 215,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 16),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: alnText(11.5, color: kAlnTextSec), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 6),
          Text(valor, style: alnText(19, weight: FontWeight.w900, color: cor)),
          const SizedBox(height: 2),
          Text(sub, style: alnText(10.5, color: kAlnTextSec.withValues(alpha: 0.8))),
        ],
      ),
    );
  }

  Widget _buildClientesTab(IptvDashboardPayload d) {
    final q = _buscaCtrl.text.trim().toLowerCase();
    final filtrados = d.clientes.where((c) {
      final matchFilter = switch (_filtroCliente) {
        'ativos' => c.status == 'ativo' && c.diasParaVencer >= 0,
        'vencendo' => c.status == 'ativo' && c.diasParaVencer >= 0 && c.diasParaVencer <= 7,
        'vencidos' => c.status == 'ativo' && c.diasParaVencer < 0,
        'testes' => c.status == 'teste',
        'cancelados' => c.status == 'cancelado',
        _ => true,
      };
      if (!matchFilter) return false;
      if (q.isNotEmpty) {
        return c.nome.toLowerCase().contains(q) ||
            (c.whatsapp?.toLowerCase().contains(q) ?? false) ||
            (c.usuarioPainel?.toLowerCase().contains(q) ?? false) ||
            c.appDispositivo.toLowerCase().contains(q) ||
            (c.painelNome?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
      children: [
        _buildKpis(d),
        const SizedBox(height: 16),
        TextField(
          controller: _buscaCtrl,
          onChanged: (_) => setState(() {}),
          style: alnText(13),
          decoration: InputDecoration(
            hintText: 'Buscar por cliente, WhatsApp, login, app ou servidor...',
            hintStyle: alnText(13, color: kAlnTextSec),
            prefixIcon: const Icon(Icons.search_rounded, color: kAlnTextSec),
            filled: true,
            fillColor: kAlnSurface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAlnBorder)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAlnBorder)),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (id, label) in [
              ('todos', 'Todos (${d.clientes.length})'),
              ('ativos', 'Em dia (${d.clientes.where((c) => c.status == 'ativo' && c.diasParaVencer >= 0).length})'),
              ('vencendo', '⏰ Vencendo 7d (${d.vencendo7d})'),
              ('vencidos', '⚠️ Vencidos (${d.vencidos})'),
              ('testes', '🧪 Testes (${d.testes})'),
              ('cancelados', 'Cancelados'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _filtroCliente == id,
                selectedColor: _kIptvCiano.withValues(alpha: 0.25),
                onSelected: (_) => setState(() => _filtroCliente = id),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (filtrados.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kAlnBorder),
            ),
            child: Column(
              children: [
                const Icon(Icons.live_tv_rounded, size: 40, color: _kIptvCiano),
                const SizedBox(height: 12),
                Text('Nenhum cliente IPTV neste filtro', style: alnText(15, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  'Use o chatbot Tri (no canto inferior direito) para cadastrar novos clientes IPTV.',
                  textAlign: TextAlign.center,
                  style: alnText(12, color: kAlnTextSec),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final c in filtrados) _buildClienteCard(d, c),
            ],
          ),
      ],
    );
  }

  Widget _buildClienteCard(IptvDashboardPayload d, IptvCliente c) {
    final isVencido = c.status == 'ativo' && c.diasParaVencer < 0;
    final isVencendo = c.status == 'ativo' && c.diasParaVencer >= 0 && c.diasParaVencer <= 7;
    final statusColor = c.status == 'teste'
        ? _kIptvRoxo
        : (c.status == 'cancelado'
            ? Colors.grey
            : (isVencido ? Colors.redAccent : (isVencendo ? _kIptvOuro : _kIptvMenta)));
    final statusText = c.status == 'teste'
        ? 'Teste'
        : (c.status == 'cancelado'
            ? 'Cancelado'
            : (isVencido
                ? 'Vencido há ${c.diasParaVencer.abs()}d'
                : (c.diasParaVencer == 0 ? 'Vence hoje!' : 'Vence em ${c.diasParaVencer}d')));

    return Container(
      width: 370,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: statusColor.withValues(alpha: 0.18),
                child: Text(
                  c.nome.isEmpty ? 'I' : c.nome[0].toUpperCase(),
                  style: alnText(14, weight: FontWeight.w900, color: statusColor),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nome, style: alnText(15, weight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                    Text(
                      '${c.planoNome} · ${c.telas} tela${c.telas > 1 ? 's' : ''} · ${c.appDispositivo}',
                      style: alnText(11, color: kAlnTextSec),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Text(statusText, style: alnText(10.5, weight: FontWeight.w800, color: statusColor)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Valor', style: alnText(10.5, color: kAlnTextSec)),
                    Text(brl(c.valorMensal), style: alnText(15, weight: FontWeight.w900, color: _kIptvMenta)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Vencimento', style: alnText(10.5, color: kAlnTextSec)),
                    Text(_formatDateBr(c.dataVencimento), style: alnText(13.5, weight: FontWeight.w800)),
                  ],
                ),
              ),
              if (c.painelNome != null)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Servidor', style: alnText(10.5, color: kAlnTextSec)),
                      Text(c.painelNome!, style: alnText(12.5, weight: FontWeight.w700, color: _kIptvCiano), overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
            ],
          ),
          if ((c.usuarioPainel ?? '').isNotEmpty || (c.senhaPainel ?? '').isNotEmpty || (c.whatsapp ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if ((c.usuarioPainel ?? '').isNotEmpty) _tag('Login: ${c.usuarioPainel}', _kIptvRoxo),
                if ((c.senhaPainel ?? '').isNotEmpty) _tag('Senha: ${c.senhaPainel}', _kIptvOuro),
                if ((c.whatsapp ?? '').isNotEmpty) _tag('WhatsApp: ${c.whatsapp}', _kIptvCiano),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: _kIptvMenta.withValues(alpha: 0.16),
                  foregroundColor: _kIptvMenta,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _renovarCliente(c, 1),
                icon: const Icon(Icons.autorenew_rounded, size: 15),
                label: const Text('+1 mês', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _kIptvCiano,
                  side: BorderSide(color: _kIptvCiano.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _copiarCobranca(c),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                label: const Text('Cobrar', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                tooltip: 'Editar',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 17, color: kAlnTextSec),
                onPressed: () => _abrirDialogCliente(d, cliente: c),
              ),
              IconButton(
                tooltip: 'Excluir',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                onPressed: () => _confirmarExclusao(
                  'Excluir cliente',
                  'Remover "${c.nome}" da sua lista IPTV?',
                  () => ref.read(alinhamentoRepositoryProvider).deleteIptvCliente(c.id),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaineisEPlanosTab(IptvDashboardPayload d) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
      children: [
        Text('Painéis & Créditos', style: alnText(16, weight: FontWeight.w800)),
        const SizedBox(height: 12),
        if (d.paineis.isEmpty)
          _emptyBox(
            icon: Icons.dns_rounded,
            titulo: 'Nenhum painel/servidor cadastrado',
            sub: 'Adicione seus painéis (Sigma, P2P, UniTV, etc.) para controlar créditos e custos por venda.',
            btnLabel: 'Adicionar Painel',
            onPressed: () => _abrirDialogPainel(),
          )
        else
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final p in d.paineis)
                Container(
                  width: 340,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: p.creditosDisponiveis <= 5 ? _kIptvAlerta.withValues(alpha: 0.6) : _kIptvCiano.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.dns_rounded, color: _kIptvCiano, size: 20),
                          const SizedBox(width: 8),
                          Expanded(child: Text(p.nome, style: alnText(15, weight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
                          IconButton(
                            tooltip: 'Editar',
                            icon: const Icon(Icons.edit_outlined, size: 17, color: kAlnTextSec),
                            onPressed: () => _abrirDialogPainel(painel: p),
                          ),
                          IconButton(
                            tooltip: 'Excluir',
                            icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                            onPressed: () => _confirmarExclusao(
                              'Excluir painel',
                              'Remover painel "${p.nome}"?',
                              () => ref.read(alinhamentoRepositoryProvider).deleteIptvPainel(p.id),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Créditos', style: alnText(10.5, color: kAlnTextSec)),
                                Text(
                                  '${p.creditosDisponiveis}',
                                  style: alnText(22, weight: FontWeight.w900, color: p.creditosDisponiveis <= 5 ? _kIptvAlerta : _kIptvMenta),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Custo / crédito', style: alnText(10.5, color: kAlnTextSec)),
                                Text(brl(p.custoCredito), style: alnText(15, weight: FontWeight.w800)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        children: [
                          ActionChip(
                            label: const Text('+10 créditos'),
                            onPressed: () async {
                              await ref.read(alinhamentoRepositoryProvider).ajustarCreditosIptvPainel(p.id, 10);
                              _refresh();
                            },
                          ),
                          ActionChip(
                            label: const Text('+5 créditos'),
                            onPressed: () async {
                              await ref.read(alinhamentoRepositoryProvider).ajustarCreditosIptvPainel(p.id, 5);
                              _refresh();
                            },
                          ),
                          ActionChip(
                            label: const Text('-1'),
                            onPressed: () async {
                              await ref.read(alinhamentoRepositoryProvider).ajustarCreditosIptvPainel(p.id, -1);
                              _refresh();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(child: Text('Planos & Preços', style: alnText(16, weight: FontWeight.w800))),
            if (d.planos.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => _copiarTabelaPrecos(d.planos),
                icon: const Icon(Icons.copy_rounded, size: 16, color: _kIptvCiano),
                label: const Text('Copiar Tabela de Preços (WhatsApp)'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (d.planos.isEmpty)
          _emptyBox(
            icon: Icons.sell_rounded,
            titulo: 'Nenhum plano cadastrado',
            sub: 'Crie seus planos (Mensal, Trimestral, Semestral, Anual) para copiar sua tabela de preços.',
            btnLabel: 'Criar Primeiro Plano',
            onPressed: () => _abrirDialogPlano(),
          )
        else
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final pl in d.planos)
                Container(
                  width: 300,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _kIptvRoxo.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(pl.nome, style: alnText(15, weight: FontWeight.w800))),
                          IconButton(
                            tooltip: 'Editar',
                            icon: const Icon(Icons.edit_outlined, size: 17, color: kAlnTextSec),
                            onPressed: () => _abrirDialogPlano(plano: pl),
                          ),
                          IconButton(
                            tooltip: 'Excluir',
                            icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                            onPressed: () => _confirmarExclusao(
                              'Excluir plano',
                              'Remover plano "${pl.nome}"?',
                              () => ref.read(alinhamentoRepositoryProvider).deleteIptvPlano(pl.id),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(brl(pl.preco), style: alnText(22, weight: FontWeight.w900, color: _kIptvMenta)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _tag('${pl.duracaoMeses} ${pl.duracaoMeses == 1 ? 'mês' : 'meses'}', _kIptvCiano),
                          _tag('${pl.telas} tela${pl.telas > 1 ? 's' : ''}', _kIptvRoxo),
                          _tag('${pl.custoCreditos} crédito(s)', _kIptvOuro),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _emptyBox({
    required IconData icon,
    required String titulo,
    required String sub,
    required String btnLabel,
    required VoidCallback onPressed,
  }) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: _kIptvCiano),
          const SizedBox(height: 12),
          Text(titulo, style: alnText(15, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(sub, textAlign: TextAlign.center, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _kIptvCiano, foregroundColor: const Color(0xFF041421)),
            onPressed: onPressed,
            icon: const Icon(Icons.add_rounded),
            label: Text(btnLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _tag(String text, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Text(text, style: alnText(10.5, weight: FontWeight.w700, color: cor)),
    );
  }
}

class _DialogIptvCliente extends ConsumerStatefulWidget {
  final IptvCliente? cliente;
  final List<IptvPainel> paineis;
  final List<IptvPlano> planos;
  final List<String> appsDisponiveis;
  final VoidCallback onSaved;

  const _DialogIptvCliente({
    this.cliente,
    required this.paineis,
    required this.planos,
    required this.appsDisponiveis,
    required this.onSaved,
  });

  @override
  ConsumerState<_DialogIptvCliente> createState() => _DialogIptvClienteState();
}

class _DialogIptvClienteState extends ConsumerState<_DialogIptvCliente> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _whatsCtrl;
  late final TextEditingController _loginCtrl;
  late final TextEditingController _senhaCtrl;
  late final TextEditingController _appCtrl;
  late final TextEditingController _planoCtrl;
  late final TextEditingController _valorCtrl;
  late final TextEditingController _telasCtrl;
  late final TextEditingController _creditosCtrl;
  late final TextEditingController _vencCtrl;
  late final TextEditingController _obsCtrl;
  late String _status;
  String? _painelId;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final c = widget.cliente;
    final defaultVenc = DateTime.now().add(const Duration(days: 30)).toIso8601String().substring(0, 10);
    _nomeCtrl = TextEditingController(text: c?.nome ?? '');
    _whatsCtrl = TextEditingController(text: c?.whatsapp ?? '');
    _loginCtrl = TextEditingController(text: c?.usuarioPainel ?? '');
    _senhaCtrl = TextEditingController(text: c?.senhaPainel ?? '');
    _appCtrl = TextEditingController(text: c?.appDispositivo ?? _kAppsIptv.first);
    _planoCtrl = TextEditingController(text: c?.planoNome ?? 'Mensal');
    _valorCtrl = TextEditingController(text: c != null ? c.valorMensal.toStringAsFixed(2) : '35.00');
    _telasCtrl = TextEditingController(text: '${c?.telas ?? 1}');
    _creditosCtrl = TextEditingController(text: '${c?.custoCreditos ?? 1}');
    _vencCtrl = TextEditingController(text: c?.dataVencimento ?? defaultVenc);
    _obsCtrl = TextEditingController(text: c?.observacoes ?? '');
    _status = c?.status ?? 'ativo';
    _painelId = c?.painelId ?? (widget.paineis.isNotEmpty ? widget.paineis.first.id : null);
  }

  @override
  void dispose() {
    for (final c in [_nomeCtrl, _whatsCtrl, _loginCtrl, _senhaCtrl, _appCtrl, _planoCtrl, _valorCtrl, _telasCtrl, _creditosCtrl, _vencCtrl, _obsCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).saveIptvCliente({
        if (widget.cliente != null) 'id': widget.cliente!.id,
        'nome': _nomeCtrl.text.trim(),
        'whatsapp': _whatsCtrl.text.trim(),
        'usuarioPainel': _loginCtrl.text.trim(),
        'senhaPainel': _senhaCtrl.text.trim(),
        'appDispositivo': _appCtrl.text.trim().isEmpty ? _kAppsIptv.first : _appCtrl.text.trim(),
        'planoNome': _planoCtrl.text.trim(),
        'telas': int.tryParse(_telasCtrl.text.trim()) ?? 1,
        'valorMensal': double.tryParse(_valorCtrl.text.trim().replaceAll(',', '.')) ?? 0,
        'custoCreditos': int.tryParse(_creditosCtrl.text.trim()) ?? 1,
        'painelId': _painelId,
        'dataVencimento': _vencCtrl.text.trim(),
        'status': _status,
        'observacoes': _obsCtrl.text.trim(),
      });
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kAlnSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: _kIptvCiano, width: 1.2)),
      title: Text(widget.cliente == null ? 'Novo Cliente IPTV' : 'Editar Cliente IPTV', style: alnText(16, weight: FontWeight.w900)),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.planos.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final pl in widget.planos)
                          ActionChip(
                            label: Text('${pl.nome} (${brl(pl.preco)})'),
                            onPressed: () {
                              _planoCtrl.text = pl.nome;
                              _valorCtrl.text = pl.preco.toStringAsFixed(2);
                              _telasCtrl.text = '${pl.telas}';
                              _creditosCtrl.text = '${pl.custoCreditos}';
                            },
                          ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _nomeCtrl,
                        decoration: const InputDecoration(labelText: 'Nome do Cliente *'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(controller: _whatsCtrl, decoration: const InputDecoration(labelText: 'WhatsApp')),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextFormField(controller: _loginCtrl, decoration: const InputDecoration(labelText: 'Login'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextFormField(controller: _senhaCtrl, decoration: const InputDecoration(labelText: 'Senha'))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _appCtrl,
                        decoration: const InputDecoration(
                          labelText: 'App / Dispositivo',
                          hintText: 'Digite qualquer app ou escolha abaixo',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: const [
                          DropdownMenuItem(value: 'ativo', child: Text('Ativo')),
                          DropdownMenuItem(value: 'teste', child: Text('Teste')),
                          DropdownMenuItem(value: 'cancelado', child: Text('Cancelado')),
                        ],
                        onChanged: (v) => setState(() => _status = v ?? 'ativo'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final app in widget.appsDisponiveis)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(app, style: const TextStyle(fontSize: 11)),
                        onPressed: () => setState(() => _appCtrl.text = app),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextFormField(controller: _planoCtrl, decoration: const InputDecoration(labelText: 'Plano'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextFormField(controller: _valorCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Valor (R\$)'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextFormField(controller: _telasCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Telas'))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (widget.paineis.isNotEmpty) ...[
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          initialValue: _painelId,
                          decoration: const InputDecoration(labelText: 'Painel / Servidor'),
                          items: [
                            const DropdownMenuItem(value: null, child: Text('Sem painel')),
                            for (final p in widget.paineis) DropdownMenuItem(value: p.id, child: Text(p.nome)),
                          ],
                          onChanged: (v) => setState(() => _painelId = v),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: TextFormField(controller: _vencCtrl, decoration: const InputDecoration(labelText: 'Vencimento (YYYY-MM-DD)'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(controller: _obsCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'MAC, DNS ou Observações')),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kIptvCiano, foregroundColor: const Color(0xFF041421)),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando...' : 'Salvar', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _DialogIptvPainel extends ConsumerStatefulWidget {
  final IptvPainel? painel;
  final VoidCallback onSaved;

  const _DialogIptvPainel({this.painel, required this.onSaved});

  @override
  ConsumerState<_DialogIptvPainel> createState() => _DialogIptvPainelState();
}

class _DialogIptvPainelState extends ConsumerState<_DialogIptvPainel> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _userCtrl;
  late final TextEditingController _credCtrl;
  late final TextEditingController _custoCtrl;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final p = widget.painel;
    _nomeCtrl = TextEditingController(text: p?.nome ?? '');
    _urlCtrl = TextEditingController(text: p?.urlPainel ?? '');
    _userCtrl = TextEditingController(text: p?.usuarioRevenda ?? '');
    _credCtrl = TextEditingController(text: '${p?.creditosDisponiveis ?? 10}');
    _custoCtrl = TextEditingController(text: p != null ? p.custoCredito.toStringAsFixed(2) : '10.00');
  }

  @override
  void dispose() {
    for (final c in [_nomeCtrl, _urlCtrl, _userCtrl, _credCtrl, _custoCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).saveIptvPainel({
        if (widget.painel != null) 'id': widget.painel!.id,
        'nome': _nomeCtrl.text.trim(),
        'urlPainel': _urlCtrl.text.trim(),
        'usuarioRevenda': _userCtrl.text.trim(),
        'creditosDisponiveis': int.tryParse(_credCtrl.text.trim()) ?? 0,
        'custoCredito': double.tryParse(_custoCtrl.text.trim().replaceAll(',', '.')) ?? 0,
      });
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(widget.painel == null ? 'Novo Painel IPTV' : 'Editar Painel IPTV', style: alnText(16, weight: FontWeight.w900)),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome do Painel / Servidor *', hintText: 'Ex: Sigma, P2P, UniTV...'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(controller: _urlCtrl, decoration: const InputDecoration(labelText: 'URL do Painel (opcional)')),
              const SizedBox(height: 10),
              TextFormField(controller: _userCtrl, decoration: const InputDecoration(labelText: 'Usuário da Revenda')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextFormField(controller: _credCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Créditos'))),
                  const SizedBox(width: 10),
                  Expanded(child: TextFormField(controller: _custoCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Custo/crédito (R\$)'))),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kIptvCiano, foregroundColor: const Color(0xFF041421)),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando...' : 'Salvar', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _DialogIptvPlano extends ConsumerStatefulWidget {
  final IptvPlano? plano;
  final VoidCallback onSaved;

  const _DialogIptvPlano({this.plano, required this.onSaved});

  @override
  ConsumerState<_DialogIptvPlano> createState() => _DialogIptvPlanoState();
}

class _DialogIptvPlanoState extends ConsumerState<_DialogIptvPlano> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _mesesCtrl;
  late final TextEditingController _telasCtrl;
  late final TextEditingController _precoCtrl;
  late final TextEditingController _credCtrl;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final p = widget.plano;
    _nomeCtrl = TextEditingController(text: p?.nome ?? '');
    _mesesCtrl = TextEditingController(text: '${p?.duracaoMeses ?? 1}');
    _telasCtrl = TextEditingController(text: '${p?.telas ?? 1}');
    _precoCtrl = TextEditingController(text: p != null ? p.preco.toStringAsFixed(2) : '35.00');
    _credCtrl = TextEditingController(text: '${p?.custoCreditos ?? 1}');
  }

  @override
  void dispose() {
    for (final c in [_nomeCtrl, _mesesCtrl, _telasCtrl, _precoCtrl, _credCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).saveIptvPlano({
        if (widget.plano != null) 'id': widget.plano!.id,
        'nome': _nomeCtrl.text.trim(),
        'duracaoMeses': int.tryParse(_mesesCtrl.text.trim()) ?? 1,
        'telas': int.tryParse(_telasCtrl.text.trim()) ?? 1,
        'preco': double.tryParse(_precoCtrl.text.trim().replaceAll(',', '.')) ?? 0,
        'custoCreditos': int.tryParse(_credCtrl.text.trim()) ?? 1,
      });
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(widget.plano == null ? 'Novo Plano IPTV' : 'Editar Plano IPTV', style: alnText(16, weight: FontWeight.w900)),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome do Plano *', hintText: 'Ex: Mensal 1 Tela, Trimestral...'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextFormField(controller: _mesesCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Meses'))),
                  const SizedBox(width: 10),
                  Expanded(child: TextFormField(controller: _telasCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Telas'))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextFormField(controller: _precoCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Preço (R\$)'))),
                  const SizedBox(width: 10),
                  Expanded(child: TextFormField(controller: _credCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Custo Créditos'))),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kIptvCiano, foregroundColor: const Color(0xFF041421)),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando...' : 'Salvar', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}
