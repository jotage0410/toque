# Toque

**Uma Touch Bar que você desenha.** O Toque transforma a Touch Bar do seu MacBook Pro numa barra sua:
temas escritos em poucas linhas de JSON que mudam na hora em que você salva, botões que rodam qualquer
coisa e integrações ao vivo — Claude Code, o seu CI, qualquer script ou API JSON — debaixo dos dedos.

[English](README.md) · [Temas](docs/themes.md) · [Integrações](docs/integrations.md) ·
[Widgets](docs/widgets.md) · [Mudanças](CHANGELOG.md)

![O tema Palco numa Touch Bar de verdade: o mascote anda pela barra e avisa quando algo acontece](docs/images/palco-toast.png)

![Uma barra de desenvolvimento: o Claude Code precisa de você, o CI passou, uma resposta do Claude e botões de perguntar](docs/images/claude-dev.png)

## O que tem

- **Tema é arquivo, e ao vivo.** Um tema é um JSON em `themes/`. Mude uma cor, a fonte, o fundo ou o
  movimento e a barra se redesenha quando você salva. Vêm sete temas; *Theme → New Theme from Current…*
  copia o que você usa para começar dele.
- **Movimento com personalidade.** Toques e sliders elásticos (Elástica), ou um mascote que anda pela barra,
  reage ao volume e ao brilho e fala quando algo acontece (Palco).
- **Claude Code na barra.** Veja se a sessão está pensando, usando uma ferramenta, esperando você ou pronta.
  A barra pisca e vibra quando o Claude precisa de você; um toque traz o terminal dele para a frente.
- **Pergunte ao Claude de qualquer app.** Um botão manda o texto selecionado ao Claude com a sua instrução
  ("corrige", "traduz", "explica") e devolve a resposta no lugar.
- **Canais: qualquer coisa fala com a barra.** `toque set deploy "no ar" --icon checkmark.circle.fill`
  num script, no cron ou num link `toque://`, e a barra mostra.
- **Qualquer JSON, qualquer atalho.** Mostre um valor de qualquer API (`httpJson`) e rode atalhos do app
  Atalhos num botão.
- Tudo do MTMR continua: mais de 35 widgets (mídia, bateria, AirPods, clima, agenda, Pomodoro, rede, ejetar,
  Sidecar…), gestos, grupos e o editor visual.

## Instalar

Por enquanto você compila (builds assinados e notarizados vêm na primeira versão):

```bash
git clone https://github.com/jotage0410/toque.git
cd toque
xcodebuild -project Toque.xcodeproj -scheme Toque -configuration Release \
  -derivedDataPath build CODE_SIGN_IDENTITY="-" build
open build/Build/Products/Release/Toque.app
```

Mova o `Toque.app` para `/Aplicativos` e libere em **Ajustes do Sistema → Privacidade e Segurança →
Acessibilidade** (é o que permite mandar Esc e as teclas de mídia). Se usava o MTMR, feche-o antes: o Toque
importa o preset, as fontes e as imagens do MTMR na primeira abertura.

Precisa de um MacBook Pro com Touch Bar e macOS 12 ou mais novo. Feito e testado no macOS 27 com M2.

## Do seu jeito

Tudo fica em `~/Library/Application Support/Toque/`: `items.json` (a sua barra), `themes/` (seus temas;
`themes/examples/` tem os de fábrica), `channels/` (o que scripts e apps põem na barra) e `bin/toque`
(o comando).

Um tema inteiro pode ser só isto:

```json
{
  "$schema": "../theme.schema.json",
  "name": "Pôr do sol",
  "background": "#2B1B3D",
  "buttonBackground": "#FF7A5926",
  "textColor": "#FFE8D6",
  "borderColor": "#FF7A59",
  "cornerRadius": 12,
  "pattern": "dots",
  "font": "Avenir Next",
  "motion": "elastica"
}
```

Salve como `themes/por-do-sol.json`, escolha no menu **Theme** e siga editando: a barra acompanha cada
salvamento. Todas as chaves estão em [docs/themes.md](docs/themes.md).

## Integrações em um minuto

```bash
toque set deploy "subindo…" --icon arrow.up.circle --state busy
toque set deploy "no ar" --icon checkmark.circle.fill --color "#3CCB7F" --state done --expires 60
toque toast "Hora do café"
open -g "toque://theme?use=midnight"
```

Claude Code: ponha `{"type": "claudeCode"}` na barra e escolha **Claude Code → Install Hooks in Claude
Code…** no menu. Os botões de perguntar usam o [Claude Code](https://docs.claude.com/en/docs/claude-code)
com login feito (`claude`, depois `/login`). Detalhes em [docs/integrations.md](docs/integrations.md).

## Contribuir

Defeitos, temas e widgets são bem-vindos: veja [CONTRIBUTING.md](CONTRIBUTING.md), o
[Código de Conduta](CODE_OF_CONDUCT.md) e, para falhas de segurança, [SECURITY.md](SECURITY.md).

## Créditos e licença

O Toque nasceu do [MTMR — My TouchBar My Rules](https://github.com/Toxblh/MTMR), de Anton Palgunov e
colaboradores. Licença [MIT](LICENSE); o mascote do Palco e a marca Manda Boa são da Manda Boa
([NOTICE.md](NOTICE.md)).
