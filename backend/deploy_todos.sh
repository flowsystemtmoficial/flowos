#!/bin/bash
echo "🚀 Iniciando deploy do Backend para todos os projetos do FlowOS..."

echo "==================================="
echo "💈 1/2: Enviando para BarberFlow..."
echo "==================================="
npx convex deploy --env-file .env.barber

echo ""
echo "==================================="
echo "🔥 2/2: Enviando para GrillFlow..."
echo "==================================="
npx convex deploy --env-file .env.grillflow

echo ""
echo "✅ Deploy concluído com sucesso para todos os aplicativos!"
