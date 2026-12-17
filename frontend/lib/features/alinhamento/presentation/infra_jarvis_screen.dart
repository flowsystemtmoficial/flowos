import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/mentor_controller.dart';
import '../data/mentor_repository.dart';
import '../data/mentor_specialists.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'infra_workspace_config.dart';
import 'mentor_chat.dart';

/// Papel do Jarvis travado numa Infraestrutura de IA. O texto vem do [InfraSector] da config,
/// então qualquer infra nova ganha o Jarvis sem escrever prompt à mão.
MentorSpecialist infraJarvisSpecialist(InfraWorkspaceConfig cfg) {
  final s = cfg.sector;
  return MentorSpecialist(
    id: 'infra_${cfg.key}',
    name: 'Jarvis · ${cfg.label}',
    role: 'Infraestrutura de IA · ${s.sectorBr}',
    icon: '🤖',
    description:
        'Jarvis focado na infraestrutura ${cfg.label}: lê mercado, nichos, dores, personas, marca, oferta, '
        'camadas, módulos, precificação, financeiro e tarefas, e executa ações dentro dela.',
    systemPrompt:
        'Atue como Head de Produto, Growth e Unit Economics da Infraestrutura de IA ${cfg.label} (setor: ${s.sectorBr}; cliente: ${s.customer}).\n'
        '1. DADOS & CONTEXTO: Use SOMENTE a camada "Infraestrutura de IA · ${cfg.label}" do dossiê: mercado, nichos, dores, personas, marca, mecanismo/oferta, camadas (Dados, Inteligência, Orquestração, Interface, Governança), módulos conectados e custos, precificação, financeiro, tarefas e relatórios. Não misture dados de outras infraestruturas.\n'
        '2. RECEITA & MARGEM: Calcule custo mensal dos módulos vs preço dos planos, margem por cliente e o caminho mais curto para novos contratos.\n'
        '3. LACUNAS: Aponte o que falta preencher (nichos sem dor, dor sem oferta, camada vazia, módulo sem custo) e proponha o próximo cadastro.\n'
        '4. AÇÕES NA INFRA: quando o usuário pedir (ou confirmar uma sugestão sua), coloque no array "actions" apenas estas ações, que gravam sempre nesta infra:\n'
        '   - {"type":"infra_salvar_nicho","payload":{"nome":"...","descricao":"..."}}  (cria o nicho ou atualiza a descrição do nicho de mesmo nome)\n'
        '   - {"type":"infra_salvar_dor","payload":{"dor":"..."}}  (acrescenta uma dor ao mercado, sem duplicar)\n'
        '   - {"type":"infra_criar_tarefa","payload":{"titulo":"...","prioridade":"alta|media|baixa","dataPrevista":"YYYY-MM-DD","primeiroPasso":"..."}}\n'
        '   - {"type":"infra_salvar_persona","payload":{"nome":"...","perfil":"...","caracteristicas":"...","dores":"...","problemaCentral":"...","custoInacao":"...","desejos":"...","aspiracoes":"...","transformacao":"...","frases":"...","objecoes":["..."]}}  (cria a persona ou completa a de mesmo nome; envie só os campos que quer mudar)\n'
        '   - {"type":"infra_salvar_oferta","payload":{"nome":"...","headline":"...","promessa":"...","descricao":"...","posicionamento":"...","preco":297,"modeloPreco":"recorrente_mensal|setup_mais_mensal|unico|uso|por_performance|outro","entregaveis":["..."],"garantia":"...","bonus":["..."]}}  (SENSÍVEL: só após o usuário confirmar)\n'
        '   - {"type":"infra_salvar_camada","payload":{"camada":"dados|inteligencia|orquestracao|interface|governanca","status":"pendente|definida|implantada|validada","plano":"...","responsavel":"...","evidencia":"..."}}  (SENSÍVEL: só após o usuário confirmar)\n'
        '   - {"type":"infra_conectar_modulo","payload":{"modulo":"nome exato de um módulo já cadastrado no Banco de Módulos desta infra","apelido":"...","custoMensal":0}}  (SENSÍVEL: só após o usuário confirmar; não cria módulo novo)\n'
        '   Para as ações sensíveis, descreva antes o que vai gravar e ofereça um botão em "suggestions" cujo prompt seja a confirmação. Marca e módulos novos: apenas sugira o texto e indique a tela. Nunca invente ids.\n'
        '5. FORMATO: Use os números reais, cite a fonte e termine com os 3 próximos passos de hoje.',
    defaultFocus: 'business',
    starterQuestions: const [
      'Faça um raio-X completo desta infraestrutura: o que já está preenchido e o que falta.',
      'Cruze nichos, dores e personas com a oferta atual: onde a mensagem está fraca?',
      'Qual a margem de cada plano considerando o custo dos módulos conectados?',
      'Quais são as 3 tarefas mais importantes desta infra para esta semana?',
    ],
  );
}

