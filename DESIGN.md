---
name: Painel 24/7
description: Painel administrativo dos mercados autônomos em condomínios, em Material 3 com as cores do logo.
colors:
  azul-seta: "#0070D0"
  azul-seta-claro: "#3088E0"
  marinho-contorno: "#0B2A80"
  marinho-profundo: "#061544"
  laranja-seta: "#F87000"
  vermelho-seta: "#F84000"
  amarelo-seta: "#F8B810"
  azul-suave: "#E3F0FC"
  on-azul-suave: "#00539E"
  laranja-suave: "#FFE9D6"
  on-laranja-suave: "#8A3B00"
  papel: "#FFFFFF"
  superficie-baixa: "#F1F5FC"
  superficie: "#EBF0F8"
  superficie-alta: "#E4EAF3"
  superficie-mais-alta: "#DDE4EE"
  tinta: "#171C24"
  tinta-suave: "#414855"
  linha: "#707885"
  divisoria: "#C2C9D6"
  inversa: "#2C313A"
  on-inversa: "#EEF1F8"
  sucesso: "#166534"
  sucesso-suave: "#DCFCE7"
  atencao: "#92400E"
  atencao-suave: "#FEF3C7"
  erro: "#BA1A1A"
  erro-suave: "#FFDAD6"
  on-erro-suave: "#93000A"
  offline: "#616161"
typography:
  marca:
    fontFamily: "Roboto, sans-serif"
    fontSize: "28px"
    fontWeight: 800
    lineHeight: 1.29
    letterSpacing: "-0.5px"
  headline-large:
    fontFamily: "Roboto, sans-serif"
    fontSize: "32px"
    fontWeight: 700
    lineHeight: 1.25
    letterSpacing: "-0.8px"
  headline:
    fontFamily: "Roboto, sans-serif"
    fontSize: "28px"
    fontWeight: 700
    lineHeight: 1.29
    letterSpacing: "-0.5px"
  title-large:
    fontFamily: "Roboto, sans-serif"
    fontSize: "22px"
    fontWeight: 700
    lineHeight: 1.27
  title:
    fontFamily: "Roboto, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: 1.5
    letterSpacing: "0.15px"
  body-large:
    fontFamily: "Roboto, sans-serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0.5px"
  body:
    fontFamily: "Roboto, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.43
    letterSpacing: "0.25px"
  label-large:
    fontFamily: "Roboto, sans-serif"
    fontSize: "14px"
    fontWeight: 500
    lineHeight: 1.43
    letterSpacing: "0.1px"
  label:
    fontFamily: "Roboto, sans-serif"
    fontSize: "12px"
    fontWeight: 700
    lineHeight: 1.33
    letterSpacing: "0.5px"
rounded:
  sm: "8px"
  md: "12px"
  lg: "18px"
  xl: "28px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
  xxl: "32px"
  section: "40px"
