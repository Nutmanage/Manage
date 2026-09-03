# Nobita POS &amp; ERP

ระบบจัดการสต็อกและออกบิลสำหรับร้านขายเสื้อผ้า/ชุดมาสคอตออนไลน์ — React + Supabase

## ✅ สิ่งที่ทำเสร็จแล้ว

- **ฐานข้อมูล (Supabase)**: สร้างและใช้งานได้จริงแล้ว โปรเจกต์ `POS ERP`
  (`https://tphayuafwxktidnwaabn.supabase.co`) — ตาราง products, product_sizes,
  channels, orders, order_items, stock_movements, profiles พร้อม Row Level
  Security แยกสิทธิ์ Owner/Staff และ Trigger หัก stock อัตโนมัติแบบ real-time
- **หน้าเว็บ (React)**:
  - เข้าสู่ระบบ / สมัครสมาชิก
  - แดชบอร์ดภาพรวม (สต็อกรวม, ใกล้หมด, หมด, ยอดขายวันนี้)
  - สต็อกสินค้าแบบ Matrix View — เพิ่ม/ลบ/แก้ไขสินค้าและไซส์ได้เอง, filter ตามหมวดหมู่/สถานะสต็อก/ค้นหา
  - ออกบิล — เลือกสินค้า+ไซส์ ระบบตรวจสต็อกให้อัตโนมัติ, คำนวณค่า GP% และค่าส่งตามช่องทางที่เลือก, ออกใบเสร็จพิมพ์ได้
  - ประวัติออเดอร์ — filter ตามช่องทาง/สถานะ, อัปเดตสถานะ, ยกเลิกบิล (คืนสต็อกอัตโนมัติ)
  - ตั้งค่าช่องทางขาย — แก้ไข GP%/ค่าส่งเริ่มต้นของ Shopee, Lazada, TikTok Shop, Facebook/Line/เว็บไซต์, หน้าร้าน หรือเพิ่มช่องทางใหม่
  - จัดการผู้ใช้งาน — เลื่อน/ลดสิทธิ์ Owner ↔ Staff

## 🚀 เริ่มใช้งานในเครื่องตัวเอง

```bash
npm install
npm run dev
```

ไฟล์ `.env` มีค่า Supabase URL/Key จริงใส่ไว้ให้แล้ว (ปลอดภัยที่จะ commit ขึ้น GitHub
เพราะเป็น "anon/publishable key" ที่ออกแบบมาให้เปิดเผยได้ ความปลอดภัยจริงอยู่ที่ Row
Level Security ฝั่งฐานข้อมูล) ถ้าต้องการใช้โปรเจกต์ Supabase อื่น แก้ค่าที่ไฟล์นี้ได้เลย

## 📤 นำขึ้น GitHub (repo: Nutmanage/Manage)

ผมไม่มีตัวเชื่อมต่อ GitHub ในเซสชันนี้ ให้ทำตามขั้นตอนนี้จากเครื่องคุณ:

```bash
git init
git add .
git commit -m "Initial commit: Nobita POS/ERP"
git remote add origin https://github.com/Nutmanage/Manage.git
git branch -M main
git push -u origin main
```

## 🌐 Deploy ให้เป็นเว็บไซต์ออนไลน์

แนะนำ **Vercel** หรือ **Netlify** (ฟรีสำหรับทีมเล็ก, เชื่อมกับ GitHub ได้โดยตรง):

