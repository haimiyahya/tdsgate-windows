@echo off
rem tdsgate quick launcher
rem Connect with: SERVER=127.0.0.1,1433  user sa  password Password123
rem (trust the self-signed certificate in your client)
cd /d "%~dp0"
tdsgate.exe -port 1433 -db tdsgate.db -user sa -password Password123
pause
