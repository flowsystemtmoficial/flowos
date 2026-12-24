import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import '../data/alinhamento_repository.dart';
import 'alinhamento_theme.dart';
import 'instagram_hero.dart';

const _generos = {
  '': 'Prefiro não informar',
  'feminino': 'Feminino',
  'masculino': 'Masculino',
  'personalizado': 'Personalizado',
};

const _maxItens = 5;

typedef _Link = ({TextEditingController titulo, TextEditingController url});

/// Campos do "Editar perfil" do Instagram, preenchidos à mão. Salvos só no Triforce.
class InstagramProfileForm extends ConsumerStatefulWidget {
  const InstagramProfileForm({super.key, required this.manual, required this.meta, required this.onSaved});

  final Map<String, dynamic> manual;

  /// Dados vindos da Meta, usados na prévia quando o campo está em branco.
  final Map<String, dynamic> meta;

  /// Recebe o retrato já atualizado pelo servidor.
  final ValueChanged<Map<String, dynamic>> onSaved;

  @override
  ConsumerState<InstagramProfileForm> createState() => _InstagramProfileFormState();
}

class _InstagramProfileFormState extends ConsumerState<InstagramProfileForm> {
  late final _nome = _controller('name');
  late final _usuario = _controller('username');
  late final _pronomes = _controller('pronouns');
  late final _bio = _controller('biography');
  late final _generoPersonalizado = _controller('genderCustom');
  late final _seguidores = _controller('followers');
  late final _seguindo = _controller('follows');
  late final _posts = _controller('posts');
  late final List<_Link> _links = [
    for (final link in widget.manual['links'] as List? ?? const [])
      _novoLink((link as Map)['title'], link['url']),
  ];
  late final List<TextEditingController> _banners = [
    for (final banner in widget.manual['banners'] as List? ?? const []) TextEditingController(text: '$banner'),
  ];
  late String _genero = _generos.containsKey(widget.manual['gender']) ? widget.manual['gender'] as String : '';
  late bool _criadorIa = widget.manual['aiCreator'] == true;
  late String? _fotoId = widget.manual['pictureId'] as String?;
  bool _enviandoFoto = false;
  bool _salvando = false;

  TextEditingController _controller(String chave) =>
      TextEditingController(text: widget.manual[chave]?.toString() ?? '');

  _Link _novoLink([Object? titulo, Object? url]) => (
    titulo: TextEditingController(text: titulo?.toString() ?? ''),
    url: TextEditingController(text: url?.toString() ?? ''),
  );

