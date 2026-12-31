# Moradia Imóveis

Site e painel de gestão para imobiliária, com banco de dados no Supabase.

## Estrutura

- `public/index.html`: site público. Lê os imóveis ativos e as fotos do Supabase e grava os leads do formulário.
- `public/portal/index.html`: página do locatário e do proprietário por link (manutenção).
- `public/painel/index.html`: painel da equipe, com login. Imóveis com fotos, leads, corretores, dados da imobiliária e despachante.
- `public/config.js`: URL e chave pública (anon) do Supabase. A proteção dos dados está nas regras RLS do banco.
- `vercel.json`: hospedagem estática na Vercel.

## Banco (Supabase, projeto "imobiliaria")

Tabelas: perfil_imobiliaria, corretores, imoveis, imovel_fotos, leads, processos, processo_documentos, equipe.
Bucket de fotos: `imoveis-fotos` (leitura pública, envio só pela equipe).
Visitante: lê imóveis ativos e cria lead. Equipe: acesso total. Quem não está em `equipe` não vê nem altera nada.

## Botões de acesso no site

No topo do site há dois botões:
- **Área do cliente** (`/portal/`): locatário e proprietário colam o link que a administradora enviou e entram na manutenção do imóvel. O aparelho guarda o acesso; **Sair deste aparelho** apaga. Quem ainda não tem link pode pedir pelo WhatsApp da imobiliária.
- **Administrador** (`/painel/`): login da equipe, com e-mail e senha.

## Recuperação de senha e acesso por CPF (painel da equipe)

- **Esqueci minha senha**: na tela de login, digite o e-mail ou o CPF e clique no link. A pessoa recebe um e-mail com um link que abre a tela de nova senha. A resposta é sempre a mesma, exista ou não o cadastro, para ninguém descobrir quem usa o sistema.
- **Entrar com CPF**: o campo de login aceita e-mail ou CPF (com ou sem pontos). O CPF é convertido em e-mail no servidor (função `acesso-cpf` do Supabase); o e-mail nunca volta para o navegador. Há limite de 8 tentativas erradas em 15 minutos por CPF e por endereço de internet.
- **Cadastrar o CPF**: o administrador pode informar o CPF no convite ou ao editar o usuário, e cada pessoa pode cadastrar o próprio em **Minha conta** (que também troca a senha). O CPF é validado (dígitos verificadores) e não pode se repetir.
- **Criar a conta** continua sendo pelo e-mail do convite.

Configuração obrigatória no Supabase (Authentication > URL Configuration): coloque o endereço do painel em *Redirect URLs*, por exemplo `https://imobiliaria-imob.vercel.app/painel/` e `http://localhost:8000/painel/`. Sem isso o link do e-mail não abre a tela de nova senha.

Atenção ao envio de e-mails: o Supabase gratuito tem um serviço de e-mail com limite bem baixo por hora e pode mandar para a caixa de spam. Para uso real, configure um serviço próprio em Authentication > SMTP Settings (Resend, SendGrid, Amazon SES ou similar).

## Carrossel de imóveis em destaque

No topo do site, as fotos dos imóveis marcados como **Destaque** passam em carrossel (até 6), com setas, pontos, troca automática a cada 5 segundos, botão de pausar e deslizar com o dedo no celular. Clicar numa foto abre o imóvel. Para escolher quais aparecem, edite o imóvel no painel e use **Destaque no carrossel do site = Sim**. Se nenhum estiver marcado, o site mostra os 5 mais recentes. Quem usa "reduzir movimento" no sistema não recebe a troca automática.

## Fotos com IA (Nano Banana)

No cadastro do imóvel, o botão **Criar ou melhorar fotos com IA (Nano Banana)** abre instruções prontas, montadas com os dados do imóvel (tipo, bairro, quartos, área): fachada, sala, cozinha, quarto, banheiro e área externa para criar imagens ilustrativas, e cinco instruções para melhorar uma foto real (luz e cor, céu azul, tirar bagunça, decoração virtual e fim de tarde). Cada uma tem o botão Copiar. O Nano Banana é o gerador e editor de imagens do Gemini: abra o Gemini, comece uma conversa nova, anexe a foto (se for editar) e cole a instrução.

