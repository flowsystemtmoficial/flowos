import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/playbook_data.dart';

/// Apresentação Comercial em Tela Cheia (Deck Interativo / Slides Cinematográficos)
/// Desenvolvida para reuniões de vendas de alto ticket (presencial ou Google Meet).
/// Conta com orbs dinâmicos por fase de negociação, entrada estagiada de slides,
/// timeline laser no topo, modo auto-play e gaveta retrátil de roteiro do apresentador.
class CommercialPitchDeckScreen extends ConsumerStatefulWidget {
  final PlaybookData? initialData;
  final String? nicheId;
  final String? marketId;

  const CommercialPitchDeckScreen({
    super.key,
    this.initialData,
    this.nicheId,
    this.marketId,
  });

  @override
  ConsumerState<CommercialPitchDeckScreen> createState() => _CommercialPitchDeckScreenState();
}

class _CommercialPitchDeckScreenState extends ConsumerState<CommercialPitchDeckScreen>
    with TickerProviderStateMixin {
  late final PageController _pageController;
  late final AnimationController _pulseController;
  final FocusNode _focusNode = FocusNode();

  int _currentSlide = 0;
  static const int _totalSlides = 10;

  bool _isPlaying = false;
  Timer? _autoPlayTimer;
  bool _showSpeakerNotes = false;
  bool _isPureFullScreen = false;
  PlaybookData? _resolvedPlaybookData;

  // Roteiro Estratégico de Pitch Comercial por Slide (O que falar e a intenção psicológica)
  static const Map<int, ({String fase, String intencao, String pitch})> _speakerNotes = {
    0: (
      fase: 'ABERTURA & ENQUADRAMENTO',
      intencao: 'Fixar o mecanismo como uma nova categoria tecnológica, nunca como agência de marketing ou chatbot genérico.',
      pitch: '“Hoje não vamos falar de marketing tradicional ou de gastar mais com anúncios. Vamos apresentar uma infraestrutura de inteligência comercial desenhada para transformar os orçamentos que você já tem parados em receita imediata.”',
    ),
    1: (
      fase: 'O DIAGNÓSTICO DO CENÁRIO',
      intencao: 'Fazer o proprietário admitir que o ralo da empresa está no pós-orçamento e no WhatsApp.',
      pitch: '“Quantos pacientes saem da sua cadeira dizendo que vão pensar e nunca mais recebem retorno porque a recepção está sobrecarregada? O seu dinheiro não está escapando na falta de leads, mas sim no esquecimento.”',
    ),
    2: (
      fase: 'O IMPACTO FINANCEIRO (MONEY GAP)',
      intencao: 'Tornar a dor numérica e quantificável, provando que a inação custa muito mais caro que a solução.',
      pitch: '“Essa ineficiência custa entre R\$ 15 mil e R\$ 35 mil por mês que entram no caixa do seu concorrente. Se o nosso mecanismo recuperar apenas 2 desses tratamentos no mês, a solução se paga 100% e o restante é lucro líquido.”',
    ),
    3: (
      fase: 'A QUEBRA DE PARADIGMA',
      intencao: 'Eliminar a objeção de "contratar mais recepcionistas" ou "exigir mais do time".',
      pitch: '“Contratar mais pessoas só aumenta o custo fixo CLT e o estresse da gestão. O ser humano cansa, esquece e não responde às 22h ou no domingo. Precisamos de um motor inteligente que trabalhe 24/7 sem atritos.”',
    ),
    4: (
      fase: 'APRESENTAÇÃO DO MECANISMO ÚNICO',
      intencao: 'Apresentar a solução proprietária como um ativo indispensável e impossível de comparar.',
      pitch: '“É exatamente para isso que foi desenvolvido o nosso Mecanismo Oficial. Ele não é um software passivo onde você tem que ficar digitando dados; ele é um motor ativo que vai atrás do dinheiro parado e qualifica cada conversa.”',
    ),
    5: (
      fase: 'O FLUXO DE TRANSFORMAÇÃO',
      intencao: 'Demonstrar simplicidade operacional e velocidade de resposta na prática.',
      pitch: '“O fluxo é cirúrgico: assim que o orçamento entra, a IA analisa a hesitação, dispara uma cadência elegante e humanizada no WhatsApp, quebra as objeções e entrega o paciente agendado mastigado para a secretária.”',
    ),
    6: (
      fase: 'A INFRAESTRUTURA C-STACK',
      intencao: 'Passar autoridade de engenharia de software e tirar o peso técnico das costas do cliente.',
      pitch: '“Toda essa arquitetura de inteligência, banco vetorial e servidores na nuvem é mantida por nós. Sua clínica não precisa instalar servidores nem contratar programadores; você só aproveita os resultados.”',
    ),
    7: (
      fase: 'OS ENTREGÁVEIS & ATIVOS PROPRIETÁRIOS',
      intencao: 'Dar tangibilidade ao investimento, mostrando que a empresa está construindo patrimônio.',
      pitch: '“Estes 5 motores que entregamos passam a ser ativos proprietários da sua clínica: cadências de D+1 a D+30, proteção anti-no-show e painel executivo com métricas de retorno em tempo real.”',
    ),
    8: (
      fase: 'MODELOS DE PLANOS & INVESTIMENTO',
      intencao: 'Ancorar o plano Chave na Mão (DFY) como a escolha óbvia para quem tem alto valor.',
      pitch: '“Temos desde formatos com treinamento até o modelo Chave na Mão (Done For You), onde nós cuidamos da calibração completa e você foca exclusivamente em atender os pacientes na cadeira.”',
    ),
    9: (
      fase: 'FECHAMENTO & PRÓXIMO PASSO',
      intencao: 'Eliminar o risco com garantia incondicional e conduzir para a ativação imediata.',
      pitch: '“Nosso compromisso é de resultado: temos garantia de acompanhamento até a validação do primeiro lote. Em até 7 dias úteis seu motor estará ativo. Vamos dar início à implantação agora?”',
    ),
  };

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    _pulseController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _nextSlide() {
    if (_currentSlide < _totalSlides - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _prevSlide() {
    if (_currentSlide > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _toggleAutoPlay() {
    setState(() {
      _isPlaying = !_isPlaying;
      if (_isPlaying) {
        _autoPlayTimer = Timer.periodic(const Duration(seconds: 12), (_) {
          if (_currentSlide < _totalSlides - 1) {
            _nextSlide();
          } else {
            _pageController.animateToPage(0, duration: const Duration(milliseconds: 500), curve: Curves.easeOut);
          }
        });
      } else {
        _autoPlayTimer?.cancel();
      }
    });
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
          event.logicalKey == LogicalKeyboardKey.space ||
          event.logicalKey == LogicalKeyboardKey.pageDown) {
        _nextSlide();
      } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
          event.logicalKey == LogicalKeyboardKey.pageUp) {
        _prevSlide();
      } else if (event.logicalKey == LogicalKeyboardKey.home) {
        _pageController.animateToPage(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
      } else if (event.logicalKey == LogicalKeyboardKey.end) {
        _pageController.animateToPage(_totalSlides - 1, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
      } else if (event.logicalKey == LogicalKeyboardKey.keyN) {
        setState(() => _showSpeakerNotes = !_showSpeakerNotes);
      } else if (event.logicalKey == LogicalKeyboardKey.keyF ||
          event.logicalKey == LogicalKeyboardKey.f11) {
        setState(() => _isPureFullScreen = !_isPureFullScreen);
      } else if (event.logicalKey == LogicalKeyboardKey.keyP) {
        _toggleAutoPlay();
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        context.pop();
      }
    }
  }

  /// Paleta de iluminação ambiente reativa por fase do pitch
  List<Color> get _currentPhaseColors {
    switch (_currentSlide) {
      case 0: // Capa (Início de Autoridade e Confiança)
        return const [Color(0xFF06B6D4), Color(0xFF6366F1)];
      case 1: // Cenário (Atenção e Sintomas)
        return const [Color(0xFFF59E0B), Color(0xFF6366F1)];
      case 2: // Money Gap (Urgência & Vazamento Financeiro)
        return const [Color(0xFFEF4444), Color(0xFFEA580C)];
      case 3: // Método Antigo (Contraste Vermelho vs Ciano)
        return const [Color(0xFFDC2626), Color(0xFF06B6D4)];
      case 4: // Mecanismo Único
      case 5: // Fluxo de Transformação
      case 6: // Tech Stack (Alta Tecnologia & Futuro)
        return const [Color(0xFF8B5CF6), Color(0xFF06B6D4)];
      case 7: // Entregáveis
      case 8: // Planos (Lucro, Retorno & Alto Ticket)
        return const [Color(0xFF10B981), Color(0xFFFBBF24)];
      case 9: // Fechamento & Ativação (Confiança & Decisão)
      default:
        return const [Color(0xFF7C3AED), Color(0xFF10B981)];
    }
  }

  PlaybookData _resolveData(
    AsyncValue<BusinessData> bizAsync,
    AsyncValue<Map<String, dynamic>> marketsAsync,
  ) {
    final biz = bizAsync.asData?.value;
    final marketRows = (marketsAsync.asData?.value['markets'] as List? ?? []).whereType<Map<String, dynamic>>().toList();
    MarketNiche? targetNiche;
    String? targetMarketName;

    for (final m in marketRows) {
      final mName = '${m['name'] ?? ''}'.trim();
      final details = m['details'] is Map ? (m['details'] as Map) : const {};
      final structured = MarketStructuredData.fromDetails(details);
      for (final n in structured.niches) {
        if (widget.nicheId != null && (n.id == widget.nicheId || n.name.toLowerCase().trim() == widget.nicheId!.toLowerCase().trim())) {
          targetNiche = n;
          targetMarketName = mName;
          break;
        }
        targetNiche ??= n;
        targetMarketName ??= mName;
      }
      if (targetNiche != null && widget.nicheId != null && targetNiche.id == widget.nicheId) {
        break;
      }
    }

    BizOffer? targetOffer;
    BizInfra? targetInfra;
    BizBrand? targetBrand;

    if (biz != null) {
      if (targetNiche != null) {
        for (final o in biz.offers) {
          if (o.offerTarget.toLowerCase().contains(targetNiche.name.toLowerCase()) ||
              (o.marketId != null && o.marketId!.isNotEmpty && o.marketId == widget.marketId)) {
            targetOffer = o;
            break;
          }
        }

        for (final i in biz.infrastructures) {
          if (targetNiche.infrastructureIds.contains(i.id) ||
              (i.foundation.niche.trim().isNotEmpty && i.foundation.niche.toLowerCase() == targetNiche.name.toLowerCase()) ||
              i.name.toLowerCase().contains(targetNiche.name.toLowerCase())) {
            targetInfra = i;
            break;
          }
        }

        if (targetInfra != null) {
          for (final b in biz.brands) {
            if (b.infrastructureId == targetInfra.id) {
              targetBrand = b;
              break;
            }
          }
        }
      }

      // Se ainda não encontrou uma marca específica, busca marca pelo nicho ou qualquer marca com logo
      if (targetBrand == null || targetBrand.logoUrl.trim().isEmpty) {
        final queryNiche = (widget.nicheId ?? targetNiche?.name ?? '').toLowerCase().trim();
        for (final b in biz.brands) {
          if (b.logoUrl.trim().isNotEmpty) {
            if (queryNiche.isNotEmpty &&
                (b.name.toLowerCase().contains(queryNiche) ||
                 b.notes.toLowerCase().contains(queryNiche) ||
                 b.infrastructureName.toLowerCase().contains(queryNiche))) {
              targetBrand = b;
              break;
            }
          }
        }
      }

      // Fallback: qualquer marca com logo cadastrada no sistema
      targetBrand ??= biz.brands.cast<BizBrand?>().firstWhere(
        (b) => b != null && b.logoUrl.trim().isNotEmpty,
        orElse: () => biz.brands.isNotEmpty ? biz.brands.first : null,
      );
    }

    // Se já recebemos dados prontos do playbook (initialData)
    if (widget.initialData != null) {
      if (widget.initialData!.hasBrandLogo) {
        return widget.initialData!;
      }
      // Se não possui logo ainda, mas encontramos a marca do mecanismo no sistema, enriquece os dados:
      if (targetBrand != null && targetBrand.logoUrl.trim().isNotEmpty) {
        final res = Map<String, dynamic>.from(widget.initialData!.rawRespostas);
        res['brand_logo_url'] = targetBrand.logoUrl.trim();
        if ((res['brand_name'] as String? ?? '').trim().isEmpty) {
          res['brand_name'] = targetBrand.name.trim();
        }
        return PlaybookData(
          app: widget.initialData!.app,
          version: widget.initialData!.version,
          salvoEm: widget.initialData!.salvoEm,
          respostas: res,
        );
      }
      return widget.initialData!;
    }

    if (targetNiche != null) {
      return PlaybookData.fromSystem(
        niche: targetNiche,
        infra: targetInfra,
        offer: targetOffer,
        brand: targetBrand,
        allBrands: biz?.brands,
        marketName: targetMarketName ?? widget.marketId,
      );
    }

    return PlaybookData.gerarParaNicho(
      nomeNicho: 'Clínicas Odontológicas',
      infra: targetInfra,
      offer: targetOffer,
      brand: targetBrand,
      allBrands: biz?.brands,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bizAsync = ref.watch(businessProvider);
    final marketsAsync = ref.watch(businessMarketsProvider);
    final d = _resolveData(bizAsync, marketsAsync);
    _resolvedPlaybookData = d;
    final colors = _currentPhaseColors;

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: const Color(0xFF07080C),
        body: Stack(
          children: [
            // Orbs de Iluminação Ambiental com Animação Contínua e Cor Reativa por Fase
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                final pulse = _pulseController.value;
                return Stack(
                  children: [
                    // Orb Superior Direito
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOut,
                      top: -140 + (pulse * 20),
                      right: -120 + (pulse * 25),
                      child: Container(
                        width: 580 + (pulse * 40),
                        height: 580 + (pulse * 40),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              colors.first.withValues(alpha: 0.16),
                              colors.first.withValues(alpha: 0.04),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Orb Inferior Esquerdo
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOut,
                      bottom: -160 + (pulse * 18),
                      left: -120 + (pulse * 20),
                      child: Container(
                        width: 600 + (pulse * 50),
                        height: 600 + (pulse * 50),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              colors.last.withValues(alpha: 0.14),
                              colors.last.withValues(alpha: 0.03),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),

            // Carrossel de Slides com Animação de Entrada por Página e Avanço por Toque na Tela
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapUp: (details) {
                final screenWidth = MediaQuery.sizeOf(context).width;
                // Toque nos 25% da esquerda volta slide; restante da tela avança
                if (details.localPosition.dx < screenWidth * 0.25) {
                  _prevSlide();
                } else {
                  _nextSlide();
                }
              },
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _currentSlide = i),
                children: [
                  _SlideAnimatedContent(slideIndex: 0, child: _buildSlide01Capa(d)),
                  _SlideAnimatedContent(slideIndex: 1, child: _buildSlide02Cenario(d)),
                  _SlideAnimatedContent(slideIndex: 2, child: _buildSlide03MoneyGap(d)),
                  _SlideAnimatedContent(slideIndex: 3, child: _buildSlide04MetodoAntigo(d)),
                  _SlideAnimatedContent(slideIndex: 4, child: _buildSlide05NovoMecanismo(d)),
                  _SlideAnimatedContent(slideIndex: 5, child: _buildSlide06TransformacaoFluxo(d)),
                  _SlideAnimatedContent(slideIndex: 6, child: _buildSlide07InfraestruturaTech(d)),
                  _SlideAnimatedContent(slideIndex: 7, child: _buildSlide08Entregaveis(d)),
                  _SlideAnimatedContent(slideIndex: 8, child: _buildSlide09ModelosPlanos(d)),
                  _SlideAnimatedContent(slideIndex: 9, child: _buildSlide10Fechamento(d)),
                ],
              ),
            ),

            // Linha Laser de Progresso Neon no Topo Absoluto
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _buildTopLaserProgress(colors),
            ),

            // Barra Superior de Controles e Header (Ocultada em Modo Tela Cheia)
            if (!_isPureFullScreen)
              Positioned(
                top: 3,
                left: 0,
                right: 0,
                child: _buildTopHeader(d),
              ),

            // Barra Inferior de Navegação & Dots (Ocultada em Modo Tela Cheia)
            if (!_isPureFullScreen)
              Positioned(
                bottom: _showSpeakerNotes ? 170 : 20,
                left: 28,
                right: 28,
                child: _buildBottomNav(),
              ),

            // Gaveta Retrátil de Roteiro do Apresentador (Ocultada em Modo Tela Cheia)
            if (!_isPureFullScreen && _showSpeakerNotes)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _buildSpeakerNotesDrawer(),
              ),

            // Controles Flutuantes Minimalistas no Modo Tela Cheia (Foco Exclusivo no Centro)
            if (_isPureFullScreen) ...[
              // Badge da Logo do Mecanismo e Slide no Canto Superior Esquerdo
              Positioned(
                top: 14,
                left: 16,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF13141F).withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (d.hasBrandLogo) ...[
                        _buildDeckLogoBadge(d.brandLogoUrl, size: 20, withGlow: false),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        d.nomeMecanismoFinal,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _currentPhaseColors.first.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${_currentSlide + 1}/$_totalSlides',
                          style: TextStyle(
                            color: _currentPhaseColors.first,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Botão Sair da Tela Cheia no Canto Superior Direito
              Positioned(
                top: 14,
                right: 16,
                child: Tooltip(
                  message: 'Sair da Tela Cheia (F)',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => setState(() => _isPureFullScreen = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF13141F).withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.fullscreen_exit_rounded, color: Colors.white70, size: 18),
                            SizedBox(width: 4),
                            Text(
                              'Sair',
                              style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Barra de Progresso Superior Neon Fluida
  Widget _buildTopLaserProgress(List<Color> colors) {
    final progress = (_currentSlide + 1) / _totalSlides;
    return Container(
      height: 3.5,
      width: double.infinity,
      color: Colors.white.withValues(alpha: 0.05),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          widthFactor: progress,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colors.first, colors.last],
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.first.withValues(alpha: 0.8),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(PlaybookData d) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.85),
            Colors.black.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            // Botão Fechar / Voltar
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF13141F),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white70, size: 20),
                tooltip: 'Voltar ao sistema (ESC)',
                onPressed: () => context.pop(),
              ),
            ),
            const SizedBox(width: 12),

            // Logo do Mecanismo
            if (d.hasBrandLogo) ...[
              _buildDeckLogoBadge(d.brandLogoUrl, size: 30, withGlow: true),
              const SizedBox(width: 10),
            ],

            // Badge do Mecanismo
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    _currentPhaseColors.first.withValues(alpha: 0.22),
                    _currentPhaseColors.last.withValues(alpha: 0.12),
                  ],
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _currentPhaseColors.first.withValues(alpha: 0.45)),
              ),
              child: Text(
                d.nomeMecanismoFinal.toUpperCase(),
                style: TextStyle(
                  color: _currentPhaseColors.first,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Pitch Executivo B2B · ${d.nomeNicho}',
                style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                overflow: TextOverflow.ellipsis,
              ),
            ),

            // Botão Roteiro do Apresentador (Speaker Notes)
            TextButton.icon(
              onPressed: () => setState(() => _showSpeakerNotes = !_showSpeakerNotes),
              style: TextButton.styleFrom(
                backgroundColor: _showSpeakerNotes ? const Color(0xFF8B5CF6).withValues(alpha: 0.25) : const Color(0xFF13141F),
                foregroundColor: _showSpeakerNotes ? const Color(0xFFA78BFA) : Colors.white70,
                side: BorderSide(color: _showSpeakerNotes ? const Color(0xFF8B5CF6) : Colors.white12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: Icon(
                _showSpeakerNotes ? Icons.record_voice_over_rounded : Icons.record_voice_over_outlined,
                size: 16,
              ),
              label: Text(
                _showSpeakerNotes ? 'Ocultar Roteiro (N)' : 'Roteiro de Pitch (N)',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 10),

            // Botão Tela Cheia (Foco Exclusivo no Conteúdo Central)
            TextButton.icon(
              onPressed: () => setState(() => _isPureFullScreen = true),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFF13141F),
                foregroundColor: const Color(0xFF00E5FF),
                side: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.fullscreen_rounded, size: 17),
              label: const Text(
                'Tela Cheia (F)',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 10),

            // Botão Auto-Play
            IconButton(
              icon: Icon(
                _isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                color: _isPlaying ? const Color(0xFF34D399) : Colors.white60,
                size: 24,
              ),
              tooltip: _isPlaying ? 'Pausar apresentação automática' : 'Auto-Play (12s por slide)',
              onPressed: _toggleAutoPlay,
            ),
            const SizedBox(width: 10),

            // Indicador de Slide
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF13141F),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _currentPhaseColors.first.withValues(alpha: 0.35)),
              ),
              child: Text(
                '${_currentSlide + 1} / $_totalSlides',
                style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Barra Inferior com Dots de Expansão Fluida e Ações
  Widget _buildBottomNav() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0F1018).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Dots Interativos com Expansão de Largura no Slide Ativo
            Row(
              children: List.generate(_totalSlides, (index) {
                final isActive = index == _currentSlide;
                final isPassed = index < _currentSlide;
                final color = _currentPhaseColors.first;

                return GestureDetector(
                  onTap: () => _pageController.animateToPage(
                    index,
                    duration: const Duration(milliseconds: 360),
                    curve: Curves.easeOutCubic,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    height: 8,
                    width: isActive ? 32 : 10,
                    decoration: BoxDecoration(
                      color: isActive
                          ? color
                          : (isPassed ? color.withValues(alpha: 0.45) : Colors.white12),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: color.withValues(alpha: 0.7),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                  ),
                );
              }),
            ),

            // Controles de Avanço & Recuo com Atalhos
            Row(
              children: [
                IconButton.filledTonal(
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF181926),
                    foregroundColor: Colors.white70,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 14),
                  tooltip: 'Slide anterior (←)',
                  onPressed: _currentSlide > 0 ? _prevSlide : null,
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _currentPhaseColors.first,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 6,
                    shadowColor: _currentPhaseColors.first.withValues(alpha: 0.5),
                  ),
                  icon: Icon(
                    _currentSlide == _totalSlides - 1 ? Icons.check_circle_rounded : Icons.arrow_forward_ios_rounded,
                    size: 14,
                  ),
                  label: Text(
                    _currentSlide == _totalSlides - 1 ? 'Concluir Pitch' : 'Próximo',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                  onPressed: _currentSlide == _totalSlides - 1 ? () => context.pop() : _nextSlide,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Gaveta Retrátil de Roteiro do Apresentador (Speaker Notes)
  Widget _buildSpeakerNotesDrawer() {
    final note = _speakerNotes[_currentSlide] ??
        (fase: 'APRESENTAÇÃO', intencao: 'Conduzir com autoridade.', pitch: 'Apresente os pontos com clareza.');

    return Container(
      height: 155,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0D14),
        border: Border(
          top: BorderSide(color: const Color(0xFF8B5CF6).withValues(alpha: 0.4), width: 1.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.8),
            blurRadius: 30,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.record_voice_over_rounded, color: Color(0xFFA78BFA), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Text(
                        'FASE: ${note.fase}',
                        style: const TextStyle(color: Color(0xFFA78BFA), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.1),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '· INTENÇÃO: ${note.intencao}',
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    note.pitch,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5, fontStyle: FontStyle.italic, height: 1.35),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white38, size: 20),
              tooltip: 'Fechar roteiro',
              onPressed: () => setState(() => _showSpeakerNotes = false),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SLIDES DA APRESENTAÇÃO COM DESIGN ELEVADO
  // ===========================================================================

  /// SLIDE 1: CAPA EXECUTIVA
  Widget _buildSlide01Capa(PlaybookData d) {
    return _slideScaffold(
      topLogo: d.hasBrandLogo ? _buildDeckLogoBadge(d.brandLogoUrl, size: 56, withGlow: true) : null,
      tag: 'APRESENTAÇÃO EXECUTIVA · NOVA CATEGORIA DE MERCADO',
      title: d.nomeMecanismoFinal,
      subtitle: 'Como transformar orçamentos parados e pacientes hesitantes em faturamento líquido previsível.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 840),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 26),
          decoration: BoxDecoration(
            color: const Color(0xFF11121A),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF06B6D4).withValues(alpha: 0.45), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF06B6D4).withValues(alpha: 0.18),
                blurRadius: 40,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'VERTICAL: ${d.nomeNicho.toUpperCase()}',
                      style: const TextStyle(color: Color(0xFF34D399), fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Spacer(),
                  const Text('FGA Soluções Tecnológicas · Confidencial', style: TextStyle(color: Colors.white38, fontSize: 11.5)),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                '“Nós ajudamos ${d.promessaNicho} a ${d.promessaResultado} por meio do ${d.promessaMecanismo} sem depender de ${d.promessaMetodoAntigo}.”',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              const Divider(color: Colors.white10),
              const SizedBox(height: 14),
              Row(
                children: [
                  _metricPill(Icons.trending_up_rounded, 'Recuperação Ativa', 'R\$ 10k a R\$ 30k/mês'),
                  const SizedBox(width: 12),
                  _metricPill(Icons.bolt_rounded, 'Velocidade', 'Resposta em < 60s'),
                  const SizedBox(width: 12),
                  _metricPill(Icons.verified_rounded, 'Implementação', '100% Guiada'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// SLIDE 2: O CENÁRIO E O PROBLEMA DE MERCADO
  Widget _buildSlide02Cenario(PlaybookData d) {
    return _slideScaffold(
      tag: '01 · O CENÁRIO ATUAL',
      title: 'Onde o dinheiro realmente escapa todos os dias',
      subtitle: 'O maior vazamento de caixa das clínicas não é falta de leads, mas sim o abandono no WhatsApp.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _cardHighlight(
                  icon: Icons.money_off_csred_rounded,
                  iconColor: const Color(0xFFF87171),
                  tag: 'O DIAGNÓSTICO',
                  title: 'O ralo invisível do faturamento',
                  body: d.gapProblema.isNotEmpty
                      ? d.gapProblema
                      : 'Orçamentos de alto valor que esfriam após o envio da proposta porque o paciente diz "vou pensar" e nunca mais é contatado.',
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: _cardHighlight(
                  icon: Icons.hourglass_bottom_rounded,
                  iconColor: const Color(0xFFFBBF24),
                  tag: 'A REALIDADE OPERACIONAL',
                  title: 'Atendentes sobrecarregadas',
                  body: d.gapTentativaAtual.isNotEmpty
                      ? d.gapTentativaAtual
                      : 'A recepção divide a atenção entre atender balcão, atender telefone e tentar lembrar quem precisa de cobrança no WhatsApp.',
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: _cardHighlight(
                  icon: Icons.person_off_rounded,
                  iconColor: const Color(0xFF818CF8),
                  tag: 'O CUSTO DA PERDA',
                  title: 'Mais de 60% nunca recebem retorno',
                  body: 'Enquanto o custo de anúncios no Instagram e Google aumenta a cada mês, leads já pagos esfriam e fecham com o concorrente.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// SLIDE 3: O CUSTO DA INAÇÃO (MONEY GAP)
  Widget _buildSlide03MoneyGap(PlaybookData d) {
    return _slideScaffold(
      tag: '02 · O IMPACTO FINANCEIRO',
      title: 'Quanto custa NÃO resolver esse gargalo?',
      subtitle: 'A matemática da perda mensal calculada com base na rotina e no fluxo de orçamentos da clínica.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 880),
          padding: const EdgeInsets.all(34),
          decoration: BoxDecoration(
            color: const Color(0xFF141116),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.45), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFEF4444).withValues(alpha: 0.16),
                blurRadius: 36,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 28),
                  const SizedBox(width: 10),
                  Text(
                    'PERDA MENSAL ESTIMADA NA CLÍNICA',
                    style: TextStyle(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.95),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                d.gapPerda.isNotEmpty ? d.gapPerda : r'R$ 15.000 a R$ 35.000 / mês',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'em contratos e tratamentos que já estavam 80% decididos e só precisavam do acompanhamento certo.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14.5),
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1D1720),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF97316).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calculate_rounded, color: Color(0xFFF97316), size: 24),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        'A MATEMÁTICA DO RETORNO: Se recuperarmos apenas 2 ou 3 desses orçamentos no mês, o investimento na solução se paga completamente e todo o restante vira lucro direto no caixa.',
                        style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4, fontWeight: FontWeight.w500),
                      ),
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

  /// SLIDE 4: MÉTODO ANTIGO VS. NOVO MECANISMO
  Widget _buildSlide04MetodoAntigo(PlaybookData d) {
    return _slideScaffold(
      tag: '03 · A QUEBRA DE PARADIGMA',
      title: 'Por que o método antigo não funciona mais',
      subtitle: 'Contratar mais secretárias ou cobrar mais esforço manual só aumenta o custo fixo e a sobrecarga.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(26),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161215),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.cancel_rounded, color: Color(0xFFEF4444), size: 20),
                          const SizedBox(width: 8),
                          Text('MÉTODO ANTIGO (MANUAL)', style: TextStyle(color: Colors.red.shade300, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _itemCheck(Icons.close, Colors.redAccent, 'Atendimento passivo: a clínica só responde se o paciente procurar.'),
                      _itemCheck(Icons.close, Colors.redAccent, 'Cobrança manual aleatória sem cadência pré-programada.'),
                      _itemCheck(Icons.close, Colors.redAccent, 'Noites e finais de semana sem nenhum atendimento ativo.'),
                      _itemCheck(Icons.close, Colors.redAccent, 'Custo alto com novos funcionários CLT e risco de rotatividade.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(26),
                  decoration: BoxDecoration(
                    color: const Color(0xFF101620),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF06B6D4).withValues(alpha: 0.45)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF06B6D4).withValues(alpha: 0.12),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: Color(0xFF06B6D4), size: 20),
                          const SizedBox(width: 8),
                          Text('NOVO MECANISMO (${d.nomeMecanismoFinal.toUpperCase()})', style: const TextStyle(color: Color(0xFF06B6D4), fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _itemCheck(Icons.check, const Color(0xFF06B6D4), 'Cadência ativa inteligente (D+1, D+3, D+7, D+15, D+30).'),
                      _itemCheck(Icons.check, const Color(0xFF06B6D4), 'Quebra humanizada de objeções clínicas e financeiras via WhatsApp.'),
                      _itemCheck(Icons.check, const Color(0xFF06B6D4), 'Velocidade instantânea de resposta (< 60 segundos), 24h por dia.'),
                      _itemCheck(Icons.check, const Color(0xFF06B6D4), 'Transbordo limpo e mastigado para a recepção apenas agendar.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// SLIDE 5: O MECANISMO ÚNICO
  Widget _buildSlide05NovoMecanismo(PlaybookData d) {
    return _slideScaffold(
      tag: '04 · O MECANISMO EXCLUSIVO',
      title: d.nomeMecanismoFinal,
      subtitle: d.whyDiffNovo.isNotEmpty
          ? d.whyDiffNovo
          : 'Um motor conversacional de reconversão desenhado especificamente para a rotina da sua clínica.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  color: const Color(0xFF13141F),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    d.hasBrandLogo
                        ? _buildDeckLogoBadge(d.brandLogoUrl, size: 58, withGlow: true)
                        : Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.hub_rounded, color: Color(0xFFA78BFA), size: 36),
                          ),
                    const SizedBox(width: 22),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Por que softwares tradicionais não resolvem?',
                            style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            d.whyDiffDificilComparar.isNotEmpty
                                ? d.whyDiffDificilComparar
                                : 'CRMs e sistemas odontológicos tradicionais são apenas bancos de dados passivos. O nosso mecanismo é um motor ativo que vai atrás de cada centavo parado.',
                            style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  color: const Color(0xFF13141F),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF06B6D4).withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06B6D4).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.attach_money_rounded, color: Color(0xFF06B6D4), size: 36),
                    ),
                    const SizedBox(width: 22),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'O que a sua empresa realmente ganha?',
                            style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            d.whyDiffPorQueComprar.isNotEmpty
                                ? d.whyDiffPorQueComprar
                                : 'Você não contrata inteligência artificial ou linhas de código; você contrata receita recuperada todo mês e agenda com presença confirmada.',
                            style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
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
      ),
    );
  }

  /// SLIDE 6: O FLUXO DE TRANSFORMAÇÃO (PASSO A PASSO)
  Widget _buildSlide06TransformacaoFluxo(PlaybookData d) {
    final steps = [
      ('01. ENTRADA', d.tfInput.isNotEmpty ? d.tfInput : 'Lead ou orçamento pendente registrado no sistema.'),
      ('02. IA & ANÁLISE', d.tfIntelligence.isNotEmpty ? d.tfIntelligence : 'IA identifica o procedimento e a hesitação específica do cliente.'),
      ('03. AUTOMAÇÃO', d.tfAutomation.isNotEmpty ? d.tfAutomation : 'Cadência ativa no WhatsApp com linguagem humanizada.'),
      ('04. AÇÃO', d.tfAction.isNotEmpty ? d.tfAction : 'Agendamento imediato ou transbordo com resumo completo para a secretária.'),
      ('05. RESULTADO', d.tfOutput.isNotEmpty ? d.tfOutput : 'Tratamento fechado, cadeira ocupada e receita no caixa.'),
    ];

    return _slideScaffold(
      tag: '05 · COMO FUNCIONA NA PRÁTICA',
      title: 'O Fluxo de Conversão Ativa',
      subtitle: 'Um processo desenhado para operar sem atritos e sem sobrecarregar a equipe.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Row(
            children: [
              for (int i = 0; i < steps.length; i++) ...[
                if (i > 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.arrow_forward_rounded, color: Color(0xFF06B6D4), size: 18),
                  ),
                Expanded(
                  child: Container(
                    height: 220,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF13141F),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: i == steps.length - 1 ? const Color(0xFF10B981) : const Color(0xFF06B6D4).withValues(alpha: 0.35),
                        width: i == steps.length - 1 ? 1.6 : 1.0,
                      ),
                      boxShadow: i == steps.length - 1
                          ? [
                              BoxShadow(
                                color: const Color(0xFF10B981).withValues(alpha: 0.18),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i].$1,
                          style: TextStyle(
                            color: i == steps.length - 1 ? const Color(0xFF10B981) : const Color(0xFF06B6D4),
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: Text(
                            steps[i].$2,
                            style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// SLIDE 7: A INFRAESTRUTURA TECNOLÓGICA
  Widget _buildSlide07InfraestruturaTech(PlaybookData d) {
    final tech = [
      ('CRM & System of Record', d.tsCrmDesc, Icons.storage_rounded),
      ('AI Conversational Agent', d.tsAiAgentDesc, Icons.smart_toy_rounded),
      ('Motor de Automação', d.tsAutomationDesc, Icons.precision_manufacturing_rounded),
      ('Base de Conhecimento RAG', d.tsDataKnowledgeDesc, Icons.menu_book_rounded),
      ('Integrações WhatsApp & Webhooks', d.tsIntegrationsDesc, Icons.send_rounded),
      ('Relatórios Executivos de ROI', d.tsReportingDesc, Icons.insights_rounded),
    ];

    return _slideScaffold(
      tag: '06 · A INFRAESTRUTURA ROBUSTA',
      title: 'Tecnologia Empresarial sem Complexidade para Você',
      subtitle: 'Nós cuidamos de toda a infraestrutura, hospedagem e manutenção para você focar no atendimento.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 960),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.8,
            ),
            itemCount: tech.length,
            itemBuilder: (context, i) {
              final t = tech[i];
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF13141F),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(t.$3, color: const Color(0xFF8B5CF6), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t.$1,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Text(
                        t.$2,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5, height: 1.3),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// SLIDE 8: O QUE VOCÊ RECEBE (ENTREGÁVEIS)
  Widget _buildSlide08Entregaveis(PlaybookData d) {
    final deliverables = [
      d.wgDeliverable1.isNotEmpty ? d.wgDeliverable1 : 'Motor de Recuperação de Orçamentos OdontoFlow™ (D+1 a D+30)',
      d.wgDeliverable2.isNotEmpty ? d.wgDeliverable2 : 'Escudo Anti No-Show & Encaixe Ativo (Confirmação 24h/48h)',
      d.wgDeliverable3.isNotEmpty ? d.wgDeliverable3 : 'Recepção Digital 24/7 de Alta Conversão no WhatsApp',
      d.wgDeliverable4.isNotEmpty ? d.wgDeliverable4 : 'Protocolo de Reativação Contínua e Recall Semestral',
      d.wgDeliverable5.isNotEmpty ? d.wgDeliverable5 : 'Painel Executivo de R\$ Recuperados em Tempo Real',
    ];

    return _slideScaffold(
      tag: '07 · O ESCOPO DA SOLUÇÃO',
      title: 'O que você recebe pronto para operar',
      subtitle: 'Entregamos um sistema chave na mão configurado para as regras comerciais da sua empresa.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < deliverables.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                  decoration: BoxDecoration(
                    color: const Color(0xFF13141F),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          deliverables[i],
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 19),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// SLIDE 9: MODELOS DE PLANOS & INVESTIMENTO (DIY / DWY / DFY)
  Widget _buildSlide09ModelosPlanos(PlaybookData d) {
    final plans = d.plans;

    return _slideScaffold(
      tag: '08 · OPÇÕES DE INVESTIMENTO',
      title: 'Planos estruturados para o momento do seu negócio',
      subtitle: 'Escolha entre autonomia total, acompanhamento assistido ou operação chave na mão.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Row(
            children: [
              for (int i = 0; i < plans.length && i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(child: _planCardDeck(plans[i])),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// SLIDE 10: FECHAMENTO & PRÓXIMO PASSO
  Widget _buildSlide10Fechamento(PlaybookData d) {
    return _slideScaffold(
      tag: '09 · PRÓXIMO PASSO',
      title: 'Pronto para estancar o vazamento de receita?',
      subtitle: 'Agendamos o diagnóstico da sua operação e o cronograma de liberação do sistema.',
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 840),
          padding: const EdgeInsets.all(38),
          decoration: BoxDecoration(
            color: const Color(0xFF13141F),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFF10B981), width: 2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF10B981).withValues(alpha: 0.22),
                blurRadius: 44,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.rocket_launch_rounded, color: Color(0xFF10B981), size: 48),
              const SizedBox(height: 20),
              const Text(
                'Cronograma de Ativação em 7 Dias Úteis',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                'Em até 7 dias úteis seu motor de conversão estará calibrado, conectado ao WhatsApp oficial e recuperando orçamentos.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14.5, height: 1.4),
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1F26),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_user_rounded, color: Color(0xFF10B981), size: 20),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        d.offerGuarantee.isNotEmpty
                            ? d.offerGuarantee
                            : 'Garantia de acompanhamento integral até a validação do primeiro lote de orçamentos.',
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 17),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 8,
                  shadowColor: const Color(0xFF10B981).withValues(alpha: 0.5),
                ),
                icon: const Icon(Icons.check_circle_rounded, size: 20),
                label: const Text('Iniciar Implementação Agora', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // HELPERS VISUAIS E COMPONENTES
  // ===========================================================================

  Widget _buildDeckLogoBadge(String logoUrl, {double size = 32, bool withGlow = false}) {
    final clean = logoUrl.trim();
    if (clean.isEmpty) return const SizedBox.shrink();

    Widget img;
    if (clean.startsWith('assets/')) {
      img = Image.asset(clean, fit: BoxFit.cover, errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, size: 16));
    } else {
      img = Image.network(clean, fit: BoxFit.cover, errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, size: 16));
    }

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF161622),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: _currentPhaseColors.first.withValues(alpha: 0.5), width: 1.2),
        boxShadow: withGlow
            ? [
                BoxShadow(
                  color: _currentPhaseColors.first.withValues(alpha: 0.4),
                  blurRadius: 22,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: img,
    );
  }

  Widget _slideScaffold({
    required String tag,
    required String title,
    required String subtitle,
    required Widget child,
    Widget? topLogo,
  }) {
    final effectiveTopLogo = topLogo ??
        (_resolvedPlaybookData != null && _resolvedPlaybookData!.hasBrandLogo
            ? _buildDeckLogoBadge(_resolvedPlaybookData!.brandLogoUrl, size: 44, withGlow: true)
            : null);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        _isPureFullScreen ? 24 : 68,
        24,
        _isPureFullScreen ? 24 : 80,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (effectiveTopLogo != null) ...[
            effectiveTopLogo,
            const SizedBox(height: 10),
          ],
          // Header do Slide
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: _currentPhaseColors.first.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _currentPhaseColors.first.withValues(alpha: 0.35)),
            ),
            child: Text(
              tag,
              style: TextStyle(
                color: _currentPhaseColors.first,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 13.5,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Conteúdo Central com scroll adaptativo inteligente
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Center(child: child),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricPill(IconData icon, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF171824),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            Icon(icon, color: _currentPhaseColors.first, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
                  Text(value, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardHighlight({
    required IconData icon,
    required Color iconColor,
    required String tag,
    required String title,
    required String body,
  }) {
    return Container(
      height: 270,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF13141C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: iconColor.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: iconColor.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 14),
          Text(
            tag,
            style: TextStyle(color: iconColor, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
          ),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              body,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemCheck(IconData icon, Color color, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _planCardDeck(Map<String, dynamic> p) {
    final model = '${p['model'] ?? 'DFY'}'.toUpperCase();
    final name = '${p['name'] ?? 'Plano'}';
    final headline = '${p['headline'] ?? ''}';
    final setup = (p['setup_price'] ?? 0).toString();
    final monthly = (p['monthly_price'] ?? 0).toString();
    final isDfy = model == 'DFY';

    final Color badgeColor = isDfy
        ? const Color(0xFF34D399)
        : (model == 'DWY' ? const Color(0xFF818CF8) : const Color(0xFF22D3EE));

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF13141C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDfy ? badgeColor : Colors.white12,
          width: isDfy ? 2.0 : 1.0,
        ),
        boxShadow: isDfy
            ? [
                BoxShadow(
                  color: badgeColor.withValues(alpha: 0.18),
                  blurRadius: 26,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  model,
                  style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              if (isDfy)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF34D399).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'MAIS RECOMENDADO',
                    style: TextStyle(color: Color(0xFF34D399), fontSize: 9.5, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          if (headline.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(headline, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5)),
          ],
          const SizedBox(height: 16),
          const Divider(color: Colors.white10),
          const SizedBox(height: 12),
          Text('Setup: R\$ $setup', style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('R\$ $monthly', style: TextStyle(color: badgeColor, fontSize: 24, fontWeight: FontWeight.w900)),
              const Text(' / mês', style: TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Widget auxiliar para transição estagiada e suave a cada troca de slide
class _SlideAnimatedContent extends StatefulWidget {
  final int slideIndex;
  final Widget child;

  const _SlideAnimatedContent({
    required this.slideIndex,
    required this.child,
  });

  @override
  State<_SlideAnimatedContent> createState() => _SlideAnimatedContentState();
}

class _SlideAnimatedContentState extends State<_SlideAnimatedContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _scaleAnim = Tween<double>(begin: 0.98, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: ScaleTransition(
          scale: _scaleAnim,
          child: widget.child,
        ),
      ),
    );
  }
}
