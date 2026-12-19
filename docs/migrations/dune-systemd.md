# One-Off Server Migration Guide: Dune + Symmetric `pmp6-prod` / `pmp6-beta`

This document lists the one-time server operations to transition from the legacy distillery setup (`pmp6-site.service` running `./run` as `thibault`, manual `./test` for beta) to the standalone Dune executables managed by per-environment systemd units (`pmp6-prod.service` and `pmp6-beta.service`, installed from `pmp6-site.service` using `%p`) under dedicated users (`pmp6-prod` and `pmp6-beta`).

Roll out **Phase 1 (Beta)** first and verify everything end-to-end while production remains completely untouched, then execute **Phase 2 (Prod)**.

---

## Target Layout Summary

| Item | Beta (`pmp6-beta`) | Prod (`pmp6-prod`) |
|---|---|---|
| Git checkout | `~/beta-pmp6-site` (`develop`, or `feature/dune` pre-merge) | `~/prod-pmp6-site` (`master`) |
| `Makefile.local` | `INSTANCE := beta` | `INSTANCE := prod` |
| System user / group | `pmp6-beta:pmp6-beta` | `pmp6-prod:pmp6-prod` |
| Systemd service | `pmp6-beta.service` | `pmp6-prod.service` |
| Installed binary | `/usr/local/bin/pmp6-beta` | `/usr/local/bin/pmp6-prod` |
| Installed config | `/usr/local/etc/pmp6-beta/pmp6.sexp` (`0640 root:pmp6-beta`) | `/usr/local/etc/pmp6-prod/pmp6.sexp` (`0640 root:pmp6-prod`) |
| Database + runtime state (`StateDirectory`) | `/var/lib/pmp6-beta/` (`pmp6.db`, `ocsidb`, `cmd`, mode `0750`) | `/var/lib/pmp6-prod/` (`pmp6.db`, `ocsidb`, `cmd`, mode `0750`) |
| Logs (`LogsDirectory`) | `/var/log/pmp6-beta/` | `/var/log/pmp6-prod/` |
| Static assets + `pmp6.js` | `/usr/local/var/www/pmp6-beta/{staticfiles,eliom}` | `/usr/local/var/www/pmp6-prod/{staticfiles,eliom}` |
| Listen port | `8080` | `8888` |
| Public URL | `https://beta.pmp6.fr` | `https://pmp6.fr` |

---

## Phase 0 — Pre-Migration Audit (On Server)

Before touching anything, inspect existing out-of-repo hooks and system prerequisites so nothing silently breaks after paths change:

```bash
# Check user and system cron jobs for references to /var/local/pmp6 or /usr/local/var/log/pmp6
crontab -l
sudo crontab -l
grep -rn "pmp6" /etc/cron* /etc/logrotate* 2>/dev/null || true

# Check existing /media/ files in prod staticfiles (not tracked in git)
ls -la /usr/local/var/www/pmp6/staticfiles/media/ 2>/dev/null || true

# Check /etc/mime.types exists (used by Ocsigen instead of builder's _opam path;
# install Debian/Ubuntu package `media-types` or `mime-support` if missing)
ls -la /etc/mime.types
```

---

## Phase 1 — Roll Out Beta Under Systemd (Prod Untouched)

### 1. Create dedicated `pmp6-beta` system user and state directory

```bash
sudo adduser --system --group --no-create-home pmp6-beta
sudo install -d -o pmp6-beta -g pmp6-beta -m 750 /var/lib/pmp6-beta
```

Seed the beta database **and its Sqitch registry (`sqitch.db`)** (from existing `pmp6_beta.db`, or from a backup of prod):

```bash
# Option A: from existing beta db
sudo cp ~/beta-pmp6-site/pmp6_beta.db /var/lib/pmp6-beta/pmp6.db
sudo cp ~/beta-pmp6-site/sqitch.db /var/lib/pmp6-beta/sqitch.db

# Option B: fresh copy from prod db
# sqlite3 /var/local/pmp6/pmp6.db ".backup /tmp/pmp6-beta-seed.db"
# sudo mv /tmp/pmp6-beta-seed.db /var/lib/pmp6-beta/pmp6.db
# sudo cp /var/local/pmp6/sqitch.db /var/lib/pmp6-beta/sqitch.db

sudo chown -R pmp6-beta:pmp6-beta /var/lib/pmp6-beta
```

If beta should also have prod's non-git `/media/` files:

