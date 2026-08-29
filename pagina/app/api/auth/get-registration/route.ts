import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';

export const dynamic = 'force-dynamic';

export async function GET() {
  try {
    const cookieStore = await cookies();
    const tokenCookie = cookieStore.get('fitflow_token');

    if (!tokenCookie || !tokenCookie.value) {
      return NextResponse.json(
        { success: false, error: 'Usuário não autenticado.' },
        { status: 401 }
      );
    }

    const token = tokenCookie.value;
    const backendUrl = process.env.FITFLOW_API_URL || 'https://api.fgaos.com.br';

    const response = await fetch(`${backendUrl}/api/query`, {
      method: 'POST',
      cache: 'no-store',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${token}`
      },
      body: JSON.stringify({
        path: 'events:getMyRegistration',
        args: {}
      }),
    });

    const data = await response.json();

    if (!response.ok || data.status === 'error') {
      console.error(`[API Next.js Auth] Erro ao buscar inscrição:`, data.errorMessage || data.error);
      return NextResponse.json(
        { success: false, error: data.errorMessage || data.error || 'Erro ao buscar dados de inscrição.' },
        { status: response.status || 500 }
      );
    }

    return NextResponse.json({
      success: true,
      registration: data.value
    });

  } catch (err: any) {
    console.error('[API Next.js Auth] Erro ao obter inscrição:', err);
    return NextResponse.json(
      { success: false, error: err.message || 'Erro interno' },
      { status: 500 }
    );
  }
}
