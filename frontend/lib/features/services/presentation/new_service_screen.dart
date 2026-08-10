import 'dart:io';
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
import '../data/service_service.dart';
import '../../members/data/member_service.dart';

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
  
  String? _selectedCategoryId;
  final List<String> _selectedBarbersIds = [];
  
  bool _isLoading = false;

  bool get _canConfirm => 
      _nameController.text.trim().isNotEmpty && 
      _priceController.text.trim().isNotEmpty &&
      !_isLoading;

  @override
  void initState() {
    super.initState();
    if (widget.serviceToEdit != null) {
      _nameController.text = widget.serviceToEdit!.name;
      _descController.text = widget.serviceToEdit!.description ?? '';
      _priceController.text = (widget.serviceToEdit!.priceCents / 100).toStringAsFixed(2);
      if (widget.serviceToEdit!.durationMinutes != null) {
        _durationController.text = widget.serviceToEdit!.durationMinutes.toString();
      }
      _selectedCategoryId = widget.serviceToEdit!.categoryId;
      if (widget.serviceToEdit!.assignedBarbers != null) {
        _selectedBarbersIds.addAll(widget.serviceToEdit!.assignedBarbers!);
      }
      // For photoUrl, we would ideally load the existing network image if present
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
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
      if (image != null) {
        setState(() {
          _selectedImage = image;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao selecionar imagem: $e')),
      );
    }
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
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: FlowTheme.surfaceHighlight,
          title: FlowAppBarTitle(title: 'Nova Categoria', icon: Icons.content_cut, gradientColors: [Colors.purpleAccent, Colors.deepPurple]),
          content: TextField(
            controller: catController,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Nome da Categoria...',
              hintStyle: TextStyle(color: FlowTheme.textSecondary.withValues(alpha: 0.5)),
              filled: true,
              fillColor: FlowTheme.background,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (catController.text.trim().isEmpty) return;
                try {
                  final convex = ref.read(convexClientProvider);
                  final id = await convex.mutation('api:createCategory', {
                    'name': catController.text.trim(),
                  });
                  // Refresh categories
                  ref.invalidate(categoriesProvider);
                  Navigator.pop(ctx, id as String?);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: FlowTheme.accentCyan),
              child: const Text('Criar', style: TextStyle(color: FlowTheme.background)),
            ),
          ],
        );
      }
    );
    
    if (newCategoryId != null) {
      setState(() {
        _selectedCategoryId = newCategoryId;
      });
    }
  }

  Future<void> _createService() async {
    if (!_canConfirm) return;
    
    setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      
      final priceCents = _parsePriceToCents(_priceController.text);
      final duration = int.tryParse(_durationController.text.trim());
      
      String? photoUrl;
      if (_selectedImage != null) {
        photoUrl = 'local://path/to/image/${_selectedImage!.name}';
      }

      if (widget.serviceToEdit == null) {
        await convex.mutation('api:createService', {
          'name': _nameController.text.trim(),
          'description': _descController.text.trim().isEmpty ? null : _descController.text.trim(),
          'priceCents': priceCents,
          'durationMinutes': duration,
          'active': true,
          'categoryId': _selectedCategoryId,
          'assignedBarbers': _selectedBarbersIds.isEmpty ? null : _selectedBarbersIds,
          'photoUrl': photoUrl,
        });
      } else {
        await convex.mutation('api:updateService', {
          'id': widget.serviceToEdit!.id,
          'name': _nameController.text.trim(),
          'description': _descController.text.trim().isEmpty ? null : _descController.text.trim(),
          'priceCents': priceCents,
          'durationMinutes': duration,
          'categoryId': _selectedCategoryId,
          'assignedBarbers': _selectedBarbersIds.isEmpty ? null : _selectedBarbersIds,
          'photoUrl': photoUrl ?? widget.serviceToEdit!.photoUrl,
        });
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.serviceToEdit == null ? 'Serviço criado com sucesso!' : 'Serviço atualizado com sucesso!'),
            backgroundColor: Colors.green,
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

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: FlowTheme.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          widget.serviceToEdit == null ? 'Novo Serviço' : 'Editar Serviço',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionTitle('Foto do Serviço'),
                    const SizedBox(height: 12),
                    Center(
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            color: FlowTheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: FlowTheme.accentCyan.withValues(alpha: 0.3), width: 2),
                            image: _selectedImage != null && kIsWeb
                                ? DecorationImage(image: NetworkImage(_selectedImage!.path), fit: BoxFit.cover)
                                : null,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _selectedImage != null && !kIsWeb
                              ? Image.file(File(_selectedImage!.path), fit: BoxFit.cover)
                              : _selectedImage == null 
                                ? const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.add_a_photo, color: FlowTheme.accentCyan, size: 32),
                                      SizedBox(height: 8),
                                      Text('Adicionar', style: TextStyle(color: FlowTheme.textSecondary, fontSize: 12)),
                                    ],
                                  ) : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 36),

                    _buildSectionTitle('Informações Básicas'),
                    const SizedBox(height: 12),
                    _buildTextField(
                      controller: _nameController,
                      hint: 'Nome do serviço...',
                      icon: Icons.content_cut,
                      autofocus: true,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _descController,
                      hint: 'Descrição (opcional)...',
                      icon: Icons.notes,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 16),
                    
                    // Categories
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: FlowTheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.category, color: FlowTheme.textSecondary),
                          const SizedBox(width: 16),
                          Expanded(
                            child: categoriesAsync.when(
                              data: (categories) {
                                final items = categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name, style: const TextStyle(color: FlowTheme.textPrimary)))).toList();
                                items.add(const DropdownMenuItem(value: 'NEW_CATEGORY', child: Text('+ Nova Categoria...', style: TextStyle(color: FlowTheme.accentCyan, fontWeight: FontWeight.bold))));
                                return DropdownButton<String>(
                                  isExpanded: true,
                                  dropdownColor: FlowTheme.surfaceHighlight,
                                  underline: const SizedBox(),
                                  icon: const Icon(Icons.keyboard_arrow_down, color: FlowTheme.textSecondary),
                                  hint: const Text('Selecione uma Categoria', style: TextStyle(color: FlowTheme.textSecondary)),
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
                              loading: () => const Text('Carregando categorias...', style: TextStyle(color: FlowTheme.textSecondary)),
                              error: (_, _) => const Text('Erro ao carregar categorias', style: TextStyle(color: FlowTheme.textSecondary)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 36),

                    _buildSectionTitle('Valores e Tempo'),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: _buildTextField(
                            controller: _priceController,
                            hint: '0,00',
                            icon: Icons.attach_money,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            prefixText: 'R\$ ',
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: _buildTextField(
                            controller: _durationController,
                            hint: '30',
                            icon: Icons.timer_outlined,
                            keyboardType: TextInputType.number,
                            suffixText: ' min',
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 36),
                    _buildSectionTitle('Barbeiros Disponíveis'),
                    const SizedBox(height: 12),
                    const Text('Selecione os barbeiros que realizam este serviço (opcional):', style: TextStyle(color: FlowTheme.textSecondary, fontSize: 13)),
                    const SizedBox(height: 12),
                    membersAsync.when(
                      data: (members) {
                        final barbers = members.where((m) => m.role == 'barbeiro' || m.role == 'employee' || m.role == 'admin').toList();
                        if (barbers.isEmpty) {
                          return const Text('Nenhum barbeiro encontrado.', style: TextStyle(color: FlowTheme.textSecondary));
                        }
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: barbers.map((barber) {
                            final isSelected = _selectedBarbersIds.contains(barber.id);
                            return FilterChip(
                              label: Text(barber.name),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _selectedBarbersIds.add(barber.id);
                                  } else {
                                    _selectedBarbersIds.remove(barber.id);
                                  }
                                });
                              },
                              backgroundColor: FlowTheme.surfaceHighlight,
                              selectedColor: FlowTheme.accentCyan.withValues(alpha: 0.3),
                              checkmarkColor: FlowTheme.accentCyan,
                              labelStyle: TextStyle(color: isSelected ? FlowTheme.accentCyan : FlowTheme.textSecondary),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Colors.transparent)),
                            );
                          }).toList(),
                        );
                      },
                      loading: () => const CircularProgressIndicator(),
                      error: (_, _) => const Text('Erro ao carregar barbeiros.'),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _canConfirm ? _createService : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FlowTheme.accentCyan,
                    disabledBackgroundColor: FlowTheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: _canConfirm ? 4 : 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                        )
                      : Text(
                          'Salvar Serviço',
                          style: TextStyle(
                            color: _canConfirm ? Colors.black : Colors.white38,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    ));
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        color: FlowTheme.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildTextField({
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
    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: const TextStyle(color: FlowTheme.textPrimary, fontSize: 16),
      cursorColor: FlowTheme.accentCyan,
      textCapitalization: keyboardType == TextInputType.text 
          ? TextCapitalization.sentences 
          : TextCapitalization.none,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: FlowTheme.textSecondary),
        prefixText: prefixText,
        prefixStyle: const TextStyle(color: FlowTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
        suffixText: suffixText,
        suffixStyle: const TextStyle(color: FlowTheme.textSecondary, fontSize: 16),
        hintText: hint,
        hintStyle: TextStyle(color: FlowTheme.textSecondary.withValues(alpha: 0.4)),
        filled: true,
        fillColor: FlowTheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: FlowTheme.accentCyan, width: 2),
        ),
      ),
    );
  }
}
