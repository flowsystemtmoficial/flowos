import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/dynamic_config_service.dart' show ecosystemNamesProvider;
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/dictation_button.dart';
import '../../financeiro/data/categoria_financeira.dart';
import '../../financeiro/data/financeiro_repository.dart';
import '../../financeiro/data/saida.dart' show kCategoriasSugeridas;
import '../../cerebro/data/cerebro_repository.dart' as cerebro;
import '../../cerebro/data/curso.dart' show StatusCurso;
import '../../cerebro/data/conhecimento.dart' show kTiposPesquisa, kStatusPesquisa, kRedes, rotulo;
import '../../imobgrowth/data/imobgrowth_repository.dart' show ImobUrls;
import '../data/alinhamento_repository.dart';
import '../data/business.dart';
import '../data/capsulas.dart';
import '../data/significado.dart' show ForcaPilar;
import '../data/vida.dart' show kNiveisPiramide;
import '../data/business_layers.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'business_forms.dart' show parseValor, parsePortas;
import 'aln_page_widgets.dart' show AlnAvatarUsuario;
import 'clientes_cadastro.dart';
import 'infra_workspace_config.dart';
import 'triforce_platform_costs_screen.dart'
    show kCustoCategorias, kCustoSaasOpcoes, platformCostsReloadProvider;
import 'triforce_clientes_leads_screen.dart' show clientesLeadsPath;
import 'alinhamento_theme.dart';
import 'id_pilares_widgets.dart' show invalidarIdPilares;
import 'widgets/mapa_mental_estrategico_card.dart';

// TRI: conversa guiada com roteiros independentes e sugestões conforme a tela.

part 'tri/fluxos_planejamento.dart';
part 'tri/fluxos_financeiros.dart';
part 'tri/fluxos_diarios.dart';
part 'tri/fluxo_tarefa.dart';
part 'tri/fluxo_custo.dart';
part 'tri/fluxo_habilidade.dart';
part 'tri/fluxo_pilar.dart';
part 'tri/fluxos_estudos.dart';
part 'tri/conversa_widgets.dart';
part 'tri/fluxos_registros.dart';
part 'tri/comandos_rapidos.dart';
part 'tri/fluxos_bem_estar.dart';
part 'tri/fluxo_mapa_mental.dart';
part 'tri/fluxo_business.dart';
part 'tri/fluxo_clientes.dart';
part 'tri/fluxos_id.dart';

const _corTri = Color(0xFF8B5CF6);

// ── Sugestões do ID por força interna do pilar (autonomia · competência · pertencimento) ──

class _Sugestoes {
  final List<String> papeis;
  final List<String> comportamentos;
  final List<String> propositos;
  final List<String> tracos;
  final List<String> principios;
  final (String, int, int, String) habito; // (nome, minutos, mini, bloco)
  final String batalha;
  final String icone;
  const _Sugestoes({
    required this.papeis,
    required this.comportamentos,
    required this.propositos,
    required this.tracos,
    required this.principios,
    required this.habito,
    required this.batalha,
    required this.icone,
  });
}

const _porForca = {
  'autonomia': _Sugestoes(
    papeis: [
      'atleta',
      'corredor',
      'guardião da minha energia',
      'pessoa que se cuida primeiro',
    ],
    comportamentos: [
      'trata o corpo como a base de toda a minha energia',
      'dorme, treina e se alimenta como prioridade inegociável',
    ],
    propositos: [
      'ter energia para viver meus sonhos',
      'ser exemplo para quem eu amo',
    ],
    tracos: ['Disciplina', 'Paciência', 'Autocuidado', 'Constância'],
    principios: ['Meu corpo vem antes da agenda', 'Sono é parte do treino'],
    habito: ('Treinar', 30, 10, 'manha'),
    batalha: 'Montar meu plano de treino da semana',
    icone: '🏃',
  ),
  'competencia': _Sugestoes(
    papeis: ['aprendiz', 'estudante da vida', 'especialista', 'pensador'],
    comportamentos: [
      'lê, reflete e aplica algo novo todos os dias',
      'transforma conhecimento em prática',
    ],
    propositos: [
      'dominar as habilidades que destravam meus sonhos',
      'nunca parar de evoluir',
    ],
    tracos: ['Curiosidade', 'Humildade', 'Foco', 'Persistência'],
    principios: ['Aprender é aplicar', 'Todo dia, 1% melhor'],
    habito: ('Ler', 20, 5, 'noite'),
    batalha: 'Escolher o próximo livro/curso e reservar o horário de estudo',
    icone: '📚',
  ),
  'pertencimento': _Sugestoes(
    papeis: ['fundador', 'líder', 'criador', 'mentor'],
    comportamentos: [
      'entrega valor para as pessoas do meu ecossistema toda semana',
      'constrói soluções que simplificam a vida dos outros',
    ],
    propositos: [
      'deixar um legado na vida das pessoas',
      'gerar liberdade para mim e para quem caminha comigo',
    ],
    tracos: ['Coragem', 'Liderança', 'Empatia', 'Foco'],
    principios: ['Entregar antes de aperfeiçoar', 'Pessoas antes de processos'],
    habito: ('Bloco de foco na batalha vital', 60, 15, 'manha'),
    batalha: 'Definir a entrega de valor mais importante desta semana',
    icone: '🚀',
  ),
};

const _generico = _Sugestoes(
  papeis: ['guerreiro', 'construtor', 'criador', 'pessoa que faz o que diz'],
  comportamentos: [
    'prova quem é com pequenas vitórias diárias',
    'vive alinhado aos próprios valores',
  ],
  propositos: [
    'viver uma vida com significado',
    'honrar a minha visão infinita',
  ],
  tracos: ['Coragem', 'Disciplina', 'Gratidão', 'Integridade'],
  principios: ['Consistência vence intensidade', 'Faço o que digo'],
  habito: ('Pequena vitória do dia', 15, 5, 'manha'),
  batalha: 'Escolher a primeira batalha vital deste ID',
  icone: '🧬',
);

/// Avisos da fórmula do ID: resultado (ter) em vez de identidade (ser), ou vago demais.
List<String> avisosId(String papel, String comportamento) {
  final t = '$papel $comportamento'.toLowerCase();
  final out = <String>[];
  if (RegExp(
    r'(rico|dinheiro|milh[aã]o|ganhar|comprar|perder \d|\bkg\b|faturar|carro|mans[aã]o)',
  ).hasMatch(t)) {
    out.add(
      '💰 Parece um resultado (ter), não uma identidade (ser). Quem você precisa SER para chegar lá?',
    );
  }
  if (RegExp(
        r'(ser melhor|pessoa melhor|feliz|bem[- ]sucedid|vencedor)',
      ).hasMatch(t) ||
      comportamento.trim().split(' ').length < 4) {
    out.add(
      '🌫️ Vago demais: descreva um comportamento que dá para ver acontecendo.',
    );
  }
  return out;
}

// ── Motor do chat ──

enum _Tipo { escolha, multipla, texto, numero }

class _Opcao {
  final String valor;
  final String rotulo;
  final String? sub;
  const _Opcao(this.valor, this.rotulo, [this.sub]);
}

typedef _R = Map<String, dynamic>;

class _Passo {
  final String chave;
  final String Function(_R r) pergunta;
  final _Tipo tipo;
  final List<_Opcao> Function(_R r)? opcoes;
  final List<String> Function(_R r)? sugestoes;
  final bool opcional;
  final bool Function(_R r)? mostrar;
  final String? Function(String v, _R r)? validar;
  final List<String> Function(dynamic v, _R r)? depois;
  final String? Function(dynamic v, _R r)? desvio;
  final String? dica;

