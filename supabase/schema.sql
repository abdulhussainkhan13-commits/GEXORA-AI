-- GEXORA AI cloud database foundation (Supabase / PostgreSQL)
create extension if not exists pgcrypto;
create table if not exists public.organizations (
 id uuid primary key default gen_random_uuid(), name text not null,
 default_currency text not null default 'INR', created_at timestamptz not null default now()
);
create table if not exists public.organization_members (
 organization_id uuid not null references public.organizations(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 role text not null default 'owner' check (role in ('owner','admin','accountant','viewer')),
 created_at timestamptz not null default now(), primary key (organization_id,user_id)
);
create table if not exists public.transactions (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 transaction_type text not null check (transaction_type in ('income','expense')),
 transaction_date date not null, category text not null,
 amount numeric(18,2) not null check (amount > 0), description text, reference text,
 created_by uuid not null default auth.uid() references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.invoices (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 invoice_number text not null, invoice_date date not null, due_date date not null,
 customer_name text not null, customer_email text, description text,
 quantity numeric(18,3) not null default 1 check (quantity > 0),
 unit_price numeric(18,2) not null default 0 check (unit_price >= 0),
 tax_percent numeric(7,3) not null default 0 check (tax_percent between 0 and 100),
 status text not null default 'Pending' check (status in ('Pending','Paid','Overdue','Cancelled')),
 notes text, created_by uuid not null default auth.uid() references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique (organization_id,invoice_number)
);
create table if not exists public.module_records (
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 module_key text not null check (module_key in ('ledger','receivables','payables','bankrec','realtime','close','revenue','entities','integrations','saas','audit','workflow','anomaly','prepaids','contracts','flux','jeautomation','araging','approvals','cashflow')),
 record_data jsonb not null default '{}'::jsonb,
 created_by uuid not null default auth.uid() references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.subscription_accounts (
 organization_id uuid primary key references public.organizations(id) on delete cascade,
 plan_code text not null default 'free_trial' check (plan_code in ('free_trial','premium')),
 status text not null default 'trial' check (status in ('trial','active','past_due','cancelled','expired')),
 trial_ends_at timestamptz, billing_customer_ref text, billing_subscription_ref text,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create or replace function public.is_org_member(target_org uuid)
returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.organization_members m where m.organization_id=target_org and m.user_id=auth.uid());
$$;
alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.transactions enable row level security;
alter table public.invoices enable row level security;
alter table public.module_records enable row level security;
alter table public.subscription_accounts enable row level security;
create policy "members can view their organizations" on public.organizations for select using (public.is_org_member(id));
create policy "authenticated users can create organizations" on public.organizations for insert to authenticated with check (true);
create policy "members can view memberships" on public.organization_members for select using (public.is_org_member(organization_id));
create policy "users can join only as themselves" on public.organization_members for insert to authenticated with check (user_id=auth.uid());
create policy "org members manage transactions" on public.transactions for all using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "org members manage invoices" on public.invoices for all using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "org members manage module records" on public.module_records for all using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "org members view subscription" on public.subscription_accounts for select using (public.is_org_member(organization_id));
create index if not exists transactions_org_date_idx on public.transactions(organization_id,transaction_date desc);
create index if not exists invoices_org_due_idx on public.invoices(organization_id,due_date);
create index if not exists module_records_org_key_idx on public.module_records(organization_id,module_key);
