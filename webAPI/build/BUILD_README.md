# Bộ cài NamLoc Web API (giám sát phần mềm cân từ xa)

Một file `NamLoc_WebAPI_Setup_<yyyyMMdd>.exe` (có **mật khẩu**) cài:

- `NamLocAPI.exe`: backend FastAPI đã biên dịch bằng Nuitka (không kèm file `.py`)
- `webAPP`: giao diện Flutter, mở tại `http://<máy chủ>:8000/webapp/`
- ODBC Driver 17 for SQL Server (nếu máy chưa có)
- Chạy nền: Scheduled Task **NamLocAPI** (tài khoản SYSTEM, lúc khởi động máy). Task gọi `run_service.cmd`,
  chương trình dừng thì 10 giây sau tự chạy lại (vd lúc khởi động SQL Server chưa sẵn sàng).
- Firewall: mở TCP 8000
- `.env`: kết nối CSDL `datacanxe` của phần mềm cân, thư mục ảnh

Cài **sau** phần mềm cân (CanxeV3), trên máy chủ trạm cân.

## Đóng gói (máy dev)

Cần: Python 3.11, Visual Studio 2022 (C++ / MSVC cho Nuitka), Inno Setup 6.4+.

```powershell
powershell -ExecutionPolicy Bypass -File webAPI\build\build_setup.ps1
```

Kết quả: `webAPI\build\Output\NamLoc_WebAPI_Setup_<yyyyMMdd>.exe`.

- Tạo venv `.venv_build`, cài `requirements.txt` + Nuitka, biên dịch `main.py` → `build\dist\main.dist\`.
  Chỉ đóng gói lại (không biên dịch): `-SkipCompile`.
- `webAPP\config.js` trong bộ cài được sửa thành `apiBaseUrl: window.location.origin` (gọi API về chính
  máy đang mở trang). File trong repo giữ nguyên địa chỉ dùng khi phát triển.
- Mật khẩu bộ cài: `build\setup_password.local.txt` (hoặc `-SetupPassword`).
- Mật khẩu DB điền sẵn (tài khoản `clientapp` của phần mềm cân): `build\db_password.local.txt`
  (hoặc `-DbPassword`). Được mã hóa trong bộ cài.
- Các file `*.local.txt` không commit.
- Thiếu module khi chạy (`ModuleNotFoundError`): thêm `--include-package=<tên>` trong `build_setup.ps1`.

## Cài đặt (máy khách)

Chạy setup (quyền Administrator), nhập mật khẩu bộ cài, rồi:

| Trang | Mặc định |
|---|---|
| Máy chủ SQL / cổng | `127.0.0.1` / `1433` |
| Tài khoản / mật khẩu SQL | `clientapp` / (điền sẵn lúc đóng gói) |
| Thư mục ảnh | `C:\Picture` (phải trùng đường dẫn ảnh trong phần mềm cân, bảng `imageprocess`) |

Không dùng Windows Authentication: bộ cài phần mềm cân đã khóa tài khoản Windows khỏi `datacanxe`.

Cài lại / cập nhật: giữ cấu hình `.env` cũ. Cài im lặng:

```
NamLoc_WebAPI_Setup_<yyyyMMdd>.exe /VERYSILENT /SUPPRESSMSGBOXES /PASSWORD=<mật khẩu bộ cài>
    [/DBSERVER=127.0.0.1] [/DBUSER=clientapp] [/DBPASS=...] [/PICTURE=C:\Picture]
```

## Vận hành

```bat
schtasks /Query /TN NamLocAPI        :: trạng thái
schtasks /End /TN NamLocAPI & taskkill /F /IM NamLocAPI.exe   :: dừng
schtasks /Run /TN NamLocAPI          :: chạy
```

- Log: `C:\Program Files\NamLoc\WebAPI\Logs\api.log`
- Cấu hình: `C:\Program Files\NamLoc\WebAPI\.env` (chỉ Administrators/SYSTEM đọc được). Sửa xong thì dừng rồi chạy lại.
- Phần mềm cân gửi số cân realtime tới `http://localhost:8000/realtime/update` (file `webapi.config.json` cạnh `CanxeV2.exe`).
- Gỡ cài: Settings > Apps > NamLoc Web API (dừng chương trình, xóa task, firewall; giữ thư mục ảnh).
