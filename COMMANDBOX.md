# Galaxie Blog with CommandBox

[CommandBox](https://www.ortussolutions.com/products/commandbox) starts a CFML server from a folder with one command. Galaxie
comes with the two files it needs: `server.json` (Lucee, its database driver and ORM, the port) and `.cfconfig.json` (the
`galaxie` datasource).

You need CommandBox and a MySQL or MariaDB database. Docker isn't needed. To try Galaxie with no database of your own, use
Docker instead (see [DOCKER.md](DOCKER.md)): it brings MariaDB with it.

## Start

1. Make an empty database and a user who can change it, for example:

   ```sql
   CREATE DATABASE galaxie CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   CREATE USER 'galaxie'@'localhost' IDENTIFIED BY 'a-password';
   GRANT ALL ON galaxie.* TO 'galaxie'@'localhost';
   ```

2. In the Galaxie folder, copy `.env.example` to `.env` and set `DB_PASSWORD`. If the database isn't on this computer, or has
   another name or user, set `DB_HOST`, `DB_PORT`, `DB_NAME` and `DB_USER` too.
3. In the Galaxie folder, run:

   ```
   box server start
   ```

   The first start takes a few minutes: CommandBox downloads Lucee, and Lucee installs its MariaDB driver and ORM. The
   browser then opens at http://localhost:8888 and the Galaxie installer starts. Under **Database**:
   * **Datasource:** `galaxie` (it is already set up for you)
   * **Database:** MySQL or MariaDB

   Press **Check the connection**, then finish the installer and the Site Wizard.

## Stop and start again

```
box server stop
box server start
```

`box server log` shows the server's log, and `box server open` opens the blog in the browser.

## The galaxie commands

Galaxie also adds its own commands to CommandBox. Install them once, from the `commandbox` folder of Galaxie:

```
box install D:/path/to/galaxie/commandbox
```

Then, in the blog's folder:

| Command | What it does |
|---|---|
| `galaxie info` | The blog's version, whether it's installed and running, its plugins, and whether a newer version is out. |
| `galaxie update --check` | Only says whether a newer version is out. |
| `galaxie update` | Downloads the newest version from GitHub and copies it over the old files, keeping your settings file, `.env`, `robots.txt`, `server.json` and `.cfconfig.json`. A zip of the old files is saved first. Then restart the server, sign in and press **Update the database**. `from=<zip>` uses a zip you downloaded yourself, `--dryRun` only shows what it would copy. |
| `galaxie backup` | One zip with the blog's content (every post, page, picture and comment, which **Import and Export** brings back) and its own files: the settings file, `.env`, plugins, `robots.txt` and the enclosures folder. It goes in a folder next to the blog's, named after it with `-backups`. |
| `galaxie plugin list` | The plugins in the plugins folder, and what's wrong with any that can't be turned on. |
| `galaxie plugin create <name>` | Starts a new plugin from the example plugin (see [plugins/README.md](plugins/README.md)). |
| `galaxie plugin install <zip, folder or https address>` | Puts a plugin into the plugins folder. A plugin can do anything the blog can, so install only plugins you trust. |
| `galaxie plugin remove <name>` | Deletes a plugin's folder. Turn it off in the **Plugins** window first. |
| `galaxie api /posts` | Reads a route of the blog's API and shows the JSON. With no route it lists the routes. |

`help galaxie update` (or any other command) shows all of its options. Options with a value are written without dashes, as
`name=value` (`from=D:/Downloads/galaxie.zip`); options that are on or off take two dashes (`--dryRun`). When a command has a value
with no name, such as `galaxie api /posts`, and you add a named option, name the first one too: `galaxie api route=/posts
url=https://example.com`.

The content part of `galaxie backup` comes through the blog's API, so it needs a token: in the administrative site, open the
**Integrations** window, make a token and check **Backup**, then put it in `.env`:

```
GALAXIE_TOKEN=the-token
```

The commands find the blog at this folder's CommandBox server. For a blog that runs elsewhere (ColdFusion, IIS, another
server), put its address in `.env` as `GALAXIE_URL=https://example.com`, or add `url=https://example.com` to the command.
`galaxie backup url=https://example.com --noFiles` backs up the content of a blog on another server.

The backup zip holds the settings file and `.env`, which have passwords: keep it somewhere safe. Settings, themes and users are
only in the database, so back up the database itself too (for example with `mysqldump`).

## Notes

- **Another port.** Set `BLOG_PORT` in `.env` before you run the installer. Scheduled posts and booking reminders call the blog
  at its own address, so if you change the port after installing, also change the blog's address in Blog Settings.
- **Email.** Set the mail server in the administrative site, under Blog Settings.
- **SQL Server.** `.cfconfig.json` sets up MySQL or MariaDB. For SQL Server, make the `galaxie` datasource yourself in the Lucee
  administrator (http://localhost:8888/lucee/admin/server.cfm) before you run the installer.
- **Your own computer only.** This is for trying Galaxie and for working on it. For a public server, put a web server with
  HTTPS in front of it, and keep the Lucee administrator closed to the outside.
- `.env` holds your database password. CommandBox doesn't serve it, `server.json` or `.cfconfig.json` to the web, and Git
  leaves `.env` out.
