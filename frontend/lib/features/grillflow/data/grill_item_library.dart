class GrillLibraryItem {
  final String id;
  final String nome;
  final String categoria;
  final String assetPath;
  final String descricao;

  const GrillLibraryItem({
    required this.id,
    required this.nome,
    required this.categoria,
    required this.assetPath,
    this.descricao = '',
  });

  /// Prefixo `asset:` persiste no banco para imagens embutidas no app.
  String get imageUrl => 'asset:$assetPath';

  static GrillLibraryItem? findById(String id) {
    try {
      return kGrillItemLibrary.firstWhere((item) => item.id == id);
    } catch (_) {
      return null;
    }
  }
}

const kGrillLibraryCategories = [
  'Todos',
  'Carnes',
  'Acompanhamentos',
  'Bebidas',
  'Sobremesas',
  'Entradas',
];

const kGrillItemLibrary = <GrillLibraryItem>[
  GrillLibraryItem(id: 'picanha', nome: 'Picanha', categoria: 'Carnes', assetPath: 'assets/cardapio/picanha.jpeg', descricao: 'Corte nobre na brasa'),
  GrillLibraryItem(id: 'alcatra', nome: 'Alcatra', categoria: 'Carnes', assetPath: 'assets/cardapio/alcatra.jpeg'),
  GrillLibraryItem(id: 'maminha', nome: 'Maminha', categoria: 'Carnes', assetPath: 'assets/cardapio/maminha.jpeg'),
  GrillLibraryItem(id: 'fraldinha', nome: 'Fraldinha', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/fraldinha.png'),
  GrillLibraryItem(id: 'costela_porco', nome: 'Costela de Porco', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/costela_porco.png'),
  GrillLibraryItem(id: 'linguica_toscana', nome: 'Linguiça Toscana', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/linguica_toscana.png'),
  GrillLibraryItem(id: 'coracao_frango', nome: 'Coração de Frango', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/coracao_frango.png'),
  GrillLibraryItem(id: 'medalhao_file', nome: 'Medalhão de Filé', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/medalhao_file.png'),
  GrillLibraryItem(id: 'cupim', nome: 'Cupim', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/cupim.png'),
  GrillLibraryItem(id: 'contrafile', nome: 'Contrafilé', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/contrafile.png'),
  GrillLibraryItem(id: 'queijo_coalho', nome: 'Queijo Coalho', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/queijo_coalho.png'),
  GrillLibraryItem(id: 'picanha_maturata', nome: 'Picanha Maturata', categoria: 'Carnes', assetPath: 'assets/grillflow/biblioteca/picanha_maturata.png'),
  GrillLibraryItem(id: 'arroz_branco', nome: 'Arroz Branco', categoria: 'Acompanhamentos', assetPath: 'assets/cardapio/Arrozbranco.jpeg'),
  GrillLibraryItem(id: 'farofa_bacon', nome: 'Farofa de Bacon', categoria: 'Acompanhamentos', assetPath: 'assets/cardapio/farofabacon.jpeg'),
  GrillLibraryItem(id: 'vinagrete', nome: 'Vinagrete', categoria: 'Acompanhamentos', assetPath: 'assets/grillflow/biblioteca/vinagrete.png'),
  GrillLibraryItem(id: 'mandioca_frita', nome: 'Mandioca Frita', categoria: 'Acompanhamentos', assetPath: 'assets/grillflow/biblioteca/mandioca_frita.png'),
  GrillLibraryItem(id: 'polenta', nome: 'Polenta', categoria: 'Acompanhamentos', assetPath: 'assets/grillflow/biblioteca/polenta.png'),
  GrillLibraryItem(id: 'batata_frita', nome: 'Batata Frita', categoria: 'Acompanhamentos', assetPath: 'assets/cardapio/batatafrita.jpeg'),
  GrillLibraryItem(id: 'salada_tropical', nome: 'Salada Tropical', categoria: 'Acompanhamentos', assetPath: 'assets/grillflow/biblioteca/salada_tropical.png'),
  GrillLibraryItem(id: 'torrada_alho', nome: 'Torrada com Alho', categoria: 'Acompanhamentos', assetPath: 'assets/grillflow/biblioteca/torrada_alho.png'),
  GrillLibraryItem(id: 'coca_cola_lata', nome: 'Coca-Cola Lata', categoria: 'Bebidas', assetPath: 'assets/cardapio/cocacolalata.jpeg'),
  GrillLibraryItem(id: 'guarana_antarctica', nome: 'Guaraná Antarctica', categoria: 'Bebidas', assetPath: 'assets/grillflow/biblioteca/guarana_antarctica.png'),
  GrillLibraryItem(id: 'agua_mineral', nome: 'Água Mineral', categoria: 'Bebidas', assetPath: 'assets/cardapio/aguamineral.jpeg'),
  GrillLibraryItem(id: 'suco_limao', nome: 'Suco de Limão', categoria: 'Bebidas', assetPath: 'assets/grillflow/biblioteca/suco_limao.png'),
  GrillLibraryItem(id: 'cerveja_original', nome: 'Cerveja Original', categoria: 'Bebidas', assetPath: 'assets/cardapio/cervejaorigianl.jpeg'),
  GrillLibraryItem(id: 'cerveja_heineken', nome: 'Cerveja Heineken', categoria: 'Bebidas', assetPath: 'assets/grillflow/biblioteca/cerveja_heineken.png'),
  GrillLibraryItem(id: 'caipirinha', nome: 'Caipirinha', categoria: 'Bebidas', assetPath: 'assets/grillflow/biblioteca/caipirinha.png'),
  GrillLibraryItem(id: 'agua_coco', nome: 'Água de Coco', categoria: 'Bebidas', assetPath: 'assets/grillflow/biblioteca/agua_coco.png'),
  GrillLibraryItem(id: 'suco_abacaxi', nome: 'Suco de Abacaxi', categoria: 'Bebidas', assetPath: 'assets/grillflow/biblioteca/suco_abacaxi.png'),
  GrillLibraryItem(id: 'cha_gelado', nome: 'Chá Gelado', categoria: 'Bebidas', assetPath: 'assets/grillflow/biblioteca/cha_gelado.png'),
  GrillLibraryItem(id: 'pudim_leite', nome: 'Pudim de Leite', categoria: 'Sobremesas', assetPath: 'assets/grillflow/biblioteca/pudim_leite.png'),
  GrillLibraryItem(id: 'petit_gateau', nome: 'Petit Gateau', categoria: 'Sobremesas', assetPath: 'assets/grillflow/biblioteca/petit_gateau.png'),
  GrillLibraryItem(id: 'romeu_julieta', nome: 'Romeu e Julieta', categoria: 'Sobremesas', assetPath: 'assets/grillflow/biblioteca/romeu_julieta.png'),
  GrillLibraryItem(id: 'sorvete_creme', nome: 'Sorvete de Creme', categoria: 'Sobremesas', assetPath: 'assets/cardapio/sorvetedecreme.jpeg'),
  GrillLibraryItem(id: 'bananada', nome: 'Bananada', categoria: 'Sobremesas', assetPath: 'assets/grillflow/biblioteca/bananada.png'),
  GrillLibraryItem(id: 'pao_alho', nome: 'Pão de Alho', categoria: 'Entradas', assetPath: 'assets/grillflow/biblioteca/pao_alho.png'),
  GrillLibraryItem(id: 'bolinho_mandioca', nome: 'Bolinho de Mandioca', categoria: 'Entradas', assetPath: 'assets/grillflow/biblioteca/bolinho_mandioca.png'),
  GrillLibraryItem(id: 'escondidinho_cupim', nome: 'Escondidinho de Cupim', categoria: 'Entradas', assetPath: 'assets/grillflow/biblioteca/escondidinho_cupim.png'),
  GrillLibraryItem(id: 'caldo_mandioca', nome: 'Caldo de Mandioca', categoria: 'Entradas', assetPath: 'assets/grillflow/biblioteca/caldo_mandioca.png'),
  GrillLibraryItem(id: 'torresmo', nome: 'Torresmo', categoria: 'Entradas', assetPath: 'assets/grillflow/biblioteca/torresmo.png'),
];

String? grillResolveProductImageUrl(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  if (raw.startsWith('asset:')) return raw;
  return raw;
}

bool grillProductImageIsAsset(String? imageUrl) =>
    imageUrl != null && imageUrl.startsWith('asset:');

String? grillProductImageAssetPath(String? imageUrl) {
  if (!grillProductImageIsAsset(imageUrl)) return null;
  return imageUrl!.substring('asset:'.length);
}
