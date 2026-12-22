-- SolFarma - os tres PINs do banco novo.
-- O backup NAO traz os PINs (de proposito). Sem este passo ninguem entra.
--
-- 1. Troque cada TROQUE_AQUI por um numero novo, de 4 a 8 digitos,
--    mantendo as aspas simples. Os tres precisam ser diferentes.
--    Use numeros NOVOS: os antigos ja circularam na consultoria.
-- 2. Rode no SQL Editor do Supabase.
-- 3. NAO salve este arquivo com os numeros. Depois de rodar, feche sem salvar.
--
-- Se esquecer algum TROQUE_AQUI, o banco recusa e nada e gravado.

do $$
declare
  admin       text := 'TROQUE_AQUI';   -- administracao: abre tudo
  operacao    text := 'TROQUE_AQUI';   -- recepcao e caixa
  laboratorio text := 'TROQUE_AQUI';   -- registro de producao
begin
  if admin !~ '^[0-9]{4,8}$' or operacao !~ '^[0-9]{4,8}$' or laboratorio !~ '^[0-9]{4,8}$' then
    raise exception 'Troque os tres TROQUE_AQUI por numeros de 4 a 8 digitos. Nada foi gravado.';
  end if;
  if admin = operacao or admin = laboratorio or operacao = laboratorio then
    raise exception 'Os tres PINs precisam ser diferentes. Nada foi gravado.';
  end if;
  insert into public.config (chave, valor) values
    ('pin_admin', admin), ('pin_operacao', operacao), ('pin_laboratorio', laboratorio)
  on conflict (chave) do update set valor = excluded.valor;
end $$;

-- Conferencia: deve mostrar 3 linhas, sem mostrar os numeros.
select chave, length(valor) as digitos from public.config order by chave;
