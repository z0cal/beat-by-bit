// Apresentacao do Beat by Bit (versao atualizada, 2026-11-30).
// Mesmo visual dos slides de abril: fundo #0F172A, titulos em Press Start 2P,
// laranja de destaque e faixa em degrade no rodape.
//
// Compilar (dentro de docs/apresentacao):
//   typst compile --root .. --font-path ../panfleto/assets \
//     --font-path /usr/share/texmf-dist/fonts/opentype/adobe/sourcesanspro \
//     apresentacao.typ

#let fundo = rgb("#0F172A")
#let cartao-cor = rgb("#182032")
#let laranja = rgb("#E8682A")
#let azul = rgb("#3B82F6")
#let ambar = rgb("#F59E0B")
#let verde = rgb("#22C55E")
#let vermelho = rgb("#EF4444")
#let cinza = rgb("#94A3B8")
#let branco = rgb("#F1F5F9")
#let trilhas = (rgb("#ffdc00"), rgb("#00b4ff"), rgb("#00ff64"), rgb("#ffffff"))

#set page(
  width: 1440pt, height: 810pt, margin: (x: 70pt, top: 60pt, bottom: 60pt),
  fill: fundo,
  background: place(bottom, rect(width: 100%, height: 5pt, fill: gradient.linear(
    laranja, ambar, azul, rgb("#38BDF8")))),
)
#set text(font: "Source Sans Pro", size: 22pt, fill: cinza, lang: "pt", region: "br")
#set par(leading: 0.6em)
#show strong: set text(fill: branco)

#let pixel(body, size: 22pt, fill: branco) = text(font: "Press Start 2P", size: size, fill: fill, body)
#let hl(body) = text(fill: laranja, weight: "bold", body)

#let slide(secao, titulo, body) = {
  pagebreak(weak: true)
  pixel(size: 14pt, fill: laranja, secao)
  v(14pt)
  pixel(size: 34pt, titulo)
  v(36pt)
  body
}

#let cartao(cor: laranja, titulo: none, body) = block(
  width: 100%, height: 100%, fill: cartao-cor, radius: 6pt, inset: 22pt,
  stroke: (top: 2pt + cor),
  {
    if titulo != none { pixel(size: 14pt, fill: cor, titulo); v(12pt) }
    set text(size: 19pt)
    body
  },
)

#let item(n, body) = block(
  width: 100%, fill: cartao-cor, radius: 6pt, inset: (x: 22pt, y: 16pt),
  grid(columns: (50pt, 1fr), align: horizon,
    pixel(size: 16pt, fill: laranja, n), text(size: 20pt, body)),
)

#let captura(arquivo, w) = block(radius: 6pt, clip: true,
  stroke: 1pt + rgb("#1e305c"), image(arquivo, width: w))

// ═══════════════════════════════ 1. CAPA ════════════════════════════════════
#align(center + horizon)[
  #image("../panfleto/assets/logo-escuro.svg", width: 300pt)
  #v(30pt)
  #pixel(size: 20pt, fill: laranja)[Ritmo, atenção e coordenação]
  #v(4pt)
  #pixel(size: 14pt)[Uma nota de cada vez]
  #v(50pt)
  #text(size: 18pt)[PCS3645 · Laboratório de Projeto de Sistemas Digitais II · Bancada A5 \
    Victor Bertelli · Gabriel Zocal · Caio Nassar · Erwan P. Didelot]
]

// ═══════════════════════════════ 2. MOTIVACAO ═══════════════════════════════
#slide([Motivação], [Por que #text(fill: laranja)[música] \ para crianças com TEA?])[
  #grid(columns: (1fr,) * 3, column-gutter: 24pt, rows: 300pt,
    cartao(cor: laranja)[
      #pixel(size: 40pt, fill: laranja)[90–120] \ #v(8pt)
      *BPM* — faixa que facilita a *sincronização motora* em crianças com TEA],
    cartao(cor: azul)[
      #text(size: 40pt, fill: azul)[↓] \
      Redução de *comportamentos repetitivos* com estimulação rítmica regular],
    cartao(cor: verde)[
      #text(size: 40pt, fill: verde)[⊕] \
      Melhora em *funções cognitivas* e coordenação motora, com suporte na literatura],
  )
  #v(1fr)
  #text(size: 17pt)[O jogo oferece uma atividade rítmica estruturada e mede o desempenho.
    Não diagnostica nem substitui a terapia.]
]

// ═══════════════════════════════ 3. O PROJETO ═══════════════════════════════
#slide([O Projeto], [Beat by Bit])[
  #grid(columns: (1.2fr, 1fr), column-gutter: 40pt,
    [
      Um #hl[jogo sério] de ritmo rodando em *hardware real*: a FPGA DE0-CV é o
      juiz da partida. Notas coloridas descem por 4 pistas e a criança aperta o
      botão certo quando a nota chega à linha.

      #v(10pt)
      Desde a primeira apresentação, o protótipo virou um sistema completo:
      *sensor de mão*, *metrônomo físico*, *perfil sensorial*, *métricas por
      sessão* e *histórico por perfil*.
    ],
    captura("../panfleto/assets/s4-jogo.png", 100%),
  )
]


