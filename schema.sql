-- ============================================================
-- POS + ERP Schema สำหรับร้านขายเสื้อผ้า/ชุดมาสคอตออนไลน์
-- ============================================================

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------
-- 1) สินค้า (Products) — ตัวแม่ของ SKU
-- ---------------------------------------------------------
create table products (
  id uuid primary key default gen_random_uuid(),
  sku text unique not null,
  name text not null,
  category text,                 -- เช่น เสื้อยืด, ชุดมาสคอต, กระโปรง
  image_url text,
  cost_price numeric(12,2) default 0,   -- ต้นทุน
  base_price numeric(12,2) default 0,   -- ราคาขายตั้งต้น (ปรับต่อไซส์ได้ในตาราง product_sizes)
  is_active boolean default true,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- ---------------------------------------------------------
-- 2) ไซส์ต่อสินค้า (Product Sizes) — นี่คือ "stock จริง"
--    แต่ละสินค้ากำหนดไซส์เองได้อิสระ (80/90/100 หรือ S/M/L/XL หรือกำหนดเอง)
-- ---------------------------------------------------------
create table product_sizes (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products(id) on delete cascade,
  size_label text not null,          -- '80','90','100','S','M','L','XL', กำหนดเองได้
  price_override numeric(12,2),      -- ถ้าราคาต่างจาก base_price (เช่น ไซส์ใหญ่แพงกว่า) ใส่ตรงนี้ ไม่ใส่ = ใช้ base_price
  stock_qty integer not null default 0,
  sort_order integer default 0,
  created_at timestamptz default now(),
  unique (product_id, size_label)
);

create index idx_product_sizes_product on product_sizes(product_id);

-- ---------------------------------------------------------
-- 3) ช่องทางการขาย/แพลตฟอร์ม (Channels) — ตั้งค่า GP% และค่าส่งเริ่มต้นแยกกัน
-- ---------------------------------------------------------
create table channels (
  id uuid primary key default gen_random_uuid(),
  name text unique not null,         -- Shopee, Lazada, TikTok Shop, Facebook/Line/เว็บไซต์, หน้าร้าน
  gp_percent numeric(5,2) default 0, -- ค่าธรรมเนียมแพลตฟอร์ม % (หน้าร้าน = 0)
  default_shipping_cost numeric(12,2) default 0,
  is_active boolean default true,
  created_at timestamptz default now()
);

-- ---------------------------------------------------------
-- 4) บิล/ออเดอร์ (Orders)
-- ---------------------------------------------------------
create table orders (
  id uuid primary key default gen_random_uuid(),
  order_no text unique not null,     -- เลขบิล เช่น INV-20260901-001
  channel_id uuid references channels(id),
  customer_name text,
  customer_phone text,
  customer_address text,
  order_date timestamptz default now(),
  status text default 'pending' check (status in ('pending','paid','packed','shipped','completed','cancelled')),
  subtotal numeric(12,2) default 0,          -- รวมค่าสินค้าก่อนหักอะไร
  shipping_cost numeric(12,2) default 0,     -- ค่าส่ง (ดึงค่า default จาก channel มาตั้งต้น แก้ไขได้)
  gp_percent_snapshot numeric(5,2) default 0,-- เก็บ % ตอนออกบิล กันภายหลังไปแก้ channel แล้วบิลเก่าเพี้ยน
  gp_amount numeric(12,2) default 0,         -- ยอดค่า GP ที่แพลตฟอร์มหัก
  grand_total numeric(12,2) default 0,       -- ยอดที่ลูกค้าจ่าย = subtotal + shipping_cost
  net_total numeric(12,2) default 0,         -- ยอดที่ร้านได้จริงหลังหัก GP = grand_total - gp_amount
  notes text,
  created_at timestamptz default now()
);

create index idx_orders_channel on orders(channel_id);
create index idx_orders_date on orders(order_date);

-- ---------------------------------------------------------
-- 5) รายการสินค้าในบิล (Order Items)
-- ---------------------------------------------------------
create table order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders(id) on delete cascade,
  product_id uuid references products(id),
  product_size_id uuid references product_sizes(id),
  product_name_snapshot text,     -- กันกรณีแก้ชื่อสินค้าทีหลัง บิลเก่ายังถูกต้อง
  size_label_snapshot text,
  qty integer not null check (qty > 0),
  unit_price numeric(12,2) not null,
  line_total numeric(12,2) not null
);

create index idx_order_items_order on order_items(order_id);

-- ---------------------------------------------------------
-- 6) ประวัติการเคลื่อนไหวสต็อก (Stock Movements) — audit log
-- ---------------------------------------------------------
create table stock_movements (
  id uuid primary key default gen_random_uuid(),
  product_size_id uuid references product_sizes(id),
  change_qty integer not null,       -- ติดลบ = หัก, บวก = เพิ่ม
  movement_type text not null check (movement_type in ('sale','restock','adjustment','return','cancel')),
  ref_order_id uuid references orders(id),
  note text,
  created_at timestamptz default now()
);

create index idx_stock_movements_size on stock_movements(product_size_id);

-- ---------------------------------------------------------
-- 7) Trigger: หัก stock อัตโนมัติแบบ real-time เมื่อเพิ่มรายการในบิล
--    + log เข้า stock_movements อัตโนมัติ
-- ---------------------------------------------------------
create or replace function fn_deduct_stock_on_order_item()
returns trigger as $$
begin
  update product_sizes
  set stock_qty = stock_qty - new.qty
  where id = new.product_size_id;

  insert into stock_movements (product_size_id, change_qty, movement_type, ref_order_id, note)
  values (new.product_size_id, -new.qty, 'sale', new.order_id, 'หักสต็อกจากบิล ' || new.order_id);

  return new;
