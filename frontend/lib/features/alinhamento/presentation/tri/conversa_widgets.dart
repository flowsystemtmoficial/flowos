part of '../assistente_bot.dart';

class _ProgressoTri extends StatelessWidget {
  final _Fluxo fluxo;
  final _R respostas;
  final int indice;
  final bool confirmar, concluido;
  const _ProgressoTri({
    required this.fluxo,
    required this.respostas,
    required this.indice,
    required this.confirmar,
    required this.concluido,
  });

  @override
  Widget build(BuildContext context) {
    final atual = indice < fluxo.passos.length ? fluxo.passos[indice] : null;
    final passos = fluxo.passos
        .where((p) => p == atual || p.mostrar?.call(respostas) != false)
        .toList();
    final posicao = atual == null ? passos.length : passos.indexOf(atual) + 1;
    final progresso = confirmar || concluido
        ? 1.0
        : (posicao / (passos.length + 1)).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      color: _corTri.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${fluxo.emoji} ${fluxo.titulo}',
                  style: alnText(12, weight: FontWeight.w700),
                ),
              ),
              Text(
                concluido
                    ? 'Concluído'
                    : confirmar
                    ? 'Revisar e salvar'
                    : 'Pergunta $posicao de ${passos.length}',
                style: alnText(11, color: kAlnTextSec),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progresso,
              minHeight: 3,
              color: _corTri,
              backgroundColor: _corTri.withValues(alpha: 0.15),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConviteTri extends StatelessWidget {
  final void Function(String) iniciar;
  final String rota;
  const _ConviteTri({required this.iniciar, required this.rota});

  @override
  Widget build(BuildContext context) {
    final visaoBoard =
        rota.contains('visoe') ||
        (rota.contains('visao') && !rota.contains('revisao'));
    final aprender =
        rota.contains('cerebro') ||
        rota.contains('habilidade') ||
        rota.contains('cursos') ||
        rota.contains('pesquisas');
    final exemplos = visaoBoard
        ? [
            'Nova visão: Civic G10',
            'Nova visão: Casa moderna',
            'Minha visão de futuro',
          ]
        : aprender
            ? [
                'Quero aprender inglês',
                'Criar curso de inglês',
                'Pesquisa sobre memória',
              ]
            : ['Tarefa comprar livro', 'Gastei 50 almoço', 'Ideia estudar inglês'];
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: _corTri.withValues(alpha: 0.08),
        border: Border.all(color: _corTri.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Uma frase vira um próximo passo.',
            style: alnText(13, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Experimente um pedido. Eu organizo os detalhes com você.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final exemplo in exemplos)
                ActionChip(
                  label: Text(exemplo, style: alnText(11.5)),
                  onPressed: () => iniciar(exemplo),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
