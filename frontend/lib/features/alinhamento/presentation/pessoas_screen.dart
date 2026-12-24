import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import '../data/vida.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show invalidarVida;
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Tempo de Qualidade: as pessoas importantes, a frequência de contato desejada e os momentos juntos.
class PessoasScreen extends ConsumerWidget {
  const PessoasScreen({super.key});

  void _recarregar(WidgetRef ref) {
    ref.invalidate(pessoasProvider);
    invalidarVida(ref);
  }

  Future<void> _editar(BuildContext context, WidgetRef ref, Pessoa? p) async {
    final nome = TextEditingController(text: p?.nome);
    final relacao = TextEditingController(text: p?.relacao);
    final icone = TextEditingController(text: p?.icone);
    final freq = TextEditingController(text: p?.frequenciaDias?.toString() ?? '');
    final notas = TextEditingController(text: p?.notas);
    var trueFan = p?.trueFan ?? false;
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text(p == null ? '👥 Nova pessoa' : '👥 ${p.nome}', style: alnText(17, weight: FontWeight.w800)),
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
                          autofocus: p == null,
                          style: alnText(14),
                          decoration: alnInputDecoration(label: 'Nome'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: relacao,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Relação', hint: 'Esposa, filho, mãe, amigo, mentor…'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: freq,
                    keyboardType: TextInputType.number,
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: 'Tempo de qualidade a cada quantos dias?',
                      hint: 'Ex: 1 (todo dia), 7 (semanal), 30 (mensal)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notas,
                    minLines: 2,
                    maxLines: 5,
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: 'Notas',
                      hint: 'Do que gosta, datas importantes, combinados…',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: trueFan,
                    onChanged: (v) => setSt(() => trueFan = v),
                    title: Text('⭐ True Fan', style: alnText(14, weight: FontWeight.w700)),
                    subtitle: Text('Acredita em você desde o início', style: alnText(12, color: kAlnTextSec)),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (p != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'excluir'),
                child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: () => Navigator.pop(ctx, 'salvar'),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (r == null) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    try {
      if (r == 'excluir') {
        await repo.removePessoa(p!.id);
      } else {
        await repo.salvarPessoa({
          'id': ?p?.id,
          'nome': nome.text.trim(),
          'relacao': relacao.text.trim(),
          'icone': icone.text.trim(),
          'frequenciaDias': int.tryParse(freq.text.trim()),
          'notas': notas.text.trim(),
          'trueFan': trueFan,
        });
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    _recarregar(ref);
  }

  Future<void> _momento(BuildContext context, WidgetRef ref, Pessoa p) async {
    final descricao = TextEditingController();
    var minutos = 60;
    var tipo = TipoMomento.presencial;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text('⏰ Tempo com ${p.nome}', style: alnText(17, weight: FontWeight.w800)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in TipoMomento.values)
                      ChoiceChip(
                        selected: tipo == t,
                        onSelected: (_) => setState(() => tipo = t),
                        label: Text('${t.emoji} ${t.label}'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in [15, 30, 60, 120, 240])
                      ChoiceChip(
                        selected: minutos == m,
                        onSelected: (_) => setState(() => minutos = m),
                        label: Text(m < 60 ? '$m min' : '${m ~/ 60}h'),
                        showCheckmark: false,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descricao,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'O que fizeram?', hint: 'Jantar, passeio, conversa…'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(alinhamentoRepositoryProvider).registrarMomento({
        'pessoaId': p.id,
        'minutos': minutos,
        'tipo': tipo.api,
        'descricao': descricao.text.trim(),
      });
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    _recarregar(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Pessoas importantes', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () => _editar(context, ref, null),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Pessoa'),
      ),
      body: ref
          .watch(pessoasProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(pessoasProvider)),
            data: (d) {
              final ordenadas = [...d.pessoas]
                ..sort((a, b) {
                  int peso(Pessoa p) => p.emDia == false ? 0 : (p.emDia == null ? 2 : 1);
                  return peso(a).compareTo(peso(b));
                });
              return ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AlnCitacao(
                          'Tempo de qualidade é um pilar, não uma sobra. Quem importa merece um lugar na agenda.',
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${d.momentosSemana} momento(s) · ${d.minutosSemana} min de tempo de qualidade nos últimos 7 dias',
                          style: alnText(13, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: 14),
                        if (d.pessoas.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'Quem são as pessoas mais importantes da sua vida?',
                              textAlign: TextAlign.center,
                              style: alnText(14, color: kAlnTextSec),
                            ),
                          ),
                        for (final p in ordenadas)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _PessoaCard(
                              p: p,
                              onEditar: () => _editar(context, ref, p),
                              onMomento: () => _momento(context, ref, p),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}

class _PessoaCard extends StatelessWidget {
  final Pessoa p;
  final VoidCallback onEditar;
  final VoidCallback onMomento;
  const _PessoaCard({required this.p, required this.onEditar, required this.onMomento});

  @override
  Widget build(BuildContext context) {
    final atrasada = p.emDia == false;
    final cor = atrasada ? const Color(0xFFE8913A) : (p.emDia == true ? const Color(0xFF10B981) : kAlnTextSec);
    final status = p.frequenciaDias == null
        ? 'Sem frequência definida'
        : p.ultimoMomento == null
        ? '⚠️ Nenhum momento registrado ainda'
        : atrasada
        ? '⚠️ ${p.diasDesde} dias sem tempo juntos (meta: a cada ${p.frequenciaDias})'
        : '✅ Em dia · último há ${p.diasDesde} dia(s)';
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cor.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onEditar,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(p.icone ?? '👤', style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p.nome}${p.trueFan ? ' ⭐ True Fan' : ''}', style: alnText(15, weight: FontWeight.w800)),
                        if ((p.relacao ?? '').isNotEmpty) Text(p.relacao!, style: alnText(12, color: kAlnTextSec)),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: onMomento,
                    icon: const Icon(Icons.favorite_rounded, size: 16),
                    label: const Text('Momento'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                status,
                style: alnText(12.5, weight: FontWeight.w700, color: cor),
              ),
              Text(
                '${p.momentos30d} momento(s) · ${p.minutos30d} min nos últimos 30 dias',
                style: alnText(12, color: kAlnTextSec),
              ),
              for (final m in p.recentes.take(3))
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    '${m.tipo?.emoji ?? '💛'} ${m.dia == null ? '' : dataLonga(m.dia!)}'
                    '${m.minutos != null ? ' · ${m.minutos} min' : ''}'
                    '${(m.descricao ?? '').isNotEmpty ? ' · ${m.descricao}' : ''}',
                    style: alnText(12, color: kAlnTextSec),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
