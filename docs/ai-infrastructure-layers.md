# Padrão de infraestrutura de IA do FGA OS

Toda infraestrutura é organizada em cinco camadas, nesta ordem:

| Camada | Responsabilidade | Evidência esperada |
| --- | --- | --- |
| Dados | Histórico, CRM, canais, memória do negócio e do processo | Fontes identificadas, atualização e contexto rastreáveis |
| Inteligência | Papel do agente, conhecimento da vertical, skills e prompts versionados | Cenários avaliados, limites e versão documentados |
| Orquestração | Fluxos, gatilhos, filas, integrações, SOPs, erros e intervenção humana | Execuções, recuperação de falhas e pontos críticos verificados |
| Interface | WhatsApp, e-mail, telefone, CRM, painel, site e formulários | Jornada do cliente testada nos canais adotados |
| Governança | KPIs, rastreabilidade, revisão, segurança, LGPD e custo | Resultados, consumo e controles conferidos pelo responsável |

O objetivo é transformar dado bruto em contexto, resposta em ação, capacidade interna em experiência para o cliente e operação em resultado comprovado. Cada negócio escolhe seus canais e ferramentas; a presença de um módulo não comprova implantação ou conformidade.

## Arquitetura base AI-first

Cada infraestrutura tem uma arquitetura própria, versionada (`version: 1`, `pattern: ai-first`), que parte do resultado desejado e descreve contexto, decisões, ações, execução, experiência, revisão e medição. O modelo inicial é editável e herdado na clonagem. Atualizações de clientes antigos preservam a arquitetura já salva.

Fluxo base: evento persistido → fila → recuperação de contexto → decisão por agente ou regra → validação de permissões → ferramenta autorizada → resposta no canal → registro do resultado. A governança acompanha todo o fluxo, incluindo identidade, isolamento, custo, auditoria e revisão crítica.

AI-first significa projetar o processo para usar contexto e inteligência desde o início. Decisões determinísticas continuam em regras e serviços; falhas ou ambiguidades têm contingência. Escolher esse padrão não habilita automaticamente IA real, provedores ou permissões. O resultado específico do negócio começa a definir, para evitar metas fictícias.

Na área Business, cada infraestrutura possui plano, responsável, estágio e evidências por camada. Os estágios são pendente, definida, implantada e validada pela equipe. Validação exige plano, responsável e evidência. A prontidão técnica das conexões permanece separada dessa revisão.

Os módulos possuem uma camada principal, independentemente do fornecedor. O assistente TRI coleta os cinco planos ao criar uma infraestrutura. Cadastros existentes recebem camadas pendentes; clientes antigos que não enviam o campo de camadas preservam o plano já salvo. Clonar mantém o plano, mas limpa responsável, evidências e validação para exigir nova verificação no cliente de destino.

## Primeira aplicação: FitFlow

- Dados: cadastro de alunos, planos, horários, mensalidades e histórico de interação do CT.
- Inteligência: recepção por regras e contexto do CT. IA real permanece desativada conforme a decisão atual.
- Orquestração: recebimento, fila, envio, cobrança, atualização de pagamento e conferência pelo administrador.
- Interface: WhatsApp, caixa de conversas e painel do CT.
- Governança: isolamento por organização, eventos auditáveis, deduplicação, consumo e resultados observados.

Esse mapeamento orienta a evolução do produto. Os estágios e as evidências devem refletir verificações efetivas; cadastrar uma infraestrutura não instala provedores, ativa modelos ou certifica os controles.
