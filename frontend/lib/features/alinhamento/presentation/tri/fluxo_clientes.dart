part of '../assistente_bot.dart';

String? _validarEmailCliente(String v, _R r) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()) ? null : 'Informe um e-mail válido.';

String? _validarSenhaCliente(String v, _R r) => v.length >= 6 ? null : 'A senha precisa ter ao menos 6 caracteres.';

String _slugDoCliente(_R r) {
  final digitado = clienteSlugify('${r['slug'] ?? ''}');
  return digitado.isNotEmpty ? digitado : clienteSlugify('${r['nome'] ?? ''}');
}

/// Cadastro de clientes das infras de IA. Único caminho de criação (as telas só listam e gerenciam).
Map<String, _Fluxo> _fluxosClientes({String imobNome = 'ImobGrowth', String grillNome = 'Growth Restaurante'}) {
  final imob = _Fluxo(
    chave: 'cliente_imob',
    rotas: const [r'infra-ia/imobgrowth/usuarios'],
    emoji: '🏠',
    titulo: 'Novo cliente $imobNome',
    sub: 'Corretor ou imobiliária',
    intro: 'Vamos cadastrar um novo cliente do $imobNome: ele ganha login no app e um site-catálogo próprio.',
    passos: [
      _Passo('nome', (_) => 'Qual é o nome do corretor ou da imobiliária?', _Tipo.texto, validar: (v, r) => v.trim().length < 2 ? 'Informe o nome.' : null),
      _Passo(
        'slug',
        (r) => 'Qual o endereço do site? Será ${ImobUrls.catalogBase}/${clienteSlugify('${r['nome'] ?? ''}')} se você pular.',
        _Tipo.texto,
        opcional: true,
        sugestoes: (r) => [clienteSlugify('${r['nome'] ?? ''}')],
        validar: (v, r) => clienteSlugify(v).length < 3 ? 'Use ao menos 3 letras ou números.' : null,
      ),
      _Passo('email', (_) => 'Qual o e-mail de login do cliente?', _Tipo.texto, validar: _validarEmailCliente),
      _Passo('senha', (_) => 'Defina a senha inicial (mín. 6 caracteres). Peça para ele trocar depois.', _Tipo.texto, validar: _validarSenhaCliente),
      _Passo('whatsapp', (_) => 'Qual o WhatsApp?', _Tipo.texto, opcional: true),
      _Passo('cidade', (_) => 'Qual a cidade?', _Tipo.texto, opcional: true),
      _Passo(
        'mensalidade',
        (_) => 'Qual a mensalidade combinada (R\$)?',
        _Tipo.texto,
        opcional: true,
        sugestoes: (_) => const ['0', '99', '149', '199'],
      ),
    ],
    resumo: (r) => [
      '🏠 ${r['nome']}',
      'Site: ${ImobUrls.catalogBase}/${_slugDoCliente(r)}',
      'Login: ${r['email']} · senha ••••••',
      if ('${r['whatsapp'] ?? ''}'.isNotEmpty) 'WhatsApp: ${r['whatsapp']}',
      if ('${r['cidade'] ?? ''}'.isNotEmpty) 'Cidade: ${r['cidade']}',
      if ((parseValor('${r['mensalidade'] ?? ''}') ?? 0) > 0) 'Mensalidade: R\$ ${parseValor('${r['mensalidade']}')!.toStringAsFixed(2)}',
    ],
    criar: (ref, r) async {
      final slug = await cadastrarClienteImob(
        ref,
        name: '${r['nome']}'.trim(),
        slug: _slugDoCliente(r),
        email: '${r['email']}'.trim().toLowerCase(),
        password: '${r['senha']}',
        whatsapp: '${r['whatsapp'] ?? ''}'.trim(),
        city: '${r['cidade'] ?? ''}'.trim(),
        monthlyFee: parseValor('${r['mensalidade'] ?? ''}') ?? 0,
      );
      return _Resultado(
        '🏠 Cliente "${r['nome']}" cadastrado no $imobNome! Site: ${ImobUrls.catalogBase}/$slug',
        rota: clientesLeadsPath(),
        rotuloRota: 'Ver clientes $imobNome',
      );
    },
  );

  final restaurante = _Fluxo(
    chave: 'cliente_restaurante',
    rotas: const [r'infra-ia/growth-restaurante/usuarios'],
    emoji: '🍽️',
    titulo: 'Novo restaurante',
    sub: 'Cliente $grillNome (GrillFlow)',
    intro: 'Vamos cadastrar um novo restaurante no GrillFlow: login do dono e o restaurante.',
    passos: [
      _Passo('nome', (_) => 'Qual é o nome do restaurante?', _Tipo.texto, validar: (v, r) => v.trim().length < 2 ? 'Informe o nome.' : null),
      _Passo(
        'slug',
        (r) => 'Qual o identificador (slug)? Será "${clienteSlugify('${r['nome'] ?? ''}')}" se você pular.',
        _Tipo.texto,
        opcional: true,
        sugestoes: (r) => [clienteSlugify('${r['nome'] ?? ''}')],
        validar: (v, r) => clienteSlugify(v).isEmpty ? 'Use letras ou números.' : null,
      ),
      _Passo('email', (_) => 'Qual o e-mail do dono (login)?', _Tipo.texto, validar: _validarEmailCliente),
      _Passo('senha', (_) => 'Defina a senha inicial (mín. 6 caracteres). Peça para o dono trocar depois.', _Tipo.texto, validar: _validarSenhaCliente),
    ],
    resumo: (r) => [
      '🍽️ ${r['nome']} (${_slugDoCliente(r)})',
      'Dono: ${r['email']} · senha ••••••',
      'O período de teste e a cobrança seguem as regras do GrillFlow.',
    ],
    criar: (ref, r) async {
      await cadastrarRestauranteGrill(
        ref,
        name: '${r['nome']}'.trim(),
        slug: _slugDoCliente(r),
        email: '${r['email']}'.trim().toLowerCase(),
        password: '${r['senha']}',
      );
      return _Resultado(
        '🍽️ Restaurante "${r['nome']}" cadastrado no $grillNome!',
        rota: clientesLeadsPath(),
        rotuloRota: 'Ver restaurantes',
      );
    },
  );

  return {'cliente_imob': imob, 'cliente_restaurante': restaurante};
}
