-- CODY ZOMBIES — Supabase PostgreSQL Schema (Auth, Cloud Save, P2P Market, Leaderboard & Multiplayer Rooms)
-- Project: https://lamzmuqetigcjecikhpd.supabase.co

create table if not exists public.cz_users (
  username text primary key,
  display_name text not null,
  pass_hash text not null,
  coins bigint not null default 500,
  sales_count integer not null default 0,
  sales_volume bigint not null default 0,
  purchases_count integer not null default 0,
  purchases_volume bigint not null default 0,
  best_round integer not null default 0,
  save_json jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.cz_sessions (
  token text primary key,
  username text not null references public.cz_users(username) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '30 days')
);
create index if not exists idx_cz_sessions_user on public.cz_sessions(username);

create table if not exists public.cz_listings (
  id text primary key,
  item_uid text not null,
  seller text not null references public.cz_users(username) on delete cascade,
  seller_display text not null,
  weapon_id text not null,
  skin_id text not null,
  serial integer not null default 0,
  float_val double precision not null default 0.15,
  quality text not null default 'Nova de Fábrica',
  qcode text not null default 'FN',
  price bigint not null check (price >= 10 and price <= 100000000),
  status text not null default 'active' check (status in ('active', 'sold', 'cancelled')),
  buyer text,
  created_at timestamptz not null default now(),
  sold_at timestamptz
);
create index if not exists idx_cz_listings_status_created on public.cz_listings(status, created_at desc);
create index if not exists idx_cz_listings_seller on public.cz_listings(seller);

create table if not exists public.cz_transactions (
  id bigserial primary key,
  listing_id text not null,
  buyer text not null,
  seller text not null,
  weapon_id text not null,
  skin_id text not null,
  serial integer not null default 0,
  float_val double precision not null default 0.15,
  price bigint not null,
  fee bigint not null default 0,
  net bigint not null,
  created_at timestamptz not null default now()
);
create index if not exists idx_cz_tx_buyer on public.cz_transactions(buyer, created_at desc);
create index if not exists idx_cz_tx_seller on public.cz_transactions(seller, created_at desc);

create table if not exists public.cz_rooms (
  id text primary key,
  code text not null unique,
  name text not null,
  map_id text not null default 'hospital',
  is_private boolean not null default false,
  max_players integer not null default 4 check (max_players between 2 and 4),
  host text not null,
  host_display text not null,
  players jsonb not null default '[]'::jsonb,
  status text not null default 'waiting' check (status in ('waiting', 'playing')),
  updated_at double precision not null default extract(epoch from now()),
  created_at timestamptz not null default now()
);
create index if not exists idx_cz_rooms_status_updated on public.cz_rooms(status, updated_at desc);
create index if not exists idx_cz_rooms_code on public.cz_rooms(code);

create table if not exists public.cz_leaderboard (
  id bigserial primary key,
  username text not null,
  display_name text not null,
  map_id text not null default 'hospital',
  round integer not null default 1,
  kills integer not null default 0,
  headshots integer not null default 0,
  score bigint not null default 0,
  duration_sec double precision not null default 0,
  mutator text not null default 'classic',
  signature text not null default '',
  verified boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists idx_cz_lb_map_rank on public.cz_leaderboard(map_id, round desc, score desc);

-- Enable RLS (Edge Function cody-api accesses tables securely with SUPABASE_SERVICE_ROLE_KEY)
alter table public.cz_users enable row level security;
alter table public.cz_sessions enable row level security;
alter table public.cz_listings enable row level security;
alter table public.cz_transactions enable row level security;
alter table public.cz_rooms enable row level security;
alter table public.cz_leaderboard enable row level security;
