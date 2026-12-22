-- SolFarma - pesos da producao (22/12/2026)
--
-- Cada tipo de trabalho tem um peso. Pontos = quantidade x peso.
-- O peso NAO aparece para a equipe: fica numa tabela que a chave publica do
-- site nao le (RLS ligada e nenhuma policy, como config e pessoas_dados).
-- So as duas funcoes abaixo mexem nela, e as duas exigem o PIN de administracao.
-- Atividade sem peso gravado vale 1.

create table if not exists public.atividades_peso (
  atividade_id uuid primary key references public.atividades(id) on delete cascade,
  peso numeric(7,2) not null default 1 check (peso > 0 and peso <= 1000),
  atualizado_em timestamp with time zone not null default now()
);
alter table public.atividades_peso enable row level security;
-- Nenhuma policy. Proposital. Nao crie nenhuma.
revoke all on public.atividades_peso from anon, authenticated;

create or replace function public.admin_ler_pesos(p_pin text)
 returns table(atividade_id uuid, codigo text, nome text, peso numeric)
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
begin
  if not public.validar_pin(p_pin) then raise exception 'PIN invalido'; end if;
  return query
    select a.id, a.codigo, a.nome, coalesce(w.peso, 1)::numeric
    from atividades a left join atividades_peso w on w.atividade_id = a.id
    order by a.area, a.ordem;
end $function$;

create or replace function public.admin_salvar_peso(p_pin text, p_atividade uuid, p_peso numeric)
 returns numeric
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
begin
  if not public.validar_pin(p_pin) then raise exception 'PIN invalido'; end if;
  if p_peso is null or p_peso <= 0 or p_peso > 1000 then
    raise exception 'Peso precisa ser maior que zero e no maximo 1000';
  end if;
  insert into atividades_peso(atividade_id, peso, atualizado_em)
  values (p_atividade, round(p_peso, 2), now())
  on conflict (atividade_id) do update set peso = excluded.peso, atualizado_em = now();
  return round(p_peso, 2);
end $function$;

revoke all on function public.admin_ler_pesos(text) from public;
revoke all on function public.admin_salvar_peso(text, uuid, numeric) from public;
grant execute on function public.admin_ler_pesos(text) to anon, authenticated;
grant execute on function public.admin_salvar_peso(text, uuid, numeric) to anon, authenticated;