components:
  button-primary:
    backgroundColor: "{colors.azul-seta}"
    textColor: "{colors.papel}"
    typography: "{typography.label-large}"
    rounded: "{rounded.md}"
    padding: "0 24px"
    height: "48px"
  button-outlined:
    backgroundColor: "{colors.papel}"
    textColor: "{colors.azul-seta}"
    typography: "{typography.label-large}"
    rounded: "{rounded.md}"
    padding: "0 24px"
    height: "48px"
  button-text:
    textColor: "{colors.azul-seta}"
    typography: "{typography.label-large}"
    rounded: "{rounded.md}"
    padding: "0 12px"
    height: "48px"
  fab:
    backgroundColor: "{colors.azul-seta}"
    textColor: "{colors.papel}"
    rounded: "{rounded.lg}"
  input:
    textColor: "{colors.tinta}"
    typography: "{typography.body-large}"
    padding: "12px 0"
  status-badge-sucesso:
    backgroundColor: "{colors.sucesso-suave}"
    textColor: "{colors.sucesso}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "4px 12px"
  status-badge-atencao:
    backgroundColor: "{colors.atencao-suave}"
    textColor: "{colors.atencao}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "4px 12px"
  status-badge-critico:
    backgroundColor: "{colors.erro-suave}"
    textColor: "{colors.on-erro-suave}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "4px 12px"
  status-badge-info:
    backgroundColor: "{colors.azul-suave}"
    textColor: "{colors.on-azul-suave}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "4px 12px"
  chip-selecionado:
    backgroundColor: "{colors.azul-suave}"
    textColor: "{colors.on-azul-suave}"
    typography: "{typography.label-large}"
    rounded: "{rounded.sm}"
  nav-item-selecionado:
    backgroundColor: "{colors.azul-suave}"
    textColor: "{colors.on-azul-suave}"
    typography: "{typography.label-large}"
    rounded: "{rounded.md}"
    height: "40px"
  icon-well:
    backgroundColor: "{colors.superficie-alta}"
    textColor: "{colors.azul-seta}"
    rounded: "{rounded.sm}"
    size: "40px"
  list-row:
    textColor: "{colors.tinta}"
    typography: "{typography.title}"
    padding: "12px 0"
    height: "64px"
  card:
    backgroundColor: "{colors.papel}"
    rounded: "{rounded.lg}"
  dialog:
    backgroundColor: "{colors.papel}"
    rounded: "{rounded.xl}"
  snackbar:
    backgroundColor: "{colors.inversa}"
    textColor: "{colors.on-inversa}"
    typography: "{typography.body}"
    rounded: "{rounded.sm}"
---

# Design System: Painel 24/7

## Overview

**Creative North Star: "A Prancheta do Gestor"**

O Painel 24/7 é a prancheta de quem cuida de vários mercados ao mesmo tempo: uma folha clara, organizada em linhas e divisórias, onde cada informação está no lugar e o que pede ação salta à vista. O papel é branco, a tinta é um cinza-azulado escuro e a marca aparece no detalhe: o azul das setas do logo marca a ação e a seleção, e o laranja só acende como destaque gráfico. Nas telas de entrada (boas-vindas, login, onboarding) a marca toma o espaço inteiro, com o marinho profundo e o "24/7" em itálico; dentro do painel, ela recua e deixa o trabalho na frente.

O toque é amigável e leve. Cantos arredondados (12 px nos controles, 18 px nos cards, 28 px nos diálogos), status em pílulas de cor suave e frases em segunda pessoa tornam a ferramenta acolhedora para um gestor que não é técnico, sem perder a precisão: quantidades, preços e saldos aparecem com algarismos tabulares e nunca arredondados. A densidade é de ferramenta de trabalho: seções separadas por espaço, não por caixas; listas como linhas planas; indicadores numa faixa única.

A estrutura é Material 3 no Android e na web, com a mesma cara nos dois. A navegação se adapta à largura (barra inferior, rail, sidebar) e a interface precisa funcionar em pé, no condomínio, com uma mão. O sistema rejeita o dashboard de cards (grade de cards com sombra, um card por métrica ou por item) e o laranja como texto ou como cor de ação.

**Key Characteristics:**
- Papel branco com camadas tonais frias; sombra só no que flutua.
- Azul Seta para ação e seleção; Laranja Seta só como destaque gráfico.
- Linhas planas com divisória no lugar de cards; faixa de indicadores com divisórias de 1 px.
- Status sempre em palavra: pílula suave ou ponto colorido acompanhado do texto.
- Controles de 48 dp, cantos amigáveis, campos só com linha inferior.
- Marca plena nas telas de entrada; contida dentro do painel.

## Colors

Uma paleta de dois azuis e um laranja tirada do logo, sobre neutros frios levemente azulados; os tons de status (verde, âmbar, vermelho) são pares suave/escuro e só aparecem para comunicar estado.

### Primary
- **Azul Seta** (`azul-seta`): cor de ação e seleção. Botão principal, FAB, cursor, linha do campo em foco, links e ícones dentro de `icon-well`. É a semente do esquema.
- **Azul Suave / On Azul Suave** (`azul-suave`, `on-azul-suave`): o par de seleção. Item de navegação ativo, chip e segmento selecionados, badge de informação.
- **Azul Seta Claro** (`azul-seta-claro`): brilho do logo; só em gradientes de marca.

### Secondary
- **Marinho Contorno** (`marinho-contorno`): o contorno do "24" no logo. Cor secundária do esquema e base das telas de entrada.
- **Marinho Profundo** (`marinho-profundo`): o tom mais escuro do fundo de marca, no topo do degradê das telas de entrada.

### Tertiary
- **Laranja Seta** (`laranja-seta`): destaque gráfico da marca. Ícones de destaque, a segunda série dos gráficos, a barrinha em degradê do login. Nunca em texto pequeno sobre branco.
- **Laranja Suave / On Laranja Suave** (`laranja-suave`, `on-laranja-suave`): quando um destaque laranja precisa de texto legível, o texto usa `on-laranja-suave` sobre `laranja-suave`.
- **Vermelho Seta e Amarelo Seta** (`vermelho-seta`, `amarelo-seta`): cauda e ponta das setas laranja; só no degradê de marca (`vermelho → laranja → amarelo`).

### Neutral
- **Papel** (`papel`): fundo das telas, da barra superior, da navegação e dos cards.
- **Superfícies** (`superficie-baixa` → `superficie-mais-alta`): a escada tonal. `superficie-baixa` no hover de linhas e no painel de marca do login em telas largas; `superficie` no preenchimento dos campos do onboarding; `superficie-alta` no fundo do `icon-well`; `superficie-mais-alta` na trilha das barras de progresso e no badge neutro.
- **Tinta / Tinta Suave** (`tinta`, `tinta-suave`): texto principal e texto secundário (subtítulos, metadados, rótulos, ícones em repouso).
- **Linha** (`linha`): linha dos campos e contorno dos botões contornados e chips.
- **Divisória** (`divisoria`): divisórias de lista, borda da barra superior, contorno de cards, separadores da faixa de indicadores.
- **Inversa** (`inversa`, `on-inversa`): snackbar e tooltip.

### Status
- **Sucesso** (`sucesso` sobre `sucesso-suave`), **Atenção** (`atencao` sobre `atencao-suave`), **Crítico** (`on-erro-suave` sobre `erro-suave`, com `erro` nas linhas de campo), **Offline** (`offline`): exclusivos para estado. Cada tom é um par fundo/texto resolvido por `appToneColors`.

### Tema escuro
O app segue o modo do sistema (`ThemeMode.system`). O escuro remapeia os mesmos papéis, sem inverter o claro:
- **Superfícies:** `#12161D` na página, subindo em degraus frios puxados para o marinho (`#171C24`, `#1B212A`, `#232A34`, `#2C3440`); divisória `#3A424E`, linha dos campos `#8A93A0`; tinta `#E3E8F0` e tinta suave `#B4BDCA`.
- **Ação:** o Azul Seta sobe para `#8DC4FF` com texto `#00315C`, para ler bem no escuro; seleção em `#123F6E` com `#D1E4FF`. O botão tonal vira marinho profundo (`#233A73`), mantendo o papel do Marinho Contorno.
- **Marca e destaque:** o Laranja Seta e a área de marca (Azul Seta com branco) não mudam. O logo usa a versão para fundo escuro sozinho.
- **Status:** pares com fundo escuro e texto claro do mesmo tom (sucesso `#86EFAC`/`#123A22`, atenção `#FCD34D`/`#3F2C06`, crítico `#FFDAD6`/`#7A1A14`).
- **Abertura:** a splash nativa do Android também usa `#12161D` no modo escuro, para não piscar branco.

### Named Rules
**The Seta Rule.** Azul Seta é a única cor de ação. O laranja é destaque, nunca botão principal, link ou texto pequeno sobre branco.

**The Uma Marca Rule.** A paleta é do Painel 24/7 e não muda por Empresa; o white-label troca só o nome e o logo da Empresa na barra superior.

**The Status Fala Rule.** Cor de status nunca aparece sozinha: o ponto vem com a palavra, a pílula traz o rótulo.

## Typography

