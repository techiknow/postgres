Analyzed SKILL.md:L1-103
Ran list repository files
Ran run Phase 1 static analysis scans
Ran check git provenance and container files
Checked task Run Phase 1 static analysis scans
Ran check binaries, CI files, and git branches
Ran audit build scripts for suspicious commands
Ran audit git committers, hooks, binaries, and containers
Ran audit HTTP/libcurl egress in scripts and C source
Ran audit shell execution and privilege handling
Analyzed Dockerfile:L1-77
Analyzed pg-ci.yml:L1-120
Analyzed Makefile:L1-41
Analyzed GNUmakefile.in:L1-137
Analyzed main.c:L445-495
Analyzed oauth-curl.c:L1820-1870
Ran verify binary blob, OAuth debug flag, and local file reads

All audit phases are complete. Here is the pre-flight security analysis report for this repository.

### 1. Executive Verdict: `SAFE`

This repository is a clean, unmodified mirror of upstream PostgreSQL (`20devel`, `master` at commit `a176886ac1`) with no backdoors, no unauthorized telemetry, no malicious build hooks, no active `.git/hooks`, and no suspicious binaries (the sole `.bin` file, [MSG00001.bin](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/bin/pgevent/MSG00001.bin), is a verified 28-byte Windows Event Log message table containing `%1\r\n`). All detected network, shell-execution, and container findings are standard, opt-in PostgreSQL administrative, client, or CI-only features.

---

### 2. Network Egress Inventory

Default builds (`./configure && make` or `meson setup && ninja`) and default local server execution perform **zero unsolicited outbound egress and zero telemetry**. All network activity is strictly opt-in or user-configured:

