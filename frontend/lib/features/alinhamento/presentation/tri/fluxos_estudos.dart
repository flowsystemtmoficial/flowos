part of '../assistente_bot.dart';

String? _validarLinkEstudo(String texto, _R _) {
  final uri = Uri.tryParse(texto.trim());
  if (uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty) {
    return null;
  }
  return 'Use um link completo, começando com https:// ou http://.';
}

Map<String, _Fluxo> _fluxosEstudos() => {
  'livro': _Fluxo(
    chave: 'livro',
    emoji: '📚',
    titulo: 'Novo livro',
    sub: 'Adicionar livro à Biblioteca do Segundo Cérebro',
    intro: 'Vamos adicionar um livro na sua Biblioteca de Livros. Você pode pular os dados opcionais.',
    passos: [
      _Passo('titulo', (_) => 'Qual é o título do livro?', _Tipo.texto),
      _Passo(
        'autor',
        (_) => 'Quem é o autor do livro?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'camadaAprendizado',
        (_) => 'Qual é a camada de aprendizado deste livro?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('Estratégia', '♟️ Estratégia'),
          _Opcao('Negócios', '🚀 Negócios & Vendas'),
          _Opcao('Mentalidade', '🧠 Mentalidade & Filosofia'),
          _Opcao('Técnica', '🛠️ Técnica & Execução'),
          _Opcao('Fundamento', '🏛️ Fundamento'),
          _Opcao('Inspiração', '✨ Inspiração'),
        ],
      ),
      _Passo(
        'status',
        (_) => 'Como está a leitura deste livro?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('quero_ler', '📌 Quero ler'),
          _Opcao('lendo', '📖 Lendo agora'),
          _Opcao('lido', '✅ Já li'),
        ],
      ),
      _Passo(
        'conta',
        (_) => 'Onde está esse livro? (Ex: Amazon Principal, Amazon Conta 2, Físico, PDF...)',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const [
          'Amazon (Conta Principal)',
          'Amazon (Conta 2)',
          'Kindle Unlimited',
          'Audible',
          'Livro Físico',
          'PDF / Digital',
        ],
      ),
      _Passo(
        'anoLeitura',
        (_) => 'Para qual ano alvo é essa leitura?',
        _Tipo.escolha,
        opcoes: (_) => const [
          _Opcao('2026', '📅 Meta 2026'),
          _Opcao('2027', '🎯 Meta 2027'),
          _Opcao('2028', '🚀 Meta 2028'),
        ],
      ),
      _Passo(
        'totalPaginas',
        (_) => 'Quantas páginas tem o livro?',
        _Tipo.numero,
        opcional: true,
        validar: (v, _) =>
            int.tryParse(v.trim()) != null && int.parse(v.trim()) > 0
            ? null
            : 'Informe um número inteiro maior que zero.',
      ),
    ],
    resumo: (r) => [
      '📚 ${r['titulo']}',
      if (r['autor'] != null) 'Autor: ${r['autor']}',
      if (r['conta'] != null) 'Onde está: ${r['conta']}',
      if (r['anoLeitura'] != null) 'Ano alvo: ${r['anoLeitura']}',
      if (r['camadaAprendizado'] != null) 'Camada: ${r['camadaAprendizado']}',
      'Status: ${r['status'] == 'lido' ? 'Lido' : r['status'] == 'lendo' ? 'Lendo' : 'Quero ler'}',
      if (r['totalPaginas'] != null) 'Páginas: ${r['totalPaginas']}',
    ],
    criar: (ref, r) async {
      final totalPaginas = r['totalPaginas'] is int
          ? r['totalPaginas'] as int
          : int.tryParse('${r['totalPaginas'] ?? ''}');
      final anoLeitura = r['anoLeitura'] is int
          ? r['anoLeitura'] as int
          : int.tryParse('${r['anoLeitura'] ?? ''}');
      final livroId = await ref
          .read(cerebro.cerebroRepositoryProvider)
          .createLivro({
            'titulo': r['titulo'],
            if (r['autor'] != null) 'autor': r['autor'],
            if (r['conta'] != null) 'conta': r['conta'],
            if (anoLeitura != null) 'anoLeitura': anoLeitura,
            'camadaAprendizado': r['camadaAprendizado'] ?? 'Estratégia',
            'status': r['status'] ?? 'quero_ler',
            if (totalPaginas != null) 'totalPaginas': totalPaginas,
          });
      ref.invalidate(cerebro.bibliotecaProvider);
      return _Resultado(
        '📚 Livro adicionado à Biblioteca!',
        rota: '/cerebro/biblioteca/$livroId',
        rotuloRota: 'Ver livro',
      );
    },
  ),
  'curso': _Fluxo(
    chave: 'curso',
    emoji: '🎓',
    titulo: 'Novo curso',
    sub: 'Organizar aulas e acompanhar seus estudos',
    intro: 'Vamos cadastrar seu curso. Você pode pular os dados opcionais.',
    passos: [
      _Passo('titulo', (_) => 'Qual é o nome do curso?', _Tipo.texto),
      _Passo(
        'criador',
        (_) => 'Quem criou ou ministra esse curso?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'plataforma',
        (_) => 'Em qual plataforma você estuda?',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'link',
        (_) => 'Qual é o link do curso?',
        _Tipo.texto,
        opcional: true,
        validar: _validarLinkEstudo,
      ),
      _Passo(
        'status',
        (_) => 'Como está seu estudo desse curso?',
        _Tipo.escolha,
        opcoes: (_) => [
          for (final s in StatusCurso.values)
            _Opcao(s.api, '${s.emoji} ${s.label}'),
        ],
      ),
      _Passo(
        'totalAulas',
        (_) => 'Quantas aulas tem o curso?',
        _Tipo.numero,
        opcional: true,
        validar: (v, _) =>
            int.tryParse(v.trim()) != null && int.parse(v.trim()) > 0
            ? null
            : 'Informe um número inteiro maior que zero.',
      ),
      _Passo(
        'notas',
        (_) => 'Quer guardar alguma observação ou objetivo de estudo?',
        _Tipo.texto,
        opcional: true,
      ),
    ],
    resumo: (r) => [
      '🎓 ${r['titulo']}',
      'Status: ${StatusCurso.fromApi(r['status'] as String?).label}',
      if (r['criador'] != null) 'Criador: ${r['criador']}',
      if (r['plataforma'] != null) 'Plataforma: ${r['plataforma']}',
      if (r['link'] != null) 'Link: ${r['link']}',
      if (r['totalAulas'] != null) 'Aulas: ${r['totalAulas']}',
      if (r['notas'] != null) 'Observações: ${r['notas']}',
    ],
    criar: (ref, r) async {
      final curso = await ref
          .read(cerebro.cerebroRepositoryProvider)
          .salvarCurso({
            'titulo': r['titulo'],
            'criador': r['criador'] ?? '',
            'plataforma': r['plataforma'] ?? '',
            'link': r['link'] ?? '',
            'status': r['status'],
            'feito': r['status'] == 'concluido',
            'aulasAssistidas': r['status'] == 'concluido'
                ? r['totalAulas'] ?? 0
                : 0,
            'totalAulas': r['totalAulas'],
            'notas': r['notas'] ?? '',
          });
      ref.invalidate(cerebro.cursosProvider);
      ref.invalidate(habilidadesProvider);
      return _Resultado(
        '🎓 Curso cadastrado.',
        rota: '/cerebro/cursos/${curso.id}',
        rotuloRota: 'Ver curso',
      );
    },
  ),
  'pesquisa': _Fluxo(
    chave: 'pesquisa',
    emoji: '🔎',
    titulo: 'Nova pesquisa',
    sub: 'Guardar referências e descobertas',
    intro: 'Vamos organizar sua pesquisa. Você pode pular os dados opcionais.',
    passos: [
      _Passo(
        'titulo',
        (_) => 'Qual é o título ou assunto da pesquisa?',
        _Tipo.texto,
      ),
      _Passo(
        'tipo',
        (_) => 'Que tipo de material você vai pesquisar?',
        _Tipo.escolha,
        opcoes: (_) => [
          for (final t in kTiposPesquisa) _Opcao(t.$1, '${t.$3} ${t.$2}'),
        ],
      ),
      _Passo(
        'link',
        (_) => 'Qual é o link da referência?',
        _Tipo.texto,
        opcional: true,
        validar: _validarLinkEstudo,
      ),
      _Passo(
        'status',
        (_) => 'Em qual etapa está essa pesquisa?',
        _Tipo.escolha,
        opcoes: (_) => [
          for (final s in kStatusPesquisa) _Opcao(s.$1, '${s.$3} ${s.$2}'),
        ],
      ),
      _Passo(
        'notas',
        (_) => 'O que você quer descobrir ou guardar sobre esse assunto?',
        _Tipo.texto,
        opcional: true,
      ),
    ],
    resumo: (r) => [
      '🔎 ${r['titulo']}',
      'Tipo: ${kTiposPesquisa.where((t) => t.$1 == r['tipo']).first.$2}',
      'Status: ${kStatusPesquisa.where((s) => s.$1 == r['status']).first.$2}',
      if (r['link'] != null) 'Link: ${r['link']}',
      if (r['notas'] != null) 'Notas: ${r['notas']}',
    ],
    criar: (ref, r) async {
      await ref.read(cerebro.cerebroRepositoryProvider).salvarPesquisa({
        'titulo': r['titulo'],
        'tipo': r['tipo'],
        'link': r['link'] ?? '',
        'status': r['status'],
        'consumido': r['status'] == 'consumida' || r['status'] == 'aplicada',
        'notas': r['notas'] ?? '',
      });
      ref.invalidate(cerebro.pesquisasProvider);
      ref.invalidate(habilidadesProvider);
      return const _Resultado(
        '🔎 Pesquisa cadastrada.',
        rota: '/cerebro/pesquisas',
        rotuloRota: 'Ver pesquisas',
      );
    },
  ),
  'fonte': _Fluxo(
    chave: 'fonte',
    emoji: '✨',
    titulo: 'Nova fonte',
    sub: 'Cadastrar canal do YouTube, podcast, autor ou perfil inspirador',
    intro: 'Vamos adicionar uma nova Fonte de Inspiração. Se for YouTube, os vídeos serão sincronizados automaticamente!',
    passos: [
      _Passo('nome', (_) => 'Qual é o nome da fonte (canal, pessoa ou autor)?', _Tipo.texto),
      _Passo(
        'redeSocial',
        (_) => 'Qual é a rede ou formato principal?',
        _Tipo.escolha,
        opcoes: (_) => [
          for (final r in kRedes) _Opcao(r.$1, r.$2),
        ],
      ),
      _Passo(
        'link',
        (_) => 'Qual é o link do canal, perfil ou podcast? (ex: https://www.youtube.com/@...)',
        _Tipo.texto,
        opcional: true,
        validar: _validarLinkEstudo,
      ),
      _Passo(
        'categoria',
        (_) => 'Qual é a categoria? (ex: Infraestrutura de IA, Negócios, Saúde...)',
        _Tipo.texto,
        opcional: true,
      ),
      _Passo(
        'inspiracao',
        (_) => 'Qual o nível de inspiração de 1 a 5?',
        _Tipo.escolha,
        opcional: true,
        opcoes: (_) => const [
          _Opcao('5', '⭐⭐⭐⭐⭐ (5)'),
          _Opcao('4', '⭐⭐⭐⭐ (4)'),
          _Opcao('3', '⭐⭐⭐ (3)'),
          _Opcao('2', '⭐⭐ (2)'),
          _Opcao('1', '⭐ (1)'),
        ],
      ),
      _Passo(
        'notas',
        (_) => 'Por que vale a pena acompanhar essa fonte?',
        _Tipo.texto,
        opcional: true,
      ),
    ],
    resumo: (r) => [
      '✨ ${r['nome']}',
      if (r['redeSocial'] != null) 'Rede: ${rotulo(kRedes, r['redeSocial'] as String?)}',
      if (r['link'] != null) 'Link: ${r['link']}',
      if (r['categoria'] != null) 'Categoria: ${r['categoria']}',
      if (r['inspiracao'] != null) 'Inspiração: ${r['inspiracao']}/5',
      if (r['notas'] != null) 'Notas: ${r['notas']}',
    ],
    criar: (ref, r) async {
      await ref.read(cerebro.cerebroRepositoryProvider).salvarFonte({
        'nome': r['nome'],
        'redeSocial': r['redeSocial'],
        if (r['link'] != null) 'link': r['link'],
        if (r['categoria'] != null) 'categoria': r['categoria'],
        if (r['inspiracao'] != null) 'inspiracao': int.tryParse('${r['inspiracao']}'),
        if (r['notas'] != null) 'notas': r['notas'],
      });
      ref.invalidate(cerebro.fontesProvider);
      ref.invalidate(lembretesProvider);
      return const _Resultado(
        '✨ Fonte cadastrada com sucesso!',
        rota: '/cerebro/fontes',
        rotuloRota: 'Ver fontes',
      );
    },
  ),
};
