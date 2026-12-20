part of '../assistente_bot.dart';

class _ComandoReconhecido {
  final String fluxo;
  final Map<String, dynamic> preset;
  final String mensagemTri;
  const _ComandoReconhecido({
    required this.fluxo,
    required this.preset,
    required this.mensagemTri,
  });
}

/// Identifica categoria sugerida a partir do texto do gasto
String _adivinharCategoria(String texto) {
  final t = texto.toLowerCase();
  if (RegExp(
    r'\b(almo[cç]|jant|comid|lanche|restaurante|ifood|mercado|padaria|supermercado|pizza|burger|burguer|caf[eé]|churrasco|marmita)\b',
  ).hasMatch(t)) {
    return 'Alimentação';
  }
  if (RegExp(
    r'\b(uber|99|taxi|gasolina|combust[ií]vel|etanol|ped[aá]gio|estacionamento|metr[oô]|[oô]nibus|passagem|corrida)\b',
  ).hasMatch(t)) {
    return 'Transporte';
  }
  if (RegExp(
    r'\b(farm[aá]cia|rem[eé]dio|medicamento|m[eé]dico|dentista|consulta|exame|hospital|psic[oó]log)\b',
  ).hasMatch(t)) {
    return 'Saúde';
  }
  if (RegExp(
    r'\b(aluguel|condom[ií]nio|iptu|moradia|casa|apartamento)\b',
  ).hasMatch(t)) {
    return 'Moradia';
  }
  if (RegExp(
    r'\b(luz|energia|enel|copel|cemig|[aá]gua|sabesp|sanepar|g[aá]s|fatura)\b',
  ).hasMatch(t)) {
    return 'Contas de consumo';
  }
  if (RegExp(
    r'\b(internet|net|wifi|wi-fi|telefone|claro|vivo|tim|celular|fibra)\b',
  ).hasMatch(t)) {
    return 'Internet & Telefone';
  }
  if (RegExp(
    r'\b(netflix|spotify|youtube|amazon|prime|assinatura|icloud|disney|hbo|max)\b',
  ).hasMatch(t)) {
    return 'Assinaturas';
  }
  if (RegExp(
    r'\b(bar|cerveja|chopp|cinema|jogo|game|balada|festa|lazer|show|praia|viagem)\b',
  ).hasMatch(t)) {
    return 'Lazer';
  }
  if (RegExp(
    r'\b(curso|livro|faculdade|aula|escola|educa[cç][aã]o|mentoria|workshop)\b',
  ).hasMatch(t)) {
    return 'Educação';
  }
  if (RegExp(
    r'\b(roupa|t[eê]nis|sapato|camisa|cal[cç]a|vestu[aá]rio)\b',
  ).hasMatch(t)) {
    return 'Pessoal';
  }
  return 'Outros';
}

/// Fluxos que declararam (`_Fluxo.rotas`) a tela atual, do mais prioritário ao menos.
List<String> _sugeridosDeclarados(Map<String, _Fluxo> fluxos, String rota) {
  final r = rota.toLowerCase();
  final achados = [
    for (final f in fluxos.values)
      if (f.rotas.any((p) => RegExp(p).hasMatch(r))) f,
  ]..sort((a, b) => b.prioridade.compareTo(a.prioridade));
  return [for (final f in achados) f.chave];
}

/// Na tela de Tarefas de uma infra, "tarefa X" cria direto naquela infra.
_ComandoReconhecido? _ajustarComandoParaRota(
  _ComandoReconhecido? c,
  String rota,
  Map<String, _Fluxo> fluxos,
) {
  if (c == null || c.fluxo != 'tarefa') return c;
  final key = RegExp(r'infra-ia/([^/?]+)/tarefas').firstMatch(rota.toLowerCase())?.group(1);
  final destino = key == null ? null : 'tarefa_$key';
  if (destino == null || !fluxos.containsKey(destino)) return c;
  return _ComandoReconhecido(
    fluxo: destino,
    preset: c.preset,
    mensagemTri: c.mensagemTri,
  );
}

