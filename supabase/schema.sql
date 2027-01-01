-- =============================================================================
-- BếpNhanh — Supabase PostgreSQL Schema, RLS Policies, Triggers & RPCs
-- Run this file first in Supabase Dashboard -> SQL Editor.
-- =============================================================================

-- 1. User Profiles (1:1 with auth.users)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  email text not null unique,
  phone text unique,
  theme_mode text not null default 'system'
    check (theme_mode in ('system', 'light', 'dark')),
  default_dietary_tags jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

-- 2. Public Restaurant Catalog
create table if not exists public.restaurants (
  id text primary key,
  name text not null,
  category text not null,
  district text not null,
  emoji text not null,
  rating double precision not null,
  distance_km double precision not null,
  review_count integer not null,
  base_eta_minutes integer not null,
  tags jsonb not null default '[]'::jsonb,
  supports_pickup boolean not null default true,
  accent_color_value bigint not null
);

-- 3. Public Menu Items
create table if not exists public.menu_items (
  id text primary key,
  restaurant_id text not null references public.restaurants(id) on delete cascade,
  name text not null,
  description text not null,
  emoji text not null,
  price_vnd integer not null,
  prep_minutes integer not null,
  dietary_tags jsonb not null default '[]'::jsonb,
  calories integer not null,
  is_signature boolean not null default false
);

-- 4. Per-User Delivery Addresses
create table if not exists public.delivery_addresses (
  id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  label text not null,
  full_address text not null,
  district text not null,
  lat double precision not null,
  lng double precision not null,
  note text,
  is_selected boolean not null default false,
  sort_order bigint not null default 0,
  primary key (id, user_id)
);

-- 5. Per-User Voucher Wallet
create table if not exists public.vouchers (
  id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  code text not null,
  title text not null,
  description text not null,
  category text not null check (category in ('shop', 'shipping', 'payment')),
  min_order_vnd integer not null,
  flat_discount_vnd integer,
  percent_off integer,
  max_discount_vnd integer,
  stackable boolean not null default true,
  restaurant_id text,
  expires_at timestamptz not null,
  is_used boolean not null default false,
  is_compensation boolean not null default false,
  primary key (id, user_id)
);

-- 6. Per-User Active Cart Session
create table if not exists public.cart_sessions (
  user_id uuid primary key references auth.users(id) on delete cascade,
  restaurant_id text,
  delivery_mode text not null default 'standard',
  split_delivery_equally boolean not null default false,
  members jsonb not null default '["Tôi","Minh","Linh"]'::jsonb,
  active_member text not null default 'Tôi',
  payment_method text not null default 'vietQrBank',
  selected_bank_code text not null default 'VCB',
  hybrid_bank_amount_vnd integer,
  group_room_name text,
  group_invite_code text
);

-- 7. Per-User Cart Line Items
create table if not exists public.cart_items (
  id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  restaurant_id text not null,
  menu_item_id text not null,
  name text not null,
  unit_price_vnd integer not null,
  quantity integer not null,
  member_name text not null,
  note text,
  primary key (id, user_id)
);

-- 8. Orders
create table if not exists public.orders (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  restaurant_id text not null,
  restaurant_name text not null,
  created_at timestamptz not null default now(),
  packed_at timestamptz,
  delivery_mode text not null,
  status text not null,
  batch_extra_stops integer not null,
  batch_added_minutes integer not null,
  batch_detour_meters integer,
  batch_summary_vi text not null,
  food_subtotal_vnd integer not null,
  shipping_fee_vnd integer not null,
  priority_fee_vnd integer not null,
  surcharge_vnd integer not null,
  discount_vnd integer not null,
  grand_total_vnd integer not null,
  eta_minutes integer not null,
  applied_voucher_codes jsonb not null default '[]'::jsonb,
  payment_method text not null,
  payment_is_paid boolean not null default false,
  payment_bank_code text,
  payment_bank_name text,
  payment_transfer_ref text,
  payment_bank_amount_vnd integer,
  payment_cash_amount_vnd integer,
  payment_paid_at timestamptz,
  delivery_address jsonb not null,
  group_room_name text,
  group_invite_code text,
  surcharge_reason text
);

-- 9. Order Items
create table if not exists public.order_items (
  id bigint generated by default as identity primary key,
  order_id text not null references public.orders(id) on delete cascade,
  item_id text not null,
  restaurant_id text not null,
  menu_item_id text not null,
  name text not null,
  unit_price_vnd integer not null,
  quantity integer not null,
  member_name text not null,
  note text
);

-- 10. Order Member Split-Bills
create table if not exists public.order_member_splits (
  id bigint generated by default as identity primary key,
  order_id text not null references public.orders(id) on delete cascade,
  member_name text not null,
  item_count integer not null,
  food_subtotal_vnd integer not null,
  delivery_share_vnd integer not null,
  discount_share_vnd integer not null,
  net_payable_vnd integer not null,
  is_paid boolean not null default false
);

