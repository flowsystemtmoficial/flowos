---
name: flowos-ui-guidelines
description: Diretrizes de design de interface e UI/UX específicas do ecossistema FlowOS (GrillFlow e BarberFlow). Use sempre que for criar ou alterar telas, widgets e componentes visuais.
---

# FlowOS UI Guidelines

O FlowOS é um sistema multi-tenant que hospeda diferentes sistemas no mesmo aplicativo Flutter. 

## Regras Globais
1. **Glassmorphism**: Todos os cartões, modais e containers de destaque devem usar um efeito translúcido e elegante, lembrando vidro fosco (glassmorphism), não apenas cores sólidas opacas (a menos que especificado).
2. **Tema Dark Base**: O sistema como um todo prioriza cores escuras ou um fundo escuro estético.

## GrillFlow (Churrascaria/Restaurante)
1. **Paleta de Cores**: As cores de destaque devem remeter ao tema de churrascaria e fogo (Laranja, Vermelho Brasa, Tons Quentes).
2. **Imagens de Fundo**: Telas principais (como mesas, equipe, cardápio) geralmente têm uma imagem de fundo atmosférica. Exemplo: `assets/capas/grillflow/background-grillfolow.png`.

## BarberFlow (Barbearia)
1. **Paleta de Cores**: As cores de destaque devem ser elegantes, usando Roxo/Lilás, remetendo a um ambiente premium e noturno.
2. **Design**: Foco em agendamentos de tempo e visualização de horários de forma clara e profissional.

## Aplicação Prática em Componentes
- Ao usar o `FlowHeader` ou qualquer componente universal (ex: `SettingsScreen`), garanta que o componente receba o contexto do sistema atual (BarberFlow ou GrillFlow) para adaptar suas cores de destaque automaticamente. 
- Evite código duplicado: Não crie uma tela idêntica de configurações para cada app, use componentes universais responsivos à identidade visual do momento.

## Padrão de Cabeçalho (Header)
1. **Todas as subtelas** devem usar o componente padronizado de título para a AppBar: `FlowAppBarTitle` (localizado em `lib/core/widgets/flow_app_bar_title.dart`) em vez de um simples `Text()`.
2. Este componente contém um ícone com fundo gradiente (Glassmorphism) acompanhado do texto do título.
3. As cores do gradiente desse ícone devem acompanhar a identidade visual do Flavor atual (ex: laranja para GrillFlow, roxo para BarberFlow).
4. Telas principais podem continuar usando o `FlowHeader` (que também implementa essa mesma lógica visual do ícone com gradiente).
