# Instalação do sistema SolFarma — GitHub, Supabase e Vercel

Como colocar o sistema no ar **de zero**, numa conta nova. Serve para dois casos:

1. **Transferência de titularidade** — hoje as três contas estão em nome da
   consultoria (PMC). Passar para a SolFarma significa recriar ou transferir
   cada uma das três.
2. **Reinstalação** — se alguma conta for perdida, cancelada ou apagada.

Não é preciso saber programar. É preciso seguir na ordem, porque a terceira
peça depende das duas primeiras.

---

## 1. Antes de começar

### As três peças

| Peça | O que guarda | Se cair |
|------|--------------|---------|
| **GitHub** | o código-fonte (`.html`, `.js`, `.css`) | o site continua no ar; só não dá para alterar |
| **Supabase** | o banco de dados — pessoas, lançamentos, orçamentos, pagamentos, metas | o site abre mas não mostra nem salva nada |
| **Vercel** | o site no ar, em `solfarma-lab.vercel.app` | ninguém acessa |

O código não tem segredo nenhum dentro. **O banco é o que importa.** Perder o
GitHub custa uma tarde. Perder o Supabase sem backup custa o histórico inteiro.

### O que ter em mãos

- Um **e-mail da farmácia** (não o pessoal de ninguém), com acesso à caixa de
  entrada. As três contas vão usar esse e-mail.
- Um **celular** para o segundo fator (2FA) das três contas.
- Um gerenciador de senhas, ou pelo menos um lugar seguro para as senhas.
  Não no WhatsApp, não em papel no balcão.
