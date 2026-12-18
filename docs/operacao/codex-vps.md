# Acesso remoto do Codex à VPS

A ponte usa `https://api.fgaos.com.br/mcp` e lê o token de `servidor/.env`
independentemente da pasta em que o Codex iniciar o processo. A configuração
global do Codex contém somente os caminhos do Node e da ponte, sem credenciais.

## Neste computador

1. Em `servidor/.env`, preencher `MCP_SECRET_TOKEN` com o mesmo valor existente
   em `/root/servidor_tcp/.env` na VPS. Também pode copiar somente essa variável
   do computador anterior. Nunca enviar o token pelo chat ou adicioná-lo ao Git.
2. Reiniciar o Codex para carregar o servidor MCP `fgaos-vps` já registrado.
3. Solicitar um diagnóstico de leitura da VPS antes de realizar alterações.

Se precisar registrar novamente, no PowerShell:

```powershell
codex mcp add fgaos-vps -- 'C:\Program Files\nodejs\node.exe' 'C:\Users\gabriel.vasconcelos\Documents\GitHub\flowos\servidor\scripts\admin\mcp-bridge.js'
```

## Falhas de conexão

- Token ausente: preencher a variável local e reiniciar o Codex.
- HTTP 401: conferir se o token local é igual ao da VPS.
- HTTP 403 por IP: incluir o IP público deste computador em `MCP_ALLOWED_IPS`
  na VPS, preservando os demais IPs autorizados, e reiniciar a API.
- HTTP 403 ao alterar: o token é somente leitura; usar o token de mutação.

## Recepção digital

O token MCP autoriza manutenção da VPS; ele não substitui o `JWT_SECRET`
usado pelo login do FitFlow. Não copiar o arquivo local inteiro para a VPS.
Preservar as variáveis já existentes no servidor. Configurar ou alterar
`JWT_SECRET` invalida sessões anteriores; os usuários precisarão entrar novamente.