// ═══════════════════════════════ 7. SENSOR + X2 ═════════════════════════════
#slide([Novo · Sensor], [Energia #text(fill: laranja)[& x2]])[
  #grid(columns: (1fr, 1fr), column-gutter: 40pt,
    [
      O *HC-SR04* lê a distância da mão. Com a mão entre 5 e 30 cm, a
      #hl[barra de energia] enche; *mexendo a mão*, enche três vezes mais rápido.

      #v(10pt)
      Barra cheia liga o #hl[x2] por 8 s: cada acerto vale o dobro e as
      pistas ficam douradas.

      #v(10pt)
      *Sem punição*: o sensor só soma. Ideia validada contra a Star Power do
      Guitar Hero e as notas AIR do Chunithm.
    ],
    stack(spacing: 14pt,
      item([+2], [*Mão parada* sobre o sensor: barra cheia em ~8 s]),
      item([+6], [*Mão em movimento*: barra cheia em ~2,6 s]),
      item([x2], [*8 s de pontuação dobrada*, barra esvazia e recomeça]),
      item([Σ], [*Movimentos* e *ativações* entram nas métricas]),
    ),
  )
]

// ═══════════════════════════════ 8. METRONOMO + SENSORIAL ═══════════════════
#slide([Novo · Acessibilidade], [Metrônomo #text(fill: laranja)[& Perfil Sensorial]])[
  #grid(columns: (1fr, 1fr, 1fr), column-gutter: 24pt, rows: 360pt,
    cartao(cor: laranja, titulo: [Metrônomo físico])[
      Um *servo SG90* balança ±30° no tempo da música, batendo junto com a nota
      no alvo. Acompanha a troca de andamento do Pokémon (192 → 136 BPM).
      Na vitória, o mesmo braço *comemora*.],
    cartao(cor: azul, titulo: [Perfil sensorial])[
      Música a 50% e versão *calma* da tela: sem flashes, partículas nem
      pulsos. Fica só um anel fino no acerto. O retorno visual nunca some.],
    cartao(cor: verde, titulo: [Frequências])[
      Atenuador em 4 faixas (graves, médios, agudos, brilho), de 0 a −18 dB,
      com prévia da música enquanto ajusta. Tudo escolhido *com os botões*,
      sem chaves na placa.],
  )
]

// ═══════════════════════════════ 9. DASHBOARD ═══════════════════════════════
#slide([Novo · Métricas], [Fim de #text(fill: laranja)[Sessão]])[
  #grid(columns: (1.15fr, 1fr), column-gutter: 40pt,
    captura("../panfleto/assets/s4-fim-sessao.png", 100%),
    stack(spacing: 14pt,
      item([%], [*Taxa de acerto*, também nos displays HEX da placa]),
      item([ms], [*Assincronia*: média e desvio de cada toque, medidos na FPGA]),
      item([◧], [*Acertos por trilha e por mão* (esquerda × direita)]),
      item([↗], [*Variação* em relação à sessão anterior do perfil]),
    ),
  )
]

// ═══════════════════════════════ 10. PERFIS ═════════════════════════════════
#slide([Novo · Acompanhamento], [Perfis #text(fill: laranja)[& Evolução]])[
  #grid(columns: (1fr, 1fr), column-gutter: 40pt,
    [
      Estilo arcade: a criança escolhe um #hl[nome de 3 letras] com os botões.
      Nenhum dado pessoal sai do jogo.

      #v(10pt)
      Cada sessão é gravada no histórico local. Na tela do nome aparecem os
      *perfis salvos* e a *evolução*: taxa de acerto das últimas 10 sessões,
      desvio da assincronia e maior combo.

      #v(10pt)
      É a #hl[avaliação in-game] prometida na primeira apresentação: medir o
      progresso sem interromper a brincadeira.
    ],
    stack(spacing: 14pt,
      item([01], [*Nome* gira letra a letra: D/F trocam, J/K movem o cursor]),
      item([02], [*Histórico CSV* gravado ao sair do dashboard]),
      item([03], [*Gráficos* de taxa, assincronia e combo por perfil]),
    ),
  )
]

// ═══════════════════════════════ ROBO ═══════════════════════════════════════
#slide([Novo · Companheiro], [O #text(fill: laranja)[Robô]])[
  #grid(columns: (1fr, auto), column-gutter: 50pt,
    [
      Um robozinho impresso em 3D fica ao lado da maquete e #hl[reage à partida]
      em tempo real, com um rosto animado numa tela de 2,4".

      #v(10pt)
      A FPGA não muda: o PC já recebe o estado do jogo e manda *um byte* para
      uma *ESP32* pela USB. O rosto usa as cores do jogo.
      #v(16pt)
      #stack(spacing: 12pt,
        item([H], [*Acerto*: o robô fica feliz]),
        item([S], [*Erro*: fica triste, sem punir o jogador]),
        item([C], [*Fim da música*: comemora com confete e notas nas cores das pistas]),
      )
    ],
    block(radius: 6pt, clip: true, stroke: 1pt + rgb("#1e305c"),
      image("assets/robo-bancada.jpg", height: 470pt)),
  )
]

// ═══════════════════════════════ 12. EQUIPE ═════════════════════════════════
#slide([Equipe], [Integrantes])[
  #grid(columns: (1fr,) * 4, column-gutter: 20pt, rows: 200pt,
    ..("Victor Bertelli", "Gabriel Zocal", "Caio Nassar", "Erwan P. Didelot")
      .enumerate().map(((i, n)) => cartao(cor: trilhas.at(i))[
        #v(1fr) #align(center, text(size: 28pt, weight: "bold", fill: branco, n)) #v(1fr)]),
  )
  #v(1fr)
  #grid(columns: (1fr, auto), align: (left + bottom, right + bottom),
    text(size: 20pt)[
      *PCS3645 · Laboratório de Projeto de Sistemas Digitais II* \
      Prof. Edson T. Midorikawa · Bancada A5 · Turma 1 \
      Departamento de Engenharia de Computação e Sistemas Digitais · Escola Politécnica da USP],
    image("../panfleto/assets/icone.svg", height: 120pt),
  )
]
