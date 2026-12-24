import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'instagram_hero.dart';
import 'instagram_overview_tab.dart';
import 'instagram_profile_form.dart';
import 'instagram_strategy_tab.dart';

/// Rota de Empresa → Posicionamento → Redes Sociais → Instagram.
const kPosicionamentoInstagramRota = '/alinhamento/operacao/empresa/posicionamento/redes-sociais/instagram';

const _abas = [
  (Icons.insights_rounded, 'Visão geral'),
  (Icons.map_rounded, 'Estratégia'),
  (Icons.person_rounded, 'Perfil'),
];

class PosicionamentoInstagramScreen extends ConsumerStatefulWidget {
  const PosicionamentoInstagramScreen({super.key});

  @override
  ConsumerState<PosicionamentoInstagramScreen> createState() => _PosicionamentoInstagramScreenState();
}

class _PosicionamentoInstagramScreenState extends ConsumerState<PosicionamentoInstagramScreen> {
  final _campos = {for (final c in kIgCamposEstrategia) c.chave: TextEditingController()};
  Map<String, String> _salvos = {};
  int _aba = 0;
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
      _salvos = {for (final campo in _campos.entries) campo.key: campo.value.text.trim()};
      setState(() => _dados = dados);
      // Retrato com mais de 6 h é atualizado ao abrir a tela.
      final quando = igData(dados['syncedAt']);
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
      final valores = {for (final campo in _campos.entries) campo.key: campo.value.text.trim()};
      await ref.read(convexClientProvider).mutation('alinhamento:saveInstagramStrategy', valores);
      if (mounted) setState(() => _salvos = valores);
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

  String? _foto(Map perfil) {
    final id = perfil['pictureId'] as String?;
    return perfil['picture'] as String? ??
        (id == null ? null : '${ref.read(convexClientProvider).url}/uploads/$id');
  }

  List<IgPasso> _passos(Map perfil) {
    bool tem(String chave) => (perfil[chave]?.toString() ?? '').isNotEmpty;
    return [
      (rotulo: 'colocar uma foto', ok: _foto(perfil) != null, aba: 2),
      (rotulo: 'preencher o nome', ok: tem('name'), aba: 2),
      (rotulo: 'definir o @usuário', ok: tem('username'), aba: 2),
      (rotulo: 'escrever a bio', ok: tem('biography'), aba: 2),
      (rotulo: 'adicionar um link', ok: (perfil['links'] as List? ?? const []).isNotEmpty, aba: 2),
      for (final campo in kIgCamposEstrategia)
        (
          rotulo: 'definir ${campo.titulo.toLowerCase()}',
          ok: (_salvos[campo.chave] ?? '').isNotEmpty,
          aba: 1,
        ),
    ];
  }

  Widget _seletor() => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: kAlnBorder),
    ),
    child: Row(
      children: [
        for (final (i, (icone, rotulo)) in _abas.indexed)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _aba = i),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 9, 4, 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icone, size: 16, color: _aba == i ? Colors.white : kAlnTextSec),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            rotulo,
                            overflow: TextOverflow.ellipsis,
                            style: alnText(
                              13,
                              weight: _aba == i ? FontWeight.w800 : FontWeight.w500,
                              color: _aba == i ? Colors.white : kAlnTextSec,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 3,
                    width: 44,
                    decoration: BoxDecoration(
                      gradient: _aba == i ? kIgGradiente : null,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _conteudo(Map<String, dynamic> dados) {
    final perfil = dados['view'] as Map? ?? const {};
    final abas = [
      InstagramOverviewTab(dados: dados, sincronizando: _sincronizando, onSincronizar: _sincronizar),
      InstagramStrategyTab(campos: _campos, salvos: _salvos, salvando: _salvando, onSalvar: _salvar),
      InstagramProfileForm(
        manual: Map<String, dynamic>.from(dados['manual'] as Map? ?? const {}),
        meta: Map<String, dynamic>.from(dados['profile'] as Map? ?? const {}),
        onSaved: (novo) => setState(() => _dados = novo),
      ),
    ];
    return SingleChildScrollView(
      // Folga no fim para o botão do assistente não cobrir o conteúdo.
      padding: const EdgeInsets.only(top: 20, bottom: 96),
      child: AlnCentro(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IgHero(
              dados: dados,
              fotoUrl: _foto(perfil),
              sincronizando: _sincronizando,
              onSincronizar: _sincronizar,
              onEditar: () => setState(() => _aba = 2),
            ),
            IgForca(passos: _passos(perfil), onAbrir: (aba) => setState(() => _aba = aba)),
            _seletor(),
            // As abas ficam montadas para não perder o que foi digitado.
            for (final (i, aba) in abas.indexed) Visibility(visible: _aba == i, maintainState: true, child: aba),
          ],
        ),
      ),
    );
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
                  ? const CircularProgressIndicator(color: kIgRosa)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Não foi possível carregar o Instagram.'),
                        const SizedBox(height: 8),
                        TextButton(onPressed: _carregar, child: const Text('Tentar novamente')),
                      ],
                    ),
            )
          : _conteudo(dados),
    );
  }
}