end;
$$ language plpgsql;

create trigger trg_deduct_stock
after insert on order_items
for each row execute function fn_deduct_stock_on_order_item();

-- ---------------------------------------------------------
-- 8) ข้อมูลตั้งต้น: ช่องทางขาย
-- ---------------------------------------------------------
insert into channels (name, gp_percent, default_shipping_cost) values
  ('Shopee', 5.0, 0),
  ('Lazada', 6.0, 0),
  ('TikTok Shop', 7.0, 0),
  ('Facebook/Line/เว็บไซต์ตัวเอง', 0, 50),
  ('หน้าร้าน', 0, 0);

-- ============================================================
-- 9) ผู้ใช้งาน / สิทธิ์การเข้าถึง (Owner vs Staff)
--    ใช้ Supabase Auth (auth.users) + ตาราง profiles เก็บ role
-- ============================================================
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  role text not null default 'staff' check (role in ('owner','staff')),
  created_at timestamptz default now()
);

-- สร้าง profile อัตโนมัติเมื่อมีการสมัครสมาชิกใหม่ (ตั้งต้นเป็น staff, ผู้ดูแลไปเปลี่ยนเป็น owner เองทีหลังได้)
create or replace function fn_handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, full_name, role)
  values (new.id, new.raw_user_meta_data->>'full_name', 'staff');
  return new;
end;
$$ language plpgsql security definer;

create trigger trg_on_auth_user_created
after insert on auth.users
for each row execute function fn_handle_new_user();

-- helper function เช็คว่าเป็นเจ้าของไหม
create or replace function fn_is_owner()
returns boolean as $$
  select exists (
    select 1 from profiles where id = auth.uid() and role = 'owner'
  );
$$ language sql security definer stable;

-- ---------------------------------------------------------
-- 10) เปิด Row Level Security ทุกตาราง
-- ---------------------------------------------------------
alter table products enable row level security;
alter table product_sizes enable row level security;
alter table channels enable row level security;
alter table orders enable row level security;
alter table order_items enable row level security;
alter table stock_movements enable row level security;
alter table profiles enable row level security;

-- profiles: ดูของตัวเองได้เสมอ, owner ดู/แก้ของทุกคนได้ (เช่นเลื่อนขั้น staff เป็น owner)
create policy "profiles_select_own_or_owner" on profiles for select
  using (auth.uid() = id or fn_is_owner());
create policy "profiles_update_owner_only" on profiles for update
  using (fn_is_owner());

-- products: ทุกคนที่ login แล้วดูได้, แก้ไข/เพิ่ม/ลบได้เฉพาะ owner
create policy "products_select_all" on products for select using (auth.role() = 'authenticated');
create policy "products_write_owner_only" on products for insert with check (fn_is_owner());
create policy "products_update_owner_only" on products for update using (fn_is_owner());
create policy "products_delete_owner_only" on products for delete using (fn_is_owner());

-- product_sizes: ทุกคนดูได้, staff แก้ stock_qty ได้ (รับของ/ปรับสต็อก), เพิ่ม/ลบไซส์ได้เฉพาะ owner
create policy "sizes_select_all" on product_sizes for select using (auth.role() = 'authenticated');
create policy "sizes_update_all_authenticated" on product_sizes for update using (auth.role() = 'authenticated');
create policy "sizes_insert_owner_only" on product_sizes for insert with check (fn_is_owner());
create policy "sizes_delete_owner_only" on product_sizes for delete using (fn_is_owner());

-- channels: ทุกคนดูได้ (ต้องเห็นตอนออกบิล), แก้ค่า GP%/ค่าส่งได้เฉพาะ owner
create policy "channels_select_all" on channels for select using (auth.role() = 'authenticated');
create policy "channels_write_owner_only" on channels for insert with check (fn_is_owner());
create policy "channels_update_owner_only" on channels for update using (fn_is_owner());
create policy "channels_delete_owner_only" on channels for delete using (fn_is_owner());

-- orders / order_items: ทุกคนที่ login แล้ว สร้างบิล+ดูบิลได้ (staff ออกบิลได้ปกติ), ลบบิลได้เฉพาะ owner
create policy "orders_select_all" on orders for select using (auth.role() = 'authenticated');
create policy "orders_insert_all" on orders for insert with check (auth.role() = 'authenticated');
create policy "orders_update_all" on orders for update using (auth.role() = 'authenticated');
create policy "orders_delete_owner_only" on orders for delete using (fn_is_owner());

create policy "order_items_select_all" on order_items for select using (auth.role() = 'authenticated');
create policy "order_items_insert_all" on order_items for insert with check (auth.role() = 'authenticated');
create policy "order_items_delete_owner_only" on order_items for delete using (fn_is_owner());

-- stock_movements: ทุกคนดู+เพิ่มได้ (log การเคลื่อนไหว), แก้ไข/ลบเฉพาะ owner
create policy "stock_moves_select_all" on stock_movements for select using (auth.role() = 'authenticated');
create policy "stock_moves_insert_all" on stock_movements for insert with check (auth.role() = 'authenticated');
create policy "stock_moves_delete_owner_only" on stock_movements for delete using (fn_is_owner());
