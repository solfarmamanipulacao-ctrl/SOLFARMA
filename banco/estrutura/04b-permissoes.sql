-- SolFarma - permissoes da chave publica (papel anon) no projeto novo.
-- Projetos Supabase novos nao dao mais acesso automatico as tabelas, e o backup
-- de estrutura nao trazia os grants. Sem isto o site abre vazio.
-- Da ler/incluir/alterar; quem decide o que pode e a RLS (04-seguranca.sql).
-- NAO da DELETE: apagar so pelas funcoes que conferem o PIN.
grant usage on schema public to anon, authenticated;
grant select, insert, update on all tables in schema public to anon, authenticated;
grant usage, select on all sequences in schema public to anon, authenticated;
revoke delete, truncate on all tables in schema public from anon, authenticated;
