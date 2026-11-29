@echo off
cd /d "%~dp0"

docker --version > nul 2>&1
IF %ERRORLEVEL% NEQ 0 (
    echo Docker is not installed. Install Docker Desktop first: https://docs.docker.com/desktop/setup/install/windows-install/
    pause
    exit /b 1
)
docker info > nul 2>&1
IF %ERRORLEVEL% NEQ 0 (
    echo Docker is installed but not running. Start Docker Desktop, wait until it says it is running, then try again.
    pause
    exit /b 1
)
IF NOT EXIST modules\TFN.mod (
    echo modules\TFN.mod is missing - this bundle looks incomplete.
    pause
    exit /b 1
)

set NEEDSETUP=0
IF NOT EXIST config\server.env set NEEDSETUP=1
IF /I "%~1"=="--reconfigure" set NEEDSETUP=1
IF "%NEEDSETUP%"=="1" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup.ps1"
    IF %ERRORLEVEL% NEQ 0 (
        pause
        exit /b 1
    )
)

IF NOT EXIST logs md logs

docker compose up -d
IF %ERRORLEVEL% NEQ 0 (
    echo Failed to start the server.
    pause
    exit /b 1
)

echo.
echo Server starting. Give it a minute, then connect via Direct Connect to this machine's IP address.
echo Logs: docker compose logs -f     Stop: stop.bat
pause
