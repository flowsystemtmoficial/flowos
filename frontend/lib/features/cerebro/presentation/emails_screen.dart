import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/cerebro_repository.dart';
import 'cerebro_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kProvedoresEmail = [
  'Gmail',
  'Outlook',
  'iCloud',
  'Hostinger / Próprio',
  'Proton',
  'Outro',
];

const _kFinalidadesEmail = [
  'Pessoal',
  'Empresa / SaaS',
  'Financeiro',
  'Lojas / Dev',
  'Newsletter / Estudos',
  'Outro',
];

/// Tela de gestão de contas de e-mail dentro do Segundo Cérebro.
class EmailsScreen extends ConsumerStatefulWidget {
  const EmailsScreen({super.key});

  @override
  ConsumerState<EmailsScreen> createState() => _EmailsScreenState();
}

class _EmailsScreenState extends ConsumerState<EmailsScreen> {
  final _buscaCtrl = TextEditingController();
  String _filtroFinalidade = 'Todos';

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  void _abrirDialog({CerEmailConta? conta}) {
    showDialog<void>(
      context: context,
      builder: (_) => _DialogEmailConta(
        conta: conta,
        onSaved: () => ref.invalidate(emailsCerProvider),
      ),
    );
  }

  Future<void> _copiar(String texto, {String label = 'E-mail'}) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(label == 'Senha' ? 'Senha copiada!' : '$label copiado: $texto'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _excluir(CerEmailConta conta) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCerSurface,
        title: const Text('Excluir e-mail', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Text('Deseja remover "${conta.endereco}" da sua lista?', style: const TextStyle(color: kCerTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(cerebroRepositoryProvider).deleteEmail(conta.id);
    ref.invalidate(emailsCerProvider);
  }

  @override
  Widget build(BuildContext context) {
    final asyncDados = ref.watch(emailsCerProvider);

    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: kCerPrimary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kCerPrimary.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.alternate_email_rounded, color: kCerPrimary, size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'E-mails · Contas Gerenciadas',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kCerPrimary, foregroundColor: Colors.white),
              onPressed: () => _abrirDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo E-mail', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: kCerPrimary,
        onRefresh: () async => ref.invalidate(emailsCerProvider),
        child: asyncDados.when(
          loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(emailsCerProvider)),
          data: (dados) {
            final q = _buscaCtrl.text.trim().toLowerCase();
            final filtrados = dados.emails.where((e) {
              if (_filtroFinalidade != 'Todos' && e.finalidade != _filtroFinalidade) {
                return false;
              }
              if (q.isNotEmpty) {
                final hit = e.endereco.toLowerCase().contains(q) ||
                    (e.nomeRotulo?.toLowerCase().contains(q) ?? false) ||
                    (e.plataformas?.toLowerCase().contains(q) ?? false) ||
                    e.provedor.toLowerCase().contains(q) ||
                    e.finalidade.toLowerCase().contains(q);
                if (!hit) return false;
              }
              return true;
            }).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                _buildKpis(dados),
                const SizedBox(height: 16),
                TextField(
                  controller: _buscaCtrl,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Buscar por endereço, rótulo, provedor ou plataforma...',
                    hintStyle: const TextStyle(color: kCerTextSec),
                    prefixIcon: const Icon(Icons.search_rounded, color: kCerTextSec),
                    filled: true,
                    fillColor: kCerSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: kCerBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: kCerBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('Todos (${dados.emails.length})'),
                      selected: _filtroFinalidade == 'Todos',
                      selectedColor: kCerPrimary.withValues(alpha: 0.25),
                      onSelected: (_) => setState(() => _filtroFinalidade = 'Todos'),
                    ),
                    for (final fin in _kFinalidadesEmail)
                      ChoiceChip(
                        label: Text('$fin (${dados.emails.where((e) => e.finalidade == fin).length})'),
                        selected: _filtroFinalidade == fin,
                        selectedColor: kCerPrimary.withValues(alpha: 0.25),
                        onSelected: (_) => setState(() => _filtroFinalidade = fin),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtrados.isEmpty)
                  _buildEmptyState()
                else
                  Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      for (final conta in filtrados) _buildEmailCard(conta),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildKpis(CerEmailsPayload d) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard('Total de E-mails', '${d.total}', 'Contas cadastradas', kCerPrimary, Icons.mail_outline_rounded),
        _kpiCard('Ativos', '${d.ativos}', 'Em uso frequente', const Color(0xFF10B981), Icons.check_circle_outline_rounded),
        _kpiCard('Principais', '${d.principais}', 'Contas prioritárias', kCerNota, Icons.star_outline_rounded),
      ],
    );
  }

  Widget _kpiCard(String label, String valor, String sub, Color cor, IconData icon) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kCerSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 17),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: const TextStyle(color: kCerTextSec, fontSize: 12), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 8),
          Text(valor, style: TextStyle(color: cor, fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text(sub, style: const TextStyle(color: kCerTextSec, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: kCerSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kCerBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.alternate_email_rounded, size: 40, color: kCerPrimary),
          const SizedBox(height: 12),
          const Text(
            'Nenhum e-mail cadastrado',
            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Centralize suas contas pessoais, corporativas, financeiras e de desenvolvimento.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kCerTextSec, fontSize: 12),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary, foregroundColor: Colors.white),
            onPressed: () => _abrirDialog(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Adicionar Primeiro E-mail'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailCard(CerEmailConta conta) {
    final statusColor = conta.status == 'ativo'
        ? const Color(0xFF10B981)
        : (conta.status == 'secundario' ? const Color(0xFF60A5FA) : Colors.grey);

    return Container(
      width: 360,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kCerSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: conta.principal ? kCerNota.withValues(alpha: 0.5) : kCerBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                conta.principal ? Icons.star_rounded : Icons.alternate_email_rounded,
                color: conta.principal ? kCerNota : kCerPrimary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conta.nomeRotulo != null && conta.nomeRotulo!.isNotEmpty
                          ? conta.nomeRotulo!
                          : conta.finalidade,
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                    SelectableText(
                      conta.endereco,
                      style: const TextStyle(color: kCerPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copiar e-mail',
                icon: const Icon(Icons.copy_rounded, size: 17, color: kCerTextSec),
                onPressed: () => _copiar(conta.endereco),
              ),
              if (conta.senha != null && conta.senha!.isNotEmpty)
                IconButton(
                  tooltip: 'Copiar senha',
                  icon: const Icon(Icons.key_rounded, size: 17, color: Color(0xFFF59E0B)),
                  onPressed: () => _copiar(conta.senha!, label: 'Senha'),
                ),
              IconButton(
                tooltip: 'Editar',
                icon: const Icon(Icons.edit_outlined, size: 17, color: kCerTextSec),
                onPressed: () => _abrirDialog(conta: conta),
              ),
              IconButton(
                tooltip: 'Excluir',
                icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                onPressed: () => _excluir(conta),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _tag(conta.provedor, const Color(0xFF60A5FA)),
              _tag(conta.finalidade, kCerPrimary),
              _tag(
                conta.status == 'ativo'
                    ? 'Ativo'
                    : (conta.status == 'secundario' ? 'Secundário' : 'Arquivado'),
                statusColor,
              ),
              if (conta.plataformas != null && conta.plataformas!.trim().isNotEmpty)
                for (final plat in conta.plataformas!
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty))
                  _tag(plat, const Color(0xFFA855F7)),
            ],
          ),
          if (conta.comunidades.isNotEmpty || conta.cursos.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final x in conta.comunidades)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.groups_rounded, size: 14),
                    label: Text(x.nome, style: const TextStyle(fontSize: 11.5)),
                    onPressed: () => context.push('/cerebro/comunidades/${x.id}'),
                  ),
                for (final x in conta.cursos)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.school_rounded, size: 14),
                    label: Text(x.nome, style: const TextStyle(fontSize: 11.5)),
                    onPressed: () => context.push('/cerebro/cursos/${x.id}'),
                  ),
              ],
            ),
          ],
          if ((conta.emailRecuperacao != null && conta.emailRecuperacao!.isNotEmpty) ||
              (conta.telefoneVinculado != null && conta.telefoneVinculado!.isNotEmpty)) ...[
            const SizedBox(height: 10),
            if (conta.emailRecuperacao != null && conta.emailRecuperacao!.isNotEmpty)
              Text(
                'Recuperação: ${conta.emailRecuperacao}',
                style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                overflow: TextOverflow.ellipsis,
              ),
            if (conta.telefoneVinculado != null && conta.telefoneVinculado!.isNotEmpty)
              Text(
                'Telefone / 2FA: ${conta.telefoneVinculado}',
                style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                overflow: TextOverflow.ellipsis,
              ),
          ],
          if (conta.observacoes != null && conta.observacoes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              conta.observacoes!,
              style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _tag(String text, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Text(text, style: TextStyle(color: cor, fontSize: 10.5, fontWeight: FontWeight.w700)),
    );
  }
}

