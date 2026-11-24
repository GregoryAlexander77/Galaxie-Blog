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
