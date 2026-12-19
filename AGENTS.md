# AGENTS.md

This file provides guidance to AI coding agents and assistants when working with code in this repository.

## Project overview

Website of PMP6 (pmp6.fr), the diving section of AS UPMC. It is a client-server OCaml web application built with Eliom/Ocsigen and Dune:
- `.eliom` files are compiled to both a standalone server executable (`server/main.exe` or `main.bc`) and to client JavaScript (via `js_of_ocaml`) loaded as `pmp6.js`.
- Site content and UI text are in French.

## One-time setup

- Local opam switch in `_opam`: `opam switch create . --locked --deps-only`, then `eval $(opam env)`.
- Copy `pmp6.sexp.example` to `pmp6.sexp` (gitignored, holds SMTP/database/server config, **chmod 600**).
  - For offline development, set `check_settings false` in the `smtp` section.
  - The server reads the config file via the `PMP6_CONFIG_FILE` environment variable (defaults to `./pmp6.sexp` under `make test.byte`).
- `yarn` to install frontend dependencies.

## Commands

- `dune build @byte` / `make byte` — build server (`server/main.bc`) + client (`client/pmp6.js`).
- `dune build --profile=release @opt` / `make opt` — build release native server (`server/main.exe`) + minified client (`client/pmp6.js`).
- `make test.byte` — build and run a local dev server on port 8080 (or port configured in `pmp6.sexp`).
- `dune fmt` or `dune build @fmt` / `make fmt` — format OCaml and Eliom files using ocamlformat.
- `make fixtures` / `make superuser` — management CLI commands (`./manage.exe fixtures` / `./manage.exe superuser`) to seed dev database or create an admin.
- Frontend assets: `yarn build` (production build to `dist/`), `yarn watch`, `yarn start` (dev build + watch). Pipeline is Gulp (`gulpfile.babel.js`, paths in `config.yml`): Sass on Foundation Sites from `assets/scss/app.scss`, JS via Webpack from `assets/js/app.js`.
- Database migrations: Sqitch with SQLite. `sqitch deploy --verify` targets dev db `pmp6_dev.db` by default; named targets `dev`, `beta`, and `prod` are in `sqitch.conf`. Migrations live in `sqitch/{deploy,revert,verify}` + `sqitch/sqitch.plan`.

There is no automated test suite. Startup "config checks" in `src/app/config_check.eliom` run when the server boots (DB reachable, SMTP works, model smoke tests) and can be configured in `pmp6.sexp`.

## Build system architecture (Dune + Eliom)

The project builds entirely with **Dune**:

```
pmp6-site/
├── server/       # Standalone server executable (server/main.eliom -> main.bc / main.exe)
├── client/       # Client js_of_ocaml executable (client/pmp6.ml -> pmp6.bc.js -> pmp6.js)
├── gen/          # Dune rule executing tools/gen_dune.ml to generate gen/dune.client
├── tools/        # tools/eliom_ppx_client.exe (standalone PPX driver) and tools/gen_dune.ml
├── manage/       # Standalone management CLI (manage/manage.eliom -> manage.exe)
└── src/          # Source tree split into feature and shared libraries
    ├── site_config/   # pmp6_site_config: site metadata, app registration, config file path
    ├── foundation/    # pmp6_foundation: Foundation UI wrappers
    ├── common/        # pmp6_common: db, settings, secret, email, doc, html, moment, log
    ├── auth/          # pmp6_auth: user models, authentication, sessions
    ├── admin/         # pmp6_admin: admin dashboard framework
    ├── news/          # pmp6_news: news and announcements
    └── app/           # pmp6_app: page views, registration.eliom, config_check.eliom
```

### Key Dune conventions and mechanics

1. **Unwrapped libraries with unique module names**:
   All libraries under `src/` use `(wrapped false)` and `(include_subdirs unqualified)`. Module basenames must be globally unique across `src/` (follow the `<role>__<feature>` convention or descriptive names).
2. **Client compilation pipeline**:
   - `gen/dune` has a dependency on `(source_tree ../src)`. When any file in `src/` is added or modified, Dune reruns `tools/gen_dune.ml`.
   - `tools/gen_dune.ml` generates rules calling `tools/eliom_ppx_client.exe` with `-server-cmo %{cmo:../<path>}` and `--impl <path>.eliom` via `dynamic_include` into `client/dune`.
   - `tools/gen_dune.ml` forcibly links **all** `.eliom` modules into `client/pmp6.ml` (`module _ = <Module>`). This is necessary because Eliom registers client closures for top-level services; without linking, client-side SPA navigation fails with `TypeError: f is not a function`.
3. **Pure server code escape hatch**:
   `tools/gen_dune.ml` only scans `.eliom` and `.eliomi` files. Any pure server module written as `.ml` / `.mli` inside `src/` will never be compiled for the client.

## How to add a new library or module

