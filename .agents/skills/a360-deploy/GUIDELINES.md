# Guidelines: /a360:deploy — Invariantes de Publicação

1. **Nunca use SSH manual / rsync local na porta 22**:
   - Em redes corporativas com bloqueio de porta 22, use exclusivamente o MCP HTTPS (`fgaos-vps-mcp`) na porta 443.
2. **Nunca use a flag `--web-renderer`**:
   - O SDK Flutter 3.22/3.24+ não suporta mais essa flag.
3. **Sempre restaure arquivos temporários da web**:
   - Após a build web com troca de logos/título, rode `git checkout web/index.html web/manifest.json`.
