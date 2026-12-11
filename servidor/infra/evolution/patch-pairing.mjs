import { readFileSync, writeFileSync } from 'node:fs';
const root = '/evolution/node_modules/baileys/';
const version = JSON.parse(readFileSync(root+'package.json','utf8')).version;
if (version !== '7.0.0-rc.9') throw new Error('Patch requires Baileys 7.0.0-rc.9');
const replace = (source, from, to) => {
  if (!source.includes(from) || source.indexOf(from)!==source.lastIndexOf(from)) throw new Error('Unexpected upstream source');
  return source.replace(from,to);
};
let socket=readFileSync(root+'lib/Socket/socket.js','utf8');
socket=replace(socket,'    // QR gen','    let refreshPairingQR;\n    // QR gen');
socket=replace(socket,'        const advB64 = creds.advSecretKey;', '        let currentPairingRef;\n        refreshPairingQR = () => {\n            if (currentPairingRef && ws.isOpen) ev.emit("connection.update", { qr: [currentPairingRef, noiseKeyB64, identityKeyB64, creds.advSecretKey].join(",") });\n        };');
socket=replace(socket,"            const qr = [ref, noiseKeyB64, identityKeyB64, advB64].join(',');\n            ev.emit('connection.update', { qr });","            currentPairingRef = ref;\n            refreshPairingQR();");
socket=replace(socket,'    // device paired for the first time',`    ws.on('CB:notification,type:companion_reg_refresh', (node) => {
        if (creds.me) return;
        if (!getBinaryNodeChild(node, 'companion_reg_refresh') && !getBinaryNodeChild(node, 'pair-device-rotate-qr')) return;
        creds.advSecretKey = randomBytes(32).toString('base64');
        ev.emit('creds.update', { advSecretKey: creds.advSecretKey });
        refreshPairingQR?.();
    });
    // device paired for the first time`);
let recv=readFileSync(root+'lib/Socket/messages-recv.js','utf8');
recv=replace(recv,"                const linkCodeCompanionReg = getBinaryNodeChild(node, 'link_code_companion_reg');","                const linkCodeCompanionReg = getBinaryNodeChild(node, 'link_code_companion_reg');\n                if (!getBinaryNodeChildBuffer(linkCodeCompanionReg, 'primary_identity_pub')) break;");
writeFileSync(root+'lib/Socket/socket.js',socket);
writeFileSync(root+'lib/Socket/messages-recv.js',recv);
console.log('FGA pairing compatibility patch applied');
