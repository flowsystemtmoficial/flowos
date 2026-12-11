import { randomUUID } from 'node:crypto';
import { communicationsPool as db } from './database.js';

export const validateReceiptMedia = (base64,mime) => {
  if (!['image/jpeg','image/png','application/pdf'].includes(mime)) throw new Error('Envie uma imagem JPG/PNG ou PDF de até 5 MB.');
  const encoded=String(base64 || '').split(',').pop();
  if (encoded.length>7*1024*1024 || !/^[A-Za-z0-9+/]*={0,2}$/.test(encoded)) throw new Error('Arquivo inválido ou maior que 5 MB.');
  const bytes=Buffer.from(encoded,'base64');
  const valid=mime==='application/pdf' ? bytes.subarray(0,5).toString()==='%PDF-' : mime==='image/png' ? bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])) : bytes.subarray(0,3).equals(Buffer.from([255,216,255]));
  if (!valid || !bytes.length || bytes.length>5*1024*1024) throw new Error('Arquivo inválido ou maior que 5 MB.');
  return bytes;
};
export const saveMedia = async (channel,base64,mime,filename='comprovante') => {
  const bytes=validateReceiptMedia(base64,mime),id=randomUUID();
  const name=String(filename).replace(/[^a-zA-Z0-9._-]/g,'_').slice(0,80) || 'comprovante';
  await db.query('INSERT INTO comm_media(id,channel_id,mime,filename,bytes) VALUES($1,$2,$3,$4,$5)',[id,channel.id,mime,name,bytes]);
  return id;
};
export const loadMedia = async (channel,id) => (await db.query('SELECT mime,filename,bytes FROM comm_media WHERE channel_id=$1 AND id=$2',[channel.id,id])).rows[0];
