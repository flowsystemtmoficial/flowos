import {requireFitflowAdmin} from '../communications/access.js';
import {communicationsPool as db} from '../communications/database.js';
import {ensureChannel,audit} from '../communications/repository.js';
import {instagramConfiguration,startInstagramConnection,disconnectInstagram} from '../communications/instagram/connection.js';
import {instagramAccount} from '../communications/instagram/delivery.js';
import {requireInstagram} from '../communications/instagram/config.js';
import {purgeInstagramData} from '../communications/instagram/privacy.js';

export const instagramQueries={
  'communications:getInstagramConfig':async req=>instagramConfiguration(await requireFitflowAdmin(req)),
};
export const instagramMutations={
  'communications:purgeInstagramData':async(req,args)=>purgeInstagramData(await requireFitflowAdmin(req),args.confirmed),
  'communications:updateInstagramConfig':async(req,args)=>{
    const scope=await requireFitflowAdmin(req),channel=await ensureChannel({...scope,provider:'instagram'});
    if(typeof args.enabled!=='boolean')throw new Error('Ativação inválida.');
    if(args.enabled){requireInstagram();if(channel.state!=='open'||!await instagramAccount(channel))throw new Error('Conecte sua conta Instagram antes de ativar.');}
    await db.query('UPDATE comm_channels SET enabled=$2,ai_enabled=false,billing_enabled=false,updated_at=now() WHERE id=$1',[channel.id,args.enabled]);
    if(!args.enabled)await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND direction='out' AND status='queued'",[channel.id]);
    await audit(channel,scope.actor,'instagram_automation_changed',{enabled:args.enabled});return instagramConfiguration(scope);
  },
  'communications:disconnectInstagram':async req=>disconnectInstagram(await requireFitflowAdmin(req)),
};
export const instagramActions={
  'communications:connectInstagram':async req=>startInstagramConnection(await requireFitflowAdmin(req)),
};
