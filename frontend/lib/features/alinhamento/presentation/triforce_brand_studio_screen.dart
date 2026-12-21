import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flow_os/core/widgets/brand_logo_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/utils/web_utils.dart';
import '../data/brand_visual_prompts.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import 'infra_workspace_config.dart';

const Color _brCard = Color(0xFF101218);
const Color _brCyan = Color(0xFF00E5FF);
const Color _brEmerald = Color(0xFF10B981);

class _AppBrandTarget {
  final String ecosystem;
  final String label;
  final String subtitle;
  final String defaultHex;
  final IconData icon;

  const _AppBrandTarget({
    required this.ecosystem,
    required this.label,
    required this.subtitle,
    required this.defaultHex,
    required this.icon,
  });
}

const List<_AppBrandTarget> _kBrandTargets = [
  _AppBrandTarget(
    ecosystem: 'alinhamento',
    label: 'Triforce',
    subtitle: 'Alinhamento & Vision Board',
    defaultHex: '8B5CF6',
    icon: Icons.auto_awesome_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'fit_flow',
    label: 'FitFlow',
    subtitle: 'Academias & Artes Marciais',
    defaultHex: '10B981',
    icon: Icons.fitness_center_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'guardian_tracker',
    label: 'Sentinela GPS',
    subtitle: 'Rastreamento Veicular',
    defaultHex: '00E5FF',
    icon: Icons.gps_fixed_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'barber_flow',
    label: 'Agenda OS',
    subtitle: 'Barbearias & Estética',
    defaultHex: '8B5CF6',
    icon: Icons.content_cut_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'grill_flow',
    label: 'GrillFlow',
    subtitle: 'Restaurantes & Delivery',
    defaultHex: 'F59E0B',
    icon: Icons.local_fire_department_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'auto_flow',
    label: 'AutoFlow',
    subtitle: 'Veículos & Estoque',
    defaultHex: '14B8A6',
    icon: Icons.directions_car_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'corretor_link',
    label: 'CorretorLink',
    subtitle: 'Imóveis, Leads & Visitas',
    defaultHex: '10B981',
    icon: Icons.real_estate_agent_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'imobgrowth',
    label: 'ImobGrowth',
    subtitle: 'Infraestrutura de Growth Imobiliário',
    defaultHex: '0EA5E9',
    icon: Icons.trending_up_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'growth_restaurante',
    label: 'Growth Restaurante',
    subtitle: 'Infraestrutura de Growth para Restaurantes',
    defaultHex: 'FF6B00',
    icon: Icons.restaurant_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'fightgrowth',
    label: 'FightGrowth',
    subtitle: 'Infraestrutura de Growth para Artes Marciais',
    defaultHex: 'E11D48',
    icon: Icons.sports_martial_arts_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'bioflow',
    label: 'BioFlow',
    subtitle: 'BioSites, Links & NFC',
    defaultHex: '8B5CF6',
    icon: Icons.qr_code_2_rounded,
  ),
  _AppBrandTarget(
    ecosystem: 'flowos_admin',
    label: 'FGA Admin',
    subtitle: 'Painel Corporativo',
    defaultHex: '6366F1',
    icon: Icons.admin_panel_settings_rounded,
  ),
];

const List<String> _kColorSwatches = [
  '8B5CF6',
  '00E5FF',
  '10B981',
  'F59E0B',
  'EC4899',
  '3B82F6',
  'EF4444',
];

class TriforceBrandStudioScreen extends ConsumerStatefulWidget {
  final String initialEcosystem;
  final bool lockEcosystem;
  final bool embedded;

  /// Contexto extra da infraestrutura (mecanismo, oferta, nicho, persona) para os prompts de IA.
  final String aiContext;

  const TriforceBrandStudioScreen({
    super.key,
    this.initialEcosystem = 'alinhamento',
    this.lockEcosystem = false,
    this.embedded = false,
    this.aiContext = '',
  });

  @override
  ConsumerState<TriforceBrandStudioScreen> createState() =>
      _TriforceBrandStudioScreenState();
}

