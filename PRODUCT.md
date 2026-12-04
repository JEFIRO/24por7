# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

O app Android é o principal. O mesmo código Flutter (Material 3) também roda como painel web, com o mesmo visual; a interface não muda de linguagem por sistema. A web preserva URLs por rotas nomeadas e a shell se adapta à largura (barra inferior < 600 px, rail entre 600 e 1023 px, sidebar ≥ 1024 px).

## Users

**Gestor da Empresa** (papéis `ADMIN` e `GERENTE`): dono ou responsável pela empresa que opera mercados autônomos dentro de condomínios. A mesma pessoa usa o painel em dois cenários:

- **No computador, planejando:** catálogo de produtos, importação de planilha, entrada por NF-e, promoções, Mercado Pago, configuração da empresa.
- **No celular, dentro do condomínio:** repor e transferir estoque, contar inventário, ler código de barras e QR Code, parear o Terminal, conferir se os Terminais estão online e resolver alertas.

Não há (por ora) um perfil separado de repositor/operador de campo.

## Product Purpose

O Painel 24/7 é o lado administrativo do App 24/7, uma plataforma de autoatendimento para mercados autônomos em condomínios. O morador compra sozinho num Terminal de autoatendimento instalado no condomínio; o painel é onde a empresa monta e mantém essa operação: produtos e preços, estoque central e de cada condomínio, Terminais, pagamentos e acompanhamento das vendas.

Sucesso é o gestor manter vários mercados abastecidos, com preço certo e Terminais funcionando, sem precisar estar em cada condomínio, e agir rápido quando algo pede atenção (Terminal offline, estoque baixo, pagamento com problema).

## Positioning

Um sistema feito para o formato específico de mercado autônomo em condomínio, de ponta a ponta: o Terminal de autoatendimento próprio (com Mercado Pago Point e pareamento por QR Code), a telemetria de cada equipamento, o estoque central que abastece vários condomínios por transferência, e a entrada de mercadoria direto pela NF-e do fornecedor. Não é um ERP genérico de varejo adaptado.

## Operating Context

- Ecossistema de repositórios em `~/Documentos/projetos`: `app247` (backend Spring Boot), `24por7` (este painel, Flutter), `appcaixaauto` (app do Terminal, Flutter), `app247-comercial` (site comercial, Next.js), `TerminalPython`.
- Fluxos do gestor: onboarding (gestor, empresa, primeiro condomínio e primeiro Terminal), cadastro de produto com vários códigos de barras e dados fiscais, importação XLSX, entrada por NF-e (chave de 44 dígitos ou XML, com lotes, validades e fator de embalagem), estoque central com entrada/saída/ajuste, transferências para condomínios, inventário (inclusive cego), planograma textual, promoções por empresa ou condomínio, sugestões de produto pedidas pelos moradores, vendas e reembolso, comprovante por WhatsApp, monitoramento e telemetria dos Terminais.
- Ferramentas de campo: câmera do celular para código de barras, QR Code de pareamento do Terminal e código de barras do DANFE.
- Empresa de demonstração em produção: **Mundo Senai** (endereço do SENAI Feira de Santana).
- Documentação técnica e de telas em `docs/` (ver `docs/telas.md`).

## Capabilities and Constraints

- Vocabulário do produto: **Empresa**, **Condomínio**, **Terminal** (com inicial maiúscula), estoque central, transferência, inventário, planograma, Point.
- Quantidades usam três casas decimais e o ajuste de estoque aceita negativo; dinheiro usa `DecimalValue` (texto exato), nunca `double`.
- Formulários seguem os limites dos DTOs do backend (`@Size`, `@NotBlank`); validadores e máscaras compartilhados ficam em `lib/core/formatters`.
- JWT administrativo só em memória; na web, sessão persistente segura depende de um contrato futuro com cookie `HttpOnly`.
- Android: `minSdk 21`; recursos como preenchimento automático de senha só existem a partir do Android 8.
- Idioma da interface: português do Brasil.
- Sem perfil separado de operador de campo; sem editor gráfico de planograma nesta versão.

## Brand Commitments

- Nome do produto: **Painel 24/7** (o produto do ecossistema é **App 24/7**). A identidade é fixa e não muda por Empresa: o white-label troca apenas o nome e o logo da Empresa exibidos na barra superior.
- Logo do produto em `assets/icon/` (`icon.png`, `icon_foreground.png`, `icon_maskable.png`); as cores da marca são extraídas desse logo e registradas em `lib/core/theme/app_brand.dart`.
- Voz: português direto e próximo, em segunda pessoa ("Você entra no painel com o CPF e esta senha"), mensagens de erro que dizem o que fazer.

## Evidence on Hand

- O projeto foi apresentado como TCC na Mostra Científica e Tecnológica do SENAI Feira de Santana (05 e 06/11/2026) e ficou em **1º lugar (campeão geral)**. Equipe: Jefferson, Gabriel, Anthony e Emily; orientação de Yanes Costa Nascimento.
- A intenção é operar com empresas reais além da demo, mas **não há clientes, depoimentos, números de uso ou preços confirmados** neste registro; não inventar nenhum deles.

## Product Principles

1. **Funciona em pé, no condomínio.** Toda tarefa de campo (repor, contar, parear, conferir) precisa ser rápida e segura no celular, com uma mão e câmera, antes de ser bonita no desktop.
2. **O que pede ação aparece primeiro.** Terminal offline, estoque baixo e pagamento com problema têm prioridade sobre números de vaidade; quando está tudo em ordem, o painel diz isso e sai do caminho.
3. **Dado de estoque e dinheiro é exato.** Quantidades, preços e saldos nunca são arredondados nem adivinhados; a interface mostra a prévia do resultado antes de confirmar.
4. **Erro se resolve no lugar.** Validação e máscara impedem o envio errado; quando o servidor recusa, a mensagem explica o que corrigir sem perder o que foi digitado.
5. **Uma identidade, muitas Empresas.** O produto mantém a marca Painel 24/7; cada Empresa aparece pelo nome e logo, não por uma paleta própria.
