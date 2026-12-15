# SolFarma — Sistema de Controle

## O que é
Quatro áreas sobre uma base só: **laboratório** (produção), **recepção**
(orçamentos), **caixa** (movimento e fechamento) e **administração** (visão
geral). Substitui as fichas de papel, as fotos no WhatsApp e o
`AGOSTO 2026.xlsx` de uma aba por dia.

O que amarra tudo é o **número da requisição**. Ele já existe nos três
lugares — no `RELATÓRIO DE RECEITAS` do laboratório (`NR.REQ`), na coluna
`REQUISIÇÃO` do caixa e no orçamento da recepção. Quem digita uma vez não
digita de novo.

## Instalar de zero
Para recriar o sistema em contas novas (transferência de
titularidade ou reinstalação), siga [INSTALACAO.md](INSTALACAO.md). O banco
tem instruções próprias em [banco/LEIA.md](banco/LEIA.md).

## Endereços
No ar em **https://solfarma-lab.vercel.app** — Vercel, projeto `solfarma-lab`.

| Área | Endereço | Acesso |
|------|----------|--------|
| Laboratório — lançamento | `/` | sem senha |
| Recepção — orçamentos | `/recepcao.html` | PIN |
| Caixa — movimento e fechamento | `/caixa.html` | PIN |
| Administração — visão geral | `/adm.html` | PIN |
| Importar planilha | `/importar.html` | PIN |
| Painel do laboratório | `/painel.html` | PIN |
| Configuração | `/config.html` | PIN |

O PIN de acesso é definido em `/config.html` e fica guardado na tabela `config`,
que tem RLS ligada e nenhuma policy: o anon não lê. **O valor não é escrito neste
repositório nem no guia**, que é uma página pública.
O PIN vale 8 horas por sessão do navegador; depois pede de novo.

O laboratório lança sem senha de propósito: quantidade de cápsula não é dado
sensível, e senha na ponta mata a adesão. A recepção pede PIN porque lança
valor de venda, cliente e faturamento por atendente — é dinheiro, e dinheiro
não fica em página aberta.

Em qualquer caso a RLS é o que protege de fato: ninguém apaga nada pela API,
e a escrita só vale na janela de 60 dias.

## Um domínio por área
Cada unidade pode ganhar o próprio endereço (`capsulas.solfarma...`,
`recepcao.solfarma...`). Três passos, nenhum deles em código:

1. Ligar o domínio ao projeto no painel da Vercel.
2. Gravar o mesmo domínio em `unidades.dominio`.
3. Pronto — o app se reconhece pelo `location.hostname`.

Enquanto o domínio não existe, `?u=<slug>` faz o mesmo:
`…/index.html?u=capsulas` já abre só com a equipe de Cápsulas.

Unidades cadastradas: `capsulas`, `pesagem`, `dermato`, `comprimidos`,
`recepcao`, `caixa`, `adm`.

## Identidade visual
Header azul-marinho com o logotipo oficial, laranja SolFarma como cor de ação,
fundo creme. Os tokens vivem em **`brand.css`**, compartilhado pelas quatro
áreas — mudou lá, mudou em todas.

    --navy #16365E    --navy-2 #0E2745    --navy-3 #1B4173
    --accent #F26A21  --amber #F7941D     --accent-2 #1F9D6B
    --bg #FFF9F3      --surface #FFFFFF   --line #F2DFC9
    --txt #17293D     --txt-dim #7C8A99

`logo.png` é o logotipo em branco, para o header navy. `logo-navy.png` é o mesmo
em azul, para fundo claro (telas de PIN). Ambos derivam do `LOGO SOL FARMA.ai`
original, que é monocromático — daí serem gerados por recolorização, não recortados.

## Recepção — por que não é a planilha traduzida
A aba `VENDAS` pedia o total do dia digitado à mão: orçamentos feitos,
fechados, taxa de conversão e ticket médio. Foi assim que a planilha acabou
com faturamento dentro da coluna "TAXA CONV".

Aqui a atendente lança **um orçamento por vez** — número, valor, canal. Depois
marca se fechou ou não. Conversão, ticket e faturamento são calculados a partir
disso e não podem divergir, porque ninguém os digita.

Fechar um orçamento pergunta a forma de pagamento e **já lança a entrada no
caixa do dia**, amarrada à requisição. E "não fechou" pergunta o motivo —
dado que a planilha nunca teve e que diz onde a venda escapa.

## Caixa
Entradas, saídas e fechamento do dia. O conferido é comparado com o esperado:

    troco de abertura + dinheiro recebido − saídas

Fechar o dia **tranca a data**: a própria RLS recusa qualquer lançamento
posterior (erro `42501`), não só a tela. Reabrir exige PIN.

## Importar a planilha — `/importar.html`
A gestora arrasta o `.xlsx` do mês na tela e pronto. Sem script, sem
terminal, sem ninguém do lado. O arquivo é lido **no próprio navegador**;
nada sai do computador dela antes da confirmação.

O fluxo tem três passos e o segundo é o que importa: **ela vê o que vai
entrar antes de gravar** — total, número de vendas, e um dia a dia comparado
com o bloco de fechamento da própria planilha, marcando "sim" ou a diferença
em vermelho. Só então o botão de gravar.

O mês vem do nome do arquivo (`AGOSTO 2026.xlsx` → agosto/2026), num campo
editável — as abas só têm o dia, e mês errado grava tudo na data errada.

Avisa, em português, quando:
- a atendente não está cadastrada (a venda entra sem dono e fica fora do ranking);
- a forma de pagamento é desconhecida (entra como "Outros", com a original na observação);
- algum dia não bate com o fechamento da planilha;
- o arquivo é o errado — diz quais abas achou;
- o arquivo nem é planilha.

