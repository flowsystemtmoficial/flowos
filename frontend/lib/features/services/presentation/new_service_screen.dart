import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../../core/theme/flow_theme.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/utils/url_helper.dart';
import '../data/service_service.dart';
import '../../members/data/member_service.dart';
import '../../../core/auth/business_localization.dart';

class NewServiceScreen extends ConsumerStatefulWidget {
  final ServiceModel? serviceToEdit;
  const NewServiceScreen({super.key, this.serviceToEdit});

  @override
  ConsumerState<NewServiceScreen> createState() => _NewServiceScreenState();
}

class _NewServiceScreenState extends ConsumerState<NewServiceScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _priceController = TextEditingController();
  final _durationController = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  XFile? _selectedImage;
  String? _existingPhotoUrl;

  String? _selectedCategoryId;
  final List<String> _selectedBarbersIds = [];

  bool _isLoading = false;

  bool get _canConfirm =>
      _nameController.text.trim().isNotEmpty &&
      _priceController.text.trim().isNotEmpty &&
      !_isLoading;

  bool get _isEditing => widget.serviceToEdit != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _nameController.text = widget.serviceToEdit!.name;
      _descController.text = widget.serviceToEdit!.description ?? '';
      _priceController.text =
          (widget.serviceToEdit!.priceCents / 100).toStringAsFixed(2);
      if (widget.serviceToEdit!.durationMinutes != null) {
        _durationController.text =
            widget.serviceToEdit!.durationMinutes.toString();
      }
      _selectedCategoryId = widget.serviceToEdit!.categoryId;
      if (widget.serviceToEdit!.assignedBarbers != null) {
        _selectedBarbersIds.addAll(widget.serviceToEdit!.assignedBarbers!);
      }
      _existingPhotoUrl = widget.serviceToEdit!.photoUrl;
    }
    _nameController.addListener(() => setState(() {}));
    _priceController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    _showPhotoOptions();
  }

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF13131A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: Color(0xFF00F0FF)),
              title: const Text('Biblioteca do Agenda OS', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                _showLibraryDialog();
              },
            ),
            ListTile(
              leading: const Icon(Icons.add_a_photo_outlined, color: Colors.purpleAccent),
              title: const Text('Escolher do Celular', style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  final XFile? image = await _picker.pickImage(
                      source: ImageSource.gallery, imageQuality: 70);
                  if (image != null) {
                    setState(() {
                      _selectedImage = image;
                      _existingPhotoUrl = null;
                    });
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Erro ao selecionar imagem: $e')),
                    );
                  }
                }
              },
            ),
            if (_selectedImage != null || (_existingPhotoUrl != null && _existingPhotoUrl!.isNotEmpty))
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text('Remover Foto', style: TextStyle(color: Colors.redAccent)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _selectedImage = null;
                    _existingPhotoUrl = null;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showLibraryDialog() async {
    showDialog(
      context: context,
      builder: (ctx) => _LibrarySelectionDialog(
        onSelect: (path) {
          setState(() {
            _selectedImage = XFile(path);
            _existingPhotoUrl = null;
          });
        },
      ),
    );
  }

  int _parsePriceToCents(String text) {
    final cleaned = text.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (cleaned.isEmpty) return 0;
    final normalized = cleaned.replaceAll(',', '.');
    final val = double.tryParse(normalized) ?? 0.0;
    return (val * 100).round();
  }

  Future<void> _createCategory() async {
    final catController = TextEditingController();
    final newCategoryId = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF13131A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const FlowAppBarTitle(
          title: 'Nova Categoria',
          icon: Icons.category_outlined,
          gradientColors: [Colors.purpleAccent, Colors.deepPurple],
        ),
        content: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: TextField(
              controller: catController,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              cursorColor: FlowTheme.accentCyan,
              decoration: InputDecoration(
                hintText: 'Nome da Categoria...',
                hintStyle:
                    TextStyle(color: Colors.white.withValues(alpha: 0.3)),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.08)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.08)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                      color: Color(0xFF00F0FF), width: 1.5),
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancelar',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
          ),
          GestureDetector(
            onTap: () async {
              if (catController.text.trim().isEmpty) return;
              try {
                final convex = ref.read(convexClientProvider);
                final id = await convex.mutation('api:createCategory', {
                  'name': catController.text.trim(),
                });
                ref.invalidate(categoriesProvider);
                if (ctx.mounted) Navigator.pop(ctx, id as String?);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Erro: $e')),
                  );
                }
              }
            },
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Criar',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (newCategoryId != null) {
      setState(() => _selectedCategoryId = newCategoryId);
    }
  }

  Future<void> _createService() async {
    if (!_canConfirm) return;
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      final priceCents = _parsePriceToCents(_priceController.text);
      final duration = int.tryParse(_durationController.text.trim());
      String? photoUrl = _existingPhotoUrl;

      if (_selectedImage != null) {
        if (_selectedImage!.path.startsWith('assets/')) {
          photoUrl = _selectedImage!.path;
        } else if (_selectedImage!.path.startsWith('http')) {
          photoUrl = _selectedImage!.path;
        } else {
          // Upload físico do arquivo na VPS
          final token = ref.read(authTokenProvider) ?? '';
          final fileBytes = await _selectedImage!.readAsBytes();
          photoUrl = await ref.read(authServiceProvider).uploadFile(
            token: token,
            fileBytes: fileBytes,
            filename: _selectedImage!.name,
          );
        }
      }

      if (!_isEditing) {
        await convex.mutation('api:createService', {
          'name': _nameController.text.trim(),
          'description': _descController.text.trim().isEmpty
              ? null
              : _descController.text.trim(),
          'priceCents': priceCents,
          'durationMinutes': duration,
          'active': true,
          'categoryId': _selectedCategoryId,
          'assignedBarbers':
              _selectedBarbersIds.isEmpty ? null : _selectedBarbersIds,
          'photoUrl': photoUrl,
        });
      } else {
        await convex.mutation('api:updateService', {
          'id': widget.serviceToEdit!.id,
          'name': _nameController.text.trim(),
          'description': _descController.text.trim().isEmpty
              ? null
              : _descController.text.trim(),
          'priceCents': priceCents,
          'durationMinutes': duration,
          'categoryId': _selectedCategoryId,
          'assignedBarbers':
              _selectedBarbersIds.isEmpty ? null : _selectedBarbersIds,
          'photoUrl': photoUrl,
        });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEditing
                ? 'Serviço atualizado com sucesso!'
                : 'Serviço criado com sucesso!'),
            backgroundColor: const Color(0xFF00C896),
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.invalidate(servicesProvider);
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final membersAsync = ref.watch(membersProvider);
    final loc = ref.watch(businessLocalizationProvider);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white70),
            onPressed: () => context.pop(),
          ),
          title: FlowAppBarTitle(
            title: _isEditing ? 'Editar Serviço' : 'Novo Serviço',
            icon: Icons.content_cut,
            gradientColors: const [Colors.purpleAccent, Colors.deepPurple],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Foto do serviço ──────────────────────────────
                      Center(
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                colors: [
                                  const Color(0xFF00F0FF).withValues(alpha: 0.15),
                                  const Color(0xFF7B2FFF).withValues(alpha: 0.15),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: const Color(0xFF00F0FF)
                                    .withValues(alpha: 0.25),
                                width: 1.5,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: _selectedImage != null
                                ? (_selectedImage!.path.startsWith('assets/')
                                    ? Image.asset(_selectedImage!.path,
                                        fit: BoxFit.cover)
                                    : (_selectedImage!.path.startsWith('http')
                                        ? Image.network(normalizeUrl(_selectedImage!.path),
                                            fit: BoxFit.cover)
                                        : (kIsWeb
                                            ? Image.network(_selectedImage!.path,
                                                fit: BoxFit.cover)
                                            : Image.file(File(_selectedImage!.path),
                                                fit: BoxFit.cover))))
                                : (_existingPhotoUrl != null && _existingPhotoUrl!.isNotEmpty)
                                    ? (_existingPhotoUrl!.startsWith('assets/')
                                        ? Image.asset(_existingPhotoUrl!,
                                            fit: BoxFit.cover)
                                        : Image.network(normalizeUrl(_existingPhotoUrl!),
                                            fit: BoxFit.cover))
                                    : Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.add_a_photo_outlined,
                                            color: const Color(0xFF00F0FF)
                                                .withValues(alpha: 0.7),
                                            size: 28,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Foto',
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.3),
                                              fontSize: 11,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // ── Informações Básicas ──────────────────────────
                      _buildSectionHeader(
                          'Informações Básicas', Icons.content_cut),
                      const SizedBox(height: 14),
                      _buildGlassField(
                        controller: _nameController,
                        hint: 'Nome do serviço',
                        icon: Icons.content_cut,
                        autofocus: true,
                      ),
                      const SizedBox(height: 12),
                      _buildGlassField(
                        controller: _descController,
                        hint: 'Descrição (opcional)',
                        icon: Icons.notes_outlined,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),

                      // Categoria
                      _buildGlassDropdown(categoriesAsync),
                      const SizedBox(height: 28),

                      // ── Valores e Tempo ──────────────────────────────
                      _buildSectionHeader(
                          'Valores e Tempo', Icons.attach_money_rounded),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: _buildGlassField(
                              controller: _priceController,
                              hint: '0,00',
                              icon: Icons.attach_money,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              prefixText: 'R\$ ',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: _buildGlassField(
                              controller: _durationController,
                              hint: '30',
                              icon: Icons.timer_outlined,
                              keyboardType: TextInputType.number,
                              suffixText: ' min',
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // ── Barbeiros ────────────────────────────────────
                      _buildSectionHeader(
                          '${loc.barbersText} Disponíveis', Icons.people_outline),
                      const SizedBox(height: 6),
                      Text(
                        'Selecione quem realiza este serviço (opcional)',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.35),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 14),
                      membersAsync.when(
                        data: (members) {
                          final barbers = members
                              .where((m) =>
                                  m.role == 'barbeiro' ||
                                  m.role == 'employee' ||
                                  m.role == 'admin')
                              .toList();
                          if (barbers.isEmpty) {
                            return Text(
                              'Nenhum ${loc.barberText.toLowerCase()} cadastrado.',
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.4),
                                  fontSize: 13),
                            );
                          }
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: barbers.map((barber) {
                              final isSelected =
                                  _selectedBarbersIds.contains(barber.id);
                              return GestureDetector(
                                onTap: () => setState(() {
                                  if (isSelected) {
                                    _selectedBarbersIds.remove(barber.id);
                                  } else {
                                    _selectedBarbersIds.add(barber.id);
                                  }
                                }),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF00F0FF)
                                            .withValues(alpha: 0.12)
                                        : Colors.white.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFF00F0FF)
                                              .withValues(alpha: 0.5)
                                          : Colors.white.withValues(alpha: 0.08),
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isSelected) ...[
                                        const Icon(Icons.check,
                                            size: 12,
                                            color: Color(0xFF00F0FF)),
                                        const SizedBox(width: 4),
                                      ],
                                      Text(
                                        barber.name,
                                        style: TextStyle(
                                          color: isSelected
                                              ? const Color(0xFF00F0FF)
                                              : Colors.white
                                                  .withValues(alpha: 0.6),
                                          fontSize: 13,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          );
                        },
                        loading: () => const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                              color: Color(0xFF00F0FF), strokeWidth: 2),
                        ),
                        error: (_, __) => Text(
                          'Erro ao carregar ${loc.barbersText.toLowerCase()}.',
                          style: TextStyle(
                              color: Colors.red.withValues(alpha: 0.7)),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              // ── Botão Salvar ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: AnimatedOpacity(
                  opacity: _canConfirm ? 1.0 : 0.45,
                  duration: const Duration(milliseconds: 200),
                  child: GestureDetector(
                    onTap: _canConfirm ? _createService : null,
                    child: Container(
                      height: 56,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: _canConfirm
                            ? const LinearGradient(
                                colors: [
                                  Color(0xFF00F0FF),
                                  Color(0xFF7B2FFF)
                                ],
                              )
                            : null,
                        color: _canConfirm ? null : Colors.white12,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: _canConfirm
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF00F0FF)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 20,
                                  offset: const Offset(0, 6),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: _isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.black,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Text(
                                _isEditing
                                    ? 'Salvar Alterações'
                                    : 'Criar Serviço',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  letterSpacing: 0.5,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF00F0FF), size: 15),
        const SizedBox(width: 8),
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            color: Color(0xFF00F0FF),
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF00F0FF).withValues(alpha: 0.3),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlassField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool autofocus = false,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? prefixText,
    String? suffixText,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: TextField(
          controller: controller,
          autofocus: autofocus,
          maxLines: maxLines,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          cursorColor: FlowTheme.accentCyan,
          textCapitalization: keyboardType == TextInputType.text
              ? TextCapitalization.sentences
              : TextCapitalization.none,
          decoration: InputDecoration(
            prefixIcon:
                Icon(icon, color: Colors.white.withValues(alpha: 0.4), size: 20),
            prefixText: prefixText,
            prefixStyle: const TextStyle(
                color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500),
            suffixText: suffixText,
            suffixStyle: TextStyle(
                color: Colors.white.withValues(alpha: 0.4), fontSize: 15),
            hintText: hint,
            hintStyle: TextStyle(
                color: Colors.white.withValues(alpha: 0.25), fontSize: 14),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08), width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08), width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                  color: Color(0xFF00F0FF), width: 1.5),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassDropdown(AsyncValue categoriesAsync) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: Colors.white.withValues(alpha: 0.08), width: 1),
          ),
          child: Row(
            children: [
              Icon(Icons.category_outlined,
                  color: Colors.white.withValues(alpha: 0.4), size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: categoriesAsync.when(
                  data: (categories) {
                    final items = (categories as List).map((c) {
                      final cat = c as dynamic;
                      return DropdownMenuItem<String>(
                        value: cat.id as String,
                        child: Text(cat.name as String,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14)),
                      );
                    }).toList();
                    items.add(const DropdownMenuItem<String>(
                      value: 'NEW_CATEGORY',
                      child: Text(
                        '+ Nova Categoria',
                        style: TextStyle(
                          color: Color(0xFF00F0FF),
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ));
                    return DropdownButton<String>(
                      isExpanded: true,
                      dropdownColor: const Color(0xFF13131A),
                      underline: const SizedBox(),
                      icon: Icon(Icons.keyboard_arrow_down_rounded,
                          color: Colors.white.withValues(alpha: 0.4)),
                      hint: Text('Categoria (opcional)',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.25),
                              fontSize: 14)),
                      value: _selectedCategoryId,
                      items: items,
                      onChanged: (val) {
                        if (val == 'NEW_CATEGORY') {
                          _createCategory();
                        } else {
                          setState(() => _selectedCategoryId = val);
                        }
                      },
                    );
                  },
                  loading: () => Text('Carregando...',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 14)),
                  error: (_, __) => Text('Erro ao carregar',
                      style: TextStyle(
                          color: Colors.red.withValues(alpha: 0.7),
                          fontSize: 14)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LibrarySelectionDialog extends ConsumerStatefulWidget {
  final Function(String) onSelect;
  const _LibrarySelectionDialog({required this.onSelect});

  @override
  ConsumerState<_LibrarySelectionDialog> createState() => _LibrarySelectionDialogState();
}

class _LibrarySelectionDialogState extends ConsumerState<_LibrarySelectionDialog> {
  List<dynamic> _images = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    try {
      final convex = ref.read(convexClientProvider);
      final response = await convex.query('api:getLibraryImages', {});
      if (response != null) {
        setState(() {
          _images = response as List<dynamic>;
        });
      }
    } catch (e) {
      print('Erro ao carregar imagens da biblioteca no popup: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(businessLocalizationProvider);
    final localAssets = loc.isTattoo
        ? const [
            'assets/cortes/tattoo_flash_1.jpg',
            'assets/cortes/tattoo_flash_2.jpg',
            'assets/cortes/tattoo_flash_3.jpg',
          ]
        : const [
            'assets/cortes/Gemini_Generated_Image_1liird1liird1lii.jpeg',
            'assets/cortes/Gemini_Generated_Image_9gi3de9gi3de9gi3.jpeg',
            'assets/cortes/Gemini_Generated_Image_hfhghihfhghihfhg.jpeg',
          ];

    final totalItems = localAssets.length + _images.length;

    return AlertDialog(
      backgroundColor: const Color(0xFF13131A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: FlowAppBarTitle(
        title: loc.libraryOfHaircuts,
        icon: Icons.photo_library_outlined,
        gradientColors: const [Colors.purpleAccent, Colors.deepPurple],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 350,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Colors.purpleAccent))
            : GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.0,
                ),
                itemCount: totalItems,
                itemBuilder: (context, index) {
                  final isLocal = index < localAssets.length;
                  final String imgPath = isLocal
                      ? localAssets[index]
                      : _images[index - localAssets.length]['url'] as String;

                  return GestureDetector(
                    onTap: () {
                      widget.onSelect(imgPath);
                      Navigator.pop(context);
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        color: Colors.white.withValues(alpha: 0.05),
                        child: isLocal
                            ? Image.asset(imgPath, fit: BoxFit.cover)
                            : Image.network(
                                normalizeUrl(imgPath),
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(Icons.broken_image, color: Colors.white24),
                              ),
                      ),
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
        ),
      ],
    );
  }
}

