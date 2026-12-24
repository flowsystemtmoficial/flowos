import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/alinhamento_repository.dart';
import '../data/triforce.dart';
import '../data/visao.dart' show toApiDate;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'forcas_widgets.dart' show ContribuicoesSecao;
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Pertencimento: parceiros de compromisso que recebem o resumo da sua semana.
class TriboScreen extends ConsumerWidget {
  const TriboScreen({super.key});

  Future<void> _editar(BuildContext context, WidgetRef ref, Parceiro? p) async {
    final nome = TextEditingController(text: p?.nome);
    final email = TextEditingController(text: p?.email);
    final papel = TextEditingController(text: p?.papel);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text(p == null ? '🤝 Novo parceiro' : '🤝 Editar parceiro', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nome,
                autofocus: p == null,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Nome'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'E-mail (para enviar o resumo)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: papel,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Papel', hint: 'Mentor, sócio, amigo de jornada…'),
              ),
            ],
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
    );
    if (r == null) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    try {
      if (r == 'excluir') {
        await repo.removeParceiro(p!.id);
      } else {
        await repo.salvarParceiro({
          'id': ?p?.id,
          'nome': nome.text.trim(),
          'email': email.text.trim(),
          'papel': papel.text.trim(),
        });
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(parceirosProvider);
    ref.invalidate(triforceProvider);
  }

  /// Gera o resumo da semana e abre o e-mail (ou copia, sem e-mail cadastrado).
  Future<void> _enviar(BuildContext context, WidgetRef ref, Parceiro p) async {
    final repo = ref.read(alinhamentoRepositoryProvider);
    try {
      final resumo = await repo.resumoParceiro();
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text('Resumo para ${p.nome}', style: alnText(16, weight: FontWeight.w800)),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: SelectableText(resumo.texto, style: alnText(13).copyWith(height: 1.45)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: resumo.texto));
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Copiar'),
            ),
            if ((p.email ?? '').isNotEmpty)
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                onPressed: () async {
                  final uri = Uri(
                    scheme: 'mailto',
                    path: p.email,
                    query: 'subject=${Uri.encodeComponent(resumo.assunto)}&body=${Uri.encodeComponent(resumo.texto)}',
                  );
                  await launchUrl(uri);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: const Text('Abrir e-mail'),
              ),
          ],
        ),
      );
      if (ok == true) {
        await repo.marcarEnvioParceiro(p.id);
        ref.invalidate(parceirosProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Resumo pronto para enviar. 🤝')));
        }
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Tribo', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () => _editar(context, ref, null),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Parceiro'),
      ),
      body: ref
          .watch(parceirosProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(parceirosProvider)),
            data: (lista) => ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AlnCitacao(
                        'Pertencimento é uma das 3 forças internas da motivação. Quem caminha com você? '
                        'Um parceiro de compromisso recebe o resumo da sua semana — vitórias, batalhas e onde você travou.',
                      ),
                      const SizedBox(height: 16),
                      if (lista.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            'Nenhum parceiro ainda. Adicione alguém que te cobra com carinho.',
                            textAlign: TextAlign.center,
                            style: alnText(14, color: kAlnTextSec),
                          ),
                        ),
                      for (final p in lista)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: kAlnSurface,
                            borderRadius: BorderRadius.circular(14),
                            child: ListTile(
                              onTap: () => _editar(context, ref, p),
                              leading: CircleAvatar(
                                backgroundColor: kAlnPrimary.withValues(alpha: 0.3),
                                child: Text(
                                  p.nome.isEmpty ? '?' : p.nome[0].toUpperCase(),
                                  style: alnText(15, weight: FontWeight.w800),
                                ),
                              ),
                              title: Text(p.nome, style: alnText(14.5, weight: FontWeight.w700)),
                              subtitle: Text(
                                [
                                  if ((p.papel ?? '').isNotEmpty) p.papel!,
                                  if ((p.email ?? '').isNotEmpty) p.email!,
                                  p.ultimoEnvio == null
                                      ? 'nunca recebeu resumo'
                                      : 'último resumo ${dataLonga(p.ultimoEnvio!)}',
                                ].join(' · '),
                                style: alnText(12, color: kAlnTextSec),
                              ),
                              trailing: IconButton(
                                tooltip: 'Enviar resumo da semana',
                                icon: const Icon(Icons.send_rounded, color: kAlnPrimary),
                                onPressed: () => _enviar(context, ref, p),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 28),
                      const ContribuicoesSecao(),
                    ],
                  ),
                ),
              ],
            ),
          ),
    );
  }
}

