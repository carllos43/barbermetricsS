-- ============================================================
-- BarberMetrics — Supabase Schema
-- Compatível com os models Flutter existentes
-- ============================================================

-- Extensão para geração de UUIDs
create extension if not exists "pgcrypto";

-- ============================================================
-- TABELA: settings
-- Mapeamento direto com BarberSettings.toMap()
-- ============================================================
create table if not exists public.settings (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default '00000000-0000-0000-0000-000000000001', -- usuário fixo (sem auth por ora)
  barber_name           text        not null default 'Carlos Silva',
  commission_percent    numeric     not null default 60,
  working_hours_per_day integer     not null default 10,
  working_days_per_month integer    not null default 26,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  unique (user_id)
);

-- ============================================================
-- TABELA: services
-- Mapeamento com ServiceModel.toMap()
-- ============================================================
create table if not exists public.services (
  id                   text        primary key,  -- 's1', 's_<timestamp>', etc
  user_id              uuid        not null default '00000000-0000-0000-0000-000000000001',
  name                 text        not null,
  price                numeric     not null,
  avg_duration_minutes integer     not null,
  type                 text        not null check (type in ('corte','corteBarba','sobrancelha','alisamento','custom')),
  created_at           timestamptz not null default now()
);

-- ============================================================
-- TABELA: expenses
-- Mapeamento com ExpenseModel.toMap()
-- ============================================================
create table if not exists public.expenses (
  id         text        primary key,  -- 'e1', 'e_<timestamp>', etc
  user_id    uuid        not null default '00000000-0000-0000-0000-000000000001',
  name       text        not null,
  value      numeric     not null,
  due_day    integer     not null check (due_day between 1 and 31),
  created_at timestamptz not null default now()
);

-- ============================================================
-- TABELA: appointments
-- Mapeamento com AppointmentModel.toMap()
-- service é desnormalizado como JSONB (igual ao Flutter)
-- start_time_ms e end_time_ms em milliseconds (igual ao Flutter)
-- ============================================================
create table if not exists public.appointments (
  id                  text        primary key,  -- 'a1', 'a_<timestamp>', etc
  user_id             uuid        not null default '00000000-0000-0000-0000-000000000001',
  start_time_ms       bigint      not null,
  end_time_ms         bigint      not null,
  service             jsonb       not null,     -- ServiceModel.toMap() completo
  value               numeric     not null,
  commission_percent  numeric     not null,
  is_edited           boolean     not null default false,
  created_at          timestamptz not null default now()
);

-- Índice para queries por data (filtro no relatório diário)
create index if not exists idx_appointments_user_start
  on public.appointments (user_id, start_time_ms);

-- ============================================================
-- FUNCTION: atualizar updated_at automaticamente em settings
-- ============================================================
create or replace function public.handle_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger trg_settings_updated_at
  before update on public.settings
  for each row execute procedure public.handle_updated_at();

-- ============================================================
-- ROW LEVEL SECURITY (RLS)
-- Por ora: sem autenticação, user_id fixo.
-- Políticas permissivas para o user_id padrão.
-- Quando auth for implementado, substituir 'true' por:
--   auth.uid() = user_id
-- ============================================================

alter table public.settings    enable row level security;
alter table public.services    enable row level security;
alter table public.expenses    enable row level security;
alter table public.appointments enable row level security;

-- settings
create policy "allow_all_settings"    on public.settings    for all using (true) with check (true);

-- services
create policy "allow_all_services"    on public.services    for all using (true) with check (true);

-- expenses
create policy "allow_all_expenses"    on public.expenses    for all using (true) with check (true);

-- appointments
create policy "allow_all_appointments" on public.appointments for all using (true) with check (true);

-- ============================================================
-- DADOS INICIAIS (seeds opcionais)
-- Descomente para popular ao criar o banco
-- ============================================================

-- insert into public.settings (barber_name, commission_percent, working_hours_per_day, working_days_per_month)
-- values ('Carlos Silva', 60, 10, 26)
-- on conflict (user_id) do nothing;

-- insert into public.services (id, name, price, avg_duration_minutes, type) values
--   ('s1', 'Corte',        35, 20, 'corte'),
--   ('s2', 'Corte + Barba',55, 35, 'corteBarba'),
--   ('s3', 'Sobrancelha',  15, 10, 'sobrancelha'),
--   ('s4', 'Alisamento',   80, 50, 'alisamento')
-- on conflict (id) do nothing;

-- insert into public.expenses (id, name, value, due_day) values
--   ('e1', 'Aluguel da Cadeira', 800, 5),
--   ('e2', 'Produtos/Insumos',   300, 10),
--   ('e3', 'Internet',            80, 15)
-- on conflict (id) do nothing;
