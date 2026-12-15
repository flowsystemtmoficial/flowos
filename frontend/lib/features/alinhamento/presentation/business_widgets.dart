import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/business.dart';
import '../data/imob_capability_contract.dart' show PortResolution, PortStatus;
import 'alinhamento_theme.dart';

const kBizCyan = Color(0xFF22D3EE);
const kBizGreen = Color(0xFF34D399);
const kBizAmber = Color(0xFFFBBF24);
const kBizBlue = Color(0xFF60A5FA);

final _brl = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
String brl(double v) => _brl.format(v);

const bizKinds = ['atendimento', 'ia', 'automacao', 'dados', 'observabilidade', 'outro'];
const bizEnvironments = ['producao', 'homologacao', 'desenvolvimento'];
const bizInfraStatuses = ['planejada', 'ativa', 'pausada', 'arquivada'];
const bizConnectionStatuses = ['configurando', 'ativa', 'pausada'];

String kindLabel(String k) => switch (k) {
  'atendimento' => 'Atendimento',
  'ia' => 'Inteligência',
  'automacao' => 'Automação',
  'dados' => 'Dados',
  'observabilidade' => 'Observabilidade',
  _ => 'Outro',
};

IconData kindIcon(String k) => switch (k) {
  'atendimento' => Icons.forum_rounded,
  'ia' => Icons.psychology_rounded,
  'automacao' => Icons.bolt_rounded,
  'dados' => Icons.storage_rounded,
  'observabilidade' => Icons.monitor_heart_rounded,
  _ => Icons.extension_rounded,
};

Color kindColor(String k) => switch (k) {
  'atendimento' => kBizGreen,
  'ia' => const Color(0xFFA78BFA),
  'automacao' => kBizAmber,
  'dados' => kBizCyan,
  'observabilidade' => const Color(0xFFF472B6),
  _ => kAlnTextSec,
};

String envLabel(String e) => switch (e) {
  'producao' => 'Produção',
  'homologacao' => 'Homologação',
  'desenvolvimento' => 'Desenvolvimento',
  _ => e,
};

String infraStatusLabel(String s) => switch (s) {
  'planejada' => 'Planejada',
  'ativa' => 'Ativa',
  'pausada' => 'Pausada',
  'arquivada' => 'Arquivada',
  _ => s,
};

String connectionStatusLabel(String s) => switch (s) {
  'configurando' => 'Configurando',
  'ativa' => 'Ativa',
  'pausada' => 'Pausada',
  _ => s,
};

Color connectionStatusColor(String s) => switch (s) {
  'ativa' => kBizGreen,
  'configurando' => kBizBlue,
  _ => kAlnTextSec,
};

String prontidaoLabel(ProntidaoBusiness p) => switch (p) {
  ProntidaoBusiness.operante => 'Operante',
  ProntidaoBusiness.configurando => 'Configurando',
  ProntidaoBusiness.incompleta => 'Incompleta',
  ProntidaoBusiness.vazia => 'Vazia',
};

Color prontidaoColor(ProntidaoBusiness p) => switch (p) {
  ProntidaoBusiness.operante => kBizGreen,
  ProntidaoBusiness.configurando => kBizBlue,
  ProntidaoBusiness.incompleta => kBizAmber,
  ProntidaoBusiness.vazia => kAlnTextSec,
};

/// Ordem do pipeline: canal de entrada → inteligência → demais camadas.
int kindOrder(String k) {
  final i = bizKinds.indexOf(k);
  return i < 0 ? bizKinds.length : i;
}

/// Módulos sugeridos que ainda não estão no banco. Só viram cadastro quando o usuário confirmar o formulário.
class BizModuleIdea {
  final String name, kind, provider, description;
  final List<String> provides, needs;
  const BizModuleIdea(this.name, this.kind, this.provider, this.description, this.provides, this.needs);
}

const bizModuleIdeas = [
  BizModuleIdea(
    'Avatares de IA · Genjutsu',
    'ia',
    'Claude + Higgsfield',
    'Geração e síntese de vídeos com avatares de IA realistas alimentados por roteiros do Claude.',
    ['avatar.video', 'cerebro.resposta'],
    [],
  ),
  BizModuleIdea(
    'Conhecimento · RAG',
    'dados',
    'pgvector',
    'Memória por cliente: documentos e histórico recuperados para dar contexto ao modelo.',
    ['memoria.contexto'],
    [],
  ),
  BizModuleIdea(
    'Guardrails · Handoff humano',
    'automacao',
    'Regras próprias',
    'Limites de resposta e transferência para uma pessoa quando a IA não deve decidir.',
    ['humano.handoff'],
    ['canal.mensagens'],
  ),
  BizModuleIdea(
    'Observabilidade · Custos',
    'observabilidade',
    'Telemetria própria',
    'Tokens, latência e custo por stack, para enxergar a margem real de cada cliente.',
    ['custo.telemetria'],
    [],
  ),
  BizModuleIdea(
    'Cobrança · PIX',
    'automacao',
    'Provedor PIX',
    'Emissão e conciliação de cobranças dentro da conversa.',
    ['cobranca.pix'],
    ['canal.mensagens'],
  ),
];

class BizPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const BizPill(this.label, this.color, {super.key, this.icon});

  @override
  Widget build(BuildContext context) => AlnPill(label: label, color: color, icon: icon);
}

/// Chip de capacidade: verde quando entregue, âmbar quando falta.
class BizPortChip extends StatelessWidget {
  final String capability;
  final bool provided;
  final bool dense;

  /// Resolução contra o contrato tipado; null mantém o visual neutro de antes.
  final PortResolution? resolution;
  const BizPortChip(this.capability, {super.key, required this.provided, this.dense = false, this.resolution});

  @override
  Widget build(BuildContext context) {
    final r = resolution;
    final cor = switch (r?.status) {
      PortStatus.satisfied || PortStatus.consumed => kBizGreen,
      PortStatus.unmet => const Color(0xFFF87171),
      PortStatus.unused => kBizAmber,
      _ => provided ? kBizGreen : kBizAmber,
    };
    final chip = _build(cor, r);
    return r == null || r.detail.isEmpty ? chip : Tooltip(message: r.detail, child: chip);
  }

  Widget _build(Color cor, PortResolution? r) {
    final icone = switch (r?.status) {
      PortStatus.satisfied || PortStatus.consumed => Icons.link_rounded,
      PortStatus.unmet => Icons.link_off_rounded,
      PortStatus.unused => Icons.hourglass_empty_rounded,
      _ => null,
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 7 : 9, vertical: dense ? 3 : 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[Icon(icone, size: dense ? 11 : 12, color: cor), const SizedBox(width: 4)],
          Text(
            capability,
            style: alnText(dense ? 10.5 : 11.5, weight: FontWeight.w600, color: cor).copyWith(fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }
}

/// Cartão base com borda suave na cor de destaque.
class BizCard extends StatelessWidget {
  final Color color;
  final Widget child;
  final VoidCallback? onTap;
  const BizCard({super.key, required this.color, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: kAlnSurface,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.28)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color.withValues(alpha: 0.10), Colors.transparent],
          ),
        ),
        child: child,
      ),
    ),
  );
}

Future<bool> confirmarBiz(BuildContext context, String mensagem, {String acao = 'Excluir'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      content: Text(mensagem, style: alnText(14)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(acao, style: const TextStyle(color: Color(0xFFF87171))),
        ),
      ],
    ),
  );
  return r == true;
}

void avisoBiz(BuildContext context, Object erro) {
  final texto = erro.toString().replaceFirst('Exception: ', '');
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}
