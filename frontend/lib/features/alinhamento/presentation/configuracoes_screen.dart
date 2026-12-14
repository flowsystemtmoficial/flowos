import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import '../data/alinhamento_repository.dart';
import '../data/spotify_repository.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

const _kDias = ['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];

/// ⚙️ Configurações do Triforce: limites, fórmulas e lembretes (in-app + e-mail).
class ConfiguracoesScreen extends ConsumerStatefulWidget {
  const ConfiguracoesScreen({super.key});

  @override
  ConsumerState<ConfiguracoesScreen> createState() => _ConfiguracoesScreenState();
}

class _ConfiguracoesScreenState extends ConsumerState<ConfiguracoesScreen> {
  final Map<String, dynamic> _editado = {};
  bool _salvando = false;

  void _snack(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _salvar() async {
    if (_editado.isEmpty) return;
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarConfiguracoes(Map.of(_editado));
      _editado.clear();
      ref.invalidate(configuracoesProvider);
      ref.invalidate(lembretesProvider);
      _snack('✅ Configurações salvas');
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _restaurar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Restaurar padrões?', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'Todos os limites, fórmulas e lembretes voltam ao valor original.',
          style: alnText(14, color: kAlnTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Restaurar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(alinhamentoRepositoryProvider).restaurarConfiguracoes();
      _editado.clear();
      ref.invalidate(configuracoesProvider);
      ref.invalidate(lembretesProvider);
      _snack('Padrões restaurados');
    } catch (e) {
      _snack(e.toString());
    }
  }

  bool _enviandoFoto = false;

  Future<void> _trocarFoto() async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null || !mounted) return;
    setState(() => _enviandoFoto = true);
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final bytes = await picked.readAsBytes();
      final storageId = await repo.uploadImagem(bytes, picked.name);
      await repo.salvarFotoPerfil(storageId);
      ref.invalidate(configuracoesProvider);
      ref.invalidate(perfilProvider);
      _snack('📸 Foto de perfil atualizada');
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _enviandoFoto = false);
    }
  }

  Future<void> _removerFoto() async {
    try {
      await ref.read(alinhamentoRepositoryProvider).salvarFotoPerfil(null);
      ref.invalidate(configuracoesProvider);
      ref.invalidate(perfilProvider);
    } catch (e) {
      _snack(e.toString());
    }
  }

  Widget _perfil(Map<String, dynamic> d) {
    final foto = d['fotoUrl'] as String?;
    final email = '${d['email'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Row(
        children: [
          AlnAvatarUsuario(url: foto, email: email, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('👤 Perfil', style: alnText(15, weight: FontWeight.w800)),
                Text(
                  email,
                  style: alnText(12.5, color: kAlnTextSec),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text('A foto aparece nas suas mensagens no chat do 🤖 Tri.', style: alnText(11.5, color: kAlnTextSec)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                      onPressed: _enviandoFoto ? null : _trocarFoto,
                      icon: _enviandoFoto
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.photo_camera_rounded, size: 18),
                      label: Text(foto == null ? 'Adicionar foto' : 'Trocar foto'),
                    ),
                    if (foto != null)
                      TextButton(onPressed: _enviandoFoto ? null : _removerFoto, child: const Text('Remover')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _testarEmail() async {
    try {
      await ref.read(alinhamentoRepositoryProvider).testarLembreteEmail();
      _snack('📧 E-mail de teste enviado');
    } catch (e) {
      _snack(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(configuracoesProvider);
    return AlnScaffold(
      navIndex: AlnBottomNav.config,
      mostrarAssistente: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('⚙️ Configurações', style: alnText(19, weight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Restaurar padrões',
            icon: const Icon(Icons.restart_alt_rounded, color: kAlnTextSec),
            onPressed: _restaurar,
          ),
        ],
      ),
      floatingActionButton: _editado.isEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: kAlnPrimary,
              onPressed: _salvando ? null : _salvar,
              icon: _salvando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_rounded, color: Colors.white),
              label: Text('Salvar (${_editado.length})', style: alnText(14, weight: FontWeight.w700)),
            ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(e.toString(), style: alnText(14, color: kAlnTextSec)),
        ),
        data: (d) {
          final valores = Map<String, dynamic>.from(d['valores'] as Map? ?? {});
          final padrao = Map<String, dynamic>.from(d['padrao'] as Map? ?? {});
          final grupos = (d['grupos'] as List? ?? []).map((g) => Map<String, dynamic>.from(g as Map)).toList();
          return ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 120),
            children: [
              AlnCentro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Ajuste os limites e fórmulas do sistema. Toque em ℹ️ para ver o que cada um faz.',
                      style: alnText(13, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 12),
                    _perfil(d),
                    _SuporteImobSecao(fotoUrl: d['fotoUrl'] as String?),
                    const _TelegramSecao(),
                    const SizedBox(height: 12),
                    const _SpotifySecao(),
                    for (final g in grupos)
                      _Grupo(
                        grupo: g,
                        valor: (k) => _editado.containsKey(k) ? _editado[k] : valores[k],
                        padrao: padrao,
                        alterado: _editado.keys.toSet(),
                        onChanged: (k, v) => setState(() {
                          if (v == valores[k]) {
                            _editado.remove(k);
                          } else {
                            _editado[k] = v;
                          }
                        }),
                        extra: g['chave'] == 'lembretes'
                            ? Padding(
                                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      d['emailAtivo'] == true
                                          ? '📧 Os e-mails vão para ${d['email']}.'
                                          : '⚠️ O servidor está sem e-mail configurado; só os lembretes no app funcionam.',
                                      style: alnText(12.5, color: kAlnTextSec),
                                    ),
                                    if (d['emailAtivo'] == true) ...[
                                      const SizedBox(height: 8),
                                      OutlinedButton.icon(
                                        onPressed: _testarEmail,
                                        icon: const Icon(Icons.send_rounded, size: 16),
                                        label: const Text('Enviar e-mail de teste'),
                                      ),
                                    ],
                                  ],
                                ),
                              )
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Contato de suporte exibido aos corretores do ImobGrowth: WhatsApp + a foto de perfil acima.
class _SuporteImobSecao extends ConsumerStatefulWidget {
  final String? fotoUrl;
  const _SuporteImobSecao({required this.fotoUrl});

  @override
  ConsumerState<_SuporteImobSecao> createState() => _SuporteImobSecaoState();
}

class _SuporteImobSecaoState extends ConsumerState<_SuporteImobSecao> {
  final _whats = TextEditingController();
  bool _preenchido = false;
  bool _salvando = false;
  String? _fotoSincronizada; // evita repetir a sincronização automática da foto

  @override
  void dispose() {
    _whats.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool erro = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: erro ? const Color(0xFFB91C1C) : null,
    ));
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      final info = await ref.read(imobGrowthRepositoryProvider).adminSaveSupportSettings(
            whatsapp: _whats.text.trim(),
            photoUrl: widget.fotoUrl,
          );
      _fotoSincronizada = widget.fotoUrl;
      ref.invalidate(imobSupportInfoProvider);
      _whats.text = info.whatsapp ?? '';
      _snack(info.hasWhatsapp ? '✅ WhatsApp do suporte salvo' : 'WhatsApp do suporte removido');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), erro: true);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  /// Quando a foto de perfil muda e já existe número salvo, copia a nova foto para o suporte.
  void _sincronizarFoto(ImobSupportInfo info) {
    final foto = widget.fotoUrl;
    if (!info.hasWhatsapp || info.photoUrl == foto || _fotoSincronizada == foto) return;
    _fotoSincronizada = foto;
    ref
        .read(imobGrowthRepositoryProvider)
        .adminSaveSupportSettings(whatsapp: info.whatsapp, photoUrl: foto, displayName: info.name)
        .then((_) => ref.invalidate(imobSupportInfoProvider))
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(imobSupportInfoProvider).valueOrNull;
    if (info != null) {
      if (!_preenchido) {
        _preenchido = true;
        _whats.text = info.whatsapp ?? '';
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sincronizarFoto(info);
      });
    }
    final foto = widget.fotoUrl;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🛟 Suporte ImobGrowth', style: alnText(15, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Número que os corretores usam para falar com você na tela Suporte do app. '
            'A foto exibida é a do seu perfil, acima.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          Row(children: [
            AlnAvatarUsuario(url: foto, email: '', size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _whats,
                keyboardType: TextInputType.phone,
                style: alnText(14),
                decoration: const InputDecoration(
                  labelText: 'WhatsApp do suporte',
                  hintText: '(85) 99999-9999',
                  isDense: true,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: _salvando ? null : _salvar,
              icon: _salvando
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save_rounded, size: 18),
              label: const Text('Salvar número'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.push('/alinhamento/operacao/infra-ia/imobgrowth/suporte'),
              icon: const Icon(Icons.inbox_rounded, size: 18),
              label: const Text('Ver chamados'),
            ),
          ]),
        ],
      ),
    );
  }
}

