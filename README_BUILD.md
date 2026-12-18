# คู่มือสร้างไฟล์ติดตั้ง Android (.apk) ด้วย GitHub Actions

โปรเจกต์ Flutter นี้ถูกตั้งค่าให้สร้างไฟล์ `app-release.apk` อัตโนมัติบน GitHub Actions โดยไม่ต้องติดตั้ง Android Studio หรือ `google-services.json` ในเครื่อง

## ขั้นตอนการอัปโหลดขึ้น GitHub และดาวน์โหลดไฟล์ APK

1. **สร้าง Repository ใหม่บน GitHub**
   - เข้าไปที่ [github.com](https://github.com) แล้วกด **New repository** (ตั้งชื่อเช่น `homework-list-android`)
   - เลือกเป็น Private หรือ Public ก็ได้ แล้วกด **Create repository**

2. **อัปโหลดไฟล์ทั้งหมดในโฟลเดอร์ `G:\AI_Workspace\HW APP`**
   - เปิด PowerShell หรือ Terminal ในโฟลเดอร์ `G:\AI_Workspace\HW APP` แล้วรันคำสั่ง:
     ```powershell
     git init
     git add .
     git commit -m "Initial Homework List Flutter Android app"
     git branch -M main
     git remote add origin https://github.com/<ชื่อผู้ใช้ของคุณ>/<ชื่อ-repo>.git
     git push -u origin main
     ```
   - *(หมายเหตุ: ตรวจสอบว่าไฟล์ `.github/workflows/build-apk.yml` ถูกอัปโหลดขึ้นไปด้วย)*

3. **รอระบบ GitHub Actions Build อัตโนมัติ**
   - เปิดหน้า Repository บน GitHub แล้วกดแท็บ **Actions**
   - เลือก Workflow ชื่อ **Build Android Release APK** (ใช้เวลาประมาณ 3–5 นาที)
   - ระบบจะรัน `flutter pub get`, `dart run flutter_launcher_icons`, `flutter analyze` และ `flutter build apk --release` ให้ครบทุกขั้นตอน

4. **ดาวน์โหลดไฟล์ `.apk` ไปติดตั้งบนมือถือ Android**
   - เมื่อ Build ขึ้นเครื่องหมายถูกสีเขียว (✓) ให้เลื่อนลงมาด้านล่างที่หัวข้อ **Artifacts**
   - กดดาวน์โหลด **homework-list-release-apk** (จะได้ไฟล์ `.zip` ที่ข้างในมี `app-release.apk`)
   - แตกไฟล์แล้วส่ง `app-release.apk` เข้ามือถือ Android เพื่อติดตั้งได้เลย

5. **ซิงก์ข้อมูลกับเว็บ / iOS PWA**
   - เปิดแอป **Homework List** บน Android -> ไปที่แท็บ **ซิงก์**
   - นำรหัส **Sync ID** จากหน้าเว็บ PWA มาวางในช่อง **"เชื่อมต่อรหัสซิงก์จากเครื่องอื่น"** แล้วกด **เชื่อมต่อ** ข้อมูลทั้งหมดจะซิงก์หากันทันที!
