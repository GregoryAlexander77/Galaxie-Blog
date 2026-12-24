# Releases straight from Git

`galaxie-release` updates a Galaxie Blog on Linux to a release tag of this repository, in place of the zip packages and
their hash lists. Git already knows which files a release changes, adds and deletes, so the script checks those files on the
server, backs them up, writes the new versions, deletes the old ones, stamps the build, clears Lucee's template cache and
loads a few pages. Going back is the same thing in the other direction.

Nothing of Git is put in the website folder. The script keeps a small Git folder (only the release tags it fetched), the
backups and its record of what the blog runs in `HOME_DIR` (`/root/galaxie-release`), outside the website.

## Tags

* `build-YYYYMMDDx` (for example `build-20261218a`): a release for the live blogs. The admin home and Blog Updates show it as
  build `20261218a`.
* `v5.3` and so on: public versions, with a GitHub release, as in `RELEASING.md`.

A tag is never moved. The script remembers each tag's commit the first time it fetches it and refuses a tag that changed.

## What a release never touches

`exclude.txt` (read from the release itself): the owner's own `robots.txt`, `server.json`, `.cfconfig.json`, `.env` and settings
files, and the folders that are only for developers (Docker, CommandBox, `tools/release`). Uploads, caches, build stamps and
anything else the blog writes are not in Git, so they are never checked or changed. A server can add its own lines in
`HOME_DIR/exclude.local`.

## Files an older version left behind

A release writes and deletes only the files Git knows about, so a blog upgraded from an old version can keep files that the
new version no longer has. Most are harmless, but an old `Application.cfc` or `Application.cfm` takes over its folder (on
savewoodcreek.org, 2026-12-20, the old `admin/Application.cfc` broke the sign-in). After `adopt` and `apply`, the updater
lists any Application file the release doesn't have and offers to move them to `backups/leftovers-<date>/`.

## Once, on each server

```
dnf install git        # or apt install git, if  git --version  says it isn't there
install -m 755 galaxie-release /usr/local/bin/galaxie-release
galaxie-release setup
galaxie-release adopt build-20261218a
```

`adopt` compares every file of the blog with the tag and records it only when all of them match. If some don't, it lists them
and records nothing.

## Each release

```
galaxie-release check build-20261219a     # changes nothing; ends with "OK to apply" or "STOP"
galaxie-release apply build-20261219a     # waits for Approve in the blog, then backs up, updates, stamps, clears the cache, smoke tests
```

Then sign in and open `?reinit=1` once. `galaxie-release status` shows the release and its history, and `galaxie-release
rollback` goes back to the one before.