class _Grupo extends StatelessWidget {
  final Map<String, dynamic> grupo;
  final dynamic Function(String) valor;
  final Map<String, dynamic> padrao;
  final Set<String> alterado;
  final void Function(String, dynamic) onChanged;
  final Widget? extra;

  const _Grupo({
    required this.grupo,
    required this.valor,
    required this.padrao,
    required this.alterado,
    required this.onChanged,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    final campos = (grupo['campos'] as List? ?? []).map((c) => Map<String, dynamic>.from(c as Map)).toList();
    final mudados = campos.where((c) => valor(c['chave'] as String) != padrao[c['chave']]).length;
    return AlnRecolhivel(
      emoji: grupo['emoji'] as String? ?? '',
      titulo: grupo['titulo'] as String? ?? '',
      resumo: mudados > 0 ? '$mudados ajustado(s)' : 'padrão',
      children: [
        for (final c in campos)
          _Campo(
            campo: c,
            valor: valor(c['chave'] as String),
            padrao: padrao[c['chave']],
            alterado: alterado.contains(c['chave']),
            onChanged: (v) => onChanged(c['chave'] as String, v),
          ),
        ?extra,
      ],
    );
  }
}

class _Campo extends StatelessWidget {
  final Map<String, dynamic> campo;
  final dynamic valor;
  final dynamic padrao;
  final bool alterado;
  final ValueChanged<dynamic> onChanged;

