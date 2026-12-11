import {requireOwner} from './alinhamento_routes.js';
import {requireFitflowAdmin} from '../communications/access.js';
import {dataSchemaReady,dataConnections,dataService} from '../infrastructure/data/runtime.js';
const owned=operation=>async(req,args={})=>{
 const owner=await requireOwner(req);await dataSchemaReady();return operation(owner,args);
};
const admin=operation=>async(req,args={})=>{
 const scope=await requireFitflowAdmin(req);await dataSchemaReady();return operation(scope,args);
};
export const infrastructureDataQueries={
 'alinhamento:getInfrastructureData':owned(dataService.overview),
 'alinhamento:listInfrastructureRecords':owned(dataService.records),
 'fitflow:listInfrastructureConnections':admin(dataService.fitflowList),
 'fitflow:previewInfrastructureConnection':admin(async(_scope,args)=>{
  const request=await dataConnections.preview(args.code);return {infrastructureName:request.name,ownerEmail:request.owner_email};
 }),
};
export const infrastructureDataMutations={
 'alinhamento:requestInfrastructureConnection':owned((owner,args)=>dataConnections.request(owner,args.infrastructure_id)),
 'alinhamento:disconnectInfrastructureData':owned((owner,args)=>dataConnections.revoke(owner,args.infrastructure_id)),
 'alinhamento:syncInfrastructureData':owned(dataService.sync),
 'alinhamento:saveInfrastructureMemory':owned(dataService.memory),
 'fitflow:approveInfrastructureConnection':admin((scope,args)=>dataConnections.approve(scope,args.code)),
 'fitflow:revokeInfrastructureConnection':admin(dataService.fitflowRevoke),
};
