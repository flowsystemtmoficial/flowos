FROM evoapicloud/evolution-api:v2.3.7@sha256:1bd8afc4a6cf48822e6cf02469aeae7bd35a12a6b616eacd1291926307f4d339
COPY infra/evolution/patch-list.mjs /tmp/fga-patch-list.mjs
RUN node /tmp/fga-patch-list.mjs
COPY infra/evolution/patch-interactive.mjs /tmp/fga-patch-interactive.mjs
RUN node /tmp/fga-patch-interactive.mjs && node --check /evolution/dist/main.js
COPY infra/evolution/baileys-rc14.patch /tmp/fga-baileys.patch
RUN apk add --no-cache patch && mkdir /tmp/fga-baileys && cd /tmp/fga-baileys \
    && NODE_OPTIONS=--max-old-space-size=256 npm install --ignore-scripts --legacy-peer-deps --no-audit --no-fund baileys@7.0.0-rc14 \
    && cp -a node_modules/baileys/. /evolution/node_modules/baileys/ \
    && mkdir -p /evolution/node_modules/baileys/node_modules \
    && find node_modules -mindepth 1 -maxdepth 1 ! -name baileys -exec cp -a {} /evolution/node_modules/baileys/node_modules/ \; \
    && cd /evolution && patch -p1 < /tmp/fga-baileys.patch \
    && node --check node_modules/baileys/lib/Socket/socket.js \
    && node --check node_modules/baileys/lib/Socket/messages-recv.js \
    && node --input-type=module -e "await import('baileys')"

COPY infra/evolution/patch-button-heading.mjs /tmp/fga-patch-button-heading.mjs
RUN node /tmp/fga-patch-button-heading.mjs && node --check /evolution/dist/main.js