Cuidados: imagem criada por IA não é foto do imóvel e deve ser identificada como ilustrativa; ao editar foto real, não altere estrutura, tamanho, acabamentos nem vista; decoração virtual deve ser avisada; guarde as fotos originais.

## Usuários e perfis de acesso

| Perfil | Acesso |
|---|---|
| Administrador | Tudo, incluindo usuários, corretores e dados da imobiliária |
| Corretor | Imóveis, fotos e leads |
| Despachante | Processos e documentos |
| Atendente | Leads |
| Financeiro | Locações (contratos, cobranças, repasses e recibos), Manutenção e Pessoas |

Como funciona: o administrador convida a pessoa pelo e-mail (menu Usuários). Quando ela cria a conta em `/painel` com esse e-mail, o acesso é liberado com o perfil escolhido. Quem cria conta sem convite não acessa nada. O sistema nunca fica sem administrador ativo.

Mantenha a confirmação de e-mail ligada no Supabase (Authentication > Providers > Email), para ninguém usar o e-mail de outra pessoa.

## Locação: contrato, cobrança, split e recibo

Fluxo no painel (abas **Pessoas** e **Locações**):

1. Cadastre o proprietário e o locatário em **Pessoas** (CPF/CNPJ e, para o repasse, chave PIX ou conta).
2. Em **Locações > Novo contrato**, escolha imóvel, partes, aluguel, dia de vencimento, vigência, taxa de administração, multa, juros, índice de reajuste e garantia. As cobranças mensais são geradas automaticamente.
3. Em **Abrir**, use **Receber** na parcela: informe encargos, desconto, multa e juros (a multa e os juros de parcelas atrasadas vêm sugeridos), data e forma de pagamento.
4. Ao receber, o banco numera o recibo (sequencial, sem repetir) e calcula o **split** sozinho:
   - base = valor recebido menos encargos (condomínio, IPTU etc.);
   - taxa de administração = base x percentual do contrato;
   - repasse ao proprietário = base menos a taxa.
5. **Recibo**, **Demonstrativo** (repasse) e **Imprimir contrato** abrem a impressão do navegador (Salvar como PDF).
6. **Repassar** registra a data em que o valor foi enviado ao proprietário.

Regras de segurança: cobrança paga não pode ser reaberta, cancelada nem ter valores alterados; contrato, pessoa e cobrança com histórico não podem ser apagados (encerre o contrato). Só administrador e financeiro acessam esses dados.

Observações: o contrato impresso é um modelo-base (Lei 8.245/1991) e deve ser revisado por advogado. O split é calculado e registrado pelo sistema; o repasse em si (PIX ou transferência) é feito por você e registrado no painel. Para dividir o pagamento automaticamente no momento da cobrança (Pix ou boleto com split), é preciso integrar um gateway de pagamento.

## Manutenção: ordens de serviço, orçamento e autorização do proprietário

Fluxo (aba **Manutenção**; locatário e proprietário usam links, sem login):

1. **Pedido**: o locatário abre um pedido no link dele, ou a equipe cria em *Nova ordem de serviço*. O formulário traz **modelos conforme a Lei 8.245/1991** (infiltração, fiação, dano causado pelo locatário, pequeno reparo, benfeitoria útil ou voluptuária, modificação do imóvel etc.), que já sugerem natureza, prioridade, quem paga e a base legal.
2. **Orçamento**: a equipe monta o orçamento por itens (material e mão de obra), com fornecedor e prazo, e envia ao proprietário.
3. **Autorização**: o proprietário abre o link dele, vê itens, valor, quem paga e prazo, e **autoriza ou recusa** (a recusa exige motivo). Data e hora ficam no histórico. A equipe também pode registrar a decisão tomada por telefone ou WhatsApp, com motivo obrigatório.
4. **Execução e conclusão**: só começa depois de autorizada (exceto pequenos reparos do locatário e urgências com justificativa). Ao concluir, o valor final não pode passar de 10% do autorizado; acima disso é preciso enviar um orçamento complementar.
5. **Desconto no repasse**: a parte do proprietário vira desconto no **próximo repasse** de aluguel. Se o repasse não cobrir, o saldo segue para os repasses seguintes. A parte do locatário entra como encargo na próxima cobrança aberta. O demonstrativo de repasse lista cada reparo descontado.
6. **Prazos**: ordens vencidas aparecem em destaque. Em reparo urgente a cargo do proprietário, o sistema avisa quando passa de **10 dias** (abatimento proporcional do aluguel, com estimativa) e de **30 dias** (locatário pode resilir), conforme o art. 26, parágrafo único.

