import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../alinhamento/presentation/alinhamento_theme.dart';
import '../data/bioflow_repository.dart';

const _kLsCyan = Color(0xFF06B6D4);
const _kLsPurple = Color(0xFF8B5CF6);
const _kLsEmerald = Color(0xFF10B981);
const _kLsAmber = Color(0xFFF59E0B);

class BioSiteLinksStatusScreen extends ConsumerStatefulWidget {
  final BioSite site;

  const BioSiteLinksStatusScreen({super.key, required this.site});

  @override
  ConsumerState<BioSiteLinksStatusScreen> createState() =>
      _BioSiteLinksStatusScreenState();
}

class _BioSiteLinksStatusScreenState
    extends ConsumerState<BioSiteLinksStatusScreen> {
  final _repo = BioFlowRepository();

  late bool _statusOpen;
  late TextEditingController _statusBadgeCtrl;
  late TextEditingController _statusHeadlineCtrl;
  late TextEditingController _statusCtaLabelCtrl;
  late TextEditingController _statusCtaUrlCtrl;
  late TextEditingController _statusRatingCtrl;
  late TextEditingController _statusFollowersCtrl;

  late TextEditingController _wifiSsidCtrl;
  late TextEditingController _wifiPassCtrl;
  late String _wifiSecurity;

  late List<BioBlock> _blocks;

  bool _showAdvancedStatus = false;
  bool _saving = false;
  int? _uploadingBlockIndex;
  String _saveStatus = 'Sincronizado';
  Timer? _autoSaveTimer;

  @override
  void initState() {
    super.initState();
    final s = widget.site;
    _statusOpen = s.statusOpen;
    _statusBadgeCtrl = TextEditingController(text: s.statusBadge ?? '');
    _statusHeadlineCtrl = TextEditingController(text: s.statusHeadline ?? '');
    _statusCtaLabelCtrl = TextEditingController(text: s.statusCtaLabel ?? '');
    _statusCtaUrlCtrl = TextEditingController(text: s.statusCtaUrl ?? '');
    _statusRatingCtrl = TextEditingController(text: s.statusRating ?? '');
    _statusFollowersCtrl = TextEditingController(text: s.statusFollowers ?? '');

    _wifiSsidCtrl = TextEditingController(text: s.wifiSsid ?? '');
    _wifiPassCtrl = TextEditingController(text: s.wifiPassword ?? '');
    _wifiSecurity = s.wifiSecurity;

    _blocks = List<BioBlock>.from(s.blocks);

    for (final c in [
      _statusBadgeCtrl,
      _statusHeadlineCtrl,
      _statusCtaLabelCtrl,
      _statusCtaUrlCtrl,
      _statusRatingCtrl,
      _statusFollowersCtrl,
      _wifiSsidCtrl,
      _wifiPassCtrl,
    ]) {
      c.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    for (final c in [
      _statusBadgeCtrl,
      _statusHeadlineCtrl,
      _statusCtaLabelCtrl,
      _statusCtaUrlCtrl,
      _statusRatingCtrl,
      _statusFollowersCtrl,
      _wifiSsidCtrl,
      _wifiPassCtrl,
    ]) {
      c.removeListener(_onTextChanged);
      c.dispose();
    }
    super.dispose();
  }

  void _onTextChanged() {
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
        wifiSsid: _wifiSsidCtrl.text.trim().isEmpty
            ? null
            : _wifiSsidCtrl.text.trim(),
        wifiPassword: _wifiPassCtrl.text.trim().isEmpty
            ? null
            : _wifiPassCtrl.text.trim(),
        wifiSecurity: _wifiSecurity,
        galleryUrls: s.galleryUrls,
        heroVideoUrl: s.heroVideoUrl,
        heroVideoScope: s.heroVideoScope,
        ctaPrimaryLabel: s.ctaPrimaryLabel,
        ctaPrimaryUrl: s.ctaPrimaryUrl,
        ctaSecondaryLabel: s.ctaSecondaryLabel,
        ctaSecondaryUrl: s.ctaSecondaryUrl,
        floatingWhatsapp: s.floatingWhatsapp,
        statusOpen: _statusOpen,
        statusBadge: _statusBadgeCtrl.text.trim().isEmpty
            ? null
            : _statusBadgeCtrl.text.trim(),
        statusHeadline: _statusHeadlineCtrl.text.trim().isEmpty
            ? null
            : _statusHeadlineCtrl.text.trim(),
        statusCtaLabel: _statusCtaLabelCtrl.text.trim().isEmpty
            ? null
            : _statusCtaLabelCtrl.text.trim(),
        statusCtaUrl: _statusCtaUrlCtrl.text.trim().isEmpty
            ? null
            : _statusCtaUrlCtrl.text.trim(),
        statusRating: _statusRatingCtrl.text.trim().isEmpty
            ? null
            : _statusRatingCtrl.text.trim(),
        statusFollowers: _statusFollowersCtrl.text.trim().isEmpty
            ? null
            : _statusFollowersCtrl.text.trim(),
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
        storyEnabled: s.storyEnabled,
        storyEyebrow: s.storyEyebrow,
        storyTitle: s.storyTitle,
        storyBody: s.storyBody,
        storyImageUrl: s.storyImageUrl,
        storyFoundingYear: s.storyFoundingYear,
        storyFounderName: s.storyFounderName,
        storyQuote: s.storyQuote,
        storyMilestones: s.storyMilestones,
        isShowcaseModel: s.isShowcaseModel,
        blocks: _blocks,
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

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        labelStyle: alnText(11.5, color: kAlnTextSec),
        filled: true,
        fillColor: kAlnSurfaceAlt,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      );

  String _emojiForType(String type) {
    switch (type) {
      case 'whatsapp':
        return '💬';
      case 'pix':
        return '💠';
      case 'google_review':
        return '⭐';
      case 'vcard':
        return '👤';
      case 'wifi':
        return '📶';
      case 'instagram':
        return '📸';
      case 'maps':
        return '📍';
      case 'video':
        return '🎬';
      case 'email':
        return '✉️';
      default:
        return '🔗';
    }
  }

  void _moveBlock(int index, int delta) {
    final next = index + delta;
    if (next < 0 || next >= _blocks.length) return;
    setState(() {
      final item = _blocks.removeAt(index);
      _blocks.insert(next, item);
    });
    _scheduleAutoSave();
  }

  Future<void> _pickAndUploadBlockImage(int index) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (file == null) return;
    setState(() => _uploadingBlockIndex = index);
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
      setState(() {
        _blocks[index] = _blocks[index].copyWith(imageUrl: url);
      });
      _scheduleAutoSave();
    } finally {
      if (mounted) setState(() => _uploadingBlockIndex = null);
    }
  }

  Future<void> _openBlockDialog({
    BioBlock? existing,
    int? index,
    String? initialType,
    String? initialTitle,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? initialTitle ?? '');
    final subCtrl = TextEditingController(text: existing?.subtitle ?? '');
    final valCtrl = TextEditingController(text: existing?.value ?? '');
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    final imgCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    String type = existing?.type ?? initialType ?? 'link';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            existing == null ? 'Adicionar Bloco' : 'Editar Bloco',
            style: alnText(15, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    dropdownColor: kAlnSurface,
                    isExpanded: true,
                    style: alnText(13),
                    decoration: _deco('Tipo do bloco'),
                    items: const [
                      DropdownMenuItem(value: 'whatsapp', child: Text('💬 WhatsApp')),
                      DropdownMenuItem(value: 'pix', child: Text('💠 Pix Copia e Cola')),
                      DropdownMenuItem(value: 'google_review', child: Text('⭐ Avaliação Google')),
                      DropdownMenuItem(value: 'vcard', child: Text('👤 Salvar Contato (vCard)')),
                      DropdownMenuItem(value: 'wifi', child: Text('📶 Senha do Wi-Fi')),
                      DropdownMenuItem(value: 'instagram', child: Text('📸 Instagram')),
                      DropdownMenuItem(value: 'maps', child: Text('📍 Localização Maps')),
                      DropdownMenuItem(value: 'video', child: Text('🎬 Vídeo')),
                      DropdownMenuItem(value: 'email', child: Text('✉️ E-mail')),
                      DropdownMenuItem(value: 'link', child: Text('🔗 Link Personalizado')),
                    ],
                    onChanged: (v) => setS(() => type = v ?? 'link'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    style: alnText(13),
                    decoration: _deco('Título do botão *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: subCtrl,
                    style: alnText(13),
                    decoration: _deco('Subtítulo (opcional)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: valCtrl,
                    style: alnText(13),
                    decoration: _deco('Valor (telefone, chave Pix, senha Wi-Fi, @)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: urlCtrl,
                    style: alnText(13),
                    decoration: _deco('URL (quando aplicável)'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: imgCtrl,
                          style: alnText(13),
                          decoration: _deco('URL da imagem (opcional)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final picker = ImagePicker();
                          final file = await picker.pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 90,
                          );
                          if (file == null) return;
                          final bytes = await file.readAsBytes();
                          final prefs = await SharedPreferences.getInstance();
                          final token = prefs.getString('auth_jwt_token') ?? '';
                          final url = await ref.read(authServiceProvider).uploadFile(
                                token: token,
                                fileBytes: bytes,
                                filename: file.name,
                              );
                          setS(() => imgCtrl.text = url);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kLsCyan,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.cloud_upload_rounded, size: 16),
                        label: Text(
                          'Enviar',
                          style: alnText(12, weight: FontWeight.w800, color: Colors.black),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _kLsPurple),
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                final updated = BioBlock(
                  id: existing?.id ?? 'b_${DateTime.now().millisecondsSinceEpoch}',
                  type: type,
                  title: titleCtrl.text.trim(),
                  subtitle: subCtrl.text.trim().isEmpty ? null : subCtrl.text.trim(),
                  value: valCtrl.text.trim().isEmpty ? null : valCtrl.text.trim(),
                  url: urlCtrl.text.trim().isEmpty ? null : urlCtrl.text.trim(),
                  imageUrl: imgCtrl.text.trim().isEmpty ? null : imgCtrl.text.trim(),
                  enabled: existing?.enabled ?? true,
                );
                setState(() {
                  if (index != null) {
                    _blocks[index] = updated;
                  } else {
                    _blocks.add(updated);
                  }
                });
                _scheduleAutoSave();
                Navigator.of(ctx).pop();
              },
              child: Text('Salvar', style: alnText(13, weight: FontWeight.w700, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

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
          children: [
            first,
            const SizedBox(height: 10),
            second,
          ],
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

  Widget _liveStatusPreview() {
    final badgeText = _statusBadgeCtrl.text.trim().isNotEmpty
        ? _statusBadgeCtrl.text.trim()
        : (_statusOpen ? 'ABERTO AGORA' : 'FECHADO NO MOMENTO');
    final headline = _statusHeadlineCtrl.text.trim().isNotEmpty
        ? _statusHeadlineCtrl.text.trim()
        : (_statusOpen ? 'Atendimento disponível hoje' : 'Volte no próximo horário');
    final cta = _statusCtaLabelCtrl.text.trim().isNotEmpty
        ? _statusCtaLabelCtrl.text.trim()
        : 'Falar no WhatsApp';
    final followers = _statusFollowersCtrl.text.trim();
    final hasWifi = _wifiSsidCtrl.text.trim().isNotEmpty;
    final statusColor = _statusOpen ? _kLsEmerald : _kLsAmber;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            statusColor.withValues(alpha: 0.18),
            _kLsCyan.withValues(alpha: 0.08),
            kAlnSurface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusColor.withValues(alpha: 0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor.withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: statusColor),
                    const SizedBox(width: 5),
                    Text(
                      badgeText,
                      style: alnText(10.5, weight: FontWeight.w800, color: statusColor),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (hasWifi)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: _kLsCyan.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.wifi_rounded, size: 12, color: _kLsCyan),
                      const SizedBox(width: 4),
                      Text(
                        _wifiSsidCtrl.text.trim(),
                        style: alnText(10.5, weight: FontWeight.w700, color: _kLsCyan),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(headline, style: alnText(15, weight: FontWeight.w900)),
          if (followers.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(followers, style: alnText(11.5, color: kAlnTextSec)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  cta,
                  style: alnText(11.5, weight: FontWeight.w800, color: Colors.black),
                ),
              ),
              Text(
                '${_blocks.where((b) => b.enabled).length} links ativos no site',
                style: alnText(11.5, color: kAlnTextSec),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _blockCard(BioBlock b, int index) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: b.enabled
              ? _kLsCyan.withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (b.imageUrl != null && b.imageUrl!.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.network(
                    b.imageUrl!,
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Text(_emojiForType(b.type), style: const TextStyle(fontSize: 20)),
                  ),
                )
              else
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(_emojiForType(b.type), style: const TextStyle(fontSize: 18)),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.title,
                      style: alnText(
                        13.5,
                        weight: FontWeight.w800,
                        color: b.enabled ? Colors.white : kAlnTextSec,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${b.type}${b.subtitle != null ? ' · ${b.subtitle}' : ''}${(b.value ?? b.url) != null ? ' · ${b.value ?? b.url}' : ''}',
                      style: alnText(11, color: kAlnTextSec),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: b.enabled,
                activeThumbColor: _kLsEmerald,
                onChanged: (v) {
                  setState(() => _blocks[index] = b.copyWith(enabled: v));
                  _scheduleAutoSave();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _miniActionBtn(
                icon: Icons.arrow_upward_rounded,
                label: 'Subir',
                onTap: index > 0 ? () => _moveBlock(index, -1) : null,
              ),
              _miniActionBtn(
                icon: Icons.arrow_downward_rounded,
                label: 'Descer',
                onTap: index < _blocks.length - 1 ? () => _moveBlock(index, 1) : null,
              ),
              _miniActionBtn(
                icon: Icons.add_photo_alternate_outlined,
                label: _uploadingBlockIndex == index ? 'Enviando...' : 'Imagem',
                color: (b.imageUrl != null && b.imageUrl!.isNotEmpty)
                    ? _kLsEmerald
                    : _kLsAmber,
                onTap: _uploadingBlockIndex == index
                    ? null
                    : () => _pickAndUploadBlockImage(index),
              ),
              _miniActionBtn(
                icon: Icons.edit_outlined,
                label: 'Editar',
                color: _kLsCyan,
                onTap: () => _openBlockDialog(existing: b, index: index),
              ),
              _miniActionBtn(
                icon: Icons.delete_outline_rounded,
                label: 'Excluir',
                color: Colors.redAccent,
                onTap: () {
                  setState(() => _blocks.removeAt(index));
                  _scheduleAutoSave();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniActionBtn({
    required IconData icon,
    required String label,
    Color color = Colors.white70,
    VoidCallback? onTap,
  }) {
    final effectiveColor = onTap == null ? Colors.white24 : color;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: effectiveColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: alnText(11, weight: FontWeight.w700, color: effectiveColor),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: kAlnSurface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Links, Status & Wi-Fi', style: alnText(16, weight: FontWeight.w900)),
            Text(
              '${widget.site.title} · $_saveStatus',
              style: alnText(11, color: _kLsCyan),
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
            icon: const Icon(Icons.open_in_new_rounded, size: 16, color: _kLsCyan),
            label: Text('Abrir', style: alnText(12, weight: FontWeight.w700, color: _kLsCyan)),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          _liveStatusPreview(),
          const SizedBox(height: 16),

          // 1. Card de Status / Horário & Prova Social
          _cardSection(
            'Card de Status & Prova Social',
            Icons.store_mall_directory_rounded,
            _kLsEmerald,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _statusOpen,
                    activeThumbColor: _kLsEmerald,
                    title: Text('Status Aberto Agora (manual)',
                        style: alnText(13, weight: FontWeight.w700)),
                    subtitle: Text(
                      'Se preencher os Horários de Funcionamento e deixar Etiqueta/Destaque vazios, calcula automático.',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                    onChanged: (v) {
                      setState(() => _statusOpen = v);
                      _scheduleAutoSave();
                    },
                  ),
                ),
                const SizedBox(height: 10),
                _responsiveTwoFields(
                  TextField(
                    controller: _statusBadgeCtrl,
                    style: alnText(13),
                    decoration: _deco('Etiqueta (opcional, auto se vazio)'),
                  ),
                  TextField(
                    controller: _statusHeadlineCtrl,
                    style: alnText(13),
                    decoration: _deco('Destaque (opcional, auto se vazio)'),
                  ),
                ),
                const SizedBox(height: 10),
                _responsiveTwoFields(
                  TextField(
                    controller: _statusCtaLabelCtrl,
                    style: alnText(13),
                    decoration: _deco('Botão do card (ex: Reservar horário)'),
                  ),
                  TextField(
                    controller: _statusFollowersCtrl,
                    style: alnText(13),
                    decoration: _deco('Seguidores (ex: 659 seguidores)'),
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => setState(() => _showAdvancedStatus = !_showAdvancedStatus),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showAdvancedStatus
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                          color: _kLsCyan,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _showAdvancedStatus
                              ? 'Ocultar opções avançadas'
                              : 'Link do botão e avaliações manuais',
                          style: alnText(12, weight: FontWeight.w700, color: _kLsCyan),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showAdvancedStatus) ...[
                  const SizedBox(height: 8),
                  _responsiveTwoFields(
                    TextField(
                      controller: _statusCtaUrlCtrl,
                      style: alnText(13),
                      decoration: _deco('Link do botão (manual)'),
                    ),
                    TextField(
                      controller: _statusRatingCtrl,
                      style: alnText(13),
                      decoration: _deco('Avaliações do card (manual)'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Wi-Fi da Loja
          _cardSection(
            'Wi-Fi da Loja (Opcional)',
            Icons.wifi_rounded,
            _kLsCyan,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quem encostar na plaquinha vê o nome da rede e copia a senha do Wi-Fi com 1 toque.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                _responsiveTwoFields(
                  TextField(
                    controller: _wifiSsidCtrl,
                    style: alnText(13),
                    decoration: _deco('Nome da Rede Wi-Fi (SSID)'),
                  ),
                  TextField(
                    controller: _wifiPassCtrl,
                    style: alnText(13),
                    decoration: _deco('Senha do Wi-Fi'),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    ('WPA', 'WPA/WPA2'),
                    ('WEP', 'WEP'),
                    ('nopass', 'Rede Aberta'),
                  ].map((s) {
                    return ChoiceChip(
                      selected: _wifiSecurity == s.$1,
                      onSelected: (_) {
                        setState(() => _wifiSecurity = s.$1);
                        _scheduleAutoSave();
                      },
                      label: Text(s.$2, style: alnText(12, weight: FontWeight.w600)),
                      backgroundColor: kAlnSurfaceAlt,
                      selectedColor: _kLsCyan.withValues(alpha: 0.22),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Blocos & Botões
          _cardSection(
            'Blocos & Botões (${_blocks.length})',
            Icons.link_rounded,
            _kLsPurple,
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
                      'Reordene, edite ou ative/desative cada botão em tempo real.',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openBlockDialog(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kLsCyan,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: Text(
                        'Adicionar Bloco',
                        style: alnText(12, weight: FontWeight.w800, color: Colors.black),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      backgroundColor: kAlnSurfaceAlt,
                      label: Text('💬 + WhatsApp', style: alnText(11.5, weight: FontWeight.w600)),
                      onPressed: () => _openBlockDialog(
                        initialType: 'whatsapp',
                        initialTitle: 'Falar no WhatsApp',
                      ),
                    ),
                    ActionChip(
                      backgroundColor: kAlnSurfaceAlt,
                      label: Text('💠 + Pix', style: alnText(11.5, weight: FontWeight.w600)),
                      onPressed: () => _openBlockDialog(
                        initialType: 'pix',
                        initialTitle: 'Pagar via Pix',
                      ),
                    ),
                    ActionChip(
                      backgroundColor: kAlnSurfaceAlt,
                      label: Text('📸 + Instagram', style: alnText(11.5, weight: FontWeight.w600)),
                      onPressed: () => _openBlockDialog(
                        initialType: 'instagram',
                        initialTitle: 'Seguir no Instagram',
                      ),
                    ),
                    ActionChip(
                      backgroundColor: kAlnSurfaceAlt,
                      label: Text('⭐ + Avaliação Google', style: alnText(11.5, weight: FontWeight.w600)),
                      onPressed: () => _openBlockDialog(
                        initialType: 'google_review',
                        initialTitle: 'Avaliar no Google',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_blocks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text(
                        'Nenhum bloco ainda. Clique em "Adicionar Bloco" ou escolha um atalho acima.',
                        textAlign: TextAlign.center,
                        style: alnText(12.5, color: kAlnTextSec),
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < _blocks.length; i++) ...[
                    _blockCard(_blocks[i], i),
                    if (i < _blocks.length - 1) const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
