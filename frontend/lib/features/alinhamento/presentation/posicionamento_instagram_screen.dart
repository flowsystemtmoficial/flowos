import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'instagram_prompt_card.dart';

/// Rota de Empresa → Posicionamento → Redes Sociais → Instagram.
const kPosicionamentoInstagramRota = '/alinhamento/operacao/empresa/posicionamento/redes-sociais/instagram';

const _rosa = Color(0xFFE1306C);

const _camposEstrategia = [
  ('objetivo', 'Objetivo do perfil', 'Ex.: gerar conversas no Direct com donos de restaurante'),
  ('publico', 'Público-alvo', 'Quem você quer atrair'),
  ('pilares', 'Pilares de conteúdo', 'Ex.: bastidores, provas, opinião'),
  ('frequencia', 'Frequência semanal', 'Ex.: 3 reels e 2 carrosséis'),
  ('tom', 'Tom de voz', 'Ex.: direto, sem jargão'),
  ('cta', 'Chamada para ação', 'O que a pessoa deve fazer'),
  ('bio', 'Bio atual', 'Preencha se a bio não aparecer automaticamente'),
];

const _metricas = {
  'views': 'Visualizações',
  'reach': 'Contas alcançadas',
  'accounts_engaged': 'Contas engajadas',
  'total_interactions': 'Interações',
  'profile_links_taps': 'Toques no link',
};

const _publicos = {'cidades': 'Cidades', 'idades': 'Idades', 'generos': 'Gênero'};

class PosicionamentoInstagramScreen extends ConsumerStatefulWidget {
  const PosicionamentoInstagramScreen({super.key});

  @override
  ConsumerState<PosicionamentoInstagramScreen> createState() => _PosicionamentoInstagramScreenState();
}

