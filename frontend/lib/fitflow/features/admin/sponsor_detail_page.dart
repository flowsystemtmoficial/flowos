import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/org_brand_colors.dart';
import '../../core/utils/file_saver.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/widgets/glass_card.dart';
import 'sponsor_edit_page.dart';
import 'package:go_router/go_router.dart';

class SponsorDetailPage extends ConsumerStatefulWidget {
  final Map<String, dynamic> sponsor;

  const SponsorDetailPage({super.key, required this.sponsor});

  @override
  ConsumerState<SponsorDetailPage> createState() => _SponsorDetailPageState();
}

class _SponsorDetailPageState extends ConsumerState<SponsorDetailPage> {
  late Map<String, dynamic> _sponsor;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _sponsor = Map<String, dynamic>.from(widget.sponsor);
  }

  Future<void> _refreshSponsor() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) return;

      final list = await client.query('sponsors:list', {'token': token}) as List<dynamic>?;
      if (list != null) {
        final updated = list.firstWhere(
          (s) => s['_id'] == _sponsor['_id'],
          orElse: () => null,
        );
        if (updated != null && mounted) {
          setState(() {
            _sponsor = Map<String, dynamic>.from(updated);
            _hasChanges = true;
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao atualizar patrocinador: $e');
    }
  }

  Future<void> _navigateToEdit() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SponsorEditPage(sponsor: _sponsor),
      ),
    );
    if (result == true) {
      _hasChanges = true;
      await _refreshSponsor();
    }
  }

  Future<void> _toggleVisibility(String field, bool value) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('sponsors:update', {
        'token': token,
        'id': _sponsor['_id'],
        field: value,
      });

      if (!mounted) return;
      setState(() {
        _sponsor[field] = value;
        _hasChanges = true;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _deleteSponsor() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF161616),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Excluir Patrocinador',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: const Text(
          'Tem certeza que deseja excluir este patrocinador?',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('sponsors:remove', {
        'token': token,
        'id': _sponsor['_id'],
      });

      messenger.showSnackBar(
        const SnackBar(content: Text('Patrocinador removido com sucesso.')),
      );

      if (!mounted) return;
      context.pop(true);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Erro ao deletar: ${e.toString().replaceAll('Exception: ', '')}')),
      );
    }
  }

  Future<void> _downloadSponsorImage(String imageUrl, String sponsorName) async {
    try {
      final response = await http.get(Uri.parse(imageUrl));
      if (response.statusCode != 200) {
        throw Exception('Falha ao baixar imagem.');
      }

      final sanitized = sponsorName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
      final fileName = 'patrocinador_$sanitized.png';

      final resultPath = await FileSaver.saveFile(
        bytes: response.bodyBytes,
        fileName: fileName,
      );

      if (mounted && resultPath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1E1E1E),
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.greenAccent, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    kIsWeb ? 'Download iniciado no navegador.' : 'Imagem salva em: $resultPath',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao baixar imagem: ${e.toString().replaceAll('Exception: ', '')}'),
          ),
        );
      }
    }
  }

  Future<void> _launchWebsite(String url) async {
    try {
      final formattedUrl = url.startsWith('http://') || url.startsWith('https://') ? url : 'https://$url';
      final uri = Uri.parse(formattedUrl);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw Exception('Não foi possível abrir o link.');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao abrir website: $e')),
        );
      }
    }
  }

  void _popPage() {
    context.pop(_hasChanges);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authNotifierProvider);
    final brand = OrgBrandColors.fromRef(ref);

    final logoUrl = _sponsor['logoUrl'] as String?;
    final tvLogoUrl = _sponsor['tvLogoUrl'] as String?;
    final name = _sponsor['name'] ?? 'Patrocinador';
    final website = _sponsor['website'] as String?;
    final phone = _sponsor['phone'] as String?;
    final email = _sponsor['email'] as String?;
    final planName = _sponsor['planName'] as String?;
    final source = _sponsor['source'] ?? 'manual';
    final isSupporter = source == 'supporter';

    final showOnSite = _sponsor['showOnSite'] as bool? ?? false;
    final showOnTv = _sponsor['showOnTv'] as bool? ?? false;
    final showOnFightCard = _sponsor['showOnFightCard'] as bool? ?? false;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _popPage();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF000000),
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: _popPage,
          ),
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  border: Border(
                    bottom: BorderSide(
                      color: brand.secondary.withValues(alpha: 0.25),
                      width: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ),
          title: const Text(
            'Detalhes do Patrocinador',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
            ),
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.edit_outlined, color: brand.primary),
              tooltip: 'Editar Patrocinador',
              onPressed: _navigateToEdit,
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: AnimatedBackground(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ─── Header Card: Images & Sponsor Name ───────────────────
                      GlassCard(
                        borderRadius: 24,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            // Images Section (Main Logo & TV Logo)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Main Logo Preview
                                Container(
                                  width: 110,
                                  height: 110,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.03),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: brand.primary.withValues(alpha: 0.3),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: logoUrl != null
                                        ? Image.network(
                                            logoUrl,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, _, _) => const Icon(
                                              Icons.business,
                                              color: Colors.white30,
                                              size: 48,
                                            ),
                                            loadingBuilder: (context, child, progress) {
                                              if (progress == null) return child;
                                              return Center(
                                                child: SizedBox(
                                                  width: 20,
                                                  height: 20,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: brand.primary,
                                                  ),
                                                ),
                                              );
                                            },
                                          )
                                        : const Icon(Icons.business, color: Colors.white30, size: 48),
                                  ),
                                ),
                                if (tvLogoUrl != null) ...[
                                  const SizedBox(width: 16),
                                  // TV Logo Preview
                                  Container(
                                    width: 160,
                                    height: 90,
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.03),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: brand.primary.withValues(alpha: 0.3),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(10),
                                          child: Image.network(
                                            tvLogoUrl,
                                            fit: BoxFit.contain,
                                            width: double.infinity,
                                            height: double.infinity,
                                            errorBuilder: (_, _, _) => const Icon(
                                              Icons.tv_off_outlined,
                                              color: Colors.white30,
                                              size: 32,
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: 4,
                                          right: 4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.7),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.tv, color: brand.primary, size: 10),
                                                const SizedBox(width: 3),
                                                const Text(
                                                  'TV',
                                                  style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Sponsor Name
                            Text(
                              name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),

                            // Source Badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: isSupporter ? Colors.blue.withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSupporter ? Colors.blueAccent.withValues(alpha: 0.3) : Colors.orangeAccent.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                isSupporter ? 'Apoiador' : 'Patrocinador Manual',
                                style: TextStyle(
                                  color: isSupporter ? Colors.blueAccent : Colors.orangeAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Action Buttons Row
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: brand.primary,
                                    foregroundColor: brand.onPrimary,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  ),
                                  onPressed: _navigateToEdit,
                                  icon: Icon(Icons.edit_outlined, size: 18, color: brand.onPrimary),
                                  label: Text(
                                    'Editar Patrocinador',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: brand.onPrimary,
                                    ),
                                  ),
                                ),
                                if (logoUrl != null)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    ),
                                    onPressed: () => _downloadSponsorImage(logoUrl, name),
                                    icon: const Icon(Icons.download_outlined, size: 18),
                                    label: const Text('Baixar Logo', style: TextStyle(fontSize: 13)),
                                  ),
                                if (website != null && website.trim().isNotEmpty)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    ),
                                    onPressed: () => _launchWebsite(website),
                                    icon: const Icon(Icons.open_in_new, size: 18),
                                    label: const Text('Acessar Site', style: TextStyle(fontSize: 13)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ─── Contact Information Card ──────────────────────────────
                      _buildSectionHeader('INFORMAÇÕES DE CONTATO', Icons.business_outlined, brand),
                      const SizedBox(height: 8),
                      GlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _buildInfoTile(
                              icon: Icons.language_outlined,
                              label: 'Website',
                              value: (website != null && website.isNotEmpty) ? website : 'Não informado',
                              onTap: (website != null && website.isNotEmpty) ? () => _launchWebsite(website) : null,
                            ),
                            Divider(color: Colors.white.withValues(alpha: 0.06), height: 16),
                            _buildInfoTile(
                              icon: Icons.phone_outlined,
                              label: 'Telefone',
                              value: (phone != null && phone.isNotEmpty) ? phone : 'Não informado',
                            ),
                            Divider(color: Colors.white.withValues(alpha: 0.06), height: 16),
                            _buildInfoTile(
                              icon: Icons.email_outlined,
                              label: 'E-mail',
                              value: (email != null && email.isNotEmpty) ? email : 'Não informado',
                            ),
                            if (planName != null && planName.isNotEmpty) ...[
                              Divider(color: Colors.white.withValues(alpha: 0.06), height: 16),
                              _buildInfoTile(
                                icon: Icons.card_membership_outlined,
                                label: 'Plano Vinculado',
                                value: planName,
                                valueColor: brand.primary,
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ─── Visibility Settings Card ──────────────────────────────
                      _buildSectionHeader('ONDE EXIBIR', Icons.visibility_outlined, brand),
                      const SizedBox(height: 8),
                      GlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _buildVisibilitySwitch(
                              icon: Icons.language,
                              title: 'Exibir no Site',
                              subtitle: 'Portal público da academia',
                              value: showOnSite,
                              onChanged: (v) => _toggleVisibility('showOnSite', v),
                              brand: brand,
                            ),
                            Divider(color: Colors.white.withValues(alpha: 0.06), height: 16),
                            _buildVisibilitySwitch(
                              icon: Icons.tv,
                              title: 'Exibir no Telão (TV)',
                              subtitle: 'Carrossel em tela cheia na TV',
                              value: showOnTv,
                              onChanged: (v) => _toggleVisibility('showOnTv', v),
                              brand: brand,
                            ),
                            Divider(color: Colors.white.withValues(alpha: 0.06), height: 16),
                            _buildVisibilitySwitch(
                              icon: Icons.card_membership,
                              title: 'Exibir no Fight Card',
                              subtitle: 'Cards de lutas e eventos',
                              value: showOnFightCard,
                              onChanged: (v) => _toggleVisibility('showOnFightCard', v),
                              brand: brand,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // ─── Delete Action ─────────────────────────────────────────
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent, width: 1.2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        onPressed: _deleteSponsor,
                        icon: const Icon(Icons.delete_outline, size: 20),
                        label: const Text(
                          'Excluir Patrocinador',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, OrgBrandColors brand) {
    return Row(
      children: [
        Icon(icon, color: brand.primary, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
    VoidCallback? onTap,
  }) {
    final content = Row(
      children: [
        Icon(icon, color: Colors.white38, size: 20),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: valueColor ?? Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (onTap != null) const Icon(Icons.chevron_right, color: Colors.white38, size: 18),
      ],
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: content,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: content,
    );
  }

  Widget _buildVisibilitySwitch({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Function(bool) onChanged,
    required OrgBrandColors brand,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: value ? brand.primary.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.04),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: value ? brand.primary : Colors.white38,
            size: 20,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: brand.primary,
          activeTrackColor: brand.primary.withValues(alpha: 0.3),
          inactiveThumbColor: Colors.white30,
          inactiveTrackColor: Colors.white10,
        ),
      ],
    );
  }
}