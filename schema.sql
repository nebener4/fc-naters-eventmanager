-- Einmal in einem NEUEN Supabase-Projekt ausführen.
begin;
create table public.fc_admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
create table public.fc_events (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(trim(title)) between 1 and 150),
  location text not null check (length(trim(location)) between 1 and 250),
  description text not null default '' check (length(description)<=10000),
  starts_on date not null,
  ends_on date not null check (ends_on>=starts_on),
  deadline timestamptz,
  published boolean not null default false,
  created_at timestamptz not null default now()
);
create table public.fc_shifts (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.fc_events(id) on delete cascade,
  title text not null check (length(trim(title)) between 1 and 150),
  notes text not null default '' check (length(notes)<=3000),
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at>starts_at),
  capacity integer not null check (capacity between 1 and 500)
);
create table public.fc_registrations (
  id uuid primary key default gen_random_uuid(),
  shift_id uuid not null references public.fc_shifts(id) on delete cascade,
  first_name text not null check(length(trim(first_name)) between 1 and 80),
  last_name text not null check(length(trim(last_name)) between 1 and 80),
  phone text not null check(phone ~ '^\+[1-9][0-9]{7,14}$'),
  created_at timestamptz not null default now(),
  unique(shift_id,phone)
);
create index fc_shifts_event on public.fc_shifts(event_id);
create index fc_regs_phone on public.fc_registrations(phone);
alter table public.fc_admins enable row level security;
alter table public.fc_events enable row level security;
alter table public.fc_shifts enable row level security;
alter table public.fc_registrations enable row level security;
revoke all on public.fc_admins,public.fc_events,public.fc_shifts,public.fc_registrations from public,anon,authenticated;

create function public.fc_is_admin() returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.fc_admins where user_id=auth.uid());
$$;

create function public.fc_require_admin() returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.fc_is_admin() then raise exception 'Kein Administratorzugang.'; end if;
end $$;

