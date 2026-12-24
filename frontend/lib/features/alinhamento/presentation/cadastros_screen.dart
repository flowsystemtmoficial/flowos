import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/alinhamento_repository.dart';
import '../data/tarefa_vital.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Canais (com métricas & KPIs agregados), clientes, temas de conteúdo e consultorias.
class CadastrosScreen extends ConsumerStatefulWidget {
  const CadastrosScreen({super.key});

  @override
  ConsumerState<CadastrosScreen> createState() => _CadastrosScreenState();
}

class _CadastrosScreenState extends ConsumerState<CadastrosScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: TipoCadastro.values.length, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _recarregar() {
    ref.invalidate(cadastrosProvider);
    ref.invalidate(tarefasVitaisProvider);
  }

  Future<void> _editar(TipoCadastro tipo, Cadastro? c) async {
    final r = await editarCadastro(context, tipo, c);
    if (r == null || !mounted) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    try {
      if (c == null) {
        await repo.createCadastro(tipo, r);
      } else if (r.isEmpty) {
        await repo.removeCadastro(c.id);
      } else {
        await repo.updateCadastro(c.id, r);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    _recarregar();
  }

  @override
  Widget build(BuildContext context) {
    final dados = ref.watch(cadastrosProvider);
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Canais, clientes e temas', style: alnText(17, weight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: Colors.white,
          unselectedLabelColor: kAlnTextSec,
          indicatorColor: kAlnPrimary,
          tabs: [for (final t in TipoCadastro.values) Tab(text: '${t.emoji} ${t.label}')],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () => _editar(TipoCadastro.values[_tabs.index], null),
        child: const Icon(Icons.add_rounded),
      ),
      body: dados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(cadastrosProvider)),
        data: (lista) => TabBarView(
          controller: _tabs,
          children: [
            for (final tipo in TipoCadastro.values)
              Builder(
                builder: (context) {
                  final itens = lista.where((c) => c.tipo == tipo).toList();
                  return ListView(
                    padding: const EdgeInsets.only(top: 12, bottom: 96),
                    children: [
                      AlnCentro(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (itens.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 40),
                                child: Text(
                                  'Nenhum ${tipo.singular.toLowerCase()} cadastrado. Toque em + para criar.',
                                  textAlign: TextAlign.center,
                                  style: alnText(14, color: kAlnTextSec),
                                ),
                              ),
                            for (final c in itens)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _CadastroCard(c: c, onTap: () => _editar(tipo, c)),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _CadastroCard extends StatelessWidget {
  final Cadastro c;
  final VoidCallback onTap;
  const _CadastroCard({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = c.stats;
    final defs = c.tipo == TipoCadastro.canal ? kpisPara(c.plataforma, null) : const <KpiDef>[];
    return Opacity(
      opacity: c.ativo ? 1 : 0.55,
      child: Material(
        color: kAlnSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: kAlnBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(c.emoji, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(c.nome, style: alnText(15.5, weight: FontWeight.w800)),
                    ),
                    if (c.plataforma != null) AlnPill(label: c.plataforma!.label, color: kAlnTextSec),
                    if (c.link != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
                        onPressed: () => launchUrl(Uri.parse(c.link!), mode: LaunchMode.externalApplication),
                      ),
                  ],
                ),
                if ((c.descricao ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(c.descricao!, style: alnText(12.5, color: kAlnTextSec)),
                ],
                if (s != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    [
                      '✅ ${s.feitas}/${s.tarefas} tarefas',
                      if (s.abertas > 0) '${s.abertas} abertas',
                      if (s.minutos > 0) '⏱️ ${fmtDuracao(s.minutos)}',
                      if (s.conteudos > 0) '🎬 ${s.conteudos} conteúdos',
                      if (s.publicados > 0) '🚀 ${s.publicados} publicados',
                    ].join(' · '),
                    style: alnText(12, color: kAlnTextSec),
                  ),
                  if (defs.isNotEmpty && s.kpis.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'MÉTRICAS & KPIs ${c.plataforma?.label.toUpperCase() ?? ''} · ${s.comKpis} conteúdo(s)',
                      style: alnText(10.5, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.1),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        for (final k in defs)
                          if (s.kpis[k.chave] != null)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  fmtKpi(s.kpis[k.chave]!, pct: k.pct),
                                  style: alnText(14.5, weight: FontWeight.w800),
                                ),
                                Text(k.label, style: alnText(10.5, color: kAlnTextSec)),
                              ],
                            ),
                      ],
                    ),
                    if (s.performance != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Performance: ${s.performance!.nivel} · ${fmtKpi(s.performance!.engajamento, pct: true)} de engajamento',
                        style: alnText(12.5, weight: FontWeight.w700, color: kAlnGold),
                      ),
                    ],
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cria/edita um cadastro. Retorna os campos, {} para excluir, ou null se cancelar.
Future<Map<String, dynamic>?> editarCadastro(BuildContext context, TipoCadastro tipo, Cadastro? c) {
  final nome = TextEditingController(text: c?.nome);
  final icone = TextEditingController(text: c?.icone);
  final descricao = TextEditingController(text: c?.descricao);
  final link = TextEditingController(text: c?.link);
  var plataforma = c?.plataforma ?? Plataforma.youtube;
  var ativo = c?.ativo ?? true;
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text(
          '${tipo.emoji} ${c == null ? 'Novo' : 'Editar'} ${tipo.singular.toLowerCase()}',
          style: alnText(17, weight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 70,
                      child: TextField(
                        controller: icone,
                        textAlign: TextAlign.center,
                        style: alnText(18),
                        decoration: alnInputDecoration(label: 'Ícone'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: nome,
                        autofocus: c == null,
                        style: alnText(14),
                        decoration: alnInputDecoration(label: 'Nome'),
                      ),
                    ),
                  ],
                ),
                if (tipo == TipoCadastro.canal) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in Plataforma.values)
                        ChoiceChip(
                          selected: plataforma == p,
                          onSelected: (_) => setState(() => plataforma = p),
                          label: Text('${p.emoji} ${p.label}'),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: descricao,
                  minLines: 2,
                  maxLines: 5,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Descrição'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: link,
                  keyboardType: TextInputType.url,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Link', hint: 'https://…'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: ativo,
                  onChanged: (v) => setState(() => ativo = v),
                  title: Text('Ativo', style: alnText(14)),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (c != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, <String, dynamic>{}),
              child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () {
              if (nome.text.trim().isEmpty) return;
              var l = link.text.trim();
              if (l.isNotEmpty && !RegExp(r'^https?://', caseSensitive: false).hasMatch(l)) l = 'https://$l';
              Navigator.pop(ctx, <String, dynamic>{
                'nome': nome.text.trim(),
                'icone': icone.text.trim(),
                'descricao': descricao.text.trim(),
                'link': l,
                'ativo': ativo,
                if (tipo == TipoCadastro.canal) 'plataforma': plataforma.api,
              });
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
}
