# Design System: PassFin

## 1. Visual Theme & Atmosphere
Interface financeira calma, legível e organizada. A saudação e o resumo mensal formam um topo contínuo; as demais seções usam superfícies discretas para separar ações e informações. O design deriva do aplicativo local, sem projeto Stitch associado.

## 2. Color Palette & Roles
- Azul profundo (#0058D9): identidade e ações principais no tema claro.
- Azul luminoso (#82B7FF): destaque no tema escuro.
- Branco (#FFFFFF): fundo claro.
- Cinza quase branco (#F7F8FA): superfícies claras.
- Preto (#000000): fundo escuro.
- Grafite (#121416): superfícies escuras.
- Receita e sucesso (#146C43 no claro, #81C784 no escuro) e erro (#B91C1C no claro, #F87171 no escuro): textos e valores com contraste mínimo de 4,5:1.
- Contorno de campos com contraste mínimo de 3:1 sobre a superfície.
- Tinta azul (#102B50) e branco suave (#F5F7FA): texto principal conforme o tema.

As cores personalizadas passam pelos ajustes de contraste existentes. O resumo do painel, o
total de Lançamentos e o número principal da Análise são os únicos blocos de cor da interface: preservam a cor escolhida no tema,
lisa, com contraste mínimo de 7:1 com texto branco. O do painel tem cantos inferiores de 28 pontos. No restante, a cor só aparece onde informa: ações,
seleção, categorias e receitas. Despesas usam a cor de texto padrão com sinal negativo; vermelho fica
para erro, limite excedido e exclusão.

## 3. Typography Rules
Inter, com texto corrente de 14–16 pontos e legendas a partir de 12 pontos. Pesos médios identificam ações; títulos e valores recebem maior peso. Respeitar a escala de texto do sistema e permitir quebra de linhas. Valores monetários nunca quebram no meio do número: reduzem para caber ou descem para a linha abaixo do título.

## 4. Component Stylings
- **Buttons:** cantos suavemente arredondados (16 pontos), rótulos claros e estado de carregamento. O botão flutuante (`AppFab`) mostra só o ícone ao rolar para baixo ou com fonte ampliada.
- **Lists:** `AppListRow`, sem caixa, separadas por uma linha fina. O ícone da linha usa `AppIconBadge`, com a cor do tema sobre um tom claro dela; categorias mantêm a própria cor. Títulos ocupam até duas linhas.
- **Total de Lançamentos:** bloco liso na cor do tema com texto branco, a mesma cor do resumo do Painel, alinhado às linhas da lista.
- **Cards/Containers:** só para agrupar resumos, gráficos e blocos de conteúdo; superfície lisa, sem borda, sombra ou gradiente, cantos de 20 pontos. Modais mantêm cantos amplos (24 pontos).
- **Inputs/Forms:** contorno suave, foco explícito e mensagens próximas do campo.
- **Sheets:** `showAppSheet` com `AppSheet`: alça, título à esquerda, rolagem e teclado tratados. Formulários curtos usam folha, não diálogo; quando há rascunho ou salvamento em curso, `isDismissible: false`.
- **Confirmations:** `showAppConfirmDialog`; exclusões usam `destructive: true`. O botão nomeia a ação.
- **Empty, error and loading:** `AppFeedbackPanel` centralizado, sem caixa, e skeletons no formato do conteúdo. Falha de carregamento nunca aparece como R$ 0,00: o valor vira “—” com opção de tentar novamente.
- **Copy:** rótulos em caixa normal (só a primeira letra maiúscula).
- **Section headings:** apenas texto, em caixa normal, sem ícone decorativo.
- **Section actions:** ícones de navegação em alvos de 48 pontos, alinhados ao título. Análise e
  lista completa têm tooltips e nomes acessíveis; não ocupam uma linha separada.
- **Feedback:** operações remotas devem informar sucesso, ausência de autorização ou falha. Verificar o Drive consulta a API sem abrir login automaticamente.

## 5. Layout Principles
Margens de 16–24 pontos e espaçamento consistente. Resumo integrado ocupa toda a largura disponível no topo. Grades se adaptam a telas maiores; listas reservam espaço para ações flutuantes. Tema, ordem, visibilidade e apresentação do resumo são personalizáveis.

## Decisões e escopo
Entendimento: concluir o README breve, corrigir Drive e metas, integrar o resumo e refinar componentes compartilhados. Preservar dados, autenticação e arquitetura Riverpod existentes.

Premissas: uso pessoal, mesmos volumes de dados atuais, sem novas dependências ou migração. A consulta de verificação é somente leitura e tem limite de tempo. Layout é persistido no perfil existente; perfis antigos recebem o resumo integrado por padrão.

Decisão: evolução incremental do sistema existente, em vez de uma substituição visual completa. Risco moderado de regressão visual por componentes compartilhados; validar com testes de widgets, análise estática e capturas. Próximo passo: implementação e validação. Login OAuth real depende de conta e configuração do dispositivo.

## Estado
Telas observam só o que usam: `ref.watch(provider.select(...))`. Streams por usuário, mês ou meta são `autoDispose`, com `keepAliveFor` quando reabrir a tela logo em seguida mostraria carregamento de novo.

### Sem conexão

Ação do usuário nunca espera o servidor para sempre. Gravação simples usa `confirmOrQueue`; gravação que lê antes de escrever usa `runAtomic`, que faz transação com rede e lote enfileirado sem rede. Valores em dinheiro mudam por incremento, e cada movimentação de meta tem um identificador reservado para que uma nova tentativa não conte duas vezes. Se o servidor recusar algo que ficou na fila, o app abre um aviso que só fecha com toque.

### Avisos e datas

O aviso flutuante fica 16 dp acima do botão principal; telas sem botão reservam o mesmo espaço com `AppFabClearance`. No calendário, cada dia tem pelo menos 48 dp em telas de 360 dp ou mais, em pé. Sinal colado ao valor: `-R$ 10,00` e `+R$ 10,00`. Escreva sempre "e-mail".

## Matriz mobile
`test/visual/mobile_matrix_test.dart` renderiza 42 telas em 320×568 (texto 2x), 360×640 (1,3x), 390×844 nos dois temas e 844×390. Qualquer overflow ou valor quebrado falha o teste. `test/visual/mobile_surfaces_test.dart` cobre folhas, diálogos, teclado aberto e estados de carga, vazio e erro. Com `CAPTURE_UI=1 CAPTURE_DIR=<pasta>`, salva as capturas.

## Validação da revisão anterior
Capturas de painel e metas inspecionadas em 320, 390 e 1024 pontos, nos dois temas. Em 320 pontos, escala de texto de 180%: valor principal em uma linha, receitas/despesas com quebra de texto e cabeçalhos sem compressão pela ação lateral. Metas começam no topo e o botão estendido mantém seu rótulo dentro da área visível. Capturas usam dados fictícios e a fonte Roboto local como substituta de Inter, sem download de fontes.

381 testes passaram, incluindo regressões de contraste existentes, responsividade, abertura do formulário de metas, autorização expirada, falha de API e timeout da verificação. Análise estática de `lib`, `test/core`, `test/features` e `test/visual` sem problemas. A pasta local preexistente `test/temp_capture` não integra essa validação: contém referências a uma tela removida. OAuth real e leitura por tecnologia assistiva em dispositivo não foram verificados nesta revisão.

## Identidade PassFin

Carteira arredondada com uma cédula e uma chave central. Arquivos SVG editáveis, PNGs, ícones mobile e instruções de reprodução estão no [guia de marca](docs/branding/README.md). A marca mantém seu azul próprio mesmo quando o usuário personaliza a cor da interface. O tema claro usa fundo branco; o escuro, preto com superfícies grafite.
