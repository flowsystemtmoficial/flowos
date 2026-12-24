import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/cerebro_repository.dart';
import '../data/comunidade.dart';
import '../data/curso.dart';
import 'cerebro_theme.dart';
import 'cursos_screen.dart' show ProgressoCurso, corStatusCurso, invalidarCursos;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _verde = Color(0xFF10B981);
const _azul = Color(0xFF60A5FA);
const _ouro = Color(0xFFFBBF24);
const _txt = TextStyle(color: Colors.white, fontSize: 14);

String _brl(double v) {
  final p = v.toStringAsFixed(2).split('.');
  final inteiro = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return 'R\$ $inteiro,${p[1]}';
}

InputDecoration _dec(String label, {String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  labelStyle: const TextStyle(color: kCerTextSec),
  hintStyle: TextStyle(color: kCerTextSec.withValues(alpha: 0.6), fontSize: 13),
  filled: true,
  fillColor: kCerSurface,
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kCerBorder)),
  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kCerBorder)),
  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kCerPrimary)),
);

void invalidarComunidades(WidgetRef ref) {
  ref.invalidate(comunidadesProvider);
  ref.invalidate(comunidadeProvider);
  invalidarCursos(ref);
  ref.invalidate(emailsCerProvider);
}

Color _corStatus(String s) => switch (s) {
  'ativa' => _verde,
  'pausada' => _ouro,
  _ => kCerTextSec,
};

// ── Lista ────────────────────────────────────────────────────────────────────

class ComunidadesScreen extends ConsumerStatefulWidget {
  const ComunidadesScreen({super.key});

  @override
  ConsumerState<ComunidadesScreen> createState() => _ComunidadesScreenState();
}