```bash
sudo install -d -o pmp6-beta -g pmp6-beta /usr/local/var/www/pmp6-beta/staticfiles
sudo cp -r /usr/local/var/www/pmp6/staticfiles/media /usr/local/var/www/pmp6-beta/staticfiles/
sudo chown -R pmp6-beta:pmp6-beta /usr/local/var/www/pmp6-beta
```

### 2. Pull branch and configure `~/beta-pmp6-site`

```bash
cd ~/beta-pmp6-site
git fetch
# Use `develop` once merged, or `feature/dune` to test on beta before merging
git checkout develop
git pull
echo "INSTANCE := beta" > Makefile.local
```

Update `~/beta-pmp6-site/pmp6.sexp` so it includes the new `(server ...)` block and the new database path, and keep its source permissions restricted (`chmod 600 pmp6.sexp`):

```scheme
((smtp
  (...))
 (database
  ((uri "sqlite3:/var/lib/pmp6-beta/pmp6.db")))
 (server
  ((port 8080)
   (public_url "https://beta.pmp6.fr")
   (static_dirs ("/usr/local/var/www/pmp6-beta/staticfiles"
                 "/usr/local/var/www/pmp6-beta/eliom"))
   (debug false)
   (log_level warning))))
```

```bash
chmod 600 pmp6.sexp
```

### 3. Rebuild opam switch, compile backend & frontend

> **Note:** If the server hits OOM or disk space limits while building the 5.2.1 switch, see `RELEASE.org` for `OCAMLRUNPARAM="o=20"` and `opam clean` workarounds.

```bash
cd ~/beta-pmp6-site
rm -fr _opam
opam update
opam switch create . ocaml-base-compiler.5.2.1 --locked --deps-only
eval $(opam env)
opam clean

rm -fr node_modules
yarn

make clean
make opt
yarn build
```

### 4. Migrate beta DB, install unit + beta, reload Nginx, start service

> **Note:** If `sqitch` is installed in user-local `~/perl5` rather than system-wide, use `sudo env PATH="$PATH" sqitch deploy --verify beta`.

```bash
sudo sqitch deploy --verify beta
sudo chown -R pmp6-beta:pmp6-beta /var/lib/pmp6-beta

sudo make install
sudo systemctl daemon-reload

diff -u nginx_conf/beta.pmp6.fr.conf /etc/nginx/conf.d/beta.pmp6.fr.conf || true
sudo cp nginx_conf/beta.pmp6.fr.conf /etc/nginx/conf.d/beta.pmp6.fr.conf
sudo nginx -t && sudo systemctl reload nginx.service

# Stop any manually running `./test` process first if port 8080 is in use
sudo systemctl enable --now pmp6-beta
systemctl status pmp6-beta
```

### 5. Verify Beta End-to-End

- [ ] `systemctl status pmp6-beta` shows active/running as user `pmp6-beta` with all startup config checks passing.
- [ ] `journalctl -u pmp6-beta -n 50` shows no errors or warnings (and no permission error on `mime.types`).
- [ ] `/var/log/pmp6-beta/` contains `access.log`, `warnings.log`, `errors.log` owned by `pmp6-beta`.
- [ ] `/var/lib/pmp6-beta/` contains `pmp6.db`, `ocsidb`, `cmd` owned by `pmp6-beta` (and `/tmp/pmp6-cmd` does not exist).
- [ ] `https://beta.pmp6.fr` prompts for Basic Auth, loads HTML, CSS, `/static/...`, `/media/...`, and `/pmp6.js` (`200 OK`, `Content-Type: application/javascript`, ~876 KB minified).
- [ ] Login / session persistence and client-side Eliom navigation work cleanly.

---

## Phase 2 — Migrate Production (Only After Beta Passes)

### 1. Back up production database & existing configs

```bash
mkdir -p "$HOME/pmp6-migration-backup"
sqlite3 /var/local/pmp6/pmp6.db ".backup $HOME/pmp6-migration-backup/pmp6.db"
sudo cp -a /var/local/pmp6/sqitch.db "$HOME/pmp6-migration-backup/sqitch.db"
sudo cp -a /usr/local/etc/pmp6 "$HOME/pmp6-migration-backup/etc-pmp6"
sudo cp -a /etc/nginx/conf.d/pmp6.fr.conf "$HOME/pmp6-migration-backup/"
sudo cp -a /etc/systemd/system/pmp6-site.service "$HOME/pmp6-migration-backup/"
```

### 2. Create `pmp6-prod` user and prepare checkout