class _TriforceBrandStudioScreenState
    extends ConsumerState<TriforceBrandStudioScreen> {
  late String _selectedEcosystem;

  final _nameCtrl = TextEditingController();
  final _logoCtrl = TextEditingController();
  final _videoCtrl = TextEditingController();
  final _colorCtrl = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingLogo = false;
  bool _isUploadingVideo = false;
  double _monthlyPrice = 0;
  double _setupFee = 0;

  VideoPlayerController? _previewVideoCtrl;
  String? _loadedPreviewVideoUrl;

  @override
  void initState() {
    super.initState();
    _selectedEcosystem = widget.initialEcosystem;
    _logoCtrl.addListener(_onPreviewFieldChanged);
    _colorCtrl.addListener(_onPreviewFieldChanged);
    _videoCtrl.addListener(_onVideoFieldChanged);
    _loadEcosystemConfig();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _logoCtrl.dispose();
    _videoCtrl.dispose();
    _colorCtrl.dispose();
    _previewVideoCtrl?.dispose();
    super.dispose();
  }

  void _onPreviewFieldChanged() {
    if (mounted) setState(() {});
  }

  void _onVideoFieldChanged() {
    final url = _videoCtrl.text.trim();
    if (url != _loadedPreviewVideoUrl) {
      unawaited(_initPreviewVideo(url));
    }
    if (mounted) setState(() {});
  }

  /// Infras de IA (ImobGrowth, Growth Restaurante) podem ser renomeadas aqui; o menu lateral usa o nome salvo.
  bool get _canRename => widget.lockEcosystem && InfraWorkspaceConfig.all.any((c) => c.brandEcosystem == _selectedEcosystem);

  _AppBrandTarget get _currentTarget => _kBrandTargets.firstWhere(
        (t) => t.ecosystem == _selectedEcosystem,
        orElse: () => _kBrandTargets.first,
      );

  Color get _previewAccent {
    final raw = _colorCtrl.text.trim().replaceAll('#', '');
    if (raw.length == 6) {
      final parsed = int.tryParse('FF$raw', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    final fallback = int.tryParse('FF${_currentTarget.defaultHex}', radix: 16);
    return Color(fallback ?? 0xFF8B5CF6);
  }

  Future<void> _initPreviewVideo(String rawUrl) async {
    _loadedPreviewVideoUrl = rawUrl;
    final old = _previewVideoCtrl;
    _previewVideoCtrl = null;
    await old?.dispose();

    if (rawUrl.isEmpty) {
      if (mounted) setState(() {});
      return;
    }

    try {
      final normalized = normalizeUrl(rawUrl);
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(normalized));
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(0.0);
      await ctrl.play();
      if (!mounted || _loadedPreviewVideoUrl != rawUrl) {
        await ctrl.dispose();
        return;
      }
      setState(() => _previewVideoCtrl = ctrl);
    } catch (_) {
      if (mounted) setState(() {});
    }
  }

  Future<void> _loadEcosystemConfig() async {
    setState(() => _isLoading = true);
    try {
      final masterClient = ref.read(convexClientProvider);
      final res = await masterClient.query('system:getConfigByEcosystem', {
        'ecosystem': _selectedEcosystem,
      });

      final logo = (res?['logoUrl']?.toString() ?? '').trim();
      final video = (res?['videoUrl']?.toString() ?? '').trim();
      final color = (res?['primaryColor']?.toString() ?? '').replaceAll('#', '').trim();
      _monthlyPrice = (res?['monthlyPrice'] as num?)?.toDouble() ?? 0.0;
      _setupFee = (res?['setupFee'] as num?)?.toDouble() ?? 0.0;

      if (!mounted) return;
      _nameCtrl.text = (res?['displayName']?.toString() ?? '').trim();
      _logoCtrl.text = logo;
      _videoCtrl.text = video;
      _colorCtrl.text = color.isNotEmpty ? color : _currentTarget.defaultHex;
      setState(() => _isLoading = false);
      unawaited(_initPreviewVideo(video));
    } catch (e) {
      if (!mounted) return;
      _colorCtrl.text = _currentTarget.defaultHex;
      setState(() => _isLoading = false);
      _showSnack('Erro ao carregar marca: $e', isError: true);
    }
  }

  Future<void> _pickAndUpload({required bool isVideo}) async {
    final picker = ImagePicker();
    final XFile? file = isVideo
        ? await picker.pickVideo(source: ImageSource.gallery)
        : await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;

    setState(() {
      if (isVideo) {
        _isUploadingVideo = true;
      } else {
        _isUploadingLogo = true;
      }
    });

    try {
      final bytes = await file.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);
      final uploadedUrl = await authService.uploadFile(
        token: token,
        fileBytes: bytes,
        filename: file.name,
      );

      if (!mounted) return;
      if (isVideo) {
        _videoCtrl.text = uploadedUrl;
      } else {
        _logoCtrl.text = uploadedUrl;
      }
      _showSnack(isVideo ? 'Vídeo enviado com sucesso!' : 'Logo enviada com sucesso!');
    } catch (e) {
      if (mounted) _showSnack('Falha no upload: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingVideo = false;
          _isUploadingLogo = false;
        });
      }
    }
  }

  Future<void> _saveBrand() async {
    setState(() => _isSaving = true);
    try {
      final masterClient = ref.read(convexClientProvider);
      final logoUrl = _logoCtrl.text.trim();
      final videoUrl = _videoCtrl.text.trim();
      final primaryColor = _colorCtrl.text.trim().replaceAll('#', '');

      await masterClient.mutation('system:updateEcosystemVisuals', {
        'ecosystem': _selectedEcosystem,
        'logoUrl': logoUrl,
        'videoUrl': videoUrl,
        'primaryColor': primaryColor,
        'monthlyPrice': _monthlyPrice,
        'setupFee': _setupFee,
        if (_canRename) 'displayName': _nameCtrl.text.trim(),
      });
      // Menu lateral (logo + nome) relê a config assim que salva.
      ref.invalidate(ecosystemBrandsProvider);

      final currentFlavor = ref.read(appConfigProvider).flavor;
      final currentEco = switch (currentFlavor) {
        Flavor.tracker => 'guardian_tracker',
        Flavor.barber => 'barber_flow',
        Flavor.grillflow => 'grill_flow',
        Flavor.flowos => 'flowos_admin',
        Flavor.fitflow => 'fit_flow',
        Flavor.autoflow => 'auto_flow',
        Flavor.financeiro => 'financeiro',
        Flavor.alinhamento => 'alinhamento',
        Flavor.cerebro => 'cerebro',
        Flavor.imobgrowth => 'imobgrowth',
      };

      if (_selectedEcosystem == currentEco) {
        ref.read(appEcosystemLogoUrlProvider.notifier).state =
            logoUrl.isNotEmpty ? logoUrl : null;
        ref.read(appLogoUrlProvider.notifier).state =
            logoUrl.isNotEmpty ? logoUrl : null;
        ref.read(appVideoUrlProvider.notifier).state =
            videoUrl.isNotEmpty ? videoUrl : null;
        if (logoUrl.isNotEmpty) {
          setDynamicFavicon(normalizeUrl(logoUrl));
        }
      }

      if (mounted) {
        _showSnack('Marca de ${_currentTarget.label} salva e aplicada!');
      }
    } catch (e) {
      if (mounted) _showSnack('Erro ao salvar marca: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: alnText(12.5, weight: FontWeight.w700)),
        backgroundColor: isError ? Colors.redAccent : _brEmerald,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = _previewAccent;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeroHeader(accent),
        if (!widget.lockEcosystem) ...[
          const SizedBox(height: 16),
          _buildAppSelector(accent),
        ],
        const SizedBox(height: 18),
        if (_isLoading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 80),
            child: Center(child: CircularProgressIndicator(color: accent)),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              // Medido com ~1px durante transições: o preview (texto quebrando por letra) estourava em altura.
              if (constraints.maxWidth < 240) return const SizedBox.shrink();
              if (constraints.maxWidth >= 980) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: _buildControlsColumn(accent)),
                    const SizedBox(width: 18),
                    Expanded(flex: 6, child: _buildLiveLoginPreview(accent)),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildControlsColumn(accent),
                  const SizedBox(height: 18),
                  _buildLiveLoginPreview(accent),
                ],
              );
            },
          ),
      ],
    );
    if (widget.embedded) return content;
    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: content,
      ),
    );
  }

  Widget _buildHeroHeader(Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.18),
            _brCyan.withValues(alpha: 0.08),
            const Color(0xFF12151E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [accent, _brCyan],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.brush_rounded, color: Colors.black, size: 26),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('BRAND STUDIO · MARCA', style: alnText(19, weight: FontWeight.w900)),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _brEmerald.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _brEmerald.withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          'LOGO + FAVICON + VÍDEO',
                          style: alnText(10, color: _brEmerald, weight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gerencie a logo, o favicon do navegador e o vídeo de fundo da tela de login de cada aplicativo.',
                    style: alnText(12.5, color: kAlnTextSec),
                  ),
                ],
              ),
            ],
          ),
          FilledButton.icon(
            onPressed: _isSaving ? null : _saveBrand,
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: _isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.save_rounded, size: 18),
            label: Text(
              _isSaving ? 'Salvando...' : 'Salvar & Aplicar Marca',
              style: alnText(12.5, weight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppSelector(Color accent) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _brCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final target in _kBrandTargets)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: _selectedEcosystem == target.ecosystem,
                  onSelected: (_) {
                    if (_selectedEcosystem == target.ecosystem) return;
                    setState(() => _selectedEcosystem = target.ecosystem);
                    _loadEcosystemConfig();
                  },
                  selectedColor: accent.withValues(alpha: 0.22),
                  backgroundColor: const Color(0xFF0B0D12),
                  side: BorderSide(
                    color: _selectedEcosystem == target.ecosystem ? accent : Colors.white12,
                  ),
                  avatar: Icon(
                    target.icon,
                    size: 16,
                    color: _selectedEcosystem == target.ecosystem ? accent : kAlnTextSec,
                  ),
                  label: Text(
                    target.label,
                    style: alnText(
                      12,
                      color: _selectedEcosystem == target.ecosystem ? Colors.white : kAlnTextSec,
                      weight: _selectedEcosystem == target.ecosystem ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _aiPromptButton(String label, VoidCallback onPressed) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: kImobAiColor,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
        label: Text(label),
      );

  void _showAiPrompt({required bool isVideo}) {
    final t = _currentTarget;
    final hex = _colorCtrl.text.trim().isEmpty ? t.defaultHex : _colorCtrl.text;
    showImobPrompt(
      context,
      title: isVideo ? 'Prompt do vídeo de login · ${t.label}' : 'Prompt da logo · ${t.label}',
      prompt: isVideo
          ? buildBrandLoginVideoPrompt(name: t.label, subtitle: t.subtitle, primaryHex: hex, segment: t.subtitle, extraContext: widget.aiContext)
          : buildBrandLogoPrompt(name: t.label, subtitle: t.subtitle, primaryHex: hex, segment: t.subtitle, extraContext: widget.aiContext),
    );
  }

  Widget _buildControlsColumn(Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_canRename) ...[
          _studioCard(
            title: 'Nome da infraestrutura',
            subtitle: 'Aparece no menu lateral e nas telas da infra. Vazio = nome padrão (${_currentTarget.label}).',
            icon: Icons.badge_outlined,
            accent: accent,
            child: TextField(
              controller: _nameCtrl,
              maxLength: 60,
              style: alnText(12.5),
              decoration: _inputDec('Nome (${_currentTarget.label})', Icons.edit_rounded, accent),
            ),
          ),
          const SizedBox(height: 14),
        ],
        _studioCard(
          title: 'Logotipo & Favicon',
          subtitle: 'Usada na tela de login, cabeçalho e aba do navegador (favicon).',
          icon: Icons.image_rounded,
          accent: accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0D12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    alignment: Alignment.center,
                    child: _logoCtrl.text.trim().isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: BrandLogoImage(_logoCtrl.text.trim(),
                              width: 48,
                              height: 48,
                              fit: BoxFit.contain,
                              errorWidget: Icon(Icons.broken_image_outlined, color: accent),
                            ),
                          )
                        : Icon(_currentTarget.icon, color: accent, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _logoCtrl,
                      style: alnText(12.5),
                      decoration: _inputDec('URL da Logo (PNG/SVG/JPG)', Icons.link_rounded, accent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploadingLogo ? null : () => _pickAndUpload(isVideo: false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accent,
                        side: BorderSide(color: accent.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: _isUploadingLogo
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                            )
                          : const Icon(Icons.upload_rounded, size: 17),
                      label: Text(
                        _isUploadingLogo ? 'Enviando logo...' : 'Enviar Nova Logo',
                        style: alnText(12, weight: FontWeight.w700, color: accent),
                      ),
                    ),
                  ),
                  if (_logoCtrl.text.trim().isNotEmpty) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Limpar logo (voltar ao padrão)',
                      onPressed: () => _logoCtrl.clear(),
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              _aiPromptButton('Gerar prompt da logo com IA', () => _showAiPrompt(isVideo: false)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _studioCard(
          title: 'Vídeo da Tela de Login (MP4)',
          subtitle: 'Roda em loop mudo no painel de entrada do app.',
          icon: Icons.movie_creation_rounded,
          accent: _brCyan,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _videoCtrl,
                style: alnText(12.5),
                decoration: _inputDec('URL do Vídeo MP4', Icons.videocam_rounded, _brCyan),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploadingVideo ? null : () => _pickAndUpload(isVideo: true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _brCyan,
                        side: BorderSide(color: _brCyan.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: _isUploadingVideo
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2, color: _brCyan),
                            )
                          : const Icon(Icons.video_call_rounded, size: 18),
                      label: Text(
                        _isUploadingVideo ? 'Enviando vídeo...' : 'Anexar Vídeo MP4',
                        style: alnText(12, weight: FontWeight.w700, color: _brCyan),
                      ),
                    ),
                  ),
                  if (_videoCtrl.text.trim().isNotEmpty) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Remover vídeo',
                      onPressed: () => _videoCtrl.clear(),
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              _aiPromptButton('Gerar prompt do vídeo com IA', () => _showAiPrompt(isVideo: true)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _studioCard(
          title: 'Cor Primária Neon',
          subtitle: 'Define o brilho do botão principal e destaques visuais.',
          icon: Icons.palette_rounded,
          accent: accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _colorCtrl,
                style: alnText(13),
                decoration: _inputDec('Hex sem # (ex: 8B5CF6)', Icons.colorize_rounded, accent),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hex in _kColorSwatches)
                    InkWell(
                      onTap: () => _colorCtrl.text = hex,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(int.parse('FF$hex', radix: 16)),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _colorCtrl.text.trim().toUpperCase() == hex
                                ? Colors.white
                                : Colors.white24,
                            width: _colorCtrl.text.trim().toUpperCase() == hex ? 2.5 : 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveLoginPreview(Color accent) {
    final logoUrl = _logoCtrl.text.trim();
    final hasVideo = _previewVideoCtrl != null && _previewVideoCtrl!.value.isInitialized;

    return Container(
      decoration: BoxDecoration(
        color: _brCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barra simulada de aba do navegador (mostra o Favicon ao vivo!)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: const Color(0xFF0A0C10),
            child: Row(
              children: [
                const Icon(Icons.circle, size: 9, color: Color(0xFFEF4444)),
                const SizedBox(width: 6),
                const Icon(Icons.circle, size: 9, color: Color(0xFFF59E0B)),
                const SizedBox(width: 6),
                const Icon(Icons.circle, size: 9, color: Color(0xFF10B981)),
                const SizedBox(width: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF151923),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (logoUrl.isNotEmpty)
                        BrandLogoImage(logoUrl,
                          width: 14,
                          height: 14,
                          fit: BoxFit.contain,
                          errorWidget: Icon(_currentTarget.icon, size: 13, color: accent),
                        )
                      else
                        Icon(_currentTarget.icon, size: 13, color: accent),
                      const SizedBox(width: 7),
                      Text(
                        '${_currentTarget.label} · Login (Favicon ao vivo)',
                        style: alnText(11, color: Colors.white70, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Preview dividido da Tela de Login
          SizedBox(
            height: 430,
            child: Row(
              children: [
                // Metade esquerda: Vídeo de fundo + Hero
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(color: const Color(0xFF07080B)),
                      if (hasVideo)
                        FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: _previewVideoCtrl!.value.size.width,
                            height: _previewVideoCtrl!.value.size.height,
                            child: VideoPlayer(_previewVideoCtrl!),
                          ),
                        ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withValues(alpha: hasVideo ? 0.45 : 0.0),
                              Colors.black.withValues(alpha: hasVideo ? 0.78 : 0.25),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (logoUrl.isNotEmpty)
                                  BrandLogoImage(logoUrl,
                                    height: 22,
                                    fit: BoxFit.contain,
                                    errorWidget: Icon(_currentTarget.icon, size: 20, color: accent),
                                  )
                                else
                                  Icon(_currentTarget.icon, size: 20, color: accent),
                                const SizedBox(width: 8),
                                Text(
                                  _currentTarget.label.toUpperCase(),
                                  style: alnText(12, weight: FontWeight.w800, spacing: 1.2),
                                ),
                              ],
                            ),
                            const Spacer(),
                            if (!hasVideo && _videoCtrl.text.trim().isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Carregando preview do vídeo...',
                                  style: alnText(10, color: _brCyan),
                                ),
                              ),
                            Text(
                              switch (_currentTarget.ecosystem) {
                                'fit_flow' => 'ÁREA DO ALUNO\nE DO GESTOR',
                                'guardian_tracker' => 'SISTEMA DE\nMONITORAMENTO',
                                'barber_flow' => 'ÁREA DO\nMEMBRO',
                                'grill_flow' => 'GESTÃO DA\nSUA COZINHA',
                                'auto_flow' => 'GESTÃO DA\nSUA REVENDA',
                                _ => 'QUEM VOCÊ\nQUER SER',
                              },
                              style: alnText(22, weight: FontWeight.w900).copyWith(height: 1.08),
                            ),
                            const SizedBox(height: 8),
                            Container(width: 34, height: 3, color: accent),
                            const SizedBox(height: 10),
                            Text(
                              _currentTarget.subtitle,
                              style: alnText(11.5, color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Metade direita: Formulário de Login simulado
                Expanded(
                  child: Container(
                    color: const Color(0xFF0E1015),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (logoUrl.isNotEmpty)
                          BrandLogoImage(logoUrl,
                            height: 44,
                            fit: BoxFit.contain,
                            errorWidget: Icon(_currentTarget.icon, size: 36, color: accent),
                          )
                        else
                          Icon(_currentTarget.icon, size: 36, color: accent),
                        const SizedBox(height: 12),
                        Text('ACESSE SUA CONTA', style: alnText(15, weight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(
                          'Informe seu email para continuar',
                          style: alnText(11, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 18),
                        _mockInput('Digite seu usuário'),
                        const SizedBox(height: 10),
                        _mockInput('Senha'),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.45),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Entrar  →',
                            style: alnText(12.5, weight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mockInput(String placeholder) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141720),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Text(placeholder, style: alnText(11.5, color: Colors.white38)),
    );
  }

  Widget _studioCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _brCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Text(title, style: alnText(14, weight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 3),
          Text(subtitle, style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  InputDecoration _inputDec(String hint, IconData icon, Color accent) {
    return InputDecoration(
      hintText: hint,
      hintStyle: alnText(12, color: Colors.white38),
      prefixIcon: Icon(icon, size: 17, color: accent),
      filled: true,
      fillColor: const Color(0xFF0B0D12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: accent),
      ),
    );
  }
}
