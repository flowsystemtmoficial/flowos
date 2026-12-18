import {readFileSync,writeFileSync,copyFileSync} from 'node:fs';

const file=new URL('../../src/routes/fitflow_routes.js',import.meta.url);
const changes=[
  ['roles, imageStorageId, whatsapp, modalities, password, createAppAccess, isPartnership, username, monthlyAmount, discountAmount, dueDay } = args;', 'roles, imageStorageId, instagram, whatsapp, modalities, password, createAppAccess, isPartnership, username, monthlyAmount, discountAmount, dueDay } = args;'],
  ['(id, organization_id, name, email, phone, whatsapp, modalities, cpf, birth_date, enrollment_date, status, plan_id, category_id, notes, roles, photo_url, payment_status, monthly_amount, discount_amount, final_amount, due_day, created_at, updated_at)', '(id, organization_id, name, email, phone, whatsapp, modalities, cpf, birth_date, enrollment_date, status, plan_id, category_id, notes, roles, photo_url, payment_status, monthly_amount, discount_amount, final_amount, due_day, instagram, created_at, updated_at)'],
  ["VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, NOW(), 'active', $9, $10, $11, $12, $13, 'pending', $14, $15, $16, $17, NOW(), NOW())", "VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, NOW(), 'active', $9, $10, $11, $12, $13, 'pending', $14, $15, $16, $17, $18, NOW(), NOW())"],
  ['[organizationId, name, memberEmail, contactPhone, contactPhone, JSON.stringify(modalities || []), cpf, formattedBirthDate, planId, categoryId, notes, memberRoles, photoUrl, monthlyCents, discountCents, finalCents, memberDueDay]', '[organizationId, name, memberEmail, contactPhone, contactPhone, JSON.stringify(modalities || []), cpf, formattedBirthDate, planId, categoryId, notes, memberRoles, photoUrl, monthlyCents, discountCents, finalCents, memberDueDay,instagram?String(instagram).trim().slice(0,100):null]'],
];
const original=readFileSync(file,'utf8');let next=original;
for(const [before,after] of changes) {
  if(next.includes(after))continue;
  if(next.split(before).length!==2)throw new Error('Versão inesperada da operação de cadastro. Nenhum arquivo foi alterado.');
  next=next.replace(before,after);
}
if(next!==original) {
  copyFileSync(file,new URL(`../../logs/mcp-backups/fitflow_routes.js.instagram.${Date.now()}.bak`,import.meta.url));
  writeFileSync(file,next);
}
console.log('Student Instagram field ready.');