- Um computador com navegador. Para a parte opcional de linha de comando:
  [Git](https://git-scm.com/downloads) e [Node.js](https://nodejs.org).

### Estado atual, para comparar depois

| Peça | Onde está hoje |
|------|----------------|
| GitHub | repositório `issao2026/solfarma` |
| Supabase | projeto `tyfspjuiqdcryrqbokkp`, região **sa-east-1** (São Paulo), PostgreSQL 17 |
| Vercel | projeto `solfarma-lab` → https://solfarma-lab.vercel.app |

---

## 2. GitHub — onde o código mora

### 2.1 Criar a conta

1. Abra https://github.com/signup
2. Use o **e-mail da farmácia**. Nome de usuário sugerido: `solfarma`.
3. Confirme o e-mail.
4. Vá em **Settings → Password and authentication → Two-factor
   authentication** e ligue o 2FA pelo aplicativo autenticador.
   Guarde os **códigos de recuperação** que aparecem: são a única saída se o
   celular se perder.

### 2.2 Criar o repositório

1. Clique no `+` do canto superior direito → **New repository**.
2. **Repository name:** `solfarma`
3. Marque **Private**. O código não precisa ser público.
4. Não marque nada em "Initialize this repository with".
5. **Create repository**.

### 2.3 Subir o código

**Pelo navegador** (mais simples, sem instalar nada):

1. Descompacte `solfarma-codigo-fonte.zip`.
2. Na página do repositório vazio, clique em **uploading an existing file**.
3. Arraste **todos** os arquivos e pastas de dentro da pasta descompactada.
4. Em "Commit changes" escreva `codigo inicial` e confirme.

**Pela linha de comando** (melhor para quem vai mexer no código):

```powershell
cd "caminho\para\a\pasta\descompactada"
git init
git add -A
git commit -m "codigo inicial"
git branch -M main
git remote add origin https://github.com/solfarma/solfarma.git
git push -u origin main
```

Na primeira vez o Git pede login. Se pedir senha, não é a senha do site: é um
**token**, criado em *Settings → Developer settings → Personal access tokens →
Fine-grained tokens*, com permissão **Contents: Read and write** nesse
repositório.

---

## 3. Supabase — o banco de dados

A parte que exige mais atenção. O banco não é só uma caixa de dados: carrega as
**regras de segurança** que impedem apagar histórico pela URL. Instalar o banco
sem essas regras é deixar a porta aberta.

### 3.1 Criar a conta e o projeto

1. Abra https://supabase.com → **Start your project** → entre com o e-mail da
   farmácia (ou com o GitHub recém-criado).
2. Ligue o 2FA em **Account → Security**.
3. **New project**:
   - **Name:** `solfarma`
   - **Database Password:** gere uma senha longa e **guarde no gerenciador de
     senhas**. É pedida em backup e restauração, e não é recuperável.
   - **Region:** `South America (São Paulo)` — `sa-east-1`.
     Região errada significa cada clique mais lento, o dia inteiro.
   - **Plano:** o gratuito dá conta do volume da farmácia. O pago só é
     necessário para backup automático com retenção maior.
4. Espere a criação (uns 2 minutos).

### 3.2 Criar as tabelas, as funções e as regras

O desenho completo do banco está na pasta `banco/` deste pacote. Leia
`banco/LEIA.md`: ele traz os dois caminhos, com os comandos exatos.

- **Caminho A (recomendado):** baixar o histórico de migrações do projeto atual
  com o Supabase CLI e aplicar no projeto novo. Reproduz o banco exatamente,
  inclusive as regras de segurança.
- **Caminho B:** restaurar um backup `.sql` do projeto atual.

> **Faça isso enquanto o projeto antigo ainda estiver no ar.** Depois de
> cancelado, não existe de onde copiar.

### 3.3 Pegar o endereço e a chave pública

1. No projeto novo: **Project Settings → API**.
2. Copie:
   - **Project URL** — algo como `https://abcdefgh.supabase.co`
   - **Publishable / anon key** — começa com `sb_publishable_…`

A chave *anon* é **pública de propósito**: vai dentro do código, que qualquer um
pode ler. O que protege os dados não é a chave, é a RLS (seção 3.5). Nunca
coloque no código a chave **service_role** — essa ignora todas as regras.

### 3.4 Trocar o endereço e a chave no código

Estão escritos em **quatro arquivos**. Trocar só um deixa metade do sistema
apontando para o banco velho — erro difícil de perceber, porque algumas telas
funcionam e outras não.

| Arquivo | Linhas |
|---------|--------|
| `app.js` | 4 e 5 |
| `config.html` | 222 e 223 |
| `index.html` | 263 e 264 |
| `painel.html` | 165 e 166 |

Em cada um, as duas linhas ficam assim:

```js
const SUPABASE_URL = 'https://SEU-PROJETO.supabase.co';
const SUPABASE_KEY = 'sb_publishable_SUA-CHAVE';
```

Para conferir que não sobrou nenhum, rode na pasta do projeto:

```powershell
Select-String -Path *.js,*.html -Pattern "supabase.co"
```

Toda linha que aparecer precisa ter o endereço novo.

### 3.5 Conferir as regras de segurança (não pule)

O sistema não tem login por pessoa: tem PIN. Quem protege os dados é a RLS do
banco. O contrato é este:

- **Leitura (SELECT):** liberada nas tabelas de operação. Quantidade de cápsula
  e número de requisição não são segredo.
- **Gravação (INSERT/UPDATE):** só dentro da janela de **60 dias**. A equipe
  corrige o que é recente e não reescreve o ano passado.
- **Exclusão (DELETE):** **não existe policy em nenhuma tabela.** Pela API
  ninguém apaga nada, nem com a chave pública na mão. Apagar só acontece pelas
  funções `admin_*`, que são `SECURITY DEFINER` e exigem o PIN de administração.
- **Tabela `config`** (onde ficam os três PINs): RLS ligada e **nenhuma
  policy**. A chave pública não consegue ler o PIN.
- **Tabelas `pessoas_dados`** (CPF, RG, endereço) e **`sugestoes`**: mesma
  regra, sem policy de leitura. O CPF só sai pela função `admin_ler_dados`, com
  PIN. A sugestão anônima é anônima de verdade porque ninguém lê a tabela
  direto — nem o dono do projeto, pelo navegador.

Depois de instalar, rode no **SQL Editor** do Supabase:

```sql
-- 1) toda tabela tem RLS ligada?
select tablename, rowsecurity from pg_tables
where schemaname = 'public' order by rowsecurity, tablename;

-- 2) existe policy de DELETE? resposta correta: nenhuma linha
select tablename, policyname from pg_policies
where schemaname = 'public' and cmd = 'DELETE';

-- 3) config, pessoas_dados e sugestoes deixam ler? resposta correta: nenhuma linha
select tablename, policyname from pg_policies
where schemaname = 'public' and cmd = 'SELECT'
  and tablename in ('config', 'pessoas_dados', 'sugestoes');
```

Se a consulta 1 mostrar `false` em alguma tabela, ou se a 2 ou a 3 devolverem
qualquer linha, **pare e corrija** antes de entregar o sistema à equipe.

### 3.6 Definir os três PINs

O banco novo começa sem PIN. Insira os três no **SQL Editor**:

```sql
insert into config (chave, valor) values
  ('pin_admin',       'TROQUE-ESTE'),
  ('pin_operacao',    'TROQUE-ESTE-TAMBEM'),
  ('pin_laboratorio', 'TROQUE-ESTE-TAMBEM-2')
on conflict (chave) do update set valor = excluded.valor;
```

Números de 4 a 8 dígitos. Operação e laboratório **podem usar o mesmo número**
(mais fácil para a equipe) ou números diferentes (um desligamento num setor não
obriga a trocar o do outro). O de administração **tem que ser diferente dos
dois** — a função recusa. Depois entre em `/config.html` com o PIN de
administração e troque os três por lá.

O PIN **nunca** é escrito no código, nem neste arquivo, nem no guia da equipe
(o guia é uma página pública). Quem precisa saber recebe por fora.

Para que serve cada um:

- **PIN de operação** — abre recepção e caixa.
- **PIN do laboratório** — abre a tela de lançamento de produção, e só ela. O
  de operação **não** abre o laboratório: se abrisse, trocar este número depois
  de um desligamento no laboratório não adiantaria nada para quem conhece o da
  recepção.
- **PIN de administração** — abre tudo: faturamento, relatórios, metas, fichas
  cadastrais e a própria troca de PIN.

Quando alguém sai da farmácia, troque o PIN dos setores em que ela trabalhava.
Desativar a pessoa em **Configurar** tira o nome das telas, mas **não troca a
fechadura** — ela continua sabendo o número. Se essa pessoa também sabia o de
administração, troque os três.

### 3.7 Ligar o backup

No plano gratuito o Supabase guarda poucos dias. O histórico da farmácia vale
mais do que isso.

- **Project Settings → Database → Backups**: veja a retenção do seu plano.
- Uma vez por mês, baixe um backup manual e guarde **fora** do Supabase (no
  Drive da farmácia, por exemplo). Backup que mora no mesmo lugar que o banco
  não é backup.

---

## 4. Vercel — o site no ar

A Vercel lê o repositório do GitHub e publica. Toda vez que o código mudar no
GitHub, ela republica sozinha. Não existe "subir arquivo por FTP".

### 4.1 Criar a conta

1. Abra https://vercel.com/signup
2. Escolha **Continue with GitHub** e autorize com a conta nova do GitHub.
   Ligar as duas contas é o que permite a publicação automática.
3. Ligue o 2FA em **Account Settings → Authentication**.

### 4.2 Como o deploy acontece hoje

> **Hoje o deploy do SolFarma é manual, pelo CLI.** Não é desleixo, é uma
> limitação de conta: o repositório `solfarma` pertence à conta de GitHub
> `issao2026`, e a conta Vercel liga o GitHub pela conta
> `arquitradearquitetura-tech`. A Vercel lista repositórios **por dono**, não
> por quem tem acesso — então o `solfarma` não aparece no seletor, e dar
> acesso de colaborador não resolve (testado).
>
> As saídas seriam transferir o repositório de conta, ou trocar o GitHub
> ligado à conta Vercel — e essa segunda tiraria outros projetos do deploy
> automático. Nenhuma das duas compensa, porque a conta definitiva vai ser da
> SolFarma e este arquivo existe justamente para essa migração.
>
> Até lá, publicar é:
>
> ```powershell
> npx vercel --prod
> ```
>
> rodado na pasta do projeto, com o CLI autenticado. Quem for publicar precisa
> fazer `npx vercel login` uma vez na máquina.
>
> **Quando as contas forem criadas em nome da SolFarma**, nada disso se
> aplica: o repositório e o projeto Vercel nascem na mesma conta, e a seção
> abaixo conecta os dois de uma vez. É o jeito certo, e o que esta instalação
> deve produzir.

### 4.3 Importar o projeto

1. No painel: **Add New… → Project**.
2. Na lista de repositórios, escolha `solfarma` → **Import**.
   Se não aparecer, clique em **Adjust GitHub App Permissions** e dê acesso a
   esse repositório.
3. Configuração:
   - **Framework Preset:** `Other`
   - **Build Command:** deixe **vazio**
   - **Output Directory:** deixe **vazio** (a raiz já é o site)
   - **Environment Variables:** nenhuma. O endereço e a chave do Supabase ficam
     dentro do código, não em variável de ambiente.
4. **Deploy**. Em menos de um minuto sai um endereço `solfarma-xxxx.vercel.app`.

O arquivo `vercel.json` já vai no pacote e cuida dos cabeçalhos de segurança e
do cache. Não precisa configurar nada disso na interface.

### 4.4 Deixar o endereço bonito

- **Endereço gratuito:** *Project Settings → Domains* → renomeie para
  `solfarma-lab.vercel.app` (ou outro nome livre).
- **Domínio próprio** (`app.solfarma.com.br`): em *Domains*, adicione o nome e
  aponte, no provedor do domínio, o registro que a Vercel mostrar (um `CNAME`
  para `cname.vercel-dns.com`). O certificado HTTPS é automático.

Se trocar o endereço, **atualize o QR Code e o link** que a equipe usa: estão no
guia e nas imagens da pasta `Guia/`.

### 4.5 Instalar no celular da equipe

O sistema é um PWA: abre como aplicativo, sem loja.

1. Abra o endereço no **Chrome** (Android) ou **Safari** (iPhone).
2. Android: menu `⋮` → **Instalar aplicativo**.
   iPhone: botão de compartilhar → **Adicionar à Tela de Início**.
3. O ícone abre direto na tela **Início**, de onde se escolhe a área.

Quem instalou numa versão antiga pode cair direto no laboratório. O botão
**Áreas**, no topo de toda tela, leva de volta ao início.

---

### 4.6 O que não vai para o site

Tudo que a Vercel publica responde a quem souber o endereço. O arquivo
`.vercelignore` tira do deploy a documentação (`INSTALACAO.md`, `README.md`,
`banco/`), os verificadores e os importadores. Eles continuam no repositório;
só não viram página.

Depois de publicar, confira que sumiram:

```powershell
curl.exe -s -o NUL -w "%{http_code}`n" https://solfarma-lab.vercel.app/INSTALACAO.md
```

A resposta certa é `404`.

## 5. Conferir que ficou tudo certo

Roteiro com o celular na mão, nesta ordem:

| # | O que fazer | O que tem de acontecer |
|---|-------------|------------------------|
| 1 | Abrir o endereço | tela **Início**, com todas as áreas |
| 2 | Entrar em **Laboratório** | lista de pessoas aparece, sem pedir PIN |
| 3 | Lançar uma atividade de teste | salva e entra no total do dia |
| 4 | Entrar em **Recepção** com o PIN de operação | lista de atendentes aparece |
| 5 | Entrar em **Administração** com o PIN de operação | **tem de recusar** |
| 6 | Entrar em **Administração** com o PIN de administração | indicadores aparecem |
| 7 | Em **Configurar**, cadastrar uma pessoa de teste na área Recepção | a mensagem diz "já aparece em Recepção e caixa" |
| 8 | Voltar à Recepção | a pessoa de teste está na lista de atendentes |
| 9 | Gerar um relatório em **Relatórios** | o PDF baixa |
| 10 | Apagar o lançamento e a pessoa de teste em **Configurar** | somem da lista |

O passo 5 é o mais importante: se o PIN de operação abrir a **administração**, o
de administração vazou para a equipe ou a tela está pedindo o nível errado. Que
ele abra o laboratório pode ser normal — depende de os dois compartilharem o
mesmo número, o que é permitido.

Para uma vistoria automática das 15 telas, com o Chrome instalado:

```powershell
npm install puppeteer-core
$env:SOLFARMA_PIN = "o-pin-de-administracao"; node verificar-telas.js
```

O PIN entra por variável de ambiente de propósito: assim não fica escrito em
nenhum arquivo do repositório.

---

## 6. Quando algo não funciona

**O site abre mas não mostra pessoa nenhuma.**
Endereço ou chave do Supabase errados em algum dos quatro arquivos, ou a RLS
está sem a policy de leitura. Abra o console do navegador (F12) e veja o erro.

**"Erro ao salvar" no lançamento.**
Data fora da janela de 60 dias, ou a policy de INSERT não foi criada.

**A pessoa nova não aparece na tela da área dela.**
A área decide a tela. Em **Configurar**, a linha de cada pessoa diz em qual tela
ela aparece; se disser "nenhuma tela", escolha a área e salve. A ligação é feita
pela função `admin_salvar_pessoa` junto com `unidade_da_area` — se o banco foi
instalado sem essas duas, nenhum cadastro novo entra nas telas.

**A Vercel recusa a publicação com `TEAM_ACCESS_REQUIRED`.**
A conta que está publicando não é dona do projeto. Confira com qual conta do
GitHub a Vercel está autorizada.

**O ícone no celular abre a tela errada.**
Instalação antiga. Use o botão **Áreas**, ou desinstale e instale de novo.

**Esqueceram o PIN de administração.**
Não há recuperação pelo app, de propósito. Entre no Supabase, SQL Editor, e rode
o `insert … on conflict` da seção 3.6 com um valor novo.

---

## 7. Depois de instalado: o que é da farmácia

Quando a transferência terminar, a SolFarma precisa ter, no gerenciador de
senhas da empresa:

- [ ] e-mail da farmácia, com senha e 2FA
- [ ] GitHub: usuário, senha, 2FA e códigos de recuperação
- [ ] Supabase: usuário, senha, 2FA e **a senha do banco de dados**
- [ ] Vercel: usuário, senha e 2FA
- [ ] os três PINs, com registro de quem os conhece
- [ ] o último backup do banco, guardado fora do Supabase

Enquanto qualquer item dessa lista estiver só com a consultoria, o sistema ainda
não é da farmácia.
