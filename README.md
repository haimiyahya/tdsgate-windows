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

## Quick start

1. Download `tdsgate.exe` and `run_tdsgate.bat` into the same folder.
2. Double-click `run_tdsgate.bat`.

The bat runs:

```
tdsgate.exe -port 1433 -db tdsgate.db -user sa -password Password123
```

- Server listens on **0.0.0.0:1433** (loopback + LAN).
- Login: **sa** / **Password123** (edit the bat to change them).
- The SQLite database file `tdsgate.db` (plus `tdsgate.db-wal` / `-shm` while
  running) is created next to the exe.
- TLS: enabled by default with an auto-generated self-signed certificate —
  clients must use "trust server certificate" (see below).
- Windows Firewall may ask for permission on first run — allow it for private
  networks, or connect from the same machine only.

> Keep the console window open: closing it stops the server. The database is
> checkpointed on clean exit; data committed so far lives in `tdsgate.db`.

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
    "DRIVER={ODBC Driver 18 for SQL Server};SERVER=127.0.0.1,1433;"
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
  Windows networking/argument fixes, 2026-12-17).
- Fixes in this build vs the previous one:
  - **startup crash** (`error: Unexpected` right after the license banner):
    Zig 0.16's standard networking talks to the kernel's AFD device
    directly, which fails at listen time on Windows; this build routes
    all socket calls through plain winsock (`ws2_32`) instead.
  - **every login rejected (18456)** on a fresh database: string flag
    values (`-user`, `-password`, ...) pointed into a buffer the
    argument parser frees after boot on Windows; they are now copied
    at parse time.
- Verified end-to-end under Wine: boot, login, CREATE/INSERT/SELECT,
  ORDER BY, transactions, `sp_executesql`, exact DECIMAL wire cells.
- Command: `zig build -Dtarget=x86_64-windows-gnu -Dcpu=baseline -Doptimize=ReleaseSafe`
  (Zig 0.16.0; SQLite statically linked from `vendor/sqlite`).
