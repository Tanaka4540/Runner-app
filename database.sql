-- RUNNER database foundation for Supabase (PostgreSQL)
-- Run this in Supabase SQL Editor. Review policies before public launch.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  country_code text check (country_code in ('ZA','ZW','UK')),
  phone text,
  account_role text check (account_role in ('customer','runner','admin')) default 'customer',
  created_at timestamptz not null default now()
);

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.job_requests (
  id uuid primary key default gen_random_uuid(),
  customer_user_id uuid references auth.users(id) on delete set null,
  customer_name text not null,
  customer_phone text not null,
  country_code text not null check (country_code in ('ZA','ZW','UK')),
  city text not null,
  area text not null,
  address text not null,
  service_type text not null,
  requested_when text not null,
  details text not null,
  customer_budget numeric(12,2) not null check (customer_budget > 0),
  currency_code text not null check (currency_code in ('ZAR','USD','GBP')),
  status text not null default 'pending'
    check (status in ('pending','accepted','in_progress','done_waiting_approval','completed','cancelled','disputed','refunded')),
  assigned_runner_id uuid references auth.users(id) on delete set null,
  agreed_total numeric(12,2),
  commission_rate numeric(5,2) not null default 25 check (commission_rate between 0 and 100),
  payment_status text not null default 'not_confirmed'
    check (payment_status in ('not_confirmed','customer_paid_owner','runner_due','runner_paid','refunded')),
  admin_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.runner_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  full_name text not null,
  phone text not null,
  country_code text not null check (country_code in ('ZA','ZW','UK')),
  city text not null,
  area text not null,
  skills text not null,
  transport text not null,
  expected_hourly_rate numeric(12,2),
  currency_code text not null check (currency_code in ('ZAR','USD','GBP')),
  verification_status text not null default 'pending'
    check (verification_status in ('pending','verified','rejected','banned')),
  admin_notes text,
  created_at timestamptz not null default now()
);

create table if not exists public.job_proofs (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null references public.job_requests(id) on delete cascade,
  runner_user_id uuid references auth.users(id) on delete set null,
  storage_path text not null,
  media_type text not null check (media_type in ('photo','video')),
  caption text,
  created_at timestamptz not null default now()
);

create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null unique references public.job_requests(id) on delete cascade,
  customer_user_id uuid references auth.users(id) on delete set null,
  runner_user_id uuid references auth.users(id) on delete set null,
  stars int not null check (stars between 1 and 5),
  comment text,
  created_at timestamptz not null default now()
);

create table if not exists public.admin_settings (
  setting_key text primary key,
  setting_value jsonb not null,
  updated_at timestamptz not null default now()
);

insert into public.admin_settings(setting_key,setting_value)
values
 ('commission_rate','25'::jsonb),
 ('minimum_job_prices','{"ZA":100,"ZW":5,"UK":10}'::jsonb),
 ('owner_whatsapp','"27622449759"'::jsonb)
on conflict (setting_key) do nothing;

create or replace function public.is_runner_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists(select 1 from public.admin_users where user_id = auth.uid());
$$;

alter table public.profiles enable row level security;
alter table public.admin_users enable row level security;
alter table public.job_requests enable row level security;
alter table public.runner_applications enable row level security;
alter table public.job_proofs enable row level security;
alter table public.reviews enable row level security;
alter table public.admin_settings enable row level security;

-- Admins can manage everything. Regular users cannot read other people's contact details.
create policy "profiles own or admin read" on public.profiles
for select to authenticated using (id = auth.uid() or public.is_runner_admin());
create policy "profiles own insert" on public.profiles
for insert to authenticated with check (id = auth.uid() and not public.is_runner_admin());
create policy "profiles own update" on public.profiles
for update to authenticated using (id = auth.uid() or public.is_runner_admin())
with check (id = auth.uid() or public.is_runner_admin());

create policy "admin users visible to self or admin" on public.admin_users
for select to authenticated using (user_id = auth.uid() or public.is_runner_admin());

-- Requests submitted from the public website can be inserted without an account.
-- Only the authenticated owner/admin role can read or update requests.
create policy "public can submit job request" on public.job_requests
for insert to anon, authenticated with check (status = 'pending' and assigned_runner_id is null and payment_status = 'not_confirmed');
create policy "admin read jobs" on public.job_requests
for select to authenticated using (public.is_runner_admin());
create policy "admin update jobs" on public.job_requests
for update to authenticated using (public.is_runner_admin()) with check (public.is_runner_admin());

create policy "public can submit runner application" on public.runner_applications
for insert to anon, authenticated with check (verification_status = 'pending');
create policy "admin read runner applications" on public.runner_applications
for select to authenticated using (public.is_runner_admin());
create policy "admin update runner applications" on public.runner_applications
for update to authenticated using (public.is_runner_admin()) with check (public.is_runner_admin());

create policy "admin manage proofs" on public.job_proofs
for all to authenticated using (public.is_runner_admin()) with check (public.is_runner_admin());
create policy "admin manage reviews" on public.reviews
for all to authenticated using (public.is_runner_admin()) with check (public.is_runner_admin());
create policy "admin manage settings" on public.admin_settings
for all to authenticated using (public.is_runner_admin()) with check (public.is_runner_admin());

-- IMPORTANT: Add the owner's auth user to admin_users manually after signup:
-- insert into public.admin_users(user_id)
-- select id from auth.users where email = 'YOUR_OWNER_EMAIL';
