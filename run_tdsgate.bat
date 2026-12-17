@echo off
rem tdsgate quick launcher
rem Connect with: SERVER=127.0.0.1,14330  user sa  password Password123
rem (trust the self-signed certificate in your client)
rem Port 14330 (not 1433) because a real SQL Server installation on this
rem machine usually holds 1433 exclusively; change -port below if you prefer.
cd /d "%~dp0"
tdsgate.exe -port 14330 -db tdsgate.db -user sa -password Password123
pause
