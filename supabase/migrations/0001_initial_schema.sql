-- PhotoVerse initial database schema
-- Apply in a Supabase project after reviewing the deployment checklist.
-- All user-facing tables use Row Level Security. Sensitive order writes are server-only.

create extension if not exists pgcrypto;

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  display_name text not null default 'Photographer',
  bio text not null default '',
  avatar_path text,
  website_url text,
  role text not null default 'member' check (role in ('member','creator')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint username_format check (username is null or username ~ '^[a-zA-Z0-9_]{3,30}$')
);

create table if not exists public.photos (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  description text not null default '',
  category text not null default 'Other',
  storage_path text not null,
  preview_path text,
  width integer,
  height integer,
  visibility text not null default 'private' check (visibility in ('private','public')),
  moderation_status text not null default 'pending' check (moderation_status in ('pending','approved','rejected')),
  rights_confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.collections (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  description text not null default '',
  is_public boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.collection_photos (
  collection_id uuid not null references public.collections(id) on delete cascade,
  photo_id uuid not null references public.photos(id) on delete cascade,
  sort_order integer not null default 0,
  added_at timestamptz not null default now(),
  primary key (collection_id, photo_id)
);

create table if not exists public.follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  creator_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, creator_id),
  constraint no_self_follow check (follower_id <> creator_id)
);

create table if not exists public.likes (
  user_id uuid not null references public.profiles(id) on delete cascade,
  photo_id uuid not null references public.photos(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, photo_id)
);

