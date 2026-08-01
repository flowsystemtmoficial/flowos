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

### Next.js (Web/Landing Page)
- A landing page fica no diretório `pagina`.
- Para rodar o Next.js: O comando no `run.sh` deve executar `cd pagina && npm run dev`.

## Modificando o run.sh
1. Se for pedido para adicionar uma nova build, use comandos Bash claros (com `case` para menus) no `run.sh`.
2. Forneça cores nos logs do bash (usando códigos ANSI) para melhor experiência de terminal (DX).
3. Não quebre as funções pré-existentes. Sempre adicione novas opções ao menu atual.
