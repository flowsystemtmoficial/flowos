import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../alinhamento/presentation/alinhamento_theme.dart';
import '../data/bioflow_repository.dart';

const _kStAmber = Color(0xFFF59E0B);
const _kStPurple = Color(0xFF8B5CF6);
const _kStCyan = Color(0xFF06B6D4);
const _kStEmerald = Color(0xFF10B981);

class BioSiteStoryScreen extends ConsumerStatefulWidget {
  final BioSite site;

  const BioSiteStoryScreen({super.key, required this.site});

  @override
  ConsumerState<BioSiteStoryScreen> createState() => _BioSiteStoryScreenState();
}

class _BioSiteStoryScreenState extends ConsumerState<BioSiteStoryScreen> {
  final _repo = BioFlowRepository();

  late bool _storyEnabled;
  late TextEditingController _eyebrowCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _bodyCtrl;
  late TextEditingController _imageCtrl;
  late TextEditingController _yearCtrl;
  late TextEditingController _founderCtrl;
  late TextEditingController _quoteCtrl;
  late List<BioStoryMilestone> _milestones;

  bool _uploadingImage = false;
  bool _saving = false;
  String _saveStatus = 'Sincronizado';
  Timer? _autoSaveTimer;

  @override
  void initState() {
    super.initState();
    final s = widget.site;
    _storyEnabled = s.storyEnabled;
    _eyebrowCtrl = TextEditingController(
        text: s.storyEyebrow ?? 'CONHEÇA NOSSA HISTÓRIA');
    _titleCtrl = TextEditingController(
        text: s.storyTitle ?? 'Feito com propósito desde o primeiro dia');
    _bodyCtrl = TextEditingController(text: s.storyBody ?? '');
    _imageCtrl = TextEditingController(text: s.storyImageUrl ?? '');
    _yearCtrl = TextEditingController(text: s.storyFoundingYear ?? '');
    _founderCtrl = TextEditingController(text: s.storyFounderName ?? '');
    _quoteCtrl = TextEditingController(text: s.storyQuote ?? '');
    _milestones = List<BioStoryMilestone>.from(s.storyMilestones);

    for (final c in [
      _eyebrowCtrl,
      _titleCtrl,
      _bodyCtrl,
      _imageCtrl,
      _yearCtrl,
      _founderCtrl,
      _quoteCtrl,
    ]) {
      c.addListener(_onFieldChanged);
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    for (final c in [
      _eyebrowCtrl,
      _titleCtrl,
      _bodyCtrl,
      _imageCtrl,
      _yearCtrl,
      _founderCtrl,
      _quoteCtrl,
    ]) {
      c.removeListener(_onFieldChanged);
      c.dispose();
    }
    super.dispose();
  }

  void _onFieldChanged() {
    if (!mounted) return;
    setState(() {});
    _scheduleAutoSave();
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    if (mounted) {
      setState(() => _saveStatus = 'Alterações pendentes...');
    }
    _autoSaveTimer = Timer(const Duration(milliseconds: 850), _saveNow);
  }

  Future<void> _saveNow() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveStatus = 'Salvando...';
    });
    final s = widget.site;
    try {
      await _repo.saveSite(
        id: s.id,
        title: s.title,
        slug: s.slug,
        subtitle: s.subtitle,
        bio: s.bio,
        avatarUrl: s.avatarUrl,
        template: s.template,
        accentHex: s.accentHex,
        bgHex: s.bgHex,
        titleColor: s.titleColor,
        fontFamily: s.fontFamily,
        buttonStyle: s.buttonStyle,
        showVcard: s.showVcard,
        wifiSsid: s.wifiSsid,
        wifiPassword: s.wifiPassword,
        wifiSecurity: s.wifiSecurity,
        galleryUrls: s.galleryUrls,
        heroVideoUrl: s.heroVideoUrl,
        heroVideoScope: s.heroVideoScope,
        ctaPrimaryLabel: s.ctaPrimaryLabel,
        ctaPrimaryUrl: s.ctaPrimaryUrl,
        ctaSecondaryLabel: s.ctaSecondaryLabel,
        ctaSecondaryUrl: s.ctaSecondaryUrl,
        floatingWhatsapp: s.floatingWhatsapp,
        statusOpen: s.statusOpen,
        statusBadge: s.statusBadge,
        statusHeadline: s.statusHeadline,
        statusCtaLabel: s.statusCtaLabel,
        statusCtaUrl: s.statusCtaUrl,
        statusRating: s.statusRating,
        statusFollowers: s.statusFollowers,
        catalogEyebrow: s.catalogEyebrow,
        catalogTitle: s.catalogTitle,
        catalogDescription: s.catalogDescription,
        catalogItems: s.catalogItems,
        hoursEyebrow: s.hoursEyebrow,
        hoursTitle: s.hoursTitle,
        hoursRows: s.hoursRows,
        testimonialsEyebrow: s.testimonialsEyebrow,
        testimonialsTitle: s.testimonialsTitle,
        testimonials: s.testimonials,
        finalCtaTitle: s.finalCtaTitle,
        finalCtaSubtitle: s.finalCtaSubtitle,
        mapAddress: s.mapAddress,
        mapEmbedUrl: s.mapEmbedUrl,
        footerCopyright: s.footerCopyright,
        orderBuilderEnabled: s.orderBuilderEnabled,
        orderBuilderMode: s.orderBuilderMode,
        orderBuilderEyebrow: s.orderBuilderEyebrow,
        orderBuilderTitle: s.orderBuilderTitle,
        orderBuilderSubtitle: s.orderBuilderSubtitle,
        orderBuilderItems: s.orderBuilderItems,
        paymentMethods: s.paymentMethods,
        storyEnabled: _storyEnabled,
        storyEyebrow:
            _eyebrowCtrl.text.trim().isEmpty ? null : _eyebrowCtrl.text.trim(),
        storyTitle:
            _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim(),
        storyBody:
            _bodyCtrl.text.trim().isEmpty ? null : _bodyCtrl.text.trim(),
        storyImageUrl:
            _imageCtrl.text.trim().isEmpty ? null : _imageCtrl.text.trim(),
        storyFoundingYear:
            _yearCtrl.text.trim().isEmpty ? null : _yearCtrl.text.trim(),
        storyFounderName:
            _founderCtrl.text.trim().isEmpty ? null : _founderCtrl.text.trim(),
        storyQuote:
            _quoteCtrl.text.trim().isEmpty ? null : _quoteCtrl.text.trim(),
        storyMilestones: _milestones,
        isShowcaseModel: s.isShowcaseModel,
        blocks: s.blocks,
        directMode: s.directMode,
        directUrl: s.directUrl,
        active: s.active,
      );
      if (mounted) {
        setState(() => _saveStatus = 'Salvo automaticamente');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saveStatus = 'Erro ao salvar');
      }
    } finally {
      _saving = false;
    }
  }

  void _applyTemplate(String kind) {
    final name = widget.site.title;
    setState(() {
      _storyEnabled = true;
      if (kind == 'family') {
        _eyebrowCtrl.text = 'CONHEÇA NOSSA HISTÓRIA';
        _titleCtrl.text = 'De uma receita de família para a sua mesa';
        _bodyCtrl.text =
            'A $name nasceu com um sonho simples: levar carinho, qualidade e sabor de verdade para cada cliente. O que começou pequeno, feito à mão e com muito capricho, hoje faz parte do dia a dia da nossa cidade.';
        _quoteCtrl.text =
            'Cada detalhe é preparado como se fosse para a nossa própria família.';
        _yearCtrl.text = _yearCtrl.text.isEmpty ? '2020' : _yearCtrl.text;
        _milestones = [
          const BioStoryMilestone(
              year: 'Início', title: 'Primeiras encomendas feitas em casa'),
          const BioStoryMilestone(
              year: 'Hoje', title: 'Referência em qualidade e atendimento'),
        ];
      } else if (kind == 'craft') {
        _eyebrowCtrl.text = 'NOSSA ESSÊNCIA';
        _titleCtrl.text = 'Tradição, estilo e cuidado em cada detalhe';
        _bodyCtrl.text =
            'Na $name acreditamos que um bom atendimento transforma o seu dia. Unimos técnica, ambiente acolhedor e dedicação para entregar uma experiência única do começo ao fim.';
        _quoteCtrl.text =
            'Não fazemos apenas um serviço — criamos momentos que você lembra.';
        _yearCtrl.text = _yearCtrl.text.isEmpty ? '2019' : _yearCtrl.text;
        _milestones = [
          const BioStoryMilestone(
              year: '2019', title: 'Abertura das primeiras portas'),
          const BioStoryMilestone(
              year: 'Hoje', title: 'Centenas de clientes fiéis todos os meses'),
        ];
      } else {
        _eyebrowCtrl.text = 'QUEM SOMOS';
        _titleCtrl.text = 'Paixão por servir bem todos os dias';
        _bodyCtrl.text =
            'A $name surgiu da vontade de fazer diferente: atendimento próximo, agilidade e compromisso real com quem confia no nosso trabalho.';
        _quoteCtrl.text =
            'Nosso maior orgulho é ver cada cliente voltar e indicar.';
        _yearCtrl.text = _yearCtrl.text.isEmpty ? '2021' : _yearCtrl.text;
        _milestones = [
          const BioStoryMilestone(
              year: 'Origem', title: 'O primeiro passo do projeto'),
          const BioStoryMilestone(
              year: 'Agora', title: 'Atendimento digital e presencial integrado'),
        ];
      }
    });
    _scheduleAutoSave();
  }

  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (file == null) return;
    setState(() => _uploadingImage = true);
    try {
      final bytes = await file.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final url = await ref.read(authServiceProvider).uploadFile(
            token: token,
            fileBytes: bytes,
            filename: file.name,
          );
      if (!mounted) return;
      _imageCtrl.text = url;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao enviar foto: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingImage = false);
    }
  }

  Future<void> _addMilestoneDialog() async {
    final yearCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Adicionar Marco na História',
            style: alnText(15, weight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: yearCtrl,
              style: alnText(13),
              decoration: _deco('Ano ou Fase (ex: 2018, Início, Hoje)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              style: alnText(13),
              decoration: _deco('O que aconteceu (ex: Inauguramos nossa loja)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _kStAmber),
            onPressed: () {
              if (yearCtrl.text.trim().isEmpty ||
                  titleCtrl.text.trim().isEmpty) {
                return;
              }
              setState(() {
                _milestones.add(BioStoryMilestone(
                  year: yearCtrl.text.trim(),
                  title: titleCtrl.text.trim(),
                ));
              });
              _scheduleAutoSave();
              Navigator.of(ctx).pop();
            },
            child: Text('Adicionar',
                style:
                    alnText(13, weight: FontWeight.w800, color: Colors.black)),
          ),
        ],
      ),
    );
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        labelStyle: alnText(11.5, color: kAlnTextSec),
        filled: true,
        fillColor: kAlnSurfaceAlt,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      );

  Widget _responsiveTwoFields(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 540) {
          return Row(
            children: [
              Expanded(child: first),
              const SizedBox(width: 10),
              Expanded(child: second),
            ],
          );
        }
        return Column(
          children: [first, const SizedBox(height: 10), second],
        );
      },
    );
  }

  Widget _cardSection(String title, IconData icon, Color color, Widget child) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: alnText(14, weight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _liveStoryPreview() {
    final eyebrow = _eyebrowCtrl.text.trim().isNotEmpty
        ? _eyebrowCtrl.text.trim().toUpperCase()
        : 'CONHEÇA NOSSA HISTÓRIA';
    final title = _titleCtrl.text.trim().isNotEmpty
        ? _titleCtrl.text.trim()
        : 'Sua história aparece aqui';
    final body = _bodyCtrl.text.trim();
    final year = _yearCtrl.text.trim();
    final founder = _founderCtrl.text.trim();
    final quote = _quoteCtrl.text.trim();
    final img = _imageCtrl.text.trim();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _kStAmber.withValues(alpha: 0.16),
            _kStPurple.withValues(alpha: 0.10),
            kAlnSurface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: (_storyEnabled ? _kStAmber : Colors.white24)
              .withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                eyebrow,
                style: alnText(10.5,
                    weight: FontWeight.w800, color: _kStAmber),
              ),
              if (year.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: _kStAmber.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                    border:
                        Border.all(color: _kStAmber.withValues(alpha: 0.4)),
                  ),
                  child: Text('✦ Desde $year',
                      style: alnText(10,
                          weight: FontWeight.w800, color: _kStAmber)),
                ),
              if (!_storyEnabled)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('Oculto no site',
                      style: alnText(10, color: kAlnTextSec)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(title, style: alnText(17, weight: FontWeight.w900)),
          if (img.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                img,
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
          if (body.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(body,
                style: alnText(12.5, color: Colors.white.withValues(alpha: 0.85))),
          ],
          if (quote.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: const Border(
                  left: BorderSide(color: _kStAmber, width: 3),
                ),
              ),
              child: Text(
                '“$quote”',
                style: alnText(12.5,
                        weight: FontWeight.w600, color: Colors.white)
                    .copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          ],
          if (_milestones.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _milestones
                  .map(
                    (m) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: kAlnSurfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: _kStAmber.withValues(alpha: 0.25)),
                      ),
                      child: RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '${m.year} · ',
                              style: alnText(11,
                                  weight: FontWeight.w800, color: _kStAmber),
                            ),
                            TextSpan(
                              text: m.title,
                              style: alnText(11, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (founder.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('— $founder',
                style: alnText(11.5,
                    weight: FontWeight.w700, color: _kStAmber)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final img = _imageCtrl.text.trim();

    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: kAlnSurface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Conheça nossa História',
                style: alnText(16, weight: FontWeight.w900)),
            Text(
              '${widget.site.title} · $_saveStatus',
              style: alnText(11, color: _kStAmber),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => launchUrl(
              Uri.parse(widget.site.publicUrl),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new_rounded,
                size: 16, color: _kStCyan),
            label: Text('Abrir',
                style:
                    alnText(12, weight: FontWeight.w700, color: _kStCyan)),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          _liveStoryPreview(),
          const SizedBox(height: 16),

          // Ativar + Modelos Prontos
          _cardSection(
            'Ativação & Modelos Prontos',
            Icons.auto_stories_rounded,
            _kStAmber,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _storyEnabled,
                    activeThumbColor: _kStEmerald,
                    title: Text('Exibir seção no BioSite',
                        style: alnText(13.5, weight: FontWeight.w700)),
                    subtitle: Text(
                      'Mostra sua história, foto de bastidores e linha do tempo na página pública.',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                    onChanged: (v) {
                      setState(() => _storyEnabled = v);
                      _scheduleAutoSave();
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Text('Comece com 1 toque (depois é só ajustar):',
                    style: alnText(11.5,
                        color: kAlnTextSec, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      backgroundColor: kAlnSurfaceAlt,
                      label: Text('🍰 Negócio de Família',
                          style: alnText(12, weight: FontWeight.w600)),
                      onPressed: () => _applyTemplate('family'),
                    ),
                    ActionChip(
                      backgroundColor: kAlnSurfaceAlt,
                      label: Text('💈 Tradição & Estilo',
                          style: alnText(12, weight: FontWeight.w600)),
                      onPressed: () => _applyTemplate('craft'),
                    ),
                    ActionChip(
                      backgroundColor: kAlnSurfaceAlt,
                      label: Text('🚀 Inovação & Carinho',
                          style: alnText(12, weight: FontWeight.w600)),
                      onPressed: () => _applyTemplate('modern'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Texto Editorial
          _cardSection(
            'Texto da Nossa História',
            Icons.edit_note_rounded,
            _kStPurple,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _responsiveTwoFields(
                  TextField(
                    controller: _eyebrowCtrl,
                    style: alnText(13),
                    decoration: _deco('Etiqueta (ex: CONHEÇA NOSSA HISTÓRIA)'),
                  ),
                  TextField(
                    controller: _yearCtrl,
                    style: alnText(13),
                    decoration: _deco('Ano de Fundação (ex: 2018)'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleCtrl,
                  style: alnText(13),
                  decoration: _deco('Título principal da história'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 5,
                  style: alnText(13),
                  decoration: _deco('Conte como tudo começou...'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _quoteCtrl,
                  maxLines: 2,
                  style: alnText(13),
                  decoration: _deco('Frase ou lema em destaque (opcional)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _founderCtrl,
                  style: alnText(13),
                  decoration: _deco('Assinatura / Fundadores (ex: Maria & João)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Foto de Bastidores
          _cardSection(
            'Foto da Loja ou Bastidores',
            Icons.photo_camera_rounded,
            _kStCyan,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _imageCtrl,
                        style: alnText(12.5),
                        decoration: _deco('URL da Foto (opcional)'),
                      ),
                    ),
                    if (img.isNotEmpty)
                      IconButton(
                        tooltip: 'Remover foto',
                        onPressed: () => _imageCtrl.clear(),
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.redAccent, size: 18),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _uploadingImage ? null : _pickAndUploadImage,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kStCyan,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: _uploadingImage
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.cloud_upload_rounded, size: 18),
                    label: Text(
                      _uploadingImage ? 'Enviando Foto...' : 'Enviar Foto',
                      style: alnText(13,
                          weight: FontWeight.w800, color: Colors.black),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Linha do Tempo
          _cardSection(
            'Linha do Tempo (${_milestones.length})',
            Icons.timeline_rounded,
            _kStEmerald,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Marcos importantes que dão confiança ao cliente.',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                    ElevatedButton.icon(
                      onPressed: _addMilestoneDialog,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kStEmerald,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: Text('Adicionar Marco',
                          style: alnText(12,
                              weight: FontWeight.w800, color: Colors.black)),
                    ),
                  ],
                ),
                if (_milestones.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (var i = 0; i < _milestones.length; i++) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: kAlnSurfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _kStAmber.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(_milestones[i].year,
                                style: alnText(11,
                                    weight: FontWeight.w800,
                                    color: _kStAmber)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(_milestones[i].title,
                                style: alnText(12.5, weight: FontWeight.w600)),
                          ),
                          IconButton(
                            tooltip: 'Remover',
                            onPressed: () {
                              setState(() => _milestones.removeAt(i));
                              _scheduleAutoSave();
                            },
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 18, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                    if (i < _milestones.length - 1) const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
