import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import 'whatsapp_prompt_card.dart';

/// Modelo de Item do Catálogo do WhatsApp Business
class WhatsappCatalogItem {
  final String id;
  final String name;
  final String shortDescription;
  final String mainBenefit;
  final String whatsIncluded;
  final String callToAction;
  final String coverImageUrl;

  const WhatsappCatalogItem({
    required this.id,
    required this.name,
    required this.shortDescription,
    required this.mainBenefit,
    required this.whatsIncluded,
    required this.callToAction,
    required this.coverImageUrl,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'shortDescription': shortDescription,
    'mainBenefit': mainBenefit,
    'whatsIncluded': whatsIncluded,
    'callToAction': callToAction,
    'coverImageUrl': coverImageUrl,
  };

  factory WhatsappCatalogItem.fromMap(Map<String, dynamic> map) =>
      WhatsappCatalogItem(
        id: map['id']?.toString() ?? UniqueKey().toString(),
        name: map['name']?.toString() ?? '',
        shortDescription: map['shortDescription']?.toString() ?? '',
        mainBenefit: map['mainBenefit']?.toString() ?? '',
        whatsIncluded: map['whatsIncluded']?.toString() ?? '',
        callToAction: map['callToAction']?.toString() ?? '',
        coverImageUrl: map['coverImageUrl']?.toString() ?? '',
      );
}

/// Modelo de Etiqueta e Controle do WhatsApp Business
class WhatsappConversationLabel {
  final String id;
  final String name;
  final String colorHex;
  final String whenToApply;
  final String nextAction;
  final String advanceExitCriteria;

  const WhatsappConversationLabel({
    required this.id,
    required this.name,
    required this.colorHex,
    required this.whenToApply,
    required this.nextAction,
    required this.advanceExitCriteria,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'colorHex': colorHex,
    'whenToApply': whenToApply,
    'nextAction': nextAction,
    'advanceExitCriteria': advanceExitCriteria,
  };

  factory WhatsappConversationLabel.fromMap(Map<String, dynamic> map) =>
      WhatsappConversationLabel(
        id: map['id']?.toString() ?? UniqueKey().toString(),
        name: map['name']?.toString() ?? '',
        colorHex: map['colorHex']?.toString() ?? '#25D366',
        whenToApply: map['whenToApply']?.toString() ?? '',
        nextAction: map['nextAction']?.toString() ?? '',
        advanceExitCriteria: map['advanceExitCriteria']?.toString() ?? '',
      );
}

/// Estado Completo de Configuração do WhatsApp Business
class WhatsappConfigState {
  final String displayName;
  final String category;
  final String description;
  final String profilePhotoUrl;
  final List<WhatsappCatalogItem> catalog;
  final List<WhatsappConversationLabel> labels;

  const WhatsappConfigState({
    this.displayName = '',
    this.category = '',
    this.description = '',
    this.profilePhotoUrl = '',
    this.catalog = const [],
    this.labels = const [],
  });

  WhatsappConfigState copyWith({
    String? displayName,
    String? category,
    String? description,
    String? profilePhotoUrl,
    List<WhatsappCatalogItem>? catalog,
    List<WhatsappConversationLabel>? labels,
  }) => WhatsappConfigState(
    displayName: displayName ?? this.displayName,
    category: category ?? this.category,
    description: description ?? this.description,
    profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
    catalog: catalog ?? this.catalog,
    labels: labels ?? this.labels,
  );

  Map<String, dynamic> toMap() => {
    'displayName': displayName,
    'category': category,
    'description': description,
    'profilePhotoUrl': profilePhotoUrl,
    'catalog': catalog.map((e) => e.toMap()).toList(),
    'labels': labels.map((e) => e.toMap()).toList(),
  };