-- 11. 1-Tap Food Condition Issue Reports
create table if not exists public.order_issue_reports (
  order_id text primary key references public.orders(id) on delete cascade,
  issue_type text not null,
  note text not null,
  reported_at timestamptz not null default now(),
  issued_voucher_code text not null,
  compensation_vnd integer not null
);

-- Indexes
create index if not exists idx_menu_items_restaurant on public.menu_items(restaurant_id);
create index if not exists idx_addresses_user on public.delivery_addresses(user_id, sort_order);
create index if not exists idx_vouchers_user on public.vouchers(user_id);
create index if not exists idx_orders_user_created on public.orders(user_id, created_at desc);
create index if not exists idx_order_items_order on public.order_items(order_id);
create index if not exists idx_order_splits_order on public.order_member_splits(order_id);

-- =============================================================================
-- Row Level Security (RLS)
-- =============================================================================

alter table public.profiles enable row level security;
alter table public.restaurants enable row level security;
alter table public.menu_items enable row level security;
alter table public.delivery_addresses enable row level security;
alter table public.vouchers enable row level security;
alter table public.cart_sessions enable row level security;
alter table public.cart_items enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.order_member_splits enable row level security;
alter table public.order_issue_reports enable row level security;

-- Public catalog read policies
drop policy if exists "restaurants_public_read" on public.restaurants;
create policy "restaurants_public_read"
  on public.restaurants for select
  to anon, authenticated
  using (true);

drop policy if exists "menu_items_public_read" on public.menu_items;
create policy "menu_items_public_read"
  on public.menu_items for select
  to anon, authenticated
  using (true);

-- Profiles: each user manages only their own profile
drop policy if exists "profiles_own_select" on public.profiles;
create policy "profiles_own_select"
  on public.profiles for select
  to authenticated
  using (auth.uid() = id);

drop policy if exists "profiles_own_insert" on public.profiles;
create policy "profiles_own_insert"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "profiles_own_update" on public.profiles;
create policy "profiles_own_update"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- User-owned tables
drop policy if exists "addresses_own_all" on public.delivery_addresses;
create policy "addresses_own_all"
  on public.delivery_addresses for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "vouchers_own_all" on public.vouchers;
create policy "vouchers_own_all"
  on public.vouchers for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "cart_sessions_own_all" on public.cart_sessions;
create policy "cart_sessions_own_all"
  on public.cart_sessions for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "cart_items_own_all" on public.cart_items;
create policy "cart_items_own_all"
  on public.cart_items for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "orders_own_all" on public.orders;
create policy "orders_own_all"
  on public.orders for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Order child tables: authorized via parent orders.user_id
drop policy if exists "order_items_own_all" on public.order_items;
create policy "order_items_own_all"
  on public.order_items for all
  to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.user_id = auth.uid()
    )
  );

drop policy if exists "order_splits_own_all" on public.order_member_splits;
create policy "order_splits_own_all"
  on public.order_member_splits for all
  to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.user_id = auth.uid()
    )
  );

drop policy if exists "order_reports_own_all" on public.order_issue_reports;
create policy "order_reports_own_all"
  on public.order_issue_reports for all
  to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.user_id = auth.uid()
    )
  );

-- =============================================================================
-- RPC Helpers & New-User Seeding Trigger
-- =============================================================================

-- Resolve email by Vietnamese phone number for email-or-phone login
create or replace function public.resolve_email_by_phone(p_phone text)
returns text
language sql
security definer
set search_path = public
as $$
  select email
  from public.profiles
  where phone = regexp_replace(trim(p_phone), '[\s\-]', '', 'g')
  limit 1;
$$;

revoke all on function public.resolve_email_by_phone(text) from public;
grant execute on function public.resolve_email_by_phone(text) to anon, authenticated;

-- Check email/phone availability before signUp for clear Vietnamese validation errors
create or replace function public.check_registration_availability(
  p_email text,
  p_phone text
)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_email text := lower(trim(p_email));
  v_phone text := regexp_replace(trim(p_phone), '[\s\-]', '', 'g');
begin
  if exists (select 1 from public.profiles where lower(email) = v_email) then
    return 'email_taken';
  end if;
  if exists (select 1 from public.profiles where phone = v_phone) then
    return 'phone_taken';
  end if;
  return 'ok';
end;
$$;

revoke all on function public.check_registration_availability(text, text) from public;
grant execute on function public.check_registration_availability(text, text) to anon, authenticated;

-- Automatically create profile + 5 Saigon delivery addresses + 7 starter vouchers
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_full_name text;
  v_phone text;
  v_email text;