-- Die öffentliche Antwort enthält bewusst niemals Telefonnummern oder Anmelde-IDs.
create function public.fc_public_event(p_event uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare e public.fc_events;
begin
 select * into e from public.fc_events where id=p_event and published;
 if not found then raise exception 'Dieses Event ist nicht verfügbar.'; end if;
 return to_jsonb(e) || jsonb_build_object('closed', e.deadline is not null and e.deadline<=now(),
 'shifts', coalesce((select jsonb_agg(to_jsonb(s) || jsonb_build_object(
   'people',coalesce((select jsonb_agg(jsonb_build_object('first_name',r.first_name,'last_name',r.last_name) order by r.last_name,r.first_name)
    from public.fc_registrations r where r.shift_id=s.id),'[]'::jsonb),
   'past',s.starts_at<=now()) order by s.starts_at,s.title)
 from public.fc_shifts s where s.event_id=e.id),'[]'::jsonb));
end $$;

create function public.fc_admin_events() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform public.fc_require_admin();
 return coalesce((select jsonb_agg(to_jsonb(e) || jsonb_build_object('shifts',coalesce(
  (select jsonb_agg(to_jsonb(s) || jsonb_build_object('people',coalesce(
   (select jsonb_agg(to_jsonb(r) order by r.last_name,r.first_name) from public.fc_registrations r where r.shift_id=s.id),'[]'::jsonb))
   order by s.starts_at,s.title) from public.fc_shifts s where s.event_id=e.id),'[]'::jsonb))
  order by e.starts_on desc,e.created_at desc) from public.fc_events e),'[]'::jsonb);
end $$;

-- Ein globaler Transaktions-Lock serialisiert Buchungen und Admin-Änderungen.
-- Dadurch sind Kapazitätsprüfung und Überschneidungsprüfung atomar.
create function public.fc_save_event(p_id uuid,p_title text,p_location text,p_description text,p_starts date,p_ends date,p_deadline timestamptz,p_published boolean)
returns uuid language plpgsql security definer set search_path='' as $$
declare v_id uuid;
begin
 perform public.fc_require_admin();
 perform pg_advisory_xact_lock(710023);
 if p_id is null then
   insert into public.fc_events(title,location,description,starts_on,ends_on,deadline,published)
   values(trim(p_title),trim(p_location),p_description,p_starts,p_ends,p_deadline,p_published) returning id into v_id;
 else
   if exists(select 1 from public.fc_shifts where event_id=p_id and
    ((starts_at at time zone 'Europe/Zurich')::date<p_starts or (ends_at at time zone 'Europe/Zurich')::date>p_ends)) then
     raise exception 'Die vorhandenen Schichten müssen innerhalb des Eventzeitraums liegen.';
   end if;
   update public.fc_events set title=trim(p_title),location=trim(p_location),description=p_description,starts_on=p_starts,ends_on=p_ends,deadline=p_deadline,published=p_published where id=p_id returning id into v_id;
   if not found then raise exception 'Event nicht gefunden.'; end if;
 end if;
 return v_id;
end $$;

create function public.fc_save_shift(p_id uuid,p_event uuid,p_title text,p_notes text,p_start timestamptz,p_end timestamptz,p_capacity integer)
returns uuid language plpgsql security definer set search_path='' as $$
declare e public.fc_events; s public.fc_shifts; v_count integer; v_id uuid;
begin
 perform public.fc_require_admin();
 perform pg_advisory_xact_lock(710023);
 select * into e from public.fc_events where id=p_event;
 if not found then raise exception 'Event nicht gefunden.'; end if;
 if (p_start at time zone 'Europe/Zurich')::date<e.starts_on or (p_end at time zone 'Europe/Zurich')::date>e.ends_on then
  raise exception 'Schicht muss innerhalb des Eventzeitraums liegen.';
 end if;
 if p_id is null then
  insert into public.fc_shifts(event_id,title,notes,starts_at,ends_at,capacity) values(p_event,trim(p_title),p_notes,p_start,p_end,p_capacity) returning id into v_id;
 else
  select * into s from public.fc_shifts where id=p_id and event_id=p_event;
  if not found then raise exception 'Schicht nicht gefunden.'; end if;
  select count(*) into v_count from public.fc_registrations where shift_id=p_id;
  if v_count>p_capacity then raise exception 'Kapazität darf nicht kleiner als die Zahl der Anmeldungen sein.'; end if;
  if v_count>0 and (s.starts_at<>p_start or s.ends_at<>p_end) then
   raise exception 'Bei angemeldeten Helfern ist die Schichtzeit gesperrt. Bitte zuerst Helfer kontaktieren und abmelden.';
  end if;
  update public.fc_shifts set title=trim(p_title),notes=p_notes,starts_at=p_start,ends_at=p_end,capacity=p_capacity where id=p_id returning id into v_id;
 end if;
 return v_id;
end $$;

create function public.fc_register(p_event uuid,p_shifts uuid[],p_first text,p_last text,p_phone text,p_admin boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $$
declare e public.fc_events; s public.fc_shifts; v_phone text; v_total int; v_ids uuid[];
begin
 if p_admin then perform public.fc_require_admin(); end if;
 perform pg_advisory_xact_lock(710023);
 select * into e from public.fc_events where id=p_event;
 if not found or (not p_admin and not e.published) then raise exception 'Event nicht verfügbar.'; end if;
 if not p_admin and e.deadline is not null and e.deadline<=now() then raise exception 'Die Anmeldefrist ist abgelaufen.'; end if;
 if p_first is null or length(trim(p_first)) not between 1 and 80 or p_last is null or length(trim(p_last)) not between 1 and 80 then
  raise exception 'Bitte Vor- und Nachnamen eingeben.';
 end if;
 v_phone:=regexp_replace(coalesce(p_phone,''),'[[:space:]().-]','','g');
 if left(v_phone,2)='00' then v_phone:='+'||substring(v_phone from 3);
 elsif left(v_phone,1)='0' then v_phone:='+41'||substring(v_phone from 2); end if;
 if v_phone !~ '^\+[1-9][0-9]{7,14}$' then raise exception 'Bitte eine gültige Telefonnummer eingeben.'; end if;
 select array_agg(distinct x) into v_ids from unnest(p_shifts) x;
 if coalesce(cardinality(v_ids),0) not between 1 and 50 or array_position(v_ids,null) is not null then raise exception 'Bitte 1 bis 50 Schichten auswählen.'; end if;
 select count(*) into v_total from public.fc_shifts where id=any(v_ids) and event_id=p_event;
 if v_total<>cardinality(v_ids) then raise exception 'Eine Schicht ist nicht verfügbar.'; end if;
 for s in select * from public.fc_shifts where id=any(v_ids) loop
  if not p_admin and s.starts_at<=now() then raise exception 'Eine Schicht hat bereits begonnen.'; end if;
  if (select count(*) from public.fc_registrations where shift_id=s.id)>=s.capacity then raise exception 'Eine Schicht ist bereits voll. Bitte Auswahl aktualisieren.'; end if;
  if exists(select 1 from public.fc_shifts t where t.id=any(v_ids) and t.id<>s.id and t.starts_at<s.ends_at and t.ends_at>s.starts_at) then raise exception 'Die gewählten Schichten überschneiden sich.'; end if;
  if exists(select 1 from public.fc_registrations r join public.fc_shifts t on t.id=r.shift_id where r.phone=v_phone and t.starts_at<s.ends_at and t.ends_at>s.starts_at) then raise exception 'Für diese Telefonnummer besteht bereits eine zeitlich überschneidende Anmeldung.'; end if;
 end loop;
 insert into public.fc_registrations(shift_id,first_name,last_name,phone) select x,trim(p_first),trim(p_last),v_phone from unnest(v_ids) x;
 return jsonb_build_object('title',e.title,'location',e.location,'description',e.description,
 'shifts',(select jsonb_agg(to_jsonb(s2) order by starts_at) from public.fc_shifts s2 where id=any(v_ids)));
end $$;

create function public.fc_delete(p_kind text,p_id uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 perform public.fc_require_admin();
 perform pg_advisory_xact_lock(710023);
 case p_kind
 when 'registration' then delete from public.fc_registrations where id=p_id;
 when 'shift' then
  if exists(select 1 from public.fc_registrations where shift_id=p_id) then raise exception 'Bitte zuerst die Helfer dieser Schicht abmelden.'; end if;
  delete from public.fc_shifts where id=p_id;
 when 'event' then delete from public.fc_events where id=p_id;
 else raise exception 'Ungültige Aktion.';
 end case;
end $$;

revoke execute on function public.fc_require_admin() from public,anon,authenticated;
revoke execute on function public.fc_is_admin() from public,anon,authenticated;
revoke execute on function public.fc_admin_events() from public,anon,authenticated;
revoke execute on function public.fc_save_event(uuid,text,text,text,date,date,timestamptz,boolean) from public,anon,authenticated;
revoke execute on function public.fc_save_shift(uuid,uuid,text,text,timestamptz,timestamptz,integer) from public,anon,authenticated;
revoke execute on function public.fc_delete(text,uuid) from public,anon,authenticated;
revoke execute on function public.fc_public_event(uuid) from public,anon,authenticated;
revoke execute on function public.fc_register(uuid,uuid[],text,text,text,boolean) from public,anon,authenticated;
grant execute on function public.fc_is_admin(),public.fc_admin_events(),public.fc_save_event(uuid,text,text,text,date,date,timestamptz,boolean),public.fc_save_shift(uuid,uuid,text,text,timestamptz,timestamptz,integer),public.fc_delete(text,uuid) to authenticated;
grant execute on function public.fc_public_event(uuid),public.fc_register(uuid,uuid[],text,text,text,boolean) to anon,authenticated;
commit;