String? _categoriaDoCusto(String nome) {
  final n = nome.toLowerCase();
  bool tem(String re) => RegExp(re).hasMatch(n);
  if (tem(r'dom[ií]nio|ssl|\.com|registro\.br')) return 'Domínio / SSL';
  if (tem(r'\bvps\b|servidor|hospedagem|contabo|hetzner|aws|vercel|supabase|cloud')) return 'Infra / VPS';
  if (tem(r'claude|gemini|openai|gpt|anthropic|\bia\b|\bapi\b|llm')) return 'IA / APIs';
  if (tem(r'whatsapp|zap|sms|e-?mail|resend|twilio|mensageria')) return 'Mensageria / WhatsApp';
  if (tem(r'taxa|loja|stripe|mercado\s*pago|apple|google play')) return 'Lojas / Taxas';
  if (tem(r'\bads\b|an[uú]ncio|marketing|tr[aá]fego|instagram|meta')) return 'Marketing';
  return null;
}

/// Reconhece "custo Claude 55 mensal" e devolve o preset do fluxo `custo_plataforma`
/// (nome, valor, recorrencia e, se óbvia, categoria). Nulo se não for pedido de custo.
Map<String, dynamic>? analisarCustoTri(String texto) {
  final m = RegExp(
    r'^(?:oi[,!]?\s+)?(?:(?:eu\s+)?(?:quero|preciso)\s+)?(?:(?:novo|nova|adicionar|cadastrar|criar|registrar)\s+)*(?:custo|assinatura|cobran[cç]a|mensalidade)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(texto.trim());
  if (m == null) return null;
  var resto = ' ${m.group(1)!.trim()} ';
  final preset = <String, dynamic>{};

  final recorrencias = {
    'mensal': RegExp(r'\s(?:mensal(?:mente)?|(?:por|ao|/)\s*m[eê]s)(?=\s)', caseSensitive: false),
    'anual': RegExp(r'\s(?:anual(?:mente)?|(?:por|ao|/)\s*ano)(?=\s)', caseSensitive: false),
    'unico': RegExp(r'\s(?:[uú]nic[oa]|setup|uma\s+vez)(?=\s)', caseSensitive: false),
  };
  for (final e in recorrencias.entries) {
    if (e.value.hasMatch(resto)) {
      preset['recorrencia'] = e.key;
      resto = resto.replaceFirst(e.value, ' ');
      break;
    }
  }

  final numeros = RegExp(
    r'(R\$\s*)?(\d+(?:[.,]\d+)*)(\s*(?:reais|real))?',
    caseSensitive: false,
  ).allMatches(resto).toList();
  if (numeros.isNotEmpty) {
    final marcado = numeros.where((n) => n.group(1) != null || n.group(3) != null);
    final escolhido = marcado.isNotEmpty ? marcado.last : numeros.last;
    var v = escolhido.group(2)!;
    if (!v.contains(',') && RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(v)) {
      v = v.replaceAll('.', '');
    }
    preset['valor'] = v;
    resto = resto.replaceRange(escolhido.start, escolhido.end, ' ');
  }

  var nome = resto
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'^(?:(?:d[eoa]s?|por|a|em|no|na)\s+)+', caseSensitive: false), '')
      .replaceFirst(RegExp(r'(?:\s+(?:d[eoa]s?|por|a|em|no|na|r\$))+$', caseSensitive: false), '')
      .trim();
  if (nome.isNotEmpty) {
    nome = nome[0].toUpperCase() + nome.substring(1);
    preset['nome'] = nome;
    final cat = _categoriaDoCusto(nome);
    if (cat != null) preset['categoria'] = cat;
  }
  return preset;
}

