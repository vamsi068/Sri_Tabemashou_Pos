-- ============================================================================
-- SRI TABEMASHOU POS — LIVE 2-WAY SUPABASE SYNC SCHEMA, STORAGE & RLS POLICIES
-- Includes:
--   • Default 1-time Admin login (sritabemashou@gmail.com / Vamsi@2328)
--   • Admin-managed Staff accounts (email + password)
--   • Server-verified Restaurant Wi-Fi IP & GPS Geofence for Staff logins
--   • Unrestricted login anywhere for Admin
-- Run once in Supabase Dashboard -> SQL Editor (same project as your Web Page)
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- ----------------------------------------------------------------------------
-- 0. POS STAFF ACCOUNTS, ADMIN SEED & SECURITY HELPERS
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pos_staff (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL UNIQUE,
  full_name TEXT NOT NULL DEFAULT 'Staff',
  role TEXT NOT NULL DEFAULT 'staff' CHECK (role IN ('admin', 'staff')),
  job_title TEXT NOT NULL DEFAULT 'Cashier',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  password_changed_at TIMESTAMPTZ,
  last_login_at TIMESTAMPTZ,
  last_login_ip TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_pos_staff_role_active
  ON public.pos_staff (role, is_active);

-- 1-time default Admin seed & migration: sritabemashou@gmail.com / Vamsi@2328
-- If the previous admin (tabemashou9@gmail.com) exists and sritabemashou@gmail.com
-- does not, migrates that admin account cleanly while preserving its password.
-- If sritabemashou@gmail.com already exists, promotes it to admin WITHOUT
-- overwriting a password already changed in Settings.
DO $$
DECLARE
  v_admin_email CONSTANT TEXT := 'sritabemashou@gmail.com';
  v_old_email   CONSTANT TEXT := 'tabemashou9@gmail.com';
  v_default_pw  CONSTANT TEXT := 'Vamsi@2328';
  v_admin_id UUID;
BEGIN
  SELECT id INTO v_admin_id
  FROM auth.users
  WHERE lower(email) = v_admin_email
  LIMIT 1;

  IF v_admin_id IS NULL THEN
    -- Migrate previous default admin email if present
    SELECT id INTO v_admin_id
    FROM auth.users
    WHERE lower(email) = v_old_email
    LIMIT 1;

    IF v_admin_id IS NOT NULL THEN
      UPDATE auth.users
      SET
        email = v_admin_email,
        raw_app_meta_data = COALESCE(raw_app_meta_data, '{}'::jsonb) || '{"role":"admin"}'::jsonb,
        email_confirmed_at = COALESCE(email_confirmed_at, now()),
        banned_until = NULL,
        updated_at = now()
      WHERE id = v_admin_id;

      UPDATE auth.identities
      SET
        identity_data = COALESCE(identity_data, '{}'::jsonb)
          || jsonb_build_object('email', v_admin_email, 'email_verified', true),
        updated_at = now()
      WHERE user_id = v_admin_id;
    END IF;
  END IF;

  IF v_admin_id IS NULL THEN
    v_admin_id := gen_random_uuid();

    INSERT INTO auth.users (
      instance_id,
      id,
      aud,
      role,
      email,
      encrypted_password,
      email_confirmed_at,
      raw_app_meta_data,
      raw_user_meta_data,
      created_at,
      updated_at,
      confirmation_token,
      email_change,
      email_change_token_new,
      recovery_token,
      is_sso_user,
      is_anonymous
    ) VALUES (
      '00000000-0000-0000-0000-000000000000',
      v_admin_id,
      'authenticated',
      'authenticated',
      v_admin_email,
      extensions.crypt(v_default_pw, extensions.gen_salt('bf')),
      now(),
      '{"provider":"email","providers":["email"],"role":"admin"}'::jsonb,
      '{"full_name":"Admin"}'::jsonb,
      now(),
      now(),
      '',
      '',
      '',
      '',
      false,
      false
    );

    INSERT INTO auth.identities (
      id,
      user_id,
      identity_data,
      provider,
      provider_id,
      last_sign_in_at,
      created_at,
      updated_at
    ) VALUES (
      v_admin_id,
      v_admin_id,
      jsonb_build_object(
        'sub', v_admin_id::text,
        'email', v_admin_email,
        'email_verified', true,
        'phone_verified', false
      ),
      'email',
      v_admin_id::text,
      now(),
      now(),
      now()
    )
    ON CONFLICT DO NOTHING;
  ELSE
    UPDATE auth.users
    SET
      raw_app_meta_data = COALESCE(raw_app_meta_data, '{}'::jsonb) || '{"role":"admin"}'::jsonb,
      email_confirmed_at = COALESCE(email_confirmed_at, now()),
      banned_until = NULL,
      updated_at = now()
    WHERE id = v_admin_id;
  END IF;

  INSERT INTO public.pos_staff (user_id, email, full_name, role, job_title, is_active)
  VALUES (v_admin_id, v_admin_email, 'Admin', 'admin', 'Owner / Admin', TRUE)
  ON CONFLICT (user_id) DO UPDATE SET
    email = EXCLUDED.email,
    role = 'admin',
    is_active = TRUE,
    updated_at = now();
END $$;

-- NOTE: If sritabemashou@gmail.com already existed with a different password and
-- you want to reset it once to the default password Vamsi@2328, run:
--   UPDATE auth.users
--   SET encrypted_password = extensions.crypt('Vamsi@2328', extensions.gen_salt('bf')),
--       updated_at = now()
--   WHERE lower(email) = 'sritabemashou@gmail.com';

-- Role helper functions (SECURITY DEFINER with pinned search_path)
CREATE OR REPLACE FUNCTION public.is_pos_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.pos_staff s
    WHERE s.user_id = (SELECT auth.uid())
      AND s.role = 'admin'
      AND s.is_active IS TRUE
  );
$$;

CREATE OR REPLACE FUNCTION public.is_active_pos_user()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT (SELECT auth.uid()) IS NOT NULL
    AND (
      EXISTS (
        SELECT 1
        FROM public.pos_staff s
        WHERE s.user_id = (SELECT auth.uid())
          AND s.is_active IS TRUE
      )
      OR lower(COALESCE((SELECT auth.jwt() ->> 'email'), '')) = 'sritabemashou@gmail.com'
    );
$$;

REVOKE ALL ON FUNCTION public.is_pos_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_pos_admin() TO authenticated;

REVOKE ALL ON FUNCTION public.is_active_pos_user() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_active_pos_user() TO authenticated;

ALTER TABLE public.pos_staff ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_staff FROM anon, PUBLIC;
GRANT SELECT ON TABLE public.pos_staff TO authenticated;

DROP POLICY IF EXISTS "pos_staff_select_self_or_admin" ON public.pos_staff;
CREATE POLICY "pos_staff_select_self_or_admin"
  ON public.pos_staff FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()) OR public.is_pos_admin());

DROP POLICY IF EXISTS "pos_staff_admin_write" ON public.pos_staff;
CREATE POLICY "pos_staff_admin_write"
  ON public.pos_staff FOR ALL TO authenticated
  USING (public.is_pos_admin())
  WITH CHECK (public.is_pos_admin());

