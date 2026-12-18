@echo off
rem tdsview launcher — the web GUI client for a tdsgate (or SQL Server) box.
rem Starts the web UI and opens it in your default browser.
rem Then fill in the connect form: host 127.0.0.1  port 14330  sa / Password123
setlocal
cd /d "%~dp0"
tdsview.exe -port 8010 -bind 127.0.0.1
pause
