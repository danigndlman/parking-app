-- Reports of drivers about parking. A phone never touches the table itself: it reads `recent_reports`,
-- which does not say who reported, and writes through `report_parking`, which checks everything again.

create table public.reports (
  id uuid primary key,
  reporter text not null,
  kind text not null check (kind in ('open', 'few', 'full', 'leaving')),
  street text not null check (char_length(street) between 1 and 80),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  -- Squares of about 2 km, as in `cellsAround` of the app.
  cell text not null generated always as
    ((floor(latitude / 0.02)::int)::text || ':' || (floor(longitude / 0.02)::int)::text) stored,
  reported_at timestamptz not null default now()
);
create index reports_by_cell on public.reports (cell, reported_at desc);
create index reports_by_reporter on public.reports (reporter, reported_at desc);

-- No policy on purpose: nobody reads or writes the table directly.
alter table public.reports enable row level security;
revoke all on public.reports from anon, authenticated;

create view public.recent_reports with (security_barrier) as
  select id, kind, street, latitude, longitude, cell, reported_at
  from public.reports
  where reported_at > now() - interval '10 minutes';
revoke all on public.recent_reports from anon, authenticated;
grant select on public.recent_reports to anon, authenticated;

create function public.report_parking(report_id uuid, kind text, street text, latitude double precision, longitude double precision)
returns void language plpgsql security definer set search_path = '' as $$
declare
  -- Clerk's id of the driver, from the signed pass.
  me text := auth.jwt() ->> 'sub';
  latest record;
begin
  if me is null or me = '' then raise exception 'not signed in' using errcode = '42501'; end if;
  if street is null or btrim(street) = '' or street ~ '[[:cntrl:]\u200b-\u200f\u2028-\u202e\u2060-\u2069\ufeff]' then
    raise exception 'bad street' using errcode = '22023';
  end if;
  -- One at a time for each driver, so that the count below is right.
  perform pg_advisory_xact_lock(hashtextextended(me, 0));
  if (select count(*) from public.reports r where r.reporter = me and r.reported_at > now() - interval '10 minutes') >= 10 then
    raise exception 'too many reports' using errcode = 'P0001';
  end if;
  -- Nobody drives 0.4 degrees, about 40 km, in ten minutes.
  select r.latitude, r.longitude into latest from public.reports r
    where r.reporter = me and r.reported_at > now() - interval '10 minutes' order by r.reported_at desc limit 1;
  if found and (abs(latest.latitude - report_parking.latitude) > 0.4 or abs(latest.longitude - report_parking.longitude) > 0.4) then
    raise exception 'too many places' using errcode = 'P0001';
  end if;
  insert into public.reports (id, reporter, kind, street, latitude, longitude)
    values (report_id, me, report_parking.kind, btrim(report_parking.street), report_parking.latitude, report_parking.longitude);
  delete from public.reports r where r.reported_at < now() - interval '1 hour';
end $$;
revoke all on function public.report_parking from public, anon;
grant execute on function public.report_parking to authenticated;

-- Old reports go even when nobody writes new ones. Supabase has `pg_cron`; a plain Postgres does not.
do $$ begin
  create extension if not exists pg_cron;
  perform cron.schedule('forget-old-reports', '*/15 * * * *', $job$delete from public.reports where reported_at < now() - interval '1 hour'$job$);
exception when others then raise notice 'pg_cron is not here: %', sqlerrm;
end $$;
