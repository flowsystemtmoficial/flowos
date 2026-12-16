/// Prompts de IA do Brand Studio: logo (imagem) e vídeo de fundo da tela de login.
/// O texto é copiado e colado numa IA externa (gerador de imagem / de vídeo).
library;

String _line(String label, String v) => v.trim().isEmpty ? '' : '- $label: ${v.trim()}\n';

String _hex(String hex) {
  final h = hex.trim().replaceAll('#', '').toUpperCase();
  return h.length == 6 ? '#$h' : '';
}

/// Prompt para gerar a LOGO (e o favicon) da infraestrutura/app.
String buildBrandLogoPrompt({
  required String name,
  String subtitle = '',
  String primaryHex = '',
  String segment = '',
  String extraContext = '',
}) {
  final color = _hex(primaryHex);
  return '''Você é um designer de identidade visual sênior, especialista em logos para produtos digitais (SaaS e apps).

Crie a LOGO de "$name".

CONTEXTO
${_line('Nome', name)}${_line('O que é', subtitle)}${_line('Setor / público', segment)}${_line('Cor primária', color)}${extraContext.trim().isEmpty ? '' : '$extraContext\n'}
ENTREGA
- Um símbolo (ícone) simples e memorável, que funcione sozinho como favicon e como avatar do app.
- Opcional: versão com o nome "$name" ao lado do símbolo, em tipografia sans-serif moderna e legível.
- Formato quadrado 1:1, 1024x1024 px, fundo transparente (PNG) ou fundo sólido escuro se a IA não gerar transparência.

DIRETRIZES
- Estilo minimalista, geométrico e profissional, com poucas formas e traço limpo. Sem textos pequenos, sem degradês complexos, sem sombras pesadas.
- ${color.isEmpty ? 'Escolha uma cor principal forte e coerente com o setor.' : 'Use $color como cor principal; no máximo mais 1 cor de apoio.'}
- Precisa continuar legível em 32x32 px (favicon) e sobre fundo escuro (#0B0D12).
- A forma deve sugerir o setor sem clichês genéricos (sem globo, sem lâmpada, sem engrenagem).
- Não copie logos existentes nem use marcas registradas.

Gere 3 variações de símbolo e diga qual você recomenda e por quê.
''';
}

/// Prompt para gerar o VÍDEO de fundo (loop mudo) da tela de login.
String buildBrandLoginVideoPrompt({
  required String name,
  String subtitle = '',
  String primaryHex = '',
  String segment = '',
  String extraContext = '',
}) {
  final color = _hex(primaryHex);
  return '''Você é um diretor de arte e motion designer, especialista em vídeos de fundo para telas de login de apps SaaS.

Crie um VÍDEO CURTO EM LOOP para a tela de login de "$name".

CONTEXTO
${_line('Nome', name)}${_line('O que é', subtitle)}${_line('Setor / público', segment)}${_line('Cor de destaque', color)}${extraContext.trim().isEmpty ? '' : '$extraContext\n'}
ESPECIFICAÇÕES
- Duração: 6 a 10 segundos, com loop contínuo (o último quadro emenda com o primeiro, sem corte visível).
- Formato: MP4 (H.264), sem áudio, 1080p. Proporção 9:16 (vertical) ou 16:9, conforme a IA aceitar; prefira 16:9 para o painel de login no desktop.
- Câmera lenta e suave, movimento sutil e contínuo. Sem cortes bruscos, sem texto na tela, sem legendas, sem logos de terceiros.

DIREÇÃO DE ARTE
- Clima premium, tecnológico e escuro, com fundo próximo de #0B0D12 para o formulário de login ficar legível por cima.
- ${color.isEmpty ? 'Use uma cor de destaque única e coerente com o setor.' : 'Use $color como cor de destaque, em luzes e brilhos suaves.'}
- Cenas que remetam ao setor${segment.trim().isEmpty ? '' : ' ($segment)'}, em imagens abstratas ou cinematográficas, sem pessoas reconhecíveis.
- Pouco contraste e sem áreas muito claras, para não competir com os campos de login.

Entregue: (1) o prompt final em inglês, pronto para colar numa IA de vídeo (Veo, Runway, Kling, Sora ou similar); (2) uma versão alternativa com outro clima visual; (3) o storyboard em 3 a 4 quadros.
''';
}

/// Monta as linhas de contexto da infraestrutura (mecanismo, oferta, nicho, persona) para os prompts.
String buildBrandInfraContext({
  String mechanism = '',
  String offer = '',
  String focusNiche = '',
  String personaSummary = '',
}) =>
    _line('Mecanismo da infraestrutura', mechanism) +
    _line('Oferta', offer) +
    _line('Nicho em foco', focusNiche) +
    _line('Persona (cliente ideal)', personaSummary);
