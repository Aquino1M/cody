-- CODY ZOMBIES — MASTER SQL (Schema Completo + Índices + RPCs Atômicas + Limpeza + RLS)
-- 100% Idempotente e compatível com o SQL Editor do Supabase (sem VACUUM dentro de transação).

-- 1. Tabelas Principais
CREATE TABLE IF NOT EXISTS public.cz_users (
  username text PRIMARY KEY,
  display_name text NOT NULL,
  pass_hash text NOT NULL,
  coins bigint NOT NULL DEFAULT 500,
  sales_count integer NOT NULL DEFAULT 0,
  sales_volume bigint NOT NULL DEFAULT 0,
  purchases_count integer NOT NULL DEFAULT 0,
  purchases_volume bigint NOT NULL DEFAULT 0,
  best_round integer NOT NULL DEFAULT 0,
  save_json jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.cz_sessions (
  token text PRIMARY KEY,
  username text NOT NULL REFERENCES public.cz_users(username) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL DEFAULT (now() + interval '30 days')
);

CREATE TABLE IF NOT EXISTS public.cz_listings (
  id text PRIMARY KEY,
  item_uid text NOT NULL,
  seller text NOT NULL REFERENCES public.cz_users(username) ON DELETE CASCADE,
  seller_display text NOT NULL,
  weapon_id text NOT NULL,
  skin_id text NOT NULL,
  serial integer NOT NULL DEFAULT 0,
  float_val double precision NOT NULL DEFAULT 0.15,
  quality text NOT NULL DEFAULT 'Nova de Fábrica',
  qcode text NOT NULL DEFAULT 'FN',
  price bigint NOT NULL CHECK (price >= 10 AND price <= 100000000),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'sold', 'cancelled')),
  buyer text,
  created_at timestamptz NOT NULL DEFAULT now(),
  sold_at timestamptz
);