  factory WhatsappConfigState.fromMap(Map<String, dynamic> map) =>
      WhatsappConfigState(
        displayName: map['displayName']?.toString() ?? '',
        category: map['category']?.toString() ?? '',
        description: map['description']?.toString() ?? '',
        profilePhotoUrl: map['profilePhotoUrl']?.toString() ?? '',
        catalog: [
          if (map['catalog'] is List)
            for (final item in map['catalog'] as List)
              if (item is Map)
                WhatsappCatalogItem.fromMap(Map<String, dynamic>.from(item)),
        ],
        labels: [
          if (map['labels'] is List)
            for (final item in map['labels'] as List)
              if (item is Map)
                WhatsappConversationLabel.fromMap(
                  Map<String, dynamic>.from(item),
                ),
        ],
      );
}

/// Provider de Configuração do WhatsApp Business com Cache Local e Sincronização
final whatsappConfigProvider =
    StateNotifierProvider<WhatsappConfigNotifier, AsyncValue<WhatsappConfigState>>(
      (ref) => WhatsappConfigNotifier(ref),
    );

class WhatsappConfigNotifier
    extends StateNotifier<AsyncValue<WhatsappConfigState>> {
  final Ref ref;
  static const _cacheKey = 'aln_whatsapp_config_cache_v1';

  WhatsappConfigNotifier(this.ref) : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedStr = prefs.getString(_cacheKey);
      if (cachedStr != null && cachedStr.isNotEmpty) {
        try {
          final cachedMap = jsonDecode(cachedStr) as Map<String, dynamic>;
          state = AsyncValue.data(WhatsappConfigState.fromMap(cachedMap));
        } catch (_) {}
      }

      final result = await ref
          .read(convexClientProvider)
          .query('alinhamento:getWhatsappConfig', {});

      if (result is Map) {
        final config = WhatsappConfigState.fromMap(
          Map<String, dynamic>.from(result),
        );
        state = AsyncValue.data(config);
        await prefs.setString(_cacheKey, jsonEncode(config.toMap()));
      } else if (!state.hasValue) {
        state = const AsyncValue.data(WhatsappConfigState());
      }
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  Future<void> save(WhatsappConfigState newState) async {
    state = AsyncValue.data(newState);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(newState.toMap()));

      await ref
          .read(convexClientProvider)
          .mutation('alinhamento:saveWhatsappConfig', newState.toMap());
    } catch (e) {
      debugPrint('[WhatsappConfig] Sincronização offline: $e');
    }
  }
}

/// Componente Principal de Gestão do WhatsApp Business
class WhatsappBusinessSection extends ConsumerStatefulWidget {
  final GlobalKey? profileKey;
  final GlobalKey? catalogKey;
  final GlobalKey? labelsKey;
  final GlobalKey? promptKey;

  const WhatsappBusinessSection({
    super.key,
    this.profileKey,
    this.catalogKey,
    this.labelsKey,
    this.promptKey,
  });

  @override
  ConsumerState<WhatsappBusinessSection> createState() =>
      _WhatsappBusinessSectionState();
}