1. ไปที่ [vercel.com](https://vercel.com) → New Project → เลือก repo `Nutmanage/Manage`
2. Framework Preset: **Vite**
3. ตั้งค่า Environment Variables (Settings → Environment Variables):
   - `VITE_SUPABASE_URL` = `https://tphayuafwxktidnwaabn.supabase.co`
   - `VITE_SUPABASE_ANON_KEY` = (ค่าจากไฟล์ `.env`)
4. กด Deploy — เสร็จแล้วจะได้ลิงก์เว็บที่ทีมเข้าใช้งานพร้อมกันได้ทันที

## 👤 ตั้งค่าผู้ใช้งานคนแรก (สำคัญ)

ผู้ใช้ใหม่ทุกคนจะได้สิทธิ์ **Staff** เป็นค่าเริ่มต้นเสมอ (เพื่อความปลอดภัย) ต้องมีคนตั้งเป็น
**Owner** ก่อนถึงจะจัดการราคา/สินค้า/ช่องทางขายได้ครบ:

1. เปิดเว็บ → กด "สมัครสมาชิก" → สมัครด้วยอีเมลของเจ้าของร้าน
2. ⚠️ ถ้า Supabase ตั้งค่าให้ต้องยืนยันอีเมลก่อน (ค่าเริ่มต้นของ Supabase) ให้เช็คอีเมลและกดลิงก์ยืนยันก่อนเข้าสู่ระบบ
   หรือปิดการยืนยันอีเมลได้ที่ Supabase Dashboard → Authentication → Sign In / Providers → Email → ปิด "Confirm email" (เหมาะกับทีมภายในที่ไม่ต้องการขั้นตอนนี้)
3. แจ้งอีเมลที่สมัครกลับมาในแชทนี้ ผมจะตั้งให้เป็น Owner ให้ทันทีผ่านฐานข้อมูล
   (หรือทำเองได้ที่ Supabase Dashboard → Table Editor → ตาราง `profiles` → แก้ค่า `role` เป็น `owner`)

## 🧱 โครงสร้างข้อมูล

ดูรายละเอียดเต็มได้ที่ `schema.sql` — สรุปแนวคิดสำคัญ:

- **ไซส์ = สต็อกจริง**: ตาราง `product_sizes` แต่ละแถวคือ 1 ไซส์ของ 1 สินค้า กำหนดไซส์เอง
  ได้อิสระ (ไม่ผูกกับชุดไซส์ตายตัว) หน้า Matrix จะรวมไซส์ทั้งหมดที่มีในระบบมาเป็นคอลัมน์อัตโนมัติ
- **หัก stock แบบ real-time**: ทำที่ระดับฐานข้อมูล (Postgres trigger) ไม่ใช่แค่ฝั่งเว็บ
  ดังนั้นแม่นยำแม้เปิดใช้พร้อมกันหลายเครื่อง/หลายคน
- **การคำนวณยอดบิล**: `ยอดสินค้ารวม (subtotal)` → หัก `GP%` ตามช่องทาง = `gp_amount` →
  `ยอดที่ลูกค้าจ่าย (grand_total) = subtotal + ค่าส่ง` → `ยอดสุทธิร้านได้รับ (net_total) =
  subtotal − gp_amount + ค่าส่ง` (สมมติฐาน: ค่า GP ของแพลตฟอร์มคิดจากราคาสินค้าเท่านั้น
  ไม่รวมค่าส่ง — ถ้าธุรกิจจริงคำนวณต่างจากนี้ แจ้งได้ ปรับสูตรให้ได้)
- **สิทธิ์ผู้ใช้**: Owner จัดการสินค้า/ราคา/ช่องทางขาย/ผู้ใช้งานได้ทั้งหมด, Staff ออกบิลและ
  ปรับจำนวนสต็อกได้ แต่เพิ่ม/ลบสินค้า, แก้ราคา, หรือแก้ค่า GP/ค่าส่งไม่ได้

## 📁 โครงสร้างโปรเจกต์

```
src/
  components/     หน้าต่างๆ และ modal ทั้งหมด
  contexts/       AuthContext (session, role)
  lib/format.js   ฟังก์ชันช่วยจัดรูปแบบตัวเลข/ไซส์/เลขบิล
  supabaseClient.js
schema.sql        โครงสร้างฐานข้อมูลฉบับเต็ม (ใช้ apply ซ้ำกับโปรเจกต์ Supabase อื่นได้)
```
