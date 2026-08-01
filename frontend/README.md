# FlowOS - Enterprise B2B Platform 🌊

Bem-vindo ao **FlowOS**, o nosso Monorepo construído com **Flutter** e arquitetura de **Flavors** que dá vida aos nossos SaaS B2B: **BarberFlow** e **GuardianTracker**.

Esta arquitetura permite manter uma única base de código nativa, enquanto compila aplicativos para segmentos de mercado isolados com Bancos de Dados e Autenticadores independentes (Convex e Clerk).

## 🚀 1. Clonando e Configurando o Ambiente

Por razões de segurança, os arquivos com as chaves reais de API (`.env`) **nunca** são versionados no Git.
Para rodar este projeto na sua máquina, siga os passos abaixo:

1. Clone o repositório e entre na pasta frontend:
```bash
git clone <URL_DO_REPOSITORIO>
cd flowOS/frontend
```

2. Instale as dependências:
```bash
flutter pub get
```

3. Configure as Variáveis de Ambiente:
Você precisará criar os arquivos `.env` locais baseados nos nossos exemplos.

Para o **BarberFlow**:
```bash
cp .env.barber.example .env.barber
```
Abra o `.env.barber` e preencha a `CONVEX_URL` e `CLERK_PUBLISHABLE_KEY` com as chaves de Desenvolvimento/Produção da barbearia.

Para o **GuardianTracker**:
```bash
cp .env.tracker.example .env.tracker
```
Abra o `.env.tracker` e preencha as chaves específicas de rastreamento.

## 🛠️ 2. Executando e Compilando os Flavors

Nossa injeção de dependências (`app_config.dart`) descobre automaticamente em qual ecossistema o app deve inicializar. Você só precisa rodar o arquivo de entrada (`main`) correspondente.

### ✂️ Target: BarberFlow

**Para rodar no emulador / modo dev:**
```bash
flutter run -t lib/main_barber.dart
```

**Para compilar (Release APK/AAB):**
```bash
flutter build apk -t lib/main_barber.dart --flavor barber
```

### 🛡️ Target: GuardianTracker

**Para rodar no emulador / modo dev:**
```bash
flutter run -t lib/main_tracker.dart
```

**Para compilar (Release APK/AAB):**
```bash
flutter build apk -t lib/main_tracker.dart --flavor tracker
```

## 🌐 3. Publicando na Vercel (Flutter Web)

O FlowOS está pronto para ser compilado como uma SPA (Single Page Application) e hospedado na Vercel de forma transparente com o **GoRouter**. 

Para compilar qualquer um dos Flavors para Web, utilize o comando (exemplo com BarberFlow):
```bash
flutter build web -t lib/main_barber.dart --web-renderer html --release
```

**No Painel da Vercel:**
1. Configure o projeto e adicione suas variáveis de ambiente na aba Settings.
2. Defina o **Output Directory** como: `build/web`
3. O arquivo `vercel.json` (já incluso no repositório) fará o "rewrite" nativo para proteger o roteamento e não gerar erros 404 ao recarregar a página direto no navegador.

## 🔒 Regras de Segurança
- Nunca adicione propriedades sensíveis ou senhas no código Dart (Hardcoded).
- Todos os segredos devem morar em arquivos `.env`.
- Arquivos de keystore, .p12, e certificados também são estritamente proibidos de subir para o repositório. Use variáveis injetadas na pipeline do GitHub Actions / Codemagic / Fastlane.
- Caso crie um novo Target/Flavor (ex: `FlowImob`), lembre-se de adicionar o `.env.imob.example` e documentar!