class _DialogEmailConta extends ConsumerStatefulWidget {
  final CerEmailConta? conta;
  final VoidCallback onSaved;

  const _DialogEmailConta({this.conta, required this.onSaved});

  @override
  ConsumerState<_DialogEmailConta> createState() => _DialogEmailContaState();
}

class _DialogEmailContaState extends ConsumerState<_DialogEmailConta> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _enderecoCtrl;
  late final TextEditingController _rotuloCtrl;
  late final TextEditingController _recEmailCtrl;
  late final TextEditingController _telefoneCtrl;
  late final TextEditingController _senhaCtrl;
  late final TextEditingController _plataformasCtrl;
  late final TextEditingController _obsCtrl;
  late String _provedor;
  late String _finalidade;
  late String _status;
  late bool _principal;
  bool _obscureSenha = true;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final c = widget.conta;
    _enderecoCtrl = TextEditingController(text: c?.endereco ?? '');
    _rotuloCtrl = TextEditingController(text: c?.nomeRotulo ?? '');
    _recEmailCtrl = TextEditingController(text: c?.emailRecuperacao ?? '');
    _telefoneCtrl = TextEditingController(text: c?.telefoneVinculado ?? '');
    _senhaCtrl = TextEditingController(text: c?.senha ?? '');
    _plataformasCtrl = TextEditingController(text: c?.plataformas ?? '');
    _obsCtrl = TextEditingController(text: c?.observacoes ?? '');
    _provedor = _kProvedoresEmail.contains(c?.provedor) ? c!.provedor : _kProvedoresEmail.first;
    _finalidade = _kFinalidadesEmail.contains(c?.finalidade) ? c!.finalidade : _kFinalidadesEmail.first;
    _status = c?.status ?? 'ativo';
    _principal = c?.principal ?? false;
  }

  @override
  void dispose() {
    _enderecoCtrl.dispose();
    _rotuloCtrl.dispose();
    _recEmailCtrl.dispose();
    _telefoneCtrl.dispose();
    _senhaCtrl.dispose();
    _plataformasCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await ref.read(cerebroRepositoryProvider).saveEmail({
        if (widget.conta != null) 'id': widget.conta!.id,
        'endereco': _enderecoCtrl.text.trim(),
        'nomeRotulo': _rotuloCtrl.text.trim(),
        'provedor': _provedor,
        'finalidade': _finalidade,
        'status': _status,
        'emailRecuperacao': _recEmailCtrl.text.trim(),
        'telefoneVinculado': _telefoneCtrl.text.trim(),
        'senha': _senhaCtrl.text,
        'plataformas': _plataformasCtrl.text.trim(),
        'observacoes': _obsCtrl.text.trim(),
        'principal': _principal,
      });
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kCerSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: kCerPrimary, width: 1.2),
      ),
      title: Text(
        widget.conta == null ? 'Novo E-mail' : 'Editar E-mail',
        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _enderecoCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Endereço de E-mail *', hintText: 'exemplo@gmail.com'),
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    if (s.isEmpty || !s.contains('@')) return 'Informe um e-mail válido';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _rotuloCtrl,
                  decoration: const InputDecoration(labelText: 'Rótulo / Descrição curta', hintText: 'Ex: Principal Pessoal, Google Play Console...'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _provedor,
                        decoration: const InputDecoration(labelText: 'Provedor'),
                        items: [
                          for (final p in _kProvedoresEmail)
                            DropdownMenuItem(value: p, child: Text(p)),
                        ],
                        onChanged: (v) => setState(() => _provedor = v ?? 'Gmail'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _finalidade,
                        decoration: const InputDecoration(labelText: 'Finalidade'),
                        items: [
                          for (final f in _kFinalidadesEmail)
                            DropdownMenuItem(value: f, child: Text(f)),
                        ],
                        onChanged: (v) => setState(() => _finalidade = v ?? 'Pessoal'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(value: 'ativo', child: Text('Ativo')),
                    DropdownMenuItem(value: 'secundario', child: Text('Secundário')),
                    DropdownMenuItem(value: 'arquivado', child: Text('Arquivado')),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? 'ativo'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _recEmailCtrl,
                        decoration: const InputDecoration(labelText: 'E-mail de Recuperação'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _telefoneCtrl,
                        decoration: const InputDecoration(labelText: 'Telefone / 2FA'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _senhaCtrl,
                  obscureText: _obscureSenha,
                  decoration: InputDecoration(
                    labelText: 'Senha do E-mail',
                    hintText: 'Salve a senha de acesso',
                    suffixIcon: IconButton(
                      icon: Icon(_obscureSenha ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscureSenha = !_obscureSenha),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _plataformasCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Plataformas',
                    hintText: 'Ex: Cakto, Hotmart, Kiwify, GitHub, Shopee...',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _obsCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Serviços vinculados / Observações'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Marcar como e-mail principal', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: _principal,
                  onChanged: (v) => setState(() => _principal = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kCerPrimary, foregroundColor: Colors.white),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando...' : 'Salvar', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
