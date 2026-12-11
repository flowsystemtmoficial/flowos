# Slot 02: Usuários Sentinela GPS no Triforce Operação (Plataformas)

## 🎯 Objetivo
Disponibilizar a gestão completa de clientes/usuários do Sentinela GPS dentro do módulo de Plataformas [SAAS] no Triforce Operação, espelhando os padrões visuais e funcionais da gestão de usuários do FitFlow.

## 👤 Persona / Stakeholder
- Gestor de Operações do Sentinela GPS e Diretor de Operações FGA.

## 📋 Cenários de Aceitação
1. **Menu Lateral**:
   - Sob `Plataformas [SAAS]`, logo após o FitFlow, deve haver o item expansível `Sentinela GPS` com ícone temático (`Icons.gps_fixed_rounded` ou `Icons.navigation_rounded`).
   - Ao expandir, exibe o subitem `Usuários` com ícone `Icons.people_outline_rounded`.
   - Clicar em `Usuários` navega para `/alinhamento/operacao/plataformas/sentinela/usuarios`.

2. **Dashboard de Usuários (`TriforceSentinelaUsersScreen`)**:
   - KPIs no topo: Total de Clientes, Clientes Ativos, Inativos, e Total de Veículos Rastreados.
   - Barra de busca universal (busca por Nome, E-mail, Telefone, Documento/CPF/CNPJ).
   - Filtros rápidos de status: Todos, Ativos, Inativos.
   - Tabela responsiva com:
     - Avatar/Iniciais do cliente;
     - Nome completo e badge de status (Ativo em verde neon, Inativo em cinza/vermelho);
     - Contato (E-mail e Telefone com link/botão para WhatsApp direto);
     - Veículos vinculados (badge com contador e placas);
     - Ações rápidas (Ver Detalhes, Copiar dados).

3. **Detalhes do Cliente (`TriforceSentinelaUserDetailScreen`)**:
   - Modal ou tela de detalhes contendo:
     - Dados cadastrais do cliente;
     - Lista dos veículos rastreados vinculados (placa, modelo, IMEI/rastreador, status);
     - Botão de contato rápido e notas operacionais.

4. **Tratamento de Estados**:
   - Loading com skeletons/shimmer ou CircularProgressIndicator na cor neon do Sentinela (`#00E5FF`).
   - Empty State quando nenhum cliente for encontrado na busca.
   - Tratamento de erro com botão de "Tentar Novamente".
