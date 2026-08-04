#!/bin/bash
echo "🚀 Iniciando deploy do Backend para todos os projetos do FlowOS..."

echo "==================================="
echo "💈 1/3: Enviando para BarberFlow..."
echo "==================================="
CONVEX_DEPLOYMENT="prod:admired-jellyfish-684" npx convex deploy

echo ""
echo "==================================="
echo "🔥 2/3: Enviando para GrillFlow..."
echo "==================================="
CONVEX_DEPLOYMENT="prod:focused-possum-404" npx convex deploy

echo ""
echo "==================================="
echo "🛡️ 3/3: Enviando para Admin (FlowOS)..."
echo "==================================="
CONVEX_DEPLOYMENT="prod:rosy-condor-239" npx convex deploy

echo ""
echo "✅ Deploy concluído com sucesso para todos os aplicativos!"
