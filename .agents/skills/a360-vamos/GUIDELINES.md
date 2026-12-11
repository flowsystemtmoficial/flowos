# Guidelines: /a360:vamos — Regras de Julgamento do Orquestrador

## 1. Regra das Waves (Disparos Paralelos)
- Dois slots **NUNCA** rodam na mesma Wave se:
  1. Compartilharem qualquer caminho em `TERRITORY.txt`.
  2. Um depender do outro em `DEPENDS-ON.txt`.
  3. Ambos precisarem editar o mesmo arquivo de rota central (zona neutra).

## 2. Invariante de Parada Imediata
- Se um slot violar o território (`ZONING_BREACH`), a execução é imediatamente interrompida. O Dev deve reverter os arquivos fora de escopo antes de qualquer avanço.

## 3. Estado de "Pronto" (Definition of Done)
- Um milestone **NUNCA** é considerado concluído automaticamente. Ele fica no estado **HTC_WAITING** (Aguardando Teste Humano do Fundador). Apenas após o aval humano o milestone é formalmente fechado.
