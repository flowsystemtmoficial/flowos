import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'models/navigation_models.dart';

class FlowNavigationShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  final List<NavigationTab> tabs;
  final List<AdminMenuOption>? adminOptions;
  final Color primaryColor;
  final Widget? webLogo;

  const FlowNavigationShell({
    super.key,
    required this.navigationShell,
    required this.tabs,
    this.adminOptions,
    required this.primaryColor,
    this.webLogo,
  });

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _showAddMenu(BuildContext context) {
    if (adminOptions == null || adminOptions!.isEmpty) return;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF09090B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: Color(0xFF1F2937), width: 1.0),
      ),
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "Criar Novo",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...adminOptions!.map((option) {
                    return ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: option.color.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(option.icon, color: option.color),
                      ),
                      title: Text(option.title, style: const TextStyle(color: Colors.white)),
                      onTap: option.onTap,
                    );
                  }).toList(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = navigationShell.currentIndex;
    final isWebLayout = MediaQuery.of(context).size.width >= 800;

    if (isWebLayout) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Row(
          children: [
            _buildWebRail(context, currentIndex),
            Expanded(
              child: navigationShell,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true, // Garante que a lista role por baixo da navbar transparente
      body: navigationShell,
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(canvasColor: Colors.transparent),
        child: SafeArea(
          child: Container(
            height: 72,
            margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withOpacity(0.85),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _buildMobileTabs(context, currentIndex),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMobileTabs(BuildContext context, int currentIndex) {
    final List<Widget> items = [];
    final hasAdmin = adminOptions != null && adminOptions!.isNotEmpty;
    
    // Calcula como dividir as tabs em torno do botão de admin (se houver)
    final half = (tabs.length / 2).ceil();
    
    for (int i = 0; i < tabs.length; i++) {
      if (hasAdmin && i == half) {
        // Inserir o botão de Admin no meio
        items.add(_buildPlusActionItem(context));
      }
      items.add(_buildMobileNavItem(i, currentIndex));
    }
    
    // Caso a lista de tabs seja ímpar e o meio seja no final (pouco provável)
    if (hasAdmin && items.length == tabs.length) {
      items.add(_buildPlusActionItem(context));
    }
    
    return items;
  }

  Widget _buildMobileNavItem(int index, int currentIndex) {
    final tab = tabs[index];
    final isSelected = currentIndex == index;
    
    return GestureDetector(
      onTap: () => _onTap(index),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? primaryColor.withOpacity(0.15) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isSelected ? tab.activeIcon : tab.icon,
              color: isSelected ? primaryColor : const Color(0xFFC5C6C7),
              size: 26,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlusActionItem(BuildContext context) {
    return GestureDetector(
      onTap: () => _showAddMenu(context),
      child: Container(
        height: 48,
        width: 48,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [primaryColor, primaryColor.withOpacity(0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: primaryColor.withOpacity(0.4),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(
          Icons.add,
          color: Colors.white,
          size: 28,
        ),
      ),
    );
  }

  Widget _buildWebRail(BuildContext context, int currentIndex) {
    final hasAdmin = adminOptions != null && adminOptions!.isNotEmpty;
    
    return Container(
      width: 220,
      decoration: const BoxDecoration(
        color: Color(0xFF09090B),
        border: Border(
          right: BorderSide(
            color: Color(0xFF1F2937),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Logo / marca
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              child: webLogo ?? const SizedBox(),
            ),
            
            // Botão "Criar Novo"
            if (hasAdmin)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: InkWell(
                  onTap: () => _showAddMenu(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [primaryColor, primaryColor.withOpacity(0.8)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_circle_outline, color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Novo Cadastro',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              
            const SizedBox(height: 16),
            
            // Itens de Navegação
            Expanded(
              child: ListView.builder(
                itemCount: tabs.length,
                itemBuilder: (context, index) {
                  return _buildWebNavItem(index, currentIndex);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebNavItem(int index, int currentIndex) {
    final tab = tabs[index];
    final isSelected = currentIndex == index;
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: () => _onTap(index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? primaryColor.withOpacity(0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                isSelected ? tab.activeIcon : tab.icon,
                color: isSelected ? primaryColor : const Color(0xFFC5C6C7),
                size: 24,
              ),
              const SizedBox(width: 16),
              Text(
                tab.label,
                style: TextStyle(
                  color: isSelected ? primaryColor : const Color(0xFFC5C6C7),
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
