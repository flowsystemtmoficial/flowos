import test from 'node:test';
import assert from 'node:assert/strict';
import {createSocialAccountsService, normalizeSocialAccount} from './social-accounts.js';

test('normalizes identifiers and rejects invalid accounts', () => {
  assert.deepEqual(normalizeSocialAccount({platform:'instagram',name:' FGA ',identifier:'@FGA.360'}), {platform:'instagram',name:'FGA',identifier:'fga.360'});
  assert.equal(normalizeSocialAccount({platform:'whatsapp',name:'Vendas',identifier:'+55 (88) 99999-9999'}).identifier, '5588999999999');
  for (const args of [
    {platform:'other',name:'FGA',identifier:'fga'},
    {platform:'instagram',name:'',identifier:'fga'},
    {platform:'instagram',name:'FGA',identifier:'https://example.com'},
    {platform:'whatsapp',name:'FGA',identifier:'123'},
  ]) assert.throws(() => normalizeSocialAccount(args));
});

test('every account operation scopes its SQL by authenticated owner', async () => {
  const calls = [];
  const service = createSocialAccountsService({query:async(sql,params) => { calls.push({sql,params}); return {rows:[{id:'account'}]}; }});
  await service.list('owner@example.com');
  await service.save('owner@example.com',{platform:'instagram',name:'FGA',identifier:'fga'});
  await service.save('owner@example.com',{id:'account',platform:'instagram',name:'FGA 360',identifier:'fga.360'});
  await service.remove('owner@example.com',{id:'account'});
  for (const call of calls.slice(1)) {
    assert.match(call.sql,/owner_email/);
    assert.ok(call.params.includes('owner@example.com'));
  }
});

test('does not report success when updating or removing another owner account', async () => {
  const service = createSocialAccountsService({query:async() => ({rows:[]})});
  await assert.rejects(service.save('owner',{id:'other',platform:'instagram',name:'FGA',identifier:'fga'}), /não encontrada/);
  await assert.rejects(service.remove('owner',{id:'other'}), /não encontrada/);
});
