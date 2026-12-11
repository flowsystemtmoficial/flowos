import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'instagram_prompt_card.dart';
import 'whatsapp_business_section.dart';

final socialAccountsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final result = await ref
      .read(convexClientProvider)
      .query('alinhamento:listSocialAccounts', {});
  return [
    for (final item in result as List) Map<String, dynamic>.from(item as Map),
  ];
});

class BusinessSocialScreen extends ConsumerWidget {
  final String? platform;
  const BusinessSocialScreen({super.key, this.platform});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    String network, [
    Map<String, dynamic>? account,
  ]) async {
    var name = account?['name'] as String? ?? '';
    var identifier = account?['identifier'] as String? ?? '';
    final form = GlobalKey<FormState>();
    var saving = false;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
            '${account == null ? 'Adicionar' : 'Editar'} conta de ${network == 'instagram' ? 'Instagram' : 'WhatsApp'}',
          ),
          content: SizedBox(
            width: 420,
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: name,
                    onChanged: (value) => name = value,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Nome da conta',
                      hintText: 'Ex.: FGA Comercial',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Informe o nome.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: identifier,
                    onChanged: (value) => identifier = value,
                    keyboardType: network == 'whatsapp'
                        ? TextInputType.phone
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: network == 'instagram'
                          ? 'Usuário do Instagram'
                          : 'Telefone com DDI e DDD',
                      hintText: network == 'instagram'
                          ? '@suaempresa'
                          : '5588999999999',
                    ),
                    validator: (v) => network == 'instagram'
                        ? (RegExp(
                                r'^@?[a-zA-Z0-9._]{1,30}$',
                              ).hasMatch((v ?? '').trim())
                              ? null
                              : 'Informe um @usuário válido.')
                        : (RegExp(r'^[1-9]\d{7,14}$').hasMatch(
                                (v ?? '').replaceAll(RegExp(r'[\s()+-]'), ''),
                              )
                              ? null
                              : 'Informe DDI, DDD e telefone.'),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error!,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!form.currentState!.validate()) return;
                      setState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await ref
                            .read(convexClientProvider)
                            .mutation('alinhamento:saveSocialAccount', {
                              if (account != null) 'id': account['id'],
                              'platform': network,
                              'name': name.trim(),
                              'identifier': identifier.trim(),
                            });
                        ref.invalidate(socialAccountsProvider);
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                      } catch (e) {
                        if (context.mounted) {
                          setState(() {
                            saving = false;
                            error = 'Não foi possível salvar: $e';
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Salvando…' : 'Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> account,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir cadastro?'),
        content: Text('Remover ${account['name']} da lista de redes sociais?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(convexClientProvider).mutation(
        'alinhamento:removeSocialAccount',
        {'id': account['id']},
      );
      ref.invalidate(socialAccountsProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Não foi possível excluir: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(socialAccountsProvider);
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.business),
      appBar: AppBar(
        title: const Text('Redes sociais'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 24, color: Colors.white),
          tooltip: 'Voltar para Gestão',
          onPressed: () => context.go('/alinhamento/business?aba=9'),
        ),
        actions: [
          Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.menu, size: 24, color: Colors.white),
              tooltip: 'Menu de Navegação',
              onPressed: () => Scaffold.of(ctx).openDrawer(),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: accounts.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF25D366)),
        ),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Não foi possível carregar as contas.'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => ref.invalidate(socialAccountsProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
        data: (items) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(socialAccountsProvider);
            await ref.read(socialAccountsProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            children: [
              AlnCentro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Filtros Rápidos (Chips)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in [
                          (null, 'Todas'),
                          ('instagram', 'Instagram'),
                          ('whatsapp', 'WhatsApp'),
                        ])
                          ChoiceChip(
                            label: Text(entry.$2),
                            selected: platform == entry.$1,
                            selectedColor: entry.$1 == 'whatsapp'
                                ? const Color(0xFF25D366).withOpacity(0.3)
                                : entry.$1 == 'instagram'
                                    ? Colors.pinkAccent.withOpacity(0.3)
                                    : null,
                            onSelected: (_) => context.go(
                              '/alinhamento/business?aba=15${entry.$1 == null ? '' : '&rede=${entry.$1}'}',
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ==========================================================
                    // SEÇÃO DO INSTAGRAM
                    // ==========================================================
                    if (platform == null || platform == 'instagram') ...[
                      const InstagramPromptCard(),
                      const SizedBox(height: 16),
                      _buildAccountsSection(
                        context: context,
                        ref: ref,
                        network: 'instagram',
                        items: items,
                      ),
                      const SizedBox(height: 28),
                    ],

                    // ==========================================================
                    // SEÇÃO COMPLETA DO WHATSAPP BUSINESS
                    // (Perfil, Catálogo, Etiquetas, Prompt IA e Contas)
                    // ==========================================================
                    if (platform == null || platform == 'whatsapp') ...[
                      const WhatsappBusinessSection(),
                      const SizedBox(height: 16),
                      _buildAccountsSection(
                        context: context,
                        ref: ref,
                        network: 'whatsapp',
                        items: items,
                      ),
                      const SizedBox(height: 32),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountsSection({
    required BuildContext context,
    required WidgetRef ref,
    required String network,
    required List<Map<String, dynamic>> items,
  }) {
    final networkItems = items.where((a) => a['platform'] == network).toList();
    final isWhatsapp = network == 'whatsapp';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF141720),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isWhatsapp
              ? const Color(0xFF25D366).withOpacity(0.25)
              : Colors.pinkAccent.withOpacity(0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isWhatsapp ? Icons.chat_outlined : Icons.camera_alt_outlined,
                color: isWhatsapp ? const Color(0xFF25D366) : Colors.pinkAccent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isWhatsapp
                      ? 'Números de WhatsApp Conectados'
                      : 'Contas de Instagram Conectadas',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Tooltip(
                message: 'Adicionar conta',
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isWhatsapp
                        ? const Color(0xFF25D366)
                        : Colors.pinkAccent,
                    foregroundColor: isWhatsapp ? Colors.black : Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _edit(context, ref, network),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Adicionar'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (networkItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Nenhuma conta cadastrada. Adicione sua primeira conta de ${isWhatsapp ? 'WhatsApp' : 'Instagram'}.',
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: networkItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (ctx, index) {
                final account = networkItems[index];
                return Card(
                  color: const Color(0xFF0C0E14),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isWhatsapp
                          ? const Color(0xFF25D366).withOpacity(0.15)
                          : Colors.pinkAccent.withOpacity(0.15),
                      child: Icon(
                        isWhatsapp ? Icons.phone : Icons.camera_alt,
                        color: isWhatsapp
                            ? const Color(0xFF25D366)
                            : Colors.pinkAccent,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      account['name'] as String,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${isWhatsapp ? '+' : '@'}${account['identifier']}',
                      style: const TextStyle(color: Colors.white60),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await _edit(context, ref, network, account);
                        } else if (action == 'delete') {
                          await _remove(context, ref, account);
                        } else {
                          final url = Uri.parse(
                            isWhatsapp
                                ? 'https://wa.me/${account['identifier']}'
                                : 'https://www.instagram.com/${account['identifier']}/',
                          );
                          try {
                            if (!await launchUrl(
                              url,
                              mode: LaunchMode.externalApplication,
                            )) {
                              throw Exception('Link indisponível');
                            }
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Não foi possível abrir o perfil.',
                                  ),
                                ),
                              );
                            }
                          }
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'open',
                          child: Text('Abrir perfil'),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Editar'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Excluir'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
