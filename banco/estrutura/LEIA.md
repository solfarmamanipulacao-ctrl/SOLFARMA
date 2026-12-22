# Estrutura do banco — versão que funcionou no projeto da farmácia

Restaurada em 22/12/2026 no projeto Supabase `aoazzmutjfjodwggogsp`
(região São Paulo). Rode no SQL Editor, nesta ordem:

1. `01-estrutura.sql` — tabelas. **Corrigido:** no original da consultoria as
   chaves estrangeiras vinham antes das chaves primárias e o Postgres recusava
   na linha 208. Aqui elas estão no fim. Nada foi acrescentado nem removido.
2. `02-funcoes.sql`, `03-views.sql`, `04-seguranca.sql` — iguais ao original.
3. `04b-permissoes.sql` — **novo.** Projetos Supabase recentes não dão acesso
   automático às tabelas, e sem isto o site abre vazio. Dá ler/incluir/alterar
   à chave pública; não dá apagar. Quem decide o resto continua sendo a RLS.
4. Os dados (backup em JSON, fora do repositório).
5. `06-pins.sql` — preencha os três PINs no seu computador, rode, feche sem salvar.
6. `08-pesos.sql` — **novo (22/12).** Pesos da produção para o Ranking. Fica numa
   tabela que a chave do site não lê (como os PINs); só as funções
   `admin_ler_pesos` e `admin_salvar_peso`, com PIN de administração, mexem nela.
7. `07-conferir.sql` — mostra cada conferência ao lado do valor esperado
   (17 tabelas, 23 funções, 26 políticas).

Os dados não ficam aqui de propósito: têm nome de cliente e valores de caixa.
