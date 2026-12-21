"""Ajusta o site da API e o nginx.conf para receber o IP real. Uso: edit_config.py SITE NGINX_CONF STREAM_CONF"""
import re
import sys

site_path, nginx_path, stream_path = sys.argv[1:4]


def read(path):
    with open(path, encoding='utf-8') as f:
        return f.read()


def write(path, text):
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)


def replace_once(text, old, new):
    if text.count(old) != 1:
        sys.exit(f'Esperava exatamente um "{old.strip()}"; a configuração mudou, nada foi aplicado.')
    return text.replace(old, new)


site = replace_once(
    read(site_path),
    '    listen 127.0.0.1:4433 ssl;\n',
    '    listen 127.0.0.1:4433 ssl proxy_protocol;\n'
    '    set_real_ip_from 127.0.0.1;\n'
    '    real_ip_header proxy_protocol;\n',
)

# /mcp continua vendo 127.0.0.1, como hoje: com o IP real, MCP_ALLOWED_IPS passaria a bloquear.
start = site.index('location /mcp {')
end = site.index('}', start)
block = site[start:end]
block = replace_once(block, 'X-Real-IP $remote_addr;', 'X-Real-IP 127.0.0.1;')
block = replace_once(block, 'X-Forwarded-For $proxy_add_x_forwarded_for;', 'X-Forwarded-For 127.0.0.1;')
site = site[:start] + block + site[end:]

# Cada cliente passa a ocupar o dobro de conexões no Nginx.
nginx, changed = re.subn(r'worker_connections\s+\d+;', 'worker_connections 4096;', read(nginx_path))
if changed != 1:
    sys.exit('Esperava exatamente um worker_connections; nada foi aplicado.')
nginx = nginx.rstrip('\n') + f'\nworker_rlimit_nofile 10000;\ninclude {stream_path};\n'

write(site_path, site)
write(nginx_path, nginx)
