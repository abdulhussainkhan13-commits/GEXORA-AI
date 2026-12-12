-- GEXORA AI cloud database foundation (Supabase / PostgreSQL)
-- Run in Supabase SQL Editor only after creating a project.
-- Row Level Security is enabled on every tenant-owned table.

create extension if not exists pgcrypto;

create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  default_currency char(3) not null default 'INR',
  created_at timestamptz not null default now()
);

create table if not exists public.organization_members (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'owner' check (role in ('owner','admin','accountant','viewer')),
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

create table if not exists public.transactions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  created_by uuid not null default auth.uid() references auth.users(id),
  transaction_date date not null,
  type text not null check (type in ('income','expense')),
  category text not null,
  amount numeric(18,2) not null check (amount > 0),
  currency char(3) not null default 'INR',
  description text,
  reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.invoices (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  created_by uuid not null default auth.uid() references auth.users(id),
  invoice_number text not null,
  invoice_date date not null,
  due_date date not null,
  customer_name text not null,
  customer_email text,
  description text not null,
  quantity numeric(18,3) not null default 1 check (quantity > 0),
  unit_price numeric(18,2) not null check (unit_price >= 0),
  tax_percent numeric(7,4) not null default 0 check (tax_percent between 0 and 100),
  currency char(3) not null default 'INR',
  status text not null default 'Pending' check (status in ('Pending','Paid','Overdue','Cancelled')),
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, invoice_number),
  check (due_date >= invoice_date)
);

create table if not exists public.audit_events (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  actor_id uuid default auth.uid() references auth.users(id),
  event_type text not null,
  entity_type text not null,
  entity_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists transactions_org_date_idx on public.transactions(organization_id, transaction_date desc);
create index if not exists invoices_org_due_idx on public.invoices(organization_id, due_date);
create index if not exists audit_events_org_created_idx on public.audit_events(organization_id, created_at desc);

create or replace function public.is_org_member(target_org uuid)
returns boolean language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.organization_members m
    where m.organization_id = target_org and m.user_id = auth.uid()
  );
$$;

alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.transactions enable row level security;
alter table public.invoices enable row level security;
alter table public.audit_events enable row level security;

drop policy if exists "members can view their organizations" on public.organizations;
create policy "members can view their organizations" on public.organizations
for select to authenticated using (public.is_org_member(id));

drop policy if exists "members can view organization membership" on public.organization_members;
create policy "members can view organization membership" on public.organization_members
for select to authenticated using (public.is_org_member(organization_id));

drop policy if exists "members manage transactions" on public.transactions;
create policy "members manage transactions" on public.transactions
for all to authenticated
using (public.is_org_member(organization_id))
with check (public.is_org_member(organization_id) and created_by = auth.uid());

drop policy if exists "members manage invoices" on public.invoices;
create policy "members manage invoices" on public.invoices
for all to authenticated
using (public.is_org_member(organization_id))
with check (public.is_org_member(organization_id) and created_by = auth.uid());

drop policy if exists "members view audit events" on public.audit_events;
create policy "members view audit events" on public.audit_events
for select to authenticated using (public.is_org_member(organization_id));

-- Organization creation and first-owner membership must be performed by a trusted
-- server-side onboarding function using the service role key. Never expose that key
-- in browser code. No public policies are intentionally created.
