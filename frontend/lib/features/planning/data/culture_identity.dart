/// Campos da identidade da empresa (Cultura & Propósito).
///
/// Tudo é texto: nas listas, uma linha por item; nas listas com colunas, `col | col`.
/// [columns] são as chaves de cada item no JSON da IA.
enum CultureField {
  companyName('Nome da empresa', 'Como a empresa se chama'),
  manifesto('Manifesto', 'A frase que resume por que vale a pena lutar por esta empresa'),
  purpose('Propósito', 'Por que a empresa existe, além de ganhar dinheiro', chapter: 1),
  mission('Missão', 'O que a empresa faz hoje, para quem e como', chapter: 1),
  vision('Visão', 'Onde a empresa estará no futuro', chapter: 2),
  milestones('Marcos de 1, 3 e 5 anos', 'Uma linha por marco: anos | meta | indicador',
      chapter: 2, isList: true, columns: ['years', 'goal', 'metric']),
  pillars('Pilares estratégicos', 'Os poucos apoios que sustentam a estratégia', chapter: 3),
  coreValues('Valores', 'Uma linha por valor: valor | como se vê na prática',
      chapter: 3, isList: true, columns: ['name', 'behavior']),
  idealCustomer('Cliente ideal', 'Quem a empresa serve melhor que ninguém', chapter: 4),
  enemy('Inimigo que combatemos', 'O problema, hábito ou modelo que a empresa quer derrotar', chapter: 4),
  promise('Promessa', 'O que o cliente pode cobrar da empresa', chapter: 4),
  differentials('Diferenciais', 'Uma linha por diferencial', chapter: 4, isList: true),
  neverDo('O que nunca fazemos', 'Uma linha por limite inegociável', chapter: 5, isList: true),
  decisionCriteria('Critérios de decisão', 'Uma linha por critério', chapter: 5, isList: true),
  rituals('Rituais', 'Uma linha por ritual: nome | frequência | como funciona',
      chapter: 5, isList: true, columns: ['name', 'frequency', 'description']),
  toneOfVoice('Tom de voz', 'Como a empresa fala e como nunca fala', chapter: 5);

  const CultureField(this.title, this.hint, {this.chapter = 0, this.isList = false, this.columns = const []});

  final String title;
  final String hint;

  /// 0 = capa; 1 a 5 = capítulos de [kCultureChapters].
  final int chapter;
  final bool isList;
  final List<String> columns;
}

/// Capítulos 1 a 5: (nome, pergunta que responde).
const kCultureChapters = <(String, String)>[
  ('Alma', 'Por que existimos e o que fazemos.'),
  ('Destino', 'Onde vamos chegar, com data.'),
  ('Código', 'Como pensamos e agimos.'),
  ('Mercado', 'Para quem, contra o quê e com qual promessa.'),
  ('Limites', 'O que protege a cultura quando ninguém está olhando.'),
];

/// Linhas não vazias de um campo de lista.
List<String> cultureLines(String text) => text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

/// Colunas de uma linha; sempre devolve [n] posições.
List<String> cultureCells(String line, int n) {
  final c = line.split('|').map((e) => e.trim()).toList();
  return [for (var i = 0; i < n; i++) i < c.length ? (i == n - 1 ? c.sublist(i).join(' | ') : c[i]) : ''];
}

/// Documento da identidade em Markdown (só o que está preenchido).
String cultureMarkdown(String Function(CultureField) read) {
  final sb = StringBuffer();
  final nome = read(CultureField.companyName);
  sb.writeln('# ${nome.isEmpty ? 'Identidade da empresa' : nome}');
  if (read(CultureField.manifesto).isNotEmpty) sb.writeln('\n> ${read(CultureField.manifesto)}');
  for (var c = 1; c <= kCultureChapters.length; c++) {
    final fields = CultureField.values.where((f) => f.chapter == c && read(f).trim().isNotEmpty).toList();
    if (fields.isEmpty) continue;
    sb.writeln('\n## ${kCultureChapters[c - 1].$1}');
    for (final f in fields) {
      sb.writeln('\n### ${f.title}');
      if (f.isList) {
        for (final line in cultureLines(read(f))) {
          sb.writeln('- ${line.split('|').map((e) => e.trim()).where((e) => e.isNotEmpty).join(' · ')}');
        }
      } else {
        sb.writeln(read(f).trim());
      }
    }
  }
  return sb.toString();
}
