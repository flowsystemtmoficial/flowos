import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/significado.dart';
import '../data/visao.dart';
import '../data/visoes_infinitas.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;
import 'semana_ideal_screen.dart' show kCorBemEstar;
import 'visoes_infinitas_screen.dart' show invalidarVi;

const _promptVisionBoardIA = '''
Você é o Mentor de Alinhamento e Visão do Sistema Triforce. Sua missão é me entrevistar e me ajudar a cristalizar minhas visões de futuro para cadastrá-las no meu Vision Board.

No Sistema Triforce, existem 3 tipos de visões:
1. 🧬 Identidade: Quem eu quero me tornar, meus valores, crenças inegociáveis, postura, caráter e autoimagem.
2. 🌍 Estilo de Vida: Como eu quero viver, minha rotina diária ideal, relacionamentos, ambiente, liberdade geográfica e tempo de qualidade.
3. 🚀 Grande Sonho: Marcos épicos, realizações ousadas, projetos transformadores e conquistas de longo prazo.

Instruções para a sua primeira mensagem:
Apresente-se brevemente como o Mentor Triforce e me faça esta pergunta exata:
"Qual visão, sonho ou imagem de futuro você tem na cabeça ou gostaria de explorar hoje? Pode ser sobre quem você quer se tornar (Identidade), como quer viver o seu dia a dia (Estilo de Vida) ou uma grande realização épica (Grande Sonho)?"

Após a minha resposta:
1. Faça de 1 a 2 perguntas curtas e pontuais para enriquecer os detalhes, emoções e clareza da visão.
2. Em seguida, formate os dados finais exatamente nos campos necessários para eu apenas copiar e colar no formulário do Triforce:

• Tipo de Visão: [Identidade | Estilo de Vida | Grande Sonho]
• Título: [Título curto, inspirador e marcante]
• Emoji/Ícone sugerido: [Emoji representativo]
• Categoria / Área da Vida: [Ex: Finanças, Carreira, Saúde/Corpo, Família, Maestria, Espiritualidade, etc.]
• Descrição Vívida: [Escrita em 1ª pessoa no presente ("Eu sou / Eu vivo / Eu celebro..."), rica em sensações visuais, emocionais e concretas, como se já fosse uma realidade hoje]
• Objetivo Essencial: [A essência do porquê essa visão existe e o que ela realiza/resolve]
• Para Quem: [Quem mais é impactado ou beneficiado além de mim]
• Contribuição Infinita: [O legado ou impacto maior que transcende o próprio ego]
• Data Alvo / Prazo Sugerido: [Horizonte temporal estimado, ex: Dezembro de 2028, ou 3 anos]
• 3 Primeiros Micro-passos: [Três ações concretas e imediatas para iniciar o movimento]
''';

/// Home do Alinhamento APP: vision board em formato de cards unificados com identificação.
class VisionBoardScreen extends ConsumerStatefulWidget {
  const VisionBoardScreen({super.key});

  @override
  ConsumerState<VisionBoardScreen> createState() => _VisionBoardScreenState();
}

class _VisionBoardScreenState extends ConsumerState<VisionBoardScreen> {
  String _filtro = 'todos';
  bool _mostrarInfinitas = true;