CREATE TABLE IF NOT EXISTS public.cz_transactions (
  id bigserial PRIMARY KEY,
  listing_id text NOT NULL,
  buyer text NOT NULL,
  seller text NOT NULL,
  weapon_id text NOT NULL,
  skin_id text NOT NULL,
  serial integer NOT NULL DEFAULT 0,
  float_val double precision NOT NULL DEFAULT 0.15,
  price bigint NOT NULL,
  fee bigint NOT NULL DEFAULT 0,
  net bigint NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.cz_rooms (
  id text PRIMARY KEY,
  code text NOT NULL UNIQUE,
  name text NOT NULL,
  map_id text NOT NULL DEFAULT 'hospital',
  is_private boolean NOT NULL DEFAULT false,
  max_players integer NOT NULL DEFAULT 4 CHECK (max_players BETWEEN 2 AND 4),
  host text NOT NULL,
  host_display text NOT NULL,
  players jsonb NOT NULL DEFAULT '[]'::jsonb,
  status text NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting', 'playing')),
  updated_at double precision NOT NULL DEFAULT extract(epoch FROM now()),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.cz_leaderboard (
  id bigserial PRIMARY KEY,
  username text NOT NULL,
  display_name text NOT NULL,
  map_id text NOT NULL DEFAULT 'hospital',
  round integer NOT NULL DEFAULT 1,
  kills integer NOT NULL DEFAULT 0,
  headshots integer NOT NULL DEFAULT 0,
  score bigint NOT NULL DEFAULT 0,
  duration_sec double precision NOT NULL DEFAULT 0,
  mutator text NOT NULL DEFAULT 'classic',
  signature text NOT NULL DEFAULT '',
  verified boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 2. Índices Essenciais (Eliminam Sequential Scans e reduzem pressão de memória no Nano)
CREATE INDEX IF NOT EXISTS idx_cz_sessions_user ON public.cz_sessions (username);
CREATE INDEX IF NOT EXISTS idx_cz_sessions_expires ON public.cz_sessions (expires_at);

CREATE INDEX IF NOT EXISTS idx_cz_users_updated_at ON public.cz_users (updated_at DESC);

CREATE INDEX IF NOT EXISTS idx_cz_listings_status_created ON public.cz_listings (status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_cz_listings_seller ON public.cz_listings (seller);
CREATE INDEX IF NOT EXISTS idx_cz_listings_active_filter ON public.cz_listings (status, weapon_id, price, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_cz_listings_seller_status ON public.cz_listings (seller, status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_cz_tx_buyer ON public.cz_transactions (buyer, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_cz_tx_seller ON public.cz_transactions (seller, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_cz_rooms_status_updated ON public.cz_rooms (status, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_cz_rooms_code ON public.cz_rooms (code);
CREATE INDEX IF NOT EXISTS idx_cz_rooms_public_status_updated ON public.cz_rooms (is_private, status, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_cz_rooms_updated_at ON public.cz_rooms (updated_at);

CREATE INDEX IF NOT EXISTS idx_cz_lb_map_rank ON public.cz_leaderboard (map_id, round DESC, score DESC);

-- 3. Limpeza Automática de Salas Fantasmas & Sessões Expiradas
CREATE OR REPLACE FUNCTION public.cz_cleanup_stale_rooms(p_minutes integer DEFAULT 15)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cutoff double precision := extract(epoch FROM now()) - (GREATEST(1, p_minutes) * 60);
  v_deleted integer := 0;
BEGIN
  DELETE FROM public.cz_rooms WHERE updated_at < v_cutoff;
  GET DIAGNOSTICS v_deleted = ROW_COUNT;

  DELETE FROM public.cz_sessions WHERE expires_at < now();
  RETURN v_deleted;
END;
$$;

-- 4. RPC Atômica: Batch Sync de Fim de Round / Carteira (1 única viagem SQL)
CREATE OR REPLACE FUNCTION public.cz_sync_round_summary(
  p_username text,
  p_coins bigint,
  p_best_round integer DEFAULT 0,
  p_save_json jsonb DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row public.cz_users%ROWTYPE;
BEGIN
  UPDATE public.cz_users
  SET
    coins = GREATEST(0, COALESCE(p_coins, coins)),
    best_round = GREATEST(best_round, COALESCE(p_best_round, 0)),
    save_json = CASE WHEN p_save_json IS NOT NULL THEN p_save_json ELSE save_json END,
    updated_at = now()
  WHERE username = p_username
  RETURNING * INTO v_row;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN jsonb_build_object(
    'username', v_row.username,
    'display_name', v_row.display_name,
    'coins', v_row.coins,
    'sales_count', v_row.sales_count,
    'sales_volume', v_row.sales_volume,
    'purchases_count', v_row.purchases_count,
    'purchases_volume', v_row.purchases_volume,
    'best_round', v_row.best_round
  );
END;
$$;

-- 5. RPC Atômica: Compra no Mercado P2P (Substitui 7 queries sequenciais por 1 transação)
CREATE OR REPLACE FUNCTION public.cz_buy_listing(
  p_listing_id text,
  p_buyer text,
  p_client_coins bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_lst public.cz_listings%ROWTYPE;
  v_buyer public.cz_users%ROWTYPE;
  v_fee bigint;
  v_net bigint;
  v_buyer_coins bigint;
BEGIN
  SELECT * INTO v_lst
  FROM public.cz_listings
  WHERE id = p_listing_id AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'status', 404, 'error', 'Anúncio indisponível.');
  END IF;

  IF v_lst.seller = p_buyer THEN
    RETURN jsonb_build_object('ok', false, 'status', 400, 'error', 'Você não pode comprar o próprio item.');
  END IF;

  SELECT * INTO v_buyer
  FROM public.cz_users
  WHERE username = p_buyer
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'status', 401, 'error', 'Comprador não encontrado.');
  END IF;

  v_buyer_coins := COALESCE(p_client_coins, v_buyer.coins);
  IF v_buyer_coins < v_lst.price THEN
    RETURN jsonb_build_object('ok', false, 'status', 400, 'error', 'Moedas insuficientes.');
  END IF;

  v_fee := CASE WHEN v_lst.price >= 20 THEN floor(v_lst.price * 0.05)::bigint ELSE 0 END;
  v_net := GREATEST(1, v_lst.price - v_fee);

  UPDATE public.cz_listings
  SET status = 'sold', buyer = p_buyer, sold_at = now()
  WHERE id = p_listing_id;

  UPDATE public.cz_users
  SET
    coins = v_buyer_coins - v_lst.price,
    purchases_count = purchases_count + 1,
    purchases_volume = purchases_volume + v_lst.price,
    updated_at = now()
  WHERE username = p_buyer
  RETURNING * INTO v_buyer;

  UPDATE public.cz_users
  SET
    coins = coins + v_net,
    sales_count = sales_count + 1,
    sales_volume = sales_volume + v_lst.price,
    updated_at = now()
  WHERE username = v_lst.seller;

  INSERT INTO public.cz_transactions (
    listing_id, buyer, seller, weapon_id, skin_id, serial, float_val, price, fee, net
  ) VALUES (
    p_listing_id, p_buyer, v_lst.seller, v_lst.weapon_id, v_lst.skin_id,
    v_lst.serial, v_lst.float_val, v_lst.price, v_fee, v_net
  );

  RETURN jsonb_build_object(
    'ok', true,
    'listing', to_jsonb(v_lst) || jsonb_build_object('status', 'sold', 'buyer', p_buyer),
    'user', jsonb_build_object(
      'username', v_buyer.username,
      'display_name', v_buyer.display_name,
      'coins', v_buyer.coins,
      'sales_count', v_buyer.sales_count,
      'sales_volume', v_buyer.sales_volume,
      'purchases_count', v_buyer.purchases_count,
      'purchases_volume', v_buyer.purchases_volume,
      'best_round', v_buyer.best_round
    )
  );
END;
$$;

-- 6. RLS + Políticas Otimizadas (Subquery em cache por query)
ALTER TABLE public.cz_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cz_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cz_listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cz_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cz_rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cz_leaderboard ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'cz_listings' AND policyname = 'cz_listings_public_read_active') THEN
    CREATE POLICY cz_listings_public_read_active ON public.cz_listings
      FOR SELECT TO authenticated
      USING (status = 'active' OR seller = (SELECT current_setting('request.jwt.claims', true)::jsonb ->> 'sub'));
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public' AND tablename = 'cz_rooms' AND policyname = 'cz_rooms_public_read') THEN
    CREATE POLICY cz_rooms_public_read ON public.cz_rooms
      FOR SELECT TO authenticated
      USING (is_private = false OR host = (SELECT current_setting('request.jwt.claims', true)::jsonb ->> 'sub'));
  END IF;
END $$;

-- 7. Limpeza Imediata + Atualização de Estatísticas (Transaction-safe)
SELECT public.cz_cleanup_stale_rooms(15);

ANALYZE public.cz_users;
ANALYZE public.cz_sessions;
ANALYZE public.cz_listings;
ANALYZE public.cz_transactions;
ANALYZE public.cz_rooms;
ANALYZE public.cz_leaderboard;