**Gravar o mesmo mês de novo não duplica**: apaga o que já veio de planilha
naquelas datas e regrava. O que a equipe lançou pelo aplicativo nunca é tocado.

Por baixo, `admin_importar_caixa(p_pin, p_payload)` — a RLS só deixa escrever
nos últimos 60 dias, então mês fechado precisa passar por função com PIN.

`importar-caixa-agosto.py` faz o mesmo pela linha de comando e fica no repo
como referência da regra de leitura. A tela é a via oficial.

## Histórico já importado
**690 vendas, 12 dias (01 a 14/08), R$ 96.871,22**, mais 4 saídas e os 12
fechamentos, vindos do `AGOSTO 2026.xlsx`.

### O que a planilha ensinou
A aba de cada dia guarda **dois registros diferentes**:

1. **Colunas A:E** — a venda: requisição, valor, forma, atendente. Confere
   valor a valor com o bloco `VENDAS POR VENDEDOR`. É o que foi importado.
2. **Bloco de fechamento e colunas M/O** — o extrato da maquininha e do PIX.

O **total do dia bate exatamente** entre os dois, nos 12 dias, diferença zero.
O que diverge é a classificação por forma: a planilha joga LINK e DEPÓSITO
dentro de "cartão", o sistema os mantém em "outros". A tela do caixa mostra
os dois lados lado a lado nos dias importados, em vez de escolher um.

### Erros encontrados na planilha
- **Natalia e Leandra vendem, mas aparecem zeradas** no resumo por vendedor.
  São R$ 2.601,00 e R$ 1.066,00 no período — invisíveis para qualquer
  conferência feita por aquele bloco. As duas foram cadastradas e o valor
  delas entra no ranking.
- **Dia 13** tem o bloco por vendedor em branco, com R$ 10.788,00 lançados.
- **Dia 11**: Ana com R$ 245,50 na lista e R$ 245,20 no resumo.

### Fora da importação, de propósito
A aba `VENDAS` da Base de Desempenho tem só **fevereiro**, e em totais do dia
por pessoa — não orçamento a orçamento. Entrar com ela criaria um ponto solto
seis meses atrás, com cinco meses de buraco até agosto, num formato que o
modelo não usa. Fica de fora até haver série contínua.

## Como o laboratório usa
1. Abrir o link no celular → "Adicionar à tela de início" (vira ícone de app).
2. Tocar no próprio nome (o aparelho lembra).
3. Botões + / − por tipo de manipulação. Campo de observação para o que não é produção
   (separação e embalo, temperaturas, limpeza, conferência de estoque).
4. "Salvar o dia". Leva menos de 20 segundos.

Sem senha, de propósito — senha no lançamento mata a adesão.
Funciona sem internet: guarda no aparelho e envia sozinho quando conecta.
Lançar duas vezes no mesmo dia atualiza o número, não duplica.

## Estrutura de dados (Supabase — projeto `solfarma`, região São Paulo)

**Base comum**
- `unidades` — slug, nome, tipo (laboratorio/recepcao/caixa/adm), `dominio`
- `pessoas` — nome, área, função, ativo, unidade principal
- `pessoas_unidades` — quem atua em mais de uma área (a Marta faz Dermato
  e atende na recepção; `pessoas.nome` é único, então o vínculo é aqui)
- `config` — PIN admin (RLS ligada e nenhuma policy: o anon não lê)

**Laboratório**
- `atividades` — código, nome, área, unidade (un / min), ativo
- `lancamentos` — data, pessoa, atividade, quantidade, observação
  (índice único por data+pessoa+atividade = não duplica)
- view `v_producao`

**Recepção**
- `requisicoes` — número (único), data, atendente, canal, valor,
  status (aberto/fechado/perdido), cliente, motivo da perda
- view `v_recepcao_dia` — feitos, fechados, conversão, ticket, faturamento

**Caixa**
- `formas_pagamento` — código, nome, grupo (dinheiro/cartao/pix/outros)
- `caixa_pagamentos` — data, requisição, valor, forma, atendente,
  tipo (normal/sinal/restante/funcionario)
- `caixa_saidas` — data, valor, categoria, descrição
- `caixa_dia` — troco de abertura e fechamento, conferências, `fechado_em`
- view `v_caixa_dia` — totais por grupo, saídas e dinheiro esperado

**Metas**
- `metas` — mês, tipo, valor, por pessoa ou por unidade

Funções protegidas por PIN: `excluir_lancamento`, `admin_excluir`,
`admin_reabrir_caixa`, `admin_salvar_meta`, `admin_salvar_pessoa`,
`admin_salvar_atividade`, `admin_trocar_pin`.

### O que a RLS garante
- Nenhuma tabela tem policy de `DELETE` — apagar só por RPC com PIN.
- Escrita só na janela de **60 dias** (retroativo sim, futuro não).
- Dia de caixa fechado recusa qualquer escrita, na própria base.
- As views são `security_invoker` — não furam a RLS das tabelas de origem.

## Fora desta versão (de propósito)
- **Comissão.** Não existe regra definida. Coletar 30 dias de dado real primeiro,
  a regra nasce do dado. As peças para calculá-la já estão de pé:
  faturamento por atendente, conversão e produção por pessoa.
- **OCR das fichas.** As fotos atuais (manuscrito, desfocado, sombra) têm taxa de erro
  alta demais para virar fonte de comissão. Entra depois, como conferência.
- **Importação do histórico** das planilhas (fevereiro em diante). O sistema
  começa do zero em cada área nova.

## Custo
Supabase free tier + Vercel Hobby = R$ 0/mês no volume atual
(~80 fórmulas/dia, ~500 lançamentos/mês).
