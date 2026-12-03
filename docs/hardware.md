# Beat by Bit — como funcionam o Verilog e o hardware

Visão geral para quem vai ler, apresentar ou mexer no projeto. Os detalhes finos
(byte a byte, decisões de cada semana) estão em `docs/CONTEXT.md`.

---

## 1. Ideia geral

```
            botões (5)   HC-SR04        servo SG90
                │           │  ▲            ▲
                ▼           ▼  │ TRIG       │ PWM 50 Hz
        ┌──────────────────────────────────────────┐
        │              FPGA DE0-CV                 │
        │  UC (FSM)  ◄──►  FD (jogo, notas, score) │──► HEX0..2, LEDR
        │                    │                     │
        │              packet_sender (56 bytes)    │
        └────────────────────┬─────────────────────┘
                 UART 921600 │ ▲ ACK 0xA5 (link ok)
                             ▼ │
                    PC (Python/Pygame) ──USB──► robô (ESP32 + tela)
```

- **A FPGA é o juiz.** Toda regra de jogo vive no Verilog: estados, notas, janela de
  acerto, combo, pontuação, energia/x2, métricas da sessão, metrônomo.
- **O PC só desenha e toca a música.** A cada quadro (60 fps) a FPGA manda um retrato
  completo do estado; o PC não guarda regra nenhuma.
- **Uma nota é só uma idade.** Cada nota é um contador de quadros desde que nasceu; o PC
  converte idade em posição na tela (`Y = idade × 4`).

---

## 2. Projeto RTL (`rtl/`)

Arquitetura clássica da disciplina: **Unidade de Controle (UC) + Fluxo de Dados (FD)**,
ligados no top `projeto.v`; `beat_by_bit_de0_cv.v` adapta o top aos pinos da placa.

### 2.1 Unidade de controle — `unidade_controle.v`

FSM de 9 estados (o código do estado vai no byte 1 do pacote e no HEX0):

| Código | Estado | O que acontece |
|---|---|---|
| 0 | `idle` | Tela inicial. START → seleção; botão de trilha → configurações |
| 6 | `select` | Botões 0–3 escolhem a música |
| 1 | `countdown` | 3… 2… 1…; zera métricas e energia |
| 2 | `play` | Notas correm, botões são julgados, sensor enche a energia |
| 3 | `pause` | Tudo congela (notas, métricas, energia, metrônomo) |
| 4 | `end_win` | Música acabou: dashboard, servo comemora |
| 5 | `end_lose` | Existe, mas não é alcançado (sem limite de erros, `perdeu = 0`) |
| 7 | `settings` | Atenuador de som e página "Jogo" (metrônomo, sensorial, sem som) |
| 8 | `nome` | Nome do perfil em 3 letras |

```
idle ──START──► select ──btn──► countdown ──► play ◄──START──► pause
 │ ▲                                            │                │ btn → idle
 │ └──── START ── nome ◄── START ── end_win ◄───┘ fim da música
 └─btn─► settings ──START──► idle
```

### 2.2 Fluxo de dados — `fluxo_dados.v`

Tudo que é "jogo" fica aqui:

- **Relógio de quadro**: um contador gera `frame_tick` a ~60 Hz a partir do CLOCK_50.
  É ele que move as notas e dispara o envio do pacote.
- **Botões**: `debounce_pulse.v` (lockout de 180 ms, 9 M ciclos) gera um pulso por
  aperto. A jogada conta **ao soltar** (pull-up: a borda de subida é a soltura).
- **Charts em ROM**: 4 ROMs (`*.hex`, uma por música) com 4 bits por quadro: bit *t* = 1
  significa "nasce uma nota na trilha *t* neste quadro". Geradas do MIDI por
  `pc/gerar_hex.py` e carregadas com `$readmemh`. `frame_counter` endereça a ROM da
  música escolhida (`song_id_reg`).
- **4 × `note_track.v`** — uma por trilha, com até 3 notas vivas:
  - cada slot guarda a idade da nota (`0xFF` = vazio) e soma 1 a cada `frame_tick`;
  - **janela de acerto**: `|idade − 130| ≤ 11` quadros (±183 ms);
  - saídas de 1 ciclo: `hit_pulse` (acertou), `escape_pulse` (nota passou da idade 151
    sem aperto), `bad_press` (apertou sem nota na janela);
  - `hit_age` sai junto com o acerto e alimenta as métricas.
