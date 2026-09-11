-- Servis Yönetim Sistemi — Faz 0: temel şema + Row Level Security
-- Çok-kiracılı (multi-tenant) izolasyon: her tablo company_id üzerinden filtrelenir.

create extension if not exists pgcrypto;

-- Yardımcı fonksiyonlar (RLS politikalarının içinde kullanılır) "private" şemasında
-- tutulur ki PostgREST tarafından otomatik API endpoint'i olarak dışa açılmasınlar.
create schema if not exists private;

-- =========================================================
-- TABLOLAR
-- =========================================================

create table public.companies (
  id           uuid primary key default gen_random_uuid(),
  name         text not null,
  contact_info text,
  plan         text not null default 'free',
  created_at   timestamptz not null default now()
);

create table public.app_users (
  id            uuid primary key default gen_random_uuid(),
  auth_user_id  uuid not null unique references auth.users (id) on delete cascade,
  company_id    uuid not null references public.companies (id) on delete cascade,
  role          text not null check (role in ('admin', 'driver')),
  full_name     text not null,
  phone         text,
  created_at    timestamptz not null default now()
);

create index app_users_company_id_idx on public.app_users (company_id);

create table public.students (
  id             uuid primary key default gen_random_uuid(),
  company_id     uuid not null references public.companies (id) on delete cascade,
  full_name      text not null,
  address_text   text,
  lat            double precision,
  lng            double precision,
  guardian_phone text,
  note           text,
  created_at     timestamptz not null default now()
);

create index students_company_id_idx on public.students (company_id);

create table public.routes (
  id           uuid primary key default gen_random_uuid(),
  company_id   uuid not null references public.companies (id) on delete cascade,
  name         text not null,
  -- 1=Pazartesi ... 5=Cuma
  day_of_week  smallint not null check (day_of_week between 1 and 7),
  driver_id    uuid references public.app_users (id) on delete set null,
  created_at   timestamptz not null default now()
);

create index routes_company_id_idx on public.routes (company_id);
create index routes_driver_id_idx on public.routes (driver_id);

create table public.route_stops (
  id           uuid primary key default gen_random_uuid(),
  route_id     uuid not null references public.routes (id) on delete cascade,
  student_id   uuid not null references public.students (id) on delete cascade,
  sequence_no  integer not null,
  created_at   timestamptz not null default now(),
  unique (route_id, sequence_no)
);

create index route_stops_route_id_idx on public.route_stops (route_id);
create index route_stops_student_id_idx on public.route_stops (student_id);

create table public.attendance_logs (
  id             uuid primary key default gen_random_uuid(),
  route_stop_id  uuid not null references public.route_stops (id) on delete cascade,
  date           date not null default current_date,
  status         text not null check (status in ('picked_up', 'not_picked_up', 'absent')),
  "timestamp"    timestamptz not null default now()
);

create index attendance_logs_route_stop_id_idx on public.attendance_logs (route_stop_id);
create index attendance_logs_date_idx on public.attendance_logs (date);

-- =========================================================
-- YARDIMCI FONKSİYONLAR (RLS için)
-- =========================================================
-- security definer olarak tanımlanır ki app_users üzerindeki RLS politikasını
-- değerlendirirken sonsuz döngüye girmesin (tablo sahibi rolüyle çalışır).

create or replace function private.current_company_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select company_id from public.app_users where auth_user_id = auth.uid()
$$;

create or replace function private.current_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select role from public.app_users where auth_user_id = auth.uid()
$$;

create or replace function private.current_app_user_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select id from public.app_users where auth_user_id = auth.uid()
$$;

-- =========================================================
-- RLS AKTİVASYONU
-- =========================================================

alter table public.companies enable row level security;
alter table public.app_users enable row level security;
alter table public.students enable row level security;
alter table public.routes enable row level security;
alter table public.route_stops enable row level security;
alter table public.attendance_logs enable row level security;

-- =========================================================
-- POLİTİKALAR: companies
-- =========================================================

create policy "companies_select_own"
  on public.companies for select
  using (id = private.current_company_id());

create policy "companies_update_own_admin"
  on public.companies for update
  using (id = private.current_company_id() and private.current_role() = 'admin')
  with check (id = private.current_company_id() and private.current_role() = 'admin');

-- Not: companies INSERT/DELETE için politika eklenmedi -> istemci tarafından
-- yapılamaz. Firma oluşturma service_role (server-side) ile yapılmalı.

-- =========================================================
-- POLİTİKALAR: app_users
-- =========================================================

create policy "app_users_select_own_company"
  on public.app_users for select
  using (company_id = private.current_company_id());

create policy "app_users_insert_admin"
  on public.app_users for insert
  with check (
    company_id = private.current_company_id()
    and private.current_role() = 'admin'
  );

create policy "app_users_update_admin"
  on public.app_users for update
  using (company_id = private.current_company_id() and private.current_role() = 'admin')
  with check (company_id = private.current_company_id() and private.current_role() = 'admin');

