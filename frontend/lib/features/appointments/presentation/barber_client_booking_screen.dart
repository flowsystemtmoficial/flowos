import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flow_os/core/utils/url_helper.dart';

class BarberClientBookingScreen extends StatelessWidget {
  const BarberClientBookingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F8FD), // Fundo lilás/cinza claro e limpo
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Header (Avatar, Saudação, Localização, Notificação)
                _buildHeader(),
                const SizedBox(height: 24),

                // 2. Barra de Busca e Filtro
                _buildSearchBar(),
                const SizedBox(height: 24),

                // 3. Banner Promocional (Welcome Offer)
                _buildWelcomeOfferBanner(),
                const SizedBox(height: 28),

                // 4. Seção de Serviços ("Sarvice")
                _buildServicesSection(),
                const SizedBox(height: 28),

                // 5. Seção Top Barbers
                _buildTopBarbersSection(context),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        // Avatar circular do usuário
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
            image: const DecorationImage(
              image: NetworkImage(
                'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80',
              ),
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 14),
        // Saudação e localização
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                text: 'Hi, ',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E1E2C),
                ),
                children: [
                  TextSpan(
                    text: 'Abir',
                    style: TextStyle(
                      color: const Color(0xFF8E3FFD), // Roxo em destaque
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Ahmedabad, india',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF7A7990),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const Spacer(),
        // Botão de notificação circular com ponto indicador
        Stack(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                CupertinoIcons.bell,
                color: Color(0xFF1E1E2C),
                size: 20,
              ),
            ),
            Positioned(
              top: 13,
              right: 14,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Colors.redAccent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Row(
      children: [
        // Campo de texto de busca
        Expanded(
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: TextField(
              style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF1E1E2C)),
              decoration: InputDecoration(
                filled: false, // Gerenciado pelo Container pai
                hintText: 'Search Manu',
                hintStyle: GoogleFonts.inter(
                  color: const Color(0xFFB0B0C0),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 18.0, right: 12.0),
                  child: Icon(
                    CupertinoIcons.search,
                    color: Color(0xFF7A7990),
                    size: 20,
                  ),
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Botão de filtro
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFFF1EEF8), // Fundo lilás claro suave
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            CupertinoIcons.slider_horizontal_3,
            color: Color(0xFF7A7990),
            size: 22,
          ),
        ),
      ],
    );
  }

  Widget _buildWelcomeOfferBanner() {
    return Container(
      height: 180,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF8E3FFD), // Roxo principal
            Color(0xFF5A22B5), // Roxo escuro profundo
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8E3FFD).withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Efeito visual geométrico no fundo do banner
          Positioned(
            right: -30,
            bottom: -30,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          // Imagem do barbeiro à direita integrada
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 180,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
              child: ShaderMask(
                shaderCallback: (rect) {
                  return const LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [Colors.black, Colors.transparent],
                  ).createShader(Rect.fromLTRB(0, 0, rect.width, rect.height));
                },
                blendMode: BlendMode.dstIn,
                child: Image.network(
                  'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?auto=format&fit=crop&w=350&q=80',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(color: Colors.transparent),
                ),
              ),
            ),
          ),
          // Informações de texto à esquerda
          Padding(
            padding: const EdgeInsets.all(22.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Welcome Offer',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'First Booking? Get \$100 Off!\nMin. booking \$499.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    height: 1.4,
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),
                // Botão "Book Now ->"
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {},
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFAA73FF), // Roxo claro brilhante
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Book Now',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            CupertinoIcons.arrow_right,
                            color: Colors.white,
                            size: 11,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServicesSection() {
    // Lista de serviços correspondentes aos círculos da imagem
    final services = [
      _ServiceItem(
        name: 'Hair Cut',
        image: 'https://images.unsplash.com/photo-1621605815971-fbc98d665033?auto=format&fit=crop&w=150&q=80',
      ),
      _ServiceItem(
        name: 'Hair Wash',
        image: 'https://images.unsplash.com/photo-1560066984-138dadb4c035?auto=format&fit=crop&w=150&q=80',
      ),
      _ServiceItem(
        name: 'Shampoo',
        image: 'https://images.unsplash.com/photo-1522337360788-8b13edd793be?auto=format&fit=crop&w=150&q=80',
      ),
      _ServiceItem(
        name: 'Hair Coloing', // Mantido exatamente a grafia da imagem
        image: 'https://images.unsplash.com/photo-1605497746444-ac9dbd324ce8?auto=format&fit=crop&w=150&q=80',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sarvice', // Escrita exatamente como na imagem
          style: GoogleFonts.playfairDisplay(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF1E1E2C),
          ),
        ),
        const SizedBox(height: 16),
        // Grid de serviços dispostos horizontalmente de forma espaçada
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: services.map((service) {
            return Column(
              children: [
                // Avatar circular de serviço com sombra
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                    border: Border.all(color: Colors.white, width: 2.0),
                    image: DecorationImage(
                      image: NetworkImage(normalizeUrl(service.image)),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  service.name,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: const Color(0xFF4A4960),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTopBarbersSection(BuildContext context) {
    // Lista de barbeiros com imagem e estilo idêntico à imagem original
    final barbers = [
      _BarberItem(
        name: 'Matheus Santos',
        image: 'https://images.unsplash.com/photo-1517832606589-7a598b647192?auto=format&fit=crop&w=300&q=80',
      ),
      _BarberItem(
        name: 'Lucas Ferreira',
        image: 'https://images.unsplash.com/photo-1622286342621-4bd786c2447c?auto=format&fit=crop&w=300&q=80',
      ),
    ];

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Top Barber',
              style: GoogleFonts.playfairDisplay(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E1E2C),
              ),
            ),
            GestureDetector(
              onTap: () {},
              child: Text(
                'See All >',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF8E3FFD),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Grid de Barbeiros horizontal
        SizedBox(
          height: 230,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: barbers.length,
            separatorBuilder: (context, index) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final barber = barbers[index];
              return Container(
                width: 160,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Imagem vertical do barbeiro com fundo roxo suave
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFEBF9), // Fundo roxo pastel sólido
                          borderRadius: BorderRadius.circular(16),
                          image: DecorationImage(
                            image: NetworkImage(barber.image),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12.0, left: 8, right: 8),
                      child: Text(
                        barber.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1E1E2C),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ServiceItem {
  final String name;
  final String image;

  _ServiceItem({required this.name, required this.image});
}

class _BarberItem {
  final String name;
  final String image;

  _BarberItem({required this.name, required this.image});
}