  /// Múltipla escolha que aceita itens digitados (ex.: backlog).
  final bool livre;
  const _Passo(
    this.chave,
    this.pergunta,
    this.tipo, {
    this.opcoes,
    this.sugestoes,
    this.opcional = false,
    this.mostrar,
    this.validar,
    this.depois,
    this.desvio,
    this.dica,
    this.livre = false,
  });
}

class _Resultado {
  final String mensagem;
  final String? rota;
  final String? rotuloRota;
  const _Resultado(this.mensagem, {this.rota, this.rotuloRota});
}

class _Fluxo {
  final String chave;
  final String emoji;
  final String titulo;
  final String sub;
  final String intro;
  final List<_Passo> passos;
  final List<String> Function(_R r) resumo;
  final Future<_Resultado> Function(WidgetRef ref, _R r) criar;

  /// Telas em que o fluxo é sugerido em "Nesta tela": expressões regulares casadas
  /// com a rota atual. Fluxo novo só declara aqui, sem mexer em lista central.
  final List<String> rotas;

  /// Ordem entre os fluxos declarados para a mesma rota (maior primeiro).
  final int prioridade;
  const _Fluxo({
    this.rotas = const [],
    this.prioridade = 0,
    required this.chave,
    required this.emoji,
    required this.titulo,
    required this.sub,
    required this.intro,
    required this.passos,
    required this.resumo,
    required this.criar,
  });
}

// ── Utilitários ──

String? _validarHoraDia(String valor) =>
    RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(valor.trim())
    ? null
    : 'Use HH:MM, de 00:00 a 23:59.';

void _invalidarRegistrosTri(WidgetRef ref, String dia) {
  ref.invalidate(diaProvider(dia));
  ref.invalidate(diasProvider);
  ref.invalidate(fechamentoProvider);
  ref.invalidate(zonaAcaoProvider);
  ref.invalidate(zonaAlinhamentoProvider);
  ref.invalidate(zonaRevisaoProvider);
  ref.invalidate(hojeProvider);
  ref.invalidate(checkinHojeProvider);
  ref.invalidate(piramideProvider);
  ref.invalidate(triforceProvider);
}

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _br(String? iso) => iso == null || iso.length < 10
    ? '—'
    : '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}';
String _fmt(num? n) => n == null
    ? '—'
    : (n % 1 == 0 ? '${n.toInt()}' : n.toStringAsFixed(2).replaceAll('.', ','));
num? _num(String v) => num.tryParse(v.trim().replaceAll(',', '.'));
String? _dataBr(String v) {
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(v.trim());
  if (m == null) return null;
  final d = DateTime.tryParse(
    '${m.group(3)}-${m.group(2)!.padLeft(2, '0')}-${m.group(1)!.padLeft(2, '0')}',
  );
  return d == null ? null : _iso(d);
}

List<Map<String, dynamic>> _maps(dynamic v) => ((v as List?) ?? const [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

const _diasSemana = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
const _blocos = [
  _Opcao('manha', '🌅 Manhã'),
  _Opcao('tarde', '☀️ Tarde'),
  _Opcao('noite', '🌙 Noite'),
  _Opcao('qualquer', '🕐 Qualquer horário'),
];
const _simNao = [_Opcao('sim', '✅ Sim'), _Opcao('nao', 'Não')];

void _invalidarTudo(WidgetRef ref) {
  for (final p in <ProviderOrFamily>[
    identidadesProvider,
    habitosProvider,
    hojeProvider,
    habilidadesProvider,
    metasProvider,
    plannerMetasProvider,
    metasHojeProvider,
    mapaDecomposicaoProvider,
    opcoesTiposMetaProvider,
    comeceAquiProvider,
    zonaAcaoProvider,
    tarefasVitaisProvider,
    zonaAlinhamentoProvider,
    pilaresProvider,
    plannerProvider,
    visionBoardProvider,
  ]) {
    ref.invalidate(p);
  }
}

/// O título fala em repetir todo dia → a meta é de Consistência (dias seguidos de um hábito).
bool _diaria(_R r) => RegExp(
  r'(todos os dias|todo dia|todo santo dia|diariamente|diária|diario|diário|\bdaily\b)',
  caseSensitive: false,
).hasMatch('${r['titulo'] ?? ''}');

// ── Os fluxos ──

Map<String, _Fluxo> _montarFluxos(Map<String, dynamic> d, {String rota = ''}) => {
  // Só existe na tela Financeiro & Custos de uma plataforma/infra.
  if (_plataformaDaRotaCustos(rota) case final plataforma?)
    ..._fluxosCustos(d, plataforma, rota),
  ..._fluxosPlanejamento(d),
  ..._fluxosFinanceiros(d),
  ..._fluxosDiarios(),
  'tarefa': _fluxoTarefa(d),
  // Tarefa criada direto numa infraestrutura (Infra › Tarefas).
  for (final c in InfraWorkspaceConfig.all)
    'tarefa_${c.key}': _fluxoTarefa(d, infra: c, infraNome: _nomeInfra(d, c)),
  'habilidade': _fluxoHabilidade(d),
  'pilar': _fluxoPilar(),
  ..._fluxosEstudos(),
  ..._fluxosRegistros(),
  ..._fluxosBemEstar(d),
  'mapa_mental': _fluxoMapaMental(d),
  ..._fluxosBusiness(d),
  ..._fluxosClientes(
    imobNome: _nomeInfra(d, InfraWorkspaceConfig.imobgrowth),
    grillNome: _nomeInfra(d, InfraWorkspaceConfig.growthRestaurante),
  ),
  ..._fluxosId(d),
};

/// Nome salvo da infra (Marca › Nome da infraestrutura), carregado nos dados do Tri.
String _nomeInfra(Map<String, dynamic> d, InfraWorkspaceConfig c) => '${d['infraNome_${c.key}'] ?? c.label}';

// ── Abertura: janela de chat flutuante (canto inferior direito no PC; tela cheia no celular) ──

const _kBotAsset = 'assets/icons/bot.png';

/// Campos de um fluxo que a IA pode pré-preencher (texto, número e escolhas estáticas).
List<Map<String, dynamic>> _camposPreenchiveis(_Fluxo fluxo) {
  final out = <Map<String, dynamic>>[];
  for (final p in fluxo.passos) {
    switch (p.tipo) {
      case _Tipo.texto:
        out.add({'key': p.chave, 'type': 'text'});
      case _Tipo.numero:
        out.add({'key': p.chave, 'type': 'number'});
      case _Tipo.escolha:
        try {
          final ops = p.opcoes?.call(<String, dynamic>{}) ?? const <_Opcao>[];
          if (ops.isNotEmpty) {
            out.add({
              'key': p.chave,
              'type': 'choice',
              'options': [for (final o in ops) o.valor],
            });
          }
        } catch (_) {}
      case _Tipo.multipla:
        break;
    }
  }
  return out.take(12).toList();
}

/// Avatar do Tri (ícone do robô).
class _AvatarTri extends StatelessWidget {
  final double size;
  final bool online;
  const _AvatarTri({this.size = 36, this.online = false});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(size * 0.12),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Image.asset(_kBotAsset, fit: BoxFit.contain),
        ),
        if (online)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * 0.3,
              height: size * 0.3,
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Abre o chat do Tri. [fluxo]: id · meta · habito · antihabito · checkin_dia · tarefa · plano · saida · entrada.
/// [preset]: respostas já conhecidas. [rota]: rota de origem (detectada automaticamente se omitida).
Future<void> abrirAssistente(
  BuildContext context, {
  String? fluxo,
  Map<String, dynamic>? preset,
  String? rota,
}) {
  final router = GoRouter.of(context);
  // O Fechamento do Dia é uma tela dedicada (liberada às 20h), não um chat.
  if (fluxo == 'fechamento_dia') {
    final dia = preset?['dia'];
    router.push(
      dia is String && dia.isNotEmpty
          ? '/alinhamento/fechamento?gate=1&dia=$dia'
          : '/alinhamento/fechamento',
    );
    return Future.value();
  }
  final desktop = MediaQuery.sizeOf(context).width >= 800;
  String rotaAtual = rota ?? '';
  if (rotaAtual.isEmpty) {
    try {
      rotaAtual = GoRouterState.of(context).uri.toString();
    } catch (_) {
      try {
        rotaAtual = router.routeInformationProvider.value.uri.toString();
      } catch (_) {}
    }
  }
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar o Tri',
    barrierColor: desktop ? Colors.black26 : Colors.black54,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) => _JanelaTri(
      desktop: desktop,
      child: _ChatTri(
        fluxoInicial: fluxo,
        preset: preset ?? const {},
        router: router,
        desktop: desktop,
        rotaAtual: rotaAtual,
      ),
    ),
    transitionBuilder: (ctx, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: c,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(c),
          alignment: Alignment.bottomRight,
          child: child,
        ),
      );
    },
  );
}