create policy "app_users_delete_admin"
  on public.app_users for delete
  using (company_id = private.current_company_id() and private.current_role() = 'admin');

-- =========================================================
-- POLİTİKALAR: students
-- =========================================================

create policy "students_select_own_company"
  on public.students for select
  using (company_id = private.current_company_id());

create policy "students_insert_admin"
  on public.students for insert
  with check (
    company_id = private.current_company_id()
    and private.current_role() = 'admin'
  );

create policy "students_update_admin"
  on public.students for update
  using (company_id = private.current_company_id() and private.current_role() = 'admin')
  with check (company_id = private.current_company_id() and private.current_role() = 'admin');

create policy "students_delete_admin"
  on public.students for delete
  using (company_id = private.current_company_id() and private.current_role() = 'admin');

-- =========================================================
-- POLİTİKALAR: routes
-- Admin: firmasındaki tüm rotaları görür/yönetir.
-- Şoför: sadece kendisine atanmış rotaları görür (salt okunur).
-- =========================================================

create policy "routes_select_admin"
  on public.routes for select
  using (
    company_id = private.current_company_id()
    and private.current_role() = 'admin'
  );

create policy "routes_select_driver_own"
  on public.routes for select
  using (
    company_id = private.current_company_id()
    and private.current_role() = 'driver'
    and driver_id = private.current_app_user_id()
  );

create policy "routes_insert_admin"
  on public.routes for insert
  with check (
    company_id = private.current_company_id()
    and private.current_role() = 'admin'
  );

create policy "routes_update_admin"
  on public.routes for update
  using (company_id = private.current_company_id() and private.current_role() = 'admin')
  with check (company_id = private.current_company_id() and private.current_role() = 'admin');

create policy "routes_delete_admin"
  on public.routes for delete
  using (company_id = private.current_company_id() and private.current_role() = 'admin');

-- =========================================================
-- POLİTİKALAR: route_stops
-- company_id doğrudan tabloda yok -> routes üzerinden join edilir.
-- =========================================================

create policy "route_stops_select_admin"
  on public.route_stops for select
  using (
    exists (
      select 1 from public.routes r
      where r.id = route_stops.route_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'admin'
    )
  );

create policy "route_stops_select_driver_own"
  on public.route_stops for select
  using (
    exists (
      select 1 from public.routes r
      where r.id = route_stops.route_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'driver'
        and r.driver_id = private.current_app_user_id()
    )
  );

create policy "route_stops_insert_admin"
  on public.route_stops for insert
  with check (
    exists (
      select 1 from public.routes r
      where r.id = route_stops.route_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'admin'
    )
  );

create policy "route_stops_update_admin"
  on public.route_stops for update
  using (
    exists (
      select 1 from public.routes r
      where r.id = route_stops.route_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'admin'
    )
  )
  with check (
    exists (
      select 1 from public.routes r
      where r.id = route_stops.route_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'admin'
    )
  );

create policy "route_stops_delete_admin"
  on public.route_stops for delete
  using (
    exists (
      select 1 from public.routes r
      where r.id = route_stops.route_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'admin'
    )
  );

-- =========================================================
-- POLİTİKALAR: attendance_logs
-- Admin: firmasının tüm devamsızlık kayıtlarını görür (raporlama).
-- Şoför: sadece kendi rotasındaki durakların kayıtlarını görür/oluşturur/günceller
-- (yoklama alma akışı için).
-- =========================================================

create policy "attendance_logs_select_admin"
  on public.attendance_logs for select
  using (
    exists (
      select 1 from public.route_stops rs
      join public.routes r on r.id = rs.route_id
      where rs.id = attendance_logs.route_stop_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'admin'
    )
  );

create policy "attendance_logs_select_driver_own"
  on public.attendance_logs for select
  using (
    exists (
      select 1 from public.route_stops rs
      join public.routes r on r.id = rs.route_id
      where rs.id = attendance_logs.route_stop_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'driver'
        and r.driver_id = private.current_app_user_id()
    )
  );

create policy "attendance_logs_insert_driver_own"
  on public.attendance_logs for insert
  with check (
    exists (
      select 1 from public.route_stops rs
      join public.routes r on r.id = rs.route_id
      where rs.id = attendance_logs.route_stop_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'driver'
        and r.driver_id = private.current_app_user_id()
    )
  );

create policy "attendance_logs_update_driver_own"
  on public.attendance_logs for update
  using (
    exists (
      select 1 from public.route_stops rs
      join public.routes r on r.id = rs.route_id
      where rs.id = attendance_logs.route_stop_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'driver'
        and r.driver_id = private.current_app_user_id()
    )
  )
  with check (
    exists (
      select 1 from public.route_stops rs
      join public.routes r on r.id = rs.route_id
      where rs.id = attendance_logs.route_stop_id
        and r.company_id = private.current_company_id()
        and private.current_role() = 'driver'
        and r.driver_id = private.current_app_user_id()
    )
  );