class InfraJarvisScreen extends ConsumerStatefulWidget {
  const InfraJarvisScreen({super.key});

  @override
  ConsumerState<InfraJarvisScreen> createState() => _InfraJarvisScreenState();
}

class _InfraJarvisScreenState extends ConsumerState<InfraJarvisScreen> {
  late final InfraWorkspaceConfig _cfg;
  late final MentorController _controller;

  @override
  void initState() {
    super.initState();
    _cfg = context.getInheritedWidgetOfExactType<InfraWorkspaceScope>()?.config ??
        InfraWorkspaceConfig.imobgrowth;
    _controller = MentorController(
      ref.read(mentorRepositoryProvider),
      specialist: infraJarvisSpecialist(_cfg),
    )
      ..infraKey = _cfg.key
      ..initialise();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _limparConversa() async {
    if (_controller.busy || _controller.messages.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Limpar conversa?', style: alnText(16, weight: FontWeight.w800)),
        content: Text(
          'O histórico visual deste chat será limpo. Os dados da infraestrutura continuam intactos.',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Limpar conversa'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _controller.clearChat();
  }

  /// Telas da infra que o Jarvis lê (atalhos no topo).
  Widget _sources(BuildContext context) {
    final shown = _cfg.screens.where((s) => s != InfraScreen.jarvis && s != InfraScreen.mapaMental);
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          Center(
            child: Text('Lê:', style: alnText(11, color: kAlnTextSec, weight: FontWeight.w700)),
          ),
          for (final s in shown)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Center(
                child: ActionChip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: _cfg.accent.withValues(alpha: 0.10),
                  side: BorderSide(color: _cfg.accent.withValues(alpha: 0.35)),
                  avatar: Icon(s.icon, size: 14, color: _cfg.accent),
                  label: Text(s.label, style: alnText(11, weight: FontWeight.w700)),
                  onPressed: () => context.go(_cfg.screenPath(s)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        toolbarHeight: 46,
        backgroundColor: Colors.transparent,
        title: FlowAppBarTitle(title: 'Jarvis · ${_cfg.label}', icon: Icons.auto_awesome),
        actions: [
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => IconButton(
              tooltip: 'Limpar conversa',
              onPressed: _controller.busy || _controller.messages.isEmpty ? null : _limparConversa,
              icon: const Icon(Icons.delete_sweep_outlined, color: Color(0xFFF87171), size: 19),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (_controller.loading) return const Center(child: CircularProgressIndicator());
          if (_controller.status.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Não foi possível abrir o Jarvis.'),
                  const SizedBox(height: 8),
                  TextButton(onPressed: _controller.initialise, child: const Text('Tentar novamente')),
                ],
              ),
            );
          }
          return Column(
            children: [
              const SizedBox(height: 8),
              _sources(context),
              const SizedBox(height: 6),
              Container(height: 1, color: kAlnBorder),
              Expanded(child: MentorChat(controller: _controller)),
            ],
          );
        },
      ),
    );
  }
}
