import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/convex_client.dart';
import '../config/app_config.dart';
import '../../features/tracking/domain/sentinela_contract.dart';
import 'auth_service.dart';

enum AuthState { initial, authenticated, unauthenticated }

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    return AuthState.initial;
  }

  void login() {
    state = AuthState.authenticated;
    // Dispara a re-checagem do contrato ao logar
    ref.read(clientContractAcceptedProvider.notifier).checkContractStatus();
  }

  void logout() {
    state = AuthState.unauthenticated;
    // Limpa estado do contrato ao deslogar
    ref.read(clientContractAcceptedProvider.notifier).setUnauthenticated();
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

final userContextProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  // Assiste ao usuário atual para invalidar o cache na mudança de conta
  final currentUser = ref.watch(currentUserProvider);
  if (currentUser == null) {
    return null;
  }

  try {
    final convex = ref.watch(convexClientProvider);
    final config = ref.watch(appConfigProvider);
    final queryPath = config.flavor == Flavor.grillflow
        ? 'grill:getUserContext'
        : 'api:getUserContext';
    final contextData = await convex.query(queryPath, <String, dynamic>{});
    final contextMap = contextData as Map<String, dynamic>?;

    if (contextMap != null) {
      final hasOrg = contextMap['organization'] != null;
      Future.microtask(() {
        // GrillFlow não usa onboarding de workspace do Barber — só confirma quando há org
        if (config.flavor == Flavor.grillflow) {
          if (hasOrg) {
            ref.read(hasWorkspaceProvider.notifier).state = true;
          }
        } else {
          ref.read(hasWorkspaceProvider.notifier).state = hasOrg;
        }
      });
    }

    return contextMap;
  } catch (e) {
    print("Erro ao buscar contexto do usuário: $e");
    return null;
  }
});

// ─────────────────────────────────────────────────────────────────────────────
// Provedor de Status do Contrato — Sentinela GPS
// ─────────────────────────────────────────────────────────────────────────────

final clientContractAcceptedProvider = StateNotifierProvider<ContractAcceptedNotifier, AsyncValue<bool>>((ref) {
  // Assiste ao estado de autenticação e usuário atual para reavaliar o contrato reativamente ao mudar de conta ou logar/deslogar
  ref.watch(authStateProvider);
  ref.watch(currentUserProvider);
  return ContractAcceptedNotifier(ref);
});


class ContractAcceptedNotifier extends StateNotifier<AsyncValue<bool>> {
  final Ref ref;

  ContractAcceptedNotifier(this.ref) : super(const AsyncValue.loading()) {
    checkContractStatus();
  }

  Future<void> checkContractStatus() async {
    final isAuth = ref.read(authStateProvider);
    if (!isAuth) {
      state = const AsyncValue.data(false);
      return;
    }

    final config = ref.read(appConfigProvider);
    if (config.flavor != Flavor.tracker) {
      state = const AsyncValue.data(true);
      return;
    }

    // 1. Carrega do cache rápido para resiliência local
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final localAccepted = prefs.getBool('tracker_contract_accepted') ?? false;
      if (localAccepted) {
        state = const AsyncValue.data(true);
      }
    } catch (_) {}

    // 2. Consulta o servidor para validar em tempo real
    try {
      final convex = ref.read(convexClientProvider);
      final clientData = await convex.query("gt_clients:getLoggedClient", <String, dynamic>{});

      if (clientData != null) {
        final Map<String, dynamic> clientMap = Map<String, dynamic>.from(clientData as Map);
        final contractAcceptedAt = clientMap['contractAcceptedAt'];
        final acceptedVersion = clientMap['contractVersion'] as String?;
        final isAccepted = contractAcceptedAt != null &&
            acceptedVersion == SentinelaContract.version;

        if (prefs != null) {
          await prefs.setBool('tracker_contract_accepted', isAccepted);
        }
        state = AsyncValue.data(isAccepted);
      } else {
        state = const AsyncValue.data(false);
      }
    } catch (e) {
      print("Erro ao buscar status do contrato no servidor: $e");
      // Mantém o estado local se ele já for verdadeiro
      if (state.value != true) {
        state = AsyncValue.error(e, StackTrace.current);
      }
    }
  }

  Future<bool> acceptContract(String version, String? document) async {
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation("gt_clients:acceptContract", {
        'version': version,
        'contractTextHash': SentinelaContract.canonicalTextHash,
        if (document != null && document.trim().isNotEmpty) 'document': document,
      });

      if (result != null) {
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('tracker_contract_accepted', true);
        } catch (_) {}
        
        state = const AsyncValue.data(true);
        return true;
      }
      return false;
    } catch (e) {
      print("Erro ao assinar contrato: $e");
      return false;
    }
  }

  void setUnauthenticated() {
    try {
      SharedPreferences.getInstance().then((prefs) {
        prefs.remove('tracker_contract_accepted');
      });
    } catch (_) {}
    state = const AsyncValue.data(false);
  }
}