**Display Font:** Roboto (com sans-serif do sistema)
**Body Font:** Roboto (com sans-serif do sistema)

**Character:** Uma família só, a do sistema Android, trabalhando por peso: títulos em 700 com letterspacing negativo dão firmeza sem precisar de outra fonte, e o corpo em 400 fica neutro e legível. A voz de marca é o itálico em 800 do "24/7", reservado às telas de entrada.

### Hierarchy
- **Marca** (800 itálico, 28 px, -0.5 px): título das telas de entrada (boas-vindas, login, onboarding, 404). Nunca em conteúdo do painel.
- **Headline** (700, 28 px, -0.5 px): título de página (`AppPageHeader`). `headline-large` (700, 32 px, -0.8 px) só quando a página pede um número ou título maior.
- **Title** (700, 22 px): título de seção (`AppSectionTitle`) e título de diálogo. `title` (600, 16 px) é o título de linha de lista e de campo do onboarding.
- **Body** (400, 16 px / 14 px): `body-large` para subtítulo de página e texto de campo; `body` para metadados, subtítulo de seção e células de tabela.
- **Label** (700, 12 px, 0.5 px): rótulo de badge, cabeçalho de tabela, rótulo da navegação inferior. `label-large` (500, 14 px) nos botões e itens da sidebar.

### Named Rules
**The Algarismo Tabular Rule.** Quantidade, preço, saldo, chave, MAC e IP usam algarismos tabulares (`tabularFigures`), para colunas que não dançam e números que se comparam de relance.

**The Papéis Material Rule.** Todo texto sai de um papel do `TextTheme` (headline, title, body, label); nada de tamanho escolhido à mão por tela, para que a escala acompanhe a fonte do sistema.

## Layout

O conteúdo vive em `AppContent`: até 1440 px de largura, centralizado, com 16 px de margem no celular e 24 px a partir de 600 px. Formulários ficam numa coluna de até 760 px alinhada à esquerda. O ritmo vertical usa a escala de 4 em 4 (4, 8, 12, 16, 24, 32, 40): 8 px entre título e conteúdo, 32 px entre seções, 40 px (`section`) entre blocos maiores de formulário.

A navegação muda com a largura: barra inferior abaixo de 600 px (Início, Operação, Produtos, Estoque, Mais), `NavigationRail` de 88 px entre 600 e 1023 px, e sidebar de 260 px agrupada por domínio a partir de 1024 px, recolhível. O cabeçalho de página empilha título e ações no celular e põe as ações à direita (até 60% da largura) no desktop; "Atualizar" vira ícone no celular, que também atualiza ao puxar. Ações de formulário ficam na barra superior no desktop e fixas embaixo, em largura total, no celular.

### Named Rules
**The Espaço Separa Rule.** Seções se separam por espaço (32 px) e título, não por caixas. Divisória de 1 px separa itens de uma mesma lista.

## Elevation & Depth

A profundidade vem de camadas tonais: o papel branco é a base, e as superfícies frias (`superficie-baixa` a `superficie-mais-alta`) sobem um degrau a cada camada (hover de linha, campo preenchido, poço de ícone, trilha de progresso). Em repouso, nada tem sombra: a barra superior e a navegação são planas com borda de 1 px, e os cards são papel com contorno fino. A sombra existe só no que flutua sobre a tela: diálogo (elevação 6), menu e popup (elevação 4, sombra em tinta a 25%) e o FAB (elevação 2, 3 ao pressionar). O `surfaceTint` do Material 3 está desligado em todo o tema, para que a elevação não tinja as superfícies de azul.

### Shadow Vocabulary
- **Flutuante alto** (elevação 6 do Material): diálogos.
- **Flutuante** (elevação 4, sombra `tinta` a 25%): menus e popups.
- **Ação flutuante** (elevação 2 → 3 ao pressionar): FAB.

### Named Rules
**The Plano em Repouso Rule.** Nada tem sombra parado na página. Sombra é sinal de que algo está por cima: diálogo, menu ou FAB.

## Shapes

