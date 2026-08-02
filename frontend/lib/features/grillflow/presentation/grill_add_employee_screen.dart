import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'providers/grill_employee_provider.dart';
import '../data/models/funcionario_model.dart';
import '../../../core/network/convex_client.dart';

import '../../../core/theme/flow_background.dart';

const _kBrasa = Color(0xFFFF4500);

class GrillAddEmployeeScreen extends ConsumerStatefulWidget {
  const GrillAddEmployeeScreen({super.key});

  @override
  ConsumerState<GrillAddEmployeeScreen> createState() => _GrillAddEmployeeScreenState();
}

class _GrillAddEmployeeScreenState extends ConsumerState<GrillAddEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  
  String _selectedRole = 'Garçom';
  final List<String> _roles = ['Garçom', 'Churrasqueiro', 'Caixa', 'Gerente'];
  
  String? _imageUrl;
  bool _isUploading = false;
  bool _isLoading = false;

  Color _getRoleColor(String role) {
    switch (role) {
      case 'Gerente':
        return Colors.purpleAccent;
      case 'Caixa':
        return Colors.blueAccent;
      case 'Churrasqueiro':
        return _kBrasa;
      case 'Garçom':
      default:
        return Colors.grey;
    }
  }

  String _generateUsername(String fullName, [int? suffix]) {
    final parts = fullName.trim().toLowerCase().split(' ');
    String base = parts.first;
    if (parts.length > 1) {
      base += '.${parts.last}';
    }
    // Remove acentos
    base = base.replaceAll(RegExp(r'[áàâã]'), 'a')
               .replaceAll(RegExp(r'[éèê]'), 'e')
               .replaceAll(RegExp(r'[íìî]'), 'i')
               .replaceAll(RegExp(r'[óòôõ]'), 'o')
               .replaceAll(RegExp(r'[úùû]'), 'u')
               .replaceAll(RegExp(r'[ç]'), 'c')
               .replaceAll(RegExp(r'[^a-z0-9.]'), '');
    return suffix == null ? base : '$base$suffix';
  }

  Future<void> _saveEmployee() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      
      final convex = ref.read(convexClientProvider);
      final nome = _nomeController.text.trim();
      
      String roleNormalized = _selectedRole.toLowerCase()
               .replaceAll(RegExp(r'[áàâã]'), 'a')
               .replaceAll(RegExp(r'[éèê]'), 'e')
               .replaceAll(RegExp(r'[íìî]'), 'i')
               .replaceAll(RegExp(r'[óòôõ]'), 'o')
               .replaceAll(RegExp(r'[úùû]'), 'u')
               .replaceAll(RegExp(r'[ç]'), 'c')
               .replaceAll(RegExp(r'[^a-z0-9]'), '');
      
      final password = '${roleNormalized}123';
      
      String username = _generateUsername(nome);
      int suffix = 1;
      bool success = false;
      
      while (!success && mounted) {
        try {
          final result = await convex.action('adminAuth:createEmployeeAccount', {
            'name': nome,
            'username': username,
            'password': password,
            'role': 'Employee', // Por enquanto todos entram como employee ou poderíamos mapear _selectedRole
          });
          
          success = true;
          
          // Adiciona localmente também para a tela de equipe atualizar rápido
          final novoFuncionario = Funcionario(
            id: result['clerkId'] as String,
            nome: nome,
            cargo: _selectedRole,
            ativo: true,
            avatarUrl: _imageUrl ?? 'https://i.pravatar.cc/150?u=${result['clerkId']}',
            corCargo: _getRoleColor(_selectedRole),
          );
          ref.read(grillEmployeeProvider.notifier).adicionarFuncionario(novoFuncionario);
          
          if (!mounted) return;
          
          // Mostra o modal de sucesso com as credenciais
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              backgroundColor: const Color(0xFF161B22),
              title: const Text('Conta Criada!', style: TextStyle(color: Colors.greenAccent)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Forneça estas credenciais ao funcionário:', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 16),
                  Text('Usuário: $username', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  Text('Senha: $password', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  const Text('Será exigido que o funcionário troque a senha no primeiro login.', style: TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    context.pop();
                  },
                  child: const Text('OK', style: TextStyle(color: Colors.purpleAccent)),
                ),
              ],
            ),
          );
        } catch (e) {
          final erro = e.toString();
          if (erro.contains('já está em uso')) {
            username = _generateUsername(nome, suffix++);
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Erro: $erro'), backgroundColor: Colors.red),
              );
            }
            break;
          }
        }
      }
      
      if (mounted) {
        setState(() => _isLoading = false);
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
            final convex = ref.read(convexClientProvider);
            
            final uploadUrl = await convex.mutation('api:generateUploadUrl', <String, dynamic>{});
            
            if (uploadUrl != null && uploadUrl is String) {
              final bytes = await image.readAsBytes();
              final uri = Uri.parse(uploadUrl);
              
              final request = http.Request('POST', uri);
              request.headers['Content-Type'] = 'image/jpeg';
              request.bodyBytes = bytes;
              
              final response = await request.send();
              final responseBody = await response.stream.bytesToString();
              
              if (response.statusCode == 200) {
                final json = jsonDecode(responseBody);
                final storageId = json['storageId'];
                
                final imageUrl = await convex.query('api:getImageUrl', <String, dynamic>{'storageId': storageId});
                
                if (imageUrl != null && imageUrl is String) {
                  setState(() {
                    _imageUrl = imageUrl;
                  });
                }
              }
            }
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
                    color: const Color(0xFF09090B).withOpacity(0.8),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF1F2937), width: 1.0),
                  ),
                  child: _isUploading 
                      ? const Center(child: CircularProgressIndicator(color: _kBrasa))
                      : _imageUrl != null && _imageUrl!.isNotEmpty
                          ? Image.network(_imageUrl!, fit: BoxFit.cover)
                          : const Icon(Icons.person_add_alt_1_outlined, size: 40, color: Colors.white38),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: _kBrasa,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add_a_photo, size: 16, color: Colors.white),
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
        title: FlowAppBarTitle(title: 'Novo Funcionário', icon: Icons.people_outline, gradientColors: [Colors.orangeAccent, Colors.deepOrange]),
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
                  color: const Color(0xFF161B22).withOpacity(0.7),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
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
          value: _selectedRole,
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
        shadowColor: Colors.purpleAccent.withOpacity(0.5),
      ),
      child: _isLoading 
        ? const SizedBox(
            height: 20, 
            width: 20, 
            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
          )
        : const Text('Cadastrar Funcionário', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }
}