  const _Campo({
    required this.campo,
    required this.valor,
    required this.padrao,
    required this.alterado,
    required this.onChanged,
  });

  Future<void> _editarNumero(BuildContext context) async {
    final ctl = TextEditingController(text: '$valor');
    final min = campo['min'] as num?;
    final max = campo['max'] as num?;
    final r = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(campo['titulo'] as String, style: alnText(16, weight: FontWeight.w800)),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: alnText(16),
          decoration: alnInputDecoration(hint: '${min ?? ''} a ${max ?? ''} · padrão $padrao'),
          onSubmitted: (t) => Navigator.pop(c, int.tryParse(t.trim())),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, int.tryParse(ctl.text.trim())), child: const Text('OK')),
        ],
      ),
    );
    if (r == null) return;
    var v = r;
    if (min != null && v < min) v = min.toInt();
    if (max != null && v > max) v = max.toInt();
    onChanged(v);
  }

  Future<void> _editarHora(BuildContext context) async {
    final p = '$valor'.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.tryParse(p.first) ?? 21, minute: int.tryParse(p.last) ?? 0),
    );
    if (t == null) return;
    onChanged('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) {
    final tipo = campo['tipo'] as String? ?? 'int';
    final Widget controle = switch (tipo) {
      'bool' => Switch(value: valor == true, activeThumbColor: kAlnPrimary, onChanged: onChanged),
      'dia' => DropdownButton<int>(
        value: (valor as num?)?.toInt() ?? 0,
        dropdownColor: kAlnSurface,
        underline: const SizedBox.shrink(),
        style: alnText(14, weight: FontWeight.w700),
        items: [for (var i = 0; i < 7; i++) DropdownMenuItem(value: i, child: Text(_kDias[i]))],
        onChanged: onChanged,
      ),
      'hora' => _Valor(texto: '$valor', onTap: () => _editarHora(context)),
      _ => _Valor(texto: tipo == 'pct' ? '$valor%' : '$valor', onTap: () => _editarNumero(context)),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    campo['titulo'] as String? ?? '',
                    style: alnText(13.5, weight: alterado ? FontWeight.w700 : FontWeight.w500),
                  ),
                ),
                AlnInfo(texto: '${campo['info'] ?? ''}\n\nPadrão: ${_fmt(tipo, padrao)}'),
              ],
            ),
          ),
          controle,
        ],
      ),
    );
  }

  static String _fmt(String tipo, dynamic v) => switch (tipo) {
    'bool' => v == true ? 'ligado' : 'desligado',
    'dia' => _kDias[((v as num?)?.toInt() ?? 0).clamp(0, 6)],
    'pct' => '$v%',
    _ => '$v',
  };
}

