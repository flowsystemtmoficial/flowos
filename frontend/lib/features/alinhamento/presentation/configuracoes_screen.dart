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
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kDias = ['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];

const _kVerde = Color(0xFF1DB954);
const _kAzulTg = Color(0xFF229ED9);
const _kVermelho = Color(0xFFEF4444);

/// Cartão padrão das configurações: ícone tingido, título, subtítulo, status e conteúdo.
class _Cartao extends StatelessWidget {
  final IconData icone;
  final Color cor;
  final String titulo;
  final String? subtitulo;
  final Color? corSubtitulo;
  final Widget? status;
  final Widget? trailing;
  final Widget? child;
  final bool destaque;

  const _Cartao({
    required this.icone,
    required this.cor,
    required this.titulo,
    this.subtitulo,
    this.corSubtitulo,
    this.status,
    this.trailing,
    this.child,
    this.destaque = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: destaque ? cor.withValues(alpha: 0.55) : kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icone, color: cor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(titulo, style: alnText(15, weight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                        ),
                        ?trailing,
                      ],
                    ),
                    if (subtitulo != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitulo!, style: alnText(12.5, color: corSubtitulo ?? kAlnTextSec)),
                    ],
                  ],
                ),
              ),
              if (status != null) ...[const SizedBox(width: 8), status!],
            ],
          ),
          if (child != null) ...[const SizedBox(height: 16), child!],
        ],
      ),
    );
  }
}

/// Pílula de status com ponto colorido.
class _StatusChip extends StatelessWidget {
  final String texto;
  final Color cor;
  const _StatusChip(this.texto, this.cor);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(texto, style: alnText(11.5, weight: FontWeight.w700, color: cor)),
      ],
    ),
  );
}

/// Título de seção em caixa-alta, com ação opcional à direita.
class _SecaoTitulo extends StatelessWidget {
  final String texto;
  final String? descricao;
  final Widget? acao;
  const _SecaoTitulo(this.texto, {this.descricao, this.acao});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                texto.toUpperCase(),
                style: alnText(12, weight: FontWeight.w800, color: kAlnTextSec).copyWith(letterSpacing: 1.3),
              ),
              if (descricao != null) ...[
                const SizedBox(height: 4),
                Text(descricao!, style: alnText(12.5, color: kAlnTextSec)),
              ],
            ],
          ),
        ),
        ?acao,
      ],
    ),
  );
}

/// Dois cartões lado a lado em telas largas; empilhados nas estreitas.
Widget _duasColunas(List<Widget> filhos) => LayoutBuilder(
  builder: (context, c) {
    if (c.maxWidth < 760) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (var i = 0; i < filhos.length; i++) ...[if (i > 0) const SizedBox(height: 14), filhos[i]]],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (var i = 0; i < filhos.length; i++) ...[if (i > 0) const SizedBox(width: 14), Expanded(child: filhos[i])]],
    );
  },
);

