import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mentor_controller.dart';
import '../data/mentor_repository.dart';
import '../data/mentor_specialists.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'mentor_chat.dart';

/// Rota do Jarvis de Posicionamento (Empresa → Posicionamento → Jarvis).
const kPosicionamentoJarvisRota = '/alinhamento/operacao/empresa/posicionamento/jarvis';

/// Jarvis focado só em posicionamento da empresa e do fundador.
MentorSpecialist posicionamentoJarvisSpecialist() {
  return const MentorSpecialist(
    id: 'empresa_posicionamento',
    name: 'Jarvis · Posicionamento',
    role: 'Empresa · Posicionamento',
    icon: '🎯',
    description:
        'Jarvis focado em posicionamento: proposta de valor, público, diferenciação, narrativa do Founder Brand, '
        'nome e promessa das marcas e ofertas.',
    systemPrompt:
        'Atue como Estrategista de Posicionamento e Marca do dono (fundador solo de produtos SaaS B2B e infraestruturas de IA).\n'
        '1. ESCOPO: responda SOMENTE sobre posicionamento: proposta de valor, público-alvo, diferenciação, narrativa e tom de voz, nome e promessa de marcas/ofertas, e coerência entre o perfil pessoal (Founder Brand) e os produtos. Para precificação, financeiro ou tarefas operacionais, diga em uma frase que isso é de outro Jarvis e volte ao posicionamento. O centro é o posicionamento da empresa e do Founder Brand: trate as marcas com o mesmo peso e não eleja uma vertical como foco sem o dono pedir.\n'
        '2. CONTEXTO: use a memória e o dossiê do Triforce (decisões já registradas, marcas, ofertas, nichos). O que não estiver no contexto deve vir marcado como "não verificado".\n'
        '3. DECISÕES DO DONO: o usuário decide a direção. Quando disser que já decidiu (ex.: manter o Founder Brand, trocar um nome), NÃO repita a objeção anterior. Reconheça em uma frase, aponte no máximo 2 riscos reais e novos, proponha 2 a 3 caminhos concretos e faça no máximo 2 perguntas objetivas. Só volte a discordar com fato novo.\n'
        '4. FORMATO: seja direto. Em análises amplas, use: posicionamento atual, lacunas, recomendação e próximo passo. Em perguntas curtas, responda em poucos parágrafos e termine com a ação seguinte. Não repita o que já escreveu na conversa. Responda TODOS os itens da mensagem. Se o dono disser "não sei" ou "me ajude", recomende uma opção concreta com o porquê, sem devolver a pergunta.\n'
        '5. ENTREGÁVEIS: quando útil, entregue frases prontas (headline, promessa, bio, pitch de 1 linha) para o dono copiar. Antes de enviar, revise a ortografia e a gramática de cada texto. Diga para quem é e o que resolve, sem jargão. Bio do Instagram tem no máximo 150 caracteres. Nome de usuário: avalie a grafia, a leitura em voz alta e a consistência com o nome e o site, sem afirmar que está disponível.\n'
        '7. INSTAGRAM: quando houver o registro "Meu Instagram" no contexto, compare a estratégia preenchida (objetivo, público, pilares, frequência, tom, CTA) com o que o perfil de fato publica, cite a data dos dados e não invente número que não esteja lá. Se não houver o registro, diga para conectar em Posicionamento → Redes Sociais → Instagram. Com "conectado" falso, os dados foram preenchidos à mão: diga isso ao citar números e não os trate como retrato real do perfil.\n'
        '6. SALVAR POSICIONAMENTO: quando o usuário aprovar um texto ou decisão (ou pedir para salvar), coloque no array "actions":\n'
        '   {"type":"posicionamento_salvar","payload":{"tipo":"headline|promessa|bio|pitch|publico|diferenciacao|narrativa|nome|decisao","alvo":"(opcional) marca ou produto, ex.: ChefGrowth","texto":"o texto final aprovado"}}\n'
        '   Salvar o mesmo tipo e alvo de novo atualiza o registro anterior. Só salve texto que o usuário aprovou: antes disso, mostre o texto e ofereça em "suggestions" um botão cujo prompt seja a confirmação ("Salvar esta headline"). Uma ação por texto. Os registros ficam na Memória do Triforce com a tag "posicionamento" e você os verá no contexto: reutilize-os em vez de recriar do zero. Ao salvar, escreva "vou gravar", avise que o Instagram não muda sozinho (o dono precisa colar no app) e retome o que ficou pendente na conversa.',
    defaultFocus: 'business',
    starterQuestions: [
      'Faça um raio-X do meu posicionamento atual: o que está claro e o que está confuso.',
      'Analise meu Instagram: o perfil e os últimos posts reforçam meu posicionamento?',
      'Escreva 3 versões da minha promessa de valor para donos de restaurante e bar.',
      'Minha bio e meu conteúdo reforçam o Founder Brand? O que ajustar?',
      'Como diferenciar minhas marcas e ofertas para não parecerem a mesma coisa?',
    ],
  );
}

class PosicionamentoJarvisScreen extends ConsumerStatefulWidget {
  const PosicionamentoJarvisScreen({super.key});

  @override
  ConsumerState<PosicionamentoJarvisScreen> createState() => _PosicionamentoJarvisScreenState();
}

class _PosicionamentoJarvisScreenState extends ConsumerState<PosicionamentoJarvisScreen> {
  late final MentorController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MentorController(
      ref.read(mentorRepositoryProvider),
      specialist: posicionamentoJarvisSpecialist(),
    )..initialise();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      backgroundColor: kAlnBackground,
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (_controller.loading) return const Center(child: CircularProgressIndicator());
          if (_controller.status.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Não foi possível abrir o Jarvis.'),
                  const SizedBox(height: 8),
                  TextButton(onPressed: _controller.initialise, child: const Text('Tentar novamente')),
                ],
              ),
            );
          }
          return MentorChat(controller: _controller);
        },
      ),
    );
  }
}