class _Valor extends StatelessWidget {
  final String texto;
  final VoidCallback onTap;
  const _Valor({required this.texto, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: kAlnBorder),
      ),
      child: Text(texto, style: alnText(14, weight: FontWeight.w700)),
    ),
  );
}

/// 📲 Telegram: conecta o bot para lançar saídas financeiras por mensagem ("Mercado 85,90").
class _TelegramSecao extends ConsumerWidget {
  const _TelegramSecao();

  Future<void> _conectar(BuildContext context, WidgetRef ref) async {
    Map<String, dynamic> r;
    try {
      r = await ref.read(alinhamentoRepositoryProvider).telegramConectar();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }
    if (!context.mounted) return;
    final link = r['link'] as String?;
    final codigo = '${r['codigo'] ?? ''}';
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('📲 Conectar o Telegram', style: alnText(17, weight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              link != null
                  ? '1. Toque em "Abrir o Telegram" e depois em INICIAR.\n2. Pronto: mande "Visão: Civic G10" (ou foto com legenda) para o Vision Board, ou "Mercado 85,90" para o Planner Financeiro.'
                  : 'No bot do Triforce no Telegram, envie:',
              style: alnText(13.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 12),
            SelectableText(
              '/start $codigo',
              style: alnText(18, weight: FontWeight.w900, color: kAlnGold),
            ),
            const SizedBox(height: 6),
            Text('O código vale 30 minutos.', style: alnText(11.5, color: kAlnTextSec)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: '/start $codigo')),
            child: const Text('Copiar'),
          ),
          if (link != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: const Text('Abrir o Telegram'),
            ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fechar')),
        ],
      ),
    );
    ref.invalidate(telegramStatusProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(telegramStatusProvider).asData?.value;
    final ativo = s?['ativo'] == true;
    final vinculado = s?['vinculado'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: vinculado ? const Color(0xFF229ED9) : kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('📲 Telegram · Tarefas, Visões e Finanças', style: alnText(15, weight: FontWeight.w800)),
              const AlnInfo(
                titulo: 'Bot do Telegram',
                texto:
                    'Crie tarefas vitais, novas visões no Vision Board ou lance gastos/receitas direto pelo Telegram:\n\n'
                    '⚔️ Nova Tarefa Vital:\n'
                    '• Tarefa: Gravar vídeo de vendas #hoje #alta\n'
                    '• /tarefa Revisar proposta comercial amanhã #vital3\n\n'
                    '✨ Nova visão (Vision Board):\n'
                    '• Visão: Civic G10 Touring na garagem\n'
                    '• /visao Casa moderna com escritório #grandesonho\n'
                    '• Envie uma FOTO com legenda para já criar com imagem de capa!\n\n'
                    '💸 Finanças:\n'
                    '• Mercado 85,90\n'
                    '• + Salário 3.500 #mensal\n'
                    '• Aluguel 1.200 #mensal dia 10 #apagar\n\n'
                    'O bot responde com botões para ajustar tipo, prioridade, prazo ou categoria. /resumo mostra o mês.',
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            s == null
                ? 'Carregando…'
                : !ativo
                ? '⚠️ O bot ainda não está configurado no servidor.'
                : vinculado
                ? '✅ Conectado${s['bot'] != null ? ' ao @${s['bot']}' : ''}. Mande "Tarefa: ...", "Visão: ..." ou "Mercado 85,90" no Telegram.'
                : 'Crie tarefas, visões no Vision Board e lance gastos pelo Telegram.',
            style: alnText(12.5, color: kAlnTextSec),
          ),
          if (ativo) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF229ED9)),
                  onPressed: () => _conectar(context, ref),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(vinculado ? 'Conectar outro chat' : 'Conectar Telegram'),
                ),
                if (vinculado)
                  TextButton(
                    onPressed: () async {
                      await ref.read(alinhamentoRepositoryProvider).telegramDesconectar();
                      ref.invalidate(telegramStatusProvider);
                    },
                    child: const Text('Desconectar'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SpotifySecao extends ConsumerStatefulWidget {
  const _SpotifySecao();

  @override
  ConsumerState<_SpotifySecao> createState() => _SpotifySecaoState();
}

class _SpotifySecaoState extends ConsumerState<_SpotifySecao> {
  final _clientId = TextEditingController();
  final _clientSecret = TextEditingController();
  bool _editarCreds = false;
  bool _salvando = false;

  @override
  void dispose() {
    _clientId.dispose();
    _clientSecret.dispose();
    super.dispose();
  }

  Future<void> _salvarCreds() async {
    if (_clientId.text.trim().isEmpty || _clientSecret.text.trim().isEmpty) return;
    setState(() => _salvando = true);
    try {
      await ref.read(spotifyRepositoryProvider).salvarCredenciais(_clientId.text.trim(), _clientSecret.text.trim());
      ref.invalidate(spotifyStatusProvider);
      if (mounted) {
        setState(() => _editarCreds = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Credenciais do Spotify salvas!')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _conectar() async {
    try {
      final url = await ref.read(spotifyRepositoryProvider).authUrl();
      if (url.isNotEmpty) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(spotifyStatusProvider);
    final st = async.asData?.value;
    final connected = st?.connected == true;
    const spGreen = Color(0xFF1DB954);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: spGreen.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.graphic_eq_rounded, color: spGreen, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Spotify (OAuth + Player)', style: alnText(15, weight: FontWeight.w800)),
                    Text(
                      connected
                          ? 'Conectado como ${st?.displayName ?? 'Usuário'}${st?.product != null ? ' · ${st!.product}' : ''}'
                          : 'Controle músicas, playlists de foco e podcasts direto no Triforce.',
                      style: alnText(12, color: connected ? spGreen : kAlnTextSec),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Atualizar status',
                onPressed: () => ref.invalidate(spotifyStatusProvider),
                icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (st != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: kAlnSurfaceAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: kAlnBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      'Redirect URI: ${st.redirectUri}',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copiar Redirect URI',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy_rounded, size: 15, color: kAlnTextSec),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: st.redirectUri));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Redirect URI copiada!')));
                    },
                  ),
                ],
              ),
            ),
          if (_editarCreds || (st != null && !st.configured)) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _clientId,
              style: alnText(13),
              decoration: const InputDecoration(labelText: 'Spotify Client ID', isDense: true),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _clientSecret,
              obscureText: true,
              style: alnText(13),
              decoration: const InputDecoration(labelText: 'Spotify Client Secret', isDense: true),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _salvando ? null : _salvarCreds,
              icon: const Icon(Icons.save_rounded, size: 16),
              label: Text(_salvando ? 'Salvando...' : 'Salvar credenciais'),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: spGreen, foregroundColor: Colors.black),
                onPressed: _conectar,
                icon: const Icon(Icons.link_rounded, size: 18),
                label: Text(connected ? 'Reconectar Spotify' : 'Conectar Spotify'),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _editarCreds = !_editarCreds),
                icon: const Icon(Icons.key_rounded, size: 16),
                label: Text(_editarCreds ? 'Ocultar chaves' : 'Configurar Client ID/Secret'),
              ),
              if (connected)
                TextButton(
                  onPressed: () async {
                    await ref.read(spotifyRepositoryProvider).desconectar();
                    ref.invalidate(spotifyStatusProvider);
                  },
                  child: const Text('Desconectar'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
