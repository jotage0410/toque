<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Resources/Brand/logo-dark.svg">
    <img src="Resources/Brand/logo.svg" alt="Toque" width="280">
  </picture>
</p>

<h3 align="center">Uma Touch Bar que você desenha.</h3>

<p align="center">
  Abra no Claude Code e peça a barra que quiser, ou escreva um tema em poucas linhas de JSON e veja mudar
  na hora em que salva. Botões que rodam qualquer coisa.<br>
  Claude Code, o seu CI e qualquer script ou API debaixo dos dedos. Grátis e de código aberto.
</p>

<p align="center">
  <a href="https://github.com/jotage0410/toque/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/jotage0410/toque/actions/workflows/ci.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="Licença MIT" src="https://img.shields.io/badge/license-MIT-0E0F13"></a>
  <img alt="macOS 12 ou mais novo" src="https://img.shields.io/badge/macOS-12%2B-0E0F13">
  <img alt="Apple silicon e Intel" src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-0E0F13">
</p>

<p align="center">
  <a href="https://jotage0410.github.io/toque/"><b>Site</b></a> ·
  <a href="docs/gallery.md"><b>Galeria de temas</b></a> ·
  <a href="docs/themes.md">Temas</a> ·
  <a href="docs/integrations.md">Integrações</a> ·
  <a href="docs/widgets.md">Widgets</a> ·
  <a href="ROADMAP.md">Planos</a> ·
  <a href="README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="docs/images/hero.gif" alt="Uma Touch Bar de verdade trocando entre temas do Toque e depois o tema Palco, com o mascote avisando que o build passou" width="100%">
</p>

## Do seu jeito, pedindo ao Claude

