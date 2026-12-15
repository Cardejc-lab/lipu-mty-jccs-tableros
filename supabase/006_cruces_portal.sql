-- Cruces de ferrocarril en el portal (15-dic-2026).
-- Lectura de snap_cru_* para cruces/index.html. Todas exigen portal_puede('cruces') (rol o persona).
--  * cru_meta(): corte, ubicaciones y eventos por día (el tablero arma bloques de ~25 mil eventos por rango de días).
--  * cru_bloque(p_desde, p_hasta): eventos de [p_desde, p_hasta) con diccionarios locales por columna (ids 1..n en orden).
--  * cru_recorrido(p_unidad, p_dia): viajes de la unidad ese día (snap_desc_dmasviaje, solo los días que guarda Descansos).
-- Acceso inicial: solo rol admin. Para darlo a otros: insert into portal_tableros_roles (tablero, rol) values ('cruces','jefe');
--   o por persona: insert into portal_tableros_usuarios (tablero, correo) values ('cruces','correo@dominio.com');
-- Reversa: drop function cru_meta(); drop function cru_bloque(timestamp,timestamp); drop function cru_recorrido(text,date);
--          delete from portal_tableros_roles where tablero='cruces';

create or replace function public.cru_meta() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.portal_puede('cruces') then raise exception 'sin_acceso' using errcode = '42501'; end if;
  return jsonb_build_object(
    'n', (select count(*) from snap_cru_evento),
    'corte', (select to_jsonb(c) from snap_cru_corte c limit 1),
    'ubic', (select coalesce(jsonb_agg(jsonb_build_array(cruce_key, lat, lon)), '[]'::jsonb) from snap_cru_ubicacion),
    'dias', (select coalesce(jsonb_agg(jsonb_build_array(d, k) order by d), '[]'::jsonb)
               from (select fecha_hora::date d, count(*) k from snap_cru_evento group by 1) x));
end $$;

create or replace function public.cru_bloque(p_desde timestamp, p_hasta timestamp) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r jsonb;
begin
  if not public.portal_puede('cruces') then raise exception 'sin_acceso' using errcode = '42501'; end if;
  with pg as materialized (
    select fecha_hora, dur_seg, km, coalesce(unidad,'') uni, coalesce(nomina,'') nom, coalesce(operador,'') op, coalesce(planta,'') pl,
           coalesce(cruce,'') cr, coalesce(coordinador,'') co, coalesce(jefe,'') je, coalesce(gerente,'') ge
      from snap_cru_evento where fecha_hora >= p_desde and fecha_hora < p_hasta),
  q as (select (fecha_hora::date - date '2026-05-01') d, extract(epoch from fecha_hora::time)::int s, dur_seg, km,
          dense_rank() over (order by uni) a, dense_rank() over (order by nom) b, dense_rank() over (order by op) c, dense_rank() over (order by pl) e,
          dense_rank() over (order by cr) f, dense_rank() over (order by co) g, dense_rank() over (order by je) h, dense_rank() over (order by ge) i
        from pg)
  select jsonb_build_object(
    'uni', (select coalesce(jsonb_agg(v order by v), '[]') from (select distinct uni v from pg) x),
    'nom', (select coalesce(jsonb_agg(v order by v), '[]') from (select distinct nom v from pg) x),
    'op',  (select coalesce(jsonb_agg(v order by v), '[]') from (select distinct op v from pg) x),
    'pl',  (select coalesce(jsonb_agg(v order by v), '[]') from (select distinct pl v from pg) x),
    'cr',  (select coalesce(jsonb_agg(v order by v), '[]') from (select distinct cr v from pg) x),
    'co',  (select coalesce(jsonb_agg(v order by v), '[]') from (select distinct co v from pg) x),
    'je',  (select coalesce(jsonb_agg(v order by v), '[]') from (select distinct je v from pg) x),
    'ge',  (select coalesce(jsonb_agg(v order by v), '[]') from (select distinct ge v from pg) x),
    'r',   (select coalesce(jsonb_agg(jsonb_build_array(d, s, dur_seg, km, a, b, c, e, f, g, h, i)), '[]') from q))
  into r;
  return r;
end $$;

create or replace function public.cru_recorrido(p_unidad text, p_dia date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.portal_puede('cruces') then raise exception 'sin_acceso' using errcode = '42501'; end if;
  return (select coalesce(jsonb_agg(to_jsonb(t) order by t.ini), '[]'::jsonb) from (
    select distinct on (unidad, ini) fecha, unidad, nom, nombre, atrib, asumido, ini, fin, km, est,
           lat_ini, lon_ini, lat_fin, lon_fin, ubic_ini, ubic_fin, puntos
      from snap_desc_dmasviaje
     where unidad = p_unidad and fecha::text = p_dia::text
     order by unidad, ini) t);
end $$;

revoke all on function public.cru_meta() from public, anon;
revoke all on function public.cru_bloque(timestamp, timestamp) from public, anon;
revoke all on function public.cru_recorrido(text, date) from public, anon;
grant execute on function public.cru_meta() to authenticated;
grant execute on function public.cru_bloque(timestamp, timestamp) to authenticated;
grant execute on function public.cru_recorrido(text, date) to authenticated;

insert into public.portal_tableros_roles (tablero, rol) values ('cruces', 'admin') on conflict do nothing;
