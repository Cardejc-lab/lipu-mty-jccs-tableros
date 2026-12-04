-- Aplicada en Supabase el 2026-12-04. Tarjetas del portal por rol.
-- Para dar acceso a un tablero nuevo:  insert into portal_tableros_roles (tablero, rol) values ('score-adas','admin'), ...;
-- Para quitarlo a un rol:              update portal_tableros_roles set activo=false where tablero='x' and rol='y';
create table if not exists public.portal_tableros_roles (
  tablero text not null,
  rol text not null check (rol in ('admin','area','direccion','coordinador','jefe','consulta')),
  activo boolean not null default true,
  primary key (tablero, rol)
);
alter table public.portal_tableros_roles enable row level security;
revoke all on public.portal_tableros_roles from anon, authenticated;
create or replace function public.portal_mis_tableros() returns setof text
language sql stable security definer set search_path = public as $$
  select tablero from public.portal_tableros_roles where rol = public.exp_rol() and activo
$$;
revoke all on function public.portal_mis_tableros() from public, anon;
grant execute on function public.portal_mis_tableros() to authenticated;
