import { NextResponse } from 'next/server';
import { verifyKey, createToken, DIARY_COOKIE_NAME, getCurrentRole } from '@/lib/diary-auth';

export const dynamic = 'force-dynamic';

export async function POST(req: Request) {
  try {
    const body = await req.json();
    const key = body?.key;

    if (!key || typeof key !== 'string') {
      return NextResponse.json({ error: 'Chave obrigatória' }, { status: 400 });
    }

    const role = verifyKey(key);
    if (!role) {
      return NextResponse.json({ error: 'Chave inválida' }, { status: 401 });
    }

    const token = createToken(role);
    const response = NextResponse.json({ success: true, role });

    response.cookies.set({
      name: DIARY_COOKIE_NAME,
      value: token,
      httpOnly: true,
      secure: process.env.NODE_ENV === 'production',
      sameSite: 'lax',
      path: '/',
      maxAge: 60 * 60 * 24 * 30, // 30 dias
    });

    return response;
  } catch (err) {
    console.error('[API Auth] Erro ao autenticar:', err);
    return NextResponse.json({ error: 'Erro interno' }, { status: 500 });
  }
}

export async function GET() {
  const role = await getCurrentRole();
  if (!role) {
    return NextResponse.json({ authenticated: false, role: null });
  }
  return NextResponse.json({ authenticated: true, role });
}

export async function DELETE() {
  const response = NextResponse.json({ success: true, message: 'Sessão encerrada' });
  response.cookies.set({
    name: DIARY_COOKIE_NAME,
    value: '',
    httpOnly: true,
    secure: process.env.NODE_ENV === 'production',
    sameSite: 'lax',
    path: '/',
    maxAge: 0,
  });
  return response;
}