class _JanelaTri extends StatelessWidget {
  final bool desktop;
  final Widget child;
  const _JanelaTri({required this.desktop, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!desktop) {
      return Material(
        color: kAlnBackground,
        child: SafeArea(child: child),
      );
    }
    final size = MediaQuery.sizeOf(context);
    final h = size.height;
    final w = size.width;
    final largura = (w - 40).clamp(360.0, 420.0);
    final altura = (h - 40).clamp(420.0, 700.0);

    return Stack(
      children: [
        Positioned(
          right: 20,
          bottom: 20,
          width: largura,
          height: altura,
          child: Material(
            color: kAlnBackground,
            elevation: 24,
            shadowColor: Colors.black.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Lancador extends StatelessWidget {
  final bool aberto;
  final int badge;
  final VoidCallback onTap;
  const _Lancador({required this.aberto, required this.onTap, this.badge = 0});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: SizedBox(
        width: 58,
        height: 58,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [_corTri, Color(0xFF3B82F6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _corTri.withValues(alpha: 0.45),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: aberto
                    ? const Icon(
                        Icons.close_rounded,
                        key: ValueKey('x'),
                        color: Colors.white,
                        size: 28,
                      )
                    : Padding(
                        key: const ValueKey('bot'),
                        padding: const EdgeInsets.all(9),
                        child: Image.asset(_kBotAsset, fit: BoxFit.contain),
                      ),
              ),
            ),
            if (!aberto && badge > 0)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: kAlnBackground, width: 2),
                  ),
                  child: Text(
                    '$badge',
                    style: alnText(10.5, weight: FontWeight.w800),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Botão flutuante do Tri (fica no canto das telas principais). O selo mostra os lembretes pendentes.
class AssistenteFab extends ConsumerWidget {
  const AssistenteFab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(lembretesProvider).asData?.value.length ?? 0;
    return Tooltip(
      message: 'TRI · começar, registrar ou fechar o dia',
      child: _Lancador(
        aberto: false,
        badge: n,
        onTap: () => abrirAssistente(context),
      ),
    );
  }
}

/// Rotas antigas de criação (ID, meta anual, hábito, tarefa, plano) caem aqui: abrem o Tri e voltam.
class AssistenteRedirectScreen extends StatefulWidget {
  final String fluxo;
  final Map<String, dynamic> preset;
  const AssistenteRedirectScreen({
    super.key,
    required this.fluxo,
    this.preset = const {},
  });

  @override
  State<AssistenteRedirectScreen> createState() =>
      _AssistenteRedirectScreenState();
}

class _AssistenteRedirectScreenState extends State<AssistenteRedirectScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await abrirAssistente(
        context,
        fluxo: widget.fluxo,
        preset: widget.preset,
      );
      if (!mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/alinhamento/zona');
      }
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: kAlnBackground,
    body: Center(child: _AvatarTri(size: 72)),
  );
}

// ── Chat & NLP de Comandos Rápidos ──

class _Msg {
  final String texto;
  final bool bot;
  final DateTime hora;
  _Msg(this.texto, this.bot) : hora = DateTime.now();
}

class _ChatTri extends ConsumerStatefulWidget {
  final String? fluxoInicial;
  final Map<String, dynamic> preset;
  final GoRouter router;
  final bool desktop;
  final String rotaAtual;
  const _ChatTri({
    this.fluxoInicial,
    required this.preset,
    required this.router,
    this.desktop = false,
    this.rotaAtual = '',
  });

  @override
  ConsumerState<_ChatTri> createState() => _ChatTriState();
}

class _ChatTriState extends ConsumerState<_ChatTri> {
  static final List<_Msg> _historicoSessao = [];
  Map<String, _Fluxo>? _fluxos;
  String? _erro;
  _Fluxo? _f;
  int _i = -1;
  final _R _r = {};
  final List<_Msg> _msgs = [];
  final Set<String> _multi = {};
  final _txt = TextEditingController();
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  int? _passoForcado;
  bool _registrar = false;
  bool _selecionandoCorrecao = false;
  bool _corrigindo = false;
  bool _carregandoContexto = false;
  final Set<String> _respondidas = {};
  final List<int> _visitados = [];
  bool _confirmar = false;
  bool _criando = false;
  _Resultado? _feito;

  _Passo? get _atual =>
      _f != null &&
          _i >= 0 &&
          _i < _f!.passos.length &&
          !_confirmar &&
          _feito == null
      ? _f!.passos[_i]
      : null;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _txt.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final results = await Future.wait([
        ref.read(alinhamentoRepositoryProvider).assistenteOpcoes(),
        ref
            .read(financeiroRepositoryProvider)
            .listCategorias()
            .catchError((_) => <CategoriaFinanceira>[]),
      ]);
      final d = Map<String, dynamic>.from(results[0] as Map<String, dynamic>);
      d['finCategorias'] = results[1];
      // Nome salvo das infras (Marca): o Tri fala com o nome atual.
      final nomes = await ref.read(ecosystemNamesProvider.future).catchError((_) => <String, String>{});
      for (final c in InfraWorkspaceConfig.all) {
        d['infraNome_${c.key}'] = nomes[c.brandEcosystem] ?? c.label;
      }
      if (_plataformaDaRotaCustos(widget.rotaAtual) case final plataforma?) {
        if (!mounted) return;
        await _carregarInsumos(ref, d, plataforma);
      }
      if (!mounted) return;
      setState(() => _fluxos = _montarFluxos(d, rota: widget.rotaAtual));
      if (widget.fluxoInicial != null &&
          _fluxos!.containsKey(widget.fluxoInicial)) {
        _iniciar(widget.fluxoInicial!, preset: widget.preset);
      } else {
        if (_historicoSessao.isNotEmpty) {
          setState(() {
            _msgs.clear();
            _msgs.addAll(_historicoSessao);
          });
          _rolar();
        } else {
          final rotaLower = widget.rotaAtual.toLowerCase();
          final bool isTelaMercados = rotaLower.contains('aba=8') ||
              (rotaLower.contains('mercado') && !rotaLower.contains('cerebro'));
          if (isTelaMercados) {
            _bot('Oi! Sou o TRI no módulo de Mercados. Escolha se deseja validar um Novo Mercado ou estruturar um Novo Nicho.');
          } else {
            _bot('Oi! Sou o TRI. Vamos transformar o que está na sua cabeça em um próximo passo. Escolha abaixo ou me diga o que quer registrar.');
          }
        }
      }
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  void _limparHistorico() {
    setState(() {
      _msgs.clear();
      _historicoSessao.clear();
      _carregandoContexto = false;
      _f = null;
      _i = -1;
      _r.clear();
      _registrar = false;
      _selecionandoCorrecao = false;
      _respondidas.clear();
      _visitados.clear();
      _confirmar = false;
      _feito = null;
      _criando = false;
    });
    _bot(
      'Histórico limpo! Oi novamente, sou o Tri 🤖. Como posso te ajudar agora?',
    );
  }

  void _rolar() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    if (_f == null && !_registrar && _msgs.length <= 1) {
      _scroll.jumpTo(0);
      return;
    }
    _scroll.animateTo(
      _scroll.position.maxScrollExtent + 200,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  });

  void _focarInput() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final ativo = !_criando &&
        !_carregandoContexto &&
        (_f == null || _atual != null || _confirmar);
    if (ativo && _inputFocus.canRequestFocus) {
      _inputFocus.requestFocus();
    }
  });

  void _bot(String t) {
    final m = _Msg(t, true);
    setState(() => _msgs.add(m));
    _historicoSessao.add(m);
    _rolar();
    _focarInput();
  }

  void _eu(String t) {
    final m = _Msg(t, false);
    setState(() => _msgs.add(m));
    _historicoSessao.add(m);
    _rolar();
  }

  Future<Map<String, dynamic>?> _rotearComIa(String pedido) async {
    if (_fluxos == null) return null;
    final fluxos = _fluxos!.values
        .map((fluxo) => {
              'id': fluxo.chave,
              'title': fluxo.titulo,
              'description': '${fluxo.sub}. ${fluxo.intro}',
              'fields': _camposPreenchiveis(fluxo),
            })
        .toList();
    // Contexto para desambiguar: tela atual + últimas mensagens (sem o pedido atual).
    final anteriores = _msgs.length > 1
        ? _msgs.sublist(0, _msgs.length - 1)
        : const <_Msg>[];
    final historico = anteriores.length > 4
        ? anteriores.sublist(anteriores.length - 4)
        : anteriores;
    try {
      final response = await ref.read(convexClientProvider).action(
        'alinhamento:routeTri',
        {
          'message': pedido,
          'flows': fluxos,
          'context': {
            'route': widget.rotaAtual,
            'history': [
              for (final m in historico)
                {'from': m.bot ? 'bot' : 'user', 'text': m.texto},
            ],
          },
        },
      );
      return Map<String, dynamic>.from(response as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> _iniciar(
    String chave, {
    Map<String, dynamic> preset = const {},
  }) async {
    if (chave == 'fechamento_dia') {
      // Chat → tela dedicada do Fechamento do Dia.
      final dia = preset['dia'];
      final router = GoRouter.of(context);
      final nav = Navigator.of(context);
      if (nav.canPop()) nav.pop();
      router.push(
        dia is String && dia.isNotEmpty
            ? '/alinhamento/fechamento?gate=1&dia=$dia'
            : '/alinhamento/fechamento',
      );
      return;
    }
    final original = _fluxos![chave]!;
    // Ofertas começam apenas com o nome. O restante do posicionamento fica
    // disponível no editor da oferta, onde pode ser preenchido com calma.
    final f = chave == 'business_offer'
        ? _Fluxo(
            chave: original.chave,
            emoji: original.emoji,
            titulo: original.titulo,
            sub: original.sub,
            intro: original.intro,
            passos: original.passos.take(1).toList(),
            resumo: original.resumo,
            criar: original.criar,
          )
        : original;
    setState(() {
      _f = f;
      _carregandoContexto = true;
      _passoForcado = null;
      _selecionandoCorrecao = false;
      _corrigindo = false;
      _respondidas
        ..clear()
        ..addAll(preset.keys);
      _visitados.clear();
      _i = -1;
      _r
        ..clear()
        ..addAll(preset);
      _confirmar = false;
      _feito = null;
      _criando = false;
    });

    final dataDaTela = RegExp(
      r'/dias/(\d{4}-\d{2}-\d{2})',
    ).firstMatch(widget.rotaAtual)?.group(1);
    _r.putIfAbsent(
      'dia',
      () =>
          [
            'checkin_dia',
            'conquista',
            'agua',
            'refeicao',
            'treino',
            'gratidao',
            'meditacao',
          ].contains(chave)
          ? dataDaTela ?? _iso(DateTime.now())
          : _iso(DateTime.now()),
    );

    if (chave == 'registrar_habito') _r['dia'] = _iso(DateTime.now());
    if (chave == 'refeicao' || chave == 'gratidao') {
      try {
        final registro = await ref
            .read(alinhamentoRepositoryProvider)
            .getDia(_r['dia'] as String);
        if (!mounted || _f != f) return;
        _r['refeicoesDisponiveis'] = [
          for (final item in registro.refeicoesDia)
            if (!item.marcado) {'id': item.id, 'nome': item.nome},
        ];
        _r['gratidoesDisponiveis'] = [
          for (final item in registro.gratidoes)
            if (!item.marcado) {'id': item.id, 'titulo': item.titulo},
        ];
      } catch (e) {
        if (!mounted || _f != f) return;
        setState(() {
          _f = null;
          _carregandoContexto = false;
        });
        _bot('Não consegui carregar os registros do dia. Tente novamente.');
        return;
      }
    }
    _bot('${f.emoji} ${f.intro}');
    if (chave == 'checkin_dia' || chave == 'fechamento_dia') {
      try {
        final dia = DateTime.parse(
          _r['dia'] as String? ?? _iso(DateTime.now()),
        );
        _r['dia'] = _iso(dia);
        final repo = ref.read(alinhamentoRepositoryProvider);
        final registro = await repo.getDia(_iso(dia));
        if (!mounted || _f != f) return;
        final campos = chave == 'checkin_dia'
            ? [
                'comoMeSinto',
                'mindset',
                'horaDormi',
                'horaAcordei',
                'observacoesSono',
                'sonho',
              ]
            : ['disciplina', 'produtividade'];
        for (final campo in campos) {
          final valor = registro.campos[campo];
          if (!_r.containsKey(campo) &&
              valor != null &&
              '$valor'.trim().isNotEmpty) {
            _r[campo] = '$valor';
            _respondidas.add(campo);
          }
        }
        if (chave == 'checkin_dia' &&
            !_r.containsKey('horasSono') &&
            registro.campos['minutosSonoManual'] is num) {
          _r['horasSono'] = (registro.campos['minutosSonoManual'] as num) / 60;
          _respondidas.addAll(['horasSono', 'horaDormi', 'horaAcordei']);
        }
        if (chave == 'checkin_dia' && preset.containsKey('horasSono')) {
          _r['_sonoManual'] = true;
          _respondidas.addAll(['horaDormi', 'horaAcordei']);
        }

        if (chave == 'checkin_dia') {
          try {
            final st = await repo.statusFechamentoDia(dia: _iso(dia));
            if (!mounted || _f != f) return;
            if (st['diaAnteriorFechado'] == false) {
              _r['_diaAnteriorPendente'] = true;
              final diaAnt = st['diaAnterior'] as String?;
              _r['_diaAnterior'] = diaAnt;
              _r['_diaAnteriorBr'] = _br(diaAnt);
            } else {
              _r['_diaAnteriorPendente'] = false;
            }
          } catch (_) {}

          final segunda = DateTime(
            dia.year,
            dia.month,
            dia.day - dia.weekday + 1,
          );
          final semana = await repo.getSemanaRegistro(_iso(segunda));
          if (!mounted || _f != f) return;
          _r['focoSemana'] = semana.s('focoSemana');
          _bot(
            '🎯 Foco da semana: ${_r['focoSemana'] ?? 'defina no planejamento semanal'}.',
          );
        } else {
          final ctx = await repo.getFechamento(dia: _iso(dia));
          if (!mounted || _f != f) return;

          for (final campo in [
            'funcionou',
            'melhorar',
            'insight',
            'nota',
            'autonomia',
            'aprendi',
            'contribui',
          ]) {
            final valor = ctx.fechamento?[campo];
            if (!_r.containsKey(campo) &&
                valor != null &&
                '$valor'.trim().isNotEmpty) {
              _r[campo] = valor is bool ? (valor ? 'sim' : 'nao') : '$valor';
              _respondidas.add(campo);
            }
          }
          _r['candidatas'] = [
            for (final c in ctx.candidatas) {'id': c.id, 'titulo': c.titulo},
          ];
        }
      } catch (e) {
        if (!mounted || _f != f) return;
        setState(() {
          _f = null;
          _carregandoContexto = false;
        });
        _bot('Não consegui carregar o contexto do dia. Tente novamente. $e');
        return;
      }
    }
    if (mounted && _f == f) {
      setState(() => _carregandoContexto = false);
      _avancar();
    }
  }

  void _avancar() {
    final f = _f!;
    var i = _i + 1;
    while (i < f.passos.length &&
        ((i != _passoForcado &&
                f.passos[i].mostrar != null &&
                !f.passos[i].mostrar!(_r)) ||
            _respondidas.contains(f.passos[i].chave))) {
      i++;
    }
    setState(() {
      _i = i;

      _multi.clear();
      _txt.clear();
      if (i < f.passos.length) {
        final valor = _r[f.passos[i].chave];
        if (valor is List) _multi.addAll(valor.cast<String>());
        if (valor != null &&
            (f.passos[i].tipo == _Tipo.texto ||
                f.passos[i].tipo == _Tipo.numero)) {
          _txt.text = '$valor';
        }
        if (_visitados.isEmpty || _visitados.last != i) _visitados.add(i);
      }
    });
    if (i >= f.passos.length) {
      setState(() => _confirmar = true);
      _selecionandoCorrecao = false;
      _bot('Confira:\n\n${f.resumo(_r).map((l) => '• $l').join('\n')}');
      return;
    }
    final p = f.passos[i];
    final temSugestoes =
        (p.tipo == _Tipo.texto || p.tipo == _Tipo.numero) &&
        (p.sugestoes?.call(_r).isNotEmpty ?? false);
    final digitar = temSugestoes && !p.pergunta(_r).contains('👇')
        ? '\n(toque numa sugestão ou digite a sua 👇)'
        : '';
    _bot(p.pergunta(_r) + digitar + (p.opcional ? '\n(opcional)' : ''));
  }

  void _responder(dynamic valor, String rotulo) {
    final p = _atual;
    if (p == null) return;
    if (p.chave == '_pendenciaDiaAnterior' && valor == 'fechar_agora') {
      _eu(rotulo);
      final diaAnt = _r['_diaAnterior'] as String?;
      _iniciar('fechamento_dia', preset: {'dia': diaAnt});
      return;
    }
    if (p.chave == 'vital3Ids' && valor is List && valor.length > 3) {
      _bot('Escolha no máximo 3 batalhas para amanhã.');
      return;
    }
    if (valor is String && valor.startsWith('__fluxo:')) {
      _eu(rotulo);
      _iniciar(valor.substring(8));
      return;
    }
    if (valor is String && p.validar != null) {
      final erro = p.validar!(valor, _r);
      if (erro != null) {
        _eu(rotulo);
        _bot('⚠️ $erro');
        return;
      }
    }
    dynamic v = valor;
    if (p.tipo == _Tipo.numero && valor is String) {
      v = _num(valor);
      if (v == null) {
        _eu(rotulo);
        _bot('⚠️ Digite um número (ex.: 30).');
        return;
      }
    }
    _eu(rotulo);
    if (v != null) _r[p.chave] = v;

    _respondidas.add(p.chave);
    _passoForcado = null;
    if (p.chave == 'horasSono') _r['_sonoManual'] = true;
    if (p.chave == 'horaDormi' || p.chave == 'horaAcordei') {
      _r['_sonoManual'] = false;
    }
    if (_corrigindo) {
      _corrigindo = false;
      _i = -1;
      _avancar();
      return;
    }
    if (p.depois != null && v != null) {
      for (final m in p.depois!(v, _r)) {
        _bot(m);
      }
    }
    final alvo = p.desvio?.call(v, _r);
    if (alvo != null) {
      final idx = _f!.passos.indexWhere((x) => x.chave == alvo);
      if (idx >= 0) {
        _bot('Sem problema, vamos ajustar.');
        _respondidas.remove(alvo);
        setState(() => _i = idx - 1);
      }
    }
    _avancar();
  }

  Future<void> _criar() async {
    if (_criando || !_confirmar || _f == null) return;
    final f = _f!;
    setState(() => _criando = true);
    _eu('✅ Salvar');
    _bot('Salvando…');
    try {
      final res = await f.criar(ref, _r);
      _invalidarTudo(ref);
      if (!mounted) return;
      setState(() {
        _feito = res;
        _criando = false;
        _confirmar = false;
      });
      _bot(res.mensagem);
    } catch (e) {
      if (!mounted) return;
      setState(() => _criando = false);
      _bot('😕 Não consegui salvar: $e');
    }
  }

  void _voltarMenu() {
    setState(() {
      _f = null;
      _registrar = false;
      _selecionandoCorrecao = false;
      _carregandoContexto = false;
      _i = -1;
      _confirmar = false;
      _feito = null;
      _r.clear();
    });
    _bot('Como posso ajudar agora?');
  }

  void _voltarPasso() {
    if (_criando || _carregandoContexto || _visitados.length < 2) return;
    _visitados.removeLast();
    final anterior = _visitados.removeLast();
    _respondidas.remove(_f!.passos[anterior].chave);
    _i = anterior - 1;
    _confirmar = false;
    _avancar();
  }

  void _editarPasso(int indice) {
    setState(() {
      _confirmar = false;
      _selecionandoCorrecao = false;
      _corrigindo = true;
      _passoForcado = indice;
      _i = indice - 1;
      _respondidas.remove(_f!.passos[indice].chave);
    });
    _avancar();
  }

  // ── UI (estilo chat: cabeçalho, balões com avatar e hora, respostas rápidas e barra de mensagem) ──

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider).asData?.value;
    final foto = perfil?['fotoUrl'] as String?;
    final email = (perfil?['email'] as String?) ?? '';
    return Column(
      children: [
        _cabecalho(),
        if (_f != null && !_carregandoContexto && _i >= 0)
          _ProgressoTri(fluxo: _f!, respostas: _r, indice: _i,
            confirmar: _confirmar, concluido: _feito != null),
        Expanded(
          child: ColoredBox(
            color: kAlnBackground,
            child: _erro != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _erro!,
                        style: alnText(13, color: kAlnTextSec),
                      ),
                    ),
                  )
                : _fluxos == null
                ? const Center(child: CircularProgressIndicator(color: _corTri))
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                    children: [
                      for (final m in _msgs)
                        _Balao(m: m, foto: foto, email: email),
                      if (_fluxos != null) _respostas(),
                    ],
                  ),
          ),
        ),
        if (_fluxos != null) _entrada(),
      ],
    );
  }

  Widget _cabecalho() => Container(
    padding: const EdgeInsets.fromLTRB(4, 12, 6, 12),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [_corTri, Color(0xFF3B82F6)],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ),
    ),
    child: Row(
      children: [
        if (_f != null && _feito == null)
          IconButton(
            tooltip: 'Voltar ao menu',
            onPressed: _criando ? null : _voltarMenu,
            icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
          )
        else
          const SizedBox(width: 10),
        const _AvatarTri(size: 40, online: true),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Tri', style: alnText(16, weight: FontWeight.w800)),
              Text(
                _f == null
                    ? 'Online · seu assistente'
                    : 'Online · ${_f!.emoji} ${_f!.titulo}',
                style: alnText(
                  11.5,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Abrir Jarvis',
          onPressed: () {
            Navigator.pop(context);
            context.go('/alinhamento/mentor');
          },
          icon: const Icon(Icons.auto_awesome_rounded, color: Colors.white),
        ),
        IconButton(
          tooltip: 'Nova conversa / Limpar histórico',
          onPressed: _criando ? null : _limparHistorico,
          icon: const Icon(Icons.delete_sweep_rounded, color: Colors.white),
        ),
        if (_f != null && _feito == null)
          IconButton(
            tooltip: 'Recomeçar',
            onPressed: _criando || _carregandoContexto
                ? null
                : () => _iniciar(_f!.chave, preset: {'dia': _r['dia']}),
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        IconButton(
          tooltip: 'Fechar',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded, color: Colors.white),
        ),
      ],
    ),
  );

  /// Respostas rápidas (opções do passo atual) embutidas no fluxo do chat.
  Widget _respostas() {
    Widget caixa(Widget child) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_atual != null && !_carregandoContexto) ...[
            Text(
              '${_f!.titulo} · uma pergunta por vez',
              style: alnText(11, color: kAlnTextSec),
            ),
            if (_visitados.length > 1)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _voltarPasso,
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Voltar uma pergunta'),
                ),
              ),
          ],
          child,
        ],
      ),
    );
    Widget pilula(String rotulo, VoidCallback onTap, {bool cheio = false}) =>
        Padding(
          padding: const EdgeInsets.only(right: 6, bottom: 6),
          child: cheio
              ? FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _corTri,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: onTap,
                  child: Text(rotulo),
                )
              : OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: _corTri.withValues(alpha: 0.6)),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: onTap,
                  child: Text(rotulo),
                ),
        );

    if (_carregandoContexto) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: LinearProgressIndicator(color: _corTri),
      );
    }
    if (_f == null) {
      Widget acao(String chave, {bool destaque = false}) {
        final f = _fluxos![chave]!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _CartaoOpcao(
            rotulo: '${f.emoji} ${f.titulo}',
            sub: f.sub,
            destaque: destaque,
            onTap: () {
              _eu(f.titulo);
              _iniciar(chave, preset: widget.preset);
            },
          ),
        );
      }

      if (_registrar) {
        return caixa(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: pilula(
                  'Voltar',
                  () => setState(() => _registrar = false),
                ),
              ),
              Text(
                'O que você quer registrar?',
                style: alnText(14, weight: FontWeight.w700),
              ),
              const SizedBox(height: 8),

              Material(
                color: Colors.transparent,
                child: ExpansionTile(
                  title: Text(
                    'Saúde e rotina',
                    style: alnText(13, weight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Água, refeições, treinos, gratidão, meditação e hábitos',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                  children: [
                    for (final chave in [
                      'agua',
                      'refeicao',
                      'treino',
                      'gratidao',
                      'meditacao',
                      'registrar_habito',
                    ])
                      acao(chave),
                  ],
                ),
              ),
              for (final chave in [
                'visao',
                'plano',
                'tarefa',
                'habito',
                'saida',
                'entrada',
                'ideia',
                'conquista',
                'antihabito',
              ])
                acao(chave),
              Material(
                color: Colors.transparent,
                child: ExpansionTile(
                  title: Text('Aprender e evoluir', style: alnText(13, weight: FontWeight.w700)),
                  subtitle: Text('Livros, habilidades, cursos e pesquisas', style: alnText(11, color: kAlnTextSec)),
                  children: [for (final chave in ['livro', 'habilidade', 'curso', 'pesquisa', 'mapa_mental']) acao(chave)],
                ),
              ),
              Material(
                color: Colors.transparent,
                child: ExpansionTile(
                  title: Text('Planejamento e identidade', style: alnText(13)),
                  children: [
                    for (final chave in ['visao', 'meta', 'plano', 'id']) acao(chave),
                  ],
                ),
              ),
              Material(
                color: Colors.transparent,
                child: ExpansionTile(
                  title: Text('Business e Mercados', style: alnText(13, weight: FontWeight.w700)),
                  subtitle: Text('Mercados, Stacks de IA e Ofertas', style: alnText(11, color: kAlnTextSec)),
                  children: [
                    for (final chave in [
                      'business_market',
                      'business_infra',
                      'business_offer',
                      'business_strategy',
                    ])
                      acao(chave),
                  ],
                ),
              ),
            ],
          ),
        );
      }
      Widget registrarAlgo() => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: _CartaoOpcao(
          rotulo: '✍️ Registrar algo',
          sub: 'Veja todas as opções: tarefas, hábitos, finanças, estudos…',
          onTap: () {
            _eu('Registrar algo');
            setState(() => _registrar = true);
          },
        ),
      );
      final rotaLower = widget.rotaAtual.toLowerCase();
      final bool isTelaMercados = rotaLower.contains('aba=8') ||
          (rotaLower.contains('mercado') && !rotaLower.contains('cerebro'));
      if (isTelaMercados) {
        return caixa(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CartaoOpcao(
                rotulo: '🌐 Novo Mercado',
                sub: 'Critérios de validação e escolha (D.D.R.A)',
                destaque: true,
                onTap: () {
                  _eu('Novo Mercado');
                  _iniciar('business_market');
                },
              ),
              const SizedBox(height: 8),
              _CartaoOpcao(
                rotulo: '🎯 Novo Nicho',
                sub: 'Playbook, oportunidade e esteira de valor',
                destaque: true,
                onTap: () {
                  _eu('Novo Nicho');
                  _iniciar('business_niche');
                },
              ),
              const SizedBox(height: 8),
              registrarAlgo(),
            ],
          ),
        );
      }
      final bool isTelaPlanner =
          rotaLower.contains('planner') &&
          !rotaLower.contains('planner-financeiro') &&
          !rotaLower.contains('metas-planner');
      // Fluxos que declaram a tela têm prioridade; sem declarados, vale a lista legada por rota.
      final declarados = _sugeridosDeclarados(_fluxos!, widget.rotaAtual);
      final sugeridos = (declarados.isNotEmpty
              ? declarados
              : _chavesRecomendadasParaRota(widget.rotaAtual))
          .where((k) => k != 'checkin_dia' && k != 'fechamento_dia' && k != 'visao' && !(isTelaPlanner && k == 'plano'))
          // Financeiro & Custos: o cadastro só existe aqui, então mostra todos.
          .take(_plataformaDaRotaCustos(widget.rotaAtual) != null ? 4 : 2);
      return caixa(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isTelaPlanner) acao('plano', destaque: true),
            if (sugeridos.isNotEmpty) ...[
              Text('Nesta tela', style: alnText(11.5, color: kAlnTextSec)),
              const SizedBox(height: 6),
              for (final chave in sugeridos) acao(chave, destaque: true),
            ],
            registrarAlgo(),
          ],
        ),
      );
    }
    // Concluído
    if (_feito != null) {
      return caixa(
        Wrap(
          children: [
            if (_feito!.rota != null)
              pilula(_feito!.rotuloRota ?? 'Abrir', () {
                final rota = _feito!.rota!;
                Navigator.pop(context);
                widget.router.push(rota);
              }, cheio: true),
            if (_f!.chave == 'fechamento_dia')
              pilula('☀️ Iniciar o Novo Dia', () => _iniciar('checkin_dia'), cheio: true),
            pilula(
              'Registrar mais um',
              () => _iniciar(_f!.chave),
            ),
            if (_f!.chave == 'habilidade')
              pilula('🎓 Registrar um curso para praticar', () => _iniciar('curso')),
            if (_f!.chave == 'curso' || _f!.chave == 'pesquisa')
              pilula('🧠 Desenvolver uma habilidade', () => _iniciar('habilidade')),
            pilula('Voltar ao início', _voltarMenu),
          ],
        ),
      );
    }
    // Confirmação
    if (_confirmar) {
      return caixa(
        Wrap(
          children: [
            pilula(
              _criando ? 'Salvando…' : '✅ Salvar',
              _criando ? () {} : _criar,
              cheio: true,
            ),
            if (!_criando)
              pilula(
                'Corrigir uma resposta',
                () => setState(
                  () => _selecionandoCorrecao = !_selecionandoCorrecao,
                ),
              ),
            if (_selecionandoCorrecao && !_criando)
              for (var i = 0; i < _f!.passos.length; i++)
                if (![
                      'detalhes',
                      'planejarAmanha',
                    ].contains(_f!.passos[i].chave) &&
                    (_f!.passos[i].mostrar?.call(_r) != false ||
                        [
                          'checkin_dia',
                          'fechamento_dia',
                        ].contains(_f!.chave)) &&
                    (_f!.passos[i].tipo != _Tipo.escolha ||
                        (_f!.passos[i].opcoes?.call(_r).isNotEmpty ?? false)))
                  pilula(_f!.passos[i].pergunta(_r), () => _editarPasso(i)),
          ],
        ),
      );
    }
    final p = _atual;
    if (p == null) return const SizedBox.shrink();
    final pular = p.opcional
        ? pilula('Pular', () => _responder(null, 'Pular'))
        : null;
    switch (p.tipo) {
      case _Tipo.escolha:
        final ops = p.opcoes?.call(_r) ?? const <_Opcao>[];
        if (ops.any((o) => o.sub != null)) {
          return caixa(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final o in ops)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _CartaoOpcao(
                      rotulo: o.rotulo,
                      sub: o.sub,
                      onTap: () => _responder(o.valor, o.rotulo),
                    ),
                  ),
                if (pular != null)
                  Align(alignment: Alignment.centerLeft, child: pular),
              ],
            ),
          );
        }
        return caixa(
          Wrap(
            children: [
              for (final o in ops)
                pilula(o.rotulo, () => _responder(o.valor, o.rotulo)),
              if (ops.isEmpty)
                Text(
                  'Nenhuma opção disponível.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
              ?pular,
            ],
          ),
        );
      case _Tipo.multipla:
        final ops = p.opcoes?.call(_r) ?? const <_Opcao>[];
        final extras = _multi
            .where((m) => !ops.any((o) => o.valor == m))
            .toList();
        return caixa(
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final o in ops)
                Padding(
                  padding: const EdgeInsets.only(right: 6, bottom: 6),
                  child: FilterChip(
                    selected: _multi.contains(o.valor),
                    label: Text(o.rotulo),
                    onSelected: (s) => setState(
                      () => s ? _multi.add(o.valor) : _multi.remove(o.valor),
                    ),
                  ),
                ),
              for (final e in extras)
                Padding(
                  padding: const EdgeInsets.only(right: 6, bottom: 6),
                  child: InputChip(
                    label: Text(e),
                    onDeleted: () => setState(() => _multi.remove(e)),
                  ),
                ),
              if (_multi.isNotEmpty || p.opcional)
                pilula(
                  'Continuar${_multi.isEmpty ? '' : ' (${_multi.length})'}',
                  () {
                    final lista = _multi.toList();
                    final rot = lista.isEmpty
                        ? 'Nenhum'
                        : lista
                              .map(
                                (v) =>
                                    ops
                                        .where((o) => o.valor == v)
                                        .map((o) => o.rotulo)
                                        .firstOrNull ??
                                    v,
                              )
                              .join(', ');
                    _responder(lista.isEmpty ? null : lista, rot);
                  },
                  cheio: true,
                ),
              ?pular,
            ],
          ),
        );
      case _Tipo.texto:
      case _Tipo.numero:
        final sugestoes = p.sugestoes?.call(_r) ?? const <String>[];
        if (sugestoes.isEmpty && pular == null) {
          return caixa(const SizedBox.shrink());
        }
        return caixa(
          Wrap(
            children: [
              for (final s in sugestoes) pilula(s, () => _responder(s, s)),
              ?pular,
            ],
          ),
        );
    }
  }

  bool get _livre =>
      _atual != null &&
      (_atual!.livre ||
          _atual!.chave == 'principios' ||
          _atual!.chave == 'tracos');

  /// Barra "Digite sua mensagem…" (texto, número, escolha por digitação ou itens livres).
  Widget _entrada() {
    final p = _atual;
    final ativo =
        !_criando && !_carregandoContexto && (_f == null || p != null || _confirmar);
    final hint = p == null
        ? (_f == null
              ? 'Diga o que quer criar ou registrar…'
              : (_confirmar ? 'Digite salvar, corrigir ou cancelar' : ''))
        : switch (p.tipo) {
            _Tipo.escolha => 'Escolha acima ou digite…',
            _Tipo.multipla =>
              _livre
                  ? 'Escreva um item e envie para adicionar'
                  : 'Marque acima e toque em Continuar',
            _Tipo.numero => p.dica ?? 'Digite um número',
            _Tipo.texto => p.dica ?? 'Digite sua mensagem…',
          };
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
        decoration: const BoxDecoration(
          color: kAlnSurface,
          border: Border(top: BorderSide(color: kAlnBorder)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _txt,
                focusNode: _inputFocus,
                enabled: ativo,
                autofocus: widget.desktop,
                minLines: 1,
                maxLines: 4,
                keyboardType: p?.tipo == _Tipo.numero
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : TextInputType.text,
                textInputAction: TextInputAction.send,
                style: alnText(14.5),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: alnText(13, color: kAlnTextSec),
                  border: InputBorder.none,
                  isDense: true,
                ),
                onSubmitted: (_) => _enviar(),
              ),
            ),
            if (ativo && _f?.chave == 'mapa_mental' && p?.tipo == _Tipo.texto)
              DictationButton(controller: _txt),
            IconButton(
              tooltip: 'Enviar',
              onPressed: ativo ? _enviar : null,
              icon: Icon(
                Icons.send_rounded,
                color: ativo ? _corTri : kAlnTextSec,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _limpo(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), '')
      .trim();

  Future<void> _enviar() async {
    final t = _txt.text.trim();
    if (t.isEmpty || _criando || _carregandoContexto) return;
    final pedido = _limpo(t);
    if (pedido == 'ajuda' || pedido == 'o que voce faz' || pedido == 'o que você faz') {
      _txt.clear();
      _eu(t);
      _bot('Posso organizar seu dia, tarefas, hábitos, finanças e estudos. Experimente “quero aprender inglês”, “criar curso de inglês” ou “gastei 50 almoço”. Durante o cadastro, use voltar, pular nas perguntas opcionais ou cancelar. Eu só salvo depois da sua confirmação.');
      return;
    }
    if (_f != null && _feito == null && (pedido == 'cancelar' || pedido == 'sair')) {
      _txt.clear();
      _eu(t);
      _voltarMenu();
      _bot('Cadastro cancelado. Nenhum novo registro foi salvo.');
      return;
    }
    if (_confirmar) {
      _txt.clear();
      if (pedido == 'salvar' || pedido == 'confirmar' || pedido == 'sim') {
        _criar();
      } else if (pedido == 'corrigir' || pedido == 'editar') {
        setState(() => _selecionandoCorrecao = true);
        _bot('Escolha abaixo a resposta que quer ajustar.');
      } else {
        _bot('O resumo está pronto. Digite salvar para confirmar, corrigir para ajustar ou cancelar.');
      }
      return;
    }

    final p = _atual;
    if (_limpo(t) == 'voltar' && p != null) {
      _txt.clear();
      _voltarPasso();
      return;
    }
    if (_limpo(t) == 'pular' && p?.opcional == true) {
      _txt.clear();
      _responder(null, 'Pular');
      return;
    }
    if (_f == null && _limpo(t).contains('registrar algo')) {
      _txt.clear();
      _eu(t);
      setState(() => _registrar = true);
      return;
    }
    if (_f == null &&
        (_limpo(t).contains('comecar meu dia') ||
            _limpo(t).contains('começar meu dia'))) {
      _txt.clear();
      _eu(t);
      _iniciar('checkin_dia', preset: widget.preset);
      return;
    }
    if (_f == null && _limpo(t).contains('fechar meu dia')) {
      _txt.clear();
      _eu(t);
      _iniciar('fechamento_dia');
      return;
    }

    // Menu: comandos rápidos por NLP ou nome do fluxo
    if (_f == null) {
      _txt.clear();
      _eu(t);

      // 1. Tenta reconhecer comando rápido por NLP (ex.: "gastei 50 almoço", "bebi 3 garrafas", "resisti doce"...)
      final nomesInfra = ref.read(ecosystemNamesProvider).asData?.value ?? const <String, String>{};
      // Na tela de custos, "custo Claude 55 mensal" já abre a confirmação.
      final custo = _fluxos!.containsKey('custo_plataforma')
          ? analisarCustoTri(t)
          : null;
      final comando = custo != null
          ? _ComandoReconhecido(
              fluxo: 'custo_plataforma',
              preset: custo,
              mensagemTri: '💸 Entendi o custo. Confira e confirme:',
            )
          : _ajustarComandoParaRota(
              _analisarComandoRapido(
                t,
                imobNome: nomesInfra[InfraWorkspaceConfig.imobgrowth.brandEcosystem] ?? InfraWorkspaceConfig.imobgrowth.label,
                grillNome: nomesInfra[InfraWorkspaceConfig.growthRestaurante.brandEcosystem] ?? InfraWorkspaceConfig.growthRestaurante.label,
              ),
              widget.rotaAtual,
              _fluxos!,
            );
      if (comando != null &&
          _fluxos != null &&
          _fluxos!.containsKey(comando.fluxo)) {
        _bot(comando.mensagemTri);
        _iniciar(comando.fluxo, preset: {...widget.preset, ...comando.preset});
        return;
      }

      // 2. Busca por nome simples do fluxo ("meta", "hábito", "plano", "antihabito", "tarefa"...)
      final f = _fluxos!.values
          .where(
            (f) =>
                _limpo(f.titulo).contains(_limpo(t)) ||
                _limpo(t).contains(_limpo(f.titulo)),
          )
          .firstOrNull;
      if (f == null) {
        final rotaIa = await _rotearComIa(t);
        if (!mounted) return;
        final fluxoIa = rotaIa?['flow']?.toString() ?? '';
        final mensagemIa = rotaIa?['message']?.toString().trim() ?? '';
        if (rotaIa?['enabled'] == true && fluxoIa.isNotEmpty && _fluxos!.containsKey(fluxoIa)) {
          final presetIa = rotaIa?['preset'] is Map
              ? Map<String, dynamic>.from(rotaIa!['preset'] as Map)
              : <String, dynamic>{};
          _bot(mensagemIa.isEmpty ? 'Encontrei o fluxo ideal para isso.' : mensagemIa);
          _iniciar(fluxoIa, preset: {...widget.preset, ...presetIa});
          return;
        }
        if (rotaIa?['enabled'] == true) {
          _bot(mensagemIa.isEmpty ? 'Ainda não tenho um fluxo pronto para essa solicitação. Posso ajudar quando esse fluxo for criado.' : mensagemIa);
          return;
        }
        _bot(
          'Não consegui identificar esse pedido. Escolha o que quer registrar abaixo 👇 ou tente algo como “tarefa comprar livro” ou “gastei 50 almoço”.',
        );
        setState(() => _registrar = true);
      } else {
        _iniciar(f.chave);
      }
      return;
    }
    if (p == null) return;
    switch (p.tipo) {
      case _Tipo.texto:
      case _Tipo.numero:
        _responder(t, t);
      case _Tipo.escolha:
        final ops = p.opcoes?.call(_r) ?? const <_Opcao>[];
        final o =
            ops.where((o) => _limpo(o.rotulo) == _limpo(t)).firstOrNull ??
            ops.where((o) => _limpo(o.rotulo).contains(_limpo(t))).firstOrNull;
        _txt.clear();
        if (o != null) {
          _responder(o.valor, o.rotulo);
        } else {
          _eu(t);
          _bot('Não encontrei essa opção. Escolha uma das opções abaixo 👇');
        }
      case _Tipo.multipla:
        if (_livre) {
          _addExtra();
        } else {
          final ops = p.opcoes?.call(_r) ?? const <_Opcao>[];
          final o = ops
              .where((o) => _limpo(o.rotulo).contains(_limpo(t)))
              .firstOrNull;
          setState(() {
            if (o != null) _multi.add(o.valor);
            _txt.clear();
          });
        }
    }
  }

  void _addExtra() {
    final t = _txt.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _multi.add(t);
      _txt.clear();
    });
  }
}

