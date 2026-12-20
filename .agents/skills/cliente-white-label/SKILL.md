---
name: cliente-white-label
description: Coloca no ar o app white-label de um cliente (GrillFlow, FitFlow, Agenda OS, AutoFlow ou ImobGrowth) com nome, cores, ícone e APK próprios, ou publica uma versão nova dele. Use sempre que o Gabriel falar em app de cliente, marca própria, APK de restaurante, academia ou barbearia, ou onboarding white-label.
---

# Cliente white-label

A marca do cliente mora **no banco**, na organização dele. `frontend/clients/<slug>/config.json` é uma cópia local:
o `build_client.sh` a sobrescreve com a resposta da API. Corrigir só o JSON não muda o app publicado.

## 1. Dados necessários

Pergunte de uma vez só o que faltar: produto, nome do app, slug, cor primária e secundária (hex), logo quadrada em PNG
(1024x1024) e vídeo de login, se houver.

- **Slug e package id são definitivos.** Trocar o package id cria outro app: quem já instalou não recebe atualização.
- Confirme com o Gabriel o slug, o nome e o package id antes do primeiro APK.

## 2. Organização e marca

1. Veja se a organização existe e o que a API devolve:
   `https://api.fgaos.com.br/api/<produto>/whitelabel/config?slug=<slug>`, com `<produto>` = `grillflow`, `fitflow`,
   `barberflow`, `autoflow` ou `imobgrowth`. Resposta 404 significa organização inexistente.
2. Se faltar organização ou marca, oriente o cadastro pelo painel. Não escreva no banco de produção sem pedido explícito.
3. Compare a resposta com o briefing. Campo vazio cai no padrão do produto (cor e package id), sem erro.

## 3. Cópia local (opcional)

Só é necessária para rodar ou compilar localmente. Parta do modelo do produto:

| Produto | Modelo | `--ecosystem` |
|---|---|---|
| FitFlow | `frontend/clients/_template/` | `fitflow` |
| Agenda OS | `frontend/clients/_template_barberflow/` | `barberflow` |
| GrillFlow | `frontend/clients/_template_grillflow/` | `grillflow` |
| AutoFlow | `frontend/clients/autoflow/` | `autoflow` |

Crie `frontend/clients/<slug>/config.json` e `icon.png`.

## 4. Testar a marca

Em `frontend/`, no Git Bash:

```bash
FLOWOS_API_URL=https://api.fgaos.com.br ./build_client.sh <slug> run-web --ecosystem <produto>
```

Sem `FLOWOS_API_URL`, o script procura a API em `localhost:4000` e, se não achar, usa o JSON local. Confira nome, cores,
logo e login. O script altera arquivos temporariamente e os restaura no fim: rode `git status` depois e não deixe sobras.

## 5. Gerar e publicar o APK

Os workflows compilam **e publicam** para os aparelhos dos clientes. Dispare só com pedido do Gabriel.

| Produto | Workflow | Observações |
|---|---|---|
| GrillFlow | `build-grillflow-apk.yml` | `slug=grillflow-<cliente>` e `orgSlug=<cliente>`. Nome, cores, ícone e package id vêm da API |
| ImobGrowth | `build-imobgrowth-apk.yml` | Tem `orgSlug`. Leia o arquivo antes de disparar |
| FitFlow | `build-fitflow-apk.yml` | Nome, package id e cores são digitados nos campos. **Não troca o ícone** |
| AutoFlow | `build-autoflow-apk.yml` | Só o app padrão, sem marca de cliente |
| Agenda OS | não há workflow | Só pelo `build_client.sh` |

- `versionCode` precisa ser maior que o último publicado, senão o aparelho não atualiza.
- `force=true` obriga todos a atualizar: use só se o Gabriel pedir.
- O `build_client.sh <slug> apk` também publica em `/baixar` ao terminar. No Windows ele falha ao gerar o ícone,
  porque o Git Bash não tem `flock`: use Linux, WSL ou o workflow.

## 6. Conferência e entrega

1. `gh run list` mostra o workflow concluído com sucesso.
2. O cliente aparece na página de download com nome e ícone certos.
3. Instalado no aparelho, o app abre com a marca do cliente e entra na organização dele, sem dados de outra.
4. Entregue ao Gabriel o link, a versão publicada e uma mensagem curta de WhatsApp para o cliente. Não envie por ele.