/// Identifica quais fluxos do Tri sugerir com destaque baseado na rota da tela atual
List<String> _chavesRecomendadasParaRota(String rota) {
  final r = rota.toLowerCase();
  if (r.contains('operacao/clientes') || r.contains('operacao/infra-ia/growth-restaurante/clientes')) {
    return ['cliente_imob', 'cliente_restaurante'];
  }
  if (r.contains('financ') ||
      r.contains('carteira') ||
      r.contains('transac') ||
      r.contains('saida') ||
      r.contains('planner-financeiro')) {
    return ['saida', 'entrada'];
  }
  if (r.contains('revisao')) return ['fechamento_dia'];
  if (r.contains('dias') ||
      r.contains('checkin') ||
      r.contains('rotina') ||
      r.contains('hoje')) {
    return ['checkin_dia', 'fechamento_dia'];
  }
  if (r.contains('habito') || r.contains('vicio') || r.contains('antihabito')) {
    return ['antihabito', 'habito', 'checkin_dia'];
  }
  if (r.contains('tarefa') || r.contains('kanban') || r.contains('todo')) {
    return ['tarefa', 'plano', 'antihabito'];
  }
  if (r.contains('planner') &&
      !r.contains('planner-financeiro') &&
      !r.contains('metas-planner')) {
    return ['plano', 'tarefa', 'meta'];
  }
  if (r.contains('capsula')) return ['capsula'];
  if (r.contains('visao') || r.contains('visoe') || r.contains('sonho')) {
    return ['visao', 'meta', 'id'];
  }
  if (r.contains('meta') || r.contains('objetivo')) {
    return ['meta', 'plano', 'tarefa'];
  }
  if (r.contains('identidade') || r.contains('id') || r.contains('perfil')) {
    return ['id_reconhecimento', 'id_padrao', 'id_principios', 'id_traco', 'id', 'meta', 'habito'];
  }
  if (r.contains('biblioteca') || r.contains('livro')) {
    return ['livro', 'habilidade', 'ideia'];
  }
  if (r.contains('cursos')) return ['curso', 'habilidade'];
  if (r.contains('fontes')) return ['fonte', 'pesquisa', 'habilidade'];
  if (r.contains('pesquisas')) return ['pesquisa', 'fonte', 'habilidade'];
  if (r.contains('aba=8') || (r.contains('mercado') && !r.contains('cerebro'))) {
    return ['business_market', 'business_niche'];
  }
  if (r.contains('business') || r.contains('infra') || r.contains('modulo') || r.contains('ferramenta') || r.contains('servidor') || r.contains('estrateg') || r.contains('oferta')) {
    return ['business_market', 'business_niche', 'business_infra', 'business_module', 'business_server', 'business_tool', 'business_strategy', 'business_offer'];
  }
  if (r.contains('mapa') || r.contains('mindmap') || r.contains('cerebro')) {
    return ['habilidade', 'curso', 'pesquisa', 'mapa_mental', 'ideia'];
  }
  // Padrão (Zona de Alinhamento / Dashboard):
  return ['visao', 'checkin_dia', 'fechamento_dia'];
}