O Toque foi feito para ser mudado pedindo. Clone, abra no
[Claude Code](https://docs.claude.com/en/docs/claude-code) e diga o que quer:

```bash
git clone https://github.com/jotage0410/toque.git
cd toque
claude
```

> *faz uma barra pra edição de vídeo, escura, com as teclas da linha do tempo só no Final Cut*<br>
> *um tema igual ao do meu VS Code*<br>
> *troca o mascote que anda por um gato*<br>
> *põe o status do GitHub Actions na barra*

O Claude instala o Toque se você não tiver, escreve a sua barra, aplica e olha a sua Touch Bar de verdade
antes de dizer que terminou. Os passos que ele segue estão em [`.claude/skills/touchbar`](.claude/skills/touchbar/SKILL.md);
Codex, Cursor e outros agentes seguem os mesmos ([AGENTS.md](AGENTS.md)). Você não precisa abrir nenhum JSON,
e tudo o que ele escreve é um arquivo pequeno que dá para ler e desfazer.

Esta barra saiu de uma frase, *"quero uma barra pra programar com o Claude, tema neon, e troca o mascote
por um gato"*, dita a um Claude que nunca tinha visto o projeto. Uma captura da Touch Bar de verdade:

<p align="center"><img src="docs/images/asked-neon-cat.png" alt="Touch Bar preta em rosa neon: esc, Claude, respostas, o nome toque, um gato andando, o botão Explicar, o volume com o gato no botão, a hora" width="100%"></p>

O gato está em [examples/characters](examples/characters/cat.json), pronto para usar.

## Por que o Toque

A Touch Bar é uma faixa de vidro que podia ser qualquer coisa e quase sempre mostrava os mesmos botões.
O Toque deixa ela com a sua cara:

- **Desenhe como uma página web, veja como um app nativo.** Um tema é um JSON pequeno: cores, fonte,
  cantos, material, o jeito como as coisas se mexem. Salvou, a barra se redesenha na hora. São mais de
  trinta temas na [galeria](docs/gallery.md), e *Theme → New Theme from Current…* faz uma cópia para você
  começar.
- **Materiais premium.** Vidro líquido com luz na borda de cima e contorno em gradiente, um visual Native
  igual ao da Touch Bar da Apple, vidro fosco, contorno fino ou cor chapada, na barra toda ou num botão só.
- **RGB com bom gosto.** Um arco-íris que corre em volta das teclas, ondas, aurora, respiração, estrelas,
  uma onda saindo do dedo ou teclas que acendem ao toque. Desenhado na placa de vídeo (cerca de 1 % de
  CPU), e descansa no Pouca Energia e com Reduzir movimento.
- **Movimento com personalidade.** Toques que amassam como gelatina e sliders que esticam (Elástica), ou um
  palco onde um mascote anda pela barra e fala quando algo acontece (Palco).
- **Claude Code debaixo dos dedos.** Veja se a sessão está pensando, rodando uma ferramenta, esperando
  você ou pronta. Quando o Claude precisa de você, a barra pisca e vibra no dedo; um toque traz o terminal
  dele para a frente. Botões de perguntar ao Claude corrigem, traduzem ou explicam o texto selecionado em
  qualquer app.
- **Qualquer coisa fala com a barra.** `toque set deploy "no ar" --icon checkmark.circle.fill` de um script,
  de um cron ou de um link `toque://`, e aparece. Puxe um valor de qualquer API JSON, rode qualquer Atalho.
- **Digitação no seu tema.** Clicou num campo de texto, o meio da barra vira as palavras que o macOS
  sugere e um botão de emoji, com o mesmo visual do resto da barra; toque numa palavra para escrevê-la.
  Prefere as sugestões da Apple? *Ao digitar* no menu. O app que você prefere com a Touch Bar dele fica com
  ela: *Usar a Touch Bar do próprio Chrome*.
- **Os seus apps também no seu tema.** Voltar, avançar, recarregar e as suas abas no Chrome e no Safari;
  modos de visualização e nova pasta no Finder; responder e arquivar no Mail; checklist e estilos no Notas;
  paleta de comandos, terminal e depurador no VS Code; hoje, os modos de exibição e novo evento no Calendário;
  concluir, sinalizar e recuar nos Lembretes; favoritar, girar, editar e recortar no Fotos; paleta, links e grafo
  no Obsidian; microfone, câmera, compartilhar tela e levantar a mão no Zoom e no Teams; apresentar, slides e
  comentários no Keynote; linhas, colunas, ordenar e filtrar no Numbers; volume e MiniPlayer no Música, com o
  visual do resto da barra em vez da barra padrão.
- **Uma segunda barra no ⌥.** Marque itens com `"holding": "option"` e eles tomam a barra enquanto você
  segura ⌥ (ou ⌘, ⌃, ⇧); solte e a sua barra volta. Um ⌘C rápido, ou ⇧ segurado para uma maiúscula, não mexe nela.
- **Sem Touch Bar? Ela mora na tela.** Aperte ⌃⌥⌘T e a mesma barra flutua acima do Dock, em qualquer Mac,
  com o seu tema e os seus botões.
- **Começa em um minuto.** Uma janela de boas-vindas pede a única permissão necessária, oferece uma barra
  inicial (Essencial, Desenvolvedor, Mídia) e um tema, e guarda uma cópia do que você tinha.
- **Tudo o que o MTMR fazia continua aqui.** Mais de 35 widgets (mídia, bateria, AirPods, clima,
  calendário, Pomodoro, rede, ejetar, Sidecar…), gestos, grupos, o Personalizador visual e a sua barra do
  MTMR importada na primeira abertura. Em português, inglês e chinês simplificado.

<p align="center">
  <img src="docs/images/themes/native.png" alt="Tema Native, perto da Touch Bar da Apple" width="100%"><br>
  <img src="docs/images/themes/liquid-glass.png" alt="Tema Liquid Glass" width="100%"><br>
  <img src="docs/images/themes/liquid-glass-light.png" alt="Tema Liquid Glass Light" width="100%"><br>
  <img src="docs/images/themes/minimal.png" alt="Tema Minimal" width="100%"><br>
  <img src="docs/images/effects/rgb.gif" alt="Tema RGB: um arco-íris corre em volta de cada tecla" width="100%"><br>
  <sub>Capturas de uma Touch Bar de verdade. Mais na <a href="docs/gallery.md">galeria</a>.</sub>
</p>

<p align="center">
  <img src="docs/images/apps/switching.gif" alt="Uma Touch Bar de verdade no tema Palco: as sugestões de digitação, depois as barras do Chrome com as abas, do Finder, do Mail, do Notas e do VS Code, com o esc e a direita parados" width="100%"><br>
  <sub>Uma barra, app por app: ao digitar, no Chrome, no Finder, no Mail, no Notas e no VS Code o meio vira o que aquele momento pede, no seu tema.</sub>
</p>

| O Claude está pensando | Rodando uma ferramenta | Precisa de você | Pronto |
| --- | --- | --- | --- |
| ![Pensando](docs/images/claude-thinking.png) | ![Rodando uma ferramenta](docs/images/claude-tool.png) | ![Precisa de você](docs/images/claude-needs-you.png) | ![Pronto](docs/images/claude-done.png) |

## Instalar

O Toque é grátis e de código aberto, sem conta paga da Apple por trás, então os downloads não são
notarizados pela Apple. Dois jeitos de instalar:

**Baixar.** Pegue o `Toque-<versão>-unsigned.zip` em
[Releases](https://github.com/jotage0410/toque/releases/latest), descompacte, mova o Toque para Aplicativos
e abra uma vez; o macOS recusa na primeira. Abra **Ajustes do Sistema → Privacidade e Segurança**, desça até
o aviso sobre o Toque e clique em **Abrir Mesmo Assim**. Ou, no Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/Toque.app
```

Depois de uma atualização, o macOS esquece a permissão de Acessibilidade: tire o Toque da lista e
adicione de novo ([FAQ](docs/faq.md#macos-says-toque-cannot-be-opened-or-cannot-be-verified-what-do-i-do)).

**Compilar do código**, sem aviso nenhum:

```bash
git clone https://github.com/jotage0410/toque.git
cd toque
./build.sh run
```

`./build.sh run` compila uma cópia de desenvolvimento e abre (`./build.sh help` lista os outros comandos,
como `release` e `dmg`). Mova o `Toque.app` para `/Applications` para ficar com ele. A janela de
boas-vindas guia a permissão de Acessibilidade, que o Toque precisa para mandar teclas como Esc e as de
mídia. Se você usava o MTMR, feche ele antes: o Toque traz a sua barra, as fontes e as imagens.

Requisitos: macOS 12 ou mais novo. Um MacBook Pro com Touch Bar, ou qualquer Mac com a barra na tela.
Desenvolvido e testado no macOS 27 com M2.

## Do seu jeito

Tudo fica em `~/Library/Application Support/Toque/`:

| Arquivo | O que é |
| --- | --- |
| `items.json` | a sua barra: quais itens, onde, com que largura (*Open preset* no menu) |
| `themes/*.json` | os seus temas; `themes/examples/` tem os de fábrica para copiar |
| `channels/*.json` | valores que scripts e apps põem na barra |
| `bin/toque` | o comando de terminal |

Um tema inteiro pode ser deste tamanho:

```json
{
  "$schema": "../theme.schema.json",
  "name": "Dusk",
  "material": "liquidGlass",
  "backgroundGradient": ["#6B4A8E", "#2C2556", "#11131F"],
  "backgroundAngle": 0,
  "textColor": "#FFFFFF",
  "cornerRadius": 10
}
```

![O tema Dusk numa Touch Bar de verdade](docs/images/themes/dusk.png)

Salve como `themes/dusk.json`, escolha no menu **Theme** e continue editando: a barra acompanha cada
salvamento. Todas as chaves estão em [docs/themes.md](docs/themes.md), e o JSON schema dá autocompletar no
seu editor. Barras de exemplo ficam em [examples/presets](examples/presets).

## Integrações em um minuto

```bash
# Ponha qualquer coisa na barra (adicione {"type": "channel", "id": "deploy"} ao items.json)
toque set deploy "subindo…" --icon arrow.up.circle --state busy
toque set deploy "no ar" --icon checkmark.circle.fill --color "#3CCB7F" --state done --expires 60

# Diga algo (no Palco, o mascote fala num balão)
toque toast "Hora do café"

# Troque de tema por um script ou um Atalho
open -g "toque://theme?use=midnight"
```

O `toque` fica em `~/Library/Application Support/Toque/bin/`; ponha no seu `PATH` ou chame pelo caminho
completo.

**Claude Code:** adicione `{"type": "claudeCode"}` à barra e escolha **Claude Code → Install Hooks in
Claude Code…** no menu. Ele só mostra o estado: o Toque nunca responde nem aprova nada pelo Claude. Os
botões de **perguntar ao Claude** usam o [Claude Code](https://docs.claude.com/en/docs/claude-code) que você
já tem, sem ferramentas e sem guardar a sessão, então não há chave de API para cuidar. Detalhes em
[docs/integrations.md](docs/integrations.md).

## Documentação

| | |
| --- | --- |
| [Temas](docs/themes.md) · [Galeria](docs/gallery.md) | todas as chaves de tema, fontes, movimento, como compartilhar |
| [Integrações](docs/integrations.md) | canais, `toque`, `toque://`, Claude Code, perguntar ao Claude, JSON, Atalhos, a barra na tela |
| [Widgets](docs/widgets.md) | todos os tipos de item, parâmetros e ações |
| [Perguntas frequentes](docs/faq.md) | permissões, MTMR, sem Touch Bar, problemas |
| [Arquitetura](docs/ARCHITECTURE.md) | como o código se organiza e onde mexer em cada coisa |
| [Publicação](docs/releasing.md) | como uma versão é montada e publicada (sem assinatura), e assinatura para forks |

A documentação técnica está em inglês.

## Contribuir

Mostre a barra que você fez em [Show and tell](https://github.com/jotage0410/toque/discussions/categories/show-and-tell)
e pergunte em [Q&A](https://github.com/jotage0410/toque/discussions/categories/q-a). Relatos de defeito, temas
e widgets são bem-vindos: veja [CONTRIBUTING.md](CONTRIBUTING.md) e os [planos](ROADMAP.md). Um tema novo é um arquivo JSON e uma captura; o formulário de
[envio de tema](.github/ISSUE_TEMPLATE/theme_submission.yml) cuida do resto. Leia o
[Código de Conduta](CODE_OF_CONDUCT.md) e informe problemas de segurança em particular, como diz o
[SECURITY.md](SECURITY.md). Como as decisões são tomadas: [GOVERNANCE.md](GOVERNANCE.md).

## Créditos

O Toque é um fork do [MTMR — My TouchBar My Rules](https://github.com/Toxblh/MTMR), de Anton Palgunov e
colaboradores. Obrigado pelos anos de trabalho no melhor app aberto de Touch Bar. Avisos de terceiros
estão em [NOTICE.md](NOTICE.md).

## Licença

[MIT](LICENSE), grátis e de código aberto, sem versão paga. Veja [NOTICE.md](NOTICE.md) para o projeto de origem
e as partes de terceiros.
