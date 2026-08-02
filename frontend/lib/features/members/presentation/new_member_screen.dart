import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import "../../../core/widgets/flow_app_bar_title.dart";

import '../../../core/theme/flow_theme.dart';
import '../../../core/network/convex_client.dart';

class NewMemberScreen extends ConsumerStatefulWidget {
  final String? initialRole;
  const NewMemberScreen({Key? key, this.initialRole}) : super(key: key);

  @override
  ConsumerState<NewMemberScreen> createState() => _NewMemberScreenState();
}

class _NewMemberScreenState extends ConsumerState<NewMemberScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  
  late String _selectedRole;
  bool _isLoading = false;

  bool get _canConfirm => _nameController.text.trim().isNotEmpty && !_isLoading;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole ?? 'cliente';
    _nameController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _createMember() async {
    if (!_canConfirm) return;
    
    setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      
      await convex.mutation('api:createMember', {
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
        'phone': _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        'role': _selectedRole,
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Membro criado com sucesso!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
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
    return Scaffold(
      backgroundColor: FlowTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: FlowTheme.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: FlowAppBarTitle(
          title: widget.initialRole == 'barbeiro'
              ? 'Novo Barbeiro'
              : widget.initialRole == 'cliente'
                  ? 'Novo Cliente'
                  : 'Novo Membro',
          icon: Icons.people_outline,
          gradientColors: const [Colors.purpleAccent, Colors.deepPurple],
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
                    _buildSectionTitle('Dados Pessoais'),
                    const SizedBox(height: 12),
                    _buildTextField(
                      controller: _nameController,
                      hint: 'Nome completo...',
                      icon: Icons.person_outline,
                      autofocus: true,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _emailController,
                      hint: 'E-mail (opcional)...',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _phoneController,
                      hint: 'Telefone (opcional)...',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 36),

                    if (widget.initialRole == null) ...[
                      _buildSectionTitle('Tipo de Perfil'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildRoleCard(
                              title: 'Cliente',
                              role: 'cliente',
                              icon: Icons.person,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildRoleCard(
                              title: 'Barbeiro',
                              role: 'barbeiro',
                              icon: Icons.content_cut,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildRoleCard(
                              title: 'Admin',
                              role: 'admin',
                              icon: Icons.admin_panel_settings,
                            ),
                          ),
                        ],
                      ),
                    ],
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
                  onPressed: _canConfirm ? _createMember : null,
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
                          widget.initialRole == 'barbeiro'
                              ? 'Salvar Barbeiro'
                              : widget.initialRole == 'cliente'
                                  ? 'Salvar Cliente'
                                  : 'Salvar Membro',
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
    );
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
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: keyboardType,
      style: const TextStyle(color: FlowTheme.textPrimary, fontSize: 16),
      cursorColor: FlowTheme.accentCyan,
      textCapitalization: keyboardType == TextInputType.text 
          ? TextCapitalization.words 
          : TextCapitalization.none,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: FlowTheme.textSecondary),
        hintText: hint,
        hintStyle: TextStyle(color: FlowTheme.textSecondary.withOpacity(0.4)),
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

  Widget _buildRoleCard({required String title, required String role, required IconData icon}) {
    final isSelected = _selectedRole == role;
    return GestureDetector(
      onTap: () => setState(() => _selectedRole = role),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: isSelected ? FlowTheme.accentCyan.withOpacity(0.15) : FlowTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? FlowTheme.accentCyan : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 32,
              color: isSelected ? FlowTheme.accentCyan : FlowTheme.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? FlowTheme.accentCyan : FlowTheme.textSecondary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
