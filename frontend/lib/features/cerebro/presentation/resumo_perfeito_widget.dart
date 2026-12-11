import 'package:flutter/material.dart';

import 'cerebro_theme.dart';

/// Componente visual e modal da metodologia:
/// "Anatomia do Resumo PERFEITO" e "Anotações Estratégicas" (@gurisonhador)
///
/// 1. Legalzinho: Estrutura hierárquica (H1 Conceitos, H2 Anotações, H3 Adicionais) + Código de Cores 🎨
/// 2. Ótimo: Legalzinho + Anotações Estratégicas (As 6 Perguntas de Ouro)
/// 3. Perfeito: Ótimo + Imagens, gráficos e Mapas Mentais 👁️

Future<void> abrirResumoPerfeitoModal(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: kCerSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      side: BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
    ),
    builder: (ctx) => const _ResumoPerfeitoModal(),
  );
}

class _ResumoPerfeitoModal extends StatelessWidget {
  const _ResumoPerfeitoModal();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Barra de arraste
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
                      color: const Color(0xFF8B5CF6).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.45)),
                    ),
                    child: const Text('📝', style: TextStyle(fontSize: 24)),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Anatomia do Resumo PERFEITO',
                          style: TextStyle(
                            color: Color(0xFFA78BFA),
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'A escala de qualidade das anotações estratégicas',
                          style: TextStyle(color: kCerTextSec, fontSize: 12),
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

            // Conteúdo scrollável
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
                children: [
                  // Linha Evolutiva
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF13141C),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kCerBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ESCALA EVOLUTIVA DA ANOTAÇÃO',
                          style: TextStyle(
                            color: Color(0xFFA78BFA),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _EtapaBadge(label: 'Legalzinho', cor: const Color(0xFFF472B6), icon: '🥉'),
                            const Expanded(child: _LinhaConexao()),
                            _EtapaBadge(label: 'Ótimo', cor: const Color(0xFFFBBF24), icon: '🥈'),
                            const Expanded(child: _LinhaConexao()),
                            _EtapaBadge(label: 'Perfeito', cor: const Color(0xFF34D399), icon: '🥇'),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Nível 1: Legalzinho
                  _NivelCard(
                    nivel: '1. Legalzinho',
                    cor: const Color(0xFFF472B6),
                    subtitulo: 'Estrutura Hierárquica + Código de Cores',
                    itens: const [
                      (
                        '📑 Estrutura Hierárquica',
                        '• Conceitos: H1 (Toggle)\n• Anotações: H2\n• Anotações Adicionais: H3'
                      ),
                      (
                        '🎨 Código de Cores Obrigatório',
                        '🔴 Vermelho: Conceitos MAIS VALIOSOS\n🟠 Laranja: Conceitos Importantes\n🟡 Amarelo: Exemplos ou dados'
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Nível 2: Ótimo
                  _NivelCard(
                    nivel: '2. Ótimo',
                    cor: const Color(0xFFFBBF24),
                    subtitulo: 'Legalzinho + Anotações Estratégicas (As 6 Perguntas)',
                    itens: const [
                      (
                        '🎯 As 6 Perguntas Estratégicas de Ouro',
                        '1. Definições do conceito: O que é [conceito]?\n'
                        '2. Por que [conceito] é importante?\n'
                        '3. Como [conceito] pode me ajudar?\n'
                        '4. Quando usar [conceito]?\n'
                        '5. Quando NÃO usar [conceito]? (Anti-padrões)\n'
                        '6. Qual(is) vantagem(ns) de aplicá-lo(s)? (Benefícios)'
                      ),
                      (
                        '📖 Glossário de Conceitos',
                        'Sempre vincule: Conceito + Definição Curta + Contexto de Aplicação.'
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Nível 3: Perfeito
                  _NivelCard(
                    nivel: '3. Perfeito',
                    cor: const Color(0xFF34D399),
                    subtitulo: 'Ótimo + Imagens, Gráficos e Mapas Mentais 👁️',
                    itens: const [
                      (
                        '👁️ Fixação Visual e Mapas Mentais',
                        'Adicione diagramas, fotos de esquemas, gráficos conceituais ou árvores de decisão anexadas à nota para fixação fotográfica instantânea.'
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Card de Exemplo Real: Hábitos Atômicos
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1B2E),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('📘', style: TextStyle(fontSize: 18)),
                            const SizedBox(width: 8),
                            const Text(
                              'Exemplo Prático: Hábitos Atômicos',
                              style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _ExemploLinha(
                          rotulo: 'Definição',
                          cor: const Color(0xFF38BDF8),
                          texto: 'Pequenos comportamentos que geram grandes resultados a longo prazo.',
                        ),
                        _ExemploLinha(
                          rotulo: 'Por que é importante?',
                          cor: const Color(0xFF60A5FA),
                          texto: 'Fácil de fazer e tem benefícios em outras áreas.',
                        ),
                        _ExemploLinha(
                          rotulo: 'Como pode me ajudar?',
                          cor: const Color(0xFF818CF8),
                          texto: 'Me tornar mais organizado(a), disciplinado(a), etc.',
                        ),
                        _ExemploLinha(
                          rotulo: 'Quando usar',
                          cor: const Color(0xFF34D399),
                          texto: 'Em qualquer comportamento saudável.',
                        ),
                        _ExemploLinha(
                          rotulo: 'Quando NÃO usar',
                          cor: const Color(0xFFF87171),
                          texto: 'Em nenhum comportamento negativo.',
                        ),
                        _ExemploLinha(
                          rotulo: 'Benefícios / Vantagens',
                          cor: const Color(0xFFFBBF24),
                          texto:
                              '1. Me custa pouco tempo e energia\n2. Aumenta minha motivação para repetir\n3. Gera admiração nas pessoas\n4. Fica mais fácil de criar novos hábitos',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EtapaBadge extends StatelessWidget {
  final String label;
  final Color cor;
  final String icon;

  const _EtapaBadge({required this.label, required this.cor, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: cor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: cor.withValues(alpha: 0.6)),
          ),
          child: Text('$icon $label', style: TextStyle(color: cor, fontSize: 11.5, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _LinhaConexao extends StatelessWidget {
  const _LinhaConexao();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white24,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}

class _NivelCard extends StatelessWidget {
  final String nivel;
  final Color cor;
  final String subtitulo;
  final List<(String, String)> itens;

  const _NivelCard({
    required this.nivel,
    required this.cor,
    required this.subtitulo,
    required this.itens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCerSurfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                nivel.toUpperCase(),
                style: TextStyle(color: cor, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.8),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(subtitulo, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          for (final (titulo, desc) in itens) ...[
            Text(titulo, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(desc, style: const TextStyle(color: kCerTextSec, fontSize: 12, height: 1.4)),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _ExemploLinha extends StatelessWidget {
  final String rotulo;
  final Color cor;
  final String texto;

  const _ExemploLinha({required this.rotulo, required this.cor, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: cor.withValues(alpha: 0.4), width: 0.8),
            ),
            child: Text(
              rotulo,
              style: TextStyle(color: cor, fontSize: 11, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            texto,
            style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35),
          ),
        ],
      ),
    );
  }
}

/// Card de atalho expansível para telas de notas, conceitos, livros e estudos.
class ResumoPerfeitoCard extends StatelessWidget {
  const ResumoPerfeitoCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF161522),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text('📝', style: TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Anotações Estratégicas 📝',
                  style: TextStyle(
                    color: Color(0xFFA78BFA),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Legalzinho ➔ Ótimo ➔ Perfeito (As 6 Perguntas)',
                  style: TextStyle(color: kCerTextSec, fontSize: 11),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => abrirResumoPerfeitoModal(context),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFA78BFA),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Ver guia'),
          ),
        ],
      ),
    );
  }
}
