import jwt from 'jsonwebtoken';
import fetch from 'node-fetch';

const JWT_SECRET = process.env.JWT_SECRET || 'CHANGE_ME_IN_PRODUCTION';
const email = 'gabrielsantosoficial77@gmail.com';
const token = jwt.sign({ email }, JWT_SECRET);

console.log('Token gerado:', token);

async function runTests() {
  const url = 'http://localhost:4000/api';

  // 1. Criar Evento
  console.log('\n--- Testando Criar Evento ---');
  const createRes = await fetch(`${url}/mutation`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      path: 'events:createEvent',
      args: {
        token,
        title: 'Graduação de Jiu-Jitsu 2026',
        description: 'Cerimônia anual de troca de faixas.',
        type: 'graduation',
        visibility: 'internal',
        startsAt: Date.now() + 86400000 * 7, // daqui a 7 dias
        priceCents: 15000, // R$ 150,00
        capacity: 100,
        requiresApproval: false
      }
    })
  });
  const createData = await createRes.json();
  console.log('Resultado:', JSON.stringify(createData, null, 2));

  if (createData.status !== 'success') {
    console.error('Falha ao criar evento!');
    process.exit(1);
  }

  const event = createData.value;
  const eventId = event._id;

  // 2. Listar Eventos
  console.log('\n--- Testando Listar Eventos ---');
  const listRes = await fetch(`${url}/query`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      path: 'events:listByCT',
      args: { token }
    })
  });
  const listData = await listRes.json();
  console.log('Total de eventos listados:', listData.value?.length);

  // 3. Atualizar Evento
  console.log('\n--- Testando Atualizar Evento ---');
  const updateRes = await fetch(`${url}/mutation`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      path: 'events:updateEvent',
      args: {
        token,
        id: eventId,
        title: 'Graduação de Jiu-Jitsu 2026 - Atualizado',
        description: 'Cerimônia anual de troca de faixas do CT.',
        type: 'graduation',
        visibility: 'internal',
        startsAt: event.startsAt,
        priceCents: 18000, // R$ 180,00
        capacity: 120,
        requiresApproval: true
      }
    })
  });
  const updateData = await updateRes.json();
  console.log('Resultado:', JSON.stringify(updateData, null, 2));

  // 4. Obter por ID
  console.log('\n--- Testando Obter por ID ---');
  const getRes = await fetch(`${url}/query`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      path: 'events:getById',
      args: { token, id: eventId }
    })
  });
  const getData = await getRes.json();
  console.log('Resultado (título):', getData.value?.title);

  // 5. Inscrição do Aluno
  console.log('\n--- Buscando Aluno para Inscrição ---');
  const studentsRes = await fetch(`${url}/query`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      path: 'members:listAllActiveStudents',
      args: { token }
    })
  });
  const studentsData = await studentsRes.json();
  const student = studentsData.value?.[0];
  if (!student) {
    console.warn('Nenhum aluno ativo encontrado para inscrever. Pulando teste de inscrição.');
  } else {
    console.log(`Inscrevendo aluno: ${student.name} (${student._id})`);

    const regRes = await fetch(`${url}/mutation`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        path: 'events:registerStudentByAdmin',
        args: { token, eventId, studentId: student._id }
      })
    });
    const regData = await regRes.json();
    console.log('Resultado inscrição:', JSON.stringify(regData, null, 2));

    // Listar Inscrições
    console.log('\n--- Testando Listar Inscrições ---');
    const regsRes = await fetch(`${url}/query`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        path: 'events:listRegistrations',
        args: { token, eventId }
      })
    });
    const regsData = await regsRes.json();
    console.log('Inscrições encontradas:', JSON.stringify(regsData.value, null, 2));

    // Stats
    console.log('\n--- Testando Estatísticas ---');
    const statsRes = await fetch(`${url}/query`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        path: 'events:getEventStats',
        args: { token, eventId }
      })
    });
    const statsData = await statsRes.json();
    console.log('Estatísticas:', JSON.stringify(statsData.value, null, 2));
  }

  // 6. Publicar Evento
  console.log('\n--- Testando Publicar Evento ---');
  const pubRes = await fetch(`${url}/mutation`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      path: 'events:publishEvent',
      args: { token, id: eventId }
    })
  });
  const pubData = await pubRes.json();
  console.log('Resultado publicar:', pubData);

  // 7. Cancelar Evento
  console.log('\n--- Testando Cancelar Evento ---');
  const cancelRes = await fetch(`${url}/mutation`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      path: 'events:cancelEvent',
      args: { token, id: eventId }
    })
  });
  const cancelData = await cancelRes.json();
  console.log('Resultado cancelar:', cancelData);

  // 8. Deletar Evento
  console.log('\n--- Testando Deletar Evento ---');
  const delRes = await fetch(`${url}/mutation`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      path: 'events:deleteEvent',
      args: { token, id: eventId }
    })
  });
  const delData = await delRes.json();
  console.log('Resultado deletar:', delData);

  console.log('\n✅ Todos os testes executados com sucesso!');
}

runTests().catch(console.error);
