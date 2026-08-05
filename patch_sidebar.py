import re

with open('frontend/lib/core/router/flow_navigation_shell.dart', 'r') as f:
    content = f.read()

# Replace the call to _buildWebRail
call_target = "_buildWebRail(context, currentIndex),"
call_replacement = """_WebRail(
              currentIndex: currentIndex,
              onTap: _onTap,
              webLogo: webLogo,
              adminOptions: adminOptions,
              primaryColor: primaryColor,
              tabs: tabs,
              onAddMenuTap: () => _showAddMenu(context),
            ),"""
content = content.replace(call_target, call_replacement)

# Extract everything before _buildWebRail
before_webrail = content[:content.find("  Widget _buildWebRail")]

# Find the end of FlowNavigationShell (the closing brace before class _AdminMenuBottomSheet)
end_of_class = content.find("class _AdminMenuBottomSheet")
# We need to find the closing brace of FlowNavigationShell just before end_of_class
last_brace = content.rfind("}", 0, end_of_class)
after_class = content[last_brace+1:]

# Construct the new _WebRail class
webrail_class = """
}

class _WebRail extends StatefulWidget {
  final int currentIndex;
  final Function(int) onTap;
  final Widget? webLogo;
  final List<AdminMenuOption>? adminOptions;
  final Color primaryColor;
  final List<NavigationTab> tabs;
  final VoidCallback onAddMenuTap;

  const _WebRail({
    required this.currentIndex,
    required this.onTap,
    this.webLogo,
    this.adminOptions,
    required this.primaryColor,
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
      decoration: const BoxDecoration(
        color: Color(0xFF1F2833),
        border: Border(
          right: BorderSide(
            color: Color(0xFF1F2937),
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
              child: widget.webLogo ?? const SizedBox(),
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
                      vertical: 14, 
                      horizontal: _isCollapsed ? 0 : 16
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [widget.primaryColor, widget.primaryColor.withOpacity(0.8)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: widget.primaryColor.withOpacity(0.3),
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
                            Text(
                              'Novo',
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
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: _isCollapsed ? 0 : 16, 
            vertical: 12
          ),
          decoration: BoxDecoration(
            color: isSelected ? widget.primaryColor.withOpacity(0.15) : Colors.transparent,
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
"""

new_content = before_webrail + webrail_class + after_class

with open('frontend/lib/core/router/flow_navigation_shell.dart', 'w') as f:
    f.write(new_content)

print("Patch applied.")
