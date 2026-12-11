# Features Module 🧩

As `features` representam os módulos funcionais do FightFlow. Elas consomem os componentes definidos em `core`.

## Divisão de Módulos

### 1. `auth/`
Fluxo de entrada, recuperação de senha e onboarding.

### 2. `admin/`
Tudo relacionado à gestão:
- `dashboard_page.dart`: Visão geral da academia.
- `members_page.dart`: Listagem e edição de alunos.
- `financeiro_page.dart`: Fluxo de caixa e faturamento.

### 3. `student/`
Focado na experiência do praticante:
- `student_dashboard_page.dart`: Treinos e metas.
- `student_attendance_page.dart`: Histórico de presença.
- `graduation_journey_page.dart`: Caminho até a próxima faixa.

## Estrutura Recomendada para Novas Features
Ao criar uma nova feature, siga este padrão:
```
nova_feature/
├── widgets/      # Widgets locais da feature
├── data/         # Repositórios ou DataSources específicos (se não forem globais)
└── feature_page.dart
```
