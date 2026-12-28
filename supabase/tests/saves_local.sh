#!/usr/bin/env bash
# Testa a migração em um Postgres temporário, com o mínimo do esquema auth do Supabase.
# Uso: supabase/tests/saves_local.sh   (precisa dos programas do Postgres 15 ou mais novo)
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
bin=$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1 || true)
[ -n "$bin" ] && export PATH="$bin:$PATH"
work=$(mktemp -d); as=()
# O Postgres não roda como root.
if [ "$(id -u)" = 0 ]; then chown postgres "$work"; as=(runuser -u postgres --); fi
stop() { "${as[@]}" "$bin/pg_ctl" -D "$work/db" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$work"; }
trap stop EXIT
"${as[@]}" "$bin/initdb" -D "$work/db" -A trust -U postgres >/dev/null
"${as[@]}" "$bin/pg_ctl" -D "$work/db" -w -o "-k $work -c listen_addresses=" -l "$work/log" start >/dev/null
sql() { "${as[@]}" "$bin/psql" -h "$work" -U postgres -v ON_ERROR_STOP=1 -qAt "$@"; }
sql <<'SQL'
create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
create schema auth; grant usage on schema auth, public to anon, authenticated, service_role;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
insert into auth.users values ('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');
SQL
cat "$here"/migrations/*.sql | sql
cat "$here"/tests/saves.sql | sql