- **Score e combo**: acerto soma `100 + combo` (ou `2 × (100 + combo)` com x2 ativo) e
  incrementa o combo; erro zera o combo e soma 1 em `misses`, sem tirar pontos.
- Submódulos instanciados no FD (abaixo): `metricas`, `energia`, `hcsr04`,
  `gesto_detector`, `cfg_jogo`, `eq_config`, `metronomo`/`servo_pwm`, `nome_perfil`,
  `taxa_acerto`.

### 2.3 Métricas da sessão — `metricas.v` e `taxa_acerto.v`

A cada acerto, `e = hit_age − 130` quadros (negativo = adiantou). Acumula:

- N (acertos), Σe, Σ|e|, Σe² — o PC calcula média e desvio da **assincronia** em ms
  (× 16,7 ms);
- notas apresentadas e acertos **por trilha** (12 bits cada) e o **maior combo**.

Zera no `countdown`, congela fora do `play`. No fim da música, `taxa_acerto.v` (divisor
sequencial) calcula `⌊100·N / notas⌋` e mostra nos displays HEX2..HEX0.

### 2.4 Sensor e energia — `hcsr04.v`, `energia.v`, `gesto_detector.v`

- **`hcsr04.v`**: pulso TRIG de 10 µs a cada 60 ms; mede a largura do ECHO;
  `cm = µs / 58`; timeout de 25 ms (sem eco → 0).
- **`energia.v`** (só em `play`): leitura válida = mão entre 5 e 30 cm.
  - presença: +2 por leitura (barra cheia em ~7,7 s com a mão parada);
  - movimento (`|Δdist| ≥ 3 cm` entre duas leituras válidas seguidas): +4 extra e conta
    1 movimento (barra cheia em ~2,6 s mexendo);
  - em 255, liga **x2** por 480 quadros (8 s); a barra esvazia linearmente e não enche
    durante o x2. Conta `ativacoes`. Nunca gera erro.
- **`gesto_detector.v`** (só em `settings`): segurar a mão no sensor por 16 leituras
  (~1 s) troca a página de configuração; só rearma depois que a mão sai.

### 2.5 Configurações — `cfg_jogo.v`, `eq_config.v`

Duas páginas, tudo com os 4 botões das trilhas (não usa as chaves SW):

- **Som** (`eq_config.v`): cada botão gira o nível de uma faixa (graves, médios, agudos,
  brilho) entre 0 / −6 / −12 / −18 dB. A FPGA só guarda os níveis (2 bits por faixa) e
  manda no pacote; quem filtra o áudio é o PC.
- **Jogo** (`cfg_jogo.v`): metrônomo desligado/fixo, perfil sensorial, sem som.

Os registradores só zeram no reset: a configuração vale para várias sessões seguidas.

### 2.6 Metrônomo físico — `metronomo.v`, `servo_pwm.v`, `bpm_params.vh`

- `bpm_params.vh` (gerado pelo `gerar_hex.py`) traz período e fase de cada música em
  ciclos de 50 MHz, com suporte a **uma troca de andamento** (Pokémon: 192 → 136 BPM).
- A fase é o instante em que o tempo **chega ao alvo**: o braço bate junto com a nota.
- `servo_pwm.v`: PWM de 50 Hz, pulso de 1–2 ms (centro em 1,5 ms). Modo fixo = ±30°.
- Congela na pausa; centro fora do jogo. Na vitória, abana entre +55° e +85° a cada
  250 ms (comemoração), mesmo com o metrônomo desligado.

### 2.7 Perfil — `nome_perfil.v`

Três caracteres (`-`, A–Z, 0–9) editados com os botões: D/F trocam o caractere, J/K
movem o cursor. Fica guardado até o reset. O PC usa o nome como pseudônimo no histórico.

### 2.8 Comunicação — `packet_sender.v`, `uart_tx.v`, `uart_rx.v`, `uart_link.v`

- A cada `frame_tick`, `packet_sender` serializa **56 bytes** pelo `uart_tx`
  (921600 baud, 8N1 — ~0,6 ms dos 16,7 ms do quadro):

  | Bytes | Conteúdo |
  |---|---|
  | 0 | `0x55` (cabeçalho) |
  | 1–2 | estado, contagem regressiva, níveis do atenuador |
  | 3–14 | idades das notas: 4 trilhas × 3 slots |
  | 15–18 | score (16 bits), erros, combo |
  | 19–20 | música + `frame_counter` |
  | 21–44 | métricas (maior combo, N, Σe, Σ\|e\|, Σe², por trilha) |
  | 45–47 | nome do perfil e cursor |
  | 48–54 | distância, energia, x2/ativações, movimentos, configuração, metrônomo |
  | 55 | `0xAA` (rodapé) |

