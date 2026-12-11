import test from 'node:test';
import assert from 'node:assert/strict';
import { replyChoices,choicePage } from '../src/communications/choices.js';
import { publicMenu } from '../src/communications/fitflow-public.js';

test('all choices retain their value and pagination never exceeds three buttons',()=>{
  const id='11111111-1111-4111-8111-111111111111';
  const choices=replyChoices(publicMenu('CT'));
  for(let page=0;page<3;page++) {
    const buttons=choicePage({choices,page},id);
    assert.equal(buttons.length,3);
    assert.equal(buttons[2].displayText,'Mais opções');
    assert.equal(buttons[0].id,`fga:pick:${id}:${page*2}`);
  }
  assert.equal(replyChoices('Qual dia da semana você prefere?').length,7);
  assert.deepEqual(replyChoices('Responda *SIM* ou *NÃO*.').map(choice=>choice.value),['SIM','NÃO']);
  assert.equal(replyChoices('Qual modalidade você quer consultar?\n• *Boxe*')[0].value,'Boxe');
  assert.equal(choicePage({choices,page:99},id),null);
});