String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class _Balao extends StatelessWidget {
  final _Msg m;
  final String? foto;
  final String email;
  const _Balao({required this.m, this.foto, required this.email});

  @override
  Widget build(BuildContext context) {
    final bolha = Flexible(
      child: Column(
        crossAxisAlignment: m.bot
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 300),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: m.bot ? kAlnSurface : null,
              gradient: m.bot
                  ? null
                  : const LinearGradient(colors: [_corTri, Color(0xFF3B82F6)]),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(m.bot ? 4 : 16),
                topRight: Radius.circular(m.bot ? 16 : 4),
                bottomLeft: const Radius.circular(16),
                bottomRight: const Radius.circular(16),
              ),
              border: m.bot ? Border.all(color: kAlnBorder) : null,
            ),
            child: Text(
              m.texto,
              style: alnText(13.5, color: Colors.white).copyWith(height: 1.35),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 3, left: 2, right: 2),
            child: Text(_hora(m.hora), style: alnText(10, color: kAlnTextSec)),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: m.bot
            ? MainAxisAlignment.start
            : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: m.bot
            ? [const _AvatarTri(size: 30), const SizedBox(width: 8), bolha]
            : [
                bolha,
                const SizedBox(width: 8),
                AlnAvatarUsuario(url: foto, email: email, size: 30),
              ],
      ),
    );
  }
}

class _CartaoOpcao extends StatelessWidget {
  final String rotulo;
  final String? sub;
  final VoidCallback onTap;
  final bool destaque;
  const _CartaoOpcao({
    required this.rotulo,
    this.sub,
    required this.onTap,
    this.destaque = false,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      hoverColor: _corTri.withValues(alpha: 0.12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: destaque ? _corTri.withValues(alpha: 0.12) : kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: destaque ? _corTri : _corTri.withValues(alpha: 0.35),
            width: destaque ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          rotulo,
                          style: alnText(14, weight: FontWeight.w700),
                        ),
                      ),
                      if (destaque)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _corTri.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '💡 Sugerido',
                            style: alnText(
                              9.5,
                              weight: FontWeight.w700,
                              color: const Color(0xFFC084FC),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (sub != null)
                    Text(sub!, style: alnText(11.5, color: kAlnTextSec)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              color: destaque ? _corTri : kAlnTextSec,
            ),
          ],
        ),
      ),
    ),
  );
}