Widget _spinner() => const SizedBox(
  width: 14,
  height: 14,
  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
);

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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kAlnPrimary.withValues(alpha: 0.20), kAlnSurface],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: kAlnPrimary, width: 2),
                ),
                child: AlnAvatarUsuario(url: foto, email: email, size: 80),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Material(
                  color: kAlnPrimary,
                  shape: const CircleBorder(side: BorderSide(color: kAlnSurface, width: 3)),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _enviandoFoto ? null : _trocarFoto,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: _enviandoFoto
                          ? _spinner()
                          : const Icon(Icons.photo_camera_rounded, size: 16, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email.isEmpty ? 'Seu perfil' : email,
                  style: alnText(16, weight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'Sua foto aparece nas mensagens do chat com o Tri e no suporte dos corretores.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _enviandoFoto ? null : _trocarFoto,
                      icon: const Icon(Icons.image_rounded, size: 16),
                      label: Text(foto == null ? 'Adicionar foto' : 'Trocar foto'),
                    ),
                    if (foto != null)
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: kAlnTextSec),
                        onPressed: _enviandoFoto ? null : _removerFoto,
                        child: const Text('Remover'),
                      ),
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
        title: Text('Configurações', style: alnText(19, weight: FontWeight.w800)),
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
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(configuracoesProvider)),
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
                    const SizedBox(height: 8),
                    _perfil(d),
                    const _SecaoTitulo('Suporte', descricao: 'Contato exibido aos corretores do ImobGrowth.'),
                    _SuporteImobSecao(fotoUrl: d['fotoUrl'] as String?),
                    const _SecaoTitulo('Integrações', descricao: 'Conecte o Triforce a outros serviços.'),
                    _duasColunas(const [_TelegramSecao(), _SpotifySecao()]),
                    _SecaoTitulo(
                      'Ajustes do sistema',
                      descricao: 'Limites e fórmulas. Toque em ℹ️ para ver o que cada um faz.',
                      acao: TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: kAlnTextSec),
                        onPressed: _restaurar,
                        icon: const Icon(Icons.restart_alt_rounded, size: 18),
                        label: const Text('Restaurar padrões'),
                      ),
                    ),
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
    final temNumero = info?.hasWhatsapp == true;
    return _Cartao(
      icone: Icons.support_agent_rounded,
      cor: kAlnGold,
      titulo: 'Suporte ImobGrowth',
      subtitulo: 'Número que os corretores usam na tela Suporte do app e que aparece no site do FightGrowth. A foto exibida é a do seu perfil.',
      status: info == null ? null : (temNumero ? const _StatusChip('Ativo', _kVerde) : const _StatusChip('Sem número', kAlnGold)),
      child: LayoutBuilder(
        builder: (context, c) {
          final campo = TextField(
            controller: _whats,
            keyboardType: TextInputType.phone,
            style: alnText(14),
            decoration: alnInputDecoration(label: 'WhatsApp do suporte', hint: '(85) 99999-9999').copyWith(
              prefixIcon: const Icon(Icons.phone_rounded, size: 18, color: kAlnTextSec),
            ),
          );
          final botoes = Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: _salvando ? null : _salvar,
              icon: _salvando ? _spinner() : const Icon(Icons.save_rounded, size: 18),
              label: const Text('Salvar número'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.push('/alinhamento/operacao/infra-ia/imobgrowth/suporte'),
              icon: const Icon(Icons.inbox_rounded, size: 18),
              label: const Text('Ver chamados'),
            ),
          ]);
          final avatar = AlnAvatarUsuario(url: foto, email: '', size: 44);
          if (c.maxWidth < 560) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [avatar, const SizedBox(width: 12), Expanded(child: campo)]),
              const SizedBox(height: 12),
              botoes,
            ]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(child: campo),
            const SizedBox(width: 12),
            botoes,
          ]);
        },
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
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: kAlnBorder, width: 0.6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                if (alterado)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: const BoxDecoration(color: kAlnPrimary, shape: BoxShape.circle),
                  ),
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
    return _Cartao(
      icone: Icons.send_rounded,
      cor: _kAzulTg,
      destaque: vinculado,
      titulo: 'Telegram',
      subtitulo: s == null
          ? 'Carregando…'
          : !ativo
          ? 'O bot ainda não está configurado no servidor.'
          : vinculado
          ? 'Conectado${s['bot'] != null ? ' ao @${s['bot']}' : ''}. Mande "Tarefa: ...", "Visão: ..." ou "Mercado 85,90".'
          : 'Crie tarefas, visões e lance gastos direto pelo Telegram.',
      status: s == null
          ? null
          : !ativo
          ? const _StatusChip('Indisponível', kAlnGold)
          : vinculado
          ? const _StatusChip('Conectado', _kVerde)
          : const _StatusChip('Não conectado', kAlnTextSec),
      trailing: const AlnInfo(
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
      child: ativo
          ? Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _kAzulTg),
                  onPressed: () => _conectar(context, ref),
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: Text(vinculado ? 'Conectar outro chat' : 'Conectar Telegram'),
                ),
                if (vinculado)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kVermelho,
                      side: BorderSide(color: _kVermelho.withValues(alpha: 0.5)),
                    ),
                    onPressed: () async {
                      await ref.read(alinhamentoRepositoryProvider).telegramDesconectar();
                      ref.invalidate(telegramStatusProvider);
                    },
                    child: const Text('Desconectar'),
                  ),
              ],
            )
          : null,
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
    const spGreen = _kVerde;
    final mostrarCreds = _editarCreds || (st != null && !st.configured);

    return _Cartao(
      icone: Icons.graphic_eq_rounded,
      cor: spGreen,
      destaque: connected,
      titulo: 'Spotify',
      subtitulo: connected
          ? 'Conectado como ${st?.displayName ?? 'Usuário'}${st?.product != null ? ' · ${st!.product}' : ''}'
          : 'Controle músicas, playlists de foco e podcasts direto no Triforce.',
      corSubtitulo: connected ? spGreen : null,
      status: st == null
          ? null
          : connected
          ? const _StatusChip('Conectado', spGreen)
          : !st.configured
          ? const _StatusChip('Sem credenciais', kAlnGold)
          : const _StatusChip('Não conectado', kAlnTextSec),
      trailing: IconButton(
        tooltip: 'Atualizar status',
        visualDensity: VisualDensity.compact,
        onPressed: () => ref.invalidate(spotifyStatusProvider),
        icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec, size: 18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (st != null)
            Container(
              padding: const EdgeInsets.only(left: 12, right: 4),
              decoration: BoxDecoration(
                color: kAlnSurfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kAlnBorder),
              ),
              child: Row(
                children: [
                  Text('Redirect URI', style: alnText(11, weight: FontWeight.w700, color: kAlnTextSec)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SelectableText(
                      st.redirectUri,
                      maxLines: 1,
                      style: alnText(11.5, color: Colors.white70).copyWith(fontFamily: 'monospace'),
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
          if (mostrarCreds) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final id = TextField(
                  controller: _clientId,
                  style: alnText(13),
                  decoration: alnInputDecoration(label: 'Client ID'),
                );
                final secret = TextField(
                  controller: _clientSecret,
                  obscureText: true,
                  style: alnText(13),
                  decoration: alnInputDecoration(label: 'Client Secret'),
                );
                if (c.maxWidth < 420) {
                  return Column(children: [id, const SizedBox(height: 10), secret]);
                }
                return Row(children: [
                  Expanded(child: id),
                  const SizedBox(width: 10),
                  Expanded(child: secret),
                ]);
              },
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                onPressed: _salvando ? null : _salvarCreds,
                icon: _salvando ? _spinner() : const Icon(Icons.save_rounded, size: 16),
                label: Text(_salvando ? 'Salvando...' : 'Salvar credenciais'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: spGreen, foregroundColor: Colors.black),
                onPressed: _conectar,
                icon: const Icon(Icons.link_rounded, size: 18),
                label: Text(connected ? 'Reconectar Spotify' : 'Conectar Spotify'),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: kAlnTextSec),
                onPressed: () => setState(() => _editarCreds = !_editarCreds),
                icon: const Icon(Icons.key_rounded, size: 16),
                label: Text(mostrarCreds ? 'Ocultar chaves' : 'Client ID/Secret'),
              ),
              if (connected)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kVermelho,
                    side: BorderSide(color: _kVermelho.withValues(alpha: 0.5)),
                  ),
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
