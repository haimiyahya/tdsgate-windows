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

- Built from `haimiyahya/tdsgate` master (`0034bb08`, 2026-12-28),
  cross-compiled with `zig build -Dtarget=x86_64-windows
  -Dcpu=baseline` (Zig 0.16.0, ReleaseSafe default; SQLite statically
  linked from `vendor/sqlite`). Binary prints
  `tdsgate boot: codename sneaky-meerkat` followed by
  `tdsgate boot: windows x64 winsock build 2026-12-28a` at startup.
  `tdsgate.exe` 6,585,856 bytes, md5 `c530a8bbb530582eecc854a85cbf474b`.
- Vs the 2026-12-27 refresh (`mighty-falcon`, `2a1e2a28`): two commits —
  (1) **BHP batch** — quota decimal echo-descale, month-floor bare-0,
  alias scale chase, logical constraint echoes; (2) **catalog** —
  `OBJECT_ID('[db].[schema].[obj]')` resolves 3-part names via the new
  `tds_dbid_by_name` fn, and char-family columns land `COLLATE NOCASE`
  by default (SQL Server CI law) at CREATE TABLE / ALTER TABLE ADD.
- Fixes in this build vs 2026-12-18 (`ae2cd42`):
  - **decimal descale family**: SUM over column expressions and
    derived-table aliases descales (settle BatchInfo amounts were x100);
    `COALESCE(col, 0)` arithmetic operands descale through CASE/CAST
    wrappers; `CONVERT/CAST(varchar, decimal colref)` descales in joins;
    CAST/CONVERT decimal → int over mixed-scale CASE arms (including
    view-baked bodies) returns the true magnitude — aggregates like
    `MAX(Quota)` over such views no longer rescale or overflow.
  - **pre-7.3A MDAC wire family** (SQLOLEDB era clients): u16 UserType,
    4-byte rowcount, negotiated ack version; bare UCS-2LE batches parse
    raw.
  - **WHILE loops run to completion** — the silent 10000-iteration cap
    is gone.
  - **keyword-shaped colrefs** (`Limit`, `Using`, ...) parse bare;
    `USING` parses as a name.
  - **fast DDL**: CREATE TABLE ~45 ms / CREATE INDEX ~48 ms at 252
    tables (was 0.7–1.7 s each); DROP TABLE remains a full sweep
    (~0.8 s).
  - **alias-qualified UPDATE SET targets** (`SET c.col = ...`) strip on
    the engine-direct route (lone-flight UPDATEs no longer 102).
  - smaller: table variables keep the IDENTITY property; 8-digit
    yyyymmdd parses as a datetime; named-transaction ROLLBACK no longer
    false-3903; ALTER PROCEDURE/FUNCTION on a missing object raises
    15151; alias `C` after a comma join parses; CONVERT styles render
    as varchar (120/126 verified); OBJECT_METADATA id lookups db-scope
    to the session db; decimal division truncation law.
- Same binary ships in the bhpcashcard-kit bundle, where it was verified
  against the BHP production snapshot (view re-bake, 31,381-account proc
  scan, 67,510-row full view scan) and by the tdsgate suite gate
  (go_tests 1024/1024, dacfx 67/0, smo 69/69, engine_matrix 80/80,
  liquibase 15/15).
