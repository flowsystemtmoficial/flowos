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
  final Color? railBackgroundColor;
  final List<int>? branchMapping; // Mapeia o índice lógico (tab) para o branch do StatefulNavigationShell

  const FlowNavigationShell({
    super.key,
    required this.navigationShell,
    required this.tabs,
    this.adminOptions,
    required this.primaryColor,
    this.webLogo,
    this.railBackgroundColor,
    this.branchMapping,
  });

  void _onTap(int index) {
    final targetBranch = branchMapping != null ? branchMapping![index] : index;
    navigationShell.goBranch(
      targetBranch,
      initialLocation: targetBranch == navigationShell.currentIndex,
    );
  }

  void _showAddMenu(BuildContext context) {
    if (adminOptions == null || adminOptions!.isEmpty) return;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: railBackgroundColor ?? const Color(0xFF1F2833),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: Color(0xFF1F2937), width: 1.0),
      ),
      isScrollControlled: true,
      builder: (context) {
        return _AdminMenuBottomSheet(
          options: adminOptions!,
          primaryColor: primaryColor,
          backgroundColor: railBackgroundColor,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final shellIndex = navigationShell.currentIndex;
    final currentIndex = branchMapping != null 
        ? (branchMapping!.contains(shellIndex) ? branchMapping!.indexOf(shellIndex) : 0)
        : shellIndex;

    final isWebLayout = MediaQuery.of(context).size.width >= 800;

    if (isWebLayout) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Row(
          children: [
            RepaintBoundary(
              child: _WebRail(
                currentIndex: currentIndex,
                onTap: _onTap,
                webLogo: webLogo,
                adminOptions: adminOptions,
                primaryColor: primaryColor,
                railBackgroundColor: railBackgroundColor,
                tabs: tabs,
                onAddMenuTap: () => _showAddMenu(context),
              ),
            ),
            Expanded(
              child: RepaintBoundary(
                child: navigationShell,
              ),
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
              color: const Color(0xFF1F2833).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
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
              color: isSelected ? primaryColor.withValues(alpha: 0.15) : Colors.transparent,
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
            colors: [primaryColor, primaryColor.withValues(alpha: 0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: primaryColor.withValues(alpha: 0.4),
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


}

class _WebRail extends StatefulWidget {
  final int currentIndex;
  final Function(int) onTap;
  final Widget? webLogo;
  final List<AdminMenuOption>? adminOptions;
  final Color primaryColor;
  final Color? railBackgroundColor;
  final List<NavigationTab> tabs;
  final VoidCallback onAddMenuTap;

  const _WebRail({
    required this.currentIndex,
    required this.onTap,
    this.webLogo,
    this.adminOptions,
    required this.primaryColor,
    this.railBackgroundColor,
    required this.tabs,
    required this.onAddMenuTap,
  });

  @override
  State<_WebRail> createState() => _WebRailState();
}

class _WebRailState extends State<_WebRail> {
  bool _isCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final hasAdmin = widget.adminOptions != null && widget.adminOptions!.isNotEmpty;
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      width: _isCollapsed ? 80 : 220,
      decoration: BoxDecoration(
        color: widget.railBackgroundColor ?? const Color(0xFF1F2833),
        border: Border(
          right: BorderSide(
            color: widget.railBackgroundColor != null ? Colors.transparent : const Color(0xFF1F2937),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Logo / marca
            Padding(
              padding: EdgeInsets.fromLTRB(
                _isCollapsed ? 0 : 20, 
                24, 
                _isCollapsed ? 0 : 20, 
                32
              ),
              child: widget.webLogo != null 
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: widget.webLogo!,
                    )
                  : const SizedBox(),
            ),
            
            // Botão "Criar Novo"
            if (hasAdmin)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: InkWell(
                  onTap: widget.onAddMenuTap,
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: EdgeInsets.symmetric(
                      vertical: _isCollapsed ? 12 : 14, 
                      horizontal: _isCollapsed ? 12 : 16
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [widget.primaryColor, widget.primaryColor.withValues(alpha: 0.8)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: widget.primaryColor.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: _isCollapsed 
                      ? const Icon(Icons.add_circle_outline, color: Colors.white, size: 24)
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_circle_outline, color: Colors.white, size: 20),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Novo',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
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
                itemCount: widget.tabs.length,
                itemBuilder: (context, index) {
                  return _buildWebNavItem(index, widget.currentIndex);
                },
              ),
            ),
            
            // Toggle Button
            InkWell(
              onTap: () {
                setState(() {
                  _isCollapsed = !_isCollapsed;
                });
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Color(0xFF1F2937),
                      width: 1,
                    ),
                  ),
                ),
                child: Icon(
                  _isCollapsed ? Icons.chevron_right : Icons.chevron_left,
                  color: const Color(0xFFC5C6C7),
                  size: 28,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebNavItem(int index, int currentIndex) {
    final tab = widget.tabs[index];
    final isSelected = currentIndex == index;
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: () => widget.onTap(index),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: EdgeInsets.symmetric(
            horizontal: _isCollapsed ? 0 : 16, 
            vertical: 12
          ),
          decoration: BoxDecoration(
            color: isSelected ? widget.primaryColor.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: _isCollapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(
                isSelected ? tab.activeIcon : tab.icon,
                color: isSelected ? widget.primaryColor : const Color(0xFFC5C6C7),
                size: 24,
              ),
              if (!_isCollapsed) ...[
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    tab.label,
                    style: TextStyle(
                      color: isSelected ? widget.primaryColor : const Color(0xFFC5C6C7),
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminMenuBottomSheet extends StatefulWidget {
  final List<AdminMenuOption> options;
  final Color primaryColor;
  final Color? backgroundColor;

  const _AdminMenuBottomSheet({
    required this.options,
    required this.primaryColor,
    this.backgroundColor,
  });

  @override
  State<_AdminMenuBottomSheet> createState() => _AdminMenuBottomSheetState();
}

class _AdminMenuBottomSheetState extends State<_AdminMenuBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<AdminMenuOption> _filteredOptions = [];

  @override
  void initState() {
    super.initState();
    _filteredOptions = widget.options;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterOptions(String query) {
    if (query.isEmpty) {
      setState(() {
        _filteredOptions = widget.options;
      });
    } else {
      setState(() {
        _filteredOptions = widget.options
            .where((option) => option.title.toLowerCase().contains(query.toLowerCase()))
            .toList();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Text(
              "Criar Novo",
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: widget.backgroundColor ?? const Color(0xFF1F2833),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1F2937)),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _filterOptions,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: "Pesquisar...",
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                  prefixIcon: Icon(Icons.search, color: Colors.white.withValues(alpha: 0.5)),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.5,
              ),
              child: _filteredOptions.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Text(
                        "Nenhuma opção encontrada.",
                        style: TextStyle(color: Colors.white54),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: _filteredOptions.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final option = _filteredOptions[index];
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: option.onTap,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                                color: Colors.white.withValues(alpha: 0.02),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: option.color.withValues(alpha: 0.15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(option.icon, color: option.color, size: 22),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Text(
                                      option.title,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right,
                                    color: Colors.white.withValues(alpha: 0.3),
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