Cantos amigáveis em escala: 8 px (`sm`) em chips, poços de ícone, snackbar, tooltip, menus e skeletons; 12 px (`md`) em botões, segmentos e itens da sidebar; 18 px (`lg`) em cards e FAB; 28 px (`xl`) em diálogos e no topo das folhas inferiores; pílula (`pill`) em badges de status, contadores e barra de rolagem. Campos não têm caixa: são uma linha inferior de 1 px que vira 2 px em Azul Seta no foco. A exceção é o onboarding, onde os campos são preenchidos (`superficie`) com cantos de 18 px e sem linha, porque cada etapa tem poucos campos grandes.

## Components

### Buttons
Firmes no tamanho, leves no visual.
- **Shape:** cantos de 12 px (`md`), altura mínima de 48 dp.
- **Primary:** `FilledButton` em Azul Seta com texto branco, 24 px de padding lateral. Uma ação principal por tela ou painel.
- **Outlined:** contorno em `linha` sobre papel, texto em Azul Seta; ações secundárias de cabeçalho ("Novo Terminal").
- **Text:** sem fundo, 12 px de padding; "Cancelar", "Atualizar", ações de linha.
- **Tonal:** `FilledButton.tonal` para ações de apoio dentro do conteúdo ("Consultar chave").
- **Icon:** 48 dp, ícone em `tinta-suave`, sempre com tooltip.
- **FAB:** Azul Seta, cantos de 18 px, um por tela, só para a ação principal de listas ("Novo planograma").

### Chips
- **Style:** papel com contorno em `linha` e texto em `tinta-suave`; cantos de 8 px; sem elevação.
- **State:** selecionado vira Azul Suave com texto e check em On Azul Suave, sem contorno.

### Segmented Button
- Contorno em `linha`, altura mínima de 40 dp; segmento selecionado em Azul Suave sem ícone de check. Usado para tipo de operação (Entrada/Saída/Ajuste), abrangência e escolha entre vincular ou criar.

### Cards / Containers
- **Corner Style:** 18 px (`lg`).
- **Background:** papel.
- **Shadow Strategy:** nenhuma (ver Elevation & Depth).
- **Border:** 1 px em `divisoria`.
- **Uso:** raro. Diálogos, prévias e itens selecionados como unidade. Nunca um card por métrica ou por linha de lista.

### Inputs / Fields
- **Style:** sem caixa e sem preenchimento; linha inferior de 1 px em `linha`; rótulo sempre flutuando acima em `tinta-suave`; 12 px de padding vertical.
- **Focus:** linha de 2 px em Azul Seta; rótulo e ícone de prefixo passam para Azul Seta.
- **Error / Disabled:** linha e rótulo em `erro` (2 px no foco), mensagem embaixo em até 2 linhas; desabilitado com linha em `divisoria`.
- **Máscaras e validação:** CPF, CNPJ, CEP, telefone, data, chave da NF-e, MAC e quantidade são formatados enquanto se digita; a validação acontece no `Form` e mostra o erro no próprio campo.

### Formulário curto (`AppFormDialog` + `showAppForm`)
- **Celular (< 600 px):** folha inferior com alça e conteúdo rolando acima do teclado. A ação principal fica à direita ocupando o resto da largura, ao alcance do polegar; com fonte grande do sistema, as ações empilham com a principal em cima.
- **Tablet e desktop:** o mesmo widget vira `AlertDialog` rolável.
- **Uso:** toda edição curta (contar item do inventário, nova categoria, posição do planograma, senha do certificado, pareamento). Diálogo puro fica só para confirmar uma decisão.

### Seletor de produto (`ProdutoSelectField`)
- Campo que abre uma busca por nome, SKU ou código de barras, com leitor pela câmera no celular; um código lido que bate com um único produto já o escolhe.
- Começa vazio: nunca pré-escolher o primeiro produto do catálogo.
- Nunca um menu suspenso com o catálogo inteiro.

