import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';

export async function POST() {
  try {
    const cookieStore = await cookies();
    cookieStore.delete('fitflow_token');
    return NextResponse.json({
      success: true,
      message: 'Desconectado com sucesso!'
    });
  } catch (err: any) {
    return NextResponse.json(
      { success: false, error: err.message || 'Erro ao deslogar' },
      { status: 500 }
    );
  }
}