class _PosicionamentoInstagramScreenState extends ConsumerState<PosicionamentoInstagramScreen> {
  final _campos = {for (final c in _camposEstrategia) c.$1: TextEditingController()};
  Map<String, dynamic>? _dados;
  String? _erro;
  bool _sincronizando = false;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    for (final c in _campos.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final res = await ref.read(convexClientProvider).query('alinhamento:getInstagramProfile', {});
      if (!mounted) return;
      final dados = Map<String, dynamic>.from(res as Map);
      final estrategia = dados['strategy'] as Map? ?? {};
      for (final campo in _campos.entries) {
        campo.value.text = estrategia[campo.key]?.toString() ?? '';
      }
      setState(() => _dados = dados);
      // Retrato com mais de 6 h é atualizado ao abrir a tela.
      final quando = _data(dados['syncedAt']);
      if (dados['connected'] == true && (quando == null || DateTime.now().difference(quando).inHours >= 6)) {
        await _sincronizar();
      }
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  Future<void> _sincronizar() async {
    setState(() => _sincronizando = true);
    try {
      final res = await ref.read(convexClientProvider).action('alinhamento:syncInstagramProfile', {});
      // Mantém o que está digitado na estratégia: só os dados do Instagram mudam.
      if (mounted) setState(() => _dados = Map<String, dynamic>.from(res as Map));
    } catch (e) {
      _aviso('Não foi possível atualizar: $e');
    } finally {
      if (mounted) setState(() => _sincronizando = false);
    }
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      await ref.read(convexClientProvider).mutation('alinhamento:saveInstagramStrategy', {
        for (final campo in _campos.entries) campo.key: campo.value.text.trim(),
      });
      _aviso('Estratégia salva.');
    } catch (e) {
      _aviso('Não foi possível salvar: $e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  void _aviso(String texto) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  static DateTime? _data(Object? valor) {
    if (valor is num) return DateTime.fromMillisecondsSinceEpoch(valor.toInt());
    // A API do Instagram manda o fuso como +0000, que o DateTime aceita sem os dois-pontos.
    return DateTime.tryParse(valor?.toString() ?? '')?.toLocal();
  }

  static String _quando(Object? valor) {
    final d = _data(valor);
    if (d == null) return '';
    String dois(int n) => n.toString().padLeft(2, '0');
    return '${dois(d.day)}/${dois(d.month)} às ${dois(d.hour)}:${dois(d.minute)}';
  }

  Widget _card(String? titulo, List<Widget> filhos) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFF141720),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _rosa.withValues(alpha: 0.25)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (titulo != null) ...[
          Text(titulo, style: alnText(16, weight: FontWeight.w800)),
          const SizedBox(height: 12),
        ],
        ...filhos,
      ],
    ),
  );

  Widget _numero(String rotulo, Object? valor) => SizedBox(
    width: 150,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${valor ?? '—'}', style: alnText(22, weight: FontWeight.w800)),
        Text(rotulo, style: alnText(12, color: kAlnTextSec)),
      ],
    ),
  );

  Widget _imagem(String? url, double lado) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      width: lado,
      height: lado,
      child: url == null
          ? const ColoredBox(color: Colors.white10, child: Icon(Icons.image_outlined, color: Colors.white38))
          : Image.network(
              url,
              fit: BoxFit.cover,
              webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
              errorBuilder: (_, _, _) => const ColoredBox(color: Colors.white10),
            ),
    ),
  );

  List<Widget> _perfil(Map<String, dynamic> dados) {
    final conectado = dados['connected'] == true;
    final perfil = dados['profile'] as Map?;
    return [
      _card(null, [
        if (perfil != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _imagem(perfil['picture'] as String?, 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('@${perfil['username'] ?? ''}', style: alnText(17, weight: FontWeight.w800)),
                    if (perfil['name'] != null) Text('${perfil['name']}', style: alnText(13, color: kAlnTextSec)),
                    if (perfil['biography'] != null) ...[
                      const SizedBox(height: 6),
                      Text('${perfil['biography']}', style: alnText(13)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        if (perfil != null) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              _numero('Seguidores', perfil['followers']),
              _numero('Seguindo', perfil['follows']),
              _numero('Publicações', perfil['posts']),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (!conectado)
          Text(
            dados['lastError']?.toString() ?? 'Instagram desconectado.',
            style: alnText(13, color: Colors.amber),
          )
        else if (perfil == null)
          Text(_sincronizando ? 'Buscando dados do Instagram…' : 'Nenhum dado puxado ainda.', style: alnText(13)),
        if (dados['syncedAt'] != null) Text('Atualizado em ${_quando(dados['syncedAt'])}', style: alnText(12, color: kAlnTextSec)),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: conectado
              ? FilledButton.icon(
                  onPressed: _sincronizando ? null : _sincronizar,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(_sincronizando ? 'Atualizando…' : 'Atualizar'),
                )
              : FilledButton.icon(
                  onPressed: () => context.go('/alinhamento/operacao/conexao'),
                  icon: const Icon(Icons.link_rounded, size: 16),
                  label: const Text('Ir para Canais & Conexões'),
                ),
        ),
      ]),
    ];
  }

  List<Widget> _insights(Map<String, dynamic> dados) {
    final insights = dados['insights'] as Map?;
    if (insights == null) return const [];
    final totais = insights['totals'] as Map? ?? {};
    final publico = insights['audience'] as Map? ?? {};
    final semPermissao = insights['missingPermission'] == true;
    if (totais.isEmpty && publico.isEmpty && !semPermissao) return const [];
    return [
      _card('Métricas dos últimos ${insights['days'] ?? 28} dias', [
        if (semPermissao)
          Text(
            'A Meta não liberou as métricas. Adicione a permissão de insights ao app na Meta e reconecte o Instagram.',
            style: alnText(13, color: Colors.amber),
          ),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            for (final m in _metricas.entries)
              if (totais[m.key] != null) _numero(m.value, totais[m.key]),
          ],
        ),
        for (final grupo in _publicos.entries)
          if (publico[grupo.key] is List) ...[
            const SizedBox(height: 14),
            Text(grupo.value, style: alnText(13, weight: FontWeight.w800)),
            for (final item in publico[grupo.key] as List)
              Text('${(item as Map)['label']}: ${item['value']}', style: alnText(13, color: kAlnTextSec)),
          ],
      ]),
    ];
  }

  List<Widget> _posts(Map<String, dynamic> dados) {
    final posts = dados['media'] as List? ?? const [];
    if (posts.isEmpty) return const [];
    return [
      _card('Publicações recentes', [
        for (final post in posts.take(12).map((p) => Map<String, dynamic>.from(p as Map)))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _imagem(post['thumbnail'] as String?, 48),
            title: Text(
              (post['caption'] as String? ?? '').isEmpty ? 'Sem legenda' : post['caption'] as String,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: alnText(13),
            ),
            subtitle: Text(
              '${post['type'] ?? ''} · ${_quando(post['timestamp'])} · ♥ ${post['likes'] ?? '—'} · 💬 ${post['comments'] ?? '—'}',
              style: alnText(12, color: kAlnTextSec),
            ),
            onTap: post['permalink'] == null
                ? null
                : () => launchUrl(Uri.parse(post['permalink'] as String), mode: LaunchMode.externalApplication),
          ),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final dados = _dados;
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      backgroundColor: kAlnBackground,
      body: dados == null
          ? Center(
              child: _erro == null
                  ? const CircularProgressIndicator(color: _rosa)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Não foi possível carregar o Instagram.'),
                        const SizedBox(height: 8),
                        TextButton(onPressed: _carregar, child: const Text('Tentar novamente')),
                      ],
                    ),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 20),
              children: [
                AlnCentro(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ..._perfil(dados),
                      ..._insights(dados),
                      ..._posts(dados),
                      _card('Estratégia', [
                        for (final campo in _camposEstrategia)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: TextField(
                              controller: _campos[campo.$1],
                              minLines: 1,
                              maxLines: 4,
                              maxLength: 1000,
                              decoration: InputDecoration(labelText: campo.$2, hintText: campo.$3, counterText: ''),
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton(
                            onPressed: _salvando ? null : _salvar,
                            child: Text(_salvando ? 'Salvando…' : 'Salvar estratégia'),
                          ),
                        ),
                      ]),
                      const InstagramPromptCard(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