### Navigation
- **Sidebar (≥ 1024 px):** 260 px, papel, itens de 40 px agrupados por domínio com rótulo de grupo; item ativo em Azul Suave com texto 600; contador de alertas em pílula `erro-suave`. Recolhível para rail.
- **Rail (600–1023 px):** 88 px, indicador em Azul Suave, rótulo só no item selecionado.
- **Barra inferior (< 600 px):** 80 dp, papel sem elevação, indicador em Azul Suave, rótulos em `label` (700, 12 px).
- **Barra superior:** papel, 64 px, sem elevação e sem mudança ao rolar, borda inferior de 1 px; título à esquerda, nome e logo da Empresa.

### Status Badge e Status Dot (signature)
- **Badge:** pílula com fundo suave e texto escuro do mesmo tom, `label` em 700 com 0.5 px, 4 × 12 px de padding, ícone opcional de 16 px. Tons: neutro, info, sucesso, atenção, crítico.
- **Dot:** ponto colorido sempre seguido da palavra; no estado online, emite três ondas ao aparecer ("está no ar agora") e não fica em loop.

### List Row (signature)
Substitui o "um card por item". Linha plana com altura mínima de 64 dp (48 dp densa), 12 px de padding vertical, divisória de 1 px embaixo e hover em `superficie-baixa`. À esquerda, opcionalmente, um `icon-well` (40 px, `superficie-alta`, cantos de 8 px, ícone de 22 px em Azul Seta); no meio, título em `title` e metadado em `body` `tinta-suave`; à direita, badge, valor ou chevron. Entra escalonada (60 ms entre linhas, até 8) na primeira exibição.

### KPI Strip (signature)
Indicadores lado a lado numa faixa única entre divisórias de 1 px, colunas separadas por linha vertical; 2 colunas no celular, uma a cada 180 px no desktop. O valor só ganha cor de status quando pede atenção.

### Brand Backdrop
Fundo das telas de entrada: degradê vertical de Marinho Profundo a Marinho Contorno e azul, com um arco de luz no canto inferior; conteúdo em branco; o laranja fica por conta do logo animado.

### Motion
Toda animação sai de `AppMotion`: 120 ms para feedback imediato, 200 ms para troca de estado e fade, 350 ms para entradas e troca de etapa; entra com `easeOutCubic`, sai com `easeInCubic`. Troca de tela é um fade com deslocamento curto vindo da direita, igual em todas as plataformas. Com "reduzir movimento" ligado, tudo vira corte seco e nada gira em loop.

## Do's and Don'ts

### Do:
- **Do** usar Azul Seta (`azul-seta`) para a ação principal e Azul Suave para seleção; uma ação principal por tela.
- **Do** separar seções por 32 px de espaço e um `AppSectionTitle`, e itens de lista por divisória de 1 px em `divisoria`.
- **Do** usar `AppListRow` para listas e `AppKpiStrip` para indicadores.
- **Do** manter todo alvo de toque com pelo menos 48 dp e campos com máscara e validação no `Form`.
- **Do** mostrar status com a palavra: `AppStatusBadge` ou `AppStatusDot`, nos tons do `appToneColors`.
- **Do** usar algarismos tabulares em quantidade, preço, saldo e códigos.
- **Do** reservar o itálico 800 do "24/7" e o `BrandBackdrop` às telas de entrada.
- **Do** usar só os papéis de cor (`ColorScheme` e `AppThemeColors`) nas telas, nunca hex solto: é isso que faz o mesmo código funcionar no tema claro e no escuro.

### Don't:
- **Don't** montar dashboard de cards: grade de cards com sombra, um card por métrica ou um card por item de lista.
- **Don't** usar o Laranja Seta em texto pequeno sobre branco nem como cor de botão, link ou ação principal; para texto em laranja, use `on-laranja-suave` sobre `laranja-suave`.
- **Don't** colocar sombra em elemento em repouso nem reativar o `surfaceTint` do Material 3.
- **Don't** pintar o painel com as cores de uma Empresa; só nome e logo mudam.
- **Don't** mostrar um ponto colorido sem a palavra do status.
- **Don't** escolher tamanho de fonte à mão por tela; use os papéis do `TextTheme`.
- **Don't** animar fora das durações e curvas de `AppMotion` nem ignorar o "reduzir movimento".
