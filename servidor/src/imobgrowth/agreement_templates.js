// ImobGrowth — modelos padrão dos contratos digitais e preenchimento dos campos {{...}}.
// São pontos de partida: cada imobiliária revisa (com apoio jurídico) e pode salvar o seu.

export const AGREEMENT_KINDS = ['custom', 'rent', 'intermediation', 'sale'];

const CLOSING = `
Confirmação eletrônica: as partes reconhecem como válido o aceite feito pelo link individual de cada uma, com registro de nome, CPF/CNPJ, data, hora, endereço IP, aparelho e hash do texto (MP nº 2.200-2/2001, art. 10, § 2º).

{{cidade}}, {{data}}.
Intermediação: {{imobiliaria}} — CRECI {{creci}}.`;

export const DEFAULT_TEMPLATES = {
  custom: { title: '', body: '' },
  rent: {
    title: 'Contrato de locação',
    body: `CONTRATO DE LOCAÇÃO DE IMÓVEL

LOCADOR(ES): {{locadores}}.
LOCATÁRIO: {{locatario}}.
GARANTIA: {{garantia}}.

1. OBJETO
Locação do imóvel "{{imovel}}", situado em {{endereco}}.

2. PRAZO
{{prazo}} meses, com início em {{inicio}}.

3. ALUGUEL E ENCARGOS
Aluguel mensal de {{valor}}, com vencimento no dia {{vencimento}} de cada mês. Condomínio: {{condominio}}. IPTU: {{iptu}}.
O aluguel é reajustado a cada 12 meses pelo índice {{indice}}.

4. ATRASO
Multa de {{multa_atraso}}% e juros de {{juros}}% ao mês sobre o valor em atraso.

5. USO E CONSERVAÇÃO
O LOCATÁRIO usa o imóvel para o fim combinado, conserva-o e o devolve no estado em que recebeu, salvo o desgaste normal. Não pode sublocar nem ceder sem autorização por escrito.

6. RESCISÃO
A devolução antes do prazo sujeita o LOCATÁRIO à multa de {{multa_rescisao}} aluguéis, proporcional ao tempo que faltar (Lei nº 8.245/1991).

7. LEI E FORO
Aplica-se a Lei nº 8.245/1991. Foro da comarca do imóvel.
${CLOSING}`,
  },
  intermediation: {
    title: 'Autorização de intermediação',
    body: `AUTORIZAÇÃO DE INTERMEDIAÇÃO IMOBILIÁRIA

PROPRIETÁRIO: {{proprietario}}.
INTERMEDIADORA: {{imobiliaria}}, CRECI {{creci}}.

1. OBJETO
O PROPRIETÁRIO autoriza a INTERMEDIADORA a anunciar e intermediar a {{finalidade}} do imóvel "{{imovel}}", situado em {{endereco}}, pelo valor de {{valor}}.

2. REMUNERAÇÃO
Comissão de {{comissao}}% sobre o valor do negócio concluído, devida quando o resultado vier da intermediação (Código Civil, arts. 725 a 727).

3. PRAZO E EXCLUSIVIDADE
Autorização válida por {{prazo}} dias, {{exclusividade}}.

4. DECLARAÇÕES
O PROPRIETÁRIO declara ter poderes para vender ou alugar o imóvel e se compromete a informar ônus, dívidas e ocupação. A INTERMEDIADORA se compromete a anunciar com informações verdadeiras e a repassar as propostas recebidas.
${CLOSING}`,
  },
  sale: {
    title: 'Proposta de compra',
    body: `PROPOSTA E PROMESSA DE COMPRA E VENDA

COMPRADOR: {{comprador}}.
VENDEDOR: {{vendedor}}.

1. IMÓVEL
"{{imovel}}", situado em {{endereco}}.

2. PREÇO E CONDIÇÕES
Valor de {{valor}}. Condições de pagamento: {{condicoes}}.

3. VALIDADE
Proposta válida até {{validade}}.

4. DOCUMENTAÇÃO
O negócio depende da conferência da matrícula, das certidões e da quitação dos débitos do imóvel. Pendência que impeça a transferência desfaz a proposta, com devolução do que tiver sido pago.

5. ESCRITURA
Este documento é uma proposta e promessa. A transferência da propriedade depende de escritura, quando exigida por lei, e do registro na matrícula do imóvel (Código Civil, arts. 108 e 1.245).
${CLOSING}`,
  },
};

const PLACEHOLDER = /\{\{\s*([a-z_]+)\s*\}\}/g;

/** Campo sem valor continua como {{campo}}, e o envio é recusado até alguém preencher. */
export const fillTemplate = (text, values) =>
  String(text || '').replace(PLACEHOLDER, (match, key) => (values[key] ? String(values[key]) : match));

export const missingFields = (text) => [...new Set([...String(text || '').matchAll(PLACEHOLDER)].map((m) => m[1]))];
