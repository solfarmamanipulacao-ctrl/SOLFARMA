# Banco de dados — como recriar

O banco do SolFarma foi construído em **migrações**: 27 arquivos de SQL
aplicados em ordem, de 21/08/2026 a 19/11/2026. O próprio Supabase guarda esse
histórico dentro do projeto, na tabela `supabase_migrations.schema_migrations`.
É de lá que se tira a cópia fiel — inclusive as regras de segurança, que são a
parte que não pode ser reescrita de memória.

> **Faça a cópia enquanto o projeto atual estiver no ar.** Projeto cancelado não
> devolve o histórico.

---

## Caminho A — baixar as migrações do projeto atual (recomendado)

Reproduz o banco exatamente igual.

### 1. Instalar o Supabase CLI

```powershell
npm install -g supabase
supabase --version
```

### 2. Entrar na conta e ligar no projeto atual

```powershell
supabase login
supabase link --project-ref tyfspjuiqdcryrqbokkp
```

O `link` pede a **senha do banco** do projeto. Se ela não estiver guardada, é
possível gerar outra em *Project Settings → Database → Reset database password*
— isso não apaga dado nenhum, mas invalida a senha antiga.

### 3. Baixar as migrações

```powershell
supabase migration fetch
```

Elas aparecem em `supabase/migrations/`, uma por arquivo, com data no nome.
São 27. Confira:

```powershell
(Get-ChildItem supabase\migrations\*.sql).Count
```

Guarde essa pasta junto com o código-fonte: ela **é** o banco.

### 4. Aplicar no projeto novo

```powershell
supabase link --project-ref O-REF-DO-PROJETO-NOVO
supabase db push
```

O `db push` aplica as 27 na ordem. No fim, confira o inventário da última
seção deste arquivo.

### 5. Levar os dados (opcional)

As migrações criam a estrutura e os cadastros fixos (unidades, formas de
pagamento). Para levar também o histórico de lançamentos, orçamentos e
pagamentos:

```powershell
# no projeto antigo
supabase db dump --data-only -f dados.sql
# no projeto novo (depois do db push)
psql "SUA-STRING-DE-CONEXAO-DO-PROJETO-NOVO" -f dados.sql
```

A string de conexão está em *Project Settings → Database → Connection string*.

---

## Caminho B — restaurar um backup

Mais simples, mas depende de ter um backup recente em mãos.

1. No projeto atual: **Project Settings → Database → Backups** → baixe o
   backup mais novo (`.sql` ou `.backup`).
2. No projeto novo, restaure pela string de conexão:

```powershell
psql "SUA-STRING-DE-CONEXAO-DO-PROJETO-NOVO" -f backup.sql
```

3. Confira o inventário abaixo.

---

## Inventário — o que tem de existir no fim

Rode no **SQL Editor** do projeto novo e compare com estas listas.

```sql
select tablename from pg_tables where schemaname='public' order by 1;
select viewname  from pg_views  where schemaname='public' order by 1;
select p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')'
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' order by 1;
```

### 16 tabelas

`atividades`, `caixa_dia`, `caixa_pagamentos`, `caixa_saidas`, `config`,
`formas_pagamento`, `lancamentos`, `metas`, `mudancas`, `pessoas`,
`pessoas_dados`, `pessoas_unidades`, `ponto`, `requisicoes`, `sugestoes`,
`unidades`

### 6 views

`v_a_receber`, `v_aniversariantes`, `v_caixa_dia`, `v_ponto`, `v_producao`,
`v_recepcao_dia`

Todas precisam estar com `security_invoker = on`. Sem isso, uma view passa por
cima da RLS da tabela que ela lê.

### 21 funções

| Função | Para que serve |
|--------|----------------|
| `validar_pin(text, text)` | confere o PIN no nível `operacao` ou `admin` |
| `validar_pin(text)` | atalho: equivale ao nível `admin` |
| `admin_trocar_pin(text, text, text)` | troca um dos dois PINs |
| `admin_trocar_pin(text, text)` | assinatura antiga, mantida por compatibilidade |
| `admin_salvar_pessoa(...)` | cadastra ou edita pessoa **e liga na unidade da área** |
| `unidade_da_area(text)` | traduz a área para a unidade (tela) correspondente |
| `admin_excluir_pessoa(text, uuid)` | apaga ficha sem histórico |
| `admin_juntar_pessoas(text, uuid, uuid)` | junta duas fichas da mesma pessoa |
| `admin_salvar_atividade(...)` | cadastra ou edita atividade lançável |
| `admin_salvar_meta(...)` | grava meta da loja ou individual |
| `admin_ler_dados(text)` | lê a ficha cadastral (CPF, RG, endereço) |
| `admin_salvar_dados(text, uuid, jsonb)` | grava a ficha cadastral |
| `admin_excluir(text, text, uuid)` | apaga um lançamento errado |
| `excluir_lancamento(uuid, text)` | idem, assinatura usada pelo app |
| `admin_importar_caixa(text, jsonb)` | importa a planilha de caixa |
| `admin_reabrir_caixa(text, date)` | reabre um dia já fechado |
| `caixa_dia_aberto(date)` | diz se o dia ainda aceita lançamento |
| `enviar_sugestao(text, text, text)` | grava sugestão, com ou sem nome |
| `listar_sugestoes(text)` | lista as sugestões (só com PIN) |
| `responder_sugestao(text, uuid, text, text)` | responde e muda a situação |
| `horas_do_ponto(ponto)` | calcula as horas de um registro de ponto |

Toda função `admin_*` é `SECURITY DEFINER` e começa validando o PIN. É por
elas que se apaga qualquer coisa — **não existe policy de DELETE em nenhuma
tabela**, de propósito.

### Conferência de segurança

As três consultas da seção 3.5 do `INSTALACAO.md`. Resumo do que é correto:

- toda tabela de `public` com `rowsecurity = true`;
- **nenhuma** policy de `DELETE`, em nenhuma tabela;
- **nenhuma** policy de `SELECT` em `config`, `pessoas_dados` e `sugestoes`;
- `INSERT` e `UPDATE` nas tabelas de operação limitados à janela de 60 dias.

---

## Por que não existe um `esquema.sql` nesta pasta

Porque um arquivo escrito à mão envelhece em silêncio. O banco muda, o arquivo
fica, e alguém reinstala uma versão de três meses atrás achando que é a atual.
O histórico de migrações do próprio Supabase não tem esse problema: ele é a
verdade, e o comando `supabase migration fetch` sempre traz a versão de hoje.

Depois de rodar o `fetch` uma vez, **guarde a pasta `supabase/migrations/`
junto com o código** e anote aqui a data em que foi baixada.

Última migração aplicada: **`20261119131529_pessoa_entra_na_tela_da_area`**
(19/11/2026) — é a que faz a pessoa cadastrada já entrar na tela da área dela.
