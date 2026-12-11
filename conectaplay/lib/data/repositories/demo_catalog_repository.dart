import 'package:flutter/material.dart';

import '../models/channel_item.dart';
import '../models/media_item.dart';
import '../models/series_models.dart';
import 'catalog_repository.dart';

/// Repositório local de demonstração com catálogo fictício e vídeos públicos
/// autorizados de teste (Google Sample Media / Blender Foundation).
class DemoCatalogRepository implements CatalogRepository {
  static const String _videoBigBuckBunny =
      'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4';
  static const String _videoElephantsDream =
      'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4';
  static const String _videoSintel =
      'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4';
  static const String _videoTearsOfSteel =
      'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4';
  static const String _videoForBiggerBlazes =
      'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4';
  static const String _videoForBiggerEscapes =
      'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4';

  @override
  Future<List<String>> getCategories() async {
    return const [
      'Todos',
      'Ficção Científica',
      'Ação',
      'Animação',
      'Suspense',
      'Tecnologia',
    ];
  }

  @override
  Future<List<MediaItem>> getMovies() async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return const [
      MediaItem(
        id: 'mov-1',
        title: 'Horizonte Orbital',
        description:
            'Uma tripulação de resgate cruza um cinturão de asteroides para reativar uma estação de comunicação perdida no espaço profundo.',
        year: 2026,
        category: 'Ficção Científica',
        kind: MediaKind.movie,
        durationLabel: '1h 54min',
        videoUrl: _videoTearsOfSteel,
        accentColors: [Color(0xFF1D4ED8), Color(0xFF7C3AED)],
        rating: '14',
        isFeatured: true,
        isRecent: true,
        watchProgress: 0.35,
      ),
      MediaItem(
        id: 'mov-2',
        title: 'Guardiões do Vale',
        description:
            'Em uma floresta vibrante e cheia de mistérios, um grupo improvável precisa proteger seu lar de ameaças inesperadas.',
        year: 2025,
        category: 'Animação',
        kind: MediaKind.movie,
        durationLabel: '1h 32min',
        videoUrl: _videoBigBuckBunny,
        accentColors: [Color(0xFF0284C7), Color(0xFF4F46E5)],
        rating: 'L',
        isFeatured: true,
        isRecent: false,
        watchProgress: 0.68,
      ),
      MediaItem(
        id: 'mov-3',
        title: 'A Lenda de Sintel',
        description:
            'Uma jovem guerreira atravessa reinos congelados e desertos antigos em busca de seu companheiro desaparecido.',
        year: 2025,
        category: 'Ação',
        kind: MediaKind.movie,
        durationLabel: '1h 48min',
        videoUrl: _videoSintel,
        accentColors: [Color(0xFF6D28D9), Color(0xFF2563EB)],
        rating: '12',
        isFeatured: true,
        isRecent: true,
      ),
      MediaItem(
        id: 'mov-4',
        title: 'Arquitetura dos Sonhos',
        description:
            'Dois engenheiros exploram uma torre mecânica viva onde cada engrenagem guarda memórias de uma cidade esquecida.',
        year: 2024,
        category: 'Suspense',
        kind: MediaKind.movie,
        durationLabel: '1h 41min',
        videoUrl: _videoElephantsDream,
        accentColors: [Color(0xFF312E81), Color(0xFF0EA5E9)],
        rating: '14',
        isRecent: true,
      ),
      MediaItem(
        id: 'mov-5',
        title: 'Pulso Digital',
        description:
            'Um documentário ficcional sobre os bastidores das redes de fibra óptica e a corrida pela próxima geração de conectividade.',
        year: 2026,
        category: 'Tecnologia',
        kind: MediaKind.movie,
        durationLabel: '1h 18min',
        videoUrl: _videoForBiggerBlazes,
        accentColors: [Color(0xFF0F766E), Color(0xFF3B82F6)],
        rating: 'L',
        isRecent: true,
      ),
      MediaItem(
        id: 'mov-6',
        title: 'Rota de Fuga',
        description:
            'Após um apagão global nos satélites, uma especialista em navegação precisa cruzar três fronteiras antes do amanhecer.',
        year: 2025,
        category: 'Ação',
        kind: MediaKind.movie,
        durationLabel: '2h 02min',
        videoUrl: _videoForBiggerEscapes,
        accentColors: [Color(0xFF4338CA), Color(0xFF9333EA)],
        rating: '16',
        watchProgress: 0.18,
      ),
    ];
  }

  @override
  Future<List<SeriesItem>> getSeries() async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return const [
      SeriesItem(
        id: 'ser-1',
        title: 'Código Aurora',
        description:
            'Pesquisadores descobrem uma frequência oculta capaz de prever falhas climáticas e precisam decidir quem terá acesso à tecnologia.',
        year: 2026,
        category: 'Ficção Científica',
        accentColors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
        rating: '14',
        isFeatured: true,
        isRecent: true,
        seasons: [
          SeasonItem(
            number: 1,
            title: 'Temporada 1',
            episodes: [
              EpisodeItem(
                id: 'ser-1-s1-e1',
                number: 1,
                title: 'O Primeiro Sinal',
                description:
                    'A estação polar capta uma transmissão que não deveria existir.',
                durationLabel: '42min',
                videoUrl: _videoTearsOfSteel,
              ),
              EpisodeItem(
                id: 'ser-1-s1-e2',
                number: 2,
                title: 'Camada Oculta',
                description:
                    'A equipe decodifica o protocolo inicial e encontra coordenadas antigas.',
                durationLabel: '45min',
                videoUrl: _videoElephantsDream,
              ),
              EpisodeItem(
                id: 'ser-1-s1-e3',
                number: 3,
                title: 'Ponto de Ruptura',
                description:
                    'Uma tempestade solar ameaça destruir os servidores centrais.',
                durationLabel: '47min',
                videoUrl: _videoForBiggerBlazes,
              ),
            ],
          ),
          SeasonItem(
            number: 2,
            title: 'Temporada 2',
            episodes: [
              EpisodeItem(
                id: 'ser-1-s2-e1',
                number: 1,
                title: 'Novo Horizonte',
                description:
                    'Seis meses após o incidente, o projeto Aurora ganha novos aliados.',
                durationLabel: '48min',
                videoUrl: _videoSintel,
              ),
              EpisodeItem(
                id: 'ser-1-s2-e2',
                number: 2,
                title: 'Frequência Zero',
                description:
                    'Um sinal paralelo surge em três continentes simultaneamente.',
                durationLabel: '50min',
                videoUrl: _videoForBiggerEscapes,
              ),
            ],
          ),
        ],
      ),
      SeriesItem(
        id: 'ser-2',
        title: 'Crônicas do Norte',
        description:
            'Aventuras de exploração e sobrevivência em territórios selvagens, com foco em trabalho em equipe e coragem.',
        year: 2025,
        category: 'Ação',
        accentColors: [Color(0xFF1E40AF), Color(0xFF06B6D4)],
        rating: '12',
        isFeatured: true,
        seasons: [
          SeasonItem(
            number: 1,
            title: 'Temporada 1',
            episodes: [
              EpisodeItem(
                id: 'ser-2-s1-e1',
                number: 1,
                title: 'A Travessia',
                description: 'O início da jornada pelas montanhas geladas.',
                durationLabel: '39min',
                videoUrl: _videoSintel,
              ),
              EpisodeItem(
                id: 'ser-2-s1-e2',
                number: 2,
                title: 'Refúgio',
                description: 'Uma descoberta inesperada muda o rumo da expedição.',
                durationLabel: '41min',
                videoUrl: _videoBigBuckBunny,
              ),
            ],
          ),
        ],
      ),
      SeriesItem(
        id: 'ser-3',
        title: 'Labirinto Urbano',
        description:
            'Investigações de crimes cibernéticos em uma metrópole hiperconectada.',
        year: 2026,
        category: 'Suspense',
        accentColors: [Color(0xFF5B21B6), Color(0xFF3B82F6)],
        rating: '16',
        isRecent: true,
        seasons: [
          SeasonItem(
            number: 1,
            title: 'Temporada 1',
            episodes: [
              EpisodeItem(
                id: 'ser-3-s1-e1',
                number: 1,
                title: 'Sombra na Rede',
                description:
                    'Um ataque coordenado paralisa o metrô inteligente da cidade.',
                durationLabel: '44min',
                videoUrl: _videoForBiggerEscapes,
              ),
              EpisodeItem(
                id: 'ser-3-s1-e2',
                number: 2,
                title: 'Chave Mestra',
                description:
                    'Os rastros levam a um antigo laboratório de telecomunicações.',
                durationLabel: '46min',
                videoUrl: _videoElephantsDream,
              ),
            ],
          ),
        ],
      ),
    ];
  }

  @override
  Future<List<ChannelItem>> getChannels() async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return const [
      ChannelItem(
        id: 'ch-1',
        number: '101',
        name: 'Conecta News Demo',
        category: 'Notícias',
        description: 'Canal ilustrativo de demonstração com vídeo de teste.',
        currentProgram: 'Boletim de Demonstração • 24h',
        streamUrl: _videoForBiggerBlazes,
        icon: Icons.newspaper_rounded,
        accentColors: [Color(0xFF2563EB), Color(0xFF38BDF8)],
      ),
      ChannelItem(
        id: 'ch-2',
        number: '102',
        name: 'Conecta Tech Lab',
        category: 'Tecnologia',
        description: 'Canal ilustrativo focado em inovação e arquitetura.',
        currentProgram: 'Bastidores do Streaming (Demo)',
        streamUrl: _videoTearsOfSteel,
        icon: Icons.memory_rounded,
        accentColors: [Color(0xFF7C3AED), Color(0xFF2F80FF)],
      ),
      ChannelItem(
        id: 'ch-3',
        number: '103',
        name: 'Conecta Kids Demo',
        category: 'Animação',
        description: 'Canal ilustrativo de animações públicas de teste.',
        currentProgram: 'Sessão Aventura Animada',
        streamUrl: _videoBigBuckBunny,
        icon: Icons.animation_rounded,
        accentColors: [Color(0xFF0EA5E9), Color(0xFF6366F1)],
      ),
      ChannelItem(
        id: 'ch-4',
        number: '104',
        name: 'Conecta Cine Demo',
        category: 'Cinema',
        description: 'Mostra de curtas abertos licenciados para validação.',
        currentProgram: 'Curta-Metragem: Sintel',
        streamUrl: _videoSintel,
        icon: Icons.local_movies_rounded,
        accentColors: [Color(0xFF6D28D9), Color(0xFFA855F7)],
      ),
    ];
  }
}