Links: cada contrato tem um link do locatário e outro do proprietário (aba Manutenção > Detalhes), com botões de copiar e enviar por WhatsApp. **Gerar novo link** invalida o anterior. As páginas ficam em `/portal/?t=...`, sem indexação e sem enviar o endereço a outros sites.

Observações: os modelos e alertas legais são referência geral e o contrato pode ajustar de outra forma; revise com advogado. O sistema registra e desconta os valores, mas o pagamento ao prestador é feito por você.

## Primeiro acesso

1. O primeiro administrador é cadastrado por convite direto no banco (e-mail dele).
2. Ele abre `/painel`, clica em "Criar conta" com esse e-mail e confirma o e-mail.
3. Entra, preenche "Imobiliária" e "Corretores", e convida o restante da equipe em "Usuários".

## Rodar localmente para testes

O site, o painel e o portal são arquivos estáticos que falam direto com o Supabase na nuvem. Por isso, rodando no seu computador você já testa com o banco real.

1. Descompacte o zip. No Mac ou Linux, rode `./iniciar-local.sh`. No Windows, dê dois cliques em `iniciar-local.bat`. (Precisa de Python 3 ou Node.js.)
2. Abra `http://localhost:8000/` (site), `http://localhost:8000/painel/` (equipe) e `http://localhost:8000/portal/` (cliente).
3. **Primeiro acesso ao painel**: peça para cadastrarem o seu e-mail como administrador (convite), depois clique em "Criar conta" no painel e confirme o e-mail.
4. **Link de confirmação do e-mail**: no Supabase, em Authentication > URL Configuration, coloque `http://localhost:8000` em *Site URL* e em *Redirect URLs*. Sem isso o link abre um endereço que não existe. Depois de publicar, troque pelo endereço definitivo.
5. Para testar o portal do cliente, abra Manutenção > Detalhes de uma ordem de serviço, copie o link do locatário ou do proprietário e abra no navegador (o endereço fica com `localhost`).

Os dados são os do banco real do projeto; o que você cadastrar nos testes fica salvo lá.

### Se algo não abrir ou não carregar

1. Abra `http://localhost:8000/diagnostico.html`. A página testa, passo a passo: se foi aberta por um servidor, se o `config.js` carregou, se a biblioteca do Supabase carregou, se o banco responde e quantos imóveis aparecem. Para testar um link do portal, acrescente `?t=CÓDIGO` no fim do endereço.
2. Não abra os arquivos clicando duas vezes: use sempre o servidor local (`iniciar-local.sh` ou `iniciar-local.bat`) e o endereço `http://localhost:8000`. Os links do portal começam com `localhost`, então só funcionam enquanto o servidor local estiver rodando.
3. Se o diagnóstico disser que o banco não responde, o projeto do Supabase pode estar pausado por inatividade (acontece no plano gratuito). No painel do Supabase, clique em **Restore project** e aguarde alguns minutos.
4. Sem internet ou com bloqueio do endereço `cdn.jsdelivr.net`, a biblioteca do Supabase não carrega e nada conecta ao banco.

## Manter o banco ativo (plano gratuito do Supabase)

O Supabase gratuito **pausa o projeto sozinho** depois de alguns dias sem uso, e o site e o painel ficam sem conexão. Para reativar: no painel do Supabase, **Restore project**.

