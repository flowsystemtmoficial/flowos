import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:flow_os/core/config/dynamic_config_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http_parser/http_parser.dart';

class MarketingImage {
  final String filename;
  final String url;
  final DateTime createdAt;
  final int size;

  MarketingImage({
    required this.filename,
    required this.url,
    required this.createdAt,
    required this.size,
  });

  factory MarketingImage.fromJson(Map<String, dynamic> json) {
    return MarketingImage(
      filename: json['filename'],
      url: json['url'],
      createdAt: DateTime.parse(json['createdAt']),
      size: json['size'],
    );
  }
}

class MarketingState {
  final List<MarketingImage> images;
  final bool isLoading;
  final String? error;

  MarketingState({
    this.images = const [],
    this.isLoading = false,
    this.error,
  });

  MarketingState copyWith({
    List<MarketingImage>? images,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return MarketingState(
      images: images ?? this.images,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class MarketingNotifier extends StateNotifier<MarketingState> {
  final DynamicConfigService configService;

  MarketingNotifier(this.configService) : super(MarketingState()) {
    fetchImages();
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_jwt_token');
  }

  Future<void> fetchImages() async {
    state = state.copyWith(isLoading: true, clearError: true);
    
    try {
      final baseUrl = await configService.getApiUrl();
      final token = await _getToken();
      
      final response = await http.get(
        Uri.parse('$baseUrl/api/marketing/images'),
        headers: {
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'ok') {
          final List<dynamic> imgData = data['images'];
          // A URL vem montada com o host visto pela VPS (http, porta 4000), que o navegador bloqueia
          // como conteúdo misto; /uploads passa pelo proxy da Vercel, então usamos o caminho a partir do baseUrl.
          final images = imgData.map((e) {
            final img = MarketingImage.fromJson(e);
            return MarketingImage(
              filename: img.filename,
              url: '$baseUrl/uploads/marketing/${Uri.encodeComponent(img.filename)}',
              createdAt: img.createdAt,
              size: img.size,
            );
          }).toList();
          state = state.copyWith(images: images, isLoading: false);
        } else {
          state = state.copyWith(error: 'Erro ao carregar imagens', isLoading: false);
        }
      } else {
        state = state.copyWith(error: 'Erro de conexão: ${response.statusCode}', isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  Future<bool> uploadImage(List<int> fileBytes, String filename, String mimeType) async {
    state = state.copyWith(isLoading: true, clearError: true);
    
    try {
      final baseUrl = await configService.getApiUrl();
      final token = await _getToken();
      
      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/marketing/upload'));
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      
      var multipartFile = http.MultipartFile.fromBytes(
        'image',
        fileBytes,
        filename: filename,
        contentType: MediaType.parse(mimeType),
      );
      
      request.files.add(multipartFile);
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'ok') {
          // Atualiza a lista
          await fetchImages();
          return true;
        }
      }
      state = state.copyWith(error: 'Erro ao enviar imagem', isLoading: false);
      return false;
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
      return false;
    }
  }

  Future<bool> deleteImage(String filename) async {
    state = state.copyWith(isLoading: true, clearError: true);
    
    try {
      final baseUrl = await configService.getApiUrl();
      final token = await _getToken();
      
      final response = await http.delete(
        Uri.parse('$baseUrl/api/marketing/images/$filename'),
        headers: {
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'ok') {
          // Atualiza a lista
          await fetchImages();
          return true;
        }
      }
      state = state.copyWith(error: 'Erro ao deletar imagem', isLoading: false);
      return false;
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
      return false;
    }
  }
}

final marketingProvider = StateNotifierProvider<MarketingNotifier, MarketingState>((ref) {
  final configService = ref.watch(dynamicConfigServiceProvider);
  return MarketingNotifier(configService);
});
