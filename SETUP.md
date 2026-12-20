# Runner V2 — database + private admin foundation

## What this adds
- Supabase database schema for job requests, runner applications, profiles, proof records, reviews and admin settings.
- Row Level Security (RLS): public visitors can submit a request/application, but only the manually authorised admin account can read/manage them.
- Private owner dashboard with email/password login, job status updates, runner verification status updates and commission setting.
- Uses owner WhatsApp `+27 62 244 9759` as the contact configured in the first website prototype.

## Setup (do this before public launch)
1. Create a Supabase project at https://supabase.com.
2. Open SQL Editor and run `database.sql`.
3. In Authentication settings, create your owner account using your email and a strong password.
4. Copy the project URL and anon/public key from Project Settings → API.
5. Put those values into `config.js`. Never use the `service_role` key in website files.
6. In SQL Editor, authorise only your owner account (replace the email):
   ```sql
   insert into public.admin_users(user_id)
   select id from auth.users where email = 'YOUR_OWNER_EMAIL'
   on conflict do nothing;
   ```
7. Host the site over HTTPS. Keep `admin.html` linked only from a private bookmark; the real protection is database RLS and the admin allow-list, not hiding the URL.

## Important security / launch notes
- This is a setup-ready foundation, not a deployed or fully production-audited service.
- The current first-version public form sends users to WhatsApp. To store submissions in Supabase, wire the form submit handlers to insert into `job_requests` and `runner_applications` using the anon key, then open the WhatsApp handoff. The SQL policies permit only safe public inserts.
- Do not collect ID/passport images in this starter. Build a private storage bucket with strict per-user/admin policies and retention rules before collecting identity documents.
- Do not put sensitive ID documents, customer addresses or phone numbers into public storage.
- Admin dashboard currently provides request/application oversight. It is not a full customer/runner account portal, live tracking system, dispute-resolution system or payment ledger yet.
- Payments remain arranged manually through WhatsApp. Do not describe this as escrow or hold customer funds as escrow without a compliant provider and legal review in each country.
- Add CAPTCHA/rate limiting, server-side validation, backups, audit logs, privacy notices, terms, consent, incident response and country-specific compliance review before taking public customers.
