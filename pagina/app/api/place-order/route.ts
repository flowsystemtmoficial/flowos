import { NextResponse } from 'next/server';
import { prisma } from '../../../lib/db';

export async function POST(req: Request) {
  try {
    const { tableId, items } = await req.json();

    if (!tableId || !items || !Array.isArray(items)) {
      return NextResponse.json(
        { success: false, error: 'Mesa ou itens do pedido inválidos' },
        { status: 400 }
      );
    }

    // 1. Busca se a mesa existe
    let table = await prisma.grillTable.findUnique({
      where: { id: tableId },
    });

    // Se a mesa não existir no banco (teste local), cria uma mesa padrão
    if (!table) {
      console.log(`[API] Mesa ${tableId} não encontrada. Criando mesa automática para testes...`);
      table = await prisma.grillTable.create({
        data: {
          id: tableId,
          organizationSlug: 'brasa-viva',
          tableNumber: 12,
          status: 'ocupada',
          currentTotal: items.reduce((sum, item) => sum + item.preco * item.qtd, 0),
        },
      });
    } else {
      // Atualiza o total acumulado da mesa
      const orderTotal = items.reduce((sum, item) => sum + item.preco * item.qtd, 0);
      await prisma.grillTable.update({
        where: { id: tableId },
        data: {
          status: 'ocupada',
          currentTotal: table.currentTotal + orderTotal,
        },
      });
    }

    // 2. Insere o pedido no banco de dados local PostgreSQL
    const order = await prisma.grillOrder.create({
      data: {
        tableId: table.id,
        items: items, // Array JSON que casa perfeitamente com a coluna JSONB do Postgres
        status: 'preparando',
      },
    });

    console.log(`[API] ✅ Pedido criado no PostgreSQL com ID: ${order.id}`);

    return NextResponse.json({
      success: true,
      order: {
        id: order.id,
        tableId: order.tableId,
        status: order.status,
        createdAt: order.createdAt,
      },
    });

  } catch (err: any) {
    console.error('[API] Erro ao criar pedido:', err.message);
    return NextResponse.json(
      { success: false, error: err.message || 'Erro interno do servidor' },
      { status: 500 }
    );
  }
}