  void _copiarPromptIA() {
    Clipboard.setData(const ClipboardData(text: _promptVisionBoardIA));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.5)),
        ),
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF00E5FF), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Prompt de IA copiado! Cole no ChatGPT, Claude ou Gemini para criar sua visão.',
                style: alnText(12.5, color: Colors.white, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildFiltroChips(VisionBoard data) {
    final resumo = data.resumo;
    final total = data.visoes.length;
    final idCount = resumo.porTipo[TipoVisao.idPessoal] ?? 0;
    final estiloCount = resumo.porTipo[TipoVisao.pilar] ?? 0;
    final sonhosCount = resumo.porTipo[TipoVisao.grandeSonho] ?? 0;
    final conquistasCount = resumo.conquistas;

    final filtros = [
      (id: 'todos', label: 'Todos', count: total, emoji: '✨', cor: kAlnPrimary),
      (id: 'id_pessoal', label: 'Identidade', count: idCount, emoji: '🧬', cor: const Color(0xFF8B5CF6)),
      (id: 'pilar', label: 'Estilo de Vida', count: estiloCount, emoji: '🌍', cor: const Color(0xFF10B981)),
      (id: 'grande_sonho', label: 'Grandes Sonhos', count: sonhosCount, emoji: '🚀', cor: const Color(0xFFF97316)),
      (id: 'conquistada', label: 'Conquistas', count: conquistasCount, emoji: '🏆', cor: kAlnGold),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final f in filtros)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => _filtro = f.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _filtro == f.id ? f.cor.withValues(alpha: 0.18) : kAlnSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _filtro == f.id ? f.cor.withValues(alpha: 0.7) : kAlnBorder,
                      width: _filtro == f.id ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(f.emoji, style: const TextStyle(fontSize: 13)),
                      const SizedBox(width: 6),
                      Text(
                        '${f.label} (${f.count})',
                        style: alnText(
                          12,
                          weight: _filtro == f.id ? FontWeight.w800 : FontWeight.w600,
                          color: _filtro == f.id ? Colors.white : kAlnTextSec,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(visionBoardProvider);

    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: 1),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Vision Board', style: alnText(20, weight: FontWeight.w800, spacing: -0.4)),
        actions: [
          IconButton(
            tooltip: 'Copiar prompt para IA (ajuda a preencher campos da visão)',
            icon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: Color(0xFF00E5FF), size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Copiar prompt IA',
                    style: alnText(12, color: const Color(0xFF00E5FF), weight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            onPressed: _copiarPromptIA,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: board.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
        error: (e, _) => _ErroView(mensagem: e.toString(), onRetry: () => ref.invalidate(visionBoardProvider)),
        data: (data) {
          final todas = data.visoes;
          final visoesFiltradas = todas.where((v) {
            if (_filtro == 'todos') return true;
            if (_filtro == 'conquistada') return v.conquistada;
            if (_filtro == 'id_pessoal') return v.tipo == TipoVisao.idPessoal && !v.conquistada;
            if (_filtro == 'pilar') return v.tipo == TipoVisao.pilar && !v.conquistada;
            if (_filtro == 'grande_sonho') return v.tipo == TipoVisao.grandeSonho && !v.conquistada;
            return true;
          }).toList();

          final visoesOrdenadas = _ordenarTodas(visoesFiltradas);

          return RefreshIndicator(
            color: kAlnPrimary,
            onRefresh: () async {
              ref.invalidate(visionBoardProvider);
              ref.invalidate(visoesInfinitasProvider);
              ref.invalidate(semanaIdealProvider);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                _VisoesInfinitasHeroSection(
                  expandido: _mostrarInfinitas,
                  onToggle: () =>
                      setState(() => _mostrarInfinitas = !_mostrarInfinitas),
                ),
                const SizedBox(height: 14),
                const _VidaIdealSection(),
                const SizedBox(height: 18),
                _buildFiltroChips(data),
                const SizedBox(height: 16),
                if (visoesOrdenadas.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome_rounded, color: kAlnPrimary, size: 40),
                          const SizedBox(height: 14),
                          Text(
                            _filtro == 'todos'
                                ? 'Nenhuma visão cadastrada ainda.\nAbra o assistente TRI no canto ou copie o prompt de IA para começar!'
                                : 'Nenhuma visão encontrada nesta categoria.',
                            textAlign: TextAlign.center,
                            style: alnText(14, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final cols = w >= 780 ? 3 : (w >= 520 ? 2 : 1);
                      final itemWidth = ((w - (cols - 1) * 14) / cols).floorToDouble();
                      return Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          for (final v in visoesOrdenadas)
                            SizedBox(
                              width: itemWidth,
                              child: _VisaoCard(visao: v),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _VisaoCard extends ConsumerStatefulWidget {
  final Visao visao;
  const _VisaoCard({required this.visao});

  @override
  ConsumerState<_VisaoCard> createState() => _VisaoCardState();
}

class _VisaoCardState extends ConsumerState<_VisaoCard> {
  late final PageController _pageController = PageController();
  int _currentImageIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  (String emoji, String label, Color color) get _identificacao {
    final visao = widget.visao;
    if (visao.conquistada) {
      return ('🏆', 'Conquista', const Color(0xFFF59E0B));
    }
    switch (visao.tipo) {
      case TipoVisao.idPessoal:
        return ('🧬', 'Identidade', const Color(0xFF8B5CF6));
      case TipoVisao.pilar:
        return ('🌍', 'Estilo de Vida', const Color(0xFF10B981));
      case TipoVisao.grandeSonho:
        return ('🚀', 'Grande Sonho', const Color(0xFFF97316));
    }
  }

  Future<void> _update(Map<String, dynamic> data) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).updateVisao(widget.visao.id, data);
      ref.invalidate(visionBoardProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _remover() async {
    final ok = await confirmarExclusao(context, widget.visao.titulo);
    if (!ok) return;
    await ref.read(alinhamentoRepositoryProvider).removeVisao(widget.visao.id);
    ref.invalidate(visionBoardProvider);
  }

  @override
  Widget build(BuildContext context) {
    final visao = widget.visao;
    final ident = _identificacao;
    final cor = ident.$3;
    final sonho = visao.sonho;
    final status = sonho != null && !visao.conquistada
        ? tipoColor(TipoVisao.grandeSonho)
        : statusColor(visao.statusJornada);
    final pct = sonho != null ? sonho.progresso : visao.progressoPct;

    final imagens = visao.imagensUrls.isNotEmpty
        ? visao.imagensUrls
        : (visao.capaUrl != null && visao.capaUrl!.isNotEmpty ? [visao.capaUrl!] : <String>[]);
    final temImagens = imagens.isNotEmpty;

    return Opacity(
      opacity: visao.ativa || visao.conquistada ? 1 : 0.55,
      child: Material(
        color: kAlnSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: visao.conquistada ? const Color(0x66F59E0B) : cor.withValues(alpha: 0.28),
            width: 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            await context.push('/alinhamento/visoes/${visao.id}');
            ref.invalidate(visionBoardProvider);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // BANNER COMPACTO DA IMAGEM EM DESTAQUE
              if (temImagens)
                SizedBox(
                  height: 155,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Carrossel de Fotos (toque amplia a imagem)
                      PageView.builder(
                        controller: _pageController,
                        itemCount: imagens.length,
                        onPageChanged: (idx) => setState(() => _currentImageIndex = idx),
                        itemBuilder: (_, index) {
                          return GestureDetector(
                            onTap: () => _abrirImagemAmpliada(
                              context,
                              imagens,
                              index,
                              visao.titulo,
                            ),
                            child: Image.network(
                              imagens[index],
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: kAlnSurfaceAlt,
                                child: const Icon(Icons.broken_image_rounded, color: kAlnTextSec, size: 32),
                              ),
                            ),
                          );
                        },
                      ),
                      // Gradiente para suavizar a transição com o corpo do card
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.35, 0.8, 1.0],
                                colors: [
                                  Colors.transparent,
                                  kAlnSurface.withValues(alpha: 0.45),
                                  kAlnSurface,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Botão de ampliar imagem no canto inferior direito
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: InkWell(
                          onTap: () => _abrirImagemAmpliada(
                            context,
                            imagens,
                            _currentImageIndex,
                            visao.titulo,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            child: const Icon(
                              Icons.zoom_out_map_rounded,
                              color: Colors.white,
                              size: 15,
                            ),
                          ),
                        ),
                      ),
                      // Setas para navegação rápida entre fotos
                      if (imagens.length > 1) ...[
                        if (_currentImageIndex > 0)
                          Positioned(
                            left: 6,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: InkWell(
                                onTap: () => _pageController.previousPage(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeInOut,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 18),
                                ),
                              ),
                            ),
                          ),
                        if (_currentImageIndex < imagens.length - 1)
                          Positioned(
                            right: 6,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: InkWell(
                                onTap: () => _pageController.nextPage(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeInOut,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 18),
                                ),
                              ),
                            ),
                          ),
                      ],
                      // Badge de Identificação no Topo Esquerdo da Foto
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: cor.withValues(alpha: 0.65), width: 1.0),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(ident.$1, style: const TextStyle(fontSize: 11)),
                              const SizedBox(width: 5),
                              Text(
                                ident.$2.toUpperCase(),
                                style: alnText(9.5, weight: FontWeight.w800, color: cor),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Menu de Opções no Topo Direito da Foto
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0x99000000),
                            shape: BoxShape.circle,
                          ),
                          child: _buildPopupMenu(context, ref, visao),
                        ),
                      ),
                      // Contador de fotos no Canto Inferior Direito
                      if (imagens.length > 1)
                        Positioned(
                          bottom: 8,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white24, width: 0.8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.photo_library_rounded, color: Colors.white, size: 10),
                                const SizedBox(width: 4),
                                Text(
                                  '${_currentImageIndex + 1}/${imagens.length}',
                                  style: alnText(9.5, weight: FontWeight.w700, color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      // Dots no Centro Inferior
                      if (imagens.length > 1)
                        Positioned(
                          bottom: 8,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              imagens.length,
                              (idx) => Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                                width: _currentImageIndex == idx ? 12 : 5,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: _currentImageIndex == idx ? Colors.white : Colors.white38,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              // CORPO DO CARD
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Se não tiver foto, mostra o Badge e Menu aqui
                    if (!temImagens)
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: cor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: cor.withValues(alpha: 0.45)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(ident.$1, style: const TextStyle(fontSize: 11)),
                                const SizedBox(width: 4),
                                Text(
                                  ident.$2.toUpperCase(),
                                  style: alnText(9.5, weight: FontWeight.w800, color: cor),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          _buildPopupMenu(context, ref, visao),
                        ],
                      ),
                    if (!temImagens) const SizedBox(height: 8),
                    // Título e Ícone
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (visao.icone != null || !temImagens) ...[
                          Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: cor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: cor.withValues(alpha: 0.3)),
                            ),
                            child: visao.icone != null
                                ? Text(visao.icone!, style: const TextStyle(fontSize: 16))
                                : Icon(
                                    visao.conquistada ? Icons.emoji_events_rounded : tipoIcon(visao.tipo),
                                    color: visao.conquistada ? kAlnGold : cor,
                                    size: 16,
                                  ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                visao.titulo,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(14.5, weight: FontWeight.w700, color: Colors.white),
                              ),
                              if ((visao.categoria ?? '').isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: kAlnBorder),
                                  ),
                                  child: Text(
                                    visao.categoria!,
                                    style: alnText(9.5, weight: FontWeight.w600, color: kAlnTextSec),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if ((visao.descricaoVivida ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        visao.descricaoVivida!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(
                          11.5,
                          color: const Color(0xFFD1D5DB),
                        ).copyWith(fontStyle: FontStyle.italic, height: 1.35),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        AlnPill(label: sonho?.status ?? visao.statusJornada.label, color: status),
                        if (visao.prioridade != null)
                          AlnPill(label: '${visao.prioridade!.emoji} ${visao.prioridade!.label}', color: kAlnTextSec),
                        if (visao.sonhoTitulo != null) AlnPill(label: '🚀 ${visao.sonhoTitulo}', color: kAlnTextSec),
                        if (visao.pilarTitulo != null)
                          AlnPill(label: '${visao.pilarIcone ?? '🏛️'} ${visao.pilarTitulo}', color: kAlnTextSec),
                      ],
                    ),
                    if (pct != null && !visao.conquistada) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: pct / 100,
                          minHeight: 4,
                          backgroundColor: kAlnBorder,
                          valueColor: AlwaysStoppedAnimation(status),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      sonho != null && !visao.conquistada
                          ? (sonho.totalMetas == 0
                                ? 'Defina metas para medir o progresso'
                                : '${sonho.progresso}% · ${sonho.metasAtingidas}/${sonho.totalMetas} metas atingidas')
                          : jornadaLabel(visao),
                      style: alnText(11, weight: FontWeight.w600, color: status),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        'Insight ${dataLonga(visao.dataInsight)}',
                        if (visao.dataAlvo != null) 'Alvo ${dataLonga(visao.dataAlvo!)}',
                        if (visao.dataConquista != null) 'Conquista ${dataLonga(visao.dataConquista!)}',
                      ].join('  ·  '),
                      style: alnText(10, color: kAlnTextSec),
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

  Widget _buildPopupMenu(BuildContext context, WidgetRef ref, Visao visao) {
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      icon: const Icon(Icons.more_horiz_rounded, color: Colors.white, size: 18),
      color: kAlnSurfaceAlt,
      onSelected: (op) {
        switch (op) {
          case 'editar':
            context
                .push('/alinhamento/visoes/${visao.id}/editar')
                .then((_) => ref.invalidate(visionBoardProvider));
          case 'conquistar':
            _update({'dataConquista': toApiDate(DateTime.now())});
          case 'desfazer':
            _update({'dataConquista': null});
          case 'ativa':
            _update({'ativa': !visao.ativa});
          case 'excluir':
            _remover();
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'editar', child: Text('Editar')),
        if (!visao.conquistada)
          const PopupMenuItem(value: 'conquistar', child: Text('Marcar como conquistada')),
        if (visao.conquistada)
          const PopupMenuItem(value: 'desfazer', child: Text('Desfazer conquista')),
        if (!visao.conquistada)
          PopupMenuItem(
            value: 'ativa',
            child: Text(visao.ativa ? 'Pausar visão' : 'Reativar visão'),
          ),
        const PopupMenuItem(value: 'excluir', child: Text('Excluir')),
      ],
    );
  }
}

List<Visao> _ordenarTodas(List<Visao> visoes) {
  final list = List<Visao>.from(visoes);
  list.sort((a, b) {
    if (a.conquistada != b.conquistada) {
      return a.conquistada ? 1 : -1;
    }
    final pesoA = a.prioridade?.index ?? 5;
    final pesoB = b.prioridade?.index ?? 5;
    if (pesoA != pesoB) return pesoA.compareTo(pesoB);
    return b.dataInsight.compareTo(a.dataInsight);
  });
  return list;
}

Future<bool> confirmarExclusao(BuildContext context, String titulo) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: Text('Excluir visão?', style: alnText(17, weight: FontWeight.w800)),
      content: Text('"$titulo" será removida do seu vision board.', style: alnText(14, color: kAlnTextSec)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
        ),
      ],
    ),
  );
  return ok == true;
}

class _ErroView extends StatelessWidget {
  final String mensagem;
  final VoidCallback onRetry;
  const _ErroView({required this.mensagem, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Não foi possível carregar seu vision board.', style: alnText(15, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              mensagem,
              textAlign: TextAlign.center,
              style: alnText(12, color: kAlnTextSec),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: onRetry,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}

void _abrirImagemAmpliada(
  BuildContext context,
  List<String> imagens,
  int initialIndex,
  String titulo,
) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (ctx) {
      int idx = initialIndex.clamp(0, imagens.length - 1);
      final ctrl = PageController(initialPage: idx);
      return StatefulBuilder(
        builder: (ctx, setModalState) => Dialog.fullscreen(
          backgroundColor: Colors.transparent,
          child: Stack(
            children: [
              PageView.builder(
                controller: ctrl,
                itemCount: imagens.length,
                onPageChanged: (i) => setModalState(() => idx = i),
                itemBuilder: (_, i) => InteractiveViewer(
                  minScale: 0.6,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.network(
                      imagens[i],
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_rounded,
                        color: Colors.white54,
                        size: 56,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 20,
                right: 20,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        imagens.length > 1
                            ? '$titulo (${idx + 1}/${imagens.length})'
                            : titulo,
                        style: alnText(15, weight: FontWeight.w800),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                      onPressed: () {
                        ctrl.dispose();
                        Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ),
              if (imagens.length > 1 && idx > 0)
                Positioned(
                  left: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: IconButton(
                      icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 38),
                      onPressed: () => ctrl.previousPage(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeInOut,
                      ),
                    ),
                  ),
                ),
              if (imagens.length > 1 && idx < imagens.length - 1)
                Positioned(
                  right: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: IconButton(
                      icon: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 38),
                      onPressed: () => ctrl.nextPage(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeInOut,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _VisoesInfinitasHeroSection extends ConsumerWidget {
  final bool expandido;
  final VoidCallback onToggle;

  const _VisoesInfinitasHeroSection({
    required this.expandido,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(visoesInfinitasProvider);
    const emerald = Color(0xFF10B981);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            emerald.withValues(alpha: 0.12),
            kAlnSurface,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: emerald.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: emerald.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.visibility_rounded, color: emerald, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Horizonte 7 · As 3 Visões Infinitas',
                      style: alnText(14.5, weight: FontWeight.w800),
                    ),
                    Text(
                      'O porquê infinito por trás de todo o seu Vision Board',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              if (asyncData.valueOrNull != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: emerald.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${asyncData.valueOrNull!.score}%',
                    style: alnText(12.5, weight: FontWeight.w900, color: emerald),
                  ),
                ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: expandido ? 'Recolher' : 'Expandir',
                onPressed: onToggle,
                icon: Icon(
                  expandido ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: kAlnTextSec,
                ),
              ),
            ],
          ),
          if (expandido) ...[
            const SizedBox(height: 14),
            asyncData.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: CircularProgressIndicator(color: emerald),
                ),
              ),
              error: (_, _) => Text(
                'Não foi possível carregar as 3 Visões Infinitas.',
                style: alnText(12, color: kAlnTextSec),
              ),
              data: (d) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${d.definidas}/3 definidas${d.sonhosSemVisao > 0 ? ' · ${d.sonhosSemVisao} sonho(s) sem visão infinita' : ''}',
                    style: alnText(12.5, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final cols = w >= 780 ? 3 : 1;
                  final cardWidth = ((w - (cols - 1) * 12) / cols).floorToDouble();
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final v in d.visoes)
                        SizedBox(
                          width: cardWidth,
                          child: _InfinitaMiniCard(
                            visao: v,
                            onTap: () async {
                              await context.push('/alinhamento/visoes-infinitas/${v.id}');
                              invalidarVi(ref);
                            },
                          ),
                        ),
                    ],
                  );
                },
              ),
                  const SizedBox(height: 14),
                  Text('🏛️ Os 5 Pilares da Visão Infinita', style: alnText(13.5, weight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  for (final p in d.pilaresInfo)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('${p.emoji} ${p.titulo}: ${p.dica}', style: alnText(12, color: kAlnTextSec)),
                    ),
                  const SizedBox(height: 8),
                  const AlnCitacao(
                    'Uma visão infinita é infinita por uma razão: se você não puder continuar sua jornada, alguém vai continuar por você.',
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Vida ideal, dia ideal e semana ideal dentro do Vision Board: a visão (frase-guia)
/// ligada ao que você realmente faz na semana (ideal × real).
class _VidaIdealSection extends ConsumerWidget {
  const _VidaIdealSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(semanaIdealProvider);
    const cor = kCorBemEstar;

    Future<void> abrir() async {
      await context.push('/alinhamento/semana-ideal');
      ref.invalidate(semanaIdealProvider);
    }

    return Material(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: abrir,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cor.withValues(alpha: 0.35)),
          ),
          child: async.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: CircularProgressIndicator(color: cor)),
            ),
            error: (_, _) => Text(
              'Não foi possível carregar sua vida, dia e semana ideal.',
              style: alnText(12, color: kAlnTextSec),
            ),
            data: (s) {
              final vida = (s.vidaIdeal ?? '').trim();
              final dia = (s.diaIdeal ?? '').trim();
              final blocos = s.slots.where((x) => x.pillarId != null || (x.atividade ?? '').isNotEmpty).length;
              final comparacao = s.comparacao.where((c) => c.idealMin > 0).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('🥰', style: TextStyle(fontSize: 20)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Vida, Dia e Semana Ideal',
                          style: alnText(14.5, weight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        '$blocos/21 blocos',
                        style: alnText(11.5, weight: FontWeight.w800, color: cor),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final textos = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _IdealTexto(
                            rotulo: '🌄 VIDA IDEAL',
                            texto: vida,
                            vazio: 'Toque para escrever a frase-guia da vida que você está desenhando.',
                          ),
                          const SizedBox(height: 10),
                          _IdealTexto(
                            rotulo: '☀️ DIA IDEAL',
                            texto: dia,
                            vazio: 'Toque para descrever do acordar ao dormir.',
                          ),
                        ],
                      );
                      final grade = _SemanaMiniGrade(s: s);
                      if (constraints.maxWidth >= 560) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: textos),
                            const SizedBox(width: 18),
                            grade,
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [textos, const SizedBox(height: 12), grade],
                      );
                    },
                  ),
                  if (comparacao.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in comparacao)
                          AlnPill(
                            label: '${c.icone ?? '🏛️'} ${c.titulo} · ${c.pct ?? 0}%',
                            color: corScore(c.pct),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Ideal × real nos últimos 7 dias', style: alnText(10.5, color: kAlnTextSec)),
                  ] else if (blocos == 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Desenhe sua semana ideal: é a base da autonomia, e liga a visão ao seu dia a dia.',
                      style: alnText(12, color: const Color(0xFFE8913A)),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _IdealTexto extends StatelessWidget {
  final String rotulo;
  final String texto;
  final String vazio;
  const _IdealTexto({required this.rotulo, required this.texto, required this.vazio});

  @override
  Widget build(BuildContext context) {
    final vazioFlag = texto.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: alnText(10.5, weight: FontWeight.w900, color: kCorBemEstar, spacing: 1.1)),
        const SizedBox(height: 3),
        Text(
          vazioFlag ? vazio : texto,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: alnText(12.5, color: vazioFlag ? kAlnTextSec : Colors.white70).copyWith(height: 1.4),
        ),
      ],
    );
  }
}

/// Mini mapa 7 dias × 3 blocos: preenchido = bloco desenhado na semana ideal.
class _SemanaMiniGrade extends StatelessWidget {
  final SemanaIdeal s;
  const _SemanaMiniGrade({required this.s});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 22),
            for (final d in kDiasSemanaIdeal)
              SizedBox(
                width: 34,
                child: Center(child: Text(d, style: alnText(9.5, weight: FontWeight.w800, color: kAlnTextSec))),
              ),
          ],
        ),
        for (final b in kBlocosIdeal)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 22, child: Text(b.$3, style: const TextStyle(fontSize: 12))),
              for (var d = 0; d < 7; d++)
                Builder(
                  builder: (_) {
                    final slot = s.slot(d, b.$1);
                    final p = s.pilar(slot?.pillarId);
                    final cheio = slot != null;
                    return Tooltip(
                      message: cheio
                          ? '${kDiasSemanaIdeal[d]} · ${b.$2}: ${slot.atividade ?? p?.titulo ?? ''}'
                          : '${kDiasSemanaIdeal[d]} · ${b.$2}: livre',
                      child: Container(
                        width: 30,
                        height: 22,
                        margin: const EdgeInsets.all(2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: cheio ? kCorBemEstar.withValues(alpha: 0.18) : kAlnBackground,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: cheio ? kCorBemEstar.withValues(alpha: 0.55) : kAlnBorder),
                        ),
                        child: cheio && p?.icone != null
                            ? Text(p!.icone!, style: const TextStyle(fontSize: 11))
                            : null,
                      ),
                    );
                  },
                ),
            ],
          ),
      ],
    );
  }
}

class _InfinitaMiniCard extends StatelessWidget {
  final VisaoInfinita visao;
  final VoidCallback onTap;

  const _InfinitaMiniCard({
    required this.visao,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const emerald = Color(0xFF10B981);
    final declaracao = (visao.declaracao ?? '').trim();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnBackground.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: emerald.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(visao.emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    visao.titulo,
                    style: alnText(13.5, weight: FontWeight.w800),
                  ),
                ),
                Text(
                  '${visao.score}%',
                  style: alnText(12.5, weight: FontWeight.w900, color: emerald),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              declaracao.isNotEmpty ? declaracao : 'Toque para definir sua visão...',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: alnText(
                12,
                color: declaracao.isNotEmpty ? Colors.white70 : kAlnTextSec,
              ).copyWith(height: 1.4),
            ),
            const SizedBox(height: 10),
            Text(
              '🚀 ${visao.sonhos.length} sonho(s) · ${visao.movimento['metas'] ?? 0} meta(s)',
              style: alnText(11, color: kAlnTextSec),
            ),
          ],
        ),
      ),
    );
  }
}