class _WhatsappBusinessSectionState
    extends ConsumerState<WhatsappBusinessSection> {
  final _profileFormKey = GlobalKey<FormState>();

  late TextEditingController _nameCtrl;
  late TextEditingController _categoryCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _photoCtrl;

  bool _isUploadingPhoto = false;
  bool _isSavingProfile = false;
  bool _initialized = false;

  static const _categorySuggestions = [
    'Tecnologia & Software',
    'Consultoria Empresarial',
    'Agência & Marketing',
    'Serviços Profissionais',
    'Educação & Treinamento',
    'Saúde & Bem-estar',
    'Varejo & E-commerce',
    'Alimentação & Bebidas',
    'Imobiliária & Construção',
    'Finanças & Contabilidade',
  ];

  static const _labelColorPresets = [
    '#25D366', // Verde WhatsApp
    '#00E5FF', // Ciano Neon
    '#3B82F6', // Azul
    '#8B5CF6', // Roxo
    '#EC4899', // Rosa
    '#F59E0B', // Laranja / Âmbar
    '#EF4444', // Vermelho
    '#10B981', // Esmeralda
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _categoryCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    _photoCtrl = TextEditingController();
    _descCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _descCtrl.dispose();
    _photoCtrl.dispose();
    super.dispose();
  }

  void _syncControllers(WhatsappConfigState config) {
    if (!_initialized) {
      _nameCtrl.text = config.displayName;
      _categoryCtrl.text = config.category;
      _descCtrl.text = config.description;
      _photoCtrl.text = config.profilePhotoUrl;
      _initialized = true;
    }
  }

  Future<void> _pickAndUploadPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 88,
    );
    if (picked == null) return;

    setState(() => _isUploadingPhoto = true);
    try {
      final bytes = await picked.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';

      final uploadedUrl = await ref
          .read(authServiceProvider)
          .uploadFile(
            token: token,
            fileBytes: bytes,
            filename: picked.name.isNotEmpty ? picked.name : 'whatsapp_avatar.jpg',
          );

      if (!mounted) return;
      setState(() {
        _photoCtrl.text = uploadedUrl;
        _isUploadingPhoto = false;
      });

      final current =
          ref.read(whatsappConfigProvider).value ?? const WhatsappConfigState();
      await ref
          .read(whatsappConfigProvider.notifier)
          .save(current.copyWith(profilePhotoUrl: uploadedUrl));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto de perfil do WhatsApp atualizada com sucesso!'),
            backgroundColor: Color(0xFF25D366),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível enviar a foto: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _saveProfile() async {
    if (!_profileFormKey.currentState!.validate()) return;
    setState(() => _isSavingProfile = true);
    try {
      final current =
          ref.read(whatsappConfigProvider).value ?? const WhatsappConfigState();
      final updated = current.copyWith(
        displayName: _nameCtrl.text.trim(),
        category: _categoryCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        profilePhotoUrl: _photoCtrl.text.trim(),
      );

      await ref.read(whatsappConfigProvider.notifier).save(updated);

      if (mounted) {
        setState(() => _isSavingProfile = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perfil do WhatsApp salvo com sucesso!'),
            backgroundColor: Color(0xFF25D366),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSavingProfile = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar perfil: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _openCatalogDialog([WhatsappCatalogItem? item]) async {
    final formKey = GlobalKey<FormState>();
    var name = item?.name ?? '';
    var shortDesc = item?.shortDescription ?? '';
    var mainBenefit = item?.mainBenefit ?? '';
    var whatsIncluded = item?.whatsIncluded ?? '';
    var callToAction = item?.callToAction ?? 'Solicitar Proposta';
    var coverImageUrl = item?.coverImageUrl ?? '';
    var isUploadingCover = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> pickCoverImage() async {
            final picker = ImagePicker();
            final picked = await picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: 1280,
              maxHeight: 960,
              imageQuality: 86,
            );
            if (picked == null) return;
            setDialogState(() => isUploadingCover = true);
            try {
              final bytes = await picked.readAsBytes();
              final prefs = await SharedPreferences.getInstance();
              final token = prefs.getString('auth_jwt_token') ?? '';
              final uploadedUrl = await ref
                  .read(authServiceProvider)
                  .uploadFile(
                    token: token,
                    fileBytes: bytes,
                    filename: picked.name.isNotEmpty
                        ? picked.name
                        : 'catalog_cover.jpg',
                  );
              setDialogState(() {
                coverImageUrl = uploadedUrl;
                isUploadingCover = false;
              });
            } catch (e) {
              setDialogState(() => isUploadingCover = false);
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text('Erro ao enviar imagem: $e'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            }
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF14161E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: const Color(0xFF25D366).withOpacity(0.3),
                width: 1.2,
              ),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF25D366).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.shopping_bag_outlined,
                    color: Color(0xFF25D366),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  item == null ? 'Novo Item no Catálogo' : 'Editar Item do Catálogo',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: 140,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C0E14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                          ),
                          image: coverImageUrl.isNotEmpty
                              ? DecorationImage(
                                  image: NetworkImage(coverImageUrl),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: Stack(
                          children: [
                            if (coverImageUrl.isEmpty)
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.image_outlined,
                                      size: 36,
                                      color: Colors.white.withOpacity(0.4),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Imagem de capa do item',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.white.withOpacity(0.6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: isUploadingCover
                                  ? const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF25D366),
                                        ),
                                      ),
                                    )
                                  : ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF25D366),
                                        foregroundColor: Colors.black,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: pickCoverImage,
                                      icon: const Icon(
                                        Icons.camera_alt_outlined,
                                        size: 16,
                                      ),
                                      label: Text(
                                        coverImageUrl.isEmpty
                                            ? 'Anexar imagem'
                                            : 'Trocar imagem',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                            ),
                            if (coverImageUrl.isNotEmpty)
                              Positioned(
                                left: 8,
                                bottom: 8,
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.redAccent,
                                  ),
                                  tooltip: 'Remover imagem',
                                  onPressed: () => setDialogState(
                                    () => coverImageUrl = '',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        initialValue: name,
                        onChanged: (v) => name = v,
                        decoration: const InputDecoration(
                          labelText: 'Nome do Item / Serviço',
                          hintText: 'Ex.: Implantação SaaS White-Label',
                          prefixIcon: Icon(Icons.title, size: 20),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Informe o nome do item.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: shortDesc,
                        onChanged: (v) => shortDesc = v,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Descrição Curta',
                          hintText: 'Resumo rápido da oferta em 1 ou 2 frases.',
                          prefixIcon: Icon(Icons.short_text, size: 20),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Informe uma descrição curta.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: mainBenefit,
                        onChanged: (v) => mainBenefit = v,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Benefício Principal',
                          hintText: 'Qual transformação ou ganho gera para o comprador?',
                          prefixIcon: Icon(Icons.bolt, color: Color(0xFF25D366), size: 20),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Informe o benefício principal.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: whatsIncluded,
                        onChanged: (v) => whatsIncluded = v,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'O que está incluído (Escopo e Entregáveis)',
                          hintText: '• App White-Label\n• Painel de Controle\n• VPS configurada\n• Suporte inicial',
                          prefixIcon: Icon(Icons.inventory_2_outlined, size: 20),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Informe o que está incluído na oferta.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: callToAction,
                        onChanged: (v) => callToAction = v,
                        decoration: const InputDecoration(
                          labelText: 'Chamada para Ação (CTA)',
                          hintText: 'Ex.: Solicitar Proposta / Agendar Demonstração',
                          prefixIcon: Icon(Icons.touch_app_outlined, size: 20),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Informe a chamada para ação.'
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.black,
                ),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final current =
                      ref.read(whatsappConfigProvider).value ??
                      const WhatsappConfigState();
                  final newItem = WhatsappCatalogItem(
                    id: item?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                    name: name.trim(),
                    shortDescription: shortDesc.trim(),
                    mainBenefit: mainBenefit.trim(),
                    whatsIncluded: whatsIncluded.trim(),
                    callToAction: callToAction.trim(),
                    coverImageUrl: coverImageUrl.trim(),
                  );

                  final updatedCatalog = List<WhatsappCatalogItem>.from(
                    current.catalog,
                  );
                  if (item != null) {
                    final idx = updatedCatalog.indexWhere(
                      (e) => e.id == item.id,
                    );
                    if (idx >= 0) updatedCatalog[idx] = newItem;
                  } else {
                    updatedCatalog.add(newItem);
                  }

                  await ref
                      .read(whatsappConfigProvider.notifier)
                      .save(current.copyWith(catalog: updatedCatalog));

                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                },
                child: Text(
                  item == null ? 'Adicionar ao Catálogo' : 'Salvar Alterações',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _removeCatalogItem(WhatsappCatalogItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover item do catálogo?'),
        content: Text('Deseja excluir "${item.name}" do catálogo do WhatsApp?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final current =
          ref.read(whatsappConfigProvider).value ?? const WhatsappConfigState();
      final updatedCatalog = current.catalog
          .where((e) => e.id != item.id)
          .toList();
      await ref
          .read(whatsappConfigProvider.notifier)
          .save(current.copyWith(catalog: updatedCatalog));
    }
  }

  Future<void> _openLabelDialog([WhatsappConversationLabel? label]) async {
    final formKey = GlobalKey<FormState>();
    var name = label?.name ?? '';
    var colorHex = label?.colorHex ?? '#25D366';
    var whenToApply = label?.whenToApply ?? '';
    var nextAction = label?.nextAction ?? '';
    var advanceExitCriteria = label?.advanceExitCriteria ?? '';

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF14161E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: const Color(0xFF25D366).withOpacity(0.3),
              width: 1.2,
            ),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF25D366).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.label_outlined,
                  color: Color(0xFF25D366),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                label == null ? 'Nova Etiqueta de Conversa' : 'Editar Etiqueta',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      initialValue: name,
                      onChanged: (v) => name = v,
                      decoration: const InputDecoration(
                        labelText: 'Nome da Etiqueta',
                        hintText: 'Ex.: Lead Qualificado / Diagnóstico',
                        prefixIcon: Icon(Icons.label_important_outline, size: 20),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Informe o nome da etiqueta.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cor da Etiqueta no WhatsApp',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.8),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            for (final hex in _labelColorPresets)
                              GestureDetector(
                                onTap: () =>
                                    setDialogState(() => colorHex = hex),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: _parseHex(hex),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: colorHex == hex
                                          ? Colors.white
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                    boxShadow: colorHex == hex
                                        ? [
                                            BoxShadow(
                                              color: _parseHex(
                                                hex,
                                              ).withOpacity(0.5),
                                              blurRadius: 8,
                                              spreadRadius: 1,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: colorHex == hex
                                      ? const Icon(
                                          Icons.check,
                                          size: 18,
                                          color: Colors.black,
                                        )
                                      : null,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      initialValue: whenToApply,
                      onChanged: (v) => whenToApply = v,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Quando aplicar (Gatilho)',
                        hintText: 'Quando o interessado responder positivamente à abordagem.',
                        prefixIcon: Icon(Icons.rule, size: 20),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Informe quando esta etiqueta deve ser aplicada.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: nextAction,
                      onChanged: (v) => nextAction = v,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Ação seguinte (Próximo Passo)',
                        hintText: 'Enviar mensagem de qualificação em até 10 minutos.',
                        prefixIcon: Icon(Icons.arrow_forward_rounded, size: 20),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Informe qual é a ação seguinte imediata.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: advanceExitCriteria,
                      onChanged: (v) => advanceExitCriteria = v,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Critério de avanço/saída',
                        hintText: 'Avança para "Proposta Enviada" após a reunião comercial.',
                        prefixIcon: Icon(Icons.exit_to_app, size: 20),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Informe o critério para avançar ou sair desta etapa.'
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF25D366),
                foregroundColor: Colors.black,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final current =
                    ref.read(whatsappConfigProvider).value ??
                    const WhatsappConfigState();
                final newLabel = WhatsappConversationLabel(
                  id: label?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                  name: name.trim(),
                  colorHex: colorHex,
                  whenToApply: whenToApply.trim(),
                  nextAction: nextAction.trim(),
                  advanceExitCriteria: advanceExitCriteria.trim(),
                );

                final updatedLabels = List<WhatsappConversationLabel>.from(
                  current.labels,
                );
                if (label != null) {
                  final idx = updatedLabels.indexWhere((e) => e.id == label.id);
                  if (idx >= 0) updatedLabels[idx] = newLabel;
                } else {
                  updatedLabels.add(newLabel);
                }

                await ref
                    .read(whatsappConfigProvider.notifier)
                    .save(current.copyWith(labels: updatedLabels));

                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              },
              child: Text(
                label == null ? 'Criar Etiqueta' : 'Salvar Alterações',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeLabel(WhatsappConversationLabel label) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover etiqueta?'),
        content: Text('Deseja excluir a etiqueta "${label.name}" do funil?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final current =
          ref.read(whatsappConfigProvider).value ?? const WhatsappConfigState();
      final updatedLabels = current.labels
          .where((e) => e.id != label.id)
          .toList();
      await ref
          .read(whatsappConfigProvider.notifier)
          .save(current.copyWith(labels: updatedLabels));
    }
  }

  void _loadRecommendedLabels() async {
    final current =
        ref.read(whatsappConfigProvider).value ?? const WhatsappConfigState();
    final recommended = [
      const WhatsappConversationLabel(
        id: 'rec_lead_novo',
        name: 'Lead Novo',
        colorHex: '#3B82F6',
        whenToApply: 'Assim que o interessado manda a primeira mensagem no WhatsApp.',
        nextAction: 'Responder com mensagem de saudação e pergunta diagnóstica em até 5 minutos.',
        advanceExitCriteria: 'Avança para "Qualificado" quando demonstrar perfil de compra, ou sai se não responder.',
      ),
      const WhatsappConversationLabel(
        id: 'rec_qualificado',
        name: 'Qualificado / Diagnóstico',
        colorHex: '#00E5FF',
        whenToApply: 'Quando o interessado relata a dor principal e confirma interesse na solução.',
        nextAction: 'Apresentar a oferta conectada ao problema e convidar para demonstração/diagnóstico.',
        advanceExitCriteria: 'Avança para "Proposta Enviada" após alinhamento do escopo.',
      ),
      const WhatsappConversationLabel(
        id: 'rec_proposta',
        name: 'Proposta Enviada',
        colorHex: '#F59E0B',
        whenToApply: 'Após o envio do link da proposta comercial ou orçamento detalhado.',
        nextAction: 'Realizar follow-up em 24h para tirar dúvidas e negociar condições.',
        advanceExitCriteria: 'Avança para "Fechado" mediante aprovação, ou move para "Follow-up Futuro".',
      ),
      const WhatsappConversationLabel(
        id: 'rec_fechado',
        name: 'Fechado / Onboarding',
        colorHex: '#25D366',
        whenToApply: 'Contrato assinado ou primeiro pagamento/sinal confirmado.',
        nextAction: 'Enviar mensagem de boas-vindas e checklist de implantação/onboarding.',
        advanceExitCriteria: 'Permanece ativa até a entrega do primeiro resultado de valor.',
      ),
    ];

    await ref
        .read(whatsappConfigProvider.notifier)
        .save(current.copyWith(labels: recommended));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Etiquetas recomendadas carregadas com sucesso!'),
          backgroundColor: Color(0xFF25D366),
        ),
      );
    }
  }

  Color _parseHex(String hex) {
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return const Color(0xFF25D366);
    }
  }

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(whatsappConfigProvider);

    return configAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(color: Color(0xFF25D366)),
        ),
      ),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
              const SizedBox(height: 12),
              Text('Erro ao carregar configurações: $e'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.refresh(whatsappConfigProvider),
                child: const Text('Tentar Novamente'),
              ),
            ],
          ),
        ),
      ),
      data: (config) {
        _syncControllers(config);
        final descLength = _descCtrl.text.length;
        final descProgress = (descLength / 256.0).clamp(0.0, 1.0);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ==========================================================
            // 1. CONFIGURAÇÃO DO PERFIL DO WHATSAPP BUSINESS
            // ==========================================================
            Container(
              key: widget.profileKey,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: const Color(0xFF141720),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF25D366).withOpacity(0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF25D366).withOpacity(0.05),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _profileFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF25D366).withOpacity(0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.storefront_outlined,
                              color: Color(0xFF25D366),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Perfil do WhatsApp Business',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Configure as informações públicas exibidas para os clientes no WhatsApp.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.white60,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Foto de Perfil com Anexo de Imagem
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF25D366),
                                    width: 2.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF25D366).withOpacity(0.3),
                                      blurRadius: 12,
                                    ),
                                  ],
                                  color: const Color(0xFF0C0E14),
                                  image: _photoCtrl.text.isNotEmpty
                                      ? DecorationImage(
                                          image: NetworkImage(_photoCtrl.text),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                ),
                                child: _photoCtrl.text.isEmpty
                                    ? const Icon(
                                        Icons.person_outline,
                                        size: 42,
                                        color: Color(0xFF25D366),
                                      )
                                    : null,
                              ),
                              if (_isUploadingPhoto)
                                Container(
                                  width: 84,
                                  height: 84,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.black54,
                                  ),
                                  child: const Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      color: Color(0xFF25D366),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Foto de Perfil',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Use a logo oficial ou foto comercial nítida.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white54,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF25D366),
                                        foregroundColor: Colors.black,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: _isUploadingPhoto
                                          ? null
                                          : _pickAndUploadPhoto,
                                      icon: const Icon(
                                        Icons.photo_camera_back_outlined,
                                        size: 16,
                                      ),
                                      label: Text(
                                        _photoCtrl.text.isEmpty
                                            ? 'Anexar foto'
                                            : 'Trocar foto',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (_photoCtrl.text.isNotEmpty)
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white70,
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        onPressed: () {
                                          setState(() => _photoCtrl.text = '');
                                          ref
                                              .read(
                                                whatsappConfigProvider.notifier,
                                              )
                                              .save(
                                                config.copyWith(
                                                  profilePhotoUrl: '',
                                                ),
                                              );
                                        },
                                        icon: const Icon(Icons.clear, size: 16),
                                        label: const Text('Remover'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Nome de Exibição
                      TextFormField(
                        controller: _nameCtrl,
                        maxLength: 150,
                        decoration: const InputDecoration(
                          labelText: 'Nome de Exibição',
                          hintText: 'Ex.: FGA Soluções Tecnológicas',
                          prefixIcon: Icon(
                            Icons.badge_outlined,
                            color: Color(0xFF25D366),
                            size: 20,
                          ),
                          helperText:
                              'Nome comercial visível no perfil do WhatsApp Business.',
                          counterText: '',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Informe o nome de exibição.'
                            : null,
                      ),
                      const SizedBox(height: 16),

                      // Categoria Comercial
                      TextFormField(
                        controller: _categoryCtrl,
                        decoration: InputDecoration(
                          labelText: 'Categoria do Negócio',
                          hintText: 'Ex.: Tecnologia & Software',
                          prefixIcon: const Icon(
                            Icons.category_outlined,
                            color: Color(0xFF25D366),
                            size: 20,
                          ),
                          suffixIcon: PopupMenuButton<String>(
                            icon: const Icon(Icons.arrow_drop_down),
                            tooltip: 'Selecionar categoria sugerida',
                            onSelected: (cat) => setState(
                              () => _categoryCtrl.text = cat,
                            ),
                            itemBuilder: (_) => [
                              for (final cat in _categorySuggestions)
                                PopupMenuItem(value: cat, child: Text(cat)),
                            ],
                          ),
                          helperText:
                              'Defina o ramo de atividade da sua empresa.',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Informe a categoria comercial.'
                            : null,
                      ),
                      const SizedBox(height: 16),

                      // Descrição Comercial (até 256 caracteres)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextFormField(
                            controller: _descCtrl,
                            maxLength: 256,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Descrição Comercial',
                              hintText:
                                  'Resuma em até 256 caracteres o que sua empresa entrega, para quem é e a chamada para iniciar a conversa.',
                              alignLabelWithHint: true,
                              prefixIcon: Padding(
                                padding: EdgeInsets.only(bottom: 60),
                                child: Icon(
                                  Icons.description_outlined,
                                  color: Color(0xFF25D366),
                                  size: 20,
                                ),
                              ),
                              counterText: '',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Informe a descrição comercial.';
                              }
                              if (v.trim().length > 256) {
                                return 'A descrição deve ter no máximo 256 caracteres.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Limite do WhatsApp Business: 256 caracteres',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withOpacity(0.5),
                                ),
                              ),
                              Text(
                                '$descLength / 256',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: descLength > 240
                                      ? Colors.orangeAccent
                                      : const Color(0xFF25D366),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: descProgress,
                              minHeight: 4,
                              backgroundColor: Colors.white10,
                              valueColor: AlwaysStoppedAnimation(
                                descLength > 240
                                    ? Colors.orangeAccent
                                    : const Color(0xFF25D366),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Botão Salvar Perfil
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF25D366),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 14,
                            ),
                          ),
                          onPressed: _isSavingProfile ? null : _saveProfile,
                          icon: _isSavingProfile
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline, size: 20),
                          label: Text(
                            _isSavingProfile
                                ? 'Salvando...'
                                : 'Salvar Perfil do WhatsApp',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ==========================================================
            // 2. ESTRUTURA DE CATÁLOGO COMERCIAL
            // ==========================================================
            Container(
              key: widget.catalogKey,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: const Color(0xFF141720),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF00E5FF).withOpacity(0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00E5FF).withOpacity(0.04),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00E5FF).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            color: Color(0xFF00E5FF),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Catálogo Comercial',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF00E5FF).withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${config.catalog.length}',
                                      style: const TextStyle(
                                        color: Color(0xFF00E5FF),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Apresente suas ofertas com benefício, escopo e chamada para ação no WhatsApp.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white60,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF00E5FF),
                            foregroundColor: Colors.black,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _openCatalogDialog(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text(
                            'Novo Item',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (config.catalog.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C0E14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.store_mall_directory_outlined,
                                size: 48,
                                color: Colors.white.withOpacity(0.3),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Nenhum item cadastrado no catálogo',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Crie itens para estruturar suas ofertas com benefício principal, entregáveis e CTA.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white38,
                                ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF00E5FF),
                                  side: const BorderSide(
                                    color: Color(0xFF00E5FF),
                                  ),
                                ),
                                onPressed: () => _openCatalogDialog(),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Adicionar Primeiro Item'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: config.catalog.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, index) {
                          final item = config.catalog[index];
                          return Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C0E14),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 100,
                                      height: 100,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.04),
                                        borderRadius: const BorderRadius.only(
                                          topLeft: Radius.circular(12),
                                          bottomRight: Radius.circular(12),
                                        ),
                                        image: item.coverImageUrl.isNotEmpty
                                            ? DecorationImage(
                                                image: NetworkImage(
                                                  item.coverImageUrl,
                                                ),
                                                fit: BoxFit.cover,
                                              )
                                            : null,
                                      ),
                                      child: item.coverImageUrl.isEmpty
                                          ? const Icon(
                                              Icons.image_outlined,
                                              color: Colors.white38,
                                              size: 32,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item.shortDescription,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Colors.white70,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      icon: const Icon(
                                        Icons.more_vert,
                                        color: Colors.white70,
                                      ),
                                      onSelected: (action) {
                                        if (action == 'edit') {
                                          _openCatalogDialog(item);
                                        } else if (action == 'delete') {
                                          _removeCatalogItem(item);
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              Icon(Icons.edit_outlined, size: 18),
                                              SizedBox(width: 8),
                                              Text('Editar'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.delete_outline,
                                                color: Colors.redAccent,
                                                size: 18,
                                              ),
                                              SizedBox(width: 8),
                                              Text(
                                                'Excluir',
                                                style: TextStyle(
                                                  color: Colors.redAccent,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    0,
                                    14,
                                    12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF00E5FF,
                                          ).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.bolt,
                                              size: 16,
                                              color: Color(0xFF00E5FF),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Benefício: ${item.mainBenefit}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF00E5FF),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Inclui: ${item.whatsIncluded}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.white.withOpacity(0.65),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(
                                                0xFF25D366,
                                              ).withOpacity(0.15),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: const Color(
                                                  0xFF25D366,
                                                ).withOpacity(0.3),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.touch_app_outlined,
                                                  size: 14,
                                                  color: Color(0xFF25D366),
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'CTA: ${item.callToAction}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: Color(0xFF25D366),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),

            // ==========================================================
            // 3. ORGANIZAÇÃO DAS CONVERSAS (ETIQUETAS E CONTROLE)
            // ==========================================================
            Container(
              key: widget.labelsKey,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: const Color(0xFF141720),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF8B5CF6).withOpacity(0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF8B5CF6).withOpacity(0.04),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B5CF6).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.label_important_outline,
                            color: Color(0xFF8B5CF6),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Organização das Conversas',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF8B5CF6).withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${config.labels.length}',
                                      style: const TextStyle(
                                        color: Color(0xFF8B5CF6),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Etiquetas e controle de funil para padronizar o atendimento e avanço comercial.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white60,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF8B5CF6),
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _openLabelDialog(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text(
                            'Nova Etiqueta',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (config.labels.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C0E14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.loyalty_outlined,
                                size: 48,
                                color: Colors.white.withOpacity(0.3),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Nenhuma etiqueta cadastrada',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Organize as conversas por gatilhos de aplicação, próxima ação e critérios de saída.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white38,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF8B5CF6),
                                    ),
                                    onPressed: _loadRecommendedLabels,
                                    icon: const Icon(Icons.auto_awesome, size: 16),
                                    label: const Text('Carregar Sugestões do Playbook'),
                                  ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF8B5CF6),
                                      side: const BorderSide(
                                        color: Color(0xFF8B5CF6),
                                      ),
                                    ),
                                    onPressed: () => _openLabelDialog(),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text('Criar Manualmente'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: config.labels.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, index) {
                          final label = config.labels[index];
                          final labelColor = _parseHex(label.colorHex);

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C0E14),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: labelColor.withOpacity(0.3),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: labelColor.withOpacity(0.18),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: labelColor.withOpacity(0.6),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: labelColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            label.name,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                              color: labelColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: Colors.white70,
                                      ),
                                      tooltip: 'Editar etiqueta',
                                      onPressed: () => _openLabelDialog(label),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                        color: Colors.redAccent,
                                      ),
                                      tooltip: 'Excluir etiqueta',
                                      onPressed: () => _removeLabel(label),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _buildLabelDetailRow(
                                  icon: Icons.rule,
                                  title: 'Quando aplicar',
                                  detail: label.whenToApply,
                                  color: Colors.white70,
                                ),
                                const SizedBox(height: 8),
                                _buildLabelDetailRow(
                                  icon: Icons.arrow_forward_rounded,
                                  title: 'Ação seguinte',
                                  detail: label.nextAction,
                                  color: const Color(0xFF00E5FF),
                                ),
                                const SizedBox(height: 8),
                                _buildLabelDetailRow(
                                  icon: Icons.exit_to_app,
                                  title: 'Critério de avanço/saída',
                                  detail: label.advanceExitCriteria,
                                  color: Colors.amberAccent,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),

            // ==========================================================
            // 4. PROMPT DE IA DO PLAYBOOK WHATSAPP
            // ==========================================================
            Padding(
              key: widget.promptKey,
              padding: const EdgeInsets.only(bottom: 24),
              child: const WhatsappPromptCard(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLabelDetailRow({
    required IconData icon,
    required String title,
    required String detail,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 13, color: Colors.white70),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                TextSpan(text: detail),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