/// Lista do Não: o que foi conscientemente deixado de lado (por agora). Cortar também é alinhar.
class ListaNaoScreen extends ConsumerWidget {
  const ListaNaoScreen({super.key});

  Future<void> _editar(BuildContext context, WidgetRef ref, ItemNao? i) async {
    final texto = TextEditingController(text: i?.texto);
    final motivo = TextEditingController(text: i?.motivo);
    var revisitar = i?.revisitarEm;
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text('🚫 Lista do Não', style: alnText(17, weight: FontWeight.w800)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: texto,
                  autofocus: i == null,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(
                    label: 'O que você decidiu NÃO fazer agora',
                    hint: 'Ex: abrir um segundo negócio',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: motivo,
                  minLines: 2,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: 'Por quê?', hint: 'O que isso protege no seu foco?'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () async {
                    final now = DateTime.now();
                    final x = await showDatePicker(
                      context: ctx,
                      initialDate: revisitar ?? DateTime(now.year, now.month + 3, now.day),
                      firstDate: now,
                      lastDate: DateTime(now.year + 10),
                      locale: const Locale('pt', 'BR'),
                    );
                    if (x != null) setState(() => revisitar = x);
                  },
                  child: Text(revisitar == null ? 'Revisitar em… (opcional)' : 'Revisitar em ${dataLonga(revisitar!)}'),
                ),
              ],
            ),
          ),
          actions: [
            if (i != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'excluir'),
                child: const Text('Remover', style: TextStyle(color: Color(0xFFF87171))),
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
        await repo.removeNao(i!.id);
      } else {
        await repo.salvarNao({
          'id': ?i?.id,
          'texto': texto.text.trim(),
          'motivo': motivo.text.trim(),
          'revisitarEm': revisitar == null ? null : toApiDate(revisitar!),
        });
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(listaNaoProvider);
    ref.invalidate(triforceProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoje = DateTime.now();
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Lista do Não', style: alnText(18, weight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAlnPrimary,
        foregroundColor: Colors.white,
        onPressed: () => _editar(context, ref, null),
        icon: const Icon(Icons.block_rounded),
        label: const Text('Dizer não'),
      ),
      body: ref
          .watch(listaNaoProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(listaNaoProvider)),
            data: (lista) => ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AlnCitacao(
                        'Dizer não ao bom é o que abre espaço para o essencial. '
                        'Tudo aqui foi escolhido conscientemente — não é abandono, é foco.',
                      ),
                      const SizedBox(height: 16),
                      if (lista.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            'O que você decidiu não perseguir agora?',
                            textAlign: TextAlign.center,
                            style: alnText(14, color: kAlnTextSec),
                          ),
                        ),
                      for (final i in lista)
                        AlnLinha(
                          lead: const Text('🚫', style: TextStyle(fontSize: 15)),
                          texto: i.texto,
                          subtitulo: [
                            if ((i.motivo ?? '').isNotEmpty) i.motivo!,
                            if (i.revisitarEm != null)
                              i.revisitarEm!.isAfter(hoje)
                                  ? 'revisitar em ${dataLonga(i.revisitarEm!)}'
                                  : '⏰ hora de revisitar (${dataLonga(i.revisitarEm!)})',
                          ].join(' · '),
                          onTap: () => _editar(context, ref, i),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
    );
  }
}
