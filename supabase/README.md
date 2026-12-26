# Supabase setup for PhotoVerse

This folder contains the first database migration for the PhotoVerse all-in-one platform.

## What this migration creates
- Profiles linked to Supabase Auth users
- Creator photo records and moderation state
- Collections and collection membership
- Follows, likes and comments
- Licensing marketplace listings
- Orders and license records
- User-submitted reports
- A private media bucket with per-user upload/read/update/delete policies
- Row Level Security (RLS) policies for the tables

## Apply it
1. Create a Supabase project in the region and legal jurisdiction appropriate for the business.
2. Open the project's SQL Editor.
3. Review `migrations/0001_initial_schema.sql`, then run it.
4. In Supabase Authentication settings, configure allowed redirect URLs and email verification before enabling public signups.
5. Keep the project service-role key private. Never place it in the browser, in this repository, or in GitHub Pages.
6. Configure backups, abuse monitoring, upload limits and a moderation workflow before accepting public uploads.

## Important limitations
- This migration is a schema foundation, not a deployed or tested production backend. It has not been run against your Supabase project.
- No Supabase project URL or API key has been supplied, so the current website is not connected to this database yet.
- Orders and licenses intentionally have no browser write policies. A trusted server must validate payment-provider webhooks before creating paid orders and issuing licenses.
- Public image delivery should use a server-controlled publishing process and signed URLs or generated public derivatives. Do not make the private originals bucket public.
- Before launch, review and test all RLS policies, storage policies, ownership checks, moderation controls, data retention and legal obligations with the actual application flows.
- Payment provider, payout availability, currency and tax configuration depend on the country where PhotoVerse is legally operated and the countries served.
