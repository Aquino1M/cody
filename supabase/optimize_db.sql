-- CODY ZOMBIES — Supabase Postgres Optimization Script (Nano Instance / sa-east-1)
-- Safe & Idempotent: Run in Supabase SQL Editor.

-- 1. Essential Indexes (Eliminate Sequential Scans & Shared Buffer Bloat)
CREATE INDEX IF NOT EXISTS idx_cz_rooms_code
  ON public.cz_rooms (code);

CREATE INDEX IF NOT EXISTS idx_cz_rooms_public_status_updated
  ON public.cz_rooms (is_private, status, updated_at DESC);

CREATE INDEX IF NOT EXISTS idx_cz_rooms_updated_at
  ON public.cz_rooms (updated_at);

CREATE INDEX IF NOT EXISTS idx_cz_listings_active_filter
  ON public.cz_listings (status, weapon_id, price, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_cz_listings_seller_status
  ON public.cz_listings (seller, status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_cz_tx_buyer_created
  ON public.cz_transactions (buyer, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_cz_tx_seller_created
  ON public.cz_transactions (seller, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_cz_sessions_expires
  ON public.cz_sessions (expires_at);

CREATE INDEX IF NOT EXISTS idx_cz_users_updated_at
  ON public.cz_users (updated_at DESC);

-- 2. Ghost Room & Expired Session Cleanup Function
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

-- 3. Atomic RPC: Batch Round / Wallet Cloud Sync (1 single HTTP/SQL round-trip)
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

-- 4. Atomic RPC: P2P Market Purchase (Replaces 7 sequential queries with 1 locked transaction)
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

-- 5. RLS Optimization: Avoid per-row auth.uid() / role re-evaluation by caching (select ...)
-- Service role bypasses RLS automatically; explicit cached policies prevent warnings if anon/authenticated read is ever enabled.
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

-- 6. Clean stale data immediately and update planner statistics
SELECT public.cz_cleanup_stale_rooms(15);

VACUUM ANALYZE public.cz_users;
VACUUM ANALYZE public.cz_sessions;
VACUUM ANALYZE public.cz_listings;
VACUUM ANALYZE public.cz_transactions;
VACUUM ANALYZE public.cz_rooms;
VACUUM ANALYZE public.cz_leaderboard;