  @override
  void dispose() {
    for (final c in [
      _nome,
      _usuario,
      _pronomes,
      _bio,
      _generoPersonalizado,
      _seguidores,
      _seguindo,
      _posts,
      ..._banners,
      for (final link in _links) ...[link.titulo, link.url],
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _aviso(String texto) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  /// Descarta só depois do frame, quando o campo já saiu da tela.
  void _descartar(List<TextEditingController> controllers) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in controllers) {
        c.dispose();
      }
    });
  }

  Future<void> _escolherFoto() async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null || !mounted) return;
    setState(() => _enviandoFoto = true);
    try {
      final bytes = await picked.readAsBytes();
      final id = await ref.read(alinhamentoRepositoryProvider).uploadImagem(bytes, picked.name);
      if (!mounted) return;
      setState(() => _fotoId = id);
      await _salvar();
    } catch (e) {
      _aviso('Falha ao enviar a foto: $e');
    } finally {
      if (mounted) setState(() => _enviandoFoto = false);
    }
  }

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    try {
      final res = await ref.read(convexClientProvider).mutation('alinhamento:saveInstagramProfile', {
        'name': _nome.text.trim(),
        'username': _usuario.text.trim(),
        'pronouns': _pronomes.text.trim(),
        'biography': _bio.text.trim(),
        'gender': _genero,
        'genderCustom': _genero == 'personalizado' ? _generoPersonalizado.text.trim() : '',
        'links': [
          for (final link in _links) {'title': link.titulo.text.trim(), 'url': link.url.text.trim()},
        ],
        'banners': [for (final banner in _banners) banner.text.trim()],
        'aiCreator': _criadorIa,
        'followers': _seguidores.text,
        'follows': _seguindo.text,
        'posts': _posts.text,
        'pictureId': _fotoId,
      });
      if (!mounted) return;
      widget.onSaved(Map<String, dynamic>.from(res as Map));
      _aviso('Perfil salvo.');
    } catch (e) {
      _aviso('Não foi possível salvar o perfil: $e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Widget _campo(
    TextEditingController controller,
    String rotulo, {
    String? dica,
    int? limite,
    int linhas = 1,
    bool numero = false,
    String? prefixo,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      minLines: 1,
      maxLines: linhas,
      maxLength: limite,
      keyboardType: numero ? TextInputType.number : null,
      inputFormatters: numero
          ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)]
          : null,
      decoration: InputDecoration(labelText: rotulo, hintText: dica, prefixText: prefixo),
    ),
  );

  Widget _titulo(String texto) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 8),
    child: Text(texto, style: alnText(13, weight: FontWeight.w800)),
  );

  Widget _adicionar(String rotulo, VoidCallback onPressed) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(onPressed: onPressed, icon: const Icon(Icons.add, size: 18), label: Text(rotulo)),
  );

  Widget _foto() {
    final url = _fotoId == null ? null : '${ref.read(convexClientProvider).url}/uploads/$_fotoId';
    const vazio = ColoredBox(color: Colors.white10, child: Icon(Icons.person_outline, color: Colors.white38));
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          ClipOval(
            child: SizedBox(
              width: 72,
              height: 72,
              child: url == null
                  ? vazio
                  : Image.network(
                      url,
                      fit: BoxFit.cover,
                      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                      errorBuilder: (_, _, _) => vazio,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _enviandoFoto || _salvando ? null : _escolherFoto,
                  icon: const Icon(Icons.photo_camera_outlined, size: 16),
                  label: Text(_enviandoFoto ? 'Enviando…' : 'Foto de perfil'),
                ),
                if (_fotoId != null)
                  TextButton(
                    onPressed: _salvando
                        ? null
                        : () {
                            setState(() => _fotoId = null);
                            _salvar();
                          },
                    child: const Text('Remover'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Celular simulando o perfil com o que está sendo digitado.
  Widget _previa() => ListenableBuilder(
    listenable: Listenable.merge([
      _nome,
      _usuario,
      _pronomes,
      _bio,
      _seguidores,
      _seguindo,
      _posts,
      ..._banners,
      for (final link in _links) ...[link.titulo, link.url],
    ]),
    builder: (context, _) {
      String valor(TextEditingController c, String chave) =>
          c.text.trim().isNotEmpty ? c.text.trim() : widget.meta[chave]?.toString() ?? '';
      final usuario = valor(_usuario, 'username');
      final nome = valor(_nome, 'name');
      final pronomes = _pronomes.text.trim();
      final bio = valor(_bio, 'biography');
      final foto = _fotoId == null
          ? widget.meta['picture'] as String?
          : '${ref.read(convexClientProvider).url}/uploads/$_fotoId';
      final links = [
        for (final link in _links)
          if (link.url.text.trim().isNotEmpty)
            link.titulo.text.trim().isEmpty ? link.url.text.trim() : link.titulo.text.trim(),
      ];
      final banners = [
        for (final banner in _banners)
          if (banner.text.trim().isNotEmpty) banner.text.trim(),
      ];

      Widget numero(TextEditingController c, String chave, String rotulo) => Expanded(
        child: Column(
          children: [
            Text(igNumero(int.tryParse(valor(c, chave))), style: alnText(15, weight: FontWeight.w900)),
            Text(rotulo, style: alnText(10.5, color: kAlnTextSec)),
          ],
        ),
      );

      return Container(
        width: 300,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(34),
          border: Border.all(color: kAlnBorder, width: 6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 70,
                height: 5,
                decoration: BoxDecoration(color: kAlnBorder, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              usuario.isEmpty ? 'seu_usuario' : usuario,
              style: alnText(14, weight: FontWeight.w800),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                IgAnel(url: foto, lado: 72),
                const SizedBox(width: 6),
                numero(_posts, 'posts', 'posts'),
                numero(_seguidores, 'followers', 'seguidores'),
                numero(_seguindo, 'follows', 'seguindo'),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              [nome.isEmpty ? 'Seu nome' : nome, if (pronomes.isNotEmpty) pronomes].join('  '),
              style: alnText(12.5, weight: FontWeight.w700),
            ),
            Text(
              bio.isEmpty ? 'Sua bio aparece aqui.' : bio,
              style: alnText(12, color: bio.isEmpty ? kAlnTextSec : Colors.white).copyWith(height: 1.4),
            ),
            for (final link in links)
              Text('🔗 $link', style: alnText(12, color: const Color(0xFF93C5FD)), overflow: TextOverflow.ellipsis),
            if (banners.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(banners.join(' · '), style: alnText(11, color: kAlnTextSec)),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                for (final rotulo in const ['Seguir', 'Mensagem']) ...[
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(8)),
                      child: Text(rotulo, style: alnText(12, weight: FontWeight.w700)),
                    ),
                  ),
                  if (rotulo == 'Seguir') const SizedBox(width: 6),
                ],
              ],
            ),
          ],
        ),
      );
    },
  );

  Widget _blocos() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      IgCartao(
        titulo: 'Identidade',
        icone: Icons.badge_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                'Fica salvo só no Triforce. Com o Instagram conectado, os dados dele têm prioridade.',
                style: alnText(12, color: kAlnTextSec),
              ),
            ),
            _foto(),
            _campo(_nome, 'Nome', limite: 30),
            _campo(_usuario, 'Nome de usuário', limite: 30, prefixo: '@'),
            _campo(_pronomes, 'Pronomes', dica: 'Ex.: ele/dele', limite: 40),
            _campo(_bio, 'Bio', limite: 150, linhas: 6),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                initialValue: _genero,
                decoration: const InputDecoration(labelText: 'Gênero'),
                items: [for (final g in _generos.entries) DropdownMenuItem(value: g.key, child: Text(g.value))],
                onChanged: (valor) => setState(() => _genero = valor ?? ''),
              ),
            ),
            if (_genero == 'personalizado') _campo(_generoPersonalizado, 'Gênero personalizado', limite: 30),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Criador de conteúdo com IA', style: alnText(14)),
              value: _criadorIa,
              onChanged: (valor) => setState(() => _criadorIa = valor),
            ),
          ],
        ),
      ),
      IgCartao(
        titulo: 'Links e banners',
        icone: Icons.link_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titulo('Links'),
            for (final link in _links)
              Row(
                key: ObjectKey(link.url),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: _campo(link.titulo, 'Título')),
                  const SizedBox(width: 8),
                  Expanded(flex: 3, child: _campo(link.url, 'URL', dica: 'https://')),
                  IconButton(
                    tooltip: 'Remover link',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      setState(() => _links.remove(link));
                      _descartar([link.titulo, link.url]);
                    },
                  ),
                ],
              ),
            if (_links.length < _maxItens) _adicionar('Adicionar link', () => setState(() => _links.add(_novoLink()))),
            _titulo('Banners'),
            for (final banner in _banners)
              Row(
                key: ObjectKey(banner),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _campo(banner, 'Banner', dica: 'Ex.: Threads, canal, música')),
                  IconButton(
                    tooltip: 'Remover banner',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      setState(() => _banners.remove(banner));
                      _descartar([banner]);
                    },
                  ),
                ],
              ),
            if (_banners.length < _maxItens)
              _adicionar('Adicionar banner', () => setState(() => _banners.add(TextEditingController()))),
          ],
        ),
      ),
      IgCartao(
        titulo: 'Números do perfil',
        icone: Icons.pin_outlined,
        child: Column(
          children: [
            _campo(_seguidores, 'Seguidores', numero: true),
            _campo(_seguindo, 'Seguindo', numero: true),
            _campo(_posts, 'Publicações', numero: true),
          ],
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: _salvando || _enviandoFoto ? null : _salvar,
          icon: const Icon(Icons.save_outlined, size: 16),
          label: Text(_salvando ? 'Salvando…' : 'Salvar perfil'),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      // A ordem dos filhos fica estável para os campos não perderem o foco ao redimensionar.
      final largo = c.maxWidth >= 820;
      return Flex(
        mainAxisSize: MainAxisSize.min,
        direction: largo ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.start,
        verticalDirection: largo ? VerticalDirection.down : VerticalDirection.up,
        textDirection: TextDirection.ltr,
        children: [
          SizedBox(width: largo ? c.maxWidth - 320 : c.maxWidth, child: _blocos()),
          SizedBox(width: largo ? 20 : 0, height: largo ? 0 : 16),
          SizedBox(
            width: largo ? 300 : c.maxWidth,
            child: Center(child: _previa()),
          ),
        ],
      );
    },
  );
}
