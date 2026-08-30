import 'dart:async';
import 'dart:ui';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:io';
import 'dart:math' as math;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import '../../../core/auth/auth_service.dart';
import '../../../core/widgets/flow_header.dart';
import '../domain/tracking_provider.dart';
import '../../../core/theme/flow_theme.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/network/convex_client.dart';
import '../data/tracking_sse_service.dart';
import 'map/map_marker_animator.dart';
import 'map/map_markers_controller.dart';
import 'map/map_camera_controller.dart';

class MapScreen extends ConsumerStatefulWidget {
  final bool isGlobalMap;
  final bool hideBackButton;
  final Widget? headerOverlay;
  final List<TrackerModel>? overrideTrackers;
  final Set<Polyline>? customPolylines;
  final LatLng? centerPosition;

  const MapScreen({
    super.key,
    this.isGlobalMap = false,
    this.hideBackButton = false,
    this.headerOverlay,
    this.overrideTrackers,
    this.customPolylines,
    this.centerPosition,
  });

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

// _MarkerAnimator movido para map/map_marker_animator.dart

class _LoginScreenEntrance extends StatelessWidget {
  final Widget child;
  const _LoginScreenEntrance({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, anim, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - anim)),
          child: Opacity(opacity: anim, child: child),
        );
      },
      child: child,
    );
  }
}