```bash
sudo adduser --system --group --no-create-home pmp6-prod

cd ~/prod-pmp6-site
git checkout master
git pull
echo "INSTANCE := prod" > Makefile.local
```

Update `~/prod-pmp6-site/pmp6.sexp` with the `(server ...)` block and updated DB path, and keep source permissions at `600`:

```scheme
((smtp
  (...))
 (database
  ((uri "sqlite3:/var/lib/pmp6-prod/pmp6.db")))
 (server
  ((port 8888)
   (public_url "https://pmp6.fr")
   (static_dirs ("/usr/local/var/www/pmp6-prod/staticfiles"
                 "/usr/local/var/www/pmp6-prod/eliom"))
   (debug false)
   (log_level warning))))
```

```bash
chmod 600 pmp6.sexp
```

### 3. Build backend & frontend BEFORE stopping prod (minimizes downtime)

> **Note:** See `RELEASE.org` for `OCAMLRUNPARAM="o=20"` / `opam clean` if the server hits memory or disk limits.

```bash
cd ~/prod-pmp6-site
rm -fr _opam
opam update
opam switch create . ocaml-base-compiler.5.2.1 --locked --deps-only
eval $(opam env)
opam clean

rm -fr node_modules
yarn

make clean
make opt
yarn build
```

### 4. Cutover (brief downtime window)

> **Note:** Use `sudo env PATH="$PATH" sqitch deploy --verify prod` if `sqitch` is installed in `~/perl5`.

```bash
# Stop and remove old service unit
sudo systemctl stop pmp6-site
sudo systemctl disable pmp6-site
sudo rm /etc/systemd/system/pmp6-site.service

# Move database and its Sqitch registry into /var/lib/pmp6-prod
sudo install -d -o pmp6-prod -g pmp6-prod -m 750 /var/lib/pmp6-prod
sudo cp /var/local/pmp6/pmp6.db /var/lib/pmp6-prod/pmp6.db
sudo cp /var/local/pmp6/sqitch.db /var/lib/pmp6-prod/sqitch.db
sudo chown -R pmp6-prod:pmp6-prod /var/lib/pmp6-prod

# Copy existing staticfiles (preserves non-git /media/ files!)
sudo cp -a /usr/local/var/www/pmp6 /usr/local/var/www/pmp6-prod
sudo chown -R pmp6-prod:pmp6-prod /usr/local/var/www/pmp6-prod

# Deploy DB migrations, install prod binary/config/static, update unit & Nginx
cd ~/prod-pmp6-site
sudo sqitch deploy --verify prod
sudo chown -R pmp6-prod:pmp6-prod /var/lib/pmp6-prod
sudo make install
sudo systemctl daemon-reload

diff -u nginx_conf/pmp6.fr.conf /etc/nginx/conf.d/pmp6.fr.conf || true
sudo cp nginx_conf/pmp6.fr.conf /etc/nginx/conf.d/pmp6.fr.conf
sudo nginx -t && sudo systemctl reload nginx.service

# Start new production service
sudo systemctl enable --now pmp6-prod
systemctl status pmp6-prod
```

### 5. Verify Production End-to-End

- [ ] `systemctl status pmp6-prod` and `systemctl status pmp6-beta` are **both** active/running simultaneously.
- [ ] `https://pmp6.fr` loads cleanly (HTML, CSS, `/static/...`, `/media/...`, `/pmp6.js` as `application/javascript` ~876 KB).
- [ ] Login, admin panel, and email/config checks work.
- [ ] Confirm isolation: `sudo -u pmp6-beta ls /var/lib/pmp6-prod` returns `Permission denied`.
- [ ] Update any cron jobs, backup scripts, or logrotate configs discovered in Phase 0 to use `/var/lib/pmp6-prod/pmp6.db` and `/var/log/pmp6-prod/`.

---

## Phase 3 — Post-Migration Cleanup (After Prod Runs Smoothly)

Once you are confident the new setup is stable (e.g., after a few days), remove the old legacy paths:

```bash
sudo rm -rf /var/local/pmp6
sudo rm -rf /usr/local/etc/pmp6
sudo rm -rf /usr/local/lib/pmp6
sudo rm -rf /usr/local/var/www/pmp6
sudo rm -rf /usr/local/var/log/pmp6
sudo rm -rf /usr/local/var/data/pmp6
sudo rm -f /usr/local/bin/pmp6
rm -f ~/prod-pmp6-site/ocsidb ~/beta-pmp6-site/ocsidb
```
