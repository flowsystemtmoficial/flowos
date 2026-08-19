---
name: flowos-build-deploy
description: Procedimentos de compilação, scripts e deploy do FlowOS (incluindo Mobile APKs e Web com Next.js) a partir do run.sh.
---

# Deploy e Execução no FlowOS

O projeto FlowOS possui múltiplos clientes (App Flutter e Web/Next.js). A orquestração das tarefas deve ser preferencialmente gerida via scripts bash na raiz, notavelmente o arquivo `run.sh`.

## Scripts Existentes (`run.sh`)
Ao criar novas opções de inicialização, sempre atualize o `run.sh` na raiz (`/home/dass/Desktop/flowOS/run.sh`). O `run.sh` deve servir como hub principal para a pessoa desenvolvedora.

### Flutter (Mobile)
- Para rodar o app: Deve existir uma opção no `run.sh` que execute `flutter run` apontando para o diretório `frontend`.
- Para gerar APK: O comando é `cd frontend && flutter build apk --release`. O APK gerado ficará em `build/app/outputs/flutter-apk/app-release.apk`. Forneça caminhos claros ao usuário.
- Para gerar AAB: O comando de compilação gera o arquivo bundle para a Play Store. O arquivo resultante é copiado para a Área de Trabalho do desenvolvedor.

### 📦 Versionamento Móvel Dinâmico
- O script [run.sh](file:///home/dass/Desktop/fgaos/run.sh) intercepta os comandos de build do Flutter (`apk` e `appbundle`) e calcula o `versionCode` (`--build-number`) com base no número total de commits do repositório Git:
  ```bash
  local build_number=$(git rev-list --count HEAD 2>/dev/null || echo "3")
  ```
- Esse valor dinâmico sobrescreve a versão estática do `pubspec.yaml` no comando do Flutter:
  ```bash
  flutter build appbundle --flavor "$flavor" -t "$target_file" --build-number="$build_number"
  ```
- Se houver rejeição de build na Play Store por versão conflitante (ex: build gerado na mesma branch sem commits novos), instrua o usuário a fazer um novo commit para incrementar a contagem ou alterar temporariamente o `build_number` direto no `run.sh`.

### Next.js (Web/Landing Page)
- A landing page fica no diretório `pagina`.
- Para rodar o Next.js: O comando no `run.sh` deve executar `cd pagina && npm run dev`.

## Modificando o run.sh
1. Se for pedido para adicionar uma nova build, use comandos Bash claros (com `case` para menus) no `run.sh`.
2. Forneça cores nos logs do bash (usando códigos ANSI) para melhor experiência de terminal (DX).
3. Não quebre as funções pré-existentes. Sempre adicione novas opções ao menu atual.
