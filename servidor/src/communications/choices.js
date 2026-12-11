const option=(label,value=label)=>({label:String(label).slice(0,20),value:String(value)});

export function replyChoices(text) {
  if (/Você quer saber sobre horários, planos, aplicativo ou mensalidades/i.test(text))return [option('Horários','1'),option('Planos','2'),option('Aplicativo','3'),option('Mensalidades','5')];
  if (/escreva \*pular\*/i.test(text)) return [option('Pular','pular')];
  if (/\*Preciso de acesso\*/i.test(text)) return [option('Preciso de acesso'),option('Já consegui','SIM'),option('Menu','MENU')];
  const numbered=[...text.matchAll(/^\*(\d+)\*\s*[·—]\s*(.+)$/gm)];
  if (numbered.length) return [...numbered.map(([,value,label])=>{
    const invoice=/^(R\$[\s\d.,]+) · vence em (\d{2}\/\d{2})/.exec(label);
    return option(invoice ? `${invoice[1].trim()} · ${invoice[2]}` : label,value);
  }),...(text.includes('*MENU ALUNO*') ? [option('Menu do aluno','MENU ALUNO')] : [])];
  if (/Qual modalidade/i.test(text)) {
    const bullets=[...text.matchAll(/^• \*([^*]+)\*$/gm)].map(match=>match[1]);
    const names=bullets.length ? bullets : text.split('\n').at(-1).split(' · ');
    return names.filter(name=>name && !name.includes('cadastradas')).map(name=>option(name));
  }
  if (/Qual dia da semana/i.test(text)) return ['segunda-feira','terça-feira','quarta-feira','quinta-feira','sexta-feira','sábado','domingo'].map(day=>option(day));
  if (/adulto ou para uma criança/i.test(text)) return [option('Adulto','adulto'),option('Criança / juvenil','infantil')];
  if (/Qual período fica melhor/i.test(text)) return ['manhã','tarde','noite'].map(period=>option(period));
  if (/\*SIM\*.*\*NÃO\*/i.test(text)) return [option('Sim','SIM'),option('Não','NÃO')];
  if (/outro dia\?/i.test(text)) return [option('Outro dia','trocar dia'),option('Menu','MENU')];
  if (/\*2\* para planos/i.test(text)) return [option('Planos','2'),option('Aplicativo','APP'),option('Menu','MENU')];
  if (/escreva \*5\*|Para consultar e pagar pelo Pix/i.test(text)) return [option('Mensalidades','5'),option('Menu','MENU')];
  if (/O que você precisa\?|Continuo por aqui para ajudar/i.test(text)) return [option('Horários','1'),option('Planos','2'),option('Mensalidades','5')];
  if (/MENU/i.test(text)) return [option('Menu','MENU')];
  return [];
}

export function choicePage(interactive,id) {
  const choices=interactive?.choices;
  if (!Array.isArray(choices) || !choices.length || choices.length>100 || !/^[0-9a-f-]{36}$/.test(id || '')) return null;
  const page=Number.isInteger(interactive.page) ? interactive.page : 0;
  const pages=choices.length>3 ? Math.ceil(choices.length/2) : 1;
  if (page<0 || page>=pages) return null;
  const size=pages>1 ? 2 : 3;
  const buttons=choices.slice(page*size,page*size+size).map((choice,index)=>({type:'reply',displayText:choice.label.slice(0,20),id:`fga:pick:${id}:${page*size+index}`}));
  if (pages>1) buttons.push({type:'reply',displayText:'Mais opções',id:`fga:page:${id}:${(page+1)%pages}`});
  return buttons;
}
