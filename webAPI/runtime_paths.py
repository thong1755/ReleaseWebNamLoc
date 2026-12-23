"""
Giải quyết đường dẫn runtime cho cả 2 trường hợp:
  - Chạy bằng Python bình thường (dev):      base = thư mục chứa file .py
  - Chạy bản đã biên dịch bằng Nuitka/.exe:  base = thư mục chứa file .exe

Dùng chung cho main.py và database.py để tìm .env và thư mục webAPP cho đúng,
kể cả khi chạy dưới dạng Windows Service (thư mục làm việc có thể khác).
"""
import sys
import pathlib

# Khi chạy nền (Scheduled Task / Service), stdout bị chuyển ra file log với mã hoá
# mặc định của Windows (cp1252): print() có tiếng Việt/emoji sẽ lỗi và làm sập
# chương trình. Ép UTF-8 và thay ký tự không ghi được thay vì báo lỗi.
for _stream in (sys.stdout, sys.stderr):
    try:
        _stream.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass

# Nuitka đặt thuộc tính __compiled__ cho mỗi module đã biên dịch.
# PyInstaller đặt sys.frozen = True. Bắt cả hai cho chắc.
_FROZEN = bool(getattr(sys, "frozen", False) or globals().get("__compiled__"))


def app_dir() -> pathlib.Path:
    """Thư mục gốc của ứng dụng (chứa .exe khi đã đóng gói, chứa .py khi dev)."""
    if _FROZEN:
        return pathlib.Path(sys.executable).resolve().parent
    return pathlib.Path(__file__).resolve().parent


def env_path() -> pathlib.Path:
    """Đường dẫn file .env (luôn nằm cạnh .exe / cạnh main.py)."""
    return app_dir() / ".env"


def webapp_dir() -> pathlib.Path:
    """Thư mục Flutter webAPP.

    - Bản đóng gói: webAPP nằm cạnh .exe  ->  <app_dir>/webAPP
    - Khi dev:      webAPP là thư mục anh em của webAPI  ->  <app_dir>/../webAPP
    """
    if _FROZEN:
        return app_dir() / "webAPP"
    return app_dir().parent / "webAPP"
