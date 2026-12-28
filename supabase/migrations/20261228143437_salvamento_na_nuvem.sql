-- Salvamento na nuvem do Duelo das Lendas: um perfil por conta.
-- Rode uma vez no SQL Editor do Supabase (ou com `supabase db push`).

create table public.saves (
  user_id uuid primary key references auth.users (id) on delete cascade,
  profile jsonb not null,
  revision bigint not null default 1,
  updated_at timestamptz not null default now(),
  constraint saves_profile_is_object check (jsonb_typeof(profile) = 'object'),
  -- O mesmo limite que o jogo aceita ao restaurar uma cópia.
  constraint saves_profile_size check (octet_length(profile::text) <= 65536)
);

comment on table public.saves is 'Perfil do jogador. O cliente é quem calcula o progresso: não use esta tabela para compras.';

-- A revisão e a data são do servidor; o que o cliente mandar nelas é ignorado.
create function public.saves_stamp()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  new.revision := case when tg_op = 'UPDATE' then old.revision + 1 else 1 end;
  new.updated_at := now();
  return new;
end;
$$;

revoke execute on function public.saves_stamp() from public, anon, authenticated;

create trigger saves_stamp
before insert or update on public.saves
for each row execute function public.saves_stamp();

-- Cada conta só enxerga e altera a própria linha.
alter table public.saves enable row level security;

revoke all on public.saves from anon, authenticated;
grant select, delete on public.saves to authenticated;
grant insert (user_id, profile), update (profile) on public.saves to authenticated;

create policy "ler o proprio perfil" on public.saves
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "criar o proprio perfil" on public.saves
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "atualizar o proprio perfil" on public.saves
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "apagar o proprio perfil" on public.saves
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- Exclusão da conta pelo próprio jogador (exigida pelas lojas e pela LGPD).
-- A parte com privilégio fica em um esquema que a API não publica.
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create function private.delete_own_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := (select auth.uid());
begin
  if caller is null then
    raise exception 'sem sessao' using errcode = '42501';
  end if;
  -- O perfil sai junto, pelo "on delete cascade".
  delete from auth.users where id = caller;
end;
$$;

revoke execute on function private.delete_own_account() from public, anon, service_role;
grant execute on function private.delete_own_account() to authenticated;

create function public.delete_account()
returns void
language sql
security invoker
set search_path = ''
as $$
  select private.delete_own_account();
$$;

revoke execute on function public.delete_account() from public, anon, service_role;
grant execute on function public.delete_account() to authenticated;
