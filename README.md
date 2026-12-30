# Sri Tabemashou POS

Flutter Web Point of Sale, Kitchen Display System (KDS), Menu Manager, Inventory, and Live 2-Way Supabase Web Order Sync for **Sri Tabemashou (Vijayawada)**.

## Live Deployment (GitHub Pages)

This repository automatically builds and deploys the Flutter Web app via [deploy.yml](.github/workflows/deploy.yml) on every push to `main`:

- Live URL: `https://vamsi068.github.io/Sri_Tabemashou_Pos/`
- Required GitHub setting: **Settings → Pages → Build and deployment → Source → `GitHub Actions`**

## Supabase Setup

Run [`supabase/pos_schema_and_rls.sql`](supabase/pos_schema_and_rls.sql) once in **Supabase Dashboard → SQL Editor** to set up:

- Default 1-time Admin login (`sritabemashou@gmail.com`) with unrestricted access from anywhere and password change inside **Settings**
- Admin-managed Staff accounts (email + password)
- Server-verified Restaurant Wi-Fi IP & GPS Geofence login security for Staff
- Live menu, orders, tables, inventory, and settings sync

## Local Development

```bash
flutter pub get
flutter run -d chrome
```
