import 'dart:async';
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/auth_provider.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'pipeline_provider.dart';

// ────────────────────────────────────────────────────────────────────
// Modelos do Motor de Chatbot FitFlow
// ────────────────────────────────────────────────────────────────────

enum _FitbotInputType {
  text,
  choice,
  multipleChoice,
  photo,
}

class _FitbotOption {
  final String value;
  final String label;
  final String? subtitle;
  final IconData? icon;
  final Color? color;

  const _FitbotOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.color,
  });
}

class _FitbotStep {
  final String key;
  final String question;
  final String? hint;
  final _FitbotInputType inputType;
  final List<_FitbotOption> Function(Map<String, dynamic> data)? optionsBuilder;
  final String? Function(String value, Map<String, dynamic> data)? validator;
  final bool Function(Map<String, dynamic> data)? condition;
  final bool isOptional;

  const _FitbotStep({
    required this.key,
    required this.question,
    this.hint,
    required this.inputType,
    this.optionsBuilder,
    this.validator,
    this.condition,
    this.isOptional = false,
  });
}

class _FitbotMessage {
  final String id;
  final bool isBot;
  final String text;
  final DateTime time;
  final Widget? customWidget;

  _FitbotMessage({
    required this.id,
    required this.isBot,
    required this.text,
    DateTime? time,
    this.customWidget,
  }) : time = time ?? DateTime.now();
}

// ────────────────────────────────────────────────────────────────────
// Janela Modal / Bottom Sheet do Chatbot
// ────────────────────────────────────────────────────────────────────

/// Função pública para abrir o Chatbot FitFlow a partir de qualquer ponto do app
Future<void> abrirFitflowBot(
  BuildContext context, {
  String fluxo = 'cadastrar_membro',
  Map<String, dynamic>? initialData,
}) {
  final isDesktop = MediaQuery.sizeOf(context).width >= 800;

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar FitBot',
    barrierColor: isDesktop ? Colors.black38 : Colors.black87,
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (ctx, anim1, anim2) {
      return _JanelaFitflowBot(
        isDesktop: isDesktop,
        child: FitflowBotChatWidget(
          fluxo: fluxo,
          initialData: initialData,
        ),
      );
    },
    transitionBuilder: (ctx, anim, _, child) {
      final curve = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curve,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curve),
          alignment: Alignment.bottomRight,
          child: child,
        ),
      );
    },
  );
}

class _JanelaFitflowBot extends StatelessWidget {
  final bool isDesktop;
  final Widget child;

