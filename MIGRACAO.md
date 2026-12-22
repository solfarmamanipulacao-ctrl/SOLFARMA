# Roteiro da migração — SolFarma

Passar o sistema das contas da consultoria para as contas da farmácia.
Escrito para a reunião de **22/12/2026, 10h**.

A ordem importa. Cada etapa só começa quando a anterior foi conferida.

---

## 0. O que existe hoje, e onde

| Peça | Hoje (consultoria) | Depois (farmácia) |
|---|---|---|
| Site | `solfarma-lab.vercel.app`, conta `issaoyokoi2026-3419` | domínio novo, conta da Leandra |
| Código | GitHub `issao2026/solfarma` | GitHub `Solfarma...` |
| Banco | Supabase `tyfspjuiqdcryrqbokkp`, org `issaoyokoi2026` | projeto novo, org `Solfarma` |

O banco atual tem **16 tabelas, 6 views, 21 funções, 26 políticas de
segurança** e **30 migrations** registradas. Nada disso viaja junto com o zip do
código — o zip é só a parte visível.

---

## 1. Antes de qualquer coisa: congelar e copiar

**A equipe para de lançar.** Esta é a única etapa que não dá para refazer: tudo
que for lançado depois do backup e antes da virada **se perde**. A Leandra
precisa ter avisado a equipe.

Dois arquivos, os dois necessários:

1. **Backup de dados** — o zip com CSV e JSON de todas as tabelas legíveis.
   Gerado por `python -I exportar-dados.py`.
2. **Backup completo** — no painel do Supabase, em **Database → Backups**.
   É o único que traz a estrutura (funções, views, políticas) e as três tabelas
   protegidas: `config` (os PINs), `pessoas_dados` (CPF, RG) e `sugestoes`.

> O backup completo contém PIN em texto puro e CPF da equipe. **Não** coloque
> esse arquivo em pasta compartilhada por link. Guarde local, ou numa pasta com
> acesso só por pessoa nomeada.

Confira a contagem de linhas do backup contra o banco antes de seguir.

---

## 2. Banco novo, estrutura antes dos dados

No projeto Supabase da farmácia, ainda vazio:

```
supabase link --project-ref <ref-do-projeto-novo>
supabase db push
```

Se as migrations não estiverem na máquina, puxe do projeto antigo primeiro
(`supabase migration fetch`), como descreve `banco/LEIA.md`. Em último caso,
restaure o backup completo direto no projeto novo — traz estrutura e dados de
uma vez.

**Confira antes de importar dado nenhum**, no SQL Editor do projeto novo:

```sql
-- RLS ligada em toda tabela?
select tablename, rowsecurity from pg_tables
where schemaname = 'public' order by rowsecurity, tablename;

-- policy de DELETE? resposta correta: nenhuma linha
select tablename, policyname from pg_policies
where schemaname = 'public' and cmd = 'DELETE';

-- config, pessoas_dados e sugestoes deixam ler? resposta correta: nenhuma linha
select tablename, policyname from pg_policies
where schemaname = 'public' and cmd = 'SELECT'
  and tablename in ('config', 'pessoas_dados', 'sugestoes');
```

Se alguma dessas três respostas vier diferente, **pare**. Importar dado num
banco com as regras frouxas expõe CPF e PIN.

---

## 3. Dados, na ordem das chaves estrangeiras

Primeiro as tabelas que ninguém referencia, depois as que apontam para elas:

1. `unidades`, `atividades`, `formas_pagamento`, `pessoas`
2. `pessoas_unidades`, `metas`
3. `lancamentos`, `requisicoes`, `caixa_dia`, `caixa_pagamentos`, `caixa_saidas`
4. `mudancas`, `ponto`

Fora de ordem, o banco recusa por chave estrangeira.

**Os três PINs** vivem em `config`. Se a importação vier do backup de dados (que
não alcança `config`), o banco novo nasce **sem PIN nenhum** — e aí o
laboratório só abre com o de administração, que também não existe. Grave os três
antes de liberar o sistema, como descreve `INSTALACAO.md` §3.6.

---

## 4. Apontar o código para o banco novo

O endereço e a chave do banco estão **em quatro arquivos**, não em um:

- `app.js`
- `index.html`
- `config.html`
- `painel.html`

Troque `SUPABASE_URL` e `SUPABASE_KEY` nos quatro. Esquecer um faz metade do
sistema continuar gravando no banco antigo — e isso não aparece como erro na
tela, só como dado que some.

Confira que nenhum sobrou:

```
grep -rn "tyfspjuiqdcryrqbokkp" *.html *.js
```

**Suba a versão do cache do service worker.** Em `sw.js`, `solfarma-v2` passa a
`solfarma-v3`. Sem isso, o celular de quem já usou o sistema continua rodando o
JavaScript velho, apontando para o banco velho, por dias.

---

## 5. Publicar na conta da farmácia

Repositório novo, projeto novo na Vercel dela, conectados — assim o deploy passa
a ser automático e deixa de depender da máquina da consultoria.

Cuidado com a pasta `guia/`: no Windows ela já apareceu como `Guia`, e a Vercel
diferencia maiúscula de minúscula. Se as imagens do guia derem 404, é isso.

---

## 6. Conferir antes de entregar

```
npm install puppeteer-core
$env:SOLFARMA_PIN = "o-pin-de-administracao"; node verificar-telas.js
```

Esperado: **15 de 15 telas**. Depois, na mão:

- [ ] Laboratório pede PIN e abre com o do laboratório
- [ ] PIN de operação **não** abre o laboratório
- [ ] PIN de operação **não** abre a administração
- [ ] Contagem de lançamentos bate com a do backup
- [ ] Um lançamento novo grava e aparece no painel
- [ ] Relatório em PDF baixa
- [ ] Imagens do guia aparecem

---

## 7. O que NÃO cancelar antes de copiar

Enquanto a conferência do item 6 não passar inteira, **nada da consultoria é
desligado**:

- **Não apague** o projeto Supabase antigo. É a única cópia viva se o backup
  tiver vindo incompleto.
- **Não apague** o projeto na Vercel nem o alias `solfarma-lab.vercel.app`. É
  para onde a equipe volta se o sistema novo travar no meio do expediente.
- **Não apague** o repositório `issao2026/solfarma`.
- **Não jogue fora** os backups depois de importar. Guarde pelo menos até o
  fechamento do mês seguinte.

Desligue só depois de a equipe ter trabalhado **um dia inteiro** no sistema
novo sem problema. Um dia, não uma hora.

---

## 8. Entrega concluída quando a farmácia tiver

- [ ] e-mail da farmácia, com senha e 2FA
- [ ] GitHub: usuário, senha, 2FA e códigos de recuperação
- [ ] Supabase: usuário, senha, 2FA e **a senha do banco de dados**
- [ ] Vercel: usuário, senha e 2FA
- [ ] os três PINs, com registro de quem os conhece
- [ ] o último backup, guardado fora do Supabase

Enquanto qualquer item estiver só com a consultoria, o sistema ainda não é da
farmácia.
