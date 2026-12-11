import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'cerebro_theme.dart';

/// Modal e Card dos "Materiais Épicos 💎".
/// Baseado na metodologia de garimpo intelectual do Segundo Cérebro:
/// 1. Indicações de Experts 👥 (YouTube, Instagram, Jornais)
/// 2. Pesquisa de Palavras-Chave 🔍 ("Melhores livros sobre [tópico/habilidade]")
/// 3. Lista de Referências de Autores 📋 (Bibliografia e citações de livros lidos)
/// 4. Sugestões da Amazon 💻 (Algoritmo de recomendação e mais vendidos)

Future<void> abrirMateriaisEpicosModal(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: kCerSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      side: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
    ),
    builder: (ctx) => const _MateriaisEpicosModal(),
  );
}

class _MateriaisEpicosModal extends StatelessWidget {
  const _MateriaisEpicosModal();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Barra superior de arraste
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 14, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                      ),
                      child: const Text('💎', style: TextStyle(fontSize: 24)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Materiais Épicos 💎',
                            style: TextStyle(
                              color: Color(0xFF38BDF8),
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'As 4 fontes essenciais de garimpo para o Segundo Cérebro',
                            style: TextStyle(color: kCerTextSec, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: kCerTextSec),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(color: kCerBorder, height: 1),

              // Lista com as 4 Estratégias
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    _estrategiaItem(
                      context,
                      numero: '1',
                      emoji: '👥',
                      titulo: 'Indicações de Experts',
                      subtitulo: 'Quem já vive a maestria sabe onde está o ouro:',
                      pontos: [
                        '1. Canais de YouTube (podcasts, análises e aulas)',
                        '2. Perfis de Instagram (criadores de referência)',
                        '3. Sites de Jornais, Artigos e Newsletters especializadas',
                      ],
                      cor: const Color(0xFF38BDF8),
                      botaoLabel: 'Cadastrar Fonte ✨',
                      onBotao: () {
                        Navigator.pop(context);
                        context.push('/cerebro/fontes/nova');
                      },
                    ),
                    const SizedBox(height: 14),
                    _estrategiaItem(
                      context,
                      numero: '2',
                      emoji: '🔍',
                      titulo: 'Pesquisa de Palavras-Chave',
                      subtitulo: 'Busca ativa direcionada por temas:',
                      pontos: [
                        'Template: "Melhores livros sobre [tópico / habilidade]"',
                        'Curadoria de listas, prêmios e fóruns do nicho',
                        'Mapeamento dos 3 clássicos universais do assunto',
                      ],
                      cor: const Color(0xFFF5B82E),
                      botaoLabel: 'Ver Pesquisas 🔎',
                      onBotao: () {
                        Navigator.pop(context);
                        context.push('/cerebro/pesquisas');
                      },
                    ),
                    const SizedBox(height: 14),
                    _estrategiaItem(
                      context,
                      numero: '3',
                      emoji: '📋',
                      titulo: 'Lista de Referências de Autores',
                      subtitulo: 'A genealogia do conhecimento lido:',
                      pontos: [
                        'Bibliografia e notas de rodapé dos livros que você amou',
                        'Autores que seu mentor cita como suas maiores influências',
                        'Fontes primárias dos grandes conceitos',
                      ],
                      cor: const Color(0xFFEC4899),
                      botaoLabel: 'Abrir Biblioteca 📚',
                      onBotao: () {
                        Navigator.pop(context);
                        context.push('/cerebro/biblioteca');
                      },
                    ),
                    const SizedBox(height: 14),
                    _estrategiaItem(
                      context,
                      numero: '4',
                      emoji: '💻',
                      titulo: 'Sugestões da Amazon',
                      subtitulo: 'Alavancagem algorítmica de interesse comum:',
                      pontos: [
                        '"Quem comprou este livro também comprou..."',
                        'Mais vendidos e melhor avaliados da categoria',
                        'Recomendações cruzadas de leitores vorazes',
                      ],
                      cor: const Color(0xFF10B981),
                      botaoLabel: 'Adicionar à Fila de Leitura 📖',
                      onBotao: () {
                        Navigator.pop(context);
                        context.push('/cerebro/biblioteca/novo');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _estrategiaItem(
    BuildContext context, {
    required String numero,
    required String emoji,
    required String titulo,
    required String subtitulo,
    required List<String> pontos,
    required Color cor,
    required String botaoLabel,
    required VoidCallback onBotao,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCerSurfaceAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  emoji,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    color: cor,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitulo,
            style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          for (final p in pontos)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: cor, fontSize: 13, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: Text(
                      p,
                      style: const TextStyle(color: kCerTextSec, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: cor,
                side: BorderSide(color: cor.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: onBotao,
              child: Text(botaoLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card compacto colapsável para ser embutido no topo da tela de Pesquisas.
class MateriaisEpicosCard extends StatefulWidget {
  const MateriaisEpicosCard({super.key});

  @override
  State<MateriaisEpicosCard> createState() => _MateriaisEpicosCardState();
}

class _MateriaisEpicosCardState extends State<MateriaisEpicosCard> {
  bool _expandido = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF131722),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _expandido = !_expandido),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Text('💎', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Materiais Épicos 💎',
                          style: TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'As 4 estratégias de garimpo para alimentar seu Segundo Cérebro',
                          style: TextStyle(color: kCerTextSec, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _expandido ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: const Color(0xFF38BDF8),
                  ),
                ],
              ),
            ),
          ),
          if (_expandido) ...[
            const Divider(color: kCerBorder, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                children: [
                  _linhaMini(
                    emoji: '👥',
                    titulo: '1. Indicações de Experts',
                    desc: 'YouTube, Instagram e Artigos especializados.',
                    cor: const Color(0xFF38BDF8),
                  ),
                  const SizedBox(height: 8),
                  _linhaMini(
                    emoji: '🔍',
                    titulo: '2. Pesquisa de Palavras-Chave',
                    desc: '"Melhores livros sobre [tópico/habilidade]"',
                    cor: const Color(0xFFF5B82E),
                  ),
                  const SizedBox(height: 8),
                  _linhaMini(
                    emoji: '📋',
                    titulo: '3. Lista de Referências de Autores',
                    desc: 'Bibliografia e menções em livros lidos.',
                    cor: const Color(0xFFEC4899),
                  ),
                  const SizedBox(height: 8),
                  _linhaMini(
                    emoji: '💻',
                    titulo: '4. Sugestões da Amazon',
                    desc: '"Quem comprou este também comprou" e mais vendidos.',
                    cor: const Color(0xFF10B981),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF38BDF8),
                        backgroundColor: const Color(0xFF38BDF8).withValues(alpha: 0.1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Text('💎', style: TextStyle(fontSize: 14)),
                      label: const Text('Ver Detalhes das 4 Estratégias', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      onPressed: () => abrirMateriaisEpicosModal(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _linhaMini({required String emoji, required String titulo, required String desc, required Color cor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 15)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: TextStyle(color: cor, fontSize: 12, fontWeight: FontWeight.w700)),
              Text(desc, style: const TextStyle(color: kCerTextSec, fontSize: 11)),
            ],
          ),
        ),
      ],
    );
  }
}