  const _JanelaFitflowBot({
    required this.isDesktop,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!isDesktop) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0C10),
        body: SafeArea(child: child),
      );
    }

    final size = MediaQuery.sizeOf(context);
    final width = (size.width - 40).clamp(420.0, 520.0);
    final height = (size.height - 40).clamp(520.0, 780.0);

    return Stack(
      children: [
        Positioned(
          right: 24,
          bottom: 24,
          width: width,
          height: height,
          child: Material(
            color: const Color(0xFF0E131F),
            elevation: 28,
            shadowColor: Colors.black.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFF10B981).withValues(alpha: 0.35),
                  width: 1.5,
                ),
              ),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────
// Widget Principal do Chatbot FitFlow
// ────────────────────────────────────────────────────────────────────

class FitflowBotChatWidget extends ConsumerStatefulWidget {
  final String fluxo;
  final Map<String, dynamic>? initialData;

  const FitflowBotChatWidget({
    super.key,
    this.fluxo = 'cadastrar_membro',
    this.initialData,
  });

  @override
  ConsumerState<FitflowBotChatWidget> createState() => _FitflowBotChatWidgetState();
}

class _FitflowBotChatWidgetState extends ConsumerState<FitflowBotChatWidget> {
  static final List<_FitbotMessage> _sessionHistory = [];

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  final List<_FitbotMessage> _messages = [];
  final Map<String, dynamic> _formData = {};
  final Set<String> _selectedMultiple = {};
  final List<int> _visitedIndices = [];

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  bool _isReviewing = false;
  bool _isCompleted = false;
  bool _isHomeMenu = false;
  String? _editingSingleStepKey;

  int _currentStepIndex = -1;

  late String _activeFluxo;
  List<String> _ctModalities = [];
  List<dynamic> _instructors = [];

  // Listas de apoio carregadas da academia
  List<dynamic> _plans = [];
  List<dynamic> _categories = [];

  // Definição dos passos do fluxo de cadastro
  late List<_FitbotStep> _steps;

  @override
  void initState() {
    super.initState();
    _activeFluxo = widget.fluxo;
    if (_activeFluxo != 'cadastrar_turma' &&
        _activeFluxo != 'cadastrar_membro' &&
        _activeFluxo != 'cadastrar_lead' &&
        _activeFluxo != 'inicio') {
      _activeFluxo = 'cadastrar_membro';
    }

    if (widget.initialData != null) {
      _formData.addAll(widget.initialData!);
    }
    _initSteps();
    _loadMetadata();
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 140,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutQuad,
        );
      }
    });
  }

  void _openHomeMenu() {
    setState(() {
      _isHomeMenu = true;
      _isReviewing = false;
      _isCompleted = false;
      _editingSingleStepKey = null;
      _currentStepIndex = -1;
      _visitedIndices.clear();
      _textController.clear();
    });
    _addBotMessage(
      'Olá! Sou o **FitBot** 🤖, seu assistente inteligente no FitFlow.\n\n'
      'O que vamos realizar agora no seu Centro de Treinamento? Escolha uma das opções abaixo ou digite seu comando livremente:',
    );
  }

  void _restartChat() {
    setState(() {
      _messages.clear();
      _sessionHistory.clear();
      _formData.clear();
      _selectedMultiple.clear();
      _visitedIndices.clear();
      _editingSingleStepKey = null;
      _isReviewing = false;
      _isCompleted = false;
      _isSaving = false;
      _currentStepIndex = -1;
      _textController.clear();
    });
    _openHomeMenu();
  }

  void _voltarPasso() {
    if (_visitedIndices.length <= 1) return;
    _visitedIndices.removeLast(); // Remove o índice atual
    final prevIndex = _visitedIndices.last;
    setState(() {
      _currentStepIndex = prevIndex;
      _isReviewing = false;
      _isCompleted = false;
      _selectedMultiple.clear();
      _textController.clear();
    });

    final prevStep = _steps[prevIndex];
    _addBotMessage('Voltando para a pergunta anterior:\n\n${prevStep.question}');
  }

  void _switchFluxo(String novoFluxo) {
    setState(() {
      _isHomeMenu = false;
      _activeFluxo = novoFluxo;
      _formData.clear();
      if (widget.initialData != null) {
        _formData.addAll(widget.initialData!);
      }
      _currentStepIndex = -1;
      _visitedIndices.clear();
      _editingSingleStepKey = null;
      _isReviewing = false;
      _isCompleted = false;
      _isSaving = false;
      _selectedMultiple.clear();
      _textController.clear();
      _initSteps();
    });
    _advanceNextStep();
  }

  void _initSteps() {
    if (_activeFluxo == 'cadastrar_turma') {
      _steps = _getClassSteps();
    } else if (_activeFluxo == 'cadastrar_lead') {
      _steps = _getLeadSteps();
    } else if (_activeFluxo == 'cadastrar_evento') {
      _steps = _getEventSteps();
    } else {
      _steps = _getMemberSteps();
    }
  }

  List<_FitbotStep> _getMemberSteps() {
    return [
      // 1. Nome completo
      _FitbotStep(
        key: 'name',
        question: 'Olá! Sou o **FitBot** 🤖, assistente oficial de matrículas do FitFlow.\n\nPara começar, qual é o **Nome Completo** do novo membro?',
        hint: 'Ex: Carlos Eduardo de Souza',
        inputType: _FitbotInputType.text,
        validator: (val, data) {
          final trimmed = val.trim();
          if (trimmed.length < 3) return 'O nome deve ter no mínimo 3 caracteres.';
          final words = trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
          if (words.length < 2) return 'Por favor, informe nome e sobrenome completo.';
          return null;
        },
      ),

      // 2. Número WhatsApp
      _FitbotStep(
        key: 'whatsapp',
        question: 'Qual é o número de **WhatsApp** com DDD para contato e envio do acesso?',
        hint: 'Ex: (11) 98765-4321 ou 11987654321 (opcional)',
        inputType: _FitbotInputType.text,
        isOptional: true,
        validator: (val, data) {
          final trimmed = val.trim();
          if (trimmed.isEmpty || trimmed.toLowerCase() == 'pular') return null;
          final clean = trimmed.replaceAll(RegExp(r'\D'), '');
          if (clean.length < 10 || clean.length > 11) {
            return 'Informe um telefone válido com DDD (10 ou 11 dígitos numéricos) ou clique em Pular.';
          }
          return null;
        },
      ),

      // 3. Data de Nascimento
      _FitbotStep(
        key: 'birthDate',
        question: 'Qual a **Data de Nascimento** do membro?',
        hint: 'Formato: DD/MM/AAAA (Ex: 15/08/1996)',
        inputType: _FitbotInputType.text,
        validator: (val, data) {
          final regex = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$');
          final match = regex.firstMatch(val.trim());
          if (match == null) return 'Use o formato DD/MM/AAAA (ex: 20/05/1998).';
          final d = int.tryParse(match.group(1)!);
          final m = int.tryParse(match.group(2)!);
          final y = int.tryParse(match.group(3)!);
          if (d == null || m == null || y == null) return 'Data inválida.';
          if (m < 1 || m > 12) return 'Mês inválido (1 a 12).';
          if (d < 1 || d > 31) return 'Dia inválido (1 a 31).';
          if (y < 1920 || y > DateTime.now().year) return 'Ano de nascimento inválido.';
          return null;
        },
      ),

      // 4. Tipo de Acesso
      _FitbotStep(
        key: 'role',
        question: 'Qual será o **Tipo de Acesso** deste membro no FitFlow?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(
            value: 'student',
            label: '🏋️ Aluno',
            subtitle: 'Acesso ao app de treinos, check-in e pagamentos',
            color: Color(0xFF10B981),
          ),
          _FitbotOption(
            value: 'instructor',
            label: '🥋 Instrutor / Professor',
            subtitle: 'Gerencia turmas, presença e alunos da grade',
            color: Color(0xFF8B5CF6),
          ),
          _FitbotOption(
            value: 'admin',
            label: '🛡️ Administrador',
            subtitle: 'Acesso total de gestão da unidade',
            color: Color(0xFFF59E0B),
          ),
        ],
      ),

      // 5. Foto de Perfil
      _FitbotStep(
        key: 'photo',
        question: 'Deseja adicionar uma **Foto de Perfil** agora para reconhecimento facial e carteirinha digital?',
        inputType: _FitbotInputType.photo,
        isOptional: true,
      ),

      // 6. Plano da Academia
      _FitbotStep(
        key: 'plan',
        question: 'Selecione o **Plano da Academia** que será atribuído ao aluno:',
        inputType: _FitbotInputType.choice,
        condition: (data) => data['role'] == 'student' && data['isPartnership'] != true,
        optionsBuilder: (data) {
          final options = <_FitbotOption>[];
          for (final plan in _plans) {
            final id = plan['_id']?.toString() ?? plan['id']?.toString() ?? '';
            final name = plan['name']?.toString() ?? 'Plano';
            final amount = (plan['amount'] as num?)?.toDouble() ??
                ((plan['price_cents'] as num?)?.toDouble() ?? 0.0) / 100.0;
            options.add(
              _FitbotOption(
                value: id,
                label: name,
                subtitle: 'R\$ ${amount.toStringAsFixed(2)} / mês',
                icon: CupertinoIcons.creditcard_fill,
                color: const Color(0xFF10B981),
              ),
            );
          }
          options.add(
            const _FitbotOption(
              value: 'sem_plano',
              label: 'Sem plano vinculado por enquanto',
              subtitle: 'Definir plano posteriormente ou cortesia',
              icon: CupertinoIcons.slash_circle,
              color: Colors.white54,
            ),
          );
          return options;
        },
      ),

      // 7. Turmas e Horários
      _FitbotStep(
        key: 'categories',
        question: 'Em quais **Turmas ou Horários** o aluno irá treinar? (Selecione uma ou mais)',
        inputType: _FitbotInputType.multipleChoice,
        isOptional: true,
        optionsBuilder: (data) {
          final options = <_FitbotOption>[];
          for (final cat in _categories) {
            final id = cat['_id']?.toString() ?? cat['id']?.toString() ?? '';
            final name = cat['name']?.toString() ?? 'Turma';
            final time = cat['time']?.toString() ?? '';
            options.add(
              _FitbotOption(
                value: id,
                label: name,
                subtitle: time.isNotEmpty ? 'Horário: $time' : null,
                icon: CupertinoIcons.person_3_fill,
                color: const Color(0xFF06B6D4),
              ),
            );
          }
          return options;
        },
      ),

      // 8. Data de Vencimento
      _FitbotStep(
        key: 'dueDay',
        question: 'Qual será o melhor **Dia de Vencimento** da mensalidade?',
        hint: 'Digite um número de 1 a 28',
        inputType: _FitbotInputType.choice,
        condition: (data) => data['role'] == 'student' && data['plan'] != 'sem_plano',
        optionsBuilder: (data) => const [
          _FitbotOption(value: '5', label: 'Dia 05', color: Color(0xFF10B981)),
          _FitbotOption(value: '10', label: 'Dia 10 (Mais comum)', color: Color(0xFF10B981)),
          _FitbotOption(value: '15', label: 'Dia 15', color: Color(0xFF10B981)),
          _FitbotOption(value: '20', label: 'Dia 20', color: Color(0xFF10B981)),
          _FitbotOption(value: '25', label: 'Dia 25', color: Color(0xFF10B981)),
        ],
        validator: (val, data) {
          final n = int.tryParse(val.trim());
          if (n == null || n < 1 || n > 28) {
            return 'O dia de vencimento deve estar entre 1 e 28.';
          }
          return null;
        },
      ),

      // 9. Desconto
      _FitbotStep(
        key: 'discount',
        question: 'Haverá algum **Desconto Recorrente** na mensalidade?',
        hint: 'Ex: 0, 15, 25.00...',
        inputType: _FitbotInputType.choice,
        condition: (data) => data['role'] == 'student' && data['plan'] != 'sem_plano',
        optionsBuilder: (data) => const [
          _FitbotOption(value: '0', label: 'Sem Desconto (R\$ 0,00)', color: Colors.white70),
          _FitbotOption(value: '10', label: 'R\$ 10,00 de Desconto', color: Color(0xFFF59E0B)),
          _FitbotOption(value: '20', label: 'R\$ 20,00 de Desconto', color: Color(0xFFF59E0B)),
          _FitbotOption(value: '30', label: 'R\$ 30,00 de Desconto', color: Color(0xFFF59E0B)),
        ],
        validator: (val, data) {
          final n = double.tryParse(val.trim().replaceAll(',', '.'));
          if (n == null || n < 0) return 'Informe um valor válido de desconto.';
          return null;
        },
      ),

      // 10. Se é parceria
      _FitbotStep(
        key: 'isPartnership',
        question: 'Esta matrícula é uma **Parceria / Permuta / Atleta Patrocinado**?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(
            value: 'false',
            label: '❌ Não, aluno pagante regular',
            subtitle: 'Cobrança padrão de mensalidade',
            color: Color(0xFF10B981),
          ),
          _FitbotOption(
            value: 'true',
            label: '🤝 Sim, é Parceria / Permuta',
            subtitle: 'Isenção de mensalidade vinculada a contrato de parceria',
            color: Color(0xFF8B5CF6),
          ),
        ],
      ),
    ];
  }

  List<_FitbotStep> _getClassSteps() {
    return [
      // 1. Modalidade da Turma
      _FitbotStep(
        key: 'class_modality',
        question: 'Olá! Sou o **FitBot** 🥋, assistente do FitFlow.\n\nVamos cadastrar uma **Nova Turma** para a grade do seu CT!\n\nQual é a **Modalidade** principal desta turma?',
        hint: 'Ex: Muay Thai, Jiu-Jitsu, Boxe...',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) {
          final Set<String> allMods = {
            ..._ctModalities,
            'Jiu-Jitsu',
            'Muay Thai',
            'Boxe',
            'Cross Training',
            'Funcional',
            'Judô',
            'Wrestling',
            'Kickboxing',
          };
          return allMods.take(8).map((mod) {
            return _FitbotOption(
              value: mod,
              label: mod,
              icon: Icons.fitness_center_rounded,
              color: const Color(0xFF10B981),
            );
          }).toList();
        },
        validator: (val, data) {
          if (val.trim().isEmpty) return 'Informe ou selecione a modalidade da turma.';
          return null;
        },
      ),

      // 2. Dias da Semana
      _FitbotStep(
        key: 'class_days',
        question: 'Em quais **dias da semana** acontecerão as aulas desta turma?\n\n*Marque os dias desejados e clique em Continuar.*',
        inputType: _FitbotInputType.multipleChoice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: '1', label: 'Segunda-feira'),
          _FitbotOption(value: '2', label: 'Terça-feira'),
          _FitbotOption(value: '3', label: 'Quarta-feira'),
          _FitbotOption(value: '4', label: 'Quinta-feira'),
          _FitbotOption(value: '5', label: 'Sexta-feira'),
          _FitbotOption(value: '6', label: 'Sábado'),
          _FitbotOption(value: '7', label: 'Domingo'),
        ],
        validator: (val, data) {
          final list = data['class_days'];
          if (list == null || (list is List && list.isEmpty)) {
            return 'Selecione pelo menos um dia da semana para a turma.';
          }
          return null;
        },
      ),

      // 3. Horário de Início
      _FitbotStep(
        key: 'class_startTime',
        question: 'Qual é o **Horário de Início** da aula?\n\nDigite o horário no formato `HH:mm` (ex: `07:00`, `18:30`, `19:00`, `20:00`).',
        hint: 'Ex: 19:00',
        inputType: _FitbotInputType.text,
        validator: (val, data) {
          final match = RegExp(r'^([01]?[0-9]|2[0-3]):[0-5][0-9]$').hasMatch(val.trim());
          if (!match) return 'Horário inválido. Digite no formato HH:mm (ex: 19:00).';
          return null;
        },
      ),

      // 4. Horário de Término
      _FitbotStep(
        key: 'class_endTime',
        question: 'Qual é o **Horário de Término** da aula?\n\nDigite no formato `HH:mm` (ex: `08:00`, `19:30`, `20:00`, `21:00`).',
        hint: 'Ex: 20:00',
        inputType: _FitbotInputType.text,
        validator: (val, data) {
          final match = RegExp(r'^([01]?[0-9]|2[0-3]):[0-5][0-9]$').hasMatch(val.trim());
          if (!match) return 'Horário inválido. Digite no formato HH:mm (ex: 20:00).';
          return null;
        },
      ),

      // 5. Nome da Turma
      _FitbotStep(
        key: 'class_name',
        question: 'Como deseja chamar esta turma?\n\nVocê pode escolher a sugestão padronizada gerada ou digitar o nome que preferir:',
        hint: 'Ex: Muay Thai Noturno / Jiu-Jitsu Kids',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) {
          final mod = data['class_modality']?.toString() ?? 'Turma';
          final start = data['class_startTime']?.toString() ?? '';
          final suggested = start.isNotEmpty ? '$mod - $start' : mod;
          return [
            _FitbotOption(
              value: suggested,
              label: '✨ Usar Sugestão: $suggested',
              subtitle: 'Nome inteligente com modalidade e horário',
              icon: Icons.auto_awesome,
              color: const Color(0xFF10B981),
            ),
          ];
        },
      ),

      // 6. Instrutor / Professor
      _FitbotStep(
        key: 'class_instructor',
        question: 'Quem será o **Instrutor / Professor** responsável pela turma?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) {
          final List<_FitbotOption> opts = [];
          for (final inst in _instructors) {
            final id = (inst['_id'] ?? inst['id'])?.toString();
            final name = inst['name']?.toString() ?? 'Instrutor';
            if (id != null) {
              opts.add(
                _FitbotOption(
                  value: id,
                  label: name,
                  subtitle: inst['email']?.toString() ?? 'Professor do CT',
                  icon: Icons.person_pin_rounded,
                  color: const Color(0xFF06B6D4),
                ),
              );
            }
          }
          opts.add(
            const _FitbotOption(
              value: 'none',
              label: '👤 Sem instrutor definido agora',
              subtitle: 'Pode atribuir um professor depois na grade',
              color: Colors.white38,
            ),
          );
          return opts;
        },
      ),

      // 7. Capacidade de Alunos
      _FitbotStep(
        key: 'class_maxStudents',
        question: 'Qual é o **limite de capacidade de alunos** para esta turma?',
        hint: 'Ex: 20',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(
            value: '15',
            label: '15 alunos',
            subtitle: 'Turma reduzida / Foco técnico',
            icon: Icons.groups_rounded,
          ),
          _FitbotOption(
            value: '20',
            label: '20 alunos (Recomendado)',
            subtitle: 'Capacidade média padrão de tatame/sala',
            icon: Icons.groups_rounded,
            color: Color(0xFF10B981),
          ),
          _FitbotOption(
            value: '30',
            label: '30 alunos',
            subtitle: 'Turma grande / Espaço amplo',
            icon: Icons.groups_rounded,
          ),
          _FitbotOption(
            value: '0',
            label: 'Sem limite rígido',
            subtitle: 'Turma aberta sem trava de vagas',
            icon: Icons.all_inclusive_rounded,
          ),
        ],
      ),

      // 8. Nível de Graduação / Experiência
      _FitbotStep(
        key: 'class_level',
        question: 'Qual é o **nível de experiência** recomendado para esta turma?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: 'Todos os Níveis', label: '🥋 Todos os Níveis', subtitle: 'Aberto para iniciantes até avançados'),
          _FitbotOption(value: 'Iniciante', label: '🌱 Iniciante / Fundamentos', subtitle: 'Introdução técnica e básicos'),
          _FitbotOption(value: 'Intermediário', label: '⚡ Intermediário', subtitle: 'Alunos com base consolidada'),
          _FitbotOption(value: 'Avançado', label: '🔥 Avançado', subtitle: 'Treino de alta intensidade'),
          _FitbotOption(value: 'Competição', label: '🏆 Competição / Atletas', subtitle: 'Foco exclusivo em torneios'),
        ],
      ),

      // 9. Público-Alvo e Gênero
      _FitbotStep(
        key: 'class_audience',
        question: 'Qual é o **público da turma**?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: 'Adulto', label: '👥 Geral / Adulto (Misto)', subtitle: 'Homens e mulheres a partir de 18 anos'),
          _FitbotOption(value: 'Kids', label: '🧒 Kids / Infantil (4 a 11 anos)', subtitle: 'Metodologia lúdica infantil'),
          _FitbotOption(value: 'Juvenil', label: '👦 Juvenil / Teens (12 a 17 anos)', subtitle: 'Fase de transição jovem'),
          _FitbotOption(value: 'Feminino', label: '🌸 Exclusivo Feminino', subtitle: 'Turma dedicada para mulheres'),
          _FitbotOption(value: 'Master', label: '👑 Master (40+)', subtitle: 'Turma voltada para veteranos'),
        ],
      ),
    ];
  }

  List<_FitbotStep> _getLeadSteps() {
    return [
      // 1. Nome completo do Lead
      _FitbotStep(
        key: 'lead_name',
        question: 'Olá! Sou o **FitBot** 🎯, assistente comercial do FitFlow.\n\nVamos cadastrar uma **Nova Oportunidade / Lead** no funil de vendas do seu CT!\n\nPara começar, qual é o **Nome Completo** do lead?',
        hint: 'Ex: Leonardo Silva ou Marina Duarte',
        inputType: _FitbotInputType.text,
        validator: (val, data) {
          final trimmed = val.trim();
          if (trimmed.length < 3) return 'O nome deve ter no mínimo 3 caracteres.';
          return null;
        },
      ),

      // 2. Telefone / WhatsApp com DDD
      _FitbotStep(
        key: 'lead_phone',
        question: 'Qual é o número de **WhatsApp** com DDD para contato e acompanhamento do lead?',
        hint: 'Ex: (11) 98765-4321 ou 11987654321',
        inputType: _FitbotInputType.text,
        validator: (val, data) {
          final clean = val.replaceAll(RegExp(r'\D'), '');
          if (clean.length < 10 || clean.length > 11) {
            return 'Informe um telefone válido com DDD (10 ou 11 dígitos).';
          }
          return null;
        },
      ),

      // 3. Origem / Canal de Aquisição
      _FitbotStep(
        key: 'lead_origin',
        question: 'Por qual **Canal ou Origem** esse lead conheceu o seu CT?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: 'WhatsApp', label: '📱 WhatsApp (Mensagem Direta)', subtitle: 'Chegou enviando mensagem no número oficial', color: Color(0xFF25D366)),
          _FitbotOption(value: 'Instagram', label: '📸 Instagram (Direct / Stories / Bio)', subtitle: 'Veio pelo perfil ou campanhas da rede', color: Color(0xFFE1306C)),
          _FitbotOption(value: 'Google', label: '🔍 Google (Busca / Maps)', subtitle: 'Pesquisou CT / Academia na região', color: Color(0xFF4285F4)),
          _FitbotOption(value: 'Indicação', label: '🤝 Indicação de Aluno / Amigo', subtitle: 'Recomendação de membro ativo', color: Color(0xFFF59E0B)),
          _FitbotOption(value: 'Presencial', label: '🏬 Visita Presencial / Balcão', subtitle: 'Passou na frente e entrou para conhecer', color: Color(0xFF10B981)),
          _FitbotOption(value: 'Anúncios', label: '📢 Anúncios / Tráfego Pago', subtitle: 'Campanhas de captação e captação ativa', color: Color(0xFF8B5CF6)),
        ],
      ),

      // 4. Modalidade de Interesse
      _FitbotStep(
        key: 'lead_modality',
        question: 'Qual é a **Modalidade de Interesse** principal deste lead?',
        hint: 'Ex: Jiu-Jitsu, Muay Thai, Boxe...',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) {
          final Set<String> allMods = {
            ..._ctModalities,
            'Jiu-Jitsu',
            'Muay Thai',
            'Boxe',
            'Cross Training',
            'Funcional',
            'Judô',
            'Wrestling',
            'Kickboxing',
          };
          return allMods.take(8).map((mod) {
            return _FitbotOption(
              value: mod,
              label: mod,
              icon: Icons.sports_martial_arts_rounded,
              color: const Color(0xFF10B981),
            );
          }).toList();
        },
        validator: (val, data) {
          if (val.trim().isEmpty) return 'Informe a modalidade de interesse.';
          return null;
        },
      ),

      // 5. Valor Estimado Mensal do Plano
      _FitbotStep(
        key: 'lead_value',
        question: 'Qual é o **Ticket / Valor Mensal Estimado** da oportunidade?',
        hint: 'Ex: 199',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: '160', label: '💵 R\$ 160 / mês', subtitle: 'Plano Básico / 2x por semana'),
          _FitbotOption(value: '180', label: '💵 R\$ 180 / mês', subtitle: 'Plano Padrão / 3x por semana'),
          _FitbotOption(value: '199', label: '⭐ R\$ 199 / mês', subtitle: 'Plano Livre / Mais popular', color: Color(0xFF10B981)),
          _FitbotOption(value: '220', label: '💎 R\$ 220 / mês', subtitle: 'Plano Gold / Multi-modalidades'),
          _FitbotOption(value: '250', label: '👑 R\$ 250 / mês', subtitle: 'Plano Premium / VIP'),
        ],
      ),

      // 6. Estágio Inicial no Funil
      _FitbotStep(
        key: 'lead_stage',
        question: 'Em qual **Estágio do Funil** este lead deve entrar?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(
            value: 'new',
            label: '📥 Novos Contatos',
            subtitle: 'Chegou agora, aguardando primeiro contato',
            color: Color(0xFF06B6D4),
          ),
          _FitbotOption(
            value: 'qualifying',
            label: '💬 Em Atendimento',
            subtitle: 'Em conversa ativa entendendo objetivos',
            color: Color(0xFF8B5CF6),
          ),
          _FitbotOption(
            value: 'trial',
            label: '🥋 Aula Experimental Agendada',
            subtitle: 'Já tem data ou interesse em treinar experimental',
            color: Color(0xFFF59E0B),
          ),
          _FitbotOption(
            value: 'proposal',
            label: '📄 Proposta / Negociação',
            subtitle: 'Já treinou ou está avaliando o plano para fechar',
            color: Color(0xFF6366F1),
          ),
        ],
      ),

      // 7. Data da Aula Experimental
      _FitbotStep(
        key: 'lead_trialDate',
        question: 'Deseja agendar a **Aula Experimental** para este lead agora?\n\n*Escolha uma opção ou digite a data e horário (ex: Hoje às 19h30, Amanhã às 18h):*',
        hint: 'Ex: Amanhã às 19:00',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: 'Hoje às 19:00', label: '⏰ Hoje às 19:00'),
          _FitbotOption(value: 'Amanhã às 18:30', label: '⏰ Amanhã às 18:30'),
          _FitbotOption(value: 'Amanhã às 19:30', label: '⏰ Amanhã às 19:30'),
          _FitbotOption(value: 'Sábado às 10:00', label: '⏰ Sábado às 10:00'),
          _FitbotOption(value: 'none', label: '⏩ Definir depois / Sem data agendada', subtitle: 'Deixar para agendar durante o atendimento'),
        ],
      ),

      // 8. Observações & Necessidades
      _FitbotStep(
        key: 'lead_notes',
        question: 'Deseja adicionar alguma **Observação** importante sobre este lead?\n\n*(Objetivo principal, lesões, preferências de horário, indicação...)*',
        hint: 'Ex: Quer treinar à noite, focar em perda de peso',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: 'none', label: '⏩ Pular / Sem observações no momento'),
          _FitbotOption(value: 'Foco em emagrecimento e condicionamento físico.', label: '🏃 Foco em Emagrecimento'),
          _FitbotOption(value: 'Interesse em defesa pessoal e disciplina.', label: '🥋 Foco em Defesa Pessoal'),
          _FitbotOption(value: 'Iniciante absoluto, nunca praticou artes marciais.', label: '🌱 Iniciante Absoluto'),
          _FitbotOption(value: 'Já treinou antes e busca retomar a rotina de treinos.', label: '🔄 Retorno aos Treinos'),
        ],
      ),
    ];
  }

  List<_FitbotStep> _getEventSteps() {
    final now = DateTime.now();
    int daysUntilSaturday = (DateTime.saturday - now.weekday) % 7;
    if (daysUntilSaturday <= 0) daysUntilSaturday += 7;
    final nextSat = now.add(Duration(days: daysUntilSaturday));
    final nextSun = nextSat.add(const Duration(days: 1));
    final in15Days = now.add(const Duration(days: 15));
    final in30Days = now.add(const Duration(days: 30));

    String fmtDate(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    final satStr = fmtDate(nextSat);
    final sunStr = fmtDate(nextSun);
    final in15Str = fmtDate(in15Days);
    final in30Str = fmtDate(in30Days);

    return [
      // 1. Tipo do Evento
      _FitbotStep(
        key: 'event_type',
        question: 'Excelente! Vamos criar um **Novo Evento** para o seu CT 🏆.\n\nQual é a modalidade ou tipo deste evento?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(
            value: 'graduation',
            label: '🥋 Graduação / Troca de Faixas',
            subtitle: 'Exame de graduação, graus e certificados',
            color: Color(0xFFFF6D00),
            icon: Icons.military_tech_outlined,
          ),
          _FitbotOption(
            value: 'tournament',
            label: '🏆 Campeonato / Torneio',
            subtitle: 'Competição com chaves, lutas e medalhas',
            color: Color(0xFFFFC107),
            icon: Icons.emoji_events_outlined,
          ),
          _FitbotOption(
            value: 'seminar',
            label: '🎓 Seminário / Workshop',
            subtitle: 'Aulão técnico especial ou convidado',
            color: Color(0xFF64B5F6),
            icon: Icons.school_outlined,
          ),
          _FitbotOption(
            value: 'other',
            label: '💥 Aulão Especial / Social',
            subtitle: 'Aulão solidário, comemoração ou treino livre',
            color: Color(0xFF10B981),
            icon: Icons.celebration_outlined,
          ),
        ],
      ),

      // 2. Título Oficial do Evento
      _FitbotStep(
        key: 'event_title',
        question: 'Qual é o **Nome ou Título Oficial** do evento?',
        hint: 'Ex: Exame de Faixas Verão 2026',
        inputType: _FitbotInputType.text,
        validator: (val, data) {
          final trimmed = val.trim();
          if (trimmed.length < 3) return 'O título do evento deve ter no mínimo 3 caracteres.';
          return null;
        },
      ),

      // 3. Data do Evento
      _FitbotStep(
        key: 'event_date',
        question: 'Em qual **Data** o evento irá acontecer?\n\n*Escolha uma opção rápida ou digite no formato DD/MM/AAAA:*',
        hint: 'Ex: 25/11/2026',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => [
          _FitbotOption(value: satStr, label: '📅 Próximo Sábado ($satStr)', subtitle: 'Fim de semana'),
          _FitbotOption(value: sunStr, label: '📅 Próximo Domingo ($sunStr)', subtitle: 'Fim de semana'),
          _FitbotOption(value: in15Str, label: '📅 Em 15 dias ($in15Str)', subtitle: 'Duas semanas de antecedência'),
          _FitbotOption(value: in30Str, label: '📅 Em 1 mês ($in30Str)', subtitle: 'Planejamento mensal'),
        ],
        validator: (val, data) {
          final trimmed = val.trim();
          final parts = trimmed.split('/');
          if (parts.length == 3) {
            final d = int.tryParse(parts[0]);
            final m = int.tryParse(parts[1]);
            final y = int.tryParse(parts[2]);
            if (d != null && m != null && y != null && d >= 1 && d <= 31 && m >= 1 && m <= 12 && y >= 2024) {
              return null;
            }
          }
          return 'Informe uma data válida no formato DD/MM/AAAA (ex: 20/12/2026).';
        },
      ),

      // 4. Horário de Início
      _FitbotStep(
        key: 'event_time',
        question: 'Qual é o **Horário de Início** do evento?',
        hint: 'Ex: 09:30',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: '08:00', label: '⏰ 08:00 (Manhã cedo)'),
          _FitbotOption(value: '09:00', label: '⏰ 09:00 (Manhã)'),
          _FitbotOption(value: '10:00', label: '⏰ 10:00 (Meio da manhã)'),
          _FitbotOption(value: '14:00', label: '⏰ 14:00 (Tarde)'),
          _FitbotOption(value: '15:30', label: '⏰ 15:30 (Tarde)'),
          _FitbotOption(value: '19:00', label: '⏰ 19:00 (Noite)'),
          _FitbotOption(value: '20:00', label: '⏰ 20:00 (Noite)'),
        ],
        validator: (val, data) {
          final trimmed = val.trim().replaceAll('h', ':');
          final parts = trimmed.split(':');
          if (parts.isNotEmpty) {
            final h = int.tryParse(parts[0]);
            final m = parts.length > 1 ? int.tryParse(parts[1]) : 0;
            if (h != null && m != null && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
              return null;
            }
          }
          return 'Informe um horário válido (ex: 09:00 ou 19:30).';
        },
      ),

      // 5. Local do Evento
      _FitbotStep(
        key: 'event_location',
        question: 'Onde será realizado o evento?\n\n*Informe o local ou escolha uma opção:*',
        hint: 'Ex: Tatame Principal - CT Central',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: 'No próprio CT / Academia', label: '🥋 No próprio CT / Academia', subtitle: 'Tatame principal da academia'),
          _FitbotOption(value: 'Ginásio Municipal de Esportes', label: '🏟️ Ginásio Municipal de Esportes', subtitle: 'Espaço poliesportivo'),
          _FitbotOption(value: 'Espaço Externo / Clube Parceiro', label: '📍 Espaço Externo / Clube', subtitle: 'Local locado ou externo'),
        ],
      ),

      // 6. Valor da Inscrição
      _FitbotStep(
        key: 'event_price',
        question: 'Qual é o **Valor da Inscrição** por participante?\n\n*Escolha uma opção ou digite qualquer valor:*',
        hint: 'Ex: 85',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: '0', label: '🆓 Gratuito (R\$ 0,00)', subtitle: 'Sem cobrança de taxa de inscrição', color: Color(0xFF10B981)),
          _FitbotOption(value: '50', label: '💵 R\$ 50,00', subtitle: 'Taxa básica / Certificado'),
          _FitbotOption(value: '80', label: '💵 R\$ 80,00', subtitle: 'Inscrição intermediária'),
          _FitbotOption(value: '100', label: '⭐ R\$ 100,00', subtitle: 'Seminário ou exame completo'),
          _FitbotOption(value: '150', label: '💎 R\$ 150,00', subtitle: 'Evento especial com kit / faixa'),
        ],
      ),

      // 7. Vagas Máximas
      _FitbotStep(
        key: 'event_capacity',
        question: 'Há um **Limite de Vagas** ou participantes para o evento?',
        hint: 'Ex: 35',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: '0', label: '♾️ Ilimitado', subtitle: 'Sem restrição de vagas máximas'),
          _FitbotOption(value: '20', label: '👥 20 Vagas', subtitle: 'Vagas limitadas para espaço fechado'),
          _FitbotOption(value: '30', label: '👥 30 Vagas', subtitle: 'Capacidade média padrão'),
          _FitbotOption(value: '50', label: '👥 50 Vagas', subtitle: 'Grande capacidade'),
          _FitbotOption(value: '100', label: '👥 100 Vagas', subtitle: 'Capacidade máxima para campeonato'),
        ],
      ),

      // 8. Visibilidade do Evento
      _FitbotStep(
        key: 'event_visibility',
        question: 'Como será a **Visibilidade** do evento?',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(
            value: 'internal',
            label: '🔒 Interno (Apenas Alunos do CT)',
            subtitle: 'Visível e restrito aos alunos cadastrados na sua academia',
            color: Color(0xFF8B5CF6),
            icon: Icons.lock_outline,
          ),
          _FitbotOption(
            value: 'public',
            label: '🌐 Público (Aberto ao Público Geral)',
            subtitle: 'Visível para qualquer pessoa no site e app',
            color: Color(0xFF10B981),
            icon: Icons.public,
          ),
        ],
      ),

      // 9. Descrição e Avisos
      _FitbotStep(
        key: 'event_description',
        question: 'Deseja adicionar uma **Descrição ou Observações Importantes** (ex: regras, vestimenta obrigatória, cronograma)?\n\n*Digite as orientações ou escolha uma opção:*',
        hint: 'Ex: Kimono branco obrigatório, levar garrafa de água',
        inputType: _FitbotInputType.choice,
        optionsBuilder: (data) => const [
          _FitbotOption(value: 'none', label: '⏩ Pular / Sem descrição adicional'),
          _FitbotOption(
            value: 'Uniforme ou kimono oficial obrigatório. Chegar com 15 minutos de antecedência.',
            label: '🥋 Uniforme Oficial Obrigatório',
          ),
          _FitbotOption(
            value: 'Aberto para todas as faixas e modalidades. Certificado incluso.',
            label: '📜 Certificado Incluso',
          ),
          _FitbotOption(
            value: 'Trazer protetor bucal e faixas extras. Haverá hidratação e frutas no local.',
            label: '🍎 Hidratação e Suporte no Local',
          ),
        ],
      ),
    ];
  }

  Future<void> _loadMetadata() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token != null) {
        final results = await Future.wait([
          client.query('plans:getPlans', {'token': token}).catchError((_) => []),
          client.query('categories:listByToken', {'token': token}).catchError((_) => []),
          client.query('cts:getMyCT', {'token': token}).catchError((_) => null),
          client.query('members:listActiveByCT', {'token': token}).catchError((_) => []),
        ]);

        if (mounted) {
          final ctData = results[2] as Map<String, dynamic>?;
          final rawInstructors = (results[3] as List<dynamic>?) ?? [];
          final seen = <String>{};

          setState(() {
            _plans = (results[0] as List<dynamic>?) ?? [];
            _categories = (results[1] as List<dynamic>?) ?? [];
            _ctModalities = List<String>.from(ctData?['modalities'] ?? []);
            _instructors = rawInstructors.where((i) {
              final id = (i['_id'] ?? i['id'])?.toString();
              return id != null && seen.add(id);
            }).toList();
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }

    if (_sessionHistory.isNotEmpty && widget.initialData == null && widget.fluxo != 'cadastrar_lead') {
      setState(() {
        _messages.clear();
        _messages.addAll(_sessionHistory);
        _isLoading = false;
      });
      _scrollToBottom();
      return;
    }

    if (widget.fluxo == 'inicio') {
      setState(() => _isLoading = false);
      _openHomeMenu();
      return;
    }

    _advanceNextStep();
  }

  void _addBotMessage(String text, {Widget? customWidget}) {
    final msg = _FitbotMessage(
      id: 'bot_${DateTime.now().millisecondsSinceEpoch}_${_messages.length}',
      isBot: true,
      text: text,
      customWidget: customWidget,
    );
    setState(() {
      _messages.add(msg);
      _sessionHistory.add(msg);
    });
    _scrollToBottom();
  }

  void _addUserMessage(String text) {
    final msg = _FitbotMessage(
      id: 'user_${DateTime.now().millisecondsSinceEpoch}_${_messages.length}',
      isBot: false,
      text: text,
    );
    setState(() {
      _messages.add(msg);
      _sessionHistory.add(msg);
    });
    _scrollToBottom();
  }

  _FitbotStep? get _currentStep {
    if (_currentStepIndex >= 0 && _currentStepIndex < _steps.length) {
      return _steps[_currentStepIndex];
    }
    return null;
  }

  void _advanceNextStep() {
    // Se estava corrigindo um único dado pontual após revisão, retorna direto ao resumo
    if (_editingSingleStepKey != null) {
      setState(() {
        _editingSingleStepKey = null;
        _isReviewing = true;
      });
      if (_activeFluxo == 'cadastrar_turma') {
        _showClassSummary();
      } else if (_activeFluxo == 'cadastrar_lead') {
        _showLeadSummary();
      } else if (_activeFluxo == 'cadastrar_evento') {
        _showEventSummary();
      } else {
        _showRegistrationSummary();
      }
      return;
    }

    int nextIndex = _currentStepIndex + 1;

    while (nextIndex < _steps.length) {
      final step = _steps[nextIndex];
      if (step.condition == null || step.condition!(_formData)) {
        break;
      }
      nextIndex++;
    }

    if (nextIndex >= _steps.length) {
      // Todos os passos concluídos -> Mostrar Resumo
      setState(() {
        _currentStepIndex = nextIndex;
        _isReviewing = true;
      });
      if (_activeFluxo == 'cadastrar_turma') {
        _showClassSummary();
      } else if (_activeFluxo == 'cadastrar_lead') {
        _showLeadSummary();
      } else if (_activeFluxo == 'cadastrar_evento') {
        _showEventSummary();
      } else {
        _showRegistrationSummary();
      }
      return;
    }

    setState(() {
      _currentStepIndex = nextIndex;
      _visitedIndices.add(nextIndex);
      _selectedMultiple.clear();
      _textController.clear();
    });

    final nextStep = _steps[nextIndex];
    _addBotMessage(nextStep.question);
  }

  void _startCorrectionMode([String? specificKey]) {
    if (specificKey != null) {
      final idx = _steps.indexWhere((s) => s.key == specificKey);
      if (idx != -1) {
        final step = _steps[idx];
        setState(() {
          _editingSingleStepKey = step.key;
          _currentStepIndex = idx;
          _isReviewing = false;
        });
        _addBotMessage('Vamos corrigir **${_stepKeyLabel(step.key)}**:\n\n${step.question}');
        return;
      }
    }

    _addBotMessage(
      'Qual informação você gostaria de alterar? Toque abaixo 👇',
      customWidget: Container(
        margin: const EdgeInsets.only(top: 8),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _steps
              .where((s) => _formData.containsKey(s.key))
              .map((s) => _buildPillButton(
                    '✏️ ${_stepKeyLabel(s.key)}',
                    () {
                      final idx = _steps.indexOf(s);
                      if (idx != -1) {
                        setState(() {
                          _editingSingleStepKey = s.key;
                          _currentStepIndex = idx;
                          _isReviewing = false;
                        });
                        _addBotMessage(s.question);
                      }
                    },
                  ))
              .toList(),
        ),
      ),
    );
  }

  String _stepKeyLabel(String key) {
    switch (key) {
      case 'name': return 'Nome';
      case 'whatsapp': return 'WhatsApp';
      case 'birthDate': return 'Nascimento';
      case 'role': return 'Tipo de Acesso';
      case 'plan': return 'Plano';
      case 'categories': return 'Turmas';
      case 'dueDay': return 'Vencimento';
      case 'discount': return 'Desconto';
      case 'isPartnership': return 'Parceria';
      case 'class_name': return 'Nome da Turma';
      case 'class_modality': return 'Modalidade';
      case 'class_days': return 'Dias da Semana';
      case 'class_startTime': return 'Horário Início';
      case 'class_endTime': return 'Horário Término';
      case 'class_instructor': return 'Professor';
      case 'class_maxStudents': return 'Capacidade';
      case 'lead_name': return 'Nome do Lead';
      case 'lead_phone': return 'WhatsApp do Lead';
      case 'lead_origin': return 'Origem';
      case 'lead_modality': return 'Modalidade';
      case 'lead_estimatedValue': return 'Valor Estimado';
      case 'lead_trialDate': return 'Data Experimental';
      case 'lead_notes': return 'Observações';
      case 'event_type': return 'Tipo do Evento';
      case 'event_title': return 'Título do Evento';
      case 'event_date': return 'Data do Evento';
      case 'event_time': return 'Horário de Início';
      case 'event_location': return 'Local';
      case 'event_price': return 'Valor da Inscrição';
      case 'event_capacity': return 'Vagas';
      case 'event_visibility': return 'Visibilidade';
      case 'event_description': return 'Descrição';
      default: return key;
    }
  }

  void _handleUserResponse(dynamic rawValue, [String? displayLabel]) {
    final step = _currentStep;
    if (step == null) return;

    final stringVal = rawValue?.toString().trim() ?? '';

    // Validação
    if (step.validator != null && stringVal.isNotEmpty) {
      final error = step.validator!(stringVal, _formData);
      if (error != null) {
        _addUserMessage(displayLabel ?? stringVal);
        _addBotMessage('⚠️ $error');
        return;
      }
    }

    // Salvar dado
    if (step.key == 'isPartnership') {
      _formData[step.key] = stringVal == 'true';
    } else if (step.key == 'discount') {
      _formData[step.key] = double.tryParse(stringVal.replaceAll(',', '.')) ?? 0.0;
    } else if (step.key == 'dueDay') {
      _formData[step.key] = int.tryParse(stringVal) ?? 10;
    } else if (step.key == 'class_days') {
      final daysMap = {1: 'Seg', 2: 'Ter', 3: 'Qua', 4: 'Qui', 5: 'Sex', 6: 'Sáb', 7: 'Dom'};
      final list = (rawValue is List ? rawValue : [rawValue])
          .map((e) => int.tryParse(e.toString()) ?? 1)
          .toList()
        ..sort();
      _formData[step.key] = list;
      final diasText = list.map((d) => daysMap[d] ?? '').where((s) => s.isNotEmpty).join(', ');
      displayLabel = 'Dias: $diasText';
    } else {
      _formData[step.key] = rawValue;
    }

    _addUserMessage(displayLabel ?? (stringVal.isEmpty ? 'Pular' : stringVal));

    _advanceNextStep();
  }

  // ────────────────────────────────────────────────────────────────────
  // Upload de Foto de Perfil (Passo 5)
  // ────────────────────────────────────────────────────────────────────
  Future<void> _pickPhoto(ImageSource source) async {
    final picker = ImagePicker();
    final authProvider = ref.read(authNotifierProvider.notifier);

    try {
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (image == null) return;

      setState(() => _isUploadingPhoto = true);
      _addBotMessage('Enviando foto de perfil para os servidores seguros do FitFlow...');

      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      // 1. URL de upload
      final postUrl = await client.mutation('auth:generateUploadUrl', {'token': token});

      // 2. Upload de bytes
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Falha no upload da imagem.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];

      // 3. Obter URL pública
      final resolvedUrl = await client.query('files:getUrl', {'storageId': storageId}, true);

      _formData['imageStorageId'] = storageId;
      _formData['avatarUrl'] = resolvedUrl as String?;

      setState(() => _isUploadingPhoto = false);

      _addUserMessage('Foto de perfil anexada com sucesso!');
      _addBotMessage(
        'Perfeito! Foto de perfil validada com sucesso! 📸',
        customWidget: resolvedUrl != null ? _buildPhotoThumbnail(resolvedUrl.toString()) : null,
      );

      _advanceNextStep();
    } catch (e) {
      setState(() => _isUploadingPhoto = false);
      _addBotMessage('⚠️ Não consegui enviar a foto ($e). Deseja tentar novamente ou pular por enquanto?');
    }
  }

  Widget _buildPhotoThumbnail(String url) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF10B981), width: 2),
        image: DecorationImage(image: NetworkImage(url), fit: BoxFit.cover),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Resumo da Matrícula (Passo 11)
  // ────────────────────────────────────────────────────────────────────
  void _showRegistrationSummary() {
    _addBotMessage(
      'Excelente! Todos os dados foram coletados. Confira o **Resumo da Matrícula** antes de gerar o acesso:',
      customWidget: _buildSummaryCard(),
    );
  }

  Widget _buildSummaryCard() {
    final name = _formData['name']?.toString() ?? '—';
    final rawWhatsapp = _formData['whatsapp']?.toString().trim() ?? '';
    final whatsapp = rawWhatsapp.isEmpty ? 'Não informado' : rawWhatsapp;
    final birthDate = _formData['birthDate']?.toString() ?? '—';
    final role = _formData['role']?.toString() ?? 'student';
    final roleLabel = role == 'student' ? 'Aluno' : (role == 'instructor' ? 'Instrutor' : 'Administrador');
    final avatarUrl = _formData['avatarUrl']?.toString();

    // Plano
    final planId = _formData['plan']?.toString();
    String planName = 'Sem plano vinculado';
    double planAmount = 0.0;
    if (planId != null && planId != 'sem_plano') {
      final p = _plans.firstWhere((item) => (item['_id'] ?? item['id']) == planId, orElse: () => null);
      if (p != null) {
        planName = p['name']?.toString() ?? 'Plano';
        planAmount = (p['amount'] as num?)?.toDouble() ??
            ((p['price_cents'] as num?)?.toDouble() ?? 0.0) / 100.0;
      }
    }

    // Turmas
    final catIds = (_formData['categories'] as List?)?.cast<String>() ?? [];
    final selectedCatNames = _categories
        .where((c) => catIds.contains(c['_id'] ?? c['id']))
        .map((c) => c['name']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .toList();

    final dueDay = _formData['dueDay'] ?? 10;
    final discount = (_formData['discount'] as num?)?.toDouble() ?? 0.0;
    final isPartnership = _formData['isPartnership'] == true;
    final finalMonthly = (planAmount - discount).clamp(0.0, double.infinity);

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1524),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Topo com Avatar
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF10B981).withValues(alpha: 0.2),
                  border: Border.all(color: const Color(0xFF10B981), width: 1.5),
                  image: avatarUrl != null
                      ? DecorationImage(image: NetworkImage(avatarUrl), fit: BoxFit.cover)
                      : null,
                ),
                child: avatarUrl == null
                    ? const Icon(CupertinoIcons.person_fill, color: Color(0xFF10B981), size: 24)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          roleLabel,
                          style: GoogleFonts.inter(color: const Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                        if (isPartnership) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text('PARCERIA', style: TextStyle(color: Color(0xFFA78BFA), fontSize: 9, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          // Itens
          _buildSummaryRow(CupertinoIcons.phone_fill, 'WhatsApp', whatsapp),
          _buildSummaryRow(CupertinoIcons.calendar, 'Nascimento', birthDate),
          _buildSummaryRow(CupertinoIcons.creditcard_fill, 'Plano', isPartnership ? 'Isento (Parceria)' : planName),
          if (!isPartnership && planId != 'sem_plano') ...[
            _buildSummaryRow(CupertinoIcons.money_dollar_circle_fill, 'Valor Mensal', 'R\$ ${finalMonthly.toStringAsFixed(2)}${discount > 0 ? ' (desc. R\$ ${discount.toStringAsFixed(2)})' : ''}'),
            _buildSummaryRow(CupertinoIcons.clock_fill, 'Vencimento', 'Todo dia $dueDay'),
          ],
          _buildSummaryRow(
            CupertinoIcons.person_3_fill,
            'Turmas',
            selectedCatNames.isEmpty ? 'Nenhuma turma vinculada' : selectedCatNames.join(', '),
          ),
          const SizedBox(height: 16),

          // Botões de Ação
          if (!_isSaving && !_isCompleted) ...[
            Row(
              children: [
                Expanded(
                  child: TouchScaleEffect(
                    onTap: _submitMemberRegistration,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF10B981), Color(0xFF059669)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF10B981).withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(CupertinoIcons.checkmark_seal_fill, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Confirmar e Matricular',
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _startCorrectionMode,
                  icon: const Icon(CupertinoIcons.pencil, size: 14, color: Color(0xFF10B981)),
                  label: const Text('Corrigir uma resposta', style: TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(CupertinoIcons.xmark, size: 14, color: Colors.redAccent),
                  label: const Text('Cancelar', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF10B981)),
          const SizedBox(width: 8),
          Text('$label: ', style: GoogleFonts.inter(color: Colors.white54, fontSize: 12)),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Envio & Criação do Membro (Mutação Convex + Credenciais)
  // ────────────────────────────────────────────────────────────────────
  Future<void> _submitMemberRegistration() async {
    setState(() => _isSaving = true);
    _addBotMessage('⏳ Criando registro do membro e gerando credenciais de acesso ao app...');

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada. Faça login novamente.');

      final name = _formData['name']?.toString().trim() ?? '';
      final whatsapp = _formData['whatsapp']?.toString().trim() ?? '';
      final role = _formData['role']?.toString() ?? 'student';
      final isPartnership = _formData['isPartnership'] == true;
      final dueDay = _formData['dueDay'] as int? ?? 10;
      final discount = (_formData['discount'] as num?)?.toDouble() ?? 0.0;
      final planId = _formData['plan']?.toString();
      final categoryIds = (_formData['categories'] as List?)?.cast<String>() ?? [];
      final imageStorageId = _formData['imageStorageId']?.toString();

      // Formatar data YYYY-MM-DD
      String? birthDateApi;
      final rawBirth = _formData['birthDate']?.toString().trim() ?? '';
      final match = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(rawBirth);
      if (match != null) {
        final d = match.group(1)!.padLeft(2, '0');
        final m = match.group(2)!.padLeft(2, '0');
        final y = match.group(3)!;
        birthDateApi = '$y-$m-$d';
      }

      // Buscar valor mensal do plano
      double monthlyAmount = 0.0;
      if (planId != null && planId != 'sem_plano') {
        final p = _plans.firstWhere((item) => (item['_id'] ?? item['id']) == planId, orElse: () => null);
        if (p != null) {
          monthlyAmount = (p['amount'] as num?)?.toDouble() ??
              ((p['price_cents'] as num?)?.toDouble() ?? 0.0) / 100.0;
        }
      }

      final Map<String, dynamic> payload = {
        'token': token,
        'name': name,
        'whatsapp': whatsapp,
        'phone': whatsapp,
        'roles': [role],
        'createAppAccess': true, // Exigência: criar usuário e senha inicial
        'monthlyAmount': monthlyAmount,
        'discountAmount': discount,
        'dueDay': dueDay,
        'categoryIds': categoryIds,
      };

      if (birthDateApi != null) payload['birthDate'] = birthDateApi;
      if (imageStorageId != null) payload['imageStorageId'] = imageStorageId;
      if (isPartnership) payload['isPartnership'] = true;
      if (planId != null && planId != 'sem_plano' && !isPartnership) {
        payload['planId'] = planId;
      }

      final result = await client.mutation('members:createStudent', payload);

      final appAccess = result is Map ? result['appAccess'] as Map<String, dynamic>? : null;
      final username = appAccess?['username']?.toString() ?? _generateUsername(name);
      final password = appAccess?['password']?.toString() ?? 'FF@${DateTime.now().year}';

      setState(() {
        _isSaving = false;
        _isCompleted = true;
      });

      _showSuccessCard(
        name: name,
        whatsapp: whatsapp,
        username: username,
        password: password,
      );
    } catch (e) {
      setState(() => _isSaving = false);
      _addBotMessage('❌ Erro ao criar aluno: $e\n\nDeseja tentar confirmar novamente?');
    }
  }

  String _generateUsername(String name) {
    return name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .join('.');
  }

  // ────────────────────────────────────────────────────────────────────
  // Card de Sucesso & Credenciais Geradas
  // ────────────────────────────────────────────────────────────────────
  void _showSuccessCard({
    required String name,
    required String whatsapp,
    required String username,
    required String password,
  }) {
    final cleanPhone = whatsapp.replaceAll(RegExp(r'\D'), '');
    final targetPhone = cleanPhone.startsWith('55') ? cleanPhone : '55$cleanPhone';

    final whatsappText = Uri.encodeComponent(
      'Olá, $name! Seja muito bem-vindo(a) à FitFlow! 🏋️‍♂️🔥\n\n'
      'Sua matrícula foi concluída com sucesso! Para acessar o aplicativo de treinos e check-in:\n\n'
      '👤 *Usuário:* $username\n'
      '🔑 *Senha inicial:* $password\n\n'
      'Bons treinos!',
    );

    _addBotMessage(
      '🎉 **Matrícula Concluída com Sucesso!**\n\nO aluno já está registrado na base de dados e o acesso ao aplicativo foi ativado.',
      customWidget: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF10B981).withValues(alpha: 0.18),
              const Color(0xFF111726),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(CupertinoIcons.checkmark_seal_fill, color: Color(0xFF10B981), size: 22),
                const SizedBox(width: 8),
                Text(
                  'Credenciais de Acesso ao App',
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Card com login e senha
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Usuário:', style: GoogleFonts.inter(color: Colors.white60, fontSize: 13)),
                      SelectableText(
                        username,
                        style: GoogleFonts.plusJakartaSans(color: const Color(0xFF00E5FF), fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Senha Inicial:', style: GoogleFonts.inter(color: Colors.white60, fontSize: 13)),
                      SelectableText(
                        password,
                        style: GoogleFonts.plusJakartaSans(color: const Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Botão Copiar
            Row(
              children: [
                Expanded(
                  child: TouchScaleEffect(
                    onTap: () {
                      Clipboard.setData(
                        ClipboardData(text: 'Usuário: $username\nSenha: $password'),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Credenciais copiadas com sucesso!'),
                          backgroundColor: Color(0xFF10B981),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(CupertinoIcons.doc_on_clipboard, size: 14, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('Copiar Acesso', style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Botão Enviar WhatsApp
                Expanded(
                  child: TouchScaleEffect(
                    onTap: () async {
                      final url = Uri.parse('https://wa.me/$targetPhone?text=$whatsappText');
                      await launchUrl(url, mode: LaunchMode.externalApplication);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF25D366),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.chat_bubble_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('Enviar no WhatsApp', style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Botão Novo Membro
            Center(
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _messages.clear();
                    _formData.clear();
                    _currentStepIndex = -1;
                    _isReviewing = false;
                    _isCompleted = false;
                  });
                  _advanceNextStep();
                },
                icon: const Icon(CupertinoIcons.plus_circle, size: 15, color: Color(0xFF10B981)),
                label: const Text('Cadastrar Outro Membro', style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Resumo da Turma (Passo de Revisão da Turma)
  // ────────────────────────────────────────────────────────────────────
  void _showClassSummary() {
    _addBotMessage(
      'Excelente! Todos os detalhes da turma foram definidos. Confira o **Resumo da Turma** antes de cadastrar na grade:',
      customWidget: _buildClassSummaryCard(),
    );
  }

  Widget _buildClassSummaryCard() {
    final modality = _formData['class_modality']?.toString() ?? '—';
    final daysRaw = _formData['class_days'];
    List<int> days = [];
    if (daysRaw is List) {
      days = daysRaw.map((d) => int.tryParse(d.toString()) ?? 1).toList()..sort();
    }
    final daysMap = {
      1: 'Seg', 2: 'Ter', 3: 'Qua', 4: 'Qui', 5: 'Sex', 6: 'Sáb', 7: 'Dom',
    };
    final scheduleText = days.map((d) => daysMap[d] ?? '').where((s) => s.isNotEmpty).join(', ');

    final startTime = _formData['class_startTime']?.toString() ?? '—';
    final endTime = _formData['class_endTime']?.toString() ?? '—';
    final className = _formData['class_name']?.toString() ?? '$modality - $startTime';

    final instructorId = _formData['class_instructor']?.toString();
    String instructorName = 'Sem instrutor definido';
    if (instructorId != null && instructorId != 'none') {
      final inst = _instructors.firstWhere(
        (i) => (i['_id'] ?? i['id'])?.toString() == instructorId,
        orElse: () => null,
      );
      if (inst != null) instructorName = inst['name']?.toString() ?? instructorName;
    }

    final maxStudents = _formData['class_maxStudents']?.toString() ?? '20';
    final maxStudentsLabel = maxStudents == '0' ? 'Ilimitado' : '$maxStudents alunos';
    final level = _formData['class_level']?.toString() ?? 'Todos os Níveis';
    final audience = _formData['class_audience']?.toString() ?? 'Geral / Adulto';

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1524),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF10B981).withValues(alpha: 0.2),
                  border: Border.all(color: const Color(0xFF10B981)),
                ),
                child: const Icon(Icons.fitness_center_rounded, color: Color(0xFF10B981), size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      className,
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      modality,
                      style: GoogleFonts.inter(
                        color: const Color(0xFF10B981),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 14),

          _buildSummaryRow(CupertinoIcons.calendar, 'Dias da Semana', scheduleText.isEmpty ? 'A definir' : scheduleText),
          _buildSummaryRow(CupertinoIcons.clock_fill, 'Horário', '$startTime às $endTime'),
          _buildSummaryRow(CupertinoIcons.person_crop_circle_badge_checkmark, 'Professor', instructorName),
          _buildSummaryRow(CupertinoIcons.person_3_fill, 'Capacidade', maxStudentsLabel),
          _buildSummaryRow(CupertinoIcons.chart_bar_alt_fill, 'Nível', level),
          _buildSummaryRow(CupertinoIcons.tag_fill, 'Público', audience),
          const SizedBox(height: 16),

          if (!_isSaving && !_isCompleted) ...[
            Row(
              children: [
                Expanded(
                  child: TouchScaleEffect(
                    onTap: _submitClassRegistration,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF10B981), Color(0xFF059669)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF10B981).withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(CupertinoIcons.checkmark_seal_fill, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Confirmar e Criar Turma',
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _startCorrectionMode,
                  icon: const Icon(CupertinoIcons.pencil, size: 14, color: Color(0xFF10B981)),
                  label: const Text('Corrigir uma resposta', style: TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(CupertinoIcons.xmark, size: 14, color: Colors.redAccent),
                  label: const Text('Cancelar', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Envio & Criação da Turma (Mutação Convex categories:createCategory)
  // ────────────────────────────────────────────────────────────────────
  Future<void> _submitClassRegistration() async {
    setState(() => _isSaving = true);
    _addBotMessage('⏳ Criando a turma e sincronizando a grade semanal do CT...');

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada. Faça login novamente.');

      final modality = _formData['class_modality']?.toString().trim() ?? 'Arte Marcial';
      final daysRaw = _formData['class_days'];
      List<int> days = [];
      if (daysRaw is List) {
        days = daysRaw.map((d) => int.tryParse(d.toString()) ?? 1).toList()..sort();
      }
      if (days.isEmpty) days = [1, 3, 5];

      final startTime = _formData['class_startTime']?.toString().trim() ?? '19:00';
      final endTime = _formData['class_endTime']?.toString().trim() ?? '20:00';

      final daysMap = {
        1: 'Seg', 2: 'Ter', 3: 'Qua', 4: 'Qui', 5: 'Sex', 6: 'Sáb', 7: 'Dom',
      };
      final scheduleText = days.map((d) => daysMap[d] ?? '').where((s) => s.isNotEmpty).join(', ');

      String className = _formData['class_name']?.toString().trim() ?? '';
      if (className.isEmpty) {
        className = '$modality - $startTime';
      }

      final instructorId = _formData['class_instructor']?.toString();
      final maxStudents = int.tryParse(_formData['class_maxStudents']?.toString() ?? '20') ?? 20;
      final level = _formData['class_level']?.toString();
      final audience = _formData['class_audience']?.toString();

      final Map<String, dynamic> payload = {
        'token': token,
        'name': className,
        'schedule': scheduleText,
        'startTime': startTime,
        'endTime': endTime,
        'time': startTime,
        'days': days,
        'modalities': [modality],
        'monthlyAmount': 0.0,
      };

      if (maxStudents > 0) {
        payload['maxStudents'] = maxStudents;
      }
      if (instructorId != null && instructorId != 'none') {
        payload['instructorId'] = instructorId;
      }
      if (level != null && level.isNotEmpty) {
        payload['level'] = level;
      }
      if (audience != null && audience.isNotEmpty) {
        payload['targetAudience'] = [audience];
      }

      final res = await client.mutation('categories:createCategory', payload);
      final newCategoryId = res?['categoryId']?.toString();

      setState(() {
        _isSaving = false;
        _isCompleted = true;
      });

      _addBotMessage(
        '🎉 **Turma criada com sucesso na grade do CT!**\n\n'
        'A turma **$className** já está disponível para check-ins, frequência e novas matrículas.',
        customWidget: _buildClassSuccessCard(className, scheduleText, startTime, endTime, modality, newCategoryId),
      );
    } catch (e) {
      setState(() => _isSaving = false);
      _addBotMessage('❌ Ocorreu um erro ao criar a turma: $e\n\nDeseja tentar novamente?');
    }
  }

  Widget _buildClassSuccessCard(String className, String schedule, String startTime, String endTime, String modality, String? newCategoryId) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0B1916),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF10B981)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.checkmark_circle_fill, color: Color(0xFF10B981), size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Turma Ativa na Grade!',
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '$className ($modality)\n$schedule · $startTime às $endTime',
            style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TouchScaleEffect(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'Concluir',
                      style: GoogleFonts.inter(color: const Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TouchScaleEffect(
                  onTap: () => _switchFluxo('cadastrar_turma'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '+ Nova Turma',
                      style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Resumo do Lead (Passo de Revisão de Oportunidade)
  // ────────────────────────────────────────────────────────────────────
  void _showLeadSummary() {
    _addBotMessage(
      'Perfeito! Todas as informações da oportunidade foram registradas. Confira o **Resumo do Lead** antes de inserir no pipeline:',
      customWidget: _buildLeadSummaryCard(),
    );
  }

  Widget _buildLeadSummaryCard() {
    final name = _formData['lead_name']?.toString() ?? '—';
    final phone = _formData['lead_phone']?.toString() ?? '—';
    final origin = _formData['lead_origin']?.toString() ?? 'WhatsApp';
    final modality = _formData['lead_modality']?.toString() ?? 'Artes Marciais';
    final valueRaw = double.tryParse(_formData['lead_value']?.toString() ?? '199') ?? 199.0;
    final stageId = _formData['lead_stage']?.toString() ?? 'new';
    final stage = kPipelineStages.firstWhere((s) => s.id == stageId, orElse: () => kPipelineStages.first);
    final trialDateRaw = _formData['lead_trialDate']?.toString();
    final trialDate = (trialDateRaw != null && trialDateRaw != 'none') ? trialDateRaw : 'Não agendada';
    final notesRaw = _formData['lead_notes']?.toString();
    final notes = (notesRaw != null && notesRaw != 'none') ? notesRaw : 'Nenhuma observação informada';

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131722),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: stage.color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: stage.color.withValues(alpha: 0.2),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'L',
                  style: GoogleFonts.outfit(color: stage.color, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      '$phone · $origin',
                      style: GoogleFonts.inter(color: Colors.white60, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 14),

          _buildSummaryRow(Icons.sports_martial_arts_rounded, 'Modalidade', modality),
          _buildSummaryRow(Icons.monetization_on_outlined, 'Ticket Estimado', 'R\$ ${valueRaw.toStringAsFixed(0)} / mês'),
          _buildSummaryRow(stage.icon, 'Estágio Inicial', stage.title),
          _buildSummaryRow(Icons.alarm_on_rounded, 'Experimental', trialDate),
          _buildSummaryRow(Icons.notes_rounded, 'Observações', notes),
          const SizedBox(height: 16),

          if (!_isSaving && !_isCompleted) ...[
            Row(
              children: [
                Expanded(
                  child: TouchScaleEffect(
                    onTap: _submitLeadRegistration,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF22C55E).withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Confirmar e Adicionar ao Funil',
                            style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _startCorrectionMode,
                  icon: const Icon(CupertinoIcons.pencil, size: 14, color: Color(0xFF10B981)),
                  label: const Text('Corrigir uma resposta', style: TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(CupertinoIcons.xmark, size: 14, color: Colors.redAccent),
                  label: const Text('Cancelar', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _submitLeadRegistration() async {
    setState(() => _isSaving = true);
    _addBotMessage('⏳ Inserindo o lead no pipeline comercial...');

    try {
      final name = _formData['lead_name']?.toString().trim() ?? 'Novo Lead';
      final phone = _formData['lead_phone']?.toString().trim() ?? '';
      final origin = _formData['lead_origin']?.toString().trim() ?? 'WhatsApp';
      final modality = _formData['lead_modality']?.toString().trim() ?? 'Jiu-Jitsu';
      final valueRaw = double.tryParse(_formData['lead_value']?.toString() ?? '199') ?? 199.0;
      final stageId = _formData['lead_stage']?.toString().trim() ?? 'new';
      final trialDateRaw = _formData['lead_trialDate']?.toString().trim();
      final trialDate = (trialDateRaw != null && trialDateRaw != 'none' && trialDateRaw.isNotEmpty) ? trialDateRaw : null;
      final notesRaw = _formData['lead_notes']?.toString().trim();
      final notes = (notesRaw != null && notesRaw != 'none' && notesRaw.isNotEmpty) ? notesRaw : null;

      final newLead = PipelineLead(
        id: 'lead_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        phone: phone,
        origin: origin,
        modality: modality,
        estimatedValue: valueRaw,
        stageId: stageId,
        trialDate: trialDate,
        notes: notes,
      );

      await ref.read(pipelineLeadsProvider.notifier).addLead(newLead);

      setState(() {
        _isSaving = false;
        _isCompleted = true;
      });

      _addBotMessage(
        '🎉 **Oportunidade Cadastrada com Sucesso!**\n\nO lead **$name** já está ativo e disponível no Kanban do Funil Comercial.',
        customWidget: _buildLeadSuccessCard(newLead),
      );
    } catch (e) {
      setState(() => _isSaving = false);
      _addBotMessage('❌ Não foi possível cadastrar o lead: $e');
    }
  }

  Widget _buildLeadSuccessCard(PipelineLead lead) {
    final cleanPhone = lead.phone.replaceAll(RegExp(r'\D'), '');
    final targetPhone = cleanPhone.startsWith('55') ? cleanPhone : '55$cleanPhone';

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1E19),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF10B981)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.checkmark_circle_fill, color: Color(0xFF10B981), size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Lead Ativo no Funil!',
                  style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${lead.name} · ${lead.modality} · R\$ ${lead.estimatedValue.toStringAsFixed(0)}/mês',
            style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TouchScaleEffect(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'Concluir',
                      style: GoogleFonts.inter(color: const Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
              ),
              if (lead.phone.isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: TouchScaleEffect(
                    onTap: () async {
                      final url = Uri.parse('https://wa.me/$targetPhone');
                      await launchUrl(url, mode: LaunchMode.externalApplication);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF25D366),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.chat_bubble_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('WhatsApp', style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Resumo do Evento (Passo de Revisão e Confirmação)
  // ────────────────────────────────────────────────────────────────────
  void _showEventSummary() {
    _addBotMessage(
      'Excelente! Todas as informações do evento foram coletadas. Confira o **Resumo do Evento** antes de publicar no aplicativo e site:',
      customWidget: _buildEventSummaryCard(),
    );
  }

  Widget _buildEventSummaryCard() {
    final type = _formData['event_type']?.toString() ?? 'graduation';
    final title = _formData['event_title']?.toString() ?? 'Evento';
    final date = _formData['event_date']?.toString() ?? 'A definir';
    final time = _formData['event_time']?.toString() ?? '09:00';
    final location = _formData['event_location']?.toString() ?? 'No próprio CT';
    final priceRaw = _formData['event_price']?.toString() ?? '0';
    final capacityRaw = _formData['event_capacity']?.toString() ?? '0';
    final visibility = _formData['event_visibility']?.toString() ?? 'internal';
    final description = _formData['event_description']?.toString();

    String typeLabel = '🥋 Graduação';
    Color typeColor = const Color(0xFFFF6D00);
    if (type == 'tournament') {
      typeLabel = '🏆 Campeonato / Torneio';
      typeColor = const Color(0xFFFFC107);
    } else if (type == 'seminar') {
      typeLabel = '🎓 Seminário / Workshop';
      typeColor = const Color(0xFF64B5F6);
    } else if (type == 'other') {
      typeLabel = '💥 Aulão Especial / Social';
      typeColor = const Color(0xFF10B981);
    }

    final isFree = priceRaw == '0' || priceRaw.isEmpty || priceRaw.toLowerCase() == 'gratuito';
    final priceLabel = isFree ? 'Gratuito (R\$ 0,00)' : 'R\$ $priceRaw';
    final capacityLabel = (capacityRaw == '0' || capacityRaw.isEmpty) ? 'Ilimitado' : '$capacityRaw vagas';
    final isPublic = visibility == 'public';

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131824),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: typeColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: typeColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  typeLabel,
                  style: GoogleFonts.inter(color: typeColor, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isPublic ? const Color(0xFF10B981).withValues(alpha: 0.15) : const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isPublic ? Icons.public : Icons.lock_outline, size: 12, color: isPublic ? const Color(0xFF10B981) : const Color(0xFF8B5CF6)),
                    const SizedBox(width: 4),
                    Text(
                      isPublic ? 'Público' : 'Apenas Alunos',
                      style: GoogleFonts.inter(
                        color: isPublic ? const Color(0xFF10B981) : const Color(0xFF8B5CF6),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          _buildSummaryRow(Icons.calendar_today_rounded, 'Data & Horário', '$date às $time'),
          _buildSummaryRow(Icons.location_on_outlined, 'Localização', location),
          _buildSummaryRow(Icons.payments_outlined, 'Valor da Inscrição', priceLabel),
          _buildSummaryRow(Icons.groups_outlined, 'Capacidade', capacityLabel),
          if (description != null && description.isNotEmpty && description != 'none')
            _buildSummaryRow(Icons.notes_rounded, 'Orientações', description),

          const SizedBox(height: 14),
          const Divider(color: Colors.white12),
          const SizedBox(height: 10),

          // Pílulas para alteração granular
          Text('Deseja ajustar algum dado?', style: GoogleFonts.inter(color: Colors.white54, fontSize: 11)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildPillButton('✏️ Título', () => _startCorrectionMode('event_title')),
              _buildPillButton('📅 Data', () => _startCorrectionMode('event_date')),
              _buildPillButton('⏰ Horário', () => _startCorrectionMode('event_time')),
              _buildPillButton('📍 Local', () => _startCorrectionMode('event_location')),
              _buildPillButton('💵 Valor', () => _startCorrectionMode('event_price')),
              _buildPillButton('👥 Vagas', () => _startCorrectionMode('event_capacity')),
            ],
          ),

          const SizedBox(height: 16),
          if (_isSaving)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: CircularProgressIndicator(color: Color(0xFFFFC107)),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: TouchScaleEffect(
                    onTap: _submitEventRegistration,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFF8A00), Color(0xFFFFC107)]),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF8A00).withValues(alpha: 0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_outline, color: Colors.black, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Publicar e Criar Evento',
                            style: GoogleFonts.inter(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Cancelar',
                  onPressed: _restartChat,
                  icon: const Icon(CupertinoIcons.xmark, size: 16, color: Colors.white54),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _submitEventRegistration() async {
    setState(() => _isSaving = true);
    _addBotMessage('⏳ Criando e publicando o evento no CT...');

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final title = (_formData['event_title'] as String?)?.trim() ?? 'Evento';
      final type = (_formData['event_type'] as String?) ?? 'graduation';
      final visibility = (_formData['event_visibility'] as String?) ?? 'internal';
      final dateStr = (_formData['event_date'] as String?)?.trim() ?? '';
      final timeStr = (_formData['event_time'] as String?)?.trim() ?? '09:00';
      final location = (_formData['event_location'] as String?)?.trim();
      final priceRaw = (_formData['event_price'] as String?)?.trim() ?? '0';
      final capacityRaw = (_formData['event_capacity'] as String?)?.trim() ?? '0';
      final descriptionRaw = (_formData['event_description'] as String?)?.trim();
      final description = (descriptionRaw == null || descriptionRaw == 'none') ? null : descriptionRaw;

      int startsAtMs = DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch;
      try {
        final dateParts = dateStr.split('/');
        final timeClean = timeStr.replaceAll('h', ':');
        final timeParts = timeClean.split(':');
        if (dateParts.length == 3) {
          final d = int.parse(dateParts[0]);
          final m = int.parse(dateParts[1]);
          final y = int.parse(dateParts[2]);
          final h = timeParts.isNotEmpty ? int.parse(timeParts[0]) : 9;
          final min = timeParts.length > 1 ? int.parse(timeParts[1]) : 0;
          final dt = DateTime(y, m, d, h, min);
          startsAtMs = dt.millisecondsSinceEpoch;
        }
      } catch (_) {}

      int? priceCents;
      final cleanPrice = priceRaw.replaceAll('R\$', '').replaceAll(' ', '').replaceAll(',', '.');
      final priceNum = double.tryParse(cleanPrice);
      if (priceNum != null && priceNum > 0) {
        priceCents = (priceNum * 100).round();
      }

      int? capacity;
      final capNum = int.tryParse(capacityRaw);
      if (capNum != null && capNum > 0) {
        capacity = capNum;
      }

      final args = <String, dynamic>{
        'token': token,
        'title': title,
        'type': type,
        'visibility': visibility,
        'startsAt': startsAtMs,
        'requiresApproval': false,
        'allowCoupons': false,
      };

      if (location != null && location.isNotEmpty) args['location'] = location;
      if (priceCents != null) args['priceCents'] = priceCents;
      if (capacity != null) args['capacity'] = capacity;
      if (description != null && description.isNotEmpty) args['description'] = description;

      await client.mutation('events:createEvent', args);

      setState(() {
        _isCompleted = true;
        _isSaving = false;
        _isReviewing = false;
      });

      _addBotMessage(
        '🏆 **Evento Criado com Sucesso!**\n\nO evento **$title** já está disponível na lista de eventos do CT.',
        customWidget: _buildEventSuccessCard(
          title: title,
          type: type,
          dateStr: dateStr.isNotEmpty ? dateStr : 'Data definida',
          timeStr: timeStr,
          location: location ?? 'No próprio CT',
          priceText: priceCents != null && priceCents > 0
              ? 'R\$ ${(priceCents / 100).toStringAsFixed(2)}'
              : 'Gratuito',
        ),
      );
    } catch (e) {
      setState(() => _isSaving = false);
      _addBotMessage('❌ Não foi possível criar o evento: ${e.toString().replaceAll('Exception: ', '')}');
    }
  }

  Widget _buildEventSuccessCard({
    required String title,
    required String type,
    required String dateStr,
    required String timeStr,
    required String location,
    required String priceText,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E170A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFC107)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFC107), size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Evento Publicado!',
                  style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$title\n$dateStr às $timeStr · $location · $priceText',
            style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TouchScaleEffect(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFC107).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFFC107).withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'Concluir',
                      style: GoogleFonts.inter(color: const Color(0xFFFFC107), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TouchScaleEffect(
                  onTap: () => _switchFluxo('cadastrar_evento'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFFF8A00), Color(0xFFFFC107)]),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '+ Novo Evento',
                      style: GoogleFonts.inter(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  void _processFreeFormInput(String input) {
    final clean = input.trim();
    if (clean.isEmpty) return;

    final lower = clean.toLowerCase();

    if (lower == 'limpar' || lower == 'recomeçar' || lower == 'inicio' || lower == 'início' || lower == 'menu') {
      _restartChat();
      return;
    }

    if (lower.startsWith('aluno ') || lower.startsWith('matricular ') || lower == 'aluno' || lower == 'membro') {
      final nome = clean.replaceFirst(RegExp(r'^(aluno|matricular|membro)\s*', caseSensitive: false), '').trim();
      _switchFluxo('cadastrar_membro');
      if (nome.isNotEmpty) {
        _handleUserResponse(nome);
      }
      return;
    }

    if (lower.startsWith('turma ') || lower == 'turma' || lower == 'grade') {
      final nome = clean.replaceFirst(RegExp(r'^(turma|grade)\s*', caseSensitive: false), '').trim();
      _switchFluxo('cadastrar_turma');
      if (nome.isNotEmpty) {
        _handleUserResponse(nome);
      }
      return;
    }

    if (lower.startsWith('lead ') || lower == 'lead' || lower == 'oportunidade') {
      final nome = clean.replaceFirst(RegExp(r'^(lead|oportunidade)\s*', caseSensitive: false), '').trim();
      _switchFluxo('cadastrar_lead');
      if (nome.isNotEmpty) {
        _handleUserResponse(nome);
      }
      return;
    }

    if (lower.startsWith('evento ') || lower == 'evento' || lower == 'graduacao' || lower == 'graduação' || lower == 'torneio' || lower == 'seminario' || lower == 'seminário') {
      final nome = clean.replaceFirst(RegExp(r'^(evento|graduacao|graduação|torneio|seminario|seminário)\s*', caseSensitive: false), '').trim();
      _switchFluxo('cadastrar_evento');
      if (nome.isNotEmpty) {
        _handleUserResponse(nome);
      }
      return;
    }

    // Se já estiver em um passo ativo, envia para a resposta do passo
    _handleUserResponse(clean);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildTopBar(),
        if (!_isHomeMenu) _buildProgressBar(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)))
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  physics: const BouncingScrollPhysics(),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    return _buildMessageBubble(msg);
                  },
                ),
        ),
        if (!_isCompleted && !_isReviewing) _buildInteractiveInputArea(),
      ],
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Barra Superior (Cabeçalho idêntico ao TRI)
  // ────────────────────────────────────────────────────────────────────
  Widget _buildTopBar() {
    final isTurma = !_isHomeMenu && _activeFluxo == 'cadastrar_turma';
    final isLead = !_isHomeMenu && _activeFluxo == 'cadastrar_lead';
    final isEvento = !_isHomeMenu && _activeFluxo == 'cadastrar_evento';
    final isAluno = !_isHomeMenu && _activeFluxo == 'cadastrar_membro';

    String subTitulo = 'Online · seu assistente';
    if (isAluno) {
      subTitulo = 'Online · 🥋 Nova Matrícula';
    } else if (isTurma) {
      subTitulo = 'Online · 🥋 Nova Turma';
    } else if (isLead) {
      subTitulo = 'Online · 🎯 Novo Lead';
    } else if (isEvento) {
      subTitulo = 'Online · 🏆 Novo Evento';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(4, 12, 8, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0E131F),
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          if (!_isHomeMenu)
            IconButton(
              tooltip: 'Voltar ao menu',
              onPressed: _openHomeMenu,
              icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 24),
            )
          else
            const SizedBox(width: 12),
          // Avatar do FitBot com ponto online pulsante verde
          SizedBox(
            width: 38,
            height: 38,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isEvento
                          ? const [Color(0xFFFF8A00), Color(0xFFFFC107)]
                          : (isLead
                              ? const [Color(0xFF3B82F6), Color(0xFF06B6D4)]
                              : (isTurma
                                  ? const [Color(0xFF8B5CF6), Color(0xFF6366F1)]
                                  : const [Color(0xFF10B981), Color(0xFF06B6D4)])),
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: (isEvento
                                ? const Color(0xFFFF8A00)
                                : (isLead
                                    ? const Color(0xFF3B82F6)
                                    : (isTurma ? const Color(0xFF8B5CF6) : const Color(0xFF10B981))))
                            .withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    isEvento
                        ? Icons.emoji_events_rounded
                        : (isLead
                            ? Icons.filter_alt_rounded
                            : (isTurma ? Icons.fitness_center_rounded : CupertinoIcons.sparkles)),
                    color: isEvento ? Colors.black : Colors.white,
                    size: 20,
                  ),
                ),
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF0E131F), width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'FitBot',
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                Text(
                  subTitulo,
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 11.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Nova conversa / Limpar histórico',
            onPressed: _restartChat,
            icon: const Icon(Icons.delete_sweep_rounded, color: Colors.white70, size: 20),
          ),
          if (!_isHomeMenu)
            IconButton(
              tooltip: 'Recomeçar',
              onPressed: () => _switchFluxo(_activeFluxo),
              icon: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 20),
            ),
          IconButton(
            tooltip: 'Fechar',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 22),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Barra de Progresso do Fluxo
  // ────────────────────────────────────────────────────────────────────
  Widget _buildProgressBar() {
    final total = _steps.length;
    final current = (_currentStepIndex + 1).clamp(0, total);
    final progress = total > 0 ? (current / total).clamp(0.0, 1.0) : 0.0;
    final isTurma = _activeFluxo == 'cadastrar_turma';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: const Color(0xFF10B981).withValues(alpha: 0.06),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isReviewing
                    ? (isTurma ? 'Revisão final da turma' : 'Revisão final da matrícula')
                    : 'Etapa $current de $total',
                style: GoogleFonts.inter(color: Colors.white60, fontSize: 11),
              ),
              Text(
                '${(progress * 100).toInt()}%',
                style: GoogleFonts.inter(color: const Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
            ),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Balão de Mensagem Estilo TRI
  // ────────────────────────────────────────────────────────────────────
  Widget _buildMessageBubble(_FitbotMessage msg) {
    final timeStr = _formatTime(msg.time);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: msg.isBot ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if (msg.isBot) ...[
            SizedBox(
              width: 32,
              height: 32,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF10B981), Color(0xFF06B6D4)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 18),
                  ),
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFF0E131F), width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: msg.isBot ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                Container(
                  constraints: const BoxConstraints(maxWidth: 580),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: msg.isBot
                        ? const Color(0xFF111726).withValues(alpha: 0.95)
                        : const Color(0xFF10B981).withValues(alpha: 0.22),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(msg.isBot ? 4 : 16),
                      bottomRight: Radius.circular(msg.isBot ? 16 : 4),
                    ),
                    border: Border.all(
                      color: msg.isBot
                          ? Colors.white.withValues(alpha: 0.08)
                          : const Color(0xFF10B981).withValues(alpha: 0.5),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInlineFormattedText(msg.text),
                      if (msg.customWidget != null) msg.customWidget!,
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
                  child: Text(
                    timeStr,
                    style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
          if (!msg.isBot) ...[
            const SizedBox(width: 10),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(CupertinoIcons.person_fill, color: Colors.white, size: 16),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInlineFormattedText(String text) {
    final parts = text.split('**');
    final spans = <TextSpan>[];

    for (int i = 0; i < parts.length; i++) {
      final isBold = i % 2 == 1;
      spans.add(
        TextSpan(
          text: parts[i],
          style: GoogleFonts.inter(
            color: isBold ? Colors.white : Colors.white.withValues(alpha: 0.88),
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
            fontSize: 13,
            height: 1.45,
          ),
        ),
      );
    }

    return RichText(text: TextSpan(children: spans));
  }

  // ────────────────────────────────────────────────────────────────────
  // Pílula Estilizada (StadiumBorder) Idêntica ao Triforce
  // ────────────────────────────────────────────────────────────────────
  Widget _buildPillButton(
    String label,
    VoidCallback onTap, {
    bool isFilled = false,
    Color? color,
    IconData? icon,
  }) {
    final btnColor = color ?? const Color(0xFF10B981);
    return Padding(
      padding: const EdgeInsets.only(right: 6, bottom: 6),
      child: isFilled
          ? FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: btnColor,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: onTap,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 14, color: Colors.white),
                    const SizedBox(width: 6),
                  ],
                  Text(label, style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
            )
          : OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: btnColor.withValues(alpha: 0.6)),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: onTap,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 14, color: btnColor),
                    const SizedBox(width: 6),
                  ],
                  Text(label, style: GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 12)),
                ],
              ),
            ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Cartão de Opção Rápida (Idêntico ao _CartaoOpcao do Triforce)
  // ────────────────────────────────────────────────────────────────────
  Widget _buildOptionCard({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isRecommended = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TouchScaleEffect(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isRecommended
                ? const Color(0xFF10B981).withValues(alpha: 0.12)
                : const Color(0xFF141A28),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isRecommended
                  ? const Color(0xFF10B981)
                  : Colors.white.withValues(alpha: 0.1),
              width: isRecommended ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        if (isRecommended)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '💡 Sugerido',
                              style: GoogleFonts.inter(
                                color: const Color(0xFF6EE7B7),
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        color: Colors.white60,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: isRecommended ? const Color(0xFF10B981) : Colors.white38,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Área de Interação e Input Inferior
  // ────────────────────────────────────────────────────────────────────
  Widget _buildInteractiveInputArea() {
    // Modo Menu Inicial
    if (_isHomeMenu) {
      return Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0E131F),
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildOptionCard(
              title: '👤 Nova Matrícula de Aluno',
              subtitle: 'Cadastro completo de membro, planos, fotos e credenciais de acesso',
              isRecommended: true,
              onTap: () => _switchFluxo('cadastrar_membro'),
            ),
            _buildOptionCard(
              title: '🥋 Nova Turma / Grade',
              subtitle: 'Crie horário, modalidade, professor e limite de vagas',
              onTap: () => _switchFluxo('cadastrar_turma'),
            ),
            _buildOptionCard(
              title: '🎯 Nova Oportunidade / Lead',
              subtitle: 'Adicione um potencial aluno ao pipeline comercial',
              onTap: () => _switchFluxo('cadastrar_lead'),
            ),
            _buildOptionCard(
              title: '🏆 Novo Evento / Seminário / Graduação',
              subtitle: 'Crie campeonatos, exames de faixas, workshops ou aulões',
              onTap: () => _switchFluxo('cadastrar_evento'),
            ),
            const SizedBox(height: 6),
            _buildTextInput(hint: 'Ou digite um comando: "aluno Rodrigo", "evento Copa"...'),
          ],
        ),
      );
    }

    final step = _currentStep;
    if (step == null) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0E131F),
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Botão Voltar uma pergunta e Pular (quando etapa de texto for opcional)
          if (_visitedIndices.length > 1 || (step.isOptional && step.inputType == _FitbotInputType.text))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  if (_visitedIndices.length > 1)
                    GestureDetector(
                      onTap: _voltarPasso,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.arrow_back_rounded, size: 14, color: Color(0xFF10B981)),
                          const SizedBox(width: 4),
                          Text(
                            'Voltar uma pergunta',
                            style: GoogleFonts.inter(
                              color: const Color(0xFF10B981),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  if (step.isOptional && step.inputType == _FitbotInputType.text)
                    GestureDetector(
                      onTap: () => _handleUserResponse('', 'Pular'),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Pular',
                            style: GoogleFonts.inter(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded, size: 14, color: Colors.white70),
                        ],
                      ),
                    ),
                ],
              ),
            ),

          // Opções rápidas ou chips
          if (step.inputType == _FitbotInputType.choice && step.optionsBuilder != null)
            _buildChoiceOptions(step),

          if (step.inputType == _FitbotInputType.multipleChoice && step.optionsBuilder != null)
            _buildMultipleChoiceOptions(step),

          if (step.inputType == _FitbotInputType.photo)
            _buildPhotoOptions(),

          // Campo de digitação de texto/número sempre disponível
          _buildTextInput(hint: step.hint),
        ],
      ),
    );
  }

  Widget _buildChoiceOptions(_FitbotStep step) {
    final options = step.optionsBuilder!(_formData);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: options.map((opt) {
          return _buildPillButton(
            opt.label,
            () => _handleUserResponse(opt.value, opt.label),
            color: opt.color,
            icon: opt.icon,
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMultipleChoiceOptions(_FitbotStep step) {
    final options = step.optionsBuilder!(_formData);

    return Container(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((opt) {
              final isSelected = _selectedMultiple.contains(opt.value);
              return FilterChip(
                label: Text(opt.label),
                selected: isSelected,
                selectedColor: const Color(0xFF10B981),
                backgroundColor: Colors.white.withValues(alpha: 0.05),
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : Colors.white70,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selectedMultiple.add(opt.value);
                    } else {
                      _selectedMultiple.remove(opt.value);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (step.isOptional)
                TextButton(
                  onPressed: () => _handleUserResponse([], 'Nenhuma turma no momento'),
                  child: const Text('Pular', style: TextStyle(color: Colors.white38, fontSize: 12)),
                ),
              const SizedBox(width: 8),
              TouchScaleEffect(
                onTap: () {
                  final list = _selectedMultiple.toList();
                  final label = list.isEmpty
                      ? 'Nenhuma turma selecionada'
                      : '${list.length} turma(s) selecionada(s)';
                  _handleUserResponse(list, label);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Continuar (${_selectedMultiple.length})',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoOptions() {
    return Container(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: TouchScaleEffect(
              onTap: _isUploadingPhoto ? null : () => _pickPhoto(ImageSource.camera),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(CupertinoIcons.camera_fill, color: Color(0xFF10B981), size: 16),
                    const SizedBox(width: 6),
                    Text('Tirar Foto', style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TouchScaleEffect(
              onTap: _isUploadingPhoto ? null : () => _pickPhoto(ImageSource.gallery),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(CupertinoIcons.photo_fill, color: Color(0xFF06B6D4), size: 16),
                    const SizedBox(width: 6),
                    Text('Galeria', style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _isUploadingPhoto ? null : () => _handleUserResponse(null, 'Pular foto'),
            child: const Text('Pular', style: TextStyle(color: Colors.white54, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildTextInput({String? hint}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: TextField(
                controller: _textController,
                focusNode: _focusNode,
                style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
                textInputAction: TextInputAction.send,
                onSubmitted: (val) {
                  if (val.trim().isNotEmpty) _processFreeFormInput(val.trim());
                },
                decoration: InputDecoration(
                  hintText: hint ?? 'Digite sua resposta ou comando...',
                  hintStyle: GoogleFonts.inter(color: Colors.white38, fontSize: 13),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          TouchScaleEffect(
            onTap: () {
              final val = _textController.text.trim();
              if (val.isNotEmpty) _processFreeFormInput(val);
            },
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(CupertinoIcons.arrow_up, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────
// Botão Flutuante (Launcher) no Canto da Tela
// ────────────────────────────────────────────────────────────────────

class FitflowBotFloatingLauncher extends StatefulWidget {
  final VoidCallback? onTap;

  const FitflowBotFloatingLauncher({
    super.key,
    this.onTap,
  });

  @override
  State<FitflowBotFloatingLauncher> createState() => _FitflowBotFloatingLauncherState();
}

class _FitflowBotFloatingLauncherState extends State<FitflowBotFloatingLauncher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TouchScaleEffect(
      onTap: widget.onTap ?? () => abrirFitflowBot(context, fluxo: 'cadastrar_membro'),
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF0D9488),
                  Color(0xFF10B981),
                  Color(0xFF059669),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.35 * _pulseAnimation.value),
                  blurRadius: 18 * _pulseAnimation.value,
                  spreadRadius: 2,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(
                    Icons.smart_toy_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                  Positioned(
                    right: -3,
                    top: -3,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF22C55E).withValues(alpha: 0.8),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

