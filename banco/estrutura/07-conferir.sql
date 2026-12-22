-- SolFarma - conferencia final. Rode depois de tudo.
-- Cada linha mostra o que foi encontrado e o que era esperado.
select 'Politicas de DELETE (esperado 0)' item, count(*)::text achado from pg_policies where schemaname='public' and cmd='DELETE'
union all select 'Leitura aberta em config/pessoas_dados/sugestoes/atividades_peso (esperado 0)', count(*)::text from pg_policies where schemaname='public' and cmd='SELECT' and tablename in ('config','pessoas_dados','sugestoes','atividades_peso')
union all select 'Tabelas com protecao RLS (esperado 17 de 17)', count(*) filter (where rowsecurity)||' de '||count(*) from pg_tables where schemaname='public'
union all select 'Funcoes (esperado 23)', count(*)::text from pg_proc p join pg_namespace x on x.oid=p.pronamespace where x.nspname='public' and not exists (select 1 from pg_depend d where d.objid=p.oid and d.deptype='e')
union all select 'Views (esperado 6)', count(*)::text from information_schema.views where table_schema='public'
union all select 'Politicas (esperado 26)', count(*)::text from pg_policies where schemaname='public'
union all select 'PINs gravados (esperado 3)', count(*)::text from public.config where chave like 'pin_%'
union all select 'lancamentos (esperado 2660)', count(*)::text from public.lancamentos
union all select 'requisicoes (esperado 5127)', count(*)::text from public.requisicoes
union all select 'caixa_pagamentos (esperado 4073)', count(*)::text from public.caixa_pagamentos
union all select 'pessoas (esperado 19)', count(*)::text from public.pessoas
union all select 'Soma do caixa (esperado 654200.81)', sum(valor)::text from public.caixa_pagamentos;
