-- SolFarma - RLS e politicas
--
-- O contrato, em uma frase: a chave publica le o que e operacional, grava
-- dentro de uma janela de 60 dias, e NAO APAGA NADA.
--
-- Tres coisas precisam continuar verdadeiras depois de qualquer mudanca:
--   1. Nenhuma tabela tem policy de DELETE. Apagar so pelas funcoes do 02,
--      que conferem o PIN antes.
--   2. config, pessoas_dados e sugestoes nao tem policy de SELECT. Por isso
--      a chave publica, que todo visitante do site recebe, nao le os PINs,
--      nem CPF e RG, nem as sugestoes anonimas. Sugestoes tem INSERT, para
--      qualquer um poder mandar, e nenhum SELECT, para ninguem poder ler.
--   3. RLS ligada em todas as 16 tabelas.
--
-- Os grants abaixo dao DELETE e TRUNCATE ao papel anon. E o padrao do
-- Supabase e nao e furo: quem barra e a RLS, pela ausencia de policy. Mas
-- significa que desligar a RLS de uma tabela abre a exclusao em massa dela.
-- Nunca desligue RLS para "testar".

alter table public.atividades enable row level security;
alter table public.caixa_dia enable row level security;
alter table public.caixa_pagamentos enable row level security;
alter table public.caixa_saidas enable row level security;
alter table public.config enable row level security;
alter table public.formas_pagamento enable row level security;
alter table public.lancamentos enable row level security;
alter table public.metas enable row level security;
alter table public.mudancas enable row level security;
alter table public.pessoas enable row level security;
alter table public.pessoas_dados enable row level security;
alter table public.pessoas_unidades enable row level security;
alter table public.ponto enable row level security;
alter table public.requisicoes enable row level security;
alter table public.sugestoes enable row level security;
alter table public.unidades enable row level security;

-- Leitura publica: cadastros e movimento
create policy "leitura publica atividades" on public.atividades for select to anon, authenticated using (true);
create policy "leitura publica formas_pagamento" on public.formas_pagamento for select to anon, authenticated using (true);
create policy "leitura publica pessoas" on public.pessoas for select to anon, authenticated using (true);
create policy "leitura publica pessoas_unidades" on public.pessoas_unidades for select to anon, authenticated using (true);
create policy "leitura publica unidades" on public.unidades for select to anon, authenticated using (true);
create policy "leitura publica metas" on public.metas for select to anon, authenticated using (true);
create policy "leitura publica mudancas" on public.mudancas for select to anon, authenticated using (true);
create policy "leitura publica lancamentos" on public.lancamentos for select to anon, authenticated using (true);
create policy "leitura publica requisicoes" on public.requisicoes for select to anon, authenticated using (true);
create policy "leitura publica caixa_dia" on public.caixa_dia for select to anon, authenticated using (true);
create policy "leitura publica caixa_pagamentos" on public.caixa_pagamentos for select to anon, authenticated using (true);
create policy "leitura publica caixa_saidas" on public.caixa_saidas for select to anon, authenticated using (true);
create policy "leitura publica ponto" on public.ponto for select to anon, authenticated using (true);

-- Gravacao: so dentro da janela de 60 dias, e nunca no futuro
create policy "insert publico lancamentos" on public.lancamentos for insert to anon, authenticated
  with check (((data >= (CURRENT_DATE - '60 days'::interval)) AND (data <= CURRENT_DATE)));
create policy "update publico lancamentos" on public.lancamentos for update to anon, authenticated
  using ((data >= (CURRENT_DATE - '60 days'::interval)))
  with check ((data >= (CURRENT_DATE - '60 days'::interval)));

create policy "insert publico requisicoes" on public.requisicoes for insert to anon, authenticated
  with check (((data >= (CURRENT_DATE - '60 days'::interval)) AND (data <= CURRENT_DATE)));
create policy "update publico requisicoes" on public.requisicoes for update to anon, authenticated
  using ((data >= (CURRENT_DATE - '60 days'::interval)))
  with check ((data >= (CURRENT_DATE - '60 days'::interval)));

create policy "insert publico ponto" on public.ponto for insert to anon, authenticated
  with check (((data >= (CURRENT_DATE - '60 days'::interval)) AND (data <= CURRENT_DATE)));
create policy "update publico ponto" on public.ponto for update to anon, authenticated
  using ((data >= (CURRENT_DATE - '60 days'::interval)))
  with check ((data >= (CURRENT_DATE - '60 days'::interval)));

-- Caixa: alem da janela, so com o dia aberto. Caixa fechado nao se mexe.
create policy "insert publico caixa_dia" on public.caixa_dia for insert to anon, authenticated
  with check (((data >= (CURRENT_DATE - '60 days'::interval)) AND (data <= CURRENT_DATE)));
create policy "update publico caixa_dia" on public.caixa_dia for update to anon, authenticated
  using (((data >= (CURRENT_DATE - '60 days'::interval)) AND (fechado_em IS NULL)))
  with check ((data >= (CURRENT_DATE - '60 days'::interval)));

create policy "insert publico caixa_pagamentos" on public.caixa_pagamentos for insert to anon, authenticated
  with check (((data >= (CURRENT_DATE - '60 days'::interval)) AND (data <= CURRENT_DATE) AND caixa_dia_aberto(data)));
create policy "update publico caixa_pagamentos" on public.caixa_pagamentos for update to anon, authenticated
  using (((data >= (CURRENT_DATE - '60 days'::interval)) AND caixa_dia_aberto(data)))
  with check (((data >= (CURRENT_DATE - '60 days'::interval)) AND caixa_dia_aberto(data)));

create policy "insert publico caixa_saidas" on public.caixa_saidas for insert to anon, authenticated
  with check (((data >= (CURRENT_DATE - '60 days'::interval)) AND (data <= CURRENT_DATE) AND caixa_dia_aberto(data)));
create policy "update publico caixa_saidas" on public.caixa_saidas for update to anon, authenticated
  using (((data >= (CURRENT_DATE - '60 days'::interval)) AND caixa_dia_aberto(data)))
  with check (((data >= (CURRENT_DATE - '60 days'::interval)) AND caixa_dia_aberto(data)));

-- Sugestao: qualquer um manda, ninguem le. Leitura so por listar_sugestoes,
-- que pede o PIN de administracao.
create policy "insert publico sugestoes" on public.sugestoes for insert to anon, authenticated
  with check (true);

-- config, pessoas_dados: nenhuma policy. Proposital. Nao crie nenhuma.