The check says, for every file the release changes: `new` (already the release's), `old-ok` (the version the release was built
on: safe to replace), `to-add`, `to-delete`, `gone` (already deleted), `kept` (the owner's own file), and `DIFFERENT` or
`MISSING` when the server has something else. Any DIFFERENT or MISSING stops the update, as with the packages.

## Checked and packaged by GitHub

Every tag pushed to GitHub runs `.github/workflows/release.yml`: it compiles every CFML file on Lucee, starts Galaxie in Docker as
DOCKER.md describes and checks that its first pages answer, then builds the release zip and a SHA-256 list of its files (kept
with the run for 30 days, under Actions). A `v` tag also publishes the GitHub release with them, which `galaxie update`
(CommandBox) reads; a tag with a dash, such as `v5.3-beta1`, becomes a pre-release. A red run means: don't apply that tag.
The run can be started by hand for any tag (Actions, Release, Run workflow).

## Releases for customer blogs

galaxieblog.org decides which releases other blogs may take. Once a release has run on its own blogs:

```
galaxie-release promote build-20261219i      # adds it to releases.txt on updates.galaxieblog.org (PROMOTE_FILE)
galaxie-release unpromote build-20261219i    # takes it back, for blogs that haven't taken it yet
```

`promote` refuses a tag this blog hasn't run (`--force` to promote it anyway). A customer blog's settings have
`CHANNEL=https://updates.galaxieblog.org/releases.txt` (`-Channel` on Windows): its updater then takes only a listed release,
with the commit the list names, and `galaxie-release latest` shows them; `apply latest` takes the newest. The files still come
from GitHub. A blog without `CHANNEL` (galaxieblog.org, gregoryalexander.com) may take any tag.

## Before an update: the pre-checks

`galaxie-release precheck <tag>` (Windows: `galaxie-release.ps1 precheck <tag>`) looks for what broke savewoodcreek.org on
2026-12-20 before anything is written. It changes nothing. Each line starts with `PRECHECK STOP` or `PRECHECK WARN`:

| Check | Result |
| --- | --- |
| An Application file from an older version is still on the blog | WARN (`apply` offers to move it) |
| The site around the blog (`ROOT`, `-Root`) has an Application file that extends or includes the blog's | STOP |
| A page of that site uses a blog file that the new release moves or deletes | STOP |
| A page of that site uses a blog file that isn't there now either | WARN (already a 404; not the release) |
| Less than 200 MB free where the blog is | STOP (less than 1 GB: WARN) |
| With a status token (`STATUS_TOKEN`, `-StatusToken`): more than 20 errors in the last 24 hours, or no answer | WARN |

The status token is an API token with only the "Site status" part (`sites` in [API.md](../../API.md)). It reads
`GET /api/v1/index.cfm/status`: the blog's version, build, engine, its errors and its memory.

## Every blog on a server (multi-site management)

A server with more than one blog lists them in `sites.conf`, next to the settings (`/root/galaxie-release/sites.conf`;
Windows: `C:\galaxie-release\sites.conf`, or `-SitesConf`). Each blog keeps its own release folder, history and backups.

```
galaxie-release sites add savewoodcreek /home/swc/public_html/blog https://www.savewoodcreek.org/blog /home/swc/public_html
galaxie-release sites list                    # every blog, its channel and its release
galaxie-release sites check build-20261222b   # the pre-checks and check on every blog, in order, then a summary; changes nothing
```

A block in `sites.conf`:

```
[savewoodcreek]
path     = /home/swc/public_html/blog          # the blog's folder (SITE, -Site)
url      = https://www.savewoodcreek.org/blog  # its address (URL, -Url)
root     = /home/swc/public_html               # the site around it, when the blog is in a subfolder (optional)
home     = /root/galaxie-release/sites/savewoodcreek   # its release folder (HOME_DIR, -HomeDir)
channel  = live                                # early, live or hold; a blog on hold is skipped
order    = 30                                  # lower goes first
token    = ...                                 # a status token (optional)
releases = https://updates.galaxieblog.org/releases.txt   # a customer blog's release list (CHANNEL, -Channel; optional)
owner    = swc                                 # Linux: the user that owns its files
cfadminuser = admin                            # Windows: if its ColdFusion Administrator asks for a user name
```

For a blog that already has a release folder, such as the first blog in `/root/galaxie-release` or `C:\galaxie-release`, set
`home` to that folder instead of the one `sites add` makes. `sites check` ends with `Every site is OK to apply` or with the
blogs marked STOP.

`galaxie-release sites apply <tag>` updates every blog in order, after one "Go?" (`--yes`, `-Yes` skips it; on Windows it
also asks once for the ColdFusion Administrator password, for every blog). For each blog it runs the pre-checks, then
`apply`, which still waits for approval in that blog when it has `releaseUpdater=yes`. A STOP ends the run there, and the
blogs after it aren't touched. A blog whose post-checks fail is rolled back at once (written in its history as a rollback
without approval, "by sites apply, after the post-checks failed") and the run stops.

### Every site on one screen: the Sites window

One blog, usually galaxieblog.org, can watch every Galaxie site you look after, on any server: Admin, Tools, **Sites**
(Administrators only). It's off until you tick **Look after several Galaxie sites from this blog** there and save, which
writes `sitesPage=yes` under `[default]` in that blog's `config/galaxie.ini.cfm`. Switch off, at the bottom of the window,
stops the checks and keeps the list. **Add this blog** puts the blog itself on the list with one click.

Add each site with its address, its server and its channel. For more than up or down, make a sites token on that site
(Integrations, a new API token with only Site status) and paste it in: the window then shows its build, Galaxie and database
versions, errors in the last 24 hours with the newest one, the last time it couldn't start, and memory, with each server's
memory divided by its sites. The token is kept encrypted, with a key in `galaxie.ini.cfm` (`[sites] encryptionKey`).

Every 5 minutes (a scheduled task, `galaxieSitesWatch<blogId>`, made with the first site) the blog opens each site's home
page and status address. A site that is down, more than twice as slow as usual, or behind the newest build on the promoted
list (Promoted builds, `releases.txt`) is shown first. A site that fails two checks in a row is down: the blog's email
address gets one message then, and one when it's back. The list and the last results are in `config/sitesWatch.json.cfm` and
`config/sitesWatchState.json.cfm`, which are never served.

### Each site's keys

**Keys**, in the Sites window, shows a table of every site's optional keys: Azure Maps, Google Analytics, social media tokens,
sign-in secrets, Stripe and the mail password. Each is set, missing or failing its last test, with the last four characters of
a secret one, and sites that share a key are marked. The sites token (Site status) is enough for the table. **Test the keys**
makes each site try its own, at most once every 5 minutes.

