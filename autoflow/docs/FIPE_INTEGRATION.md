# Integração com API da Tabela FIPE

## Visão Geral

Este projeto integra a API da Tabela FIPE para consultar valores de veículos (carros, motos e caminhões). A integração utiliza a biblioteca `fipe-promise` para facilitar as requisições.

## Requisitos

- Node.js 18+
- Projeto Convex
- Biblioteca `fipe-promise` (inclusa no `package.json`)

## Instalação

```bash
npm install fipe-promise
```

## Estrutura de Arquivos

```
convex/
  fipe.ts          # Funções do Convex para consultar a API FIPE
  vehicles.ts      # Funções de veículos (já existentes)
src/
  components/
    vehicles/
      VehicleFormDialog.tsx  # Formulário com integração FIPE
```

## Funcionalidades Implementadas

### Backend (Convex)

Arquivo: `convex/fipe.ts`

- `fetchBrands`: Retorna marcas por tipo de veículo
- `fetchModels`: Retorna modelos por marca e tipo
- `fetchYears`: Retorna anos por modelo, marca e tipo
- `fetchDetail`: Retorna detalhes do veículo incluindo valor FIPE

### Frontend (React)

Arquivo: `src/components/vehicles/VehicleFormDialog.tsx`

- Seção "Consultar Tabela FIPE" com dropdowns para marca, modelo e ano
- Botão para buscar valor FIPE
- Preenchimento automático do nome do veículo e valor FIPE

## Como Usar

1. Abra o formulário de cadastro/edição de veículo
2. Selecione o tipo de veículo (moto ou carro)
3. Selecione a marca, modelo e ano na seção "Consultar Tabela FIPE"
4. Clique em "Buscar Valor FIPE"
5. O valor FIPE e o nome do veículo serão preenchidos automaticamente
6. Preencha os demais campos e salve o veículo

## Limites de Uso

- **Sem token**: 500 requisições/dia
- **Com token**: 1000 requisições/dia (registre-se em [fipe.online](https://fipe.online/))

## Tratamento de Erros

- Erro 429: Limite de requisições atingido
- Erro 404: Recurso não encontrado (verifique marca/modelo/ano)
- Erros genéricos: Mostrados via toast no frontend

## Próximos Passos

1. Adicionar suporte para caminhões no frontend
2. Implementar cache para marcas e modelos (reduzir requisições)
3. Adicionar histórico de preços FIPE por veículo
4. Permitir busca direta por código FIPE
