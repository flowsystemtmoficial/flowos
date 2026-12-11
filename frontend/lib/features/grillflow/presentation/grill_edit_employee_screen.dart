import 'dart:ui';
import 'package:flutter/material.dart';
import 'grill_theme.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers/grill_employee_provider.dart';
import '../data/models/funcionario_model.dart';
import '../../../core/auth/auth_service.dart';

import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';


class GrillEditEmployeeScreen extends ConsumerStatefulWidget {
  final Funcionario funcionario;
  
  const GrillEditEmployeeScreen({
    super.key,
    required this.funcionario,
  });

  @override
  ConsumerState<GrillEditEmployeeScreen> createState() => _GrillEditEmployeeScreenState();
}

class _GrillEditEmployeeScreenState extends ConsumerState<GrillEditEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nomeController;
  
  late String _selectedRole;
  final List<String> _roles = ['Garçom', 'Churrasqueiro', 'Caixa', 'Gerente'];
  
  String? _imageUrl;
  bool _isUploading = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nomeController = TextEditingController(text: widget.funcionario.nome);
    _selectedRole = _roles.contains(widget.funcionario.cargo) ? widget.funcionario.cargo : 'Garçom';
    _imageUrl = widget.funcionario.avatarUrl;
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'Gerente':
        return Colors.purpleAccent;
      case 'Caixa':
        return Colors.blueAccent;
      case 'Churrasqueiro':
        return grillPrimary(context);
      case 'Garçom':
      default:
        return Colors.grey;
    }
  }

  Future<void> _saveEmployee() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      
      final nome = _nomeController.text.trim();
      
      try {
        final funcionarioAtualizado = Funcionario(
          id: widget.funcionario.id,
          nome: nome,
          cargo: _selectedRole,
          ativo: widget.funcionario.ativo,
          avatarUrl: _imageUrl ?? widget.funcionario.avatarUrl,
          corCargo: _getRoleColor(_selectedRole),
        );
        
        await ref.read(grillEmployeeProvider.notifier).editarFuncionario(funcionarioAtualizado);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Funcionário atualizado com sucesso!'), backgroundColor: Colors.green),
          );
          context.pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  void dispose() {
    _nomeController.dispose();
    super.dispose();
  }

  Widget _buildPhotoUpload() {
    return GestureDetector(
      onTap: _isUploading ? null : () async {
        final picker = ImagePicker();
        final XFile? image = await picker.pickImage(source: ImageSource.gallery);
        
        if (image != null) {
          setState(() {
            _isUploading = true;
          });
          
          try {
            final bytes = await image.readAsBytes();
            final prefs = await SharedPreferences.getInstance();
            final token = prefs.getString('auth_jwt_token') ?? '';

            final authService = ref.read(authServiceProvider);
            final uploadedUrl = await authService.uploadFile(
              token: token,
              fileBytes: bytes,
              filename: image.name,
            );

            setState(() {
              _imageUrl = uploadedUrl;
            });
          } catch (e) {
            debugPrint("Error uploading image: $e");
          } finally {
            if (mounted) {
              setState(() {
                _isUploading = false;
              });
            }
          }
        }
      },
      child: Center(
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(70),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: const Color(0xFF09090B).withValues(alpha: 0.8),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF1F2937), width: 1.0),
                  ),
                  child: _isUploading 
                      ? Center(child: CircularProgressIndicator(color: grillPrimary(context)))
                      : _imageUrl != null && _imageUrl!.isNotEmpty
                          ? Image.network(normalizeUrl(_imageUrl), fit: BoxFit.cover)
                          : const Icon(Icons.person_outline, size: 40, color: Colors.white38),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: grillPrimary(context),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.edit, size: 16, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: FlowAppBarTitle(title: 'Editar Funcionário', icon: Icons.edit, gradientColors: [Colors.orangeAccent, Colors.deepOrange]),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B22).withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPhotoUpload(),
                    const SizedBox(height: 32),
                    _buildTextField('Nome Completo', 'Ex: João Silva', Icons.person_outline, controller: _nomeController),
                    const SizedBox(height: 20),
                    _buildDropdown(),
                    const SizedBox(height: 40),
                    _buildSaveButton(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }

  Widget _buildTextField(String label, String hint, IconData icon, {required TextEditingController controller}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24),
            prefixIcon: Icon(icon, color: Colors.white54),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Por favor, insira o nome.';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Cargo', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _selectedRole,
          dropdownColor: const Color(0xFF1F2833),
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.work_outline, color: Colors.white54),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
          items: _roles.map((role) {
            return DropdownMenuItem(
              value: role,
              child: Text(role),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _selectedRole = value);
            }
          },
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return ElevatedButton(
      onPressed: _isLoading ? null : _saveEmployee,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.purpleAccent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 8,
        shadowColor: Colors.purpleAccent.withValues(alpha: 0.5),
      ),
      child: _isLoading 
        ? const SizedBox(
            height: 20, 
            width: 20, 
            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
          )
        : const Text('Salvar Alterações', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }
}