**Replace a key** sends a new one to the sites you tick, over https only. Each site tries it first, where there is a test, and
keeps its old key if it doesn't work. The new key isn't kept on this blog or written to a log. Send needs a code from your
authenticator app or your passkey each time. Quick mode (`releaseApprovalRelaxedUntil`) skips that once, and is then used up for
approving an update too. Stripe's keys, X's four keys, LinkedIn's client secret, the mail password and public ids can only be
changed on the site itself.

A site accepts new keys only after you, on that site:

1. put this in its `config/galaxie.ini.cfm`:

   ```
   [sites]
   acceptKeyChanges=yes
   ```

2. make an API token with only **Keys**, working as an Administrator, and paste it as that site's Keys token in the Sites window
   (Edit). It ends after 90 days unless you choose otherwise.

What was replaced, and by whom, is in the `galaxieSiteKeys` log on both blogs, and in the site's own log of changes made with
tokens. Never the key.

### Remote jobs: check, apply or roll back from the Sites window

Each server can run an agent that picks up jobs from the Sites window: check a release, apply it, or roll back. It is off
until you set it up on that server, and each blog decides what a job may do there, with `remote` in its `sites.conf` block:

```
remote = off      # the default: no remote jobs for this blog
remote = check    # remote jobs may only check a release
remote = apply    # remote jobs may also apply a release and roll back
```

How it stays safe:

- The agent only asks. Every minute it tells the Sites window which blogs it has (names, addresses, channels, releases and
  `remote`, never their folders), and asks for a job with its own token. Nothing is sent to it, and it needs no open port.
- A job only names an action, a blog and a tag. The server runs its own commands, with its own `sites.conf`.
- It applies only a release tag signed with your key (`allowed_signers`, below). On a live blog, only a build on the
  promoted list (`AGENT_RELEASES`, `-AgentReleases`).
- Apply and roll back in the window need a fresh second sign-in step (your code or passkey). The blog's own approval
  (`releaseUpdater=yes`) still applies.
- Every job and its output are in the window and in `agent-jobs/` on the server. Remove the server in the window to stop its
  token at once. Use HTTPS for the address of the blog with the Sites window.

Set it up on a server:

1. In the Sites window, Servers and remote jobs, add the server. Copy its token: it is shown once.
2. Linux: in `/root/galaxie-release/settings`:
   ```
   AGENT_URL=https://galaxieblog.org
   AGENT_TOKEN=gxa_...
   AGENT_RELEASES=https://updates.galaxieblog.org/releases.txt
   ```
   and a cron line, in `/etc/cron.d/galaxie-agent`:
   ```
   * * * * * root /usr/local/bin/galaxie-release agent >> /var/log/galaxie-agent.log 2>&1
   ```
3. Windows: as the account the scheduled task will run as,
   ```
   galaxie-release.ps1 agent-setup -AgentUrl https://galaxieblog.org
   ```
   It asks for the token and the ColdFusion Administrator password, keeps them in `C:\galaxie-release\agent.xml`, encrypted by
   Windows for that account on that computer, and prints the `schtasks` line that runs `galaxie-release.ps1 agent` every
   minute, with the same `-HomeDir`, `-SitesConf`, `-Remote`, `-Signers` and `-AgentReleases` you gave agent-setup. Give
   `-AgentReleases https://updates.galaxieblog.org/releases.txt` there when the server has live blogs.
4. Set `remote = check` for a blog, see it report in the window, run a check, then `remote = apply` when you're happy.

On galaxieblog.org's own server (with `PROMOTE_FILE`), a job may also **promote** a tag that blog has run, for a blog there
with `remote = apply`: the same as `galaxie-release promote <tag>`, and only for a signed tag. A tag that is already promoted
counts as done. Windows agents refuse it.

One blog by hand: `sites check <tag> --site NAME`, `sites apply <tag> --site NAME`, `sites rollback --site NAME`
(Windows: `-SiteName NAME`).

#### The signing key (once, on your own computer)

```
ssh-keygen -t ed25519 -C "galaxie releases" -f ~/.ssh/galaxie-release-signing
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/galaxie-release-signing.pub
git tag -s build-20261230a -m "build-20261230a"      # in place of git tag; then push the tag as usual
```

On each server, put the public key in `allowed_signers` next to the settings (`/root/galaxie-release/allowed_signers`;
Windows: `C:\galaxie-release\allowed_signers`, or `SIGNERS`, `-Signers`), as one line:

```
* namespaces="git" ssh-ed25519 AAAA... galaxie releases
```

