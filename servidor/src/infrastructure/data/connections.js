import {randomBytes,createHash} from 'node:crypto';
const tokenHash=token=>createHash('sha256').update(String(token)).digest('hex');
export const dataId=value=>{
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value||''))throw new Error('Identificador inválido.');return value;
};
export const createDataConnections=(db,sources)=>{
 const infrastructure=async(owner,id)=>{
  const row=(await db.query('SELECT id,name,owner_email FROM aln_business_infrastructures WHERE id=$1 AND owner_email=$2',[dataId(id),owner])).rows[0];
  if(!row)throw new Error('Infraestrutura indisponível.');return row;
 };
 const request=async(owner,id)=>{
  await infrastructure(owner,id);
  if((await db.query('SELECT 1 FROM infra_data_connections WHERE infrastructure_id=$1',[id])).rowCount)throw new Error('Desconecte a origem atual antes de solicitar outra conexão.');
  const code=randomBytes(24).toString('base64url');
  await db.query('UPDATE infra_data_requests SET used_at=now() WHERE infrastructure_id=$1 AND used_at IS NULL',[id]);
  await db.query('INSERT INTO infra_data_requests(token_hash,infrastructure_id,owner_email) VALUES($1,$2,$3)',[tokenHash(code),id,owner]);
  return {code,expiresIn:900};
 };
 const preview=async code=>{
  if(!/^[\w-]{32}$/.test(code||''))throw new Error('Código inválido ou expirado.');
  const row=(await db.query(`SELECT r.*,i.name FROM infra_data_requests r JOIN aln_business_infrastructures i ON i.id=r.infrastructure_id AND i.owner_email=r.owner_email
   WHERE token_hash=$1 AND used_at IS NULL AND expires_at>now()`,[tokenHash(code)])).rows[0];
  if(!row)throw new Error('Código inválido ou expirado.');return row;
 };
 const approve=async(scope,code)=>{
  const pending=await preview(code),source=sources.fitflow;
  const grant={approved_by:scope.actor,organization_id:scope.organizationId};
  if(!await source.authorized(grant))throw new Error('Administrador sem acesso ao CT.');
  const org=await source.organization(scope.organizationId);if(!org)throw new Error('CT indisponível.');
  const client=await db.connect();
  try{
   await client.query('BEGIN');
   const consumed=await client.query('UPDATE infra_data_requests SET used_at=now() WHERE token_hash=$1 AND used_at IS NULL AND expires_at>now() RETURNING infrastructure_id',[pending.token_hash]);
   if(!consumed.rowCount)throw new Error('Código inválido ou já utilizado.');
   const connection=(await client.query(`INSERT INTO infra_data_connections(owner_email,infrastructure_id,app,organization_id,organization_name,approved_by)
    VALUES($1,$2,'fitflow',$3,$4,$5) RETURNING id`,[pending.owner_email,pending.infrastructure_id,org.id,org.name,scope.actor])).rows[0];
   await client.query("INSERT INTO infra_data_audit(connection_id,actor,operation,details) VALUES($1,$2,'approved',$3)",[connection.id,scope.actor,{infrastructureId:pending.infrastructure_id,organizationId:org.id}]);
   await client.query('COMMIT');return {success:true,organizationName:org.name,infrastructureName:pending.name};
  }catch(error){await client.query('ROLLBACK');if(error.code==='23505')throw new Error('Esta infraestrutura já tem uma conexão.');throw error;}finally{client.release();}
 };
 const connection=async(owner,id)=>{
  await infrastructure(owner,id);
  return (await db.query('SELECT * FROM infra_data_connections WHERE infrastructure_id=$1 AND owner_email=$2',[id,owner])).rows[0];
 };
 const revoke=async(owner,id)=>{
  const row=await connection(owner,id);if(!row)return {success:true};
  await db.query(`WITH removed AS (DELETE FROM infra_data_connections WHERE id=$1 AND owner_email=$2 RETURNING infrastructure_id,organization_id)
   INSERT INTO infra_data_audit(actor,operation,details) SELECT $2,'revoked',jsonb_build_object('infrastructureId',infrastructure_id,'organizationId',organization_id) FROM removed`,[row.id,owner]);return {success:true};
 };
 return {infrastructure,request,preview,approve,connection,revoke};
};