create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  photo_id uuid not null references public.photos(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  moderation_status text not null default 'pending' check (moderation_status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.listings (
  id uuid primary key default gen_random_uuid(),
  photo_id uuid not null references public.photos(id) on delete restrict,
  creator_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  description text not null default '',
  license_type text not null check (license_type in ('personal','commercial','editorial','extended')),
  price_minor integer not null check (price_minor > 0),
  currency char(3) not null,
  status text not null default 'draft' check (status in ('draft','active','paused','removed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Orders and licenses are intentionally not writable by browser clients.
-- A trusted server must create them after verifying payment-provider webhooks.
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.profiles(id) on delete restrict,
  listing_id uuid not null references public.listings(id) on delete restrict,
  creator_id uuid not null references public.profiles(id) on delete restrict,
  amount_minor integer not null check (amount_minor > 0),
  currency char(3) not null,
  payment_provider text,
  provider_payment_id text unique,
  status text not null default 'pending' check (status in ('pending','paid','failed','refunded','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.licenses (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete restrict,
  buyer_id uuid not null references public.profiles(id) on delete restrict,
  photo_id uuid not null references public.photos(id) on delete restrict,
  license_type text not null,
  usage_terms text not null,
  issued_at timestamptz not null default now()
);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  target_type text not null check (target_type in ('photo','comment','profile','listing')),
  target_id uuid not null,
  reason text not null check (char_length(reason) between 5 and 1000),
  status text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
  created_at timestamptz not null default now()
);

create index if not exists photos_public_feed_idx on public.photos (created_at desc)
  where visibility = 'public' and moderation_status = 'approved';
create index if not exists photos_creator_idx on public.photos (creator_id, created_at desc);
create index if not exists listings_active_idx on public.listings (created_at desc)
  where status = 'active';
create index if not exists comments_photo_idx on public.comments (photo_id, created_at desc);
create index if not exists orders_buyer_idx on public.orders (buyer_id, created_at desc);
create index if not exists orders_creator_idx on public.orders (creator_id, created_at desc);

drop trigger if exists profiles_updated_at on public.profiles;
create trigger profiles_updated_at before update on public.profiles
for each row execute function public.set_updated_at();
drop trigger if exists photos_updated_at on public.photos;
create trigger photos_updated_at before update on public.photos
for each row execute function public.set_updated_at();

-- Only trusted server operations may approve/reject photos.
create or replace function public.protect_photo_moderation()
returns trigger language plpgsql as $
begin
  if auth.role() <> 'service_role' and new.moderation_status is distinct from old.moderation_status then
    raise exception 'Photo moderation status can only be changed by the moderation service';
  end if;
  return new;
end;
$;
drop trigger if exists protect_photo_moderation_status on public.photos;
create trigger protect_photo_moderation_status before update on public.photos
for each row execute function public.protect_photo_moderation();
drop trigger if exists collections_updated_at on public.collections;
create trigger collections_updated_at before update on public.collections
for each row execute function public.set_updated_at();
drop trigger if exists comments_updated_at on public.comments;
create trigger comments_updated_at before update on public.comments
for each row execute function public.set_updated_at();
drop trigger if exists listings_updated_at on public.listings;
create trigger listings_updated_at before update on public.listings
for each row execute function public.set_updated_at();
drop trigger if exists orders_updated_at on public.orders;
create trigger orders_updated_at before update on public.orders
for each row execute function public.set_updated_at();

-- Create a basic profile whenever a new authenticated account is registered.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(nullif(new.raw_user_meta_data ->> 'display_name',''), 'Photographer'));
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.photos enable row level security;
alter table public.collections enable row level security;
alter table public.collection_photos enable row level security;
alter table public.follows enable row level security;
alter table public.likes enable row level security;
alter table public.comments enable row level security;
alter table public.listings enable row level security;
alter table public.orders enable row level security;
alter table public.licenses enable row level security;
alter table public.reports enable row level security;

create policy "Profiles are publicly readable" on public.profiles
for select using (true);
create policy "Users create own profile" on public.profiles
for insert with check (auth.uid() = id);
create policy "Users update own profile" on public.profiles
for update using (auth.uid() = id) with check (auth.uid() = id);

create policy "Approved public photos are visible" on public.photos
for select using (
  (visibility = 'public' and moderation_status = 'approved')
  or creator_id = auth.uid()
);
create policy "Creators insert own photos" on public.photos
for insert with check (creator_id = auth.uid() and rights_confirmed_at is not null);
create policy "Creators update own photos" on public.photos
for update using (creator_id = auth.uid()) with check (creator_id = auth.uid());
create policy "Creators delete own photos" on public.photos
for delete using (creator_id = auth.uid());

create policy "Public collections and own collections are visible" on public.collections
for select using (is_public or owner_id = auth.uid());
create policy "Users create own collections" on public.collections
for insert with check (owner_id = auth.uid());
create policy "Users update own collections" on public.collections
for update using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy "Users delete own collections" on public.collections
for delete using (owner_id = auth.uid());

create policy "Collection items visible with collection" on public.collection_photos
for select using (
  exists (select 1 from public.collections c
    where c.id = collection_id and (c.is_public or c.owner_id = auth.uid()))
);
create policy "Collection owners manage items" on public.collection_photos
for all using (
  exists (select 1 from public.collections c where c.id = collection_id and c.owner_id = auth.uid())
) with check (
  exists (select 1 from public.collections c where c.id = collection_id and c.owner_id = auth.uid())
);

create policy "Follows are publicly readable" on public.follows
for select using (true);
create policy "Users follow as themselves" on public.follows
for insert with check (follower_id = auth.uid());
create policy "Users unfollow as themselves" on public.follows
for delete using (follower_id = auth.uid());

create policy "Likes are publicly readable" on public.likes
for select using (true);
create policy "Users like as themselves" on public.likes
for insert with check (user_id = auth.uid());
create policy "Users remove own likes" on public.likes
for delete using (user_id = auth.uid());

create policy "Approved comments are visible" on public.comments
for select using (
  (moderation_status = 'approved' and exists (
    select 1 from public.photos p where p.id = photo_id
      and p.visibility = 'public' and p.moderation_status = 'approved'
  )) or user_id = auth.uid()
);
create policy "Users submit own comments" on public.comments
for insert with check (user_id = auth.uid());
create policy "Users edit own pending comments" on public.comments
for update using (user_id = auth.uid() and moderation_status = 'pending')
with check (user_id = auth.uid() and moderation_status = 'pending');
create policy "Users delete own comments" on public.comments
for delete using (user_id = auth.uid());

create policy "Active listings are public; creators see own" on public.listings
for select using (status = 'active' or creator_id = auth.uid());
create policy "Creators list their own approved photos" on public.listings
for insert with check (
  creator_id = auth.uid() and status = 'draft' and exists (
    select 1 from public.photos p where p.id = photo_id
      and p.creator_id = auth.uid()
      and p.visibility = 'public'
      and p.moderation_status = 'approved'
      and p.rights_confirmed_at is not null
  )
);
create policy "Creators update own listings" on public.listings
for update using (creator_id = auth.uid()) with check (creator_id = auth.uid() and status in ('draft','paused'));
create policy "Creators delete own draft listings" on public.listings
for delete using (creator_id = auth.uid() and status = 'draft');

create policy "Buyers and creators read own orders" on public.orders
for select using (buyer_id = auth.uid() or creator_id = auth.uid());
-- No client INSERT/UPDATE/DELETE policies: trusted server only.

create policy "Buyers read their licenses" on public.licenses
for select using (buyer_id = auth.uid());
-- No client write policies: trusted server only.

create policy "Users submit reports" on public.reports
for insert with check (reporter_id = auth.uid());
create policy "Users read their own reports" on public.reports
for select using (reporter_id = auth.uid());
-- Report status changes are reserved for a trusted moderation service.

-- Private object storage: uploaded objects live under a folder named with the user's UUID.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photoverse-media', 'photoverse-media', false, 15728640,
  array['image/jpeg','image/png','image/webp','image/avif'])
on conflict (id) do update set
  public = false,
  file_size_limit = 15728640,
  allowed_mime_types = excluded.allowed_mime_types;

create policy "Users upload to their own media folder" on storage.objects
for insert to authenticated
with check (
  bucket_id = 'photoverse-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);
create policy "Users read their own original media" on storage.objects
for select to authenticated
using (
  bucket_id = 'photoverse-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);
create policy "Users update their own media" on storage.objects
for update to authenticated
using (
  bucket_id = 'photoverse-media'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'photoverse-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);
create policy "Users delete their own media" on storage.objects
for delete to authenticated
using (
  bucket_id = 'photoverse-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);
