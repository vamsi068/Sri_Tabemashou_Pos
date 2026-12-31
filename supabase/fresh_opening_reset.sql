-- ============================================================================
-- SRI TABEMASHOU POS — FRESH GRAND-OPENING RESET SCRIPT
-- Run ONCE in Supabase Dashboard -> SQL Editor to wipe ALL test/demo data so
-- the POS & Web Storefront start 100% fresh for your new opening!
--
-- WHAT THIS CLEARS:
--   • All test orders (public.food_orders) + resets order numbering to #ST-1001
--   • All demo menu items (public.menu_items) -> Admin adds real dishes in POS
--   • All demo floor tables (public.pos_tables) -> Admin adds real tables in POS
--   • All demo inventory items (public.pos_inventory) -> Admin adds real stock
--   • All test customer profiles (public.pos_customers)
--   • All demo saved printers (public.pos_printers)
--   • All test login audit logs (public.pos_login_logs)
--
-- WHAT THIS PRESERVES:
--   • Admin login account (sritabemashou@gmail.com) & existing staff accounts
--   • Restaurant settings (public.pos_settings) & branding (public.site_settings)
--   • Menu images storage bucket & all RLS security policies
-- ============================================================================

BEGIN;

-- 1. Wipe all operational & demo tables cleanly
DELETE FROM public.food_orders;
DELETE FROM public.menu_items;
DELETE FROM public.pos_tables;
DELETE FROM public.pos_inventory;
DELETE FROM public.pos_customers;
DELETE FROM public.pos_printers;
DELETE FROM public.pos_login_logs;

-- 2. Reset order sequence so your first real customer order starts at #ST-1001
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relname = 'food_order_seq' AND c.relkind = 'S'
  ) THEN
    PERFORM setval('public.food_order_seq', 1000, true);
  END IF;
END $$;

-- 3. Guarantee live 2-way menu sync RLS (items added in POS appear on Web;
--    items turned OFF in POS immediately disappear from Web Storefront)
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

COMMIT;

-- Verification counts (every operational table should show 0 rows):
SELECT
  (SELECT count(*) FROM public.food_orders)    AS food_orders,
  (SELECT count(*) FROM public.menu_items)     AS menu_items,
  (SELECT count(*) FROM public.pos_tables)     AS pos_tables,
  (SELECT count(*) FROM public.pos_inventory)  AS pos_inventory,
  (SELECT count(*) FROM public.pos_customers)  AS pos_customers,
  (SELECT count(*) FROM public.pos_printers)   AS pos_printers,
  (SELECT count(*) FROM public.pos_login_logs) AS pos_login_logs,
  (SELECT count(*) FROM public.pos_staff)      AS preserved_staff_accounts;