begin
  v_email := lower(coalesce(new.email, ''));
  v_full_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
    nullif(split_part(v_email, '@', 1), ''),
    'Người dùng BếpNhanh'
  );
  v_phone := nullif(
    regexp_replace(coalesce(new.raw_user_meta_data ->> 'phone', ''), '[\s\-]', '', 'g'),
    ''
  );

  insert into public.profiles (id, full_name, email, phone, created_at)
  values (new.id, v_full_name, v_email, v_phone, coalesce(new.created_at, now()))
  on conflict (id) do nothing;

  insert into public.delivery_addresses (
    id, user_id, label, full_address, district, lat, lng, note, is_selected, sort_order
  ) values
    ('addr_q5_nvc', new.id, 'Nhà riêng', '227 Nguyễn Văn Cừ, Quận 5, TP.HCM', 'Quận 5', 10.7628, 106.6822, 'Gọi điện khi tới cổng chính', true, 0),
    ('addr_q1_nguyenhue', new.id, 'Văn phòng Q1', '68 Nguyễn Huệ, Quận 1, TP.HCM', 'Quận 1', 10.7742, 106.7001, 'Gửi lễ tân tầng trệt', false, 1),
    ('addr_q3_vts', new.id, 'Trường học Q3', '180 Võ Thị Sáu, Quận 3, TP.HCM', 'Quận 3', 10.7782, 106.6890, null, false, 2),
    ('addr_q10_ltk', new.id, 'Ký túc xá Q10', '268 Lý Thường Kiệt, Quận 10, TP.HCM', 'Quận 10', 10.7722, 106.6772, null, false, 3),
    ('addr_bt_nhc', new.id, 'Chung cư Bình Thạnh', '91 Nguyễn Hữu Cảnh, Bình Thạnh, TP.HCM', 'Bình Thạnh', 10.7798, 106.6986, 'Giao tại sảnh Park 2', false, 4)
  on conflict (id, user_id) do nothing;

  insert into public.vouchers (
    id, user_id, code, title, description, category,
    min_order_vnd, flat_discount_vnd, percent_off, max_discount_vnd,
    stackable, restaurant_id, expires_at, is_used, is_compensation
  ) values
    ('v_shop_15k', new.id, 'QUAN15K', 'Giảm 15.000đ tiền món', 'Đơn món từ 60.000đ · Cộng dồn được với mã Ship & Thanh toán.', 'shop', 60000, 15000, null, null, true, null, now() + interval '7 days', false, false),
    ('v_shop_35k', new.id, 'ANNGON35K', 'Giảm 35.000đ đơn nhóm', 'Đơn món từ 130.000đ · Cộng dồn được với mã Ship & Thanh toán.', 'shop', 130000, 35000, null, null, true, null, now() + interval '14 days', false, false),
    ('v_ship_15k', new.id, 'FREESHIP15', 'Giảm 15.000đ phí giao hàng', 'Đơn từ 40.000đ · Tự động cộng dồn với mã Quán.', 'shipping', 40000, 15000, null, null, true, null, now() + interval '14 days', false, false),
    ('v_ship_25k', new.id, 'FREESHIP25', 'Giảm 25.000đ phí giao & ưu tiên', 'Đơn từ 110.000đ · Áp dụng cả Giao ưu tiên 0 ghép đơn.', 'shipping', 110000, 25000, null, null, true, null, now() + interval '30 days', false, false),
    ('v_pay_10pct', new.id, 'VIETQR10', 'Giảm thêm 10% (tối đa 20.000đ)', 'Thanh toán không tiền mặt cho đơn từ 50.000đ · Cộng dồn được.', 'payment', 50000, null, 10, 20000, true, null, now() + interval '30 days', false, false),
    ('v_exclusive_60k', new.id, 'SIEUDEAL60K', 'Siêu mã độc quyền giảm 60.000đ', 'Đơn từ 180.000đ · Không cộng dồn (hệ thống tự so với combo cộng dồn).', 'shop', 180000, 60000, null, null, false, null, now() + interval '14 days', false, false),
    ('v_eatclean_20k', new.id, 'XANH20K', 'Ưu đãi Bếp Xanh giảm 20.000đ', 'Áp dụng riêng tại Bếp Xanh Eat Clean từ 70.000đ · Cộng dồn được.', 'shop', 70000, 20000, null, null, true, 'res_bep_xanh', now() + interval '14 days', false, false)
  on conflict (id, user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- =============================================================================
-- Role Grants (required for Supabase PostgREST anon & authenticated roles)
-- =============================================================================

grant usage on schema public to anon, authenticated;

grant select on public.restaurants, public.menu_items to anon, authenticated;

grant select, insert, update, delete on
  public.profiles,
  public.delivery_addresses,
  public.vouchers,
  public.cart_sessions,
  public.cart_items,
  public.orders,
  public.order_items,
  public.order_member_splits,
  public.order_issue_reports
to authenticated;

grant usage, select on all sequences in schema public to authenticated;