O arquivo `.github/workflows/manter-banco-ativo.yml` faz uma consulta ao banco a cada 2 dias. Para ele funcionar, no GitHub abra **Settings > Secrets and variables > Actions > Variables** e crie a variável `SUPABASE_ANON_KEY` com a chave pública (anon) que está em `public/config.js`. É uma ajuda, não uma garantia. Para uso real, o certo é o plano pago do Supabase.

## Dados de exemplo

O banco do projeto foi carregado com dados de exemplo para teste (6 imóveis, 2 corretores, 1 contrato com 12 cobranças, 2 ordens de serviço, 2 leads e 1 processo). Todos têm "(exemplo)" no nome ou na descrição.

Para apagar tudo antes de usar de verdade, cole o arquivo `limpar-dados-exemplo.sql` no SQL Editor do Supabase e clique em Run. Edite também os dados da imobiliária em Imobiliária no painel (nome, WhatsApp, CRECI), porque o WhatsApp de exemplo não existe.

## Publicar na Vercel

1. Envie a pasta para o GitHub.
2. Vercel: Add New > Project > importe o repositório. Framework: Other. Sem build.
3. No Supabase: Authentication > URL Configuration, coloque a URL da Vercel em "Site URL" e em "Redirect URLs" (para o link de confirmação de e-mail funcionar).
4. Domínio próprio: Vercel > Settings > Domains.

---

## Novidades desta versão

### Logomarca
A logo cadastrada em **Minha imobiliária** aparece no topo do site, no ícone da aba do navegador e no cabeçalho de contratos, recibos, repasses e orçamentos impressos. No site, a logo ganha automaticamente um fundo claro ou escuro conforme a cor dela, para nunca sumir.

### Notícias do mercado imobiliário
A seção "Notícias do mercado imobiliário" do site mostra manchetes recentes (título, fonte, data e link para a matéria na fonte). Elas vêm da Edge Function `noticias`, que se atualiza sozinha a cada 30 minutos. Se a busca falhar, a seção simplesmente não aparece.

### Fluxo de autorização com comprovação
Todo pedido ou reclamação (do locatário pelo portal, ou aberto pela equipe) recebe um **protocolo** (ex.: `OS2026-00007`).

1. **Aberta** (Solicitada): o locatário recebe o protocolo na hora.
2. **Análise do administrador**: botões **Aceitar** ou **Negar**. Negar exige motivo (mínimo de 10 caracteres), que aparece para o solicitante. Negada é situação final: o cliente abre um novo registro se quiser.
3. **Orçamento** enviado ao proprietário.
4. **Decisão do proprietário** pelo link dele: autoriza ou recusa, marcando a confirmação de que leu o orçamento. Se a administração anotar a decisão em nome dele (telefone/WhatsApp), é obrigatório descrever como ele informou, e o comprovante deixa isso explícito.
5. **Execução e conclusão**.

Cada passo vai para o **registro de comprovação** (tabela `os_auditoria`): data e hora, quem fez, origem (portal/painel), IP, aparelho, valores, cópia dos itens do orçamento no momento da decisão e o termo de aceite. Esse registro **não pode ser editado nem apagado** pelo sistema, e cada linha carrega a assinatura (SHA-256) da anterior. Na tela de detalhes da ordem:
- **Verificar integridade** confere a cadeia e avisa se algo foi alterado;
- **Comprovante** imprime (ou salva em PDF) o documento completo com a trilha.

Observação honesta: o registro é à prova de adulteração pelo aplicativo e detecta alterações feitas direto no banco, mas quem tem acesso de dono ao banco de dados (você, como titular do Supabase) tecnicamente consegue alterar dados. Guarde o "assinatura final" impresso no comprovante quando precisar de prova externa.

Solicitações não podem mais ser apagadas: use **Negar** ou **Cancelar**.

### Assistente virtual (somente logado)
Dentro do **portal do cliente** (depois de entrar com o link), aparece o botão **Assistente virtual**. Ele tira dúvidas sobre contrato, cobranças (2ª via), repasses (proprietário) e pedidos de manutenção. Só **consulta** (não autoriza, não abre pedido, não altera nada) e só enxerga os dados do contrato de quem está logado.

