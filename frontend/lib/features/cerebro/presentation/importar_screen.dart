import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/cerebro_repository.dart';
import 'cer_widgets.dart';
import 'cerebro_theme.dart';
import 'pclr_screen.dart';

// Captura 📥 do fluxograma PCLR: traz destaques e notas de fora para dentro do Segundo Cérebro.

const _fontes = [
  (
    'kindle',
    '📱 Kindle',
    'Conecte o Kindle no computador e escolha o arquivo documents/My Clippings.txt. Destaques viram frases ligadas ao'
        ' livro (o livro é criado se não existir); notas vão para o inbox.',
  ),
  (
    'readwise',
    '📚 Readwise',
    'Em readwise.io/export, exporte em CSV. Destaques viram frases, tags viram tópicos do livro e notas vão para o inbox.',
  ),
  (
    'notion',
    '🗂 Notion',
    'Exporte a página em Markdown (.md) para virar Sementes do Conhecimento (# H1 · ## H2 · ### H3), ou uma base em CSV'
        ' para virar notas no inbox.',
  ),
];

class ImportarScreen extends ConsumerStatefulWidget {
  const ImportarScreen({super.key});

  @override
  ConsumerState<ImportarScreen> createState() => _ImportarScreenState();
}

class _ImportarScreenState extends ConsumerState<ImportarScreen> {
  String? _importando;
  final List<String> _historico = [];

  Future<void> _importar(String fonte) async {
    final arq = await FilePicker.pickFile(type: FileType.any);
    if (arq == null) return;
    final nome = arq.name;
    final ext = nome.contains('.') ? nome.split('.').last.toLowerCase() : '';
    if (fonte == 'kindle' && ext != 'txt' || fonte == 'readwise' && ext != 'csv') {
      if (mounted) {
        showCerSnack(
          context,
          fonte == 'kindle' ? 'Escolha o My Clippings.txt.' : 'Escolha o arquivo .csv.',
          erro: true,
        );
      }
      return;
    }
    if (fonte == 'notion' && ext != 'md' && ext != 'csv') {
      if (mounted) showCerSnack(context, 'Escolha um .md ou .csv exportado do Notion.', erro: true);
      return;
    }
    setState(() => _importando = fonte);
    try {
      final bytes = await arq.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) throw Exception('Arquivo grande demais (máx. 5 MB).');
      final conteudo = utf8.decode(bytes, allowMalformed: true);
      final r = await ref
          .read(cerebroRepositoryProvider)
          .importar(fonte, conteudo, nome: nome, formato: fonte == 'notion' ? (ext == 'csv' ? 'csv' : 'md') : null);
      final partes = <String>[
        if ((r['frases'] as num? ?? 0) > 0) '${r['frases']} frase(s)',
        if ((r['notas'] as num? ?? 0) > 0) '${r['notas']} nota(s) no inbox',
        if ((r['sementes'] as num? ?? 0) > 0) '${r['sementes']} semente(s)',
        if ((r['livrosCriados'] as num? ?? 0) > 0) '${r['livrosCriados']} livro(s) novo(s)',
      ];
      final msg = partes.isEmpty ? 'Nada novo para importar (duplicados são ignorados).' : partes.join(' · ');
      invalidarPclr(ref);
      ref.invalidate(bibliotecaProvider);
      ref.invalidate(frasesProvider);
      ref.invalidate(sementesProvider);
      if (mounted) {
        setState(() => _historico.insert(0, '$nome → $msg'));
        showCerSnack(context, '✅ $msg');
      }
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    } finally {
      if (mounted) setState(() => _importando = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: kCerBg,
    appBar: AppBar(
      backgroundColor: kCerBg,
      surfaceTintColor: Colors.transparent,
      iconTheme: const IconThemeData(color: Colors.white),
      title: const Text('📥 Importar capturas', style: TextStyle(color: Colors.white)),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: [
        const Text(
          'Captura sem fricção: tudo entra como matéria-prima e depois é lapidado em tópicos e conceitos.',
          style: TextStyle(color: kCerTextSec, fontSize: 13),
        ),
        const SizedBox(height: 12),
        for (final (api, titulo, ajuda) in _fontes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(ajuda, style: const TextStyle(color: kCerTextSec, fontSize: 12.5)),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
                    onPressed: _importando != null ? null : () => _importar(api),
                    icon: _importando == api
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.upload_file_rounded),
                    label: Text(_importando == api ? 'Importando…' : 'Escolher arquivo'),
                  ),
                ],
              ),
            ),
          ),
        CerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                '✈️ Telegram',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
              ),
              SizedBox(height: 6),
              Text(
                'Em breve: mandar uma mensagem para o bot e ela cair direto no inbox. Até lá, use a captura rápida das notas.',
                style: TextStyle(color: kCerTextSec, fontSize: 12.5),
              ),
            ],
          ),
        ),
        if (_historico.isNotEmpty) ...[
          cerSecao('Nesta sessão'),
          for (final h in _historico)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('• $h', style: const TextStyle(color: Colors.white, fontSize: 12.5)),
            ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => context.push('/cerebro/pclr'), child: const Text('Ver o fluxo PCLR')),
        ],
      ],
    ),
  );
}
