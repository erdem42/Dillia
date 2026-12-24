@echo off
chcp 65001 >nul
setlocal

set "ADMIN_DIR=%~dp0"
cd /d "%ADMIN_DIR%.."

echo ===================================================
echo   Dillia Admin Paneli Baslatiliyor (localhost)
echo ===================================================

set "VENV_DIR=%ADMIN_DIR%.venv"
set "VENV_PY=%VENV_DIR%\Scripts\python.exe"

if not exist "%VENV_PY%" (
    echo [1/2] Ilk kurulum: Python sanal ortami olusturuluyor...
    python -m venv "%VENV_DIR%"
    if errorlevel 1 (
        echo HATA: Python bulunamadi veya sanal ortam olusturulamadi.
        pause
        exit /b 1
    )
)

"%VENV_PY%" -c "import fastapi, uvicorn, multipart, dotenv, boto3" >nul 2>&1
if errorlevel 1 (
    echo [2/2] Gerekli Python paketleri yukleniyor...
    "%VENV_PY%" -m pip install --upgrade pip >nul
    "%VENV_PY%" -m pip install -r "%ADMIN_DIR%requirements.txt"
    if errorlevel 1 (
        echo HATA: Paketler yuklenemedi. Internet baglantinizi kontrol edin.
        pause
        exit /b 1
    )
)

echo.
echo Panel adresi: http://127.0.0.1:8765
echo Kapatmak icin bu pencereyi kapatabilir veya Ctrl+C tuslayabilirsiniz.
echo.

start "" "http://127.0.0.1:8765"
"%VENV_PY%" -m uvicorn admin.app:app --host 127.0.0.1 --port 8765
pause