| Destination | Protocol | Trigger / Scope | Payload / Purpose | Source |
| --- | --- | --- | --- | --- |
| User/server-configured OAuth discovery, device-authz, and token URIs | HTTPS (HTTP only if `PGOAUTHDEBUG=UNSAFE` is set) via `libcurl` | Runtime opt-in (`--with-libcurl` / `-Dlibcurl=enabled` + OAuth connection) | OAuth discovery GET, client credentials/device codes, and token exchange POSTs | [oauth-curl.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/interfaces/libpq-oauth/oauth-curl.c#L1820-L1865), [oauth-curl.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/interfaces/libpq-oauth/oauth-curl.c#L2160-L2532) |
| User-configured PostgreSQL / LDAP / Kerberos hosts | TCP / TLS / Unix sockets | Runtime opt-in (`libpq`, `postgres_fdw`, `dblink`, replication, LDAP/GSSAPI auth) | PostgreSQL wire protocol / auth handshakes | [fe-connect.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/interfaces/libpq/fe-connect.c) |
| `https://www.unicode.org/Public/<version>/ucd/<file>` | HTTPS via `wget` | Maintainer-only `update-unicode` build target (never run during normal builds) | Downloads Unicode character tables | [Makefile](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/common/unicode/Makefile#L34), [meson.build](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/common/unicode/meson.build#L7-L19) |
| `https://github.com/macports/macports-base/releases/download/...` | HTTPS via `curl` | CI-only macOS provisioning script | Downloads MacPorts `.pkg` | [ci_macports_packages.sh](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/tools/ci/ci_macports_packages.sh#L31-L61) |
| `ghcr.io/anarazel/pg-vm-images/main/...` | HTTPS (OCI registry) | CI / OSS Scanner container builds only | Pulls Debian Trixie CI base images | [pg-ci.yml](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/.github/workflows/pg-ci.yml#L106-L108), [Dockerfile](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/tools/oss-scanner/Dockerfile#L25-L27) |

---

### 3. High-Severity Findings Table

No Critical or High-severity malicious findings were identified. The following Medium-severity inherent/CI attack-surface items require awareness during deployment or testing:

| Severity (Crit / High / Med) | Audit Vector | File & Line | Code Snippet / Mechanism | Exploitation / Risk Analysis |
| --- | --- | --- | --- | --- |
| **Med** | Privilege Escalation & Container Sandboxing | [Dockerfile](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/tools/oss-scanner/Dockerfile#L25-L27), [Dockerfile](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/tools/oss-scanner/Dockerfile#L77) | `ARG CONTAINER_LINUX_CI=linux_debian_trixie_ci:latest` ... `USER root` | CI/OSS-scanner Dockerfile pulls an unpinned `:latest` image tag and switches back to `USER root` at the end of the image. Do not reuse this Dockerfile as a runtime base image without pinning a digest and dropping to an unprivileged user. |
| **Med** | Dynamic Code Execution | [copyto.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/backend/commands/copyto.c#L1201), [copyfrom.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/backend/commands/copyfrom.c#L1887), [shell_archive.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/backend/archive/shell_archive.c#L81), [xlogarchive.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/backend/access/transam/xlogarchive.c#L178), [be-secure-common.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/backend/libpq/be-secure-common.c#L61), [basebackup_to_shell.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/contrib/basebackup_to_shell/basebackup_to_shell.c#L268) | `OpenPipeStream(...)` (`popen()`) and `system(...)` for `COPY ... PROGRAM`, `archive_command`, `restore_command`, `ssl_passphrase_command`, and `basebackup_to_shell` | Intended PostgreSQL administrative features gated to superusers / `pg_execute_server_program` / server config. Any untrusted SQL superuser or write access to `postgresql.conf` grants OS command execution as the `postgres` OS user. |
| **Med** | Network Egress / Transport Security | [oauth-curl.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/interfaces/libpq-oauth/oauth-curl.c#L1839-L1843), [oauth-debug.h](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/interfaces/libpq/oauth-debug.h#L38-L82) | `if (actx->debug_flags & OAUTHDEBUG_UNSAFE_HTTP) protos = unsafe;` controlled by `getenv("PGOAUTHDEBUG")` | Setting `PGOAUTHDEBUG=UNSAFE` downgrades `libcurl` from HTTPS-only to `https,http`, exposing OAuth tokens/credentials in cleartext. Ensure `PGOAUTHDEBUG` is unset outside local test harnesses. |

*(Verified benign static-scan hits: `/etc/passwd` in [xml.sql](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/test/regress/sql/xml.sql#L406) is an XXE regression test; `Makefile` and `GNUmakefile.in` contain only standard GNU Make/Autoconf targets with no remote script execution.)*

---

### 4. Filesystem & System Footprint

* **Paths Modified / Read Outside Repository Root:**
  * Install prefix: `/usr/local/pgsql` by default (overridable via `--prefix` / `DESTDIR`).
  * Server runtime: `PGDATA` directory and Unix domain socket (`/tmp/.s.PGSQL.5432` by default).
  * Client (`libpq` / `psql`) home-directory reads/writes: `~/.pgpass`, `~/.pg_service.conf`, `~/.postgresql/postgresql.crt`, `~/.postgresql/postgresql.key`, `~/.postgresql/root.crt`, `~/.psqlrc`, and `~/.psql_history` ([libpq-int.h](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/interfaces/libpq/libpq-int.h#L699-L701), [fe-connect.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/interfaces/libpq/fe-connect.c#L79), [fe-connect.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/interfaces/libpq/fe-connect.c#L6006), [input.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/bin/psql/input.c#L23)).
* **Processes Spawned:**
  * Build-time: C compiler (`clang`/`gcc`), `perl`, `python3`, `flex`, `bison`, `make`/`ninja`.
  * Runtime: `postgres` postmaster and backend/background worker subprocesses; `locale -a` via `OpenPipeStream` ([collationcmds.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/backend/commands/collationcmds.c#L874)); optional admin-configured shell commands (`system()`/`popen()`).
* **Environment Variables Read:**
  * `PGDATA`, `PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD`, `PGPASSFILE`, `PGSERVICE`, `PGSERVICEFILE`, `PGSSL*`, `PGOAUTHDEBUG`, `PSQLRC`, `PSQL_HISTORY`, `HOME`, `COLUMNS`, `DESTDIR`, `TEMP_CONFIG`, `PG_TEST_EXTRA`, `UBSAN_OPTIONS`.

---

### 5. Runtime Isolation Prescription

* **Minimal Viable Sandbox:** **Unprivileged bare-metal build and execution** is safe on macOS. PostgreSQL enforces non-root execution in [main.c](file:///Users/pavkry/Documents/_projects/git/hub/techiknow/postgres/src/backend/main/main.c#L446-L468) (exiting immediately if `geteuid() == 0` or `getuid() != geteuid()`).
* **Recommended Local Build & Run (macOS `zsh`, isolated prefix, no root):**
  ```zsh
  ./configure --prefix="$PWD/_local_install" --without-libcurl
  make -j"$(sysctl -n hw.ncpu)"
  make install
  ./_local_install/bin/initdb -D "$PWD/_local_pgdata"
  ./_local_install/bin/pg_ctl -D "$PWD/_local_pgdata" -o "-h 127.0.0.1 -k $PWD/_local_pgdata" start
  ```
* **Maximum Isolation (Optional Offline Non-Root Container):**
  ```zsh
  docker run --rm -it \
    --network=none \
    --user "$(id -u):$(id -g)" \
    --cap-drop=ALL \
    --security-opt=no-new-privileges:true \
    -v "$PWD:/src:ro" \
    -w /tmp \
    debian:trixie-slim bash
  ```