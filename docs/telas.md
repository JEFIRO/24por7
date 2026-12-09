# Telas

- Login administrativo: CPF, senha com botão para mostrar/esconder, loading, mensagem de erro e link "Esqueci minha senha".
- Recebi um convite (no login): diálogo com o código do convite que veio no e-mail (aceita colar); código inválido mostra o erro no campo e o válido abre o aceite já preenchido. É o caminho do app Android, que não abre o link.
- Aceite do convite (`/convite-equipe?token=...`, pública): carrega o convite (empresa, nome, papel, e-mail mascarado e validade), pede CPF com máscara e dígito verificador, senha de 8 a 72 caracteres com mostrar/esconder e sobrenome opcional; erros do servidor vão para o campo (senha errada, CPF) ou num aviso (já é da equipe, outra empresa, conta desativada, muitas tentativas). Convite vencido ou usado mostra "Convite inválido ou expirado". Ao aceitar, abre a sessão da pessoa convidada e vai para o Início; o token sai da barra de endereço.
- Recuperar senha: CPF, código de 6 dígitos enviado ao e-mail (com reenvio) e nova senha com confirmação; ao concluir volta ao login com o CPF preenchido.
- Home: acesso destacado a Promoções e aos fluxos existentes de Produto.
- Produtos: lista com SKU, barcode principal/quantidade de códigos, preço e status; loading, erro/retry, vazio e refresh.
- Cadastro/edição de Produto: dados comerciais, vários códigos de barras, principal, fiscal opcional e ativo.
- Associação ao Condomínio: seleção do Condomínio, quantidade inicial com três casas (inclusive negativa) e disponibilidade. É executada após o cadastro ou pela edição.
- Condomínios e Terminais: filtro por Condomínio, heartbeat/status, telemetria e Point vinculada.
- Onboarding: 3 etapas (Você, Empresa, Revisão). A senha é digitada duas vezes. O CNPJ busca razão social, endereço e contato na BrasilAPI e só pede o que faltar; sem resposta, libera o preenchimento manual. O CNPJ só com zeros é aceito para testes (não vai à BrasilAPI; o servidor só aceita com `CNPJ_TESTE_ENABLED`). Envia gestor e Empresa; ao concluir entra como o gestor e abre o Início, onde a faixa de configuração pede o primeiro Condomínio e o Terminal.
- Lista de promoções: filtros, cards, status automático, pull-to-refresh e nova promoção.
- Cadastro/edição: campos dinâmicos por abrangência/tipo, datas e seleção múltipla.
- Detalhes: regra, período, prioridade, produtos, editar e ativar/desativar.
- Sugestões (menu Catálogo): produtos pedidos pelos moradores, agrupados por condomínio e nome, ordenados por número de moradores; filtros por status (abre em Pendentes) e condomínio; menu por linha para marcar "Vou colocar", "Descartar" ou voltar para pendente.
- Monitoramento: resumo, filtros por status/condomínio, cards operacionais e atualização a cada 20 segundos.
- Detalhes do Terminal: Status, Sistema, Energia, Rede, Aplicação, Display, alertas e gráficos de 1h/6h/24h/7d.
- Estoque: hub para estoque central, saldos dos Condomínios, transferências, movimentações e planograma.
- Estoque central: busca por nome/SKU/barcode, saldo e localização, entrada, saída e ajuste com motivo e quantidade exata de três casas.
- Transferências: lista histórica, criação com seleção múltipla, revisão, confirmação, cancelamento de rascunho, detalhe dos itens e movimentos.
- Planograma: lista/formulário, posições textuais e associação opcional de produtos; não há editor gráfico nesta versão.
- Inventários: histórico, nova contagem central, modo cego, busca/filtros, progresso, divergências, conflito por versão, finalização e cancelamento.
- Importar Produtos: download do modelo oficial, seleção XLSX, validação, preview, erros por linha, confirmação e acompanhamento do job.
- Dashboard (Início): faixa de configuração só com os passos que faltam (some quando tudo está pronto); "Vendas de hoje" com faturamento, vendas e ticket médio; Terminais online com um segmento por equipamento; "Precisa de você" só com o que pede ação (alertas, Terminais offline, pagamentos, estoque) ou "Tudo em ordem"; atividade recente.
- Mercado Pago: estados de conta não vinculada, conta vinculada sem Point e configuração completa; lista e associação de Points.
- Equipe (`/equipe`, menu Configurações, ADMIN e GERENTE): membros em tabela no desktop e linhas no celular, com papel, situação, último acesso relativo e o selo "Você". Só o ADMIN vê "Convidar", os convites pendentes (reenviar e cancelar) e o menu por membro (trocar papel, desativar e reativar, sempre com confirmação). Depois de convidar, a confirmação mostra o link com "Copiar link" e "Compartilhar" (ou o código, se não houver link): é a única vez em que ele aparece.
- Link de entrada (`/app-cliente/link-entrada`, menu Configurações, ADMIN e GERENTE; também pelo ícone "QR de entrada" de cada Condomínio ativo): QR do link fixo que leva os moradores ao condomínio no App Cliente, código em blocos de 4 (`K7M2-QX9P-4HTR`) e link, ambos com "Copiar". "Compartilhar no WhatsApp" abre o compartilhamento do sistema (na web de computador, o WhatsApp Web) com a mensagem pronta; "Imprimir cartaz" gera um PDF A4 com o nome da Empresa, o Condomínio, o QR de 13 cm, "Aponte a câmera do celular", o código e o domínio (na web abre a impressão; no celular, compartilha o PDF). "Gerar novo link" pede confirmação, porque o QR impresso para de funcionar. Com mais de um Condomínio ativo aparece um seletor, que lembra o último escolhido. Sem o endereço do link configurado no servidor, mostra só o código, com um aviso; Condomínio desativado volta ao seletor com aviso. Contrato em `app247/24por7_contexto/app-cliente/link-entrada-telas.md`.
- Shell responsiva: bottom navigation no mobile, rail no tablet e sidebar por domínio no desktop.
- Condomínios e Terminais: cadastro, edição, desativação de Condomínio, filtro, cadastro/edição de Terminal e acesso à telemetria.

As telas usam o `ThemeData` Material 3 central do app e não mantêm paletas paralelas.