class _MapScreenState extends ConsumerState<MapScreen>
    with TickerProviderStateMixin {
  GoogleMapController? _mapController;
  final Map<String, Marker> _markers = {};
  String? _lastCenteredId;
  bool _isFollowing = true;
  bool _isProgrammaticScroll = false;
  Timer? _programmaticScrollTimer;
  bool _isSending = false;

  // ── Controle de movimento da câmera para a Web ─────────────────────────────
  final MapCameraController _cameraController = MapCameraController();

  // ── Throttle de câmera ─────────────────────────────────────────────────────
  // Só recentra o mapa se o rastreador se moveu mais de 15 metros desde o
  // último recentramento, evitando que o animateCamera() fique em loop
  // e bloqueie os gestos do usuário.
  double? _lastCenteredLat;
  double? _lastCenteredLng;
  static const double _cameraFollowMinDistanceMeters = 15.0;

  // ── Animadores de marcador ────────────────────────────────────────────────
  // Um MapMarkerAnimator por rastreador: anima suavemente lat/lng entre updates.
  final Map<String, MapMarkerAnimator> _animators = {};

  // ── Debounce de câmera ────────────────────────────────────────────────────
  // Garante que animateCamera seja disparado uma única vez por burst de updates.
  Timer? _cameraMoveTimer;

  BitmapDescriptor? _neonCyanMarker;
  BitmapDescriptor? _neonOrangeMarker;
  BitmapDescriptor? _stopMarkerIcon;
  MapType _mapType = MapType.hybrid;
  bool _trafficEnabled = true;
  bool _isMinimized = false;
  static final Map<String, BitmapDescriptor> _customImageMarkers = {};
  static final Set<String> _loadingImages = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(trackingPollFastProvider.notifier).state = true;
      }
    });
    _loadMapTypePreference();
    _loadCustomMarkers();
    _generateStopMarker();
  }

  @override
  void deactivate() {
    ref.read(trackingPollFastProvider.notifier).state = false;
    super.deactivate();
  }

  Future<void> _sendCommand(TrackerModel tracker, {
    required String type, 
    required String label,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: FlowTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Confirmar $label', style: const TextStyle(color: Colors.white)),
        content: Text(
          'Deseja enviar o comando de $label para o veículo ${tracker.plate.isNotEmpty ? tracker.plate.toUpperCase() : 'sem placa'}?',
          style: const TextStyle(color: FlowTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: type == 'block_engine' ? FlowTheme.errorRed : const Color(0xFF00F0FF),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              label,
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    if (!mounted) return;
    setState(() => _isSending = true);

    try {
      final convex = ref.read(convexClientProvider);
      
      await convex.mutation('gt_commands:send', {
        'trackerId': tracker.id,
        'commandType': type,
        'notes': 'Enviado via App Cliente (Painel do Mapa)',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Comando $label enviado!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar comando: $e'), 
            backgroundColor: FlowTheme.errorRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Widget _buildTelemetryCard({
    required IconData icon,
    required String label,
    required Widget valueWidget,
    required Color accentColor,
  }) {
    return GlassContainer(
      borderRadius: BorderRadius.circular(14),
      blurSigma: 5,
      mobileWebBgColor: Colors.white.withValues(alpha: 0.02),
      nativeBgColor: Colors.white.withValues(alpha: 0.02),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.05),
        width: 1,
      ),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 14, color: accentColor.withValues(alpha: 0.8)),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: valueWidget,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void didUpdateWidget(MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.centerPosition != null && widget.centerPosition != oldWidget.centerPosition) {
      _mapController?.animateCamera(
        CameraUpdate.newLatLng(widget.centerPosition!),
      );
    }
    if (widget.overrideTrackers != null && widget.overrideTrackers != oldWidget.overrideTrackers) {
      final selectedTrackerId = ref.read(selectedTrackerIdProvider);
      final stopsList = ref.read(vehicleStopsProvider).valueOrNull ?? [];
      // Agenda a renderização pós-frame para garantir estabilidade da árvore do Flutter
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _updateMarkers(widget.overrideTrackers!, selectedTrackerId, stopsList);
        }
      });
    }
  }

  Future<void> _loadMapTypePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mapTypeIndex = prefs.getInt('preferred_map_type_index');
      if (mapTypeIndex != null && mounted) {
        setState(() {
          _mapType = MapType.values[mapTypeIndex];
        });
        if (_mapController != null) {
          if (_mapType == MapType.normal) {
            _setDarkMapStyle(_mapController!);
          } else {
            _mapController!.setMapStyle(null);
          }
        }
      }
    } catch (e) {
      debugPrint('Erro ao carregar preferência de mapa: $e');
    }
  }

  Future<void> _saveMapTypePreference(MapType type) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('preferred_map_type_index', type.index);
    } catch (e) {
      debugPrint('Erro ao salvar preferência de mapa: $e');
    }
  }

  Future<void> _loadCustomMarkers() async {
    final cyan = await MapMarkersController.generateNeonMarker(const Color(0xFF00F0FF));
    final orange = await MapMarkersController.generateNeonMarker(const Color(0xFFFF6B00));
    if (mounted) {
      setState(() {
        _neonCyanMarker = cyan;
        _neonOrangeMarker = orange;
      });
    }

    // Pre-gerar marcador padrão para evitar piscar/ponto laranja
    try {
      const defaultUrl = 'assets/MOTOS/broz2016.png';
      if (!_customImageMarkers.containsKey(defaultUrl)) {
        final img = await _loadAssetImage(defaultUrl);
        final markerIcon = await MapMarkersController.generateVehicleMarker(img, const Color(0xFF00F0FF));
        if (mounted) {
          setState(() {
            _customImageMarkers[defaultUrl] = markerIcon;
          });
        }
      }
    } catch (e) {
      debugPrint('[CustomMarker] Erro ao pré-carregar marcador padrão: $e');
    }
  }

  Future<BitmapDescriptor> _generateNeonMarker(Color color) async {
    final double pixelRatio = ui.PlatformDispatcher.instance.views.isNotEmpty
        ? ui.PlatformDispatcher.instance.views.first.devicePixelRatio
        : 2.0;

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(80 * pixelRatio, 80 * pixelRatio);
    final center = Offset(size.width / 2, size.height / 2);

    // Glow externo
    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * pixelRatio);
    canvas.drawCircle(center, 28 * pixelRatio, glowPaint);
    canvas.drawCircle(center, 18 * pixelRatio, glowPaint);

    // Borda brilhante
    final ringPaint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * pixelRatio;
    canvas.drawCircle(center, 12 * pixelRatio, ringPaint);

    // Núcleo sólido
    final corePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 6 * pixelRatio, corePaint);

    // Centro brilhante branco (hotspot)
    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 2 * pixelRatio, whitePaint);

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await image.toByteData(format: ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    picture.dispose();
    image.dispose();
    return BitmapDescriptor.fromBytes(bytes);
  }

  Future<ui.Image> _loadNetworkImage(String url) async {
    Uint8List bytes;
    if (kIsWeb) {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        throw Exception('Erro HTTP ${response.statusCode}: ${response.reasonPhrase}');
      }
      bytes = response.bodyBytes;
    } else {
      try {
        final cacheDir = await getTemporaryDirectory();
        final safeName = base64Url.encode(utf8.encode(url)).replaceAll('=', '');
        final cacheFile = File('${cacheDir.path}/$safeName');
        if (await cacheFile.exists()) {
          debugPrint('[CustomMarker] Encontrado no cache de disco: $url');
          bytes = await cacheFile.readAsBytes();
        } else {
          debugPrint('[CustomMarker] Baixando da rede: $url');
          final client = HttpClient();
          client.badCertificateCallback = (cert, host, port) => true;
          final request = await client.getUrl(Uri.parse(url));
          final response = await request.close();
          if (response.statusCode != 200) {
            throw Exception('Erro HTTP ${response.statusCode}: ${response.reasonPhrase}');
          }
          final builder = BytesBuilder();
          await for (final chunk in response) {
            builder.add(chunk);
          }
          bytes = builder.takeBytes();
          await cacheFile.writeAsBytes(bytes);
        }
      } catch (e) {
        debugPrint('[CustomMarker] Erro no cache de disco, baixando direto: $e');
        final client = HttpClient();
        client.badCertificateCallback = (cert, host, port) => true;
        final request = await client.getUrl(Uri.parse(url));
        final response = await request.close();
        if (response.statusCode != 200) {
          throw Exception('Erro HTTP ${response.statusCode}: ${response.reasonPhrase}');
        }
        final builder = BytesBuilder();
        await for (final chunk in response) {
          builder.add(chunk);
        }
        bytes = builder.takeBytes();
      }
    }
    final codec = await ui.instantiateImageCodec(bytes);
    final frameInfo = await codec.getNextFrame();
    return frameInfo.image;
  }

  String _formatStoppedDuration(int startTimeMs) {
    final duration = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(startTimeMs));
    if (duration.inMinutes < 1) {
      return 'Parado';
    } else if (duration.inMinutes < 60) {
      return 'Parado ${duration.inMinutes}m';
    } else {
      final hours = duration.inHours;
      final mins = duration.inMinutes % 60;
      return mins > 0 ? 'Parado ${hours}h ${mins}m' : 'Parado ${hours}h';
    }
  }

  String _formatSleepingBanner(int lastSeenAtMs) {
    final diff = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(lastSeenAtMs));
    if (diff.inMinutes < 60) {
      return 'Rastreador em descanso — última posição há ${diff.inMinutes} minutos';
    } else if (diff.inHours < 24) {
      return 'Rastreador em descanso — última posição há ${diff.inHours} horas';
    } else {
      return 'Rastreador em descanso — última posição há ${diff.inDays} dias';
    }
  }

  Future<BitmapDescriptor> _generateVehicleMarker(ui.Image img, Color color, {String? stoppedDuration}) async {
    final double pixelRatio = ui.PlatformDispatcher.instance.views.isNotEmpty
        ? ui.PlatformDispatcher.instance.views.first.devicePixelRatio
        : 2.0;

    final double srcWidth = img.width.toDouble();
    final double srcHeight = img.height.toDouble();
    
    // Diminui o tamanho do marcador no mapa mantendo o aspect ratio original, escalado pelo pixelRatio
    // A largura lógica do marcador na tela será menor na Web/PWA (40 pixels) e 64 pixels em nativo.
    final double dstWidth = (kIsWeb ? 40.0 : 64.0) * pixelRatio;
    final double dstHeight = dstWidth * (srcHeight / srcWidth);
    
    final double extraHeight = stoppedDuration != null ? 30.0 * pixelRatio : 0.0;
    final size = Size(dstWidth, dstHeight + extraHeight);

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);

    if (stoppedDuration != null) {
      // 1. Desenhar o balãozinho (popup) de parada no topo
      final paintBg = Paint()
        ..color = const Color(0xFF1E222B).withValues(alpha: 0.95)
        ..style = PaintingStyle.fill;

      final paintBorder = Paint()
        ..color = const Color(0xFFFF6B00).withValues(alpha: 0.8) // Laranja neon indicando parado
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * pixelRatio;

      final textSpan = TextSpan(
        text: stoppedDuration,
        style: TextStyle(
          color: Colors.white,
          fontSize: 9.0 * pixelRatio,
          fontWeight: FontWeight.bold,
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: ui.TextDirection.ltr,
      );
      textPainter.layout();

      // Ajustes do tamanho do balão com base no texto
      final double bubbleWidth = textPainter.width + 12.0 * pixelRatio;
      final double bubbleHeight = textPainter.height + 6.0 * pixelRatio;
      final double bubbleLeft = (dstWidth - bubbleWidth) / 2;
      final double bubbleTop = 2.0 * pixelRatio;

      // Desenhar retângulo arredondado do balão
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bubbleLeft, bubbleTop, bubbleWidth, bubbleHeight),
        Radius.circular(6.0 * pixelRatio),
      );
      canvas.drawRRect(rect, paintBg);
      canvas.drawRRect(rect, paintBorder);

      // Desenhar a setinha apontando para baixo
      final path = Path();
      final double arrowWidth = 6.0 * pixelRatio;
      final double arrowHeight = 4.0 * pixelRatio;
      final double arrowX = dstWidth / 2;
      final double arrowY = bubbleTop + bubbleHeight;

      path.moveTo(arrowX - arrowWidth / 2, arrowY);
      path.lineTo(arrowX + arrowWidth / 2, arrowY);
      path.lineTo(arrowX, arrowY + arrowHeight);
      path.close();

      canvas.drawPath(path, paintBg);
      // Bordas da setinha
      final borderPath = Path();
      borderPath.moveTo(arrowX - arrowWidth / 2, arrowY);
      borderPath.lineTo(arrowX, arrowY + arrowHeight);
      borderPath.lineTo(arrowX + arrowWidth / 2, arrowY);
      canvas.drawPath(borderPath, paintBorder);

      // Desenhar o texto no centro do balão
      final textOffset = Offset(
        bubbleLeft + (bubbleWidth - textPainter.width) / 2,
        bubbleTop + (bubbleHeight - textPainter.height) / 2,
      );
      textPainter.paint(canvas, textOffset);
    }

    // 2. Desenhar a imagem do veículo abaixo
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, srcWidth, srcHeight),
      Rect.fromLTWH(0, extraHeight, dstWidth, dstHeight),
      Paint()
        ..isAntiAlias = true
        ..filterQuality = FilterQuality.high,
    );

    final picture = recorder.endRecording();
    final imgMarker = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await imgMarker.toByteData(format: ImageByteFormat.png);
    picture.dispose();
    imgMarker.dispose();
    return BitmapDescriptor.fromBytes(byteData!.buffer.asUint8List());
  }

  Future<ui.Image> _loadAssetImage(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frameInfo = await codec.getNextFrame();
    return frameInfo.image;
  }

  Future<void> _fetchAndGenerateCustomMarker(String url, Color color, String cacheKey, {String? stoppedDuration}) async {
    if (_customImageMarkers.containsKey(cacheKey) || _loadingImages.contains(cacheKey)) {
      return;
    }
    _loadingImages.add(cacheKey);
    debugPrint('[CustomMarker] Iniciando carregamento para $cacheKey a partir do URL/Asset: $url');
    try {
      ui.Image image;
      if (url.startsWith('assets/')) {
        image = await _loadAssetImage(url);
      } else {
        final normalizedUrl = normalizeUrl(url);
        image = await _loadNetworkImage(normalizedUrl);
      }
      debugPrint('[CustomMarker] Imagem carregada com sucesso: ${image.width}x${image.height}');
      final markerIcon = await MapMarkersController.generateVehicleMarker(image, color, stoppedDuration: stoppedDuration);
      image.dispose();
      debugPrint('[CustomMarker] Marcador tático gerado com sucesso.');
      if (mounted) {
        setState(() {
          _customImageMarkers[cacheKey] = markerIcon;
        });
      }
    } catch (e, stack) {
      debugPrint('[CustomMarker] Erro ao carregar/gerar marcador: $e\n$stack');
    } finally {
      _loadingImages.remove(cacheKey);
    }
  }

  Future<void> _generateStopMarker() async {
    final double pixelRatio = ui.PlatformDispatcher.instance.views.isNotEmpty
        ? ui.PlatformDispatcher.instance.views.first.devicePixelRatio
        : 2.0;

    final double size = 80 * pixelRatio;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final center = Offset(size / 2, size / 2);

    final glowPaint = Paint()
      ..color = const Color(0xFFFF5722).withValues(alpha: 0.4)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * pixelRatio);
    canvas.drawCircle(center, 28 * pixelRatio, glowPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFFFF5722)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 22 * pixelRatio, borderPaint);

    final corePaint = Paint()
      ..color = const Color(0xFFD32F2F)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 16 * pixelRatio, corePaint);

    final iconPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx - 7 * pixelRatio, center.dy - 8 * pixelRatio, 5 * pixelRatio, 16 * pixelRatio),
        Radius.circular(2 * pixelRatio),
      ),
      iconPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(center.dx + 2 * pixelRatio, center.dy - 8 * pixelRatio, 5 * pixelRatio, 16 * pixelRatio),
        Radius.circular(2 * pixelRatio),
      ),
      iconPaint,
    );

    final picture = recorder.endRecording();
    final img = await picture.toImage(size.toInt(), size.toInt());
    final data = await img.toByteData(format: ImageByteFormat.png);
    picture.dispose();
    img.dispose();
    if (mounted && data != null) {
      setState(() {
        _stopMarkerIcon = BitmapDescriptor.fromBytes(data.buffer.asUint8List());
      });
    }
  }

  void _showStopDetail(BuildContext context, StopEvent stop) {
    final startStr = DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(stop.startTime));
    final endStr = DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(stop.endTime));

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) {
        return GlassContainer(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          blurSigma: 20,
          mobileWebBgColor: const Color(0xFF0B0C10),
          nativeBgColor: const Color(0xFF0B0C10).withValues(alpha: 0.92),
          border: const Border(
            top: BorderSide(color: Colors.white12, width: 1),
          ),
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 8,
            bottom: MediaQuery.of(ctx).padding.bottom + 28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFD32F2F).withValues(alpha: 0.15),
                      border: Border.all(color: const Color(0xFFFF5722).withValues(alpha: 0.5), width: 1.5),
                    ),
                    child: const Icon(Icons.pause_circle_filled_rounded, color: Color(0xFFFF5722), size: 26),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'VEÍCULO PARADO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                        ),
                      ),
                      Text(
                        'Parada detectada automaticamente',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.2), width: 1),
                ),
                child: Column(
                  children: [
                    const Text(
                      'DURAÇÃO',
                      style: TextStyle(
                        color: FlowTheme.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      stop.durationString,
                      style: const TextStyle(
                        color: Color(0xFF00F0FF),
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1),
                ),
                child: Column(
                  children: [
                    Text(
                      'PERÍODO',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Das $startStr às $endStr',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _programmaticScrollTimer?.cancel();
    _cameraMoveTimer?.cancel();
    for (final anim in _animators.values) {
      anim.dispose();
    }
    _animators.clear();
    _cameraController.frozenMarkers = {};
    _mapController?.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    if (_mapType == MapType.normal) {
      _setDarkMapStyle(controller);
    }
  }

  void _setDarkMapStyle(GoogleMapController controller) async {
    const darkStyle = '''
    [
      {
        "elementType": "geometry",
        "stylers": [
          { "color": "#0b0c10" }
        ]
      },
      {
        "elementType": "labels.icon",
        "stylers": [
          { "visibility": "on" }
        ]
      },
      {
        "elementType": "labels.text.fill",
        "stylers": [
          { "color": "#454a52" }
        ]
      },
      {
        "elementType": "labels.text.stroke",
        "stylers": [
          { "color": "#0b0c10" }
        ]
      },
      {
        "featureType": "administrative",
        "elementType": "geometry",
        "stylers": [
          { "color": "#1f2833" },
          { "visibility": "on" }
        ]
      },
      {
        "featureType": "poi",
        "stylers": [
          { "visibility": "on" }
        ]
      },
      {
        "featureType": "poi",
        "elementType": "geometry",
        "stylers": [
          { "color": "#0b0c10" }
        ]
      },
      {
        "featureType": "poi",
        "elementType": "labels.text",
        "stylers": [
          { "visibility": "on" }
        ]
      },
      {
        "featureType": "road",
        "elementType": "geometry.fill",
        "stylers": [
          { "color": "#1f2833" }
        ]
      },
      {
        "featureType": "road",
        "elementType": "labels.text.fill",
        "stylers": [
          { "color": "#454a52" }
        ]
      },
      {
        "featureType": "road.arterial",
        "elementType": "geometry",
        "stylers": [
          { "color": "#232e3a" }
        ]
      },
      {
        "featureType": "road.highway",
        "elementType": "geometry",
        "stylers": [
          { "color": "#2c3945" }
        ]
      },
      {
        "featureType": "road.highway",
        "elementType": "geometry.stroke",
        "stylers": [
          { "color": "#1f2833" }
        ]
      },
      {
        "featureType": "road.highway.controlled_access",
        "elementType": "geometry",
        "stylers": [
          { "color": "#31404d" }
        ]
      },
      {
        "featureType": "transit",
        "elementType": "geometry",
        "stylers": [
          { "color": "#1f2833" }
        ]
      },
      {
        "featureType": "water",
        "elementType": "geometry",
        "stylers": [
          { "color": "#0b0c10" }
        ]
      }
    ]
    ''';
    try {
      await controller.setMapStyle(darkStyle);
    } catch (_) {}
  }

  // Calcula distância em metros entre dois pontos (fórmula simplificada suficiente para distâncias < 1km)
  double _distanceMeters(double lat1, double lng1, double lat2, double lng2) {
    const double degToRad = 3.14159265358979 / 180.0;
    final dLat = (lat2 - lat1) * degToRad;
    final dLng = (lng2 - lng1) * degToRad;
    final a = dLat * dLat + dLng * dLng * 0.6; // aproximação rápida
    return 6371000 * math.sqrt(a); // metros
  }

  void _updateMarkers(List<TrackerModel> trackers, String? selectedId, List<StopEvent> stops) {
    bool hasChanges = false;

    for (var tracker in trackers) {
      final trackerId = tracker.id;

      if (!tracker.hasGpsSignal) {
        if (_markers.containsKey(trackerId)) {
          _markers.remove(trackerId);
          _animators[trackerId]?.dispose();
          _animators.remove(trackerId);
          hasChanges = true;
        }
        continue;
      }

      final newPos = LatLng(tracker.latitude, tracker.longitude);
      final color = tracker.ignition ? const Color(0xFF00F0FF) : const Color(0xFFFF6B00);
      BitmapDescriptor expectedIcon;

      final imageUrl = tracker.imageUrl ?? 'assets/MOTOS/broz2016.png';
      const defaultUrl = 'assets/MOTOS/broz2016.png';

      // Verifica se este veículo está parado
      final isSelected = trackerId == selectedId;
      final isStopped = tracker.speed <= 2 || !tracker.ignition;
      
      String? stoppedDuration;
      if (isSelected && isStopped && stops.isNotEmpty) {
        final lastStop = stops.last;
        stoppedDuration = _formatStoppedDuration(lastStop.startTime);
      }

      final cacheKey = stoppedDuration != null 
          ? '${imageUrl}_stopped_${stoppedDuration}' 
          : imageUrl;

      if (_customImageMarkers.containsKey(cacheKey)) {
        expectedIcon = _customImageMarkers[cacheKey]!;
      } else if (_customImageMarkers.containsKey(imageUrl)) {
        expectedIcon = _customImageMarkers[imageUrl]!;
        _fetchAndGenerateCustomMarker(imageUrl, color, cacheKey, stoppedDuration: stoppedDuration);
      } else if (_customImageMarkers.containsKey(defaultUrl)) {
        expectedIcon = _customImageMarkers[defaultUrl]!;
        _fetchAndGenerateCustomMarker(imageUrl, color, cacheKey, stoppedDuration: stoppedDuration);
      } else {
        expectedIcon = tracker.ignition
            ? (_neonCyanMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan))
            : (_neonOrangeMarker ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange));
        _fetchAndGenerateCustomMarker(imageUrl, color, cacheKey, stoppedDuration: stoppedDuration);
      }

      // ── Criação ou atualização do marcador ─────────────────────────────────
      if (!_markers.containsKey(trackerId)) {
        // Primeira vez: cria marcador na posição atual e inicia animator
        _markers[trackerId] = Marker(
          markerId: MarkerId(trackerId),
          position: newPos,
          icon: expectedIcon,
          onTap: () {
            ref.read(selectedTrackerIdProvider.notifier).state = trackerId;
          },
        );
        // Cria o animator para este rastreador
        _animators[trackerId] = MapMarkerAnimator(
          trackerId: trackerId,
          vsync: this,
          initialPos: newPos,
          onUpdate: (id, pos) {
            if (!mounted) return;
            final existing = _markers[id];
            if (existing == null) return;
            _markers[id] = existing.copyWith(positionParam: pos);
            if (_cameraController.isCameraMoving && kIsWeb) {
              _cameraController.pendingMarkerUpdate = true;
            } else {
              setState(() {});
            }
          },
        );
        hasChanges = true;
      } else {
        final oldMarker = _markers[trackerId]!;
        final posChanged = (oldMarker.position.latitude - newPos.latitude).abs() > 1e-7 ||
            (oldMarker.position.longitude - newPos.longitude).abs() > 1e-7;
        final iconChanged = oldMarker.icon != expectedIcon;

        if (iconChanged) {
          _markers[trackerId] = oldMarker.copyWith(iconParam: expectedIcon);
          hasChanges = true;
        }

        if (posChanged) {
          if (_isFollowing && !kIsWeb) {
            // Delega o movimento ao animator (animação suave)
            _animators[trackerId]?.animateTo(newPos);
          } else {
            // Pula direto para a posição (evita setState contínuo que cancela o pinch-zoom)
            _animators[trackerId]?.jumpTo(newPos);
          }
          hasChanges = true;
        }
      }
    }

    // ── Auto-center ───────────────────────────────────────────────────────────
    if (trackers.isNotEmpty) {
      if (selectedId == null && !widget.isGlobalMap) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          final prefs = await SharedPreferences.getInstance();
          var email = ref.read(currentUserProvider)?.email ?? '';
          if (email.isEmpty) {
            email = prefs.getString('auth_user_email') ?? '';
          }
          final savedMainId = prefs.getString('tracker_${email}_main_tracker_id');
          final targetId = (savedMainId != null && trackers.any((t) => t.id == savedMainId))
              ? savedMainId
              : trackers.first.id;
          ref.read(selectedTrackerIdProvider.notifier).state = targetId;
        });
      }

      final activeId = selectedId ?? (widget.isGlobalMap ? null : trackers.first.id);

      if (activeId != null) {
        final targetTracker = trackers.firstWhere(
          (t) => t.id == activeId,
          orElse: () => trackers.first,
        );

        if (_lastCenteredId != activeId) {
          // Trocou de rastreador: força recentramento com zoom
          _lastCenteredId = activeId;
          _lastCenteredLat = null;
          _lastCenteredLng = null;
          _isFollowing = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _centerOnTracker(targetTracker, forceZoom: true);
          });
        } else {
          if (_isFollowing && hasChanges) {
            final movedEnough = _lastCenteredLat == null ||
              _distanceMeters(
                _lastCenteredLat!,
                _lastCenteredLng!,
                targetTracker.latitude,
                targetTracker.longitude,
              ) >= _cameraFollowMinDistanceMeters;

            if (movedEnough) {
              // ── Debounce: agenda câmera 250ms após o último update ────────────
              // Evita chamar animateCamera a cada frame da animação do marcador.
              _cameraMoveTimer?.cancel();
              _cameraMoveTimer = Timer(const Duration(milliseconds: 250), () {
                if (mounted) _centerOnTracker(targetTracker, forceZoom: false);
              });
            }
          }
        }
      } else {
        // Global Map sem seleção inicial
        if (_lastCenteredId == null) {
          _lastCenteredId = 'global_init';
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _centerOnTracker(trackers.first, forceZoom: false);
          });
        }
      }
    }
  }

  Future<void> _centerOnTracker(TrackerModel tracker, {bool forceZoom = false}) async {
    if (_mapController == null) return;

    _programmaticScrollTimer?.cancel();
    _isProgrammaticScroll = true;

    // Atualiza posição do último recentramento para o throttle
    _lastCenteredLat = tracker.latitude;
    _lastCenteredLng = tracker.longitude;

    // Lê o zoom atual de forma assíncrona (necessária), mas não bloqueia a UI
    double currentZoom = 19.0;
    if (!forceZoom) {
      try {
        currentZoom = await _mapController!.getZoomLevel();
      } catch (_) {}
    }

    // ── Fire-and-forget: não await animateCamera ──────────────────────────
    // Awaitar animateCamera bloqueava os gestos do GoogleMap enquanto a
    // animação estava em curso. Disparamos sem esperar para manter a UI
    // responsiva e o usuário poder pinçar/arrastar o mapa a qualquer momento.
    _mapController!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(tracker.latitude, tracker.longitude),
          zoom: currentZoom,
        ),
      ),
    ).catchError((_) {});

    // Libera o flag de scroll programático após a animação terminar (~600ms)
    _programmaticScrollTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) _isProgrammaticScroll = false;
    });
  }

  void _showMapTypeSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) {
        return GlassContainer(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          blurSigma: 20,
          mobileWebBgColor: const Color(0xFF0B0C10),
          nativeBgColor: const Color(0xFF0B0C10).withValues(alpha: 0.92),
          border: const Border(
            top: BorderSide(color: Colors.white12, width: 1),
          ),
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 8,
            bottom: MediaQuery.of(ctx).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'ESTILO DO MAPA',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 2.2,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildMapTypeOption(MapType.normal, 'Padrão', Icons.map_outlined),
                  _buildMapTypeOption(MapType.satellite, 'Satélite', Icons.satellite_outlined),
                  _buildMapTypeOption(MapType.hybrid, 'Híbrido', Icons.layers_outlined),
                  _buildMapTypeOption(MapType.terrain, 'Terreno', Icons.terrain_outlined),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMapTypeOption(MapType type, String label, IconData icon) {
    final isSelected = _mapType == type;
    return InkWell(
      onTap: () {
        setState(() {
          _mapType = type;
        });
        _saveMapTypePreference(type);
        if (_mapController != null) {
          if (type == MapType.normal) {
            _setDarkMapStyle(_mapController!);
          } else {
            _mapController!.setMapStyle(null);
          }
        }
        Navigator.pop(context);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: isSelected 
              ? const Color(0xFF00F0FF).withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected 
                ? const Color(0xFF00F0FF) 
                : Colors.white.withValues(alpha: 0.08),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? const Color(0xFF00F0FF) : Colors.white70,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white70,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedTrackerId = ref.watch(selectedTrackerIdProvider);
    final String? profilePhotoPath = null;
    final stopsAsync = ref.watch(vehicleStopsProvider);

    // Seletor estável para as propriedades de carregamento, erro e vazio.
    // Isso evita rebuilds no widget pai (e no GoogleMap) a cada ping de novas coordenadas.
    final trackingState = ref.watch(mergedTrackingStreamProvider.select((asyncValue) => (
      isLoading: asyncValue.isLoading,
      hasError: asyncValue.hasError,
      error: asyncValue.error,
      isEmpty: asyncValue.valueOrNull?.isEmpty ?? true,
    )));

    // Se o stream já está carregado mas ainda não inicializamos os marcadores,
    // agenda a inicialização pós-frame de forma segura.
    if (widget.overrideTrackers != null) {
      if (_markers.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final stopsList = ref.read(vehicleStopsProvider).valueOrNull ?? [];
            _updateMarkers(widget.overrideTrackers!, selectedTrackerId, stopsList);
          }
        });
      }
    } else {
      final currentTrackers = ref.read(mergedTrackingStreamProvider).valueOrNull ?? [];
      if (_markers.isEmpty && currentTrackers.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final stopsList = ref.read(vehicleStopsProvider).valueOrNull ?? [];
            _updateMarkers(currentTrackers, selectedTrackerId, stopsList);
          }
        });
      }
    }

    // Flutter: garante que a lógica de side-effect rode pós-frame, de forma segura.
    ref.listen<AsyncValue<List<TrackerModel>>>(
      mergedTrackingStreamProvider,
      (_, next) {
        if (widget.overrideTrackers != null) return;
        next.whenData((trackers) {
          final currentSelectedId = ref.read(selectedTrackerIdProvider);
          final stopsList = ref.read(vehicleStopsProvider).valueOrNull ?? [];
          _updateMarkers(trackers, currentSelectedId, stopsList);
        });
      },
    );

    // Escuta também o vehicleStopsProvider para re-renderizar os marcadores
    // quando as paradas forem carregadas ou atualizadas.
    ref.listen<AsyncValue<List<StopEvent>>>(
      vehicleStopsProvider,
      (_, next) {
        if (widget.overrideTrackers != null) return;
        next.whenData((stopsList) {
          final trackers = ref.read(mergedTrackingStreamProvider).valueOrNull ?? [];
          final currentSelectedId = ref.read(selectedTrackerIdProvider);
          _updateMarkers(trackers, currentSelectedId, stopsList);
        });
      },
    );

    // 1. Caso esteja carregando inicialmente (e não tenhamos dados locais nem override)
    if (trackingState.isLoading && _markers.isEmpty && widget.overrideTrackers == null) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        body: Container(
          color: FlowTheme.background,
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(FlowTheme.textPrimary),
                  strokeWidth: 3,
                ),
                SizedBox(height: 16),
                Text('Carregando mapa e conexões...', style: TextStyle(color: FlowTheme.textSecondary)),
              ],
            ),
          ),
        ),
      );
    }

    // 2. Caso ocorra erro de conexão inicial
    if (trackingState.hasError && _markers.isEmpty && widget.overrideTrackers == null) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        body: Container(
          color: FlowTheme.background,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 64, color: FlowTheme.errorRed),
                  const SizedBox(height: 20),
                  const Text(
                    'Erro na conexão com o servidor',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    trackingState.error.toString().replaceAll('Exception: ', ''),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: FlowTheme.textSecondary),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton(
                        onPressed: () => ref.invalidate(trackingStreamProvider),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: FlowTheme.surface,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Tentar Novamente'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () => ref.read(authStateProvider.notifier).logout(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: FlowTheme.errorRed,
                          side: const BorderSide(color: FlowTheme.errorRed),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Sair'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // 3. Caso não haja veículos (sinal pendente)
    if (trackingState.isEmpty && widget.overrideTrackers == null) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        body: Container(
          color: FlowTheme.background,
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: FlowTheme.surface,
                        border: Border.all(color: Colors.white10),
                      ),
                      child: const Icon(Icons.directions_car_outlined, size: 64, color: FlowTheme.textSecondary),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Aguardando Sinal GPS',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Seu veículo ainda não enviou coordenadas reais para o satélite.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: FlowTheme.textSecondary),
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton.icon(
                      onPressed: () => ref.invalidate(trackingStreamProvider),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Tentar Atualizar'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00E5FF),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Obter o veículo inicial para focar o GoogleMap no boot
    final trackersList = widget.overrideTrackers ?? ref.read(mergedTrackingStreamProvider).valueOrNull ?? [];
    final initialTracker = trackersList.isNotEmpty
        ? trackersList.firstWhere((t) => t.id == selectedTrackerId, orElse: () => trackersList.first)
        : null;

    final initialLatLng = initialTracker != null
        ? LatLng(initialTracker.latitude, initialTracker.longitude)
        : const LatLng(0, 0);

    final showCard = !widget.isGlobalMap || selectedTrackerId != null;

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // Map View
          Listener(
            onPointerDown: (event) {
              // Cancela o acompanhamento automático assim que o usuário tocar no mapa
              if (_isFollowing) {
                _isFollowing = false;
              }
            },
            child: GoogleMap(
              mapType: _mapType,
              onMapCreated: _onMapCreated,
              initialCameraPosition: CameraPosition(
                target: initialLatLng,
                zoom: 19,
              ),
              scrollGesturesEnabled: true,
              zoomGesturesEnabled: true,
              rotateGesturesEnabled: true,
              tiltGesturesEnabled: true,
              markers: _cameraController.resolveMarkers(_markers.values.toSet()),
              polylines: widget.customPolylines ?? const {},
              zoomControlsEnabled: false,
              myLocationButtonEnabled: false,
              trafficEnabled: _trafficEnabled,
              buildingsEnabled: true,
              compassEnabled: true,
              indoorViewEnabled: true,
              mapToolbarEnabled: true,
              onCameraMoveStarted: () {
                if (kIsWeb) {
                  setState(() {
                    _cameraController.onCameraMoveStarted(_markers.values.toSet());
                  });
                } else {
                  _cameraController.isCameraMoving = true;
                }
                if (!_isProgrammaticScroll && _isFollowing) {
                  _isFollowing = false;
                }
              },
              onCameraIdle: () {
                if (kIsWeb) {
                  setState(() {
                    _cameraController.onCameraIdle(() {
                      if (mounted) setState(() {});
                    });
                  });
                } else {
                  _cameraController.isCameraMoving = false;
                  if (_cameraController.pendingMarkerUpdate) {
                    _cameraController.pendingMarkerUpdate = false;
                    setState(() {});
                  }
                }
              },
              onTap: (latLng) {
                if (widget.isGlobalMap) {
                  ref.read(selectedTrackerIdProvider.notifier).state = null;
                }
              },
            ),
          ),

          // Glassmorphic Gradient Top Overlay
          if (widget.headerOverlay == null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 120,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      FlowTheme.background.withValues(alpha: 0.9),
                      FlowTheme.background.withValues(alpha: 0.5),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          // Back Button (replaces missing app bar)
          if (!widget.hideBackButton)
            Positioned(
              top: MediaQuery.of(context).padding.top + (widget.headerOverlay != null ? 120 : 16),
              left: 16,
              child: GlassContainer(
                borderRadius: BorderRadius.circular(12),
                blurSigma: 10,
                mobileWebBgColor: FlowTheme.surface,
                nativeBgColor: FlowTheme.surface.withValues(alpha: 0.6),
                border: Border.all(color: Colors.white10),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/guardian-center');
                    }
                  },
                ),
              ),
            ),
          if (widget.headerOverlay != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: widget.headerOverlay!,
            ),

          // Floating camera controls (recenter, map type, traffic)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            right: 16,
            bottom: showCard ? 360 : 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Botão de Tipo/Estilo de Mapa
                GlassContainer(
                  borderRadius: BorderRadius.circular(18),
                  blurSigma: 10,
                  mobileWebBgColor: FlowTheme.surface,
                  nativeBgColor: FlowTheme.surface.withValues(alpha: 0.6),
                  border: Border.all(color: Colors.white10),
                  child: FloatingActionButton(
                    heroTag: 'map_type_button',
                    backgroundColor: Colors.transparent,
                    foregroundColor: FlowTheme.textPrimary,
                    elevation: 0,
                    mini: true,
                    hoverColor: FlowTheme.textPrimary.withValues(alpha: 0.1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    onPressed: _showMapTypeSelector,
                    child: const Icon(Icons.layers_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                // Botão de Tráfego
                GlassContainer(
                  borderRadius: BorderRadius.circular(18),
                  blurSigma: 10,
                  mobileWebBgColor: FlowTheme.surface,
                  nativeBgColor: FlowTheme.surface.withValues(alpha: 0.6),
                  border: Border.all(color: Colors.white10),
                  child: FloatingActionButton(
                    heroTag: 'map_traffic_button',
                    backgroundColor: Colors.transparent,
                    foregroundColor: _trafficEnabled ? const Color(0xFF00F0FF) : FlowTheme.textPrimary,
                    elevation: 0,
                    mini: true,
                    hoverColor: FlowTheme.textPrimary.withValues(alpha: 0.1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    onPressed: () {
                      setState(() {
                        _trafficEnabled = !_trafficEnabled;
                      });
                    },
                    child: Icon(
                      Icons.traffic_rounded,
                      color: _trafficEnabled ? const Color(0xFF00F0FF) : Colors.white70,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Botão de Recentrar
                GlassContainer(
                  borderRadius: BorderRadius.circular(18),
                  blurSigma: 10,
                  mobileWebBgColor: FlowTheme.surface,
                  nativeBgColor: FlowTheme.surface.withValues(alpha: 0.6),
                  border: Border.all(color: Colors.white10),
                  child: FloatingActionButton(
                    heroTag: 'map_recenter_button',
                    backgroundColor: Colors.transparent,
                    foregroundColor: _isFollowing ? FlowTheme.accentOrange : FlowTheme.textPrimary,
                    elevation: 0,
                    mini: true,
                    hoverColor: FlowTheme.textPrimary.withValues(alpha: 0.1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    onPressed: () {
                      setState(() {
                        _isFollowing = true;
                      });
                      if (initialTracker != null) {
                        _centerOnTracker(initialTracker);
                      }
                    },
                    child: const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),

          // UI dinâmica que depende do veículo selecionado (Banners e Bottom Panel)
          Consumer(
            builder: (context, ref, child) {
              final currentSelectedId = ref.watch(selectedTrackerIdProvider);
              final trackingVal = widget.overrideTrackers != null
                  ? AsyncValue.data(widget.overrideTrackers!)
                  : ref.watch(mergedTrackingStreamProvider);

              return trackingVal.when(
                skipError: true,
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (trackers) {
                  if (trackers.isEmpty) return const SizedBox.shrink();

                  final selectedTracker = trackers.firstWhere(
                    (t) => t.id == currentSelectedId,
                    orElse: () => trackers.first,
                  );

                  final nowMs = DateTime.now().millisecondsSinceEpoch;
                  final isSignalLost = selectedTracker.lastSeenAt != null &&
                      (nowMs - selectedTracker.lastSeenAt! > 180000) &&
                      selectedTracker.ignition;

                  final showCard = !widget.isGlobalMap || currentSelectedId != null;

                  return Stack(
                    children: [
                      // Banner: Sem coordenadas GPS
                      if (!selectedTracker.hasGpsSignal)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: showCard ? 230 : 32,
                          child: GlassContainer(
                            borderRadius: BorderRadius.circular(14),
                            blurSigma: 10,
                            mobileWebBgColor: const Color(0xFF1A1D24),
                            nativeBgColor: const Color(0xFF6B7280).withValues(alpha: 0.95),
                            border: Border.all(
                              color: const Color(0xFF6B7280).withValues(alpha: 0.5),
                              width: 1.0,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: const Row(
                              children: [
                                Icon(Icons.gps_off_rounded, size: 15, color: Color(0xFF9CA3AF)),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Sem sinal GPS — aguardando primeira posição do rastreador',
                                    style: TextStyle(
                                      color: Color(0xFF9CA3AF),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Banner: Rastreador sem sinal celular (isSignalLost)
                      if (isSignalLost && !selectedTracker.isSleeping && selectedTracker.hasGpsSignal)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: showCard ? 230 : 32,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOut,
                            builder: (ctx, val, child) => Opacity(
                              opacity: val,
                              child: Transform.translate(
                                offset: Offset(0, 12 * (1 - val)),
                                child: child,
                              ),
                            ),
                            child: GlassContainer(
                              borderRadius: BorderRadius.circular(14),
                              blurSigma: 10,
                              mobileWebBgColor: const Color(0xFF3B1E1E),
                              nativeBgColor: const Color(0xFFEF4444).withValues(alpha: 0.15),
                              border: Border.all(
                                color: const Color(0xFFEF4444).withValues(alpha: 0.35),
                                width: 1.0,
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.wifi_off_rounded, size: 15, color: Color(0xFFEF4444)),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Rastreador sem sinal de dados celular — aguardando reconexão',
                                      style: TextStyle(
                                        color: Color(0xFFEF4444),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),



                      // Bottom Details Panel (Screenshot Style Card)
                      if (showCard)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 32,
                          child: _LoginScreenEntrance(
                            key: ValueKey(selectedTracker.id),
                            child: GlassContainer(
                              borderRadius: BorderRadius.circular(20),
                              blurSigma: 15,
                              mobileWebBgColor: const Color(0xFF1E222B),
                              nativeBgColor: const Color(0xFF1E222B).withValues(alpha: 0.55),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.4),
                                  blurRadius: 16,
                                  offset: const Offset(0, 8),
                                )
                              ],
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                              child: AnimatedSize(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeInOut,
                                child: GestureDetector(
                                  onVerticalDragEnd: (details) {
                                    if (details.primaryVelocity! > 50 && !_isMinimized) {
                                      setState(() => _isMinimized = true);
                                    } else if (details.primaryVelocity! < -50 && _isMinimized) {
                                      setState(() => _isMinimized = false);
                                    }
                                  },
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Header
                                      GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _isMinimized = !_isMinimized;
                                          });
                                        },
                                        behavior: HitTestBehavior.opaque,
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            const SizedBox(width: 12),
                                            Flexible(
                                              child: Text(
                                                '${selectedTracker.brand.isNotEmpty ? selectedTracker.brand : 'VW'} ${selectedTracker.vehicleModel.isNotEmpty ? selectedTracker.vehicleModel : 'Gol'} - ${selectedTracker.plate.isNotEmpty ? selectedTracker.plate.toUpperCase() : 'ABC-1234'}',
                                                style: TextStyle(
                                                  color: Colors.white.withValues(alpha: 0.5),
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w400,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Banner: Rastreador em modo descanso (sleeping) — dentro do card
                                      if (selectedTracker.isSleeping) ...[
                                        const SizedBox(height: 10),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(
                                              color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                                              width: 1.0,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.bedtime_rounded, size: 14, color: Color(0xFFF59E0B)),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  selectedTracker.lastSeenAt != null
                                                      ? _formatSleepingBanner(selectedTracker.lastSeenAt!)
                                                      : 'Rastreador em descanso — última posição conhecida',
                                                  style: const TextStyle(
                                                    color: Color(0xFFF59E0B),
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],

                                      if (!_isMinimized) ...[
                                        // Separador horizontal
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                          child: Divider(
                                            color: Colors.white.withValues(alpha: 0.1),
                                            height: 1,
                                            thickness: 1,
                                          ),
                                        ),
                                        
                                        // Grid de informações
                                        SizedBox(
                                          height: 90,
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              // Coluna Velocidade
                                              Expanded(
                                                child: _buildTelemetryCard(
                                                  icon: Icons.speed_rounded,
                                                  label: 'VELOCIDADE',
                                                  accentColor: const Color(0xFF2DE078),
                                                  valueWidget: Text.rich(
                                                    TextSpan(
                                                      children: [
                                                        TextSpan(
                                                          text: isSignalLost ? '--' : '${selectedTracker.speed.toInt()}',
                                                          style: TextStyle(
                                                            fontSize: 20,
                                                            fontWeight: FontWeight.bold,
                                                            color: isSignalLost ? const Color(0xFFEF4444) : const Color(0xFF2DE078),
                                                            shadows: [
                                                              Shadow(
                                                                color: (isSignalLost ? const Color(0xFFEF4444) : const Color(0xFF2DE078)).withValues(alpha: 0.3),
                                                                blurRadius: 8,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        TextSpan(
                                                          text: ' km/h',
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            fontWeight: FontWeight.bold,
                                                            color: isSignalLost ? const Color(0xFFEF4444) : const Color(0xFF2DE078),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              // Coluna Ignição
                                              Expanded(
                                                child: _buildTelemetryCard(
                                                  icon: Icons.key_rounded,
                                                  label: 'IGNIÇÃO',
                                                  accentColor: selectedTracker.ignition ? const Color(0xFF2DE078) : const Color(0xFFFF6B00),
                                                  valueWidget: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Container(
                                                        width: 6,
                                                        height: 6,
                                                        decoration: BoxDecoration(
                                                          shape: BoxShape.circle,
                                                          color: selectedTracker.ignition ? const Color(0xFF2DE078) : const Color(0xFFFF6B00),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: (selectedTracker.ignition ? const Color(0xFF2DE078) : const Color(0xFFFF6B00)).withValues(alpha: 0.6),
                                                              blurRadius: 4,
                                                              spreadRadius: 0.5,
                                                            )
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        selectedTracker.ignition ? 'Ligado' : 'Desligado',
                                                        style: TextStyle(
                                                          fontSize: 14,
                                                          fontWeight: FontWeight.bold,
                                                          color: selectedTracker.ignition ? const Color(0xFF2DE078) : const Color(0xFFFF6B00),
                                                          shadows: [
                                                            Shadow(
                                                              color: (selectedTracker.ignition ? const Color(0xFF2DE078) : const Color(0xFFFF6B00)).withValues(alpha: 0.3),
                                                              blurRadius: 8,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              // Coluna Sinal GPS
                                              Expanded(
                                                child: _buildTelemetryCard(
                                                  icon: Icons.satellite_alt_rounded,
                                                  label: 'SINAL GPS',
                                                  accentColor: isSignalLost ? const Color(0xFFEF4444) : const Color(0xFF00F0FF),
                                                  valueWidget: Column(
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: [
                                                      Text(
                                                        isSignalLost ? 'Sem Sinal' : ((selectedTracker.signalStrength ?? 4) >= 3 ? 'Forte' : ((selectedTracker.signalStrength ?? 4) == 2 ? 'Regular' : ((selectedTracker.signalStrength ?? 4) == 1 ? 'Fraco' : 'Sem Sinal'))),
                                                        style: TextStyle(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.bold,
                                                          color: isSignalLost ? const Color(0xFFEF4444) : const Color(0xFF00F0FF),
                                                          shadows: [
                                                            Shadow(
                                                              color: (isSignalLost ? const Color(0xFFEF4444) : const Color(0xFF00F0FF)).withValues(alpha: 0.3),
                                                              blurRadius: 8,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      SignalBars(signalStrength: isSignalLost ? 0 : (selectedTracker.signalStrength ?? 4)),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        // Botão de Bloqueio/Desbloqueio de Motor
                                        SizedBox(
                                          width: double.infinity,
                                          height: 48,
                                          child: ElevatedButton.icon(
                                            onPressed: _isSending ? null : () => _sendCommand(
                                              selectedTracker,
                                              type: selectedTracker.isBlocked ? 'unblock_engine' : 'block_engine',
                                              label: selectedTracker.isBlocked ? 'Desbloqueio do Motor' : 'Bloqueio do Motor',
                                            ),
                                            icon: _isSending
                                                ? const SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                                                    ),
                                                  )
                                                : Icon(
                                                    selectedTracker.isBlocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                                                    color: Colors.black,
                                                  ),
                                            label: Text(
                                              selectedTracker.isBlocked ? 'DESBLOQUEAR VEÍCULO' : 'BLOQUEAR VEÍCULO',
                                              style: const TextStyle(
                                                color: Colors.black,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                letterSpacing: 1.2,
                                              ),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: selectedTracker.isBlocked ? const Color(0xFF2DE078) : const Color(0xFFFF4C4C),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              elevation: 0,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),


                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

}

// ─────────────────────────────────────────────────────────────────────────────
// SentinelaLogo - Desenha o pino de localização com o "G" em gradiente
// ─────────────────────────────────────────────────────────────────────────────
class SentinelaLogo extends StatelessWidget {
  final double size;
  const SentinelaLogo({super.key, this.size = 28});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _LogoPainter(),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);
    
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF00FFCC), Color(0xFF00A3FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    // Formato de pino de localização
    final path = Path();
    final center = Offset(w / 2, h * 0.4);
    final r = w * 0.35;
    
    path.moveTo(w / 2, h);
    path.cubicTo(
      w * 0.1, h * 0.7,
      w * 0.1, h * 0.4,
      w / 2 - r, h * 0.4,
    );
    path.arcTo(
      Rect.fromCircle(center: center, radius: r),
      math.pi,
      math.pi,
      false,
    );
    path.cubicTo(
      w * 0.9, h * 0.4,
      w * 0.9, h * 0.7,
      w / 2, h,
    );
    path.close();
    canvas.drawPath(path, paint);

    // G interno
    final innerPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF00FFCC), Color(0xFF00A3FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final gPath = Path();
    final innerR = r * 0.6;
    gPath.arcTo(
      Rect.fromCircle(center: center, radius: innerR),
      -math.pi * 0.3,
      -math.pi * 1.4,
      false,
    );
    gPath.lineTo(center.dx + innerR * 0.8, center.dy);
    gPath.lineTo(center.dx, center.dy);

    canvas.drawPath(gPath, innerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─────────────────────────────────────────────────────────────────────────────
// SignalBars - Barras indicadoras de intensidade do sinal GPS
// ─────────────────────────────────────────────────────────────────────────────
class SignalBars extends StatelessWidget {
  final int signalStrength;
  const SignalBars({super.key, required this.signalStrength});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(5, (index) {
        final isLit = index < signalStrength;
        final barHeight = 6.0 + (index * 4.0); // Alturas: 6, 10, 14, 18, 22
        return Container(
          width: 4.0,
          height: barHeight,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(1.5),
            color: isLit ? const Color(0xFF00F0FF) : Colors.white.withValues(alpha: 0.15),
            boxShadow: isLit
                ? [
                    BoxShadow(
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.4),
                      blurRadius: 4,
                      spreadRadius: 0.5,
                    )
                  ]
                : null,
          ),
        );
      }),
    );
  }
}



