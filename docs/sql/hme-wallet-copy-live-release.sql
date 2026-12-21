-- Copies the live site's newest Android release record into this database, and
-- gives the older records created by the migrations their true dates, so the
-- newest release is the one the app is told about.
-- Expects /tmp/rel.json inside the db container (see docs/hme-wallet.md).
\set rel `cat /tmp/rel.json`
insert into public.app_releases (platform, version, ipfs_cid, download_url, notes, mandatory, released_at)
select r->>'platform', r->>'version', r->>'ipfs_cid', r->>'download_url', r->>'notes', (r->>'mandatory')::boolean, (r->>'released_at')::timestamptz
from (select (:'rel')::jsonb->'release' as r) x
where not exists (select 1 from public.app_releases a where a.version = r->>'version' and a.platform = r->>'platform');

-- version numbers end in the build time (0.1.YYYYMMDDHHMM)
update public.app_releases
set released_at = to_timestamp(split_part(version, '.', 3), 'YYYYMMDDHH24MI')
where version <> ((:'rel')::jsonb->'release'->>'version')
  and split_part(version, '.', 3) ~ '^20[0-9]{10}$';

select version, mandatory, released_at from public.app_releases order by released_at desc;
