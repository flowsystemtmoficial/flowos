/// De onde as telas de Mapas Mentais leem e gravam: o FGA OS (admin, banco global) ou o Triforce (por usuário).
/// O formato dos mapas é o mesmo; muda só o prefixo das queries/mutations e a rota do editor.
class MindMapApi {
  /// Prefixo das chamadas: `<prefixo>:list`, `:get`, `:create`, `:update`, `:remove`.
  final String prefixo;

  /// Rota da lista; o editor fica em `<rota>/<mapId>`.
  final String rota;
  final String titulo;

  /// Mostra "Importar do FGA OS" na lista (só no Triforce).
  final bool importarDoFga;

  const MindMapApi({
    required this.prefixo,
    required this.rota,
    required this.titulo,
    this.importarDoFga = false,
  });

  static const fga = MindMapApi(
    prefixo: 'fga_mind_maps',
    rota: '/admin/mindmaps',
    titulo: 'Mapas Mentais',
  );
  static const triforce = MindMapApi(
    prefixo: 'aln_mind_maps',
    rota: '/alinhamento/mapas-mentais',
    titulo: '🧠 Mapas Mentais',
    importarDoFga: true,
  );

  String path(String nome) => '$prefixo:$nome';
  String editor(String mapId) => '$rota/$mapId';
}
