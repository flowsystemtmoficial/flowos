import {alinhamentoPool} from '../db_alinhamento.js';
import {requireOwner} from './alinhamento_routes.js';
import {createMemoryService} from '../mentor/memory-service.js';
const service=createMemoryService(alinhamentoPool);
const owned=operation=>async(req,args={})=>{const owner=await requireOwner(req);await service.ready();return service[operation](owner,args);};
export const memoryQueries={'ai:triforceMemoryList':owned('list')};
export const memoryMutations={'ai:triforceMemorySave':owned('save'),'ai:triforceMemoryDelete':owned('remove')};
