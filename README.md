# tdsgate — Windows x64 build

**tdsgate** is a TDS (Tabular Data Stream) protocol server written in Zig: on the
wire it speaks MS-TDS, so SQL Server clients (SSMS, sqlcmd, ODBC/OLE DB, JDBC,
ADO.NET, pyodbc, ...) believe they are talking to Microsoft SQL Server. Storage
is SQLite (one database file), created on first boot.

This repo carries a **Windows x86_64** executable, cross-compiled with Zig
(`x86_64-windows-gnu`, ReleaseSafe, `-Dcpu=baseline` so it runs on any x64 CPU
from Nehalem/first-gen Opteron onward — no AVX required).

| File | Purpose |
|---|---|
| `tdsgate.exe` | the server (single file, no installer, no DLLs) |
| `run_tdsgate.bat` | double-click launcher with sane defaults |
| `tdsview.exe` | the web GUI client (connects to any TDS server over the wire) |
| `run_tdsview.bat` | double-click launcher for tdsview |

## Quick start

1. Download `tdsgate.exe` and `run_tdsgate.bat` into the same folder.
2. Double-click `run_tdsgate.bat`.

Before starting the server, the bat kills any leftover `tdsgate.exe` still
listening on the launcher port (a stale process from a previous session would
otherwise keep serving old code while the new exe fails to bind). Only a
process named `tdsgate.exe` is ever killed. Each build carries a **codename**
printed first in the console (`tdsgate boot: codename ...`) — compare it
against the release notes to confirm you are running the latest build.

The bat runs:

```
tdsgate.exe -port 14330 -db tdsgate.db -user sa -password Password123
```

- Server listens on **0.0.0.0:14330** (loopback + LAN). The launcher uses
  14330 rather than SQL Server's default 1433 because an installed SQL Server
  holds 1433 exclusively; edit the bat if 1433 is free on your machine.
- Login: **sa** / **Password123** (edit the bat to change them).
- The SQLite database file `tdsgate.db` (plus `tdsgate.db-wal` / `-shm` while
  running) is created next to the exe.
- TLS: enabled by default with an auto-generated self-signed certificate —
  clients must use "trust server certificate" (see below).
- Windows Firewall may ask for permission on first run — allow it for private
  networks, or connect from the same machine only.

> Keep the console window open: closing it stops the server. The database is
> checkpointed on clean exit; data committed so far lives in `tdsgate.db`.

## tdsview — web GUI client

`tdsview.exe` is a browser-based query GUI: start it (double-click
`run_tdsview.bat`), it opens `http://127.0.0.1:8010/` in your browser, and
you fill in the connect form — host `127.0.0.1`, port `14330`, login
`sa` / `Password123`. It speaks the same TDS protocol, so it can also point
at any other TDS server. It is purely a client: it stores nothing and binds
only to loopback.

## Connecting

**SSMS** (SQL Server Management Studio): Server name `127.0.0.1`, SQL Login
`sa` / `Password123`, and under *Options → Connection* enable **Trust server
certificate** (Encryption stays *Optional*/*Mandatory*, both work against the
self-signed cert once trusted).

**sqlcmd** (ships with SSMS or the ODBC drivers):

```
sqlcmd -S 127.0.0.1 -U sa -P Password123 -C -Q "SELECT @@VERSION"
```

(`-C` = trust the self-signed certificate.)

**pyodbc / ODBC Driver 18**:

```python
import pyodbc
cn = pyodbc.connect(
    "DRIVER={ODBC Driver 18 for SQL Server};SERVER=127.0.0.1,14330;"
    "UID=sa;PWD=Password123;TrustServerCertificate=yes;")
```

Note the comma form for the port (`SERVER=host,port`) — ODBC 18 ignores
`PORT=` in the DSN.

## Useful flags

| Flag | Meaning |
|---|---|
| `-port <n>` | listen port — **required** (there is no default) |
| `-user <u>` / `-password <p>` | login credentials; password is **empty** if omitted |
| `-db <file>` | SQLite database path (default `master`) |
| `-tls <true\|false>` | offer TLS in PRELOGIN (default `true`) |
| `-max-connections <n>` | connection cap (default 256) |
| `-idle-minutes <n>` | auto-exit after n idle minutes (0 = off) |

Run `tdsgate.exe --help` for the full list (proxy mode, replication,
instances mode, etc.).

## Edition note

Without a license key the server runs as **DEV tier**: full SQL surface, TLS,
and all engines, capped at 20 GB per database and 8 concurrent connections.
It is not for production use unlicensed.

## Build provenance

- Built from `haimiyahya/tdsgate` master (`639fc372` working tree + the
  Windows networking/argument/boot/SSMS-connect fixes, 2026-12-17). Binary
  prints `tdsgate boot: windows x64 winsock build 2026-12-17c` at startup.
- Fixes in this build vs the previous one:
  - **startup crash** (`error: Unexpected` right after the license banner):
    Zig 0.16's standard networking talks to the kernel's AFD device
    directly, which fails at listen time on Windows; this build routes
    all socket calls through plain winsock (`ws2_32`) instead.
  - **every login rejected (18456)** on a fresh database: string flag
    values (`-user`, `-password`, ...) pointed into a buffer the
    argument parser frees after boot on Windows; they are now copied
    at parse time.
  - **`error: Unexpected` still at startup, after the cap banner**: a
    refused listen (winsock 10013 WSAEACCES — port held exclusively by a
    real SQL Server, or inside an OS excluded port range) mapped to a
    bare Unexpected. The build maps it to "address in use", prints
    `cannot listen on 0.0.0.0:<port>: AddressInUse (winsock error NNNN)`
    before exiting, and the launcher now uses port 14330 to steer clear
    of an installed SQL Server's 1433.
  - **SSMS connect fails with "Object cannot be cast from DBNull to
    other types" (mscorlib)**: SSMS's server-information probe reads
    `SERVERPROPERTY('EditionID')` and casts it to Int64; the server
    answered NULL. `EditionID` now returns the tier-paired edition id
    from Microsoft's SERVERPROPERTY documentation (Developer -2117995310
    / Standard -1534726760 / Enterprise 1804890536).
- Verified end-to-end under Wine: boot, login, CREATE/INSERT/SELECT,
  ORDER BY, transactions, `sp_executesql`, exact DECIMAL wire cells; a
  second instance on the same port prints the new listen diagnostic
  (winsock error 10013) and exits cleanly; the full SSMS
  ServerInformation probe (3 result sets, EditionID included) returns
  exactly what SMO casts.
- Command: `zig build -Dtarget=x86_64-windows-gnu -Dcpu=baseline -Doptimize=ReleaseSafe`
  (Zig 0.16.0; SQLite statically linked from `vendor/sqlite`).
  `tdsgate.exe` 6,456,832 bytes, md5 `e1020af12286854ec95688339f4cdb61`.
