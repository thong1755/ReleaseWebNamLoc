# Đóng gói NamLoc Web API thành bộ cài (giấu source)

Quy trình tạo ra **1 file `NamLoc_Setup.exe`** cho khách chạy 1 lần là xong:
backend đã biên dịch (`.exe`, không đọc được source) + Flutter webAPP + driver ODBC +
tự chạy nền dưới dạng **Windows Service**.

```
[ build_nuitka.bat ]  →  NamLocAPI.exe (Nuitka, machine code)
          +  webAPP (Flutter, đã build)
          +  msodbcsql.msi + nssm.exe
                     │
             [ installer.iss (Inno Setup) ]
                     │
                     ▼
            NamLoc_Setup.exe   ← gửi cho khách
```

---

## 0. Chuẩn bị trên MÁY DEV (chỉ làm 1 lần)

| Cần | Lấy ở đâu |
|-----|-----------|
| **Python 3.11** (đã có sẵn trong repo) | — |
| **Inno Setup 6** | https://jrsoftware.org/isdl.php |
| **nssm.exe** (quản lý service) | https://nssm.cc/download → lấy `win64\nssm.exe` → đặt vào thư mục `build\` |
| **msodbcsql.msi** (driver SQL Server) | Microsoft (ODBC Driver 17 for SQL Server) → đổi tên thành `msodbcsql.msi` → đặt vào `build\` |

> Repo đã có sẵn `webAPI\msodbcsql.msi`. Bạn có thể copy nó vào `build\` và đổi tên:
> `copy ..\msodbcsql.msi build\msodbcsql.msi`

Nuitka cần C compiler — lần build đầu nó **tự tải MinGW64** (cần Internet, có thể mất 10–20 phút).

---

## 1. Build backend thành .exe

```bat
cd webAPI\build
build_nuitka.bat
```

Xong sẽ ra: `webAPI\build\dist\main.dist\NamLocAPI.exe` (kèm thư viện + `webAPP`).

**Kiểm tra nhanh trước khi đóng gói** (chạy thử exe):
```bat
cd dist\main.dist
NamLocAPI.exe
```
Mở trình duyệt `http://localhost:8000/docs` — nếu lên là OK. Nhấn Ctrl+C để dừng.

> Nếu khi chạy báo `ModuleNotFoundError: <ten>` → mở `build_nuitka.bat`, thêm 1 dòng
> `  --include-package=<ten> ^` rồi build lại. (Nuitka đôi khi bỏ sót module import động.)

---

## 2. Tạo bộ cài setup.exe

1. Mở `build\installer.iss` bằng **Inno Setup Compiler**.
2. Bấm **Build** (Ctrl+F9).
3. Ra file: `webAPI\build\Output\NamLoc_Setup.exe` → đây là file gửi khách.

---

## 3. Cấu hình kết nối DB (chuỗi kết nối)

File cấu hình là `.env`. Có 2 cách:

- **Cách A – mỗi khách sửa tay:** bộ cài tự tạo `.env` từ `env.template` khi cài. Sau khi cài,
  mở `C:\Program Files\NamLoc\.env`, điền `DB_SERVER / DB_USERNAME / DB_PASSWORD...`, rồi khởi động lại service.
- **Cách B – nhúng sẵn (khuyên dùng khi muốn giấu luôn thông tin DB):** trước **bước 2**, tạo sẵn file
  `.env` đúng cấu hình khách rồi copy vào `build\dist\main.dist\`. Khi đó setup đã có sẵn cấu hình,
  khách không phải nhập gì.

> ⚠️ Lưu ý trung thực về bảo mật: `.env` là file text. Nuitka giấu được **source code Python**,
> nhưng **không** mã hoá `.env`. Đặt trong `C:\Program Files\` (chỉ admin ghi/đọc được) là mức bảo vệ
> thực tế cho sản phẩm cài local. Nếu cần giấu triệt để mật khẩu DB, phải mã hoá `.env` hoặc dùng
> Windows Authentication (không lưu mật khẩu) — nói mình nếu muốn làm thêm bước này.

---

## 4. Vận hành trên máy khách (sau khi cài)

Service tên **NamLocAPI**, tự chạy khi mở máy.

```bat
sc query NamLocAPI            :: xem trạng thái
net stop NamLocAPI            :: dừng
net start NamLocAPI           :: chạy
```
Log ghi ở `C:\Program Files\NamLoc\Logs\api.log` và `api-error.log`.

Gỡ cài: **Control Panel → Programs → NamLoc Web API → Uninstall** (tự dừng + gỡ service + xoá rule firewall).

---

## Những gì KHÔNG còn cần gửi cho khách nữa
Sau khi chuyển sang bộ cài này, bỏ được: `python-3.11.9-amd64.exe`, các file `.bat`/`.vbs`,
`requirements.txt`, và **toàn bộ file `.py`** — khách chỉ nhận `NamLoc_Setup.exe`.
