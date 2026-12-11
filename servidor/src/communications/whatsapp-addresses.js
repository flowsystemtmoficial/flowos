export function whatsappAddresses(jid) {
  const match=/^55(\d{2})(9?\d{8})@s\.whatsapp\.net$/.exec(jid||'');
  if(!match)return [jid];
  const digits=match[2].length===9?match[2].slice(1):match[2];
  return [`55${match[1]}${digits}@s.whatsapp.net`,`55${match[1]}9${digits}@s.whatsapp.net`];
}
export const whatsappAddressKey=jid=>whatsappAddresses(jid)[0];
export const sameWhatsappAddress=(first,second)=>Boolean(first && second && whatsappAddressKey(first)===whatsappAddressKey(second));
