-- Rodado por saves_local.sh. Qualquer falha interrompe o teste.
create function public.t_ok(ok boolean, label text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FALHOU: %', label; end if; raise info 'ok: %', label; end $$;
create function public.t_denied(command text, label text) returns void language plpgsql as $$
begin
  begin execute command; exception when insufficient_privilege or check_violation then raise info 'ok: %', label; return; end;
  raise exception 'FALHOU: %', label;
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
insert into public.saves (user_id, profile) values (auth.uid(), '{"coins": 10}');
select public.t_ok((select revision from public.saves) = 1, 'o primeiro envio cria a revisao 1');
update public.saves set profile = '{"coins": 20}' where user_id = auth.uid() and revision = 1;
select public.t_ok((select revision = 2 and profile ->> 'coins' = '20' from public.saves), 'cada envio sobe a revisao');
with late as (update public.saves set profile = '{"coins": 0}' where user_id = auth.uid() and revision = 1 returning 1)
select public.t_ok((select count(*) from late) = 0, 'um aparelho atrasado nao sobrescreve');
select public.t_denied('update public.saves set revision = 90', 'o jogador nao escolhe a revisao');
select public.t_denied($$update public.saves set user_id = '00000000-0000-0000-0000-00000000000b'$$, 'o jogador nao troca o dono');
select public.t_denied($$insert into public.saves (user_id, profile) values ('00000000-0000-0000-0000-00000000000b', '{}')$$, 'ninguem cria perfil para outro');
select public.t_denied($$update public.saves set profile = '[]'$$, 'o perfil precisa ser um objeto');
select public.t_denied($$update public.saves set profile = jsonb_build_object('x', repeat('a', 70000))$$, 'perfil grande demais e recusado');

set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000b';
select public.t_ok((select count(*) from public.saves) = 0, 'ninguem le o perfil alheio');
with hit as (update public.saves set profile = '{}' returning 1) select public.t_ok((select count(*) from hit) = 0, 'ninguem altera o perfil alheio');
with hit as (delete from public.saves returning 1) select public.t_ok((select count(*) from hit) = 0, 'ninguem apaga o perfil alheio');
select public.delete_account();
reset role;
select public.t_ok((select count(*) from auth.users) = 1 and (select count(*) from public.saves) = 1, 'excluir a conta apaga so a propria');

set role anon;
set request.jwt.claim.sub = '';
select public.t_denied('select * from public.saves', 'sem entrar nao ha leitura');
select public.t_denied('select public.delete_account()', 'sem entrar nao ha exclusao');
reset role;
set role authenticated;
select public.t_denied('select public.delete_account()', 'sessao vazia nao exclui nada');
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
select public.delete_account();
reset role;
select public.t_ok((select count(*) from public.saves) = 0, 'o perfil sai junto com a conta');
