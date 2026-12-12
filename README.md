# Aldercove

Aldercove is a self-hosted Phoenix application for one organization. It
provides user accounts, global roles, branding and an administrative audit log.
The Elixir application and release are named `workspace`.

## Start

Create a local key once for each installation. The following command refuses
to overwrite an existing `.env`. If the file already exists, preserve its
settings and add the missing `DATA_ENCRYPTION_KEY` entry using 32 random
bytes encoded as Base64. Keep the file owner-only (`chmod 600 .env`).

```sh
(
  set -eC
  umask 077
  key=$(openssl rand -base64 32)
  printf 'DATA_ENCRYPTION_KEY=%s\n' "$key" > .env
)
```

**Back up the key separately before starting.** Losing it makes encrypted
data unrecoverable, including in backups. For an existing installation,
read [Upgrading](#upgrading) before starting the new image. Run the setup
command only for a new installation.

New installations show **Workspace** and a neutral icon. To start with
Wästerpraxis branding, add `APP_PRESET=waesterpraxis` to `.env` **before the
first start**. See [Branding presets](#branding-presets) for other names
and logos.

```sh
docker compose up --build -d --wait
docker compose exec app bin/admin setup
```

Open the one-time setup link with JavaScript enabled, enter the owner's email
and choose a password of 12 to 128 characters. Setup closes after activation.
A fresh link replaces the previous one and lasts 15 minutes.

Compose publishes [localhost:4000](http://localhost:4000) on loopback. For LAN
access, terminate TLS at a reverse proxy on the same host. Set the public
origin, e.g. `APP_URL=https://app.example.org`, in `.env` and run
`docker compose up -d --wait`. The origin controls links and the Secure
cookie flag. Non-local origins and non-loopback `BIND_ADDRESS` values require
an HTTPS origin. The container still speaks HTTP internally. Keep its port
private. Use a protected transport if the proxy is on a different host.
When running the image directly, bind the host port explicitly to loopback.
Forward WebSocket upgrades for `/live/websocket` and preserve the browser's
Origin header. Exclude query strings and cookies from proxy logs. JavaScript
and a working same-origin WebSocket are required for administrative actions.

### Branding presets

Copy [the example](presets/waesterpraxis) or create
`presets/team-one/preset.json` and set `APP_PRESET=team-one` in `.env`
before the first start.

```json
{
  "$schema": "../preset.schema.json",
  "name": "Team One"
}
```

The optional `$schema` entry enables completion and validation in editors
that support [JSON Schema](presets/preset.schema.json). The app reads
`preset.json` locally and rejects unknown fields.

- Use a lowercase folder name with letters, digits, hyphens or underscores.
  Start with a letter or digit and use at most 63 characters.
- Set `name` to a single line of 1 to 80 characters. Save the JSON as UTF-8
  (up to 16 KiB).
- An optional square `logo.png` (up to 1024 × 1024 pixels and 1 MiB)
  next to `preset.json` supplies both the header image and favicon.
  Use a trusted, public PNG.
- Use regular files the container user can read. Keep credentials, account data
  and private files out of these directories. Admin activation still requires
  the setup link.

Compose mounts the folder read-only at `/app/presets` outside the web root.
The image contains no customer presets. For a standalone container, mount
the folder there and pass `APP_PRESET` at runtime. The branding migration copies
the selected branding into encrypted database fields. A missing or invalid
selection stops initialization until corrected. Changing files or switching
presets later leaves stored settings intact. Use **Erscheinungsbild** to
edit them. Removing a logo restores the neutral icon.

## Administration

- **Nutzer** creates invitations. Copy the link and deliver it privately to
  the intended recipient. It lasts 48 hours. The recipient confirms their
  email and chooses a password. Without JavaScript, paste the part after
  `#` into the code field. There is no mail delivery or mailbox verification.
- **Aktionen** renews or revokes pending invitations. Entering the address
  again leaves the current link valid. Renewing replaces it.
- **Admin** and **Mitglied** are fixed base roles. Only the local setup link
  creates the protected first admin. It cannot be disabled or demoted in the
  app. Admins receive every current and future module action. Only admins
  may grant or revoke the admin role on another regular account.
- Invitations default to **Mitglied**, with access only to the user's own
  profile. **Rollen** defines additional global permission sets. Under
  *Nutzer → Aktionen → Rollen zuweisen*, select the base role and optional
  custom roles, even before registration. Disabling an account ends its
  sessions and cancels recovery links. Reactivation retains assigned roles.
- **Mein Profil** changes the signed-in user's email address, password or
  profile picture. Pictures are cropped to a square around the center.
- **Erscheinungsbild** lets admins preview and save the public display name
  and logo. The logo fits inside a square and doubles as the favicon.
  Removing it restores the bundled icon. Both image pickers accept PNG or
  JPEG up to 8 MiB. Other connected workspaces receive the new branding
  automatically. A conflicting edit requires reloading the saved settings.
- **Passwortlink erstellen** issues a replacement link for an active member.
  Verify their identity and deliver the link privately. The recipient enters
  the account email and new password at `/recover`.
- **Owner recovery** uses `docker compose exec app bin/admin reset` and
  `/reset`. For both recovery flows only the latest code works, once, for
  15 minutes. Saving the password ends all previous sessions.

Changing an email address or password requires the current password. Email
addresses are local login identifiers without mailbox verification. A change
retires recovery links and all previous session tokens. The browser making
the change receives a new token with the original absolute expiry.

Passwords use Argon2id. SQLite stores only digests of one-time codes and
session tokens. A session expires after 12 hours or 15 minutes without
authenticated activity. Live navigation, edits and submissions count.
Local typing signals activity without sending field values. Heartbeats and
passive updates never extend the session. Activity is persisted at most
every 30 seconds, so the idle window can end up to 30 seconds early.
Each open view rechecks the shared session at its deadline and on revocation.
Use automatic workstation locking and individual logins.

Modules share an authenticated LiveView session. Switching modules keeps the
connection open. Status, audit event filters and page numbers use live URL
patches. Searches, invitations and role drafts stay in tab memory during
navigation. Profile and branding edits are discarded when leaving the page.
On connection loss, the workspace is hidden until reconnection.
Drafts only return for the same record version. Saving or cancelling clears
the corresponding draft. Reloading, closing the tab or signing out ends that
workspace. Copy a new one-time link before leaving its view. Links are never
restored from drafts.

## Operation

The non-root container applies migrations before serving requests. Use one
instance with local storage. SQLite runs in WAL mode.
The named volume `data` holds the database and signing key at `/data`.
For a standalone image, set `DATA_DIR` to a writable persistent mount.
The release uses two Erlang schedulers by default. This is not a CPU quota.
Account submissions are limited to 15 per minute per route and immediate
peer, which may be a shared proxy.

```sh
docker compose ps
docker compose logs -f --no-log-prefix app
```

JSON logs include route templates, duration, status and request ID. Use
`x-request-id` to correlate a response. Application logging omits form
values and SQL parameters. Successful health probes are quiet. Docker
retains up to five 10 MB log files.

*Protokoll* stores successful administrative changes in UTC with internal
IDs and permission changes in the same transaction. Web events include
`audit_id` in the operational log. CLI actions are identified separately.
History begins at migration and has no automatic expiry. It shares the
database's trust boundary. Treat IDs as personal data.

Review account permissions and retention regularly. Restrict access to
the host, Docker and backups. Encrypt storage and backups, and test restores.

### Local encryption

Compose passes `DATA_ENCRYPTION_KEY` from `.env` to the release at runtime.
Keep the key out of source control, build contexts, logs and support bundles.
The host and Docker administrators can access it. There is no external KMS
or HSM. The app and admin CLI check the key against the database before use.
Never replace the key in place. Rotation requires a dedicated migration.

The application encrypts email addresses, Argon2id hashes, custom role names,
descriptions and permissions, audit details, profile images, display name
and logo using AES-256-GCM. Each value has a fresh nonce and authenticates
its field identifier. Separately keyed HMAC indexes allow exact email and
role name comparisons and reveal equality. IDs, account states, role
assignments, event types, timestamps and token digests remain readable.
Protect the whole volume, the host and all backups. Field encryption alone
cannot protect against a compromised application or host.

### Upgrading

When upgrading an existing installation, keep the Compose project name,
volume and encryption key. Back up the volume and close other database clients.
The container checkpoints the previous database and renames it to
`workspace.db`. The updated session cookie name requires signing in again.
On the first upgrade, select the matching preset to retain the old bundled
icon for an unmodified installation. Admin edits always take precedence.

Before the first encrypted release, stop all database users and back up the
old volume with the previous release. Set the key as described under
[Start](#start). The first start encrypts existing fields, rebuilds SQLite
and truncates its write-ahead log. Allow up to twice the database size in
additional free space. This migration is one-way. To roll back, restore the
pre-upgrade backup with the previous release. Older backups and filesystem
snapshots may still contain plaintext.

### Backup and restore

Set `BACKUP_DIR` to an encrypted location outside the project. Allow a brief
maintenance window. Keep a protected copy off-host. Avoid `docker compose down -v`.
The archive includes the signing key. Keep a separate encrypted off-host
copy of the matching `.env` outside the database archive.

```sh
archive="${BACKUP_DIR:?Set an encrypted backup directory}/workspace-$(date +%Y%m%d-%H%M%S).tar.gz"
(
  set -eu
  umask 077
  docker compose stop app
  trap 'docker compose up -d --wait' EXIT
  docker compose run --rm --no-deps -T app tar -C /data -czf - . > "$archive"
  tar -tzf "$archive" >/dev/null
)
```

Restore the matching `.env` first, then restore a trusted archive into an
empty volume with the application stopped.
Run recovery drills on an isolated host. Check the database and verify
application login after startup.

```sh
docker compose run --rm --no-deps -T app tar -C /data -xzf - < "$archive"
docker compose up -d --wait
docker compose exec -T app sqlite3 -readonly /data/workspace.db 'PRAGMA quick_check'
```

## Development

Docker uses Elixir 1.20.5 and OTP 29.1.3. Local builds require a C toolchain
for Argon2. No Node.js tooling is required. Development and tests use separate
databases and ephemeral signing keys. The release serves the Phoenix and
LiveView clients from the installed Hex packages.
Development reads `DATA_ENCRYPTION_KEY` and optional `APP_PRESET` from the
environment or unquoted entries in the local `.env` before `mix setup`.
Generate a separate development key as described under [Start](#start).
Tests use a fixed fixture key and neutral branding regardless of local settings.

[AGENTS.md](AGENTS.md) links project-local coding skills and the installed
Phoenix guidelines. After dependency updates, run `mix usage_rules.sync`
in development to refresh the links. The skills and the dev/test helpers
are excluded from the runtime image.

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/),
for example `fix(roles): refresh permissions after assignment`. Enable the
commit message check once per clone with `git config --local core.hooksPath .githooks`.

```sh
export MIX_HOME="$PWD/.mix"
mix local.hex --force
mix local.rebar --force
mix setup
mix precommit
mix run -e 'Workspace.Admin.main(["setup"])'
mix phx.server
```

### Adding a module

1. Declare actions such as `roles: [:view, :manage, :assign]` in
   [Access](lib/workspace/access.ex). Persisted keys such as
   `roles.manage` need a migration if renamed. Every action requires
   its module's `:view` grant. The editor uses the same prerequisites.
2. Add the module title, icon, verified path and action labels in
   [Modules](lib/workspace_web/modules.ex). The first visible module
   is the landing page. Use `Access.allowed?/2` for individual controls.
3. Add a LiveView under `live_session :workspace` in the
   [router](lib/workspace_web/router.ex) and map its view and action
   to a grant in `Modules.permission/2`. HTTP entry and
   [LiveAuth](lib/workspace_web/live/live_auth.ex) share that policy.
   Use `navigate` across views and `patch` for filter or page changes.
   For protected controller routes, declare `private: %{permission: ...}`.
   Only deliberately public pages belong in a public scope.
4. In the domain context, use `Access.authorize/2` for reads and
   `Access.change(actor, permission, fn current -> ... end)` for writes.
   Reads check the supplied actor. Jobs must reload the active account and
   its roles immediately before reading. Writes reload grants under the
   SQLite write lock. Return `{:ok, result}`, `{:error, reason}` or
   `Access.unchanged(result)` for a no-op. Version concurrent edits, record
   relevant changes with [Audit](lib/workspace/audit.ex) and label events
   in [AuditLive](lib/workspace_web/live/audit_live.ex). Keep slow work
   outside write transactions. If another view needs to refresh, extend
   [Changes](lib/workspace/changes.ex) and subscribe on connected mount.
   Publish invalidations without row data and reload through the context.
5. Store sensitive fields as `:binary` columns using
   [Workspace.Encrypted](lib/workspace/encrypted.ex) in the schema.
   Give each field a unique, stable context, e.g.
   `field :name, Workspace.Encrypted, context: "roles.name", redact: true`.
   The default inner type is `:string`. Use `inner: :binary` for raw bytes.
   Changing a context requires re-encryption. Files outside SQLite need
   their own encryption.
6. Test HTTP access, connected LiveView behavior and domain authorization. Run
   `mix precommit` to check compilation, lockfile, formatting and tests.

Custom roles grant the union of their permissions on each interaction. Operators can
manage only roles and other members whose permissions they hold. A role
in use cannot be deleted. There are no explicit denials or per-record grants.

### Profile and branding data

The public display name and logo belong to one organization. The logo and
favicon share a PNG. Profile pictures are private to the signed-in user.
[Icon](lib/workspace/icon.ex) accepts exactly 256 × 256 RGBA pixels per
image and encodes a new PNG. Resize in the browser and send only those pixels.
SQLite holds the images separately from account and session queries. The
database backup includes these images.

### Shared UI

Reuse the shared [HEEx components](lib/workspace_web/components).
Use the page's `:actions` slot for primary actions. Keep common sizes, colors
and spacing in [app.css](priv/static/app.css), shared browser behavior in
[ui.js](priv/static/ui.js) and LiveView hooks in [live.js](priv/static/live.js).
Use local filtering for small lists and server-side
paging for growing datasets. When replacing Inter, update the font's `vsn`
in the CSS and [root layout](lib/workspace_web/components/layouts/root.html.heex)
to the first eight characters of its SHA-256 digest.
