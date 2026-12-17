@echo off
rem tdsgate quick launcher
rem Connect with: SERVER=127.0.0.1,14330  user sa  password Password123
rem (trust the self-signed certificate in your client)
rem Port 14330 (not 1433) because a real SQL Server installation on this
rem machine usually holds 1433 exclusively; change the PORT line below.
setlocal
set PORT=14330
cd /d "%~dp0"

rem Kill a leftover tdsgate.exe still LISTENING on %PORT%: a stale process
rem keeps serving old code while the new exe just fails to bind. Only a
rem process whose image name is tdsgate.exe is ever killed, so a foreign
rem app holding the port is left alone (our exe then reports it loudly).
for /f "tokens=5" %%P in ('netstat -aon -p tcp ^| findstr /C:":%PORT% " /C:"LISTENING"') do (
    tasklist /FI "PID eq %%P" /NH 2>nul | findstr /I /C:"tdsgate.exe" >nul 2>&1 && taskkill /F /PID %%P >nul 2>&1
)

tdsgate.exe -port %PORT% -db tdsgate.db -user sa -password Password123
pause