-- Login security audit log (Admin read-only; written by pos_verify_login_access)
CREATE TABLE IF NOT EXISTS public.pos_login_logs (
  id BIGSERIAL PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  email TEXT NOT NULL,
  role TEXT NOT NULL DEFAULT 'staff',
  client_ip TEXT NOT NULL DEFAULT '',
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  distance_meters DOUBLE PRECISION,
  wifi_matched BOOLEAN NOT NULL DEFAULT FALSE,
  gps_matched BOOLEAN NOT NULL DEFAULT FALSE,
  allowed BOOLEAN NOT NULL,
  reason TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_pos_login_logs_created_at
  ON public.pos_login_logs (created_at DESC);

ALTER TABLE public.pos_login_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_login_logs FROM anon, PUBLIC;
GRANT SELECT ON TABLE public.pos_login_logs TO authenticated;

DROP POLICY IF EXISTS "pos_login_logs_admin_select" ON public.pos_login_logs;
CREATE POLICY "pos_login_logs_admin_select"
  ON public.pos_login_logs FOR SELECT TO authenticated
  USING (public.is_pos_admin());

-- ----------------------------------------------------------------------------
-- 1. UPGRADE `food_orders` FOR LIVE WEB <-> POS ORDER SYNC & KDS WORKFLOW
-- ----------------------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS public.food_order_seq START 2050;

ALTER TABLE public.food_orders
  ADD COLUMN IF NOT EXISTS customer_name TEXT NOT NULL DEFAULT 'Guest',
  ADD COLUMN IF NOT EXISTS customer_phone TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS items JSONB NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS total_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS notes TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS order_number TEXT NOT NULL DEFAULT ('#ST-' || nextval('public.food_order_seq')::TEXT),
  ADD COLUMN IF NOT EXISTS order_type TEXT NOT NULL DEFAULT 'Online',
  ADD COLUMN IF NOT EXISTS table_label TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS source TEXT NOT NULL DEFAULT 'web',
  ADD COLUMN IF NOT EXISTS payment_method TEXT NOT NULL DEFAULT 'Unpaid',
  ADD COLUMN IF NOT EXISTS payment_status TEXT NOT NULL DEFAULT 'unpaid',
  ADD COLUMN IF NOT EXISTS subtotal_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS service_charge NUMERIC(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS tax_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS discount_amount NUMERIC(10,2) NOT NULL DEFAULT 0;

-- Ensure `id` has a default and legacy extra columns won't block Web/POS inserts
DO $$
DECLARE
  id_type TEXT;
  id_def TEXT;
  col RECORD;
BEGIN
  SELECT data_type, column_default INTO id_type, id_def
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'food_orders' AND column_name = 'id';

  IF id_def IS NULL THEN
    IF id_type = 'uuid' THEN
      EXECUTE 'ALTER TABLE public.food_orders ALTER COLUMN id SET DEFAULT gen_random_uuid();';
    ELSIF id_type IN ('text', 'character varying') THEN
      EXECUTE 'ALTER TABLE public.food_orders ALTER COLUMN id SET DEFAULT (''ORD-'' || nextval(''public.food_order_seq'')::TEXT);';
    END IF;
  END IF;

  FOR col IN
    SELECT column_name
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'food_orders'
      AND is_nullable = 'NO'
      AND column_default IS NULL
      AND column_name NOT IN (
        'id', 'customer_name', 'customer_phone', 'items', 'total_amount',
        'notes', 'status', 'created_at', 'order_number', 'order_type',
        'table_label', 'source', 'payment_method', 'payment_status',
        'subtotal_amount', 'service_charge', 'tax_amount', 'discount_amount'
      )
  LOOP
    EXECUTE format('ALTER TABLE public.food_orders ALTER COLUMN %I DROP NOT NULL;', col.column_name);
  END LOOP;
END $$;

ALTER TABLE public.food_orders DROP CONSTRAINT IF EXISTS food_orders_status_check;
ALTER TABLE public.food_orders ADD CONSTRAINT food_orders_status_check
  CHECK (status IN ('pending', 'preparing', 'ready', 'served', 'completed', 'cancelled'));

ALTER TABLE public.food_orders DROP CONSTRAINT IF EXISTS food_orders_order_type_check;
ALTER TABLE public.food_orders ADD CONSTRAINT food_orders_order_type_check
  CHECK (order_type IN ('Online', 'Dine-In', 'Takeaway', 'Delivery'));

ALTER TABLE public.food_orders DROP CONSTRAINT IF EXISTS food_orders_source_check;
ALTER TABLE public.food_orders ADD CONSTRAINT food_orders_source_check
  CHECK (source IN ('web', 'pos'));

-- WAF trigger: strict rate-limit + server price verification for `anon` web orders;
-- smooth multi-order walk-in billing for signed-in `authenticated` POS staff.
CREATE OR REPLACE FUNCTION public.waf_food_order()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  recent_count INT;
  elem JSONB;
  item_id TEXT;
  qty INT;
  db_price NUMERIC(10,2);
  computed_subtotal NUMERIC(10,2) := 0;
  caller_role TEXT := COALESCE(auth.role(), 'anon');
BEGIN
  NEW.customer_name := public.sanitize_plain_text(NEW.customer_name, 80);
  NEW.customer_phone := public.sanitize_plain_text(NEW.customer_phone, 20);
  NEW.notes := public.sanitize_plain_text(NEW.notes, 300);
  NEW.table_label := public.sanitize_plain_text(COALESCE(NEW.table_label, ''), 30);

  IF caller_role <> 'authenticated' THEN
    NEW.status := 'pending';
    NEW.source := 'web';
    IF NEW.order_type NOT IN ('Online', 'Takeaway', 'Delivery', 'Dine-In') THEN
      NEW.order_type := 'Online';
    END IF;
    NEW.payment_status := 'unpaid';

    SELECT COUNT(*) INTO recent_count
    FROM public.food_orders
    WHERE customer_phone = NEW.customer_phone
      AND created_at > now() - interval '1 hour';

    IF recent_count >= 5 THEN
      RAISE EXCEPTION 'Order rate limit exceeded. Please try again shortly.'
        USING ERRCODE = 'P0001';
    END IF;
  ELSE
    IF NEW.source IS NULL OR NEW.source = '' THEN
      NEW.source := 'pos';
    END IF;
  END IF;

  FOR elem IN SELECT * FROM jsonb_array_elements(NEW.items)
  LOOP
    item_id := elem->>'id';
    qty := COALESCE((elem->>'qty')::INT, 0);
    IF qty < 1 OR qty > 25 THEN
      RAISE EXCEPTION 'Invalid item quantity.' USING ERRCODE = '22023';
    END IF;
    SELECT price INTO db_price
    FROM public.menu_items
    WHERE id = item_id AND is_available IS TRUE;

    IF db_price IS NULL THEN
      RAISE EXCEPTION 'Menu item % is unavailable.', item_id USING ERRCODE = '22023';
    END IF;
    computed_subtotal := computed_subtotal + (db_price * qty);
  END LOOP;

  NEW.subtotal_amount := computed_subtotal;
  IF caller_role <> 'authenticated' THEN
    NEW.service_charge := 0;
    NEW.tax_amount := 0;
    NEW.discount_amount := 0;
    NEW.total_amount := computed_subtotal;
  ELSE
    NEW.service_charge := GREATEST(COALESCE(NEW.service_charge, 0), 0);
    NEW.tax_amount := GREATEST(COALESCE(NEW.tax_amount, 0), 0);
    NEW.discount_amount := LEAST(GREATEST(COALESCE(NEW.discount_amount, 0), 0), computed_subtotal);
    NEW.total_amount := GREATEST(
      computed_subtotal - NEW.discount_amount + NEW.service_charge + NEW.tax_amount,
      0
    );
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_waf_food_order ON public.food_orders;
CREATE TRIGGER trg_waf_food_order
  BEFORE INSERT ON public.food_orders
  FOR EACH ROW EXECUTE FUNCTION public.waf_food_order();

ALTER TABLE public.food_orders ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.food_orders FROM anon, PUBLIC;
GRANT INSERT ON TABLE public.food_orders TO anon;
GRANT SELECT, INSERT, UPDATE ON TABLE public.food_orders TO authenticated;

DROP POLICY IF EXISTS "anon_insert_food_orders" ON public.food_orders;
CREATE POLICY "anon_insert_food_orders"
  ON public.food_orders FOR INSERT TO anon
  WITH CHECK (status = 'pending');

DROP POLICY IF EXISTS "pos_staff_manage_food_orders" ON public.food_orders;
CREATE POLICY "pos_staff_manage_food_orders"
  ON public.food_orders FOR ALL TO authenticated
  USING (public.is_active_pos_user())
  WITH CHECK (public.is_active_pos_user());

-- ----------------------------------------------------------------------------
-- 2. GRANT SIGNED-IN POS STAFF FULL MENU & SETTINGS CONTROL
--    (Any dish added in POS appears live on the Web Storefront;
--     turning a dish OFF (`is_available = false`) hides it from Web Storefront!)
-- ----------------------------------------------------------------------------
ALTER TABLE public.menu_items ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.menu_items FROM anon, PUBLIC;
GRANT SELECT ON TABLE public.menu_items TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.menu_items TO authenticated;

DROP POLICY IF EXISTS "anon_select_available_menu_items" ON public.menu_items;
CREATE POLICY "anon_select_available_menu_items"
  ON public.menu_items FOR SELECT TO anon
  USING (is_available IS TRUE);

DROP POLICY IF EXISTS "pos_staff_manage_menu_items" ON public.menu_items;
CREATE POLICY "pos_staff_manage_menu_items"
  ON public.menu_items FOR ALL TO authenticated
  USING (public.is_active_pos_user())
  WITH CHECK (public.is_active_pos_user());

-- Enable Supabase Realtime on menu_items & food_orders so Web Storefront & POS sync instantly
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.menu_items;
EXCEPTION WHEN duplicate_object OR undefined_object THEN NULL;
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.food_orders;
EXCEPTION WHEN duplicate_object OR undefined_object THEN NULL;
END $$;

GRANT SELECT, UPDATE ON TABLE public.site_settings TO authenticated;
DROP POLICY IF EXISTS "pos_staff_manage_site_settings" ON public.site_settings;
DROP POLICY IF EXISTS "pos_users_select_site_settings" ON public.site_settings;
CREATE POLICY "pos_users_select_site_settings"
  ON public.site_settings FOR SELECT TO authenticated
  USING (public.is_active_pos_user());

DROP POLICY IF EXISTS "pos_admin_update_site_settings" ON public.site_settings;
CREATE POLICY "pos_admin_update_site_settings"
  ON public.site_settings FOR UPDATE TO authenticated
  USING (public.is_pos_admin())
  WITH CHECK (public.is_pos_admin());

-- ----------------------------------------------------------------------------
-- 3. SUPABASE STORAGE BUCKET FOR DISH PHOTOS (`menu-images`)
-- ----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'menu-images',
  'menu-images',
  true,
  5242880,
  ARRAY['image/png', 'image/jpeg', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = true,
  file_size_limit = 5242880;

DROP POLICY IF EXISTS "public_view_menu_images" ON storage.objects;
CREATE POLICY "public_view_menu_images"
  ON storage.objects FOR SELECT
  TO anon, authenticated
  USING (bucket_id = 'menu-images');

DROP POLICY IF EXISTS "pos_staff_upload_menu_images" ON storage.objects;
CREATE POLICY "pos_staff_upload_menu_images"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'menu-images');

DROP POLICY IF EXISTS "pos_staff_update_menu_images" ON storage.objects;
CREATE POLICY "pos_staff_update_menu_images"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (bucket_id = 'menu-images');

DROP POLICY IF EXISTS "pos_staff_delete_menu_images" ON storage.objects;
CREATE POLICY "pos_staff_delete_menu_images"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (bucket_id = 'menu-images');

-- ----------------------------------------------------------------------------
-- 4. POS FLOOR TABLES (`pos_tables`)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pos_tables (
  id TEXT PRIMARY KEY,
  label TEXT NOT NULL,
  seats INT NOT NULL DEFAULT 4 CHECK (seats BETWEEN 1 AND 24),
  zone TEXT NOT NULL DEFAULT 'Main Hall',
  floor_name TEXT NOT NULL DEFAULT 'Ground Floor',
  status TEXT NOT NULL DEFAULT 'Free',
  guest_count INT NOT NULL DEFAULT 0,
  assigned_server TEXT NOT NULL DEFAULT '',
  active_order_ref TEXT NOT NULL DEFAULT '',
  active_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
  reservation_name TEXT NOT NULL DEFAULT '',
  reservation_time TEXT NOT NULL DEFAULT '',
  reservation_notes TEXT NOT NULL DEFAULT '',
  seated_at TIMESTAMPTZ,
  sort_order INT NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.pos_tables
  ADD COLUMN IF NOT EXISTS floor_name TEXT NOT NULL DEFAULT 'Ground Floor',
  ADD COLUMN IF NOT EXISTS assigned_server TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS reservation_name TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS reservation_time TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS reservation_notes TEXT NOT NULL DEFAULT '';

ALTER TABLE public.pos_tables DROP CONSTRAINT IF EXISTS pos_tables_status_check;
ALTER TABLE public.pos_tables ADD CONSTRAINT pos_tables_status_check
  CHECK (status IN ('Free', 'Available', 'Occupied', 'Reserved', 'Cleaning', 'Billed'));

UPDATE public.pos_tables SET status = 'Free' WHERE status = 'Available';

ALTER TABLE public.pos_tables ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_tables FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.pos_tables TO authenticated;

DROP POLICY IF EXISTS "pos_staff_manage_pos_tables" ON public.pos_tables;
CREATE POLICY "pos_staff_manage_pos_tables"
  ON public.pos_tables FOR ALL TO authenticated
  USING (public.is_active_pos_user())
  WITH CHECK (public.is_active_pos_user());

-- No demo tables seeded — Admin adds real tables cleanly from POS -> Tables.

-- ----------------------------------------------------------------------------
-- 4B. POS PRINTERS & DEVICES (`pos_printers`) — 100% Backend Managed
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pos_printers (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  model TEXT NOT NULL DEFAULT 'Thermal 80mm',
  connection_info TEXT NOT NULL DEFAULT 'USB',
  station TEXT NOT NULL DEFAULT 'Counter',
  is_online BOOLEAN NOT NULL DEFAULT TRUE,
  sort_order INT NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.pos_printers ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_printers FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.pos_printers TO authenticated;

DROP POLICY IF EXISTS "pos_users_select_pos_printers" ON public.pos_printers;
CREATE POLICY "pos_users_select_pos_printers"
  ON public.pos_printers FOR SELECT TO authenticated
  USING (public.is_active_pos_user());

DROP POLICY IF EXISTS "pos_admin_manage_pos_printers" ON public.pos_printers;
CREATE POLICY "pos_admin_manage_pos_printers"
  ON public.pos_printers FOR ALL TO authenticated
  USING (public.is_pos_admin())
  WITH CHECK (public.is_pos_admin());

-- No demo printers seeded — local device printer auto-detects; Admin can add network printers in Settings.

-- ----------------------------------------------------------------------------
-- 5. POS INVENTORY (`pos_inventory`)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pos_inventory (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  subtitle TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'Dry Goods',
  supplier TEXT NOT NULL DEFAULT '',
  sku TEXT NOT NULL UNIQUE,
  quantity NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  max_quantity NUMERIC(10,2) NOT NULL DEFAULT 50 CHECK (max_quantity > 0),
  reorder_level NUMERIC(10,2) NOT NULL DEFAULT 10,
  unit TEXT NOT NULL DEFAULT 'kg',
  unit_cost NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (unit_cost >= 0),
  image_url TEXT NOT NULL DEFAULT '',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.pos_inventory
  ADD COLUMN IF NOT EXISTS supplier TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS unit_cost NUMERIC(10,2) NOT NULL DEFAULT 0;

ALTER TABLE public.pos_inventory ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_inventory FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.pos_inventory TO authenticated;

DROP POLICY IF EXISTS "pos_staff_manage_pos_inventory" ON public.pos_inventory;
CREATE POLICY "pos_staff_manage_pos_inventory"
  ON public.pos_inventory FOR ALL TO authenticated
  USING (public.is_active_pos_user())
  WITH CHECK (public.is_active_pos_user());

-- No demo inventory seeded — Admin adds real ingredients & supplies cleanly from POS -> Inventory.

-- ----------------------------------------------------------------------------
-- 5B. POS CUSTOMERS & LOYALTY (`pos_customers`) — 100% Backend Driven
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pos_customers (
  id TEXT PRIMARY KEY DEFAULT ('CUST-' || nextval('public.food_order_seq')::TEXT),
  full_name TEXT NOT NULL,
  phone TEXT NOT NULL UNIQUE,
  email TEXT NOT NULL DEFAULT '',
  tier TEXT NOT NULL DEFAULT 'New' CHECK (tier IN ('New', 'Bronze', 'Silver', 'Gold', 'VIP')),
  loyalty_points INT NOT NULL DEFAULT 0 CHECK (loyalty_points >= 0),
  points_redeemed INT NOT NULL DEFAULT 0 CHECK (points_redeemed >= 0),
  visits_count INT NOT NULL DEFAULT 0 CHECK (visits_count >= 0),
  total_spent NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (total_spent >= 0),
  preferences TEXT NOT NULL DEFAULT '',
  birthday TEXT NOT NULL DEFAULT '',
  last_visit_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_pos_customers_spent ON public.pos_customers (total_spent DESC);

ALTER TABLE public.pos_customers ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_customers FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.pos_customers TO authenticated;

DROP POLICY IF EXISTS "pos_staff_manage_pos_customers" ON public.pos_customers;
CREATE POLICY "pos_staff_manage_pos_customers"
  ON public.pos_customers FOR ALL TO authenticated
  USING (public.is_active_pos_user())
  WITH CHECK (public.is_active_pos_user());

-- Automatically track customer visits, spend & loyalty points on every order
CREATE OR REPLACE FUNCTION public.sync_customer_from_order()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_phone TEXT := trim(COALESCE(NEW.customer_phone, ''));
  v_name TEXT := COALESCE(NULLIF(trim(COALESCE(NEW.customer_name, '')), ''), 'Guest');
  v_earned INT := GREATEST(floor(COALESCE(NEW.total_amount, 0) / 20)::INT, 1);
  v_new_spent NUMERIC(12,2);
  v_tier TEXT;
BEGIN
  IF v_phone = '' OR v_phone = '+91 88859 99948' THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.pos_customers (
    full_name, phone, visits_count, total_spent, loyalty_points, tier, last_visit_at
  ) VALUES (
    v_name, v_phone, 1, COALESCE(NEW.total_amount, 0), v_earned, 'New', now()
  )
  ON CONFLICT (phone) DO UPDATE SET
    full_name = CASE WHEN public.pos_customers.full_name = 'Guest' THEN EXCLUDED.full_name ELSE public.pos_customers.full_name END,
    visits_count = public.pos_customers.visits_count + 1,
    total_spent = public.pos_customers.total_spent + COALESCE(NEW.total_amount, 0),
    loyalty_points = public.pos_customers.loyalty_points + v_earned,
    last_visit_at = now(),
    updated_at = now()
  RETURNING total_spent INTO v_new_spent;

  v_tier := CASE
    WHEN v_new_spent >= 10000 THEN 'VIP'
    WHEN v_new_spent >= 5000  THEN 'Gold'
    WHEN v_new_spent >= 2000  THEN 'Silver'
    WHEN v_new_spent >= 500   THEN 'Bronze'
    ELSE 'New'
  END;

  UPDATE public.pos_customers SET tier = v_tier WHERE phone = v_phone;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_customer_from_order ON public.food_orders;
CREATE TRIGGER trg_sync_customer_from_order
  AFTER INSERT ON public.food_orders
  FOR EACH ROW EXECUTE FUNCTION public.sync_customer_from_order();

-- ----------------------------------------------------------------------------
-- 6. POS SETTINGS (`pos_settings`) + STAFF WI-FI / GPS SECURITY POLICY
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pos_settings (
  id TEXT PRIMARY KEY DEFAULT 'default',
  branch_name TEXT NOT NULL DEFAULT 'Gurunanak Colony Flagship',
  is_open_for_service BOOLEAN NOT NULL DEFAULT TRUE,
  website_url TEXT NOT NULL DEFAULT 'https://vamsi068.github.io/Sri_Tabemashou_Pos/',
  timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata (GMT+5:30)',
  logo_url TEXT NOT NULL DEFAULT '',
  enable_gst BOOLEAN NOT NULL DEFAULT TRUE,
  gst_rate NUMERIC(5,2) NOT NULL DEFAULT 5.00,
  service_charge_rate NUMERIC(5,2) NOT NULL DEFAULT 5.00,
  enable_service_charge BOOLEAN NOT NULL DEFAULT TRUE,
  enable_packaging_fee BOOLEAN NOT NULL DEFAULT FALSE,
  takeaway_packaging_fee NUMERIC(8,2) NOT NULL DEFAULT 20.00,
  prices_include_tax BOOLEAN NOT NULL DEFAULT FALSE,
  accept_cards BOOLEAN NOT NULL DEFAULT TRUE,
  accept_upi_qr BOOLEAN NOT NULL DEFAULT TRUE,
  accept_bank_transfer BOOLEAN NOT NULL DEFAULT FALSE,
  accept_cash BOOLEAN NOT NULL DEFAULT TRUE,
  auto_print_receipt BOOLEAN NOT NULL DEFAULT TRUE,
  sound_on_new_order BOOLEAN NOT NULL DEFAULT TRUE,
  compact_mode BOOLEAN NOT NULL DEFAULT FALSE,
  dark_kds_mode BOOLEAN NOT NULL DEFAULT FALSE,
  staff_security_mode TEXT NOT NULL DEFAULT 'wifi_or_gps',
  allowed_wifi_ips TEXT[] NOT NULL DEFAULT '{}'::text[],
  restaurant_wifi_label TEXT NOT NULL DEFAULT 'Sri Tabemashou Wi-Fi',
  restaurant_lat DOUBLE PRECISION NOT NULL DEFAULT 16.5062,
  restaurant_lng DOUBLE PRECISION NOT NULL DEFAULT 80.6480,
  allowed_radius_meters INT NOT NULL DEFAULT 150,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Upgrade existing `pos_settings` installations safely
ALTER TABLE public.pos_settings
  ADD COLUMN IF NOT EXISTS is_open_for_service BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS website_url TEXT NOT NULL DEFAULT 'https://vamsi068.github.io/Sri_Tabemashou_Pos/',
  ADD COLUMN IF NOT EXISTS timezone TEXT NOT NULL DEFAULT 'Asia/Kolkata (GMT+5:30)',
  ADD COLUMN IF NOT EXISTS logo_url TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS gst_registration_no TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS receipt_header TEXT NOT NULL DEFAULT 'いらっしゃいませ! Thank you for dining with us.',
  ADD COLUMN IF NOT EXISTS receipt_paper_size TEXT NOT NULL DEFAULT '80mm',
  ADD COLUMN IF NOT EXISTS print_copies INT NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS opening_hours_weekday TEXT NOT NULL DEFAULT '11:00 AM – 10:30 PM',
  ADD COLUMN IF NOT EXISTS opening_hours_weekend TEXT NOT NULL DEFAULT '11:00 AM – 11:30 PM',
  ADD COLUMN IF NOT EXISTS kitchen_last_order TEXT NOT NULL DEFAULT '10:00 PM',
  ADD COLUMN IF NOT EXISTS open_on_holidays BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS enable_service_charge BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS enable_packaging_fee BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS takeaway_packaging_fee NUMERIC(8,2) NOT NULL DEFAULT 20.00,
  ADD COLUMN IF NOT EXISTS staff_security_mode TEXT NOT NULL DEFAULT 'wifi_or_gps',
  ADD COLUMN IF NOT EXISTS allowed_wifi_ips TEXT[] NOT NULL DEFAULT '{}'::text[],
  ADD COLUMN IF NOT EXISTS restaurant_wifi_label TEXT NOT NULL DEFAULT 'Sri Tabemashou Wi-Fi',
  ADD COLUMN IF NOT EXISTS restaurant_lat DOUBLE PRECISION NOT NULL DEFAULT 16.5062,
  ADD COLUMN IF NOT EXISTS restaurant_lng DOUBLE PRECISION NOT NULL DEFAULT 80.6480,
  ADD COLUMN IF NOT EXISTS allowed_radius_meters INT NOT NULL DEFAULT 150;

-- Ensure `site_settings` brand name is set to Sri Tabemashou
UPDATE public.site_settings
SET brand_name = 'Sri Tabemashou'
WHERE id = 'default' AND (brand_name IS NULL OR trim(brand_name) = '');

ALTER TABLE public.pos_settings DROP CONSTRAINT IF EXISTS pos_settings_security_mode_check;
ALTER TABLE public.pos_settings ADD CONSTRAINT pos_settings_security_mode_check
  CHECK (staff_security_mode IN ('wifi_only', 'gps_only', 'wifi_or_gps', 'wifi_and_gps'));

ALTER TABLE public.pos_settings DROP CONSTRAINT IF EXISTS pos_settings_radius_check;
ALTER TABLE public.pos_settings ADD CONSTRAINT pos_settings_radius_check
  CHECK (allowed_radius_meters BETWEEN 25 AND 5000);

ALTER TABLE public.pos_settings ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_settings FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE ON TABLE public.pos_settings TO authenticated;

DROP POLICY IF EXISTS "pos_staff_manage_pos_settings" ON public.pos_settings;
DROP POLICY IF EXISTS "pos_users_select_pos_settings" ON public.pos_settings;
CREATE POLICY "pos_users_select_pos_settings"
  ON public.pos_settings FOR SELECT TO authenticated
  USING (public.is_active_pos_user());

DROP POLICY IF EXISTS "pos_admin_write_pos_settings" ON public.pos_settings;
CREATE POLICY "pos_admin_write_pos_settings"
  ON public.pos_settings FOR INSERT TO authenticated
  WITH CHECK (public.is_pos_admin());

DROP POLICY IF EXISTS "pos_admin_update_pos_settings" ON public.pos_settings;
CREATE POLICY "pos_admin_update_pos_settings"
  ON public.pos_settings FOR UPDATE TO authenticated
  USING (public.is_pos_admin())
  WITH CHECK (public.is_pos_admin());

INSERT INTO public.pos_settings (id) VALUES ('default') ON CONFLICT (id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 7. SERVER-SIDE WI-FI IP, GPS GEOFENCE & ADMIN STAFF MANAGEMENT RPCs
-- ----------------------------------------------------------------------------

-- Reads the caller's real public IP forwarded by Supabase/Cloudflare headers.
CREATE OR REPLACE FUNCTION public.pos_get_client_ip()
RETURNS TEXT
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_headers JSONB;
  v_ip TEXT;
BEGIN
  BEGIN
    v_headers := COALESCE(current_setting('request.headers', true), '{}')::jsonb;
  EXCEPTION WHEN OTHERS THEN
    v_headers := '{}'::jsonb;
  END;

  v_ip := COALESCE(
    NULLIF(trim(v_headers ->> 'cf-connecting-ip'), ''),
    NULLIF(trim(v_headers ->> 'x-real-ip'), ''),
    NULLIF(trim(split_part(COALESCE(v_headers ->> 'x-forwarded-for', ''), ',', 1)), ''),
    ''
  );
  RETURN v_ip;
END;
$$;

REVOKE ALL ON FUNCTION public.pos_get_client_ip() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_get_client_ip() TO authenticated;

-- Verifies login access right after Supabase password sign-in:
--   • Admin: ALWAYS allowed from anywhere (no Wi-Fi or GPS restrictions).
--   • Staff: Allowed ONLY when active AND passing Restaurant Wi-Fi IP and/or GPS geofence.
CREATE OR REPLACE FUNCTION public.pos_verify_login_access(
  p_lat DOUBLE PRECISION DEFAULT NULL,
  p_lng DOUBLE PRECISION DEFAULT NULL,
  p_accuracy DOUBLE PRECISION DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_email TEXT := lower(COALESCE((SELECT auth.jwt() ->> 'email'), ''));
  v_staff public.pos_staff%ROWTYPE;
  v_cfg public.pos_settings%ROWTYPE;
  v_ip TEXT := public.pos_get_client_ip();
  v_wifi_configured BOOLEAN := FALSE;
  v_wifi_matched BOOLEAN := FALSE;
  v_gps_matched BOOLEAN := FALSE;
  v_distance_m DOUBLE PRECISION := NULL;
  v_dlat DOUBLE PRECISION;
  v_dlng DOUBLE PRECISION;
  v_a DOUBLE PRECISION;
  v_allowed BOOLEAN := FALSE;
  v_reason TEXT := '';
  v_verified_by TEXT := '';
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_staff FROM public.pos_staff WHERE user_id = v_uid;

  IF NOT FOUND THEN
    IF v_email = 'sritabemashou@gmail.com' THEN
      INSERT INTO public.pos_staff (user_id, email, full_name, role, job_title, is_active)
      VALUES (v_uid, v_email, 'Admin', 'admin', 'Owner / Admin', TRUE)
      ON CONFLICT (user_id) DO UPDATE SET role = 'admin', is_active = TRUE
      RETURNING * INTO v_staff;
    ELSE
      INSERT INTO public.pos_staff (user_id, email, full_name, role, job_title, is_active)
      VALUES (v_uid, v_email, COALESCE(split_part(v_email, '@', 1), 'Staff'), 'staff', 'Staff', TRUE)
      ON CONFLICT (user_id) DO UPDATE SET updated_at = now()
      RETURNING * INTO v_staff;
    END IF;
  END IF;

  IF v_staff.is_active IS NOT TRUE THEN
    v_reason := 'Your staff account has been deactivated by Admin.';
    INSERT INTO public.pos_login_logs (
      user_id, email, role, client_ip, latitude, longitude, allowed, reason
    ) VALUES (
      v_uid, v_staff.email, v_staff.role, v_ip, p_lat, p_lng, FALSE, v_reason
    );

    RETURN jsonb_build_object(
      'allowed', false,
      'role', v_staff.role,
      'full_name', v_staff.full_name,
      'job_title', v_staff.job_title,
      'client_ip', v_ip,
      'reason', v_reason
    );
  END IF;

  -- ADMIN: Unrestricted access from anywhere in the world
  IF v_staff.role = 'admin' THEN
    UPDATE public.pos_staff
    SET last_login_at = now(), last_login_ip = v_ip, updated_at = now()
    WHERE user_id = v_uid;

    INSERT INTO public.pos_login_logs (
      user_id, email, role, client_ip, latitude, longitude, allowed, reason
    ) VALUES (
      v_uid, v_staff.email, 'admin', v_ip, p_lat, p_lng, TRUE, 'Admin unrestricted access'
    );

    RETURN jsonb_build_object(
      'allowed', true,
      'role', 'admin',
      'full_name', v_staff.full_name,
      'job_title', v_staff.job_title,
      'password_changed', (v_staff.password_changed_at IS NOT NULL),
      'client_ip', v_ip,
      'verified_by', 'Admin • Unrestricted Anywhere',
      'reason', 'Admin access granted (no location or Wi-Fi restrictions).'
    );
  END IF;

  -- STAFF: Enforce Restaurant Wi-Fi IP and/or GPS geofence
  SELECT * INTO v_cfg FROM public.pos_settings WHERE id = 'default';
  IF NOT FOUND THEN
    INSERT INTO public.pos_settings (id) VALUES ('default')
    ON CONFLICT (id) DO NOTHING;
    SELECT * INTO v_cfg FROM public.pos_settings WHERE id = 'default';
  END IF;

  v_wifi_configured := COALESCE(array_length(v_cfg.allowed_wifi_ips, 1), 0) > 0;
  IF v_wifi_configured AND v_ip <> '' THEN
    v_wifi_matched := (v_ip = ANY(v_cfg.allowed_wifi_ips));
  END IF;

  IF p_lat IS NOT NULL AND p_lng IS NOT NULL
     AND v_cfg.restaurant_lat IS NOT NULL AND v_cfg.restaurant_lng IS NOT NULL THEN
    -- Haversine distance in meters
    v_dlat := radians(p_lat - v_cfg.restaurant_lat);
    v_dlng := radians(p_lng - v_cfg.restaurant_lng);
    v_a := power(sin(v_dlat / 2), 2)
           + cos(radians(v_cfg.restaurant_lat)) * cos(radians(p_lat)) * power(sin(v_dlng / 2), 2);
    v_distance_m := 2 * 6371000 * asin(LEAST(1.0, sqrt(GREATEST(0.0, v_a))));
    v_gps_matched := (v_distance_m <= v_cfg.allowed_radius_meters);
  END IF;

  IF v_cfg.staff_security_mode = 'wifi_only' THEN
    v_allowed := v_wifi_matched;
    IF v_allowed THEN
      v_verified_by := 'Restaurant Wi-Fi (' || v_cfg.restaurant_wifi_label || ')';
      v_reason := 'Verified on Restaurant Wi-Fi.';
    ELSIF NOT v_wifi_configured THEN
      v_reason := 'Restaurant Wi-Fi IP is not configured yet. Ask Admin to open Settings -> Staff Security & Access and tap "Use Current Restaurant Wi-Fi".';
    ELSE
      v_reason := 'Access Denied: Please connect to "' || v_cfg.restaurant_wifi_label || '" (Restaurant Wi-Fi) to sign in. Your current network IP (' || COALESCE(NULLIF(v_ip, ''), 'unknown') || ') is not authorized.';
    END IF;

  ELSIF v_cfg.staff_security_mode = 'gps_only' THEN
    v_allowed := v_gps_matched;
    IF v_allowed THEN
      v_verified_by := 'Restaurant GPS (' || round(v_distance_m)::TEXT || 'm away)';
      v_reason := 'Verified inside restaurant GPS radius.';
    ELSIF v_distance_m IS NULL THEN
      v_reason := 'Location permission is required for staff sign-in. Enable GPS / Location Services at the restaurant and try again.';
    ELSE
      v_reason := 'Access Denied: You are ' ||
        CASE WHEN v_distance_m >= 1000
             THEN round((v_distance_m / 1000.0)::numeric, 2)::TEXT || ' km'
             ELSE round(v_distance_m)::TEXT || ' m'
        END ||
        ' away from the restaurant (allowed within ' || v_cfg.allowed_radius_meters::TEXT || ' m).';
    END IF;

  ELSIF v_cfg.staff_security_mode = 'wifi_and_gps' THEN
    v_allowed := (v_wifi_matched AND v_gps_matched);
    IF v_allowed THEN
      v_verified_by := 'Restaurant Wi-Fi & GPS (' || round(v_distance_m)::TEXT || 'm)';
      v_reason := 'Verified on both Restaurant Wi-Fi and GPS location.';
    ELSIF NOT v_wifi_configured THEN
      v_reason := 'Restaurant Wi-Fi IP is not configured yet. Ask Admin to save the Restaurant Wi-Fi IP in Settings.';
    ELSIF NOT v_wifi_matched THEN
      v_reason := 'Access Denied: Connect to "' || v_cfg.restaurant_wifi_label || '" (Restaurant Wi-Fi). Current IP (' || COALESCE(NULLIF(v_ip, ''), 'unknown') || ') is not authorized.';
    ELSIF v_distance_m IS NULL THEN
      v_reason := 'Access Denied: Connected to Restaurant Wi-Fi, but GPS location is also required. Please allow Location permission and retry.';
    ELSE
      v_reason := 'Access Denied: You must be inside the restaurant (' || round(v_distance_m)::TEXT || ' m away; max ' || v_cfg.allowed_radius_meters::TEXT || ' m).';
    END IF;

  ELSE
    -- Default: 'wifi_or_gps'
    v_allowed := (v_wifi_matched OR v_gps_matched);
    IF v_wifi_matched AND v_gps_matched THEN
      v_verified_by := 'Restaurant Wi-Fi & GPS (' || round(v_distance_m)::TEXT || 'm)';
      v_reason := 'Verified on Restaurant Wi-Fi and GPS.';
    ELSIF v_wifi_matched THEN
      v_verified_by := 'Restaurant Wi-Fi (' || v_cfg.restaurant_wifi_label || ')';
      v_reason := 'Verified on Restaurant Wi-Fi.';
    ELSIF v_gps_matched THEN
      v_verified_by := 'Restaurant GPS (' || round(v_distance_m)::TEXT || 'm away)';
      v_reason := 'Verified inside restaurant GPS radius.';
    ELSIF v_distance_m IS NOT NULL THEN
      v_reason := 'Access Denied: Not on "' || v_cfg.restaurant_wifi_label || '" and you are ' ||
        CASE WHEN v_distance_m >= 1000
             THEN round((v_distance_m / 1000.0)::numeric, 2)::TEXT || ' km'
             ELSE round(v_distance_m)::TEXT || ' m'
        END ||
        ' away from the restaurant (allowed within ' || v_cfg.allowed_radius_meters::TEXT || ' m). Connect to Restaurant Wi-Fi or sign in at the restaurant.';
    ELSE
      v_reason := 'Access Denied: Connect to "' || v_cfg.restaurant_wifi_label || '" (Restaurant Wi-Fi) or allow GPS location at the restaurant to sign in.';
    END IF;
  END IF;

  INSERT INTO public.pos_login_logs (
    user_id, email, role, client_ip, latitude, longitude, distance_meters,
    wifi_matched, gps_matched, allowed, reason
  ) VALUES (
    v_uid, v_staff.email, v_staff.role, v_ip, p_lat, p_lng, v_distance_m,
    v_wifi_matched, v_gps_matched, v_allowed, v_reason
  );

  IF v_allowed THEN
    UPDATE public.pos_staff
    SET last_login_at = now(), last_login_ip = v_ip, updated_at = now()
    WHERE user_id = v_uid;
  END IF;

  RETURN jsonb_build_object(
    'allowed', v_allowed,
    'role', v_staff.role,
    'full_name', v_staff.full_name,
    'job_title', v_staff.job_title,
    'password_changed', (v_staff.password_changed_at IS NOT NULL),
    'client_ip', v_ip,
    'wifi_matched', v_wifi_matched,
    'gps_matched', v_gps_matched,
    'distance_meters', v_distance_m,
    'security_mode', v_cfg.staff_security_mode,
    'verified_by', v_verified_by,
    'reason', v_reason
  );
END;
$$;

REVOKE ALL ON FUNCTION public.pos_verify_login_access(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_verify_login_access(DOUBLE PRECISION, DOUBLE PRECISION, DOUBLE PRECISION) TO authenticated;

-- Marks current user's password as customized (dismisses 1-time default password hint)
CREATE OR REPLACE FUNCTION public.pos_mark_password_changed()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  UPDATE public.pos_staff
  SET password_changed_at = now(), updated_at = now()
  WHERE user_id = v_uid;
END;
$$;

REVOKE ALL ON FUNCTION public.pos_mark_password_changed() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_mark_password_changed() TO authenticated;

-- Admin-only: create a new Staff login with email & password
CREATE OR REPLACE FUNCTION public.pos_admin_create_staff(
  p_email TEXT,
  p_password TEXT,
  p_full_name TEXT,
  p_job_title TEXT DEFAULT 'Cashier'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_email TEXT := lower(trim(COALESCE(p_email, '')));
  v_name TEXT := trim(COALESCE(p_full_name, ''));
  v_title TEXT := COALESCE(NULLIF(trim(COALESCE(p_job_title, '')), ''), 'Cashier');
  v_user_id UUID;
BEGIN
  IF NOT public.is_pos_admin() THEN
    RAISE EXCEPTION 'Only Admin can create staff accounts.' USING ERRCODE = '42501';
  END IF;

  IF v_email = '' OR position('@' IN v_email) < 2 THEN
    RAISE EXCEPTION 'Please enter a valid staff email address.' USING ERRCODE = '22023';
  END IF;

  IF length(COALESCE(p_password, '')) < 6 THEN
    RAISE EXCEPTION 'Staff password must be at least 6 characters.' USING ERRCODE = '22023';
  END IF;

  IF v_name = '' THEN
    v_name := split_part(v_email, '@', 1);
  END IF;

  IF EXISTS (SELECT 1 FROM auth.users WHERE lower(email) = v_email) THEN
    RAISE EXCEPTION 'An account with email % already exists.', v_email USING ERRCODE = '23505';
  END IF;

  v_user_id := gen_random_uuid();

  INSERT INTO auth.users (
    instance_id,
    id,
    aud,
    role,
    email,
    encrypted_password,
    email_confirmed_at,
    raw_app_meta_data,
    raw_user_meta_data,
    created_at,
    updated_at,
    confirmation_token,
    email_change,
    email_change_token_new,
    recovery_token,
    is_sso_user,
    is_anonymous
  ) VALUES (
    '00000000-0000-0000-0000-000000000000',
    v_user_id,
    'authenticated',
    'authenticated',
    v_email,
    extensions.crypt(p_password, extensions.gen_salt('bf')),
    now(),
    '{"provider":"email","providers":["email"],"role":"staff"}'::jsonb,
    jsonb_build_object('full_name', v_name, 'job_title', v_title),
    now(),
    now(),
    '',
    '',
    '',
    '',
    false,
    false
  );

  INSERT INTO auth.identities (
    id,
    user_id,
    identity_data,
    provider,
    provider_id,
    last_sign_in_at,
    created_at,
    updated_at
  ) VALUES (
    v_user_id,
    v_user_id,
    jsonb_build_object(
      'sub', v_user_id::text,
      'email', v_email,
      'email_verified', true,
      'phone_verified', false
    ),
    'email',
    v_user_id::text,
    now(),
    now(),
    now()
  );

  INSERT INTO public.pos_staff (user_id, email, full_name, role, job_title, is_active)
  VALUES (v_user_id, v_email, v_name, 'staff', v_title, TRUE);

  RETURN jsonb_build_object(
    'user_id', v_user_id,
    'email', v_email,
    'full_name', v_name,
    'role', 'staff',
    'job_title', v_title,
    'is_active', true
  );
END;
$$;

REVOKE ALL ON FUNCTION public.pos_admin_create_staff(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_admin_create_staff(TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- Admin-only: reset a Staff member's password and revoke old sessions
CREATE OR REPLACE FUNCTION public.pos_admin_reset_staff_password(
  p_user_id UUID,
  p_new_password TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
BEGIN
  IF NOT public.is_pos_admin() THEN
    RAISE EXCEPTION 'Only Admin can reset staff passwords.' USING ERRCODE = '42501';
  END IF;

  IF length(COALESCE(p_new_password, '')) < 6 THEN
    RAISE EXCEPTION 'Password must be at least 6 characters.' USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.pos_staff WHERE user_id = p_user_id AND role = 'staff') THEN
    RAISE EXCEPTION 'Staff account not found.' USING ERRCODE = 'P0002';
  END IF;

  UPDATE auth.users
  SET encrypted_password = extensions.crypt(p_new_password, extensions.gen_salt('bf')),
      updated_at = now()
  WHERE id = p_user_id;

  DELETE FROM auth.sessions WHERE user_id = p_user_id;

  UPDATE public.pos_staff
  SET password_changed_at = now(), updated_at = now()
  WHERE user_id = p_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.pos_admin_reset_staff_password(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_admin_reset_staff_password(UUID, TEXT) TO authenticated;

-- Admin-only: update Staff details or activate/deactivate access
CREATE OR REPLACE FUNCTION public.pos_admin_update_staff(
  p_user_id UUID,
  p_full_name TEXT,
  p_job_title TEXT,
  p_is_active BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  IF NOT public.is_pos_admin() THEN
    RAISE EXCEPTION 'Only Admin can manage staff accounts.' USING ERRCODE = '42501';
  END IF;

  IF p_user_id = (SELECT auth.uid()) AND p_is_active IS NOT TRUE THEN
    RAISE EXCEPTION 'Admin cannot deactivate their own account.' USING ERRCODE = '22023';
  END IF;

  UPDATE public.pos_staff
  SET
    full_name = COALESCE(NULLIF(trim(p_full_name), ''), full_name),
    job_title = COALESCE(NULLIF(trim(p_job_title), ''), job_title),
    is_active = COALESCE(p_is_active, is_active),
    updated_at = now()
  WHERE user_id = p_user_id AND role = 'staff';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Staff account not found.' USING ERRCODE = 'P0002';
  END IF;

  UPDATE auth.users
  SET
    banned_until = CASE WHEN COALESCE(p_is_active, TRUE) THEN NULL ELSE 'infinity'::timestamptz END,
    raw_user_meta_data = COALESCE(raw_user_meta_data, '{}'::jsonb) ||
      jsonb_build_object(
        'full_name', COALESCE(NULLIF(trim(p_full_name), ''), 'Staff'),
        'job_title', COALESCE(NULLIF(trim(p_job_title), ''), 'Cashier')
      ),
    updated_at = now()
  WHERE id = p_user_id;

  IF COALESCE(p_is_active, TRUE) IS FALSE THEN
    DELETE FROM auth.sessions WHERE user_id = p_user_id;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.pos_admin_update_staff(UUID, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_admin_update_staff(UUID, TEXT, TEXT, BOOLEAN) TO authenticated;

-- Admin-only: permanently delete a Staff account
CREATE OR REPLACE FUNCTION public.pos_admin_delete_staff(p_user_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  IF NOT public.is_pos_admin() THEN
    RAISE EXCEPTION 'Only Admin can delete staff accounts.' USING ERRCODE = '42501';
  END IF;

  IF p_user_id = (SELECT auth.uid()) THEN
    RAISE EXCEPTION 'Admin cannot delete their own account.' USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.pos_staff WHERE user_id = p_user_id AND role = 'staff') THEN
    RAISE EXCEPTION 'Staff account not found or cannot delete an Admin account.' USING ERRCODE = 'P0002';
  END IF;

  DELETE FROM auth.sessions WHERE user_id = p_user_id;
  DELETE FROM auth.users WHERE id = p_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.pos_admin_delete_staff(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_admin_delete_staff(UUID) TO authenticated;

-- ----------------------------------------------------------------------------
-- 8. ADMIN DATA RESET WITH OPTIONAL UNDO BACKUP & ONE-CLICK RESTORE
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pos_undo_backups (
  id TEXT PRIMARY KEY DEFAULT 'latest',
  snapshot JSONB NOT NULL,
  record_count INT NOT NULL DEFAULT 0,
  created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.pos_undo_backups ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_undo_backups FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.pos_undo_backups TO authenticated;

DROP POLICY IF EXISTS "pos_admin_manage_undo_backups" ON public.pos_undo_backups;
CREATE POLICY "pos_admin_manage_undo_backups"
  ON public.pos_undo_backups FOR ALL TO authenticated
  USING (public.is_pos_admin())
  WITH CHECK (public.is_pos_admin());

-- Admin-only: Reset all operational POS data.
-- If p_save_undo = TRUE, stores a full JSONB snapshot in pos_undo_backups first.
-- If p_save_undo = FALSE, deletes any existing backup so data is permanently cleared.
CREATE OR REPLACE FUNCTION public.pos_admin_reset_all_data(
  p_save_undo BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_snapshot JSONB;
  v_count INT := 0;
BEGIN
  IF v_uid IS NULL OR NOT public.is_pos_admin() THEN
    RAISE EXCEPTION 'Only Admin can reset POS data.' USING ERRCODE = '42501';
  END IF;

  IF COALESCE(p_save_undo, FALSE) IS TRUE THEN
    SELECT
      jsonb_build_object(
        'menu_items', COALESCE((SELECT jsonb_agg(to_jsonb(t)) FROM public.menu_items t), '[]'::jsonb),
        'food_orders', COALESCE((SELECT jsonb_agg(to_jsonb(t)) FROM public.food_orders t), '[]'::jsonb),
        'pos_tables', COALESCE((SELECT jsonb_agg(to_jsonb(t)) FROM public.pos_tables t), '[]'::jsonb),
        'pos_inventory', COALESCE((SELECT jsonb_agg(to_jsonb(t)) FROM public.pos_inventory t), '[]'::jsonb),
        'pos_customers', COALESCE((SELECT jsonb_agg(to_jsonb(t)) FROM public.pos_customers t), '[]'::jsonb),
        'pos_printers', COALESCE((SELECT jsonb_agg(to_jsonb(t)) FROM public.pos_printers t), '[]'::jsonb),
        'pos_login_logs', COALESCE((SELECT jsonb_agg(to_jsonb(t)) FROM public.pos_login_logs t), '[]'::jsonb)
      ),
      (SELECT count(*) FROM public.menu_items)
        + (SELECT count(*) FROM public.food_orders)
        + (SELECT count(*) FROM public.pos_tables)
        + (SELECT count(*) FROM public.pos_inventory)
        + (SELECT count(*) FROM public.pos_customers)
        + (SELECT count(*) FROM public.pos_printers)
    INTO v_snapshot, v_count;

    INSERT INTO public.pos_undo_backups (id, snapshot, record_count, created_by, created_at)
    VALUES ('latest', v_snapshot, v_count, v_uid, now())
    ON CONFLICT (id) DO UPDATE SET
      snapshot = EXCLUDED.snapshot,
      record_count = EXCLUDED.record_count,
      created_by = EXCLUDED.created_by,
      created_at = now();
  ELSE
    DELETE FROM public.pos_undo_backups WHERE id = 'latest';
  END IF;

  DELETE FROM public.food_orders;
  DELETE FROM public.menu_items;
  DELETE FROM public.pos_tables;
  DELETE FROM public.pos_inventory;
  DELETE FROM public.pos_customers;
  DELETE FROM public.pos_printers;
  DELETE FROM public.pos_login_logs;

  IF EXISTS (
    SELECT 1 FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relname = 'food_order_seq' AND c.relkind = 'S'
  ) THEN
    PERFORM setval('public.food_order_seq', 1000, true);
  END IF;

  RETURN jsonb_build_object(
    'saved_undo', COALESCE(p_save_undo, FALSE),
    'record_count', v_count
  );
END;
$$;

REVOKE ALL ON FUNCTION public.pos_admin_reset_all_data(BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_admin_reset_all_data(BOOLEAN) TO authenticated;

-- Admin-only: Restore all operational data from the stored Undo backup
CREATE OR REPLACE FUNCTION public.pos_admin_undo_reset()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_backup public.pos_undo_backups%ROWTYPE;
BEGIN
  IF v_uid IS NULL OR NOT public.is_pos_admin() THEN
    RAISE EXCEPTION 'Only Admin can undo a POS data reset.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_backup FROM public.pos_undo_backups WHERE id = 'latest';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'No Undo backup is available to restore.' USING ERRCODE = 'P0002';
  END IF;

  IF jsonb_typeof(v_backup.snapshot -> 'menu_items') = 'array' THEN
    INSERT INTO public.menu_items
    SELECT * FROM jsonb_populate_recordset(NULL::public.menu_items, v_backup.snapshot -> 'menu_items')
    ON CONFLICT (id) DO NOTHING;
  END IF;

  IF jsonb_typeof(v_backup.snapshot -> 'pos_tables') = 'array' THEN
    INSERT INTO public.pos_tables
    SELECT * FROM jsonb_populate_recordset(NULL::public.pos_tables, v_backup.snapshot -> 'pos_tables')
    ON CONFLICT (id) DO NOTHING;
  END IF;

  IF jsonb_typeof(v_backup.snapshot -> 'pos_inventory') = 'array' THEN
    INSERT INTO public.pos_inventory
    SELECT * FROM jsonb_populate_recordset(NULL::public.pos_inventory, v_backup.snapshot -> 'pos_inventory')
    ON CONFLICT (id) DO NOTHING;
  END IF;

  IF jsonb_typeof(v_backup.snapshot -> 'pos_customers') = 'array' THEN
    INSERT INTO public.pos_customers
    SELECT * FROM jsonb_populate_recordset(NULL::public.pos_customers, v_backup.snapshot -> 'pos_customers')
    ON CONFLICT (id) DO NOTHING;
  END IF;

  IF jsonb_typeof(v_backup.snapshot -> 'pos_printers') = 'array' THEN
    INSERT INTO public.pos_printers
    SELECT * FROM jsonb_populate_recordset(NULL::public.pos_printers, v_backup.snapshot -> 'pos_printers')
    ON CONFLICT (id) DO NOTHING;
  END IF;

  IF jsonb_typeof(v_backup.snapshot -> 'food_orders') = 'array' THEN
    INSERT INTO public.food_orders
    SELECT * FROM jsonb_populate_recordset(NULL::public.food_orders, v_backup.snapshot -> 'food_orders')
    ON CONFLICT (id) DO NOTHING;
  END IF;

  IF jsonb_typeof(v_backup.snapshot -> 'pos_login_logs') = 'array' THEN
    INSERT INTO public.pos_login_logs
    SELECT * FROM jsonb_populate_recordset(NULL::public.pos_login_logs, v_backup.snapshot -> 'pos_login_logs')
    ON CONFLICT (id) DO NOTHING;
  END IF;

  DELETE FROM public.pos_undo_backups WHERE id = 'latest';

  RETURN jsonb_build_object(
    'restored', true,
    'record_count', v_backup.record_count
  );
END;
$$;

REVOKE ALL ON FUNCTION public.pos_admin_undo_reset() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pos_admin_undo_reset() TO authenticated;

-- ----------------------------------------------------------------------------
-- 9. STAFF ATTENDANCE, PAYROLL & LEAVE REQUESTS (LIVE HR MODULES)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.pos_staff_attendance (
  id TEXT PRIMARY KEY,
  staff_user_id UUID NOT NULL REFERENCES public.pos_staff(user_id) ON DELETE CASCADE,
  attendance_date DATE NOT NULL DEFAULT CURRENT_DATE,
  check_in_label TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'On time' CHECK (status IN ('On time', 'Late', 'Absent', 'Upcoming')),
  shift_name TEXT NOT NULL DEFAULT 'Shift A',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_pos_staff_attendance_date
  ON public.pos_staff_attendance (attendance_date, staff_user_id);

ALTER TABLE public.pos_staff_attendance ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_staff_attendance FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.pos_staff_attendance TO authenticated;

DROP POLICY IF EXISTS "pos_users_select_attendance" ON public.pos_staff_attendance;
CREATE POLICY "pos_users_select_attendance"
  ON public.pos_staff_attendance FOR SELECT TO authenticated
  USING (public.is_active_pos_user());

DROP POLICY IF EXISTS "pos_admin_manage_attendance" ON public.pos_staff_attendance;
CREATE POLICY "pos_admin_manage_attendance"
  ON public.pos_staff_attendance FOR ALL TO authenticated
  USING (public.is_pos_admin())
  WITH CHECK (public.is_pos_admin());

CREATE TABLE IF NOT EXISTS public.pos_staff_payroll (
  id TEXT PRIMARY KEY,
  staff_user_id UUID NOT NULL REFERENCES public.pos_staff(user_id) ON DELETE CASCADE,
  month_key TEXT NOT NULL,
  base_salary NUMERIC(10,2) NOT NULL DEFAULT 0,
  advance_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'Pending' CHECK (status IN ('Paid', 'Processing', 'Pending')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_pos_staff_payroll_month
  ON public.pos_staff_payroll (month_key, staff_user_id);

ALTER TABLE public.pos_staff_payroll ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_staff_payroll FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.pos_staff_payroll TO authenticated;

DROP POLICY IF EXISTS "pos_admin_manage_payroll" ON public.pos_staff_payroll;
CREATE POLICY "pos_admin_manage_payroll"
  ON public.pos_staff_payroll FOR ALL TO authenticated
  USING (public.is_pos_admin())
  WITH CHECK (public.is_pos_admin());

CREATE TABLE IF NOT EXISTS public.pos_staff_leaves (
  id TEXT PRIMARY KEY,
  staff_user_id UUID NOT NULL REFERENCES public.pos_staff(user_id) ON DELETE CASCADE,
  staff_name TEXT NOT NULL DEFAULT '',
  staff_role TEXT NOT NULL DEFAULT '',
  date_range_label TEXT NOT NULL DEFAULT '',
  reason TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'Pending' CHECK (status IN ('Pending', 'Approved', 'Rejected')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_pos_staff_leaves_status
  ON public.pos_staff_leaves (status, created_at DESC);

ALTER TABLE public.pos_staff_leaves ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.pos_staff_leaves FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.pos_staff_leaves TO authenticated;

DROP POLICY IF EXISTS "pos_users_select_leaves" ON public.pos_staff_leaves;
CREATE POLICY "pos_users_select_leaves"
  ON public.pos_staff_leaves FOR SELECT TO authenticated
  USING (public.is_active_pos_user());

DROP POLICY IF EXISTS "pos_admin_manage_leaves" ON public.pos_staff_leaves;
CREATE POLICY "pos_admin_manage_leaves"
  ON public.pos_staff_leaves FOR ALL TO authenticated
  USING (public.is_pos_admin())
  WITH CHECK (public.is_pos_admin());

NOTIFY pgrst, 'reload schema';