class _ComunidadesScreenState extends ConsumerState<ComunidadesScreen> {
  final _busca = TextEditingController();

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Widget _kpi(String label, String valor, String sub, Color cor, IconData icon) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: kCerSurface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: cor.withValues(alpha: 0.35)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: cor),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: const TextStyle(color: kCerTextSec, fontSize: 11.5), overflow: TextOverflow.ellipsis)),
          ],
        ),
        const SizedBox(height: 6),
        Text(valor, style: TextStyle(color: cor, fontSize: 19, fontWeight: FontWeight.w900)),
        Text(sub, style: TextStyle(color: kCerTextSec.withValues(alpha: 0.75), fontSize: 10.5)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(comunidadesProvider);
    return Scaffold(
      backgroundColor: kCerBg,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCerPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nova comunidade'),
        onPressed: () async {
          await context.push('/cerebro/comunidades/novo/editar');
          invalidarComunidades(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(comunidadesProvider)),
        data: (d) {
          final q = _busca.text.trim().toLowerCase();
          final lista = d.comunidades
              .where((c) => q.isEmpty || '${c.nome} ${c.plataforma ?? ''} ${c.descricao ?? ''}'.toLowerCase().contains(q))
              .toList();
          return RefreshIndicator(
            color: kCerPrimary,
            onRefresh: () async => invalidarComunidades(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 96),
              children: [
                Row(
                  children: [
                    Expanded(child: _kpi('Comunidades', '${d.total}', '${d.ativas} ativa(s)', kCerPrimary, Icons.groups_rounded)),
                    const SizedBox(width: 10),
                    Expanded(child: _kpi('Cursos', '${d.cursos}', 'Dentro das comunidades', _azul, Icons.school_rounded)),
                    const SizedBox(width: 10),
                    Expanded(child: _kpi('Investido', _brl(d.investido), 'Em comunidades', const Color(0xFFEC4899), Icons.payments_outlined)),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _busca,
                  onChanged: (_) => setState(() {}),
                  style: _txt,
                  decoration: _dec('Buscar comunidade, plataforma...').copyWith(prefixIcon: const Icon(Icons.search_rounded, color: kCerPrimary)),
                ),
                const SizedBox(height: 16),
                if (lista.isEmpty)
                  const CerCard(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(Icons.groups_rounded, size: 42, color: kCerPrimary),
                          SizedBox(height: 10),
                          Text('Nenhuma comunidade ainda', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                          SizedBox(height: 6),
                          Text(
                            'Crie uma comunidade e adicione os cursos que ela oferece.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: kCerTextSec, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth >= 980 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
                      const gap = 12.0;
                      final w = (c.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [for (final cm in lista) SizedBox(width: w, child: _card(context, cm))],
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, Comunidade c) => CerCard(
    onTap: () async {
      await context.push('/cerebro/comunidades/${c.id}');
      invalidarComunidades(ref);
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: _corStatus(c.status).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
              child: Text(
                statusComunidades[c.status] ?? c.status,
                style: TextStyle(color: _corStatus(c.status), fontSize: 10.5, fontWeight: FontWeight.w800),
              ),
            ),
            const Spacer(),
            if (c.valor != null) Text(_brl(c.valor!), style: const TextStyle(color: _verde, fontSize: 11.5, fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 10),
        Text(c.nome, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis),
        if (c.plataforma != null) Text(c.plataforma!, style: const TextStyle(color: kCerTextSec, fontSize: 12)),
        const SizedBox(height: 12),
        ProgressoBar(progresso: c.progressoMedio ?? 0, height: 6),
        const SizedBox(height: 4),
        Text(
          '${c.cursosConcluidos}/${c.totalCursos} curso(s) concluído(s)',
          style: const TextStyle(color: kCerTextSec, fontSize: 12),
        ),
        if (c.emailConta != null) ...[
          const SizedBox(height: 8),
          TagWrap(tags: [c.emailConta!.endereco], color: _azul, icon: Icons.alternate_email_rounded),
        ],
      ],
    ),
  );
}

// ── Detalhe ──────────────────────────────────────────────────────────────────

class ComunidadeDetailScreen extends ConsumerWidget {
  final String id;
  const ComunidadeDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(comunidadeProvider(id));
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Comunidade', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_rounded, color: Colors.white),
            onPressed: () async {
              await context.push('/cerebro/comunidades/$id/editar');
              invalidarComunidades(ref);
            },
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: kCerSurfaceAlt,
                  title: const Text('Excluir comunidade?', style: TextStyle(color: Colors.white)),
                  content: const Text('Os cursos dela não são apagados: ficam como cursos avulsos.', style: TextStyle(color: kCerTextSec)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171)))),
                  ],
                ),
              );
              if (ok != true) return;
              await ref.read(cerebroRepositoryProvider).excluirComunidade(id);
              invalidarComunidades(ref);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kCerPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Novo curso'),
        onPressed: () async {
          await context.push('/cerebro/cursos/novo?comunidade=$id');
          invalidarComunidades(ref);
        },
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(comunidadeProvider(id))),
        data: (d) {
          final c = d.comunidade;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Text(c.nome, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              if (c.plataforma != null) Text(c.plataforma!, style: const TextStyle(color: kCerTextSec, fontSize: 13.5)),
              if ((c.descricao ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(c.descricao!, style: const TextStyle(color: Colors.white70, height: 1.4)),
              ],
              const SizedBox(height: 14),
              CerCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(statusComunidades[c.status] ?? c.status, style: TextStyle(color: _corStatus(c.status), fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Text('${c.progressoMedio ?? 0}%', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ProgressoBar(progresso: c.progressoMedio ?? 0, height: 10),
                    const SizedBox(height: 4),
                    Text('${c.cursosConcluidos} de ${c.totalCursos} curso(s) concluído(s)', style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                  ],
                ),
              ),
              if (c.valor != null) ...[
                const SizedBox(height: 10),
                Text('💰 ${_brl(c.valor!)}', style: const TextStyle(color: Colors.white)),
              ],
              if (c.emailConta != null) ...[
                const SizedBox(height: 12),
                CerCard(
                  child: Row(
                    children: [
                      const Icon(Icons.alternate_email_rounded, color: _azul, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('E-mail de acesso (cursos herdam)', style: TextStyle(color: kCerTextSec, fontSize: 11.5)),
                            SelectableText(c.emailConta!.endereco, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copiar e-mail',
                        icon: const Icon(Icons.copy_rounded, size: 18, color: _azul),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: c.emailConta!.endereco));
                          if (context.mounted) showCerSnack(context, 'E-mail copiado');
                        },
                      ),
                      if ((c.emailConta!.senha ?? '').isNotEmpty)
                        IconButton(
                          tooltip: 'Copiar senha',
                          icon: const Icon(Icons.key_rounded, size: 18, color: _ouro),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: c.emailConta!.senha!));
                            if (context.mounted) showCerSnack(context, 'Senha copiada!');
                          },
                        ),
                    ],
                  ),
                ),
              ],
              if (c.link != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Abrir a comunidade'),
                    onPressed: () => launchUrl(Uri.parse(c.link!), mode: LaunchMode.externalApplication),
                  ),
                ),
              const SizedBox(height: 18),
              SecaoTitulo('Cursos (${d.cursos.length})', icon: Icons.school_rounded),
              if (d.cursos.isEmpty)
                const Text('Nenhum curso nesta comunidade. Toque em "Novo curso".', style: TextStyle(color: kCerTextSec, fontSize: 13)),
              for (final curso in d.cursos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CerCard(
                    onTap: () async {
                      await context.push('/cerebro/cursos/${curso.id}');
                      invalidarComunidades(ref);
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(curso.titulo, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                            ),
                            Text(
                              '${curso.status.emoji} ${curso.status.label}',
                              style: TextStyle(color: corStatusCurso(curso.status), fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ProgressoCurso(c: curso),
                        if (curso.emailConta != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${curso.emailHerdado ? 'E-mail da comunidade' : 'E-mail'}: ${curso.emailConta!.endereco}',
                            style: const TextStyle(color: _azul, fontSize: 11.5),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ── Formulário ───────────────────────────────────────────────────────────────

class ComunidadeFormScreen extends ConsumerWidget {
  final String id; // 'novo' cria uma comunidade.
  const ComunidadeFormScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == 'novo') {
      final emails = ref.watch(comunidadesProvider);
      return emails.when(
        loading: () => const Scaffold(backgroundColor: kCerBg, body: Center(child: CircularProgressIndicator(color: kCerPrimary))),
        error: (e, _) => Scaffold(backgroundColor: kCerBg, body: FlowErrorView(error: e, onRetry: () => ref.invalidate(comunidadesProvider))),
        data: (d) => _ComunidadeForm(comunidade: null, emails: d.emails),
      );
    }
    final async = ref.watch(comunidadeProvider(id));
    return async.when(
      loading: () => const Scaffold(backgroundColor: kCerBg, body: Center(child: CircularProgressIndicator(color: kCerPrimary))),
      error: (e, _) => Scaffold(backgroundColor: kCerBg, body: FlowErrorView(error: e, onRetry: () => ref.invalidate(comunidadeProvider(id)))),
      data: (d) => _ComunidadeForm(comunidade: d.comunidade, emails: d.emails),
    );
  }
}

class _ComunidadeForm extends ConsumerStatefulWidget {
  final Comunidade? comunidade;
  final List<EmailRef> emails;
  const _ComunidadeForm({required this.comunidade, required this.emails});

  @override
  ConsumerState<_ComunidadeForm> createState() => _ComunidadeFormState();
}

class _ComunidadeFormState extends ConsumerState<_ComunidadeForm> {
  Comunidade? get c => widget.comunidade;
  late final _nome = TextEditingController(text: c?.nome);
  late final _plataforma = TextEditingController(text: c?.plataforma);
  late final _link = TextEditingController(text: c?.link);
  late final _descricao = TextEditingController(text: c?.descricao);
  late final _valor = TextEditingController(text: c?.valor == null ? '' : c!.valor!.toStringAsFixed(2).replaceAll('.', ','));
  late final _notas = TextEditingController(text: c?.notas);
  late String _status = c?.status ?? 'ativa';
  late String? _emailId = c?.emailId;
  bool _salvando = false;

  @override
  void dispose() {
    for (final x in [_nome, _plataforma, _link, _descricao, _valor, _notas]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_nome.text.trim().isEmpty) {
      showCerSnack(context, 'Dê um nome à comunidade.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).salvarComunidade({
        'id': ?c?.id,
        'nome': _nome.text.trim(),
        'plataforma': _plataforma.text.trim(),
        'link': _link.text.trim(),
        'descricao': _descricao.text.trim(),
        'status': _status,
        'valor': _valor.text.trim().replaceAll('.', '').replaceAll(',', '.'),
        'emailId': _emailId,
        'notas': _notas.text.trim(),
      });
      invalidarComunidades(ref);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        showCerSnack(context, erroAmigavel(e), erro: true);
      }
    }
  }

  Widget _secao(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(t.toUpperCase(), style: const TextStyle(color: kCerPrimary, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: kCerBg,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(c == null ? 'Nova comunidade' : 'Editar comunidade', style: const TextStyle(color: Colors.white)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          TextField(controller: _nome, style: _txt, decoration: _dec('Nome', hint: 'Ex: Comunidade Pro')),
          const SizedBox(height: 10),
          TextField(controller: _plataforma, style: _txt, decoration: _dec('Plataforma', hint: 'Skool, Discord, Hotmart…')),
          const SizedBox(height: 10),
          TextField(controller: _link, keyboardType: TextInputType.url, style: _txt, decoration: _dec('Link (opcional)', hint: 'https://…')),
          const SizedBox(height: 10),
          TextField(controller: _descricao, minLines: 2, maxLines: 5, style: _txt, decoration: _dec('Descrição')),
          _secao('Status'),
          Wrap(
            spacing: 6,
            children: [
              for (final e in statusComunidades.entries)
                ChoiceChip(selected: _status == e.key, onSelected: (_) => setState(() => _status = e.key), label: Text(e.value), showCheckmark: false),
            ],
          ),
          _secao('Valor'),
          TextField(
            controller: _valor,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: _txt,
            decoration: _dec('Valor pago (R\$)'),
          ),
          _secao('E-mail de acesso (os cursos herdam)'),
          if (widget.emails.isEmpty)
            const Text('Nenhum e-mail cadastrado ainda em Segundo Cérebro → E-mails.', style: TextStyle(color: kCerTextSec, fontSize: 12.5))
          else
            DropdownButtonFormField<String?>(
              initialValue: widget.emails.any((e) => e.id == _emailId) ? _emailId : null,
              dropdownColor: kCerSurface,
              style: _txt,
              decoration: _dec('E-mail'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Nenhum e-mail vinculado')),
                for (final e in widget.emails)
                  DropdownMenuItem<String?>(
                    value: e.id,
                    child: Text(e.nomeRotulo?.isNotEmpty == true ? '${e.endereco} (${e.nomeRotulo})' : e.endereco, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _emailId = v),
            ),
          _secao('Notas'),
          TextField(controller: _notas, minLines: 3, maxLines: 10, style: _txt, decoration: _dec('Anotações')),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, minimumSize: const Size.fromHeight(50)),
            onPressed: _salvando ? null : _salvar,
            child: Text(_salvando ? 'Salvando…' : 'Salvar comunidade'),
          ),
        ],
      ),
    );
  }
}