`galaxie-release signed <tag>` says whether a tag is signed with a key there. Keep the private key only on your computer,
with a passphrase. `REQUIRE_SIGNED=yes` (`-RequireSigned`) makes every `apply` on that server, by hand too, need a signed tag.

## After an update: reinit and the post-checks

From 5.35, `apply` and `rollback` reinitialize the blog themselves: the updater writes a one-time key to
`config/reinitKey.ini.cfm` and opens `index.cfm?reinit=1&reinitKey=<key>`. The blog takes a key written in the last 10
minutes, once (Application.cfc `reinitKeyMatches`). A release from before 5.35 ignores it, and the updater then says to open
`?reinit=1` by hand as before.

Then the post-checks (also on their own: `galaxie-release postcheck`). Each line starts with `POSTCHECK FAIL` or `POSTCHECK WARN`:

| Check | Fails when |
| --- | --- |
| Home page | It doesn't answer 200 in 3 seconds, or shows the "being updated" or "not available" page |
| The newest post (from the RSS feed) and the admin sign-in page | They don't answer 200 |
| The site around the blog (`root`) | Its front page, or a script or stylesheet it loads from the same site, doesn't answer 200 |
| With a status token: the build | The blog reports another build than the one applied |
| With a status token: errors | The blog has more errors in its last 24 hours than just before the update |
| Speed | WARN only: the home page is more than 1.5 times slower than at the last post-check |

## Approval in the blog

When the blog has `releaseUpdater=yes` under `[default]` in `config/galaxie.ini.cfm` (the updater reads it there only, as the blog does), `apply` and `rollback` wait for an answer in the blog before
they write a file (2026-12-19). The updater writes `config/releaseRequest.ini.cfm`, and the
approval window (admin window 141) opens by itself in the admin for those with **Approve Releases** (`ApproveReleases`, given to
Administrators when it is made; other roles can have it in Roles). Blog Updates has a button for it too. Approve asks for a code
or a passkey; Cancel doesn't. Cancelled, or no answer in 15 minutes (`APPROVAL_MINUTES`, `-ApprovalMinutes`): nothing is
changed. The same window holds updates: while held, `apply` refuses; a rollback still works. Without the ini line nothing of
this shows in the blog, and `apply` asks y/N on the server as before.

In a hurry:

- Quick mode: `galaxie-release quick [hours]` (`.\galaxie-release.ps1 quick [hours]`; 1 hour unless told, 24 at most) writes
  `releaseApprovalRelaxedUntil=<UTC time>` under `[default]` in `config/galaxie.ini.cfm`. Until then the next Approve (or lift of
  a hold) needs no code or passkey. It is good once: the blog marks that value used (`config/releaseRelaxedUsed.ini.cfm`), and
  the updater takes the line out of the ini after the approval (a copy goes to `backups`). The window shows quick mode in red.
  `quick off` ends it sooner. The line can also be typed by hand; a time more than 24 hours ahead is ignored.
  Quick mode on, off and used go in `state/history` (lines starting `quick`; `status` shows them, `rollback` skips them), and
  the blog raises a "Release approval" admin notification when quick mode is on and for every approve, cancel and hold
  (Notification Log; can be turned off in Notification Preferences).
- `--no-approval` (`-NoApproval`) skips the blog altogether, for `apply` and `rollback`: when the blog is down or a fix must go
  out now. Who ran it goes in `state/history` and `state/no-approval.log`. A hold still refuses `apply`; with the blog down,
  remove `config/releaseHold.ini.cfm` on the server to lift it.

## Database changes

A database change ships as a step in `installer/updates/steps/` (see the README there): the blog runs each step once, on its
next start or `?reinit=1`, and `check` lists the steps a release brings. No SQL is pasted by hand.

## Windows

`galaxie-release.ps1` does the same on Windows (IIS, Adobe ColdFusion), with the same commands and checks. It needs Git for
Windows. Its defaults are gregoryalexander.com's; `-Site`, `-Url` and `-HomeDir` set them for another blog. Instead of Lucee's
cache page, it asks for the ColdFusion Administrator password and clears only the changed files from the template cache, as
`apply-files-to-server.ps1` does.

## What counts as the same file

Windows line ends (CRLF) don't count, and neither do the long text column types the blog writes into nine of its ORM entities
for its own database (`models/DatabaseOrmTypes.cfc`): the release has SQL Server's.

## The first time

`adopt` lists every file that isn't the release's. `adopt <tag> --repair` (`-Repair` on Windows) backs those files up and
writes the release's versions, then records the release. Folders a blog keeps as its own go in `exclude.local` first, one
per line, such as `/images/background/themes/`.