- Volta: o PC manda `0xA5` a cada 0,25 s enquanto recebe pacotes válidos; `uart_link.v`
  acende o **LEDR3** por até 1 s após o último ACK → diagnóstico do cabo nos dois
  sentidos.

### 2.9 Módulos de apoio

`contador_m.v`, `registrador_4.v`, `hexa7seg.v`, `edge_detector.v` (fornecidos pelo
professor, não alterados), `lfsr8.v`, `debounce_pulse.v`, `gpio_test.v` (teste de pinos).

---

## 3. Hardware

### 3.1 Componentes

| Peça | Função | Alimentação |
|---|---|---|
| FPGA DE0-CV (Cyclone V) | Jogo inteiro | USB |
| 4 botões arcade + START | Trilhas (amarelo, azul, verde, branco) e START/PAUSE | 3,3 V via pull-up 10 kΩ |
| HC-SR04 | Mão: barra de energia e gesto de configuração | **3,3 V** (ECHO direto no GPIO, sem divisor) |
| Servo SG90 | Metrônomo e comemoração | 5 V **externo**, GND comum |
| Conversor USB-serial CP2102 | UART FPGA ↔ PC | USB |
| ESP32 + tela ST7789V 2,4" | Robô (feliz / triste / comemora) | USB do PC |

### 3.2 Pinagem (tudo no JP1 / GPIO_0)

| Sinal | Pino JP1 | Pino FPGA | Liga em |
|---|---|---|---|
| `uart_tx_out` | 1 | N16 | RXD do CP2102 |
| `uart_rx_in` | 2 | B16 | TXD do CP2102 |
| `hcsr04_trig` | 4 | C16 | TRIG |
| `hcsr04_echo` | 6 | K20 | ECHO |
| `servo_pwm` | 8 | K22 | sinal do SG90 |
| `reset` | 16 | T22 | opcional (pull-up interno) |
| `botoes[4]` START | 36 | T20 | botão → GND |
| `botoes[1]` | 37 | T19 | botão → GND |
| `botoes[3]` | 38 | T18 | botão → GND |
| `botoes[0]` | 39 | T17 | botão → GND |
| `botoes[2]` | 40 | T15 | botão → GND |
| 3,3 V / GND | 29 / 30 | — | trilhos dos pull-ups e do sensor |
| GND | 12 | — | GND do CP2102 |

Botões com pull-up externo: solto = 1, apertado = 0. Desenho do conector em
`docs/cola/cola_beat_by_bit.pdf`.

### 3.3 Indicadores na placa

- **HEX0** = estado da FSM, **HEX1** = última jogada, **HEX2** apagado; no fim da música,
  **HEX2..HEX0 = taxa de acerto (%)**.
- **LEDR3** = link serial ok. LEDR1 aceso em play/pausa. LEDR5..9 = botões crus.

### 3.4 Robô

Fica fora da FPGA: o PC observa o pacote e manda um byte à ESP32 por USB —
`H` (acerto → feliz), `S` (erro → triste), `C` (fim → comemora com confete), `N`
(neutro). Firmware em `robo/` (PlatformIO).

---

## 4. Ferramentas

| Tarefa | Comando |
|---|---|
| Testbenches (iverilog) | `iverilog -g2012 -o .sim/X.out -s X rtl/*.v tb/X.v && vvp -n .sim/X.out` |
| Sintetizar e gravar (Quartus) | `make program` |
| Fluxo aberto (yosys + nextpnr-mistral) | `make program-oss` (UART TX não funcionou nele; usar Quartus) |
| Regerar charts e `bpm_params.vh` | `uv run python pc/gerar_hex.py` |
| Jogar sem placa | `uv run pc/interface.py --sim` |
| Diagnóstico da serial | `uv run pc/diag_serial.py --port <porta>` |

### Pegadinhas

- Serial muda com a placa gravada → olhar primeiro o `reset` (pino 16): sem pull-up ele
  oscila e o `frame_tick` nunca sai.
- Não usar 1 Mbaud: o CP2102 não chega lá; 921600 é o teto.
- HC-SR04 a 5 V queimaria o GPIO (ECHO a 5 V); manter a 3,3 V.