Para ativar:
1. No Supabase: **Edge Functions > Secrets**, crie `ANTHROPIC_API_KEY` com a sua chave da API da Anthropic (console.anthropic.com). Nunca coloque a chave no site nem no GitHub.
2. Opcional: `ASSISTENTE_MODELO` para trocar o modelo (padrão `claude-haiku-5-5`).
3. Enquanto a chave não existir, o botão não aparece para os clientes.

Custos e limites: o uso da API é cobrado por mensagem; há limite de 30 mensagens por hora e 120 por dia por contrato (tabela `assistente_uso`). O texto da conversa não é guardado no seu banco (só a contagem de uso); ele é enviado ao provedor de IA para gerar a resposta.

**Boleto**: o sistema ainda não emite boleto. Hoje a 2ª via mostra valor, vencimento, situação, recibo e a chave Pix (se houver uma integração ativa cadastrada). As colunas `boleto_url` e `linha_digitavel` já existem em `cobrancas`: quando a integração bancária (Asaas) passar a preenchê-las, o assistente entrega o boleto automaticamente.

---

## Anúncio pelo proprietário (com termos e LGPD)

No site, o botão **Anunciar meu imóvel** abre um formulário em que o proprietário informa os dados, envia de 1 a 8 fotos e **só consegue enviar marcando duas confirmações**: os termos comerciais e o aviso de privacidade (LGPD). Não há conta nem senha: o proprietário recebe um **protocolo** (ex.: `ANU2026-00007`) e a equipe chama no WhatsApp.

**O que o sistema guarda como prova do aceite:** versão dos termos, data e hora, IP e aparelho. Isso não pode ser alterado depois. Na tela **Anúncios** do painel, o botão **Comprovante do aceite** imprime tudo, com o texto integral que a pessoa aceitou.

**Fluxo da equipe (painel > Anúncios, para administrador e corretor):**
1. **Analisar** mostra dados, fotos e a prova do aceite.
2. **Aprovar e criar imóvel**: o imóvel nasce **pausado**, com as fotos já tratadas, para você revisar e ativar em Imóveis. As fotos temporárias são apagadas.
3. **Recusar** exige motivo e apaga as fotos na hora. Os dados cadastrais devem ser excluídos em até 90 dias: o painel avisa e há o botão **Apagar agora** (só administrador).
4. O administrador também pode **apagar o registro** a pedido do titular (direito de exclusão).

**Valores combinados nos termos (versão 2026-12):** na locação, o primeiro aluguel é honorário e, nos demais meses, 10% de administração; na venda, 5% sobre o valor vendido. Para mudar percentuais ou textos: painel > Anúncios > **Termos do anúncio** (só administrador) publica uma **nova versão**. Os textos de uma versão nunca mudam, e cada anúncio fica ligado à versão que foi aceita. **Revise os textos com um advogado antes de divulgar**: os itens 4 a 7 dos termos e o aviso de privacidade são um modelo.

**Contratos de locação:** o campo **Primeiro aluguel como honorário** (ligado por padrão nos contratos novos) faz o repasse do primeiro mês ficar inteiro com a imobiliária; os meses seguintes usam a taxa do contrato. Contratos que já existiam ficam como estavam.

**Proteções contra abuso:** limite de 5 envios por hora por endereço, no máximo 300 anúncios em análise, campo-isca contra robôs, fotos só aceitas para o próprio anúncio nos 30 minutos seguintes ao envio, tamanho e tipo de arquivo limitados e fotos privadas até a aprovação. Não é uma barreira contra spam organizado: o que a equipe não aprova não vai ao ar.

## Migrações (banco de dados)

A pasta `supabase/migrations` guarda, em ordem, todos os comandos que montam o banco. Para criar o sistema de um cliente novo, aplique os arquivos em ordem de nome em um projeto Supabase vazio (SQL Editor ou `supabase db push`). Eles foram testados recriando o banco do zero.
