import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';

export async function POST(req: Request) {
  try {
    const { nome, email, telefone, academia, faixa, modalidade, peso, observacoes, photoUrl, dataNascimento } = await req.json();

    if (!nome || !email) {
      return NextResponse.json(
        { success: false, error: 'Nome e E-mail são obrigatórios.' },
        { status: 400 }
      );
    }

    const cookieStore = await cookies();
    const tokenCookie = cookieStore.get('fitflow_token');
    const token = tokenCookie?.value;

    const backendUrl = process.env.FITFLOW_API_URL || 'https://api.fgaos.com.br';
    console.log(`[API Next.js] Chamando Mutation events:registerAthlete no backend: ${backendUrl}`);

    const response = await fetch(`${backendUrl}/api/mutation`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { 'Authorization': `Bearer ${token}` } : {})
      },
      body: JSON.stringify({
        path: 'events:registerAthlete',
        args: {
          nome,
          email,
          telefone,
          academia,
          faixa,
          modalidade,
          peso,
          observacoes,
          photoUrl,
          dataNascimento
        },
      }),
    });

    if (!response.ok) {
      const errText = await response.text();
      console.error(`[API Next.js] Falha na chamada da Mutation: ${response.status} - ${errText}`);
      let errorMessage = `Erro no servidor de banco de dados (${response.status})`;
      try {
        const errJson = JSON.parse(errText);
        if (errJson?.errorMessage) errorMessage = errJson.errorMessage;
      } catch (_) {}
      return NextResponse.json(
        { success: false, error: errorMessage },
        { status: response.status }
      );
    }

    const data = await response.json();
    if (data.status === 'error') {
      console.error(`[API Next.js] Erro retornado pela Mutation:`, data.errorMessage);
      return NextResponse.json(
        { success: false, error: data.errorMessage || 'Erro ao processar inscrição no banco.' },
        { status: 500 }
      );
    }

    console.log(`[API Next.js] ✅ Atleta ${nome} inscrito com sucesso via API do Express`);
    return NextResponse.json({
      success: true,
      ...data.value,
    });

  } catch (err: any) {
    console.error('[API Next.js] Erro ao registrar atleta:', err);
    return NextResponse.json(
      { success: false, error: err.message || 'Erro interno do servidor' },
      { status: 500 }
    );
  }
}