/// Parser NLP de captura rápida por texto do input do Tri
_ComandoReconhecido? _analisarComandoRapido(
  String texto, {
  String imobNome = 'ImobGrowth',
  String grillNome = 'Growth Restaurante',
}) {
  var t = texto.trim();
  if (t.isEmpty) return null;
  t = t.replaceFirst(
    RegExp(
      r'^(?:oi[,!]?\s+)?(?:(?:eu\s+)?(?:quero|preciso|gostaria de)|pode(?: me ajudar a)?)\s+',
      caseSensitive: false,
    ),
    '',
  );
  t = t.replaceFirst(
    RegExp(
      r'^(criar|cadastrar|adicionar|registrar)\s+(?:um|uma)\s+',
      caseSensitive: false,
    ),
    'criar ',
  );
  t = t.replaceFirst(
    RegExp(
      r'^(?:criar|cadastrar|adicionar|registrar)\s+',
      caseSensitive: false,
    ),
    '',
  );
  final ideia = RegExp(
    r'^(?:ideia|nota|anote)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (ideia != null) {
    final conteudo = ideia.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'ideia',
      preset: {if (conteudo.isNotEmpty) 'texto': conteudo},
      mensagemTri: '💡 Vamos guardar essa ideia no Segundo Cérebro.',
    );
  }

  // Novos clientes das infras: o TRI é o único caminho de cadastro. Exige verbo/"novo"/"cliente" no
  // começo do texto original, para "restaurante 45 reais" continuar sendo um gasto.
  final pedidoDeCliente = RegExp(
    r'^(?:oi[,!]?\s+)?(?:(?:eu\s+)?(?:quero|preciso|gostaria de)\s+)?(?:(?:criar|cadastrar|adicionar|registrar|novo|nova|cliente)\b)',
    caseSensitive: false,
  ).hasMatch(texto.trim());
  // O nome salvo da infra (Marca) também vale como comando, além das palavras de sempre.
  String nomeRegex(String nome) => nome.trim().split(RegExp(r'\s+')).map(RegExp.escape).join(r'\s+');
  final altImob = imobNome.trim().isEmpty ? '' : '${nomeRegex(imobNome)}|';
  final altGrill = grillNome.trim().isEmpty ? '' : '${nomeRegex(grillNome)}|';
  final clienteImob = !pedidoDeCliente ? null : RegExp(
    '^(?:(?:novo|nova)\\s+)?(?:cliente\\s+)?(?:$altImob'
    r'imobgrowth|imob|corretor(?:a)?|imobili[aá]ria)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (clienteImob != null) {
    final nome = clienteImob.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'cliente_imob',
      preset: {if (nome.isNotEmpty) 'nome': nome},
      mensagemTri: '🏠 Vamos cadastrar este cliente no $imobNome:',
    );
  }

  final clienteRestaurante = !pedidoDeCliente ? null : RegExp(
    '^(?:(?:novo|nova)\\s+)?(?:cliente\\s+)?(?:$altGrill'
    r'growth\s+restaurante|grillflow|restaurante|churrascaria|espetaria|lanchonete|hamburgueria|pizzaria)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (clienteRestaurante != null) {
    final nome = clienteRestaurante.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'cliente_restaurante',
      preset: {if (nome.isNotEmpty) 'nome': nome},
      mensagemTri: '🍽️ Vamos cadastrar este restaurante no $grillNome:',
    );
  }

  final businessInfra = RegExp(
    r'^(?:(?:criar|nova|adicionar|cadastrar|estruturar)\s+)?(?:infraestrutura|infra|stack)(?:\s+(?:de\s+ia|ia))?\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (businessInfra != null) {
    final nome = businessInfra.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_infra',
      preset: {if (nome.isNotEmpty) 'name': nome},
      mensagemTri: '⚡ Vamos estruturar essa nova infraestrutura de IA:',
    );
  }

  final businessModule = RegExp(
    r'^(?:(?:criar|novo|adicionar|cadastrar)\s+)?(?:m[oó]dulo|componente)(?:\s+(?:de\s+ia|ia))?\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (businessModule != null) {
    final nome = businessModule.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_module',
      preset: {if (nome.isNotEmpty) 'name': nome},
      mensagemTri: '🧩 Vamos cadastrar este novo módulo reutilizável no Banco:',
    );
  }

  final businessAgent = RegExp(
    r'^(?:(?:criar|novo|adicionar|cadastrar)\s+)?(?:agente|assistente)(?:\s+(?:de\s+)?ia)?\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (businessAgent != null) {
    final nome = businessAgent.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_agent',
      preset: {if (nome.isNotEmpty) 'name': nome},
      mensagemTri: '🤖 Vamos configurar este agente de IA pelo fluxo certo:',
    );
  }

  final businessServer = RegExp(
    r'^(?:(?:criar|novo|adicionar|cadastrar)\s+)?(?:servidor|vps|host|hospedagem)(?:\s+(?:de\s+ia|ia|dedicado|cloud))?\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (businessServer != null) {
    final nome = businessServer.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_server',
      preset: {if (nome.isNotEmpty) 'name': nome},
      mensagemTri: '🖥️ Vamos cadastrar o servidor e seu custo mensal:',
    );
  }

  final businessTool = RegExp(
    r'^(?:(?:criar|nova|adicionar|cadastrar)\s+)?(?:ferramenta|tool)(?:\s+(?:de\s+ia|ia))?\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (businessTool != null) {
    final nome = businessTool.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_tool',
      preset: {if (nome.isNotEmpty) 'name': nome},
      mensagemTri: '🛠️ Vamos cadastrar a ferramenta e seu preço:',
    );
  }

  final businessStrategy = RegExp(
    r'^(?:(?:criar|novo|adicionar|cadastrar|estruturar)\s+)?(?:mapa\s+estrat[eé]gico|estrat[eé]gia)(?:\s+(?:de\s+neg[oó]cio|neg[oó]cio))?\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (businessStrategy != null) {
    final nome = businessStrategy.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_strategy',
      preset: {if (nome.isNotEmpty) 'name': nome},
      mensagemTri: '🗺️ Vamos desenhar o mapa estratégico completo do seu negócio:',
    );
  }

  final businessOffer = RegExp(
    r'^(?:(?:criar|nova|adicionar|cadastrar)\s+)?(?:oferta)(?:\s+(?:de\s+ia|ia|irresist[ií]vel))?\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (businessOffer != null) {
    final nome = businessOffer.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_offer',
      preset: {if (nome.isNotEmpty) 'name': nome},
      mensagemTri: '💎 Vamos criar essa oferta separada e precificada:',
    );
  }

  final idReconhecimento = RegExp(
    r'^(?:(?:definir|atualizar|responder|novo|nova|criar|adicionar|cadastrar)\s+)?(?:autoimagem|reconhecimento|desejo de reconhecimento|como quero ser visto)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (idReconhecimento != null) {
    final txt = idReconhecimento.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'id_reconhecimento',
      preset: {if (txt.isNotEmpty) 'reconhecimento': txt},
      mensagemTri: '👀 Vamos alinhar sua autoimagem e como você quer ser visto pelo mundo:',
    );
  }

  final idPadrao = RegExp(
    r'^(?:(?:definir|novo|adicionar|cadastrar|criar)\s+)?(?:padr[aã]o\s+inquestion[aá]vel|padr[aã]o|padrao)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (idPadrao != null) {
    final txt = idPadrao.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'id_padrao',
      preset: {if (txt.isNotEmpty) 'texto': txt},
      mensagemTri: '💎 Vamos definir esse padrão inquestionável para o seu ID:',
    );
  }

  final idPrincipio = RegExp(
    r'^(?:(?:definir|novo|nova|adicionar|cadastrar|criar)\s+)?(?:princ[ií]pio\s+guia|princ[ií]pio|cren[cç]a|modelo\s+mental|filosofia)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (idPrincipio != null) {
    final txt = idPrincipio.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'id_principios',
      preset: {if (txt.isNotEmpty) 'texto': txt},
      mensagemTri: '✨ Vamos registrar seus princípios guia e modelos mentais:',
    );
  }

  final idTraco = RegExp(
    r'^(?:(?:definir|novo|adicionar|cadastrar|criar)\s+)?(?:tra[cç]o\s+de\s+car[aá]ter|tra[cç]o)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (idTraco != null) {
    final txt = idTraco.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'id_traco',
      preset: {if (txt.isNotEmpty) 'texto': txt},
      mensagemTri: '🧬 Vamos registrar esse traço de caráter para o seu ID:',
    );
  }

  final aprender = RegExp(
    r'^(?:aprender|desenvolver)\s+(.+)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (aprender != null) {
    return _ComandoReconhecido(
      fluxo: 'habilidade',
      preset: {'nome': aprender.group(1)!.trim()},
      mensagemTri:
          '🧠 Vamos transformar esse aprendizado em uma habilidade para desenvolver.',
    );
  }

  final estudo = RegExp(
    r'^(?:(?:criar|novo|nova|adicionar|cadastrar)\s+)?(curso|pesquisa)\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (estudo != null) {
    final fluxo = estudo.group(1)!.toLowerCase();
    final titulo = estudo
        .group(2)!
        .trim()
        .replaceFirst(RegExp(r'^(?:de|sobre)\s+', caseSensitive: false), '');
    return _ComandoReconhecido(
      fluxo: fluxo,
      preset: {if (titulo.isNotEmpty) 'titulo': titulo},
      mensagemTri:
          'Vamos cadastrar ${fluxo == 'curso' ? 'seu curso' : 'sua pesquisa'}.',
    );
  }

  final habilidade = RegExp(
    r'^(?:(?:criar|nova|adicionar|cadastrar)\s+)?habilidade\b\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  ).firstMatch(t);
  if (habilidade != null) {
    final nome = habilidade.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'habilidade',
      preset: {if (nome.isNotEmpty) 'nome': nome},
      mensagemTri: '🧠 Vamos criar sua habilidade.',
    );
  }

  // 1. Saída / Gasto (ex: "gastei 50 almoço", "paguei 35 uber", "saida 120 mercado", "comprei remedio 45")
  final regSaida = RegExp(
    r'^(?:gastei|gasto|paguei|saida|saída|comprei)\b\s*(?:r\$)?\s*(\d+(?:[.,]\d{1,2})?)\s*(?:reais)?\s*(?:com|no|na|em|de|do|da)?\s*(.*)$',
    caseSensitive: false,
  );
  var m = regSaida.firstMatch(t);
  if (m != null) {
    final vStr = m.group(1)!.replaceAll(',', '.');
    final val = double.tryParse(vStr) ?? 0.0;
    final descRaw = m.group(2)?.trim() ?? '';
    final desc = descRaw.isEmpty
        ? 'Gasto rápido'
        : descRaw[0].toUpperCase() + descRaw.substring(1);
    final cat = _adivinharCategoria(desc);
    return _ComandoReconhecido(
      fluxo: 'saida',
      preset: {
        'descricao': desc,
        'valor': val,
        'categoria': cat,
        'recorrencia': 'unica',
        'parcelado': 'nao',
        'venc': _iso(DateTime.now()),
        'pago': 'sim',
      },
      mensagemTri:
          '💸 Saída detectada: R\$ ${val.toStringAsFixed(2)} ($desc · $cat). Confira os dados e confirme:',
    );
  }

  // 1b. Gasto invertido: "comprei remedio 45" ou "paguei luz 120"
  final regComprei = RegExp(
    r'^(?:comprei|paguei)\s+(.+?)\s+(?:por\s+)?(?:r\$)?\s*(\d+(?:[.,]\d{1,2})?)\s*(?:reais)?$',
    caseSensitive: false,
  );
  m = regComprei.firstMatch(t);
  if (m != null) {
    final descRaw = m.group(1)!.trim();
    final vStr = m.group(2)!.replaceAll(',', '.');
    final val = double.tryParse(vStr) ?? 0.0;
    final desc = descRaw.isEmpty
        ? 'Gasto rápido'
        : descRaw[0].toUpperCase() + descRaw.substring(1);
    final cat = _adivinharCategoria(desc);
    return _ComandoReconhecido(
      fluxo: 'saida',
      preset: {
        'descricao': desc,
        'valor': val,
        'categoria': cat,
        'recorrencia': 'unica',
        'parcelado': 'nao',
        'venc': _iso(DateTime.now()),
        'pago': 'sim',
      },
      mensagemTri:
          '💸 Saída detectada: R\$ ${val.toStringAsFixed(2)} ($desc · $cat). Confira os dados e confirme:',
    );
  }

  // 2. Entrada / Ganho (ex: "recebi 1500 freela", "ganhei 200 pix", "entrada 4000 salario")
  final regEntrada = RegExp(
    r'^(?:recebi|ganhei|entrada|recebimento)\b\s*(?:r\$)?\s*(\d+(?:[.,]\d{1,2})?)\s*(?:reais)?\s*(?:com|no|na|em|de|do|da)?\s*(.*)$',
    caseSensitive: false,
  );
  m = regEntrada.firstMatch(t);
  if (m != null) {
    final vStr = m.group(1)!.replaceAll(',', '.');
    final val = double.tryParse(vStr) ?? 0.0;
    final descRaw = m.group(2)?.trim() ?? '';
    final desc = descRaw.isEmpty
        ? 'Entrada rápida'
        : descRaw[0].toUpperCase() + descRaw.substring(1);
    final cat = desc.toLowerCase().contains('freela')
        ? 'Freelance / Extra'
        : (desc.toLowerCase().contains('salari')
              ? 'Salário'
              : (desc.toLowerCase().contains('venda')
                    ? 'Vendas / Negócio'
                    : 'Outros'));
    return _ComandoReconhecido(
      fluxo: 'entrada',
      preset: {
        'descricao': desc,
        'valor': val,
        'categoria': cat,
        'recorrencia': 'unica',
        'recebido': 'sim',
        'data': 'hoje',
      },
      mensagemTri:
          '💵 Entrada detectada: R\$ ${val.toStringAsFixed(2)} ($desc). Confira os dados e confirme:',
    );
  }

  // 3. Hidratação (ex: "bebi 3 garrafas", "tomei 2 garrafas", "4 garrafas de agua")
  final regAgua = RegExp(
    r'(?:bebi|tomei|beber|^)\s*(\d+)\s*(?:garrafas?)(?:\s+d[e\x27]?[aá]gua)?',
    caseSensitive: false,
  );
  m = regAgua.firstMatch(t);
  if (m != null) {
    final garrafas = int.tryParse(m.group(1)!) ?? 1;
    if (garrafas < 1 || garrafas > 40) return null;
    return _ComandoReconhecido(
      fluxo: 'agua',
      preset: {'quantidade': garrafas},
      mensagemTri: '💧 Adicionar $garrafas garrafa(s) ao dia. Confira e salve:',
    );
  }

  // 4. Sono (ex: "dormi 8 horas", "sono de 7.5h", "dormi 6h")
  final regSono = RegExp(
    r'(?:dormi|sono\s+de)\s+(\d+(?:[.,]\d+)?)\s*(?:h|horas?)',
    caseSensitive: false,
  );
  m = regSono.firstMatch(t);
  if (m != null) {
    final horas = double.tryParse(m.group(1)!.replaceAll(',', '.')) ?? 7.0;
    return _ComandoReconhecido(
      fluxo: 'checkin_dia',
      preset: {'horasSono': horas},
      mensagemTri:
          '🌙 $horas horas de sono anotadas! Vamos continuar o check-in do dia:',
    );
  }

  // 5. Treino (ex: "treinei hoje", "fiz treino", "treino feito", "treino pago")
  final regTreino = RegExp(
    r'^(?:treinei(?:\s+hoje)?|fiz\s+treino|treino\s+(?:pago|feito)|fui\s+treinar)$',
    caseSensitive: false,
  );
  if (regTreino.hasMatch(t)) {
    return _ComandoReconhecido(
      fluxo: 'treino',
      preset: const {},
      mensagemTri: '🏋️ Vamos registrar a atividade e o tempo do treino:',
    );
  }

  // 6. Anti-Hábito / Resistência (ex: "resisti fumar", "resisti doce hoje", "dia limpo refrigerante")
  final regResisti = RegExp(
    r'^(?:resisti(?:\s+ao|\s+a|\s+ao\s+v[ií]cio|\s+de)?|dia\s+limpo(?:\s+de)?|venci(?:\s+a\s+vontade\s+de)?)\s+(.+)$',
    caseSensitive: false,
  );
  m = regResisti.firstMatch(t);
  if (m != null) {
    final vicio = m.group(1)!.trim();
    final vicioFormatado = vicio[0].toUpperCase() + vicio.substring(1);
    return _ComandoReconhecido(
      fluxo: 'antihabito',
      preset: {'titulo': vicioFormatado},
      mensagemTri:
          '🛡️ Vitória extraordinária! Cada tentação superada constrói a sua nova identidade. Vamos formalizar esse anti-hábito:',
    );
  }

  // 6b. Cadastro explícito de anti-hábito (ex: "antihabito procrastinar", "mau habito dormir tarde")
  final regAntiHabito = RegExp(
    r'^(?:antihabito|anti-h[aá]bito|mau\s+h[aá]bito|v[ií]cio)\s+(.+)$',
    caseSensitive: false,
  );
  m = regAntiHabito.firstMatch(t);
  if (m != null) {
    final vicio = m.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'antihabito',
      preset: {'titulo': vicio[0].toUpperCase() + vicio.substring(1)},
      mensagemTri:
          '🛡️ Vamos configurar esse anti-hábito para proteger a sua rotina:',
    );
  }

  // 7. Tarefas (ex: "tarefa comprar passagem", "fazer ligar para o medico", "lembrar de renovar cnh")
  final regTarefa = RegExp(
    r'^(?:tarefa|fazer|lembrar(?:\s+de)?)\s+(.+)$',
    caseSensitive: false,
  );
  m = regTarefa.firstMatch(t);
  if (m != null) {
    final desc = m.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'tarefa',
      preset: {
        'titulo': desc[0].toUpperCase() + desc.substring(1),
        'impacto': 'alta',
      },
      mensagemTri:
          '⚔️ Tarefa identificada! Vamos detalhar ou confirmar essa prioridade:',
    );
  }

  // 8. Novo Hábito (ex: "habito ler 15 paginas", "novo habito meditar")
  final regHabito = RegExp(
    r'^(?:novo\s+h[aá]bito|h[aá]bito|habito)\s+(.+)$',
    caseSensitive: false,
  );
  m = regHabito.firstMatch(t);
  if (m != null) {
    final desc = m.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'habito',
      preset: {'titulo': desc[0].toUpperCase() + desc.substring(1)},
      mensagemTri:
          '🔁 Excelente! Vamos configurar os detalhes deste novo hábito:',
    );
  }

  // 9. Meta Anual (ex: "meta juntar 10k", "nova meta perder 5kg")
  final regMeta = RegExp(
    r'^(?:nova\s+meta|meta)\s+(.+)$',
    caseSensitive: false,
  );
  m = regMeta.firstMatch(t);
  if (m != null) {
    final desc = m.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'meta',
      preset: {'titulo': desc[0].toUpperCase() + desc.substring(1)},
      mensagemTri: '🎯 Grande meta! Vamos estruturá-la no seu alinhamento:',
    );
  }

  // 9b. Nova Visão / Grande Sonho (ex: "nova visão: Civic G10", "visão casa moderna", "grande sonho morar na praia", "minha visão de futuro")
  if (RegExp(
    r'^(?:minha\s+vis[aã]o(?:\s+de\s+futuro)?|nova\s+vis[aã]o|criar\s+vis[aã]o|vis[aã]o|vision\s+board|grande\s+sonho)$',
    caseSensitive: false,
  ).hasMatch(t)) {
    return const _ComandoReconhecido(
      fluxo: 'visao',
      preset: {},
      mensagemTri: '✨ Vamos cadastrar uma nova visão no seu Vision Board:',
    );
  }
  final regVisao = RegExp(
    r'^(?:nova\s+vis[aã]o|criar\s+vis[aã]o|vis[aã]o|grande\s+sonho|sonho)\b\s*[:\-]?\s*(.+)$',
    caseSensitive: false,
  );
  m = regVisao.firstMatch(t);
  if (m != null) {
    final desc = m.group(1)!.trim();
    final isSonho = RegExp(r'sonho', caseSensitive: false).hasMatch(t);
    return _ComandoReconhecido(
      fluxo: 'visao',
      preset: {
        if (desc.isNotEmpty) 'titulo': desc[0].toUpperCase() + desc.substring(1),
        if (isSonho) 'tipo': 'grande_sonho',
      },
      mensagemTri: '✨ Visão identificada! Vamos estruturá-la no seu Vision Board:',
    );
  }

  if (RegExp(
    r'^(?:fechar|fechamento|encerrar)(?:\s+(?:o\s+)?dia)?$',
    caseSensitive: false,
  ).hasMatch(t)) {
    return const _ComandoReconhecido(
      fluxo: 'fechamento_dia',
      preset: {},
      mensagemTri: 'Vamos fechar o dia juntos. 🌙',
    );
  }

  // 10. Check-in do dia gatilho direto (ex: "checkin", "check-in", "meu dia", "rotina de hoje")
  if (RegExp(
    r'^(?:checkin|check-in|meu\s+dia|rotina(?:\s+de\s+hoje)?)$',
    caseSensitive: false,
  ).hasMatch(t)) {
    return _ComandoReconhecido(
      fluxo: 'checkin_dia',
      preset: {},
      mensagemTri: '📅 Vamos fazer o seu check-in diário:',
    );
  }

  // 11. Novo Mercado (ex: "mercado saude", "mercado fitness")
  final regMercado = RegExp(
    r'^(?:mercado|segmento)\s+(.+)$',
    caseSensitive: false,
  );
  m = regMercado.firstMatch(t);
  if (m != null) {
    final nome = m.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_market',
      preset: {'name': nome[0].toUpperCase() + nome.substring(1)},
      mensagemTri: '🌐 Mercado identificado! Vamos mapear este mercado no Triforce Business:',
    );
  }

  // 12. Novo Nicho (ex: "nicho barbearias", "nicho crossfit")
  final regNicho = RegExp(
    r'^(?:nicho)\s+(.+)$',
    caseSensitive: false,
  );
  m = regNicho.firstMatch(t);
  if (m != null) {
    final nome = m.group(1)!.trim();
    return _ComandoReconhecido(
      fluxo: 'business_niche',
      preset: {'name': nome[0].toUpperCase() + nome.substring(1)},
      mensagemTri: '🎯 Nicho identificado! Vamos estruturar este nicho no Triforce Business:',
    );
  }

  // 13. Nova Fonte de Inspiração (ex: "nova fonte", "nova fonte: Kelvin Cleto", "adicionar fonte")
  final regFonte = RegExp(
    r'^(?:nova\s+fonte|adicionar\s+fonte|cadastrar\s+fonte|fonte)(?:\s*[:\-]\s*(.+))?$',
    caseSensitive: false,
  );
  m = regFonte.firstMatch(t);
  if (m != null) {
    final nome = m.group(1)?.trim();
    return _ComandoReconhecido(
      fluxo: 'fonte',
      preset: {if (nome != null && nome.isNotEmpty) 'nome': nome},
      mensagemTri: '✨ Vamos cadastrar essa nova Fonte de Inspiração!',
    );
  }

  return null;
}
