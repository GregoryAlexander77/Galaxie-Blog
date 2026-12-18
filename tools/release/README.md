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
galaxie-release apply build-20261219a     # asks, then backs up, updates, stamps, clears the cache, smoke tests
```

Then sign in and open `?reinit=1` once. `galaxie-release status` shows the release and its history, and `galaxie-release
rollback` goes back to the one before.

The check says, for every file the release changes: `new` (already the release's), `old-ok` (the version the release was built
on: safe to replace), `to-add`, `to-delete`, `gone` (already deleted), `kept` (the owner's own file), and `DIFFERENT` or
`MISSING` when the server has something else. Any DIFFERENT or MISSING stops the update, as with the packages.

## Database changes

A release with a database change still needs its SQL step until those steps move into the blog's own database updater
(step 4 of the proposal). Until then, its notes say so, and the SQL goes on before `apply`, as today.

## Windows

The PowerShell version for gregoryalexander.com follows once this one has run on galaxieblog.org.
