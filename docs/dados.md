# Formato dos arquivos de dados (`assets/data/`)

## planetas.json
- `geracao`: `chance` de um setor ter planeta aleatório, `margem` das bordas do setor, `numero` (faixa do sufixo do nome).
- `fixos`: corpos em posição fixa. Para mover, altere `chunk` (setor) e `posicao` (dentro do setor, 0–2048).
  - `tipo` referencia um item de `tipos`; qualquer campo repetido aqui (`raio`, `cor`...) sobrescreve o do tipo.
  - `bloqueiaPlanetas`: se `true`, o setor não recebe planeta aleatório.
  - `seedAltitude` / `seedHumidity`: fixam o visual da superfície no scanner.
  - Limite atual: um corpo da categoria `estrela` por setor.
- `tipos`: cada tipo tem
  - `categoria`: `planeta` ou `estrela`
  - `peso`: chance relativa de aparecer aleatoriamente (0 = só aparece como corpo fixo)
  - `raio`: faixa `[min, max]`; `cor`: cor no espaço/mapa; `alcanceInteracao`: distância extra para o [E]
  - `halo` (só estrela): lista de `{extra, alpha}`
  - `superficie`: paleta do scanner
    - `"modo": "camadas"` → lista de camadas; vale a **primeira** que servir (coloque as mais específicas antes). Condições opcionais:
      `ate` (altitude menor que), `umidadeMin` (umidade maior ou igual), `umidadeMax` (umidade menor que). A última, sem condições, é o padrão.
      Altitude e umidade vão de 0 a 1, mas se concentram perto de 0.5.
    - `"modo": "gradiente"` → cinza = `base + altitude * fator`, somado a `tinta` [r,g,b] e, opcionalmente, a `tintaUmidade` [r,g,b] × umidade

## estruturas.json
Estruturas fixas retangulares (cinza), como as garagens estacionárias do herói. Lista `estruturas`; cada uma tem:
- `nome`, `chunk` (setor) e `posicao` (canto superior esquerdo dentro do setor), `largura`, `altura` e `cor`
- `temGaragem`: se `true`, o jogador abre a garagem perto dela com [G]
- `inicio`: se `true`, o jogador nasce no centro dela (vale a primeira marcada)
- `bloqueiaPlanetas`: se `true`, o setor não recebe planeta aleatório
- `alcanceInteracao`: distância até a **borda** do retângulo para aparecer o aviso do [G]
- A estrutura deve caber dentro do setor (2048 x 2048); se passar, o jogo avisa no console.

## asteroides.json
- `geracao`: `quantidade` por setor (faixa) e `margem`.
- `tipos`: mesma ideia dos planetas, com `velocidade`, `prefixo` e `numero` do nome. Com mais de um tipo, o sorteio usa `peso`.

## naves.json
Lista de naves; `nome` deve ser igual ao `shipModel` do save.
- `aceleracao`, `velocidade_max`, `atrito`, `velocidade_rotacao`
- `tanque` (capacidade) e `coeficiente_de_consumo` (combustível/segundo com o motor ligado)
- `vida`, `escudo`, `armas`
- `descricao`: texto mostrado na garagem
- `preco`: créditos para desbloquear na garagem (sem `preco` = não pode ser comprada; mostra o `requisito`)
- `raio`: tamanho base; `formato.corpo` e `formato.chama` são listas de polígonos `[[x,y],...]` em múltiplos do `raio`
  (x positivo = frente da nave); `formato.cor` e `formato.corChama` em RGB 0–1.
- Campos omitidos usam valores padrão (ver `src/entities/player.lua`).

## savegame.json (gerado pelo jogo)
- `unlockedShips`: nomes das naves desbloqueadas.
- `exploredBodies`: IDs dos planetas/asteroides já escaneados (ex.: `"3,4:a2"`, `"fixo:Karone"`). Os IDs vêm do setor + posição na geração;
  mudar quantidades/faixas em `asteroides.json` ou `planetas.json` pode embaralhar quais asteroides contam como explorados.

## rovers.json
Objeto com `geral` (balanceamento) e `rovers` (lista).
- `geral.qte`: descida com setas. Setas = `base` + gravidade × `porGravidade`; tempo por seta = `tempoBase` − gravidade × `tempoPorGravidade` (mínimo `tempoMinimo`).
- `geral.danoPousoDuro` / `danoPousoFalho`: casco perdido. Falha também gasta uma tentativa (`tentativas_pouso`); sem tentativas o rover é perdido para sempre.
- `geral.multiplicadorBrocaPosto` (opcional, padrão 1.5): quanto a troca de broca num posto espacial custa a mais que na garagem principal.
- `geral.custoReparoPorPonto`, `custoBroca`, `desgasteBrocaPorSegundo`, `segundosPorUnidade`, `alcanceMandril`, `velocidadeNaAgua`.
- `geral.consumoBateria`: bateria gasta por segundo parado / andando / perfurando. `perdaCargaBateriaZero`: fração da carga perdida no resgate de emergência.
- `geral.reparo`: mini game de conserto (rodadas, velocidade do marcador, tamanho da zona verde).
- Cada rover: `velocidade`, `vida_util` (casco), `potencia_mandril`, `vida_broca`, `autonomia_bateria` (segundos andando), `capacidade_carga`,
  `tentativas_pouso`, `tolerancia_pouso` (erros que ainda viram pouso duro), `alcance_sensor` (px), `escudo_termico` (nível), `aquatico`,
  `preco` (sem preço = não pode ser comprado; mostra `requisito`), `preco_reposicao` (nova unidade se o rover for perdido),
  `desbloqueado_com_nave` (vem junto com uma nave), `raio` e `formato` (polígonos em múltiplos do raio, como nas naves).

## rover_melhorias.json
Lista `melhorias`: `id` (velocidade, mandril, bateria, escudo_termico, aquatico), `nome`, `descricao`, `max`, `custos` (um por nível) e `bonus` por nível
(percentual para velocidade/mandril/bateria; níveis para escudo térmico; 1 = ativa para aquático).

## minerios.json
- `geracao`: `limiar` (0 a 1; maior = menos depósitos), `escala` (tamanho das manchas), `riquezaMin`/`riquezaMax` (unidades por casa).
- `minerios`: `id`, `nome`, `valor` (créditos por unidade), `dureza` (tempo de perfuração e desgaste da broca), `cor`
  e `ocorre`: tipo de terreno -> peso (ausente ou 0 = não ocorre).

## condicoes.json
`padrao` e `tipos` (por nome de tipo): `temperatura`, `gravidade`, `escudo_termico` (nível exigido para pousar),
`pousavel` (+ `motivo`) e `agua` (altitude abaixo da qual o terreno é água; exige navegação aquática).

## savegame.json (rovers)
- `roverModel`, `unlockedRovers`, `roverStates` (casco, broca, tentativas, destruido, melhorias por rover) e `minerios` (id -> quantidade no porão).