### New module in an existing library
- Create the `.eliom`/`.eliomi` file anywhere within the library directory (subdirectories work thanks to `include_subdirs unqualified`).
- Server side is automatically included via Dune's standard module discovery.
- Client side is automatically picked up by `tools/gen_dune.ml` on the next build.
- **Rule**: ensure the module basename is globally unique (e.g. `widget__view__gear.eliom`).

### New feature library `src/<feature>/`
1. Create `src/<feature>/` and its code (`%%server`, `%%client`, `%%shared` sections all allowed).
2. Create `src/<feature>/dune` (modelled on `src/news/dune`):
   ```dune
   (include_subdirs unqualified)

   (library
    (name pmp6_<feature>)
    (wrapped false)
    (libraries
     core
     eliom.server
     pmp6_site_config
     pmp6_common
     pmp6_foundation
     ...)
    (library_flags (:standard -linkall))
    (flags (:standard -open Core))
    (preprocess
     (pps
      lwt_ppx
      js_of_ocaml-ppx_deriving_json
      ocsigen-ppx-rpc
      eliom.ppx.server
      ppx_let
      ppx_sexp_conv
      --
      --rpc-raw)))
   ```
3. Add `pmp6_<feature>` to `(libraries ...)` in `src/app/dune` (or `server/dune`).
4. Wire services and routes in `src/app/registration.eliom`.
5. Client side: **no configuration required** — `tools/gen_dune.ml` discovers `src/<feature>/**/*.eliom` automatically.

### New external OPAM dependency
- Add the package to the relevant `dune` library's `(libraries ...)`.
- If client code uses it, also add the client-side package to `client/dune`. Jsoo runtime JS stubs are gathered automatically by Dune.

## Architecture

### Feature module pattern
Each feature under `src/` (e.g. `news/`, `auth/`) follows role-prefixed conventions:
- `model__<f>` — persistent types and DB queries (Caqti/SQLite).
- `service__<f>` — Eliom service (route) definitions.
- `handler__<f>` — request handlers wiring model to views; access control via `Auth.Require` combinators.
- `views/` — `page__view__<f>`, `widget__view__<f>`, `toast__view__<f>`, aggregated by `view__<f>`.
- `registration__<f>` — route list passed to `Registration_lib`.
- `<feature>.eliom` — aggregator module rebinding `Model`, `Service`, `Handler`, `View`, `Registration`.

`src/app/registration.eliom` registers all routes, and features attach admin panels via `Admin_module.attach`.

### Cross-cutting modules
- `src/site_config/site_config.eliom` — site name, route paths, `PMP6_CONFIG_FILE` resolver.
- `src/common/db.eliom` / `db_model.eliom` — Caqti SQLite layer; typed query helpers on heterogeneous lists (`hlist.eliom`).
- `src/common/settings.eliom` — loads `pmp6.sexp` at server startup into typed `Settings` records (SMTP, Database, Email, Server).
- `src/common/secret.eliom` — Argon2 password hashes and authentication tokens.
- `src/common/email.eliom` — SMTP email sending via letters/mrmime.
- `src/common/doc.eliom` — Markdown documents with client RPC preview (`let%rpc render_from_md`).
- `src/common/log.eliom` — `Logs` integration with `init_server_reporter` (idempotent `over` callback to fix Caqti/Lwt wakeup crash).
- `src/common/skeleton.eliom` — site layout, header navigation, services hierarchy.
- `src/foundation/` — OCaml wrappers for Zurb Foundation 6 UI components.

## Configuration and deployment

Configuration is stored in `pmp6.sexp` (see `pmp6.sexp.example`):
```scheme
((smtp ((host ...) (port 587) ...))
 (database ((uri "sqlite3:/var/lib/pmp6-prod/pmp6.db")))
 (server ((port 8080)
          (public_url "http://localhost:8080")
          (log_dir "local/var/log/pmp6")
          (data_dir "local/var/data/pmp6")
          (static_dirs ("dist" "_build/default/client"))
          (debug false)
          (log_level warning))))
```

- Deployment runs the installed standalone native executable (`/usr/local/bin/pmp6-{prod,beta}`) managed by per-environment systemd units (`pmp6-prod.service` / `pmp6-beta.service`, installed from `pmp6-site.service` using `%p` specifiers) under dedicated users `pmp6-prod` / `pmp6-beta`, with systemd-managed `/var/log/pmp6-{prod,beta}` and `/var/lib/pmp6-{prod,beta}`, behind Nginx.
- Static assets in `dist/` and client JS in `_build/default/client/pmp6.js` (installed to `/usr/local/var/www/pmp6-{prod,beta}/{staticfiles,eliom}`) are served directly or via Nginx.
- Set `INSTANCE := beta` or `INSTANCE := prod` in a gitignored `Makefile.local` per server checkout (see `Makefile.local.example`), or pass `INSTANCE=beta`/`INSTANCE=prod` to `make install`.
- Release workflow is detailed in `RELEASE.org`.
