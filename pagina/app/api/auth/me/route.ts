import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';

export async function GET() {
  try {
    const cookieStore = await cookies();
    const tokenCookie = cookieStore.get('fitflow_token');

    if (!tokenCookie || !tokenCookie.value) {
      return NextResponse.json({
        success: false,
        authenticated: false,
        user: null
      });
    }

    const token = tokenCookie.value;
    const backendUrl = process.env.FITFLOW_API_URL || 'https://api.fgaos.com.br';

    const response = await fetch(`${backendUrl}/api/query`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${token}`
      },
      body: JSON.stringify({
        path: 'auth:me',
        args: {}
      }),
    });

    const data = await response.json();

    if (!response.ok || data.status === 'error' || !data.value) {
      // Se o token expirou ou é inválido, remove o cookie e retorna não autenticado
      cookieStore.delete('fitflow_token');
      return NextResponse.json({
        success: false,
        authenticated: false,
        user: null
      });
    }

    const profile = data.value;
    if (!profile || typeof profile !== 'object') {
      cookieStore.delete('fitflow_token');
      return NextResponse.json({
        success: false,
        authenticated: false,
        user: null,
      });
    }

    return NextResponse.json({
      success: true,
      authenticated: true,
      user: profile,
      ctName: profile.ctName,
    });

  } catch (err: any) {
    console.error('[API Next.js Auth] Erro ao obter sessão me:', err);
    return NextResponse.json(
      { success: false, authenticated: false, error: err.message || 'Erro interno' },
      { status: 500 }
    );
  }
}
