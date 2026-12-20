-- Safe compatibility migration for the existing Runner database.
-- Does not drop tables, delete records, or change the admin allow-list.

-- Fields expected by the Runner V2 owner dashboard.
alter table public.job_requests
  add column if not exists service_type text,
  add column if not exists customer_phone text,
  add column if not exists country_code text,
  add column if not exists details text,
  add column if not exists customer_budget numeric(12,2),
  add column if not exists currency_code text,
  add column if not exists updated_at timestamptz default now();

update public.job_requests
set service_type = coalesce(service_type, category),
    customer_phone = coalesce(customer_phone, customer_whatsapp),
    country_code = coalesce(country_code, case country
      when 'South Africa' then 'ZA'
      when 'Zimbabwe' then 'ZW'
      when 'UK' then 'UK' end),
    details = coalesce(details, instructions),
    customer_budget = coalesce(customer_budget, budget),
    currency_code = coalesce(currency_code, currency),
    updated_at = coalesce(updated_at, created_at);

alter table public.runner_applications
  add column if not exists phone text,
  add column if not exists country_code text;

update public.runner_applications
set phone = coalesce(phone, whatsapp),
    country_code = coalesce(country_code, case country
      when 'South Africa' then 'ZA'
      when 'Zimbabwe' then 'ZW'
      when 'UK' then 'UK' end);

-- Keep the existing one-row admin_settings table (id=1).
-- The dashboard stores its commission setting in this row.
alter table public.admin_settings
  add column if not exists setting_key text,
  add column if not exists setting_value jsonb,
  add column if not exists updated_at timestamptz default now();

update public.admin_settings
set setting_key = coalesce(setting_key, 'commission_rate'),
    setting_value = coalesce(setting_value, to_jsonb(commission_percent)),
    updated_at = coalesce(updated_at, now())
where id = 1;

create unique index if not exists admin_settings_setting_key_unique
  on public.admin_settings(setting_key);

-- Additional settings live separately because admin_settings has a single-row id constraint.
create table if not exists public.runner_app_settings (
  setting_key text primary key,
  setting_value jsonb not null,
  updated_at timestamptz default now()
);
alter table public.runner_app_settings enable row level security;
drop policy if exists "Admins manage runner app settings" on public.runner_app_settings;
create policy "Admins manage runner app settings"
  on public.runner_app_settings for all to authenticated
  using (public.is_runner_admin())
  with check (public.is_runner_admin());
grant select, insert, update, delete on public.runner_app_settings to authenticated;

insert into public.runner_app_settings(setting_key, setting_value)
values ('minimum_job_prices', '{"ZA":100,"ZW":5,"UK":10}'::jsonb),
       ('owner_whatsapp', '"27622449759"'::jsonb)
on conflict (setting_key) do nothing;

-- Ensure the existing owner can read/update the commission row via the dashboard.
grant select, insert, update, delete on public.admin_settings to authenticated;
