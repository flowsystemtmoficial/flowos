part of '../assistente_bot.dart';

Map<String, _Fluxo> _fluxosId(Map<String, dynamic> d) {
  final identidades = _maps(d['identidades']);
  final habitos = _maps(d['habitos']);

  List<_Opcao> opcoesIds(_R r) {
    if (identidades.isEmpty) return const [_Opcao('novo', '➕ Criar Novo ID')];
    return [
      for (final i in identidades)
        _Opcao('${i['_id']}', '${i['icone'] ?? '👤'} ${i['titulo']}'),
    ];
  }

  String nomeDe(List<Map<String, dynamic>> l, dynamic id) =>
      l.firstWhere((x) => '${x['_id']}' == '$id', orElse: () => const {'titulo': '—'})['titulo']?.toString() ?? '—';

  String nomeId(dynamic id) {
    if (id == null) return '';
    return identidades
            .where((x) => x['_id'] == id)
            .map((x) => '${x['icone'] ?? '👤'} ${x['titulo']}')
            .firstOrNull ??
        'ID Selecionado';
  }

  return {
    // ── 👀 Desejos de Reconhecimento ──
    'id_reconhecimento': _Fluxo(
      chave: 'id_reconhecimento',
      emoji: '👀',
      titulo: 'Desejos de Reconhecimento',
      sub: 'Autoimagem & Percepção',
      intro: 'Vamos alinhar sua Autoimagem profunda e como você quer ser visto pelo mundo ao viver essa identidade.',
      passos: [
        _Passo(
          'identity',
          (_) => 'Para qual ID Pessoal você quer definir a autoimagem e reconhecimento?',
          _Tipo.escolha,
          mostrar: (r) => (r['identity'] as String? ?? '').isEmpty,
          opcoes: opcoesIds,
        ),
        _Passo(
          'autoimagem',
          (_) => '🪞 Autoimagem: Como você se vê sendo essa pessoa no seu íntimo?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Um construtor calmo e disciplinado que executa com constância',
            'Um líder que resolve problemas com simplicidade e gera liberdade',
            'Alguém focado que cuida da própria energia em primeiro lugar',
            'Uma referência técnica e estratégica que cumpre o que promete',
          ],
        ),
        _Passo(
          'reconhecimento',
          (_) => '👀 Desejo de Reconhecimento: Quero que as pessoas ao meu redor me vejam como…',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Alguém que cumpre rigorosamente o que promete',
            'Uma referência de qualidade, clareza e execução',
            'Um líder inspirador, justo e confiável',
            'Uma pessoa de padrão elevado e presença serena',
          ],
        ),
        _Passo(
          'nota_semana',
          (_) => 'Esta semana, você agiu assim? Dê uma nota de coerência (1 a 5):',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('1', '⭐ 1 - Pouco coerente'),
            _Opcao('2', '⭐⭐ 2 - Razoável'),
            _Opcao('3', '⭐⭐⭐ 3 - Bom'),
            _Opcao('4', '⭐⭐⭐⭐ 4 - Muito bom'),
            _Opcao('5', '⭐⭐⭐⭐⭐ 5 - Totalmente coerente'),
          ],
        ),
      ],
      resumo: (r) => [
        if (r['identity'] != null) 'ID: ${nomeId(r['identity'])}',
        if (r['autoimagem'] != null) '🪞 Autoimagem: ${r['autoimagem']}',
        if (r['reconhecimento'] != null) '👀 Como quer ser visto: ${r['reconhecimento']}',
        if (r['nota_semana'] != null) 'Nota desta semana: ${r['nota_semana']}/5',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final idId = '${r['identity']}';
        if (idId.isEmpty || idId == 'null') {
          return const _Resultado('Nenhum ID selecionado.', rota: '/alinhamento/ids', rotuloRota: 'Abrir IDs');
        }

        if (r['autoimagem'] != null && '${r['autoimagem']}'.trim().isNotEmpty) {
          await repo.salvarAutoimagem(idId, '${r['autoimagem']}'.trim());
        }

        if (r['reconhecimento'] != null && '${r['reconhecimento']}'.trim().isNotEmpty) {
          final itemId = await repo.addRegistroComId('item', {
            'secao': 'reconhecimento',
            'texto': '${r['reconhecimento']}'.trim(),
          }, identityId: idId);

          if (r['nota_semana'] != null) {
            final n = int.tryParse('${r['nota_semana']}');
            if (n != null && itemId != null && itemId.isNotEmpty) {
              await repo.avaliarReconhecimento(itemId, n);
            }
          }
        }

        invalidarIdPilares(ref, idId);
        return _Resultado(
          '👀 Autoimagem e desejos de reconhecimento atualizados com sucesso no ID!',
          rota: '/alinhamento/ids/$idId',
          rotuloRota: 'Abrir ID',
        );
      },
    ),

    // ── 💎 Padrões Inquestionáveis ──
    'id_padrao': _Fluxo(
      chave: 'id_padrao',
      emoji: '💎',
      titulo: 'Padrão Inquestionável',
      sub: 'Qualidade que você não negocia',
      intro: 'Defina o padrão de qualidade que seus pensamentos e ações devem possuir para viver o seu ID ideal.',
      passos: [
        _Passo(
          'identity',
          (_) => 'Para qual ID Pessoal é este padrão inquestionável?',
          _Tipo.escolha,
          mostrar: (r) => (r['identity'] as String? ?? '').isEmpty,
          opcoes: opcoesIds,
        ),
        _Passo(
          'texto',
          (_) => 'Qual padrão de qualidade e conduta você NÃO negocia?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Nunca durmo menos de 7 horas',
            'Entrego e cumpro rigorosamente o que prometo',
            'Reviso meu código e métricas diariamente',
            'Não tolero desculpas para tarefas vitais',
            'Mantenho a calma e a postura mesmo sob pressão',
            'Rejeito distrações antes da minha batalha vital',
          ],
        ),
        _Passo(
          'tipo',
          (_) => 'Esse padrão é uma Ação concreta ou um Padrão de Pensamento?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('acao', '⚡ Ação (comportamento observável)'),
            _Opcao('pensamento', '🧠 Pensamento (mindset e modelo mental)'),
          ],
        ),
        _Passo(
          'habito',
          (_) => 'Deseja ligar a um hábito para cumprimento automático?',
          _Tipo.escolha,
          opcional: true,
          opcoes: (_) => [
            const _Opcao('nenhum', '— Marcar manualmente'),
            for (final h in habitos) _Opcao('${h['_id']}', '🔁 ${h['titulo']}'),
          ],
        ),
      ],
      resumo: (r) => [
        if (r['identity'] != null) 'ID: ${nomeId(r['identity'])}',
        '💎 Padrão: ${r['texto']}',
        'Tipo: ${r['tipo'] == 'pensamento' ? 'Pensamento' : 'Ação'}',
        if (r['habito'] != null && r['habito'] != 'nenhum') 'Hábito ligado: ${nomeDe(habitos, r['habito'])}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final idId = '${r['identity']}';
        final habId = r['habito'] == 'nenhum' ? null : r['habito']?.toString();

        await repo.salvarPadrao({
          'identityId': idId,
          'texto': '${r['texto']}'.trim(),
          'tipo': r['tipo'] ?? 'acao',
          'habitId': habId,
        });

        invalidarIdPilares(ref, idId);
        return _Resultado(
          '💎 Padrão inquestionável registrado com sucesso no ID!',
          rota: '/alinhamento/ids/$idId',
          rotuloRota: 'Abrir ID',
        );
      },
    ),

    // ── ✨ Princípios Guia ──
    'id_principios': _Fluxo(
      chave: 'id_principios',
      emoji: '✨',
      titulo: 'Princípios Guia',
      sub: 'Crenças, Modelos & Filosofias',
      intro: 'Cadastre as diretrizes, crenças fortalecedoras e modelos mentais que governam as decisões deste ID.',
      passos: [
        _Passo(
          'identity',
          (_) => 'Para qual ID Pessoal você quer adicionar um princípio guia?',
          _Tipo.escolha,
          mostrar: (r) => (r['identity'] as String? ?? '').isEmpty,
          opcoes: opcoesIds,
        ),
        _Passo(
          'tipo',
          (_) => 'Qual tipo de princípio guia você quer registrar agora?',
          _Tipo.escolha,
          opcoes: (_) => const [
            _Opcao('crenca_forte', '💪 Crença fortalecedora', 'Ex.: Eu aprendo qualquer coisa com prática'),
            _Opcao('crenca_limitante', '⛓️ Crença limitante → Nova crença', 'Ressignificar algo que te trava'),
            _Opcao('modelo_mental', '🧠 Modelo mental', 'Ex.: Kaizen, Inversão, Pensar em 10x'),
            _Opcao('filosofia', '📜 Filosofia / Princípio de Vida', 'Diretriz central de conduta'),
          ],
        ),
        _Passo(
          'texto',
          (r) => switch (r['tipo']) {
            'crenca_limitante' => 'Qual é a crença limitante que te segura ou trava?',
            'modelo_mental' => 'Qual é o modelo mental (nome e como aplicar)?',
            'filosofia' => 'Qual é a filosofia ou princípio de vida?',
            _ => 'Qual é a crença fortalecedora que você quer instalar?',
          },
          _Tipo.texto,
          sugestoes: (r) => switch (r['tipo']) {
            'modelo_mental' => const [
              'Kaizen (Melhoria contínua de 1% ao dia)',
              'Inversão (Descobrir o que causa o erro e evitar)',
              'Pensar em 10x (Soluções estruturais em vez de incrementais)',
              'Princípio de Pareto (80% dos resultados vêm de 20% das ações)',
            ],
            'filosofia' => const [
              'Consistência vence intensidade no longo prazo',
              'O obstáculo é o próprio caminho',
              'Faço o que precisa ser feito, independente da vontade',
              'Pessoas e relações vêm antes de processos rígidos',
            ],
            _ => const [
              'Eu aprendo qualquer tecnologia e processo com disciplina',
              'Minha energia e foco são prioridades sagradas',
              'Eu construo soluções que geram liberdade real',
            ],
          },
        ),
        _Passo(
          'nova_crenca',
          (_) => 'Qual é a NOVA crença fortalecedora que vai substituir essa limitação?',
          _Tipo.texto,
          mostrar: (r) => r['tipo'] == 'crenca_limitante',
          sugestoes: (_) => const [
            'Eu tenho capacidade de aprender e executar passo a passo',
            'Erros são apenas feedback para ajuste rápido de rota',
            'Eu não preciso saber tudo, apenas dar o próximo passo certo',
          ],
        ),
      ],
      resumo: (r) => [
        if (r['identity'] != null) 'ID: ${nomeId(r['identity'])}',
        'Tipo: ${r['tipo'] == 'crenca_forte' ? 'Crença Fortalecedora' : (r['tipo'] == 'crenca_limitante' ? 'Crença Limitante' : (r['tipo'] == 'modelo_mental' ? 'Modelo Mental' : 'Filosofia'))}',
        'Conteúdo: ${r['texto']}',
        if (r['nova_crenca'] != null) 'Nova Crença: ${r['nova_crenca']}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final idId = '${r['identity']}';
        final tipo = r['tipo'] ?? 'crenca_forte';

        if (tipo == 'crenca_limitante') {
          await repo.addRegistro('item', {
            'secao': 'crenca_limitante',
            'texto': '${r['texto']}'.trim(),
            'extra': '${r['nova_crenca'] ?? ''}'.trim(),
          }, identityId: idId);
        } else if (tipo == 'modelo_mental') {
          await repo.addRegistro('item', {
            'secao': 'modelo_mental',
            'texto': '${r['texto']}'.trim(),
          }, identityId: idId);
        } else if (tipo == 'filosofia') {
          await repo.addRegistro('item', {
            'secao': 'filosofia_vida',
            'texto': '${r['texto']}'.trim(),
          }, identityId: idId);
        } else {
          await repo.addRegistro('item', {
            'secao': 'crenca_forte',
            'texto': '${r['texto']}'.trim(),
          }, identityId: idId);
        }

        invalidarIdPilares(ref, idId);
        return _Resultado(
          '✨ Princípio guia adicionado com sucesso ao ID!',
          rota: '/alinhamento/ids/$idId',
          rotuloRota: 'Abrir ID',
        );
      },
    ),

    // ── 🧬 Traços de Caráter ──
    'id_traco': _Fluxo(
      chave: 'id_traco',
      emoji: '🧬',
      titulo: 'Traço de Caráter',
      sub: 'Qualidade intrínseca do ID',
      intro: 'Defina as qualidades intrínsecas e valores comportamentais que tornam este ID único.',
      passos: [
        _Passo(
          'identity',
          (_) => 'Para qual ID Pessoal você quer adicionar um traço de caráter?',
          _Tipo.escolha,
          mostrar: (r) => (r['identity'] as String? ?? '').isEmpty,
          opcoes: opcoesIds,
        ),
        _Passo(
          'texto',
          (_) => 'Qual traço de caráter único esse ID encarna?',
          _Tipo.texto,
          sugestoes: (_) => const [
            'Resiliência implacável',
            'Calma sob extrema pressão',
            'Curiosidade obsessiva',
            'Honestidade e integridade radical',
            'Foco cirúrgico no essencial',
            'Paciência estratégica',
            'Generosidade e liderança pelo exemplo',
          ],
        ),
      ],
      resumo: (r) => [
        if (r['identity'] != null) 'ID: ${nomeId(r['identity'])}',
        '🧬 Traço: ${r['texto']}',
      ],
      criar: (ref, r) async {
        final repo = ref.read(alinhamentoRepositoryProvider);
        final idId = '${r['identity']}';

        await repo.addRegistro('item', {
          'secao': 'traco',
          'texto': '${r['texto']}'.trim(),
        }, identityId: idId);

        invalidarIdPilares(ref, idId);
        return _Resultado(
          '🧬 Traço de caráter adicionado com sucesso ao ID!',
          rota: '/alinhamento/ids/$idId',
          rotuloRota: 'Abrir ID',
        );
      },
    ),
  };
}
