#!/bin/bash
# Tries the rules of the reports in a throwaway Postgres, with stand-ins for what Supabase brings.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bin=$(ls -d /usr/lib/postgresql/*/bin | tail -1)
dir=$(mktemp -d); chmod 777 "$dir"
as=(); [ "$(id -u)" = 0 ] && as=(runuser -u postgres --)
trap '"${as[@]}" "$bin/pg_ctl" -D "$dir/data" stop -m immediate >/dev/null 2>&1 || true; rm -rf "$dir"' EXIT
"${as[@]}" "$bin/initdb" -D "$dir/data" -U postgres -A trust -E UTF8 --locale=C.UTF-8 >/dev/null
"${as[@]}" "$bin/pg_ctl" -D "$dir/data" -o "-k $dir -h ''" -w start >/dev/null
sql() { psql -h "$dir" -U postgres -qAt -v ON_ERROR_STOP=1 "$@"; }
sql <<'S'
create role anon; create role authenticated; create schema auth; grant usage on schema auth, public to anon, authenticated;
create function auth.jwt() returns jsonb language sql stable as $$ select nullif(current_setting('request.jwt.claims', true), '')::jsonb $$;
-- Supabase gives these to every new table, so the migration has to take them back.
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant execute on functions to anon, authenticated;
S
sql -f "$here/../migrations/"*_reports.sql 2>&1 | grep -v pg_cron || true
bad=0
check() { # name, role, driver, sql, expected (a part of the answer or of the error)
  local got; got=$(sql -c "set role $2" -c "set request.jwt.claims = '$3'" -c "$4" 2>&1) || true
  if [[ "$got" == *"$5"* ]]; then echo "ok   $1"; else echo "FAIL $1: $got"; bad=1; fi
}
r() { echo "select public.report_parking(gen_random_uuid(), '${1:-open}', '${2:-אלנבי}', ${3:-32.07}, ${4:-34.77})"; }
A='{"sub":"user_a"}'; B='{"sub":"user_b"}'
check 'a guest may not report' anon '' "$(r)" 'permission denied'
check 'a pass without a name may not report' authenticated '{}' "$(r)" 'not signed in'
check 'a driver reports' authenticated "$A" "$(r); select 'done'" 'done'
check 'a guest reads it' anon '' 'select street, cell from public.recent_reports' 'אלנבי|1603:1738'
check 'nobody sees who reported' anon '' 'select reporter from public.recent_reports' 'does not exist'
check 'the table is closed to guests' anon '' 'select * from public.reports' 'permission denied'
check 'the table is closed to drivers' authenticated "$A" 'delete from public.reports' 'permission denied'
check 'the view cannot be written' authenticated "$A" "insert into public.recent_reports (id, kind, street, latitude, longitude) values (gen_random_uuid(), 'open', 'x', 1, 1)" 'permission denied'
check 'an unknown level is refused' authenticated "$A" "$(r free)" 'violates check'
check 'a place off the map is refused' authenticated "$B" "$(r open אלנבי 95)" 'violates check'
check 'hidden signs are refused' authenticated "$A" "select public.report_parking(gen_random_uuid(), 'open', U&'a\\202Eb', 32, 34)" 'bad street'
check 'a jump across the country is refused' authenticated "$A" "$(r open אלנבי 29.55 34.95)" 'too many places'
for _ in 1 2 3 4 5 6 7 8 9; do sql -c "set role authenticated" -c "set request.jwt.claims = '$A'" -c "$(r)" >/dev/null; done
check 'the eleventh in ten minutes is refused' authenticated "$A" "$(r)" 'too many reports'
check 'another driver still reports' authenticated "$B" "$(r full); select 'done'" 'done'
sql -c "update public.reports set reported_at = now() - interval '11 minutes'" 
check 'after ten minutes nothing is shown' anon '' "select 'left ' || count(*) from public.recent_reports" 'left 0'
sql -c "update public.reports set reported_at = now() - interval '2 hours'"
sql -c "set role authenticated" -c "set request.jwt.claims = '$B'" -c "$(r)" >/dev/null
[ "$(sql -c 'select count(*) from public.reports')" = 1 ] && echo 'ok   old reports are deleted' || { echo 'FAIL old reports stay'; bad=1; }
exit $bad
