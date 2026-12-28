# Updating Galaxie Blog

This page explains how to update an existing Galaxie Blog to the current version (5.35). It works for any older version, including 4.32, 4.5, 4.66, 4.8, 4.9, 5.0 and 5.2. An older blog can go straight to 5.35 in one step: the update runs every database change that is missing, in order, and it is safe to run more than once.

You do not need to run the installer again, and your posts, comments, users and settings are kept.

## Before you start

1. **Back up your database.**
2. **Back up your settings file.** It holds your datasource name and settings. It's `config/galaxie.ini.cfm`, or `org/camden/blog/blog.ini.cfm` on 5.2 and older. Don't delete it: without it, the blog forgets its settings and starts the installer again. From 5.35 the download has no settings file in it, so an upload can't write over yours.
3. Make sure that your database user can create and alter tables. The update adds columns and tables.
4. **Save your footer first (new in 4.8).** The footer that was built into the blog is now a neutral default. If your blog shows your own text in the footer, copy it into the administrative site under **Themes, Composite Footer** and save it *before* you upload the new files. The Composite Footer is shown instead of the default.
5. **On Adobe ColdFusion 2023 Update 26, ColdFusion 2025 Update 14, or later:** if your blog's own domain points to the server itself (for example in the server's hosts file), the new outbound network policy of these updates blocks the blog's scheduled tasks (scheduled post releases and booking reminders) without an error. Add the blog's `/api` address (`/common/services` before 5.35) to `outboundNetwork.allowList` in `cfusion/lib/security-settings.json` and restart ColdFusion. See [ColdFusion's October Update Quietly Stopped My Scheduled Tasks](https://www.gregoryalexander.com/blog/2026/10/18/coldfusions-october-update-quietly-stopped-my-scheduled-tasks).

## Updating to 5.35: read this first

* **Your settings file moves.** When the blog first starts, it copies `org/camden/blog/blog.ini.cfm` to `config/galaxie.ini.cfm` by itself. Keep the old file in place until then.
* **Many files move from `common` to `assets`.** The update moves files you added yourself, such as fonts or a licensed Kendo, and corrects the old addresses saved in your posts and settings. If your own templates or another site link to `/common/js`, `/common/css`, `/common/fonts`, `/common/images` or `/common/libs`, change those links yourself.
* **Restart ColdFusion or Lucee after you upload the files.** `?reinit=1` isn't enough this time, because the server can keep using the old code. If you can't restart it yourself, ask your host.
* **SQL Server: text columns become Unicode** the first time the blog starts, so text in every script is saved as you typed it. A big database can need more than one start to finish. Back it up first. On Adobe ColdFusion, also open the datasource's **Show Advanced Settings** and check **Enable High ASCII characters and Unicode for data sources configured for non-Latin characters**.
* **Editors can publish now.** The Editor role gets **Schedule and Release Posts**. If you don't want that, uncheck it for Editor in the **Roles** window after you update. It stays off.
* **Do you use Azure Maps? Replace your key after you update,** because earlier versions showed it in your pages. The steps are in [Updating Galaxie Blog](https://galaxieblog.org/updating-galaxie-blog#azure-key).

## A blog on a server you run

If your blog runs on your own Linux or Windows server, the release updater in `tools/release` updates it from Git: it shows what
a release changes, backs up, updates, and can roll back. See [tools/release/README.md](tools/release/README.md). With CommandBox,
`galaxie update` takes the newest release from GitHub. The steps below are for updating by hand.

## Updating

1. **Upload the new files** over the old ones, all of them. Do not upload only some of the folders, because 5.35 changed files in nearly all of them.
2. **Delete these two files** if they are still there (they are not used any more, and the update also removes them):
   * `/admin/Application.cfc`
   * `/admin/ApplicationProxyReference.cfc`
3. **Restart ColdFusion or Lucee, then the blog.** Restart the blog by opening the home page with `?reinit=1` at the end, for example `https://yourdomain.com/blog/?reinit=1`.
   * A blog that is still on an old database shows a short page that says *This site is being updated*. That is expected: visitors get that page instead of errors until the database is updated.
   * Open the home page (not the administrative site) first. The very first request after uploading starts the application, and a request to `/admin/` that arrives before that can show an error such as "application not initialized". Just reload after the home page loaded.
4. **Log in to the administrative site** (`/admin/`). When the database needs to be updated you are taken to the **Update the database** page. It shows the version of your files and of your database, and lists the updates that will run.
5. Press **Update the database**, answer **Yes**, and wait until it says that it is done (it takes a few seconds, sometimes a minute).
6. Open the site and check it. You can use the **Refresh Site** button in the administrative site once, to be sure that every cached page is rebuilt. If the image dialog of the post editor looks like the old one, do a hard reload of the browser (Ctrl+F5), some of the TinyMCE files changed.

After this, the **Blog Updates** window of the administrative site shows when a new version is available and has the same Update the database button for future updates.

## What is changed for you

* The database is updated with what the versions in between added: missing fonts and themes, map providers and map types, marking your existing entries as blog posts (not pages), and the visitor log options. Tables and columns that the new version needs are created when the blog starts.
* Files that are no longer used, from all of the versions in between, are deleted by the update.
* The columns that hold long text (posts, comments) are set up automatically for the database type that the installer saved in the settings file. The old manual step of copying database specific ORM files is gone.
* The datasource is read from the settings file. On Lucee you do not need to create a datasource with a special name, and you can run several blogs on one server, each in its own folder with its own settings file.
* **4.8:** the update fills in the new settings, creates the tables that Page Collections use, and moves the old single *parent site* link of Blog Settings to the new **Configure Menu** window. The top menu is now built from Configure Menu (your own links), Categories and your Page Collections (mark a collection *Show in the top menu*). The footer is the neutral default unless you saved a Composite Footer (see *Before you start*).
* **4.9:** the update creates the tables for Forms, Events, Bookings, Payments and Members, and adds the Upcoming Events pod. Everything starts empty and switched off until you set it up. **Member accounts start switched off** on an updated blog: turn them on in Blog Options, after the blog's email address is filled in under Blog Settings. To take payments, connect Stripe in Blog Options, Payments. **Error emails now come as one summary a night** (Blog Options, Error emails); the first page view after the update sends a summary of the last 24 hours.
* **5.0:** the update creates the tables for Scenes and the Shop and adds the new columns for post heroes, the Site Wizard and the menu. Six starter scenes are added the first time you open the Scenes window. It puts back any missing background picture of a built-in theme, and in themes you haven't changed it removes the favicons that were loaded from gregoryalexander.com and uses the theme's background picture as the picture for shared posts. Your posts, theme settings and home page stay as they are: the Site Wizard does not open by itself on an updated blog, and if you open it, it starts with nothing checked and keeps your home page. The blog's application name changes with this version, so everyone is signed out once after the update; just sign in again. The update also adds indexes to the visitor log tables; on a blog with a large visitor log this can take a minute or two, so let the Update the database page finish.
* **5.02:** the update makes the Privacy page (linked from every footer) and the Email Log table. If your blog already has a page titled Privacy, that page is used as it is.
* **5.2:** the update adds the columns for who can read a post and who can send a form. Everything new (members-only posts, the new ways to sign in, two-step sign-in) is off until you set it up. **New posts are now emailed only to subscribers who confirmed their address.** The link in the confirm email didn't work in some older versions, so real readers may not be confirmed: open **People, Subscribers** in the administrative site and check **Verified** for the readers you know, before you release your next post. The update tells you how many there are.
* **5.07:** the update adds the column for how a post's hero heading moves. The blog also adds indexes the next time it starts, which make SQL Server and PostgreSQL faster on the tables that link posts to their categories, tags, pictures and comments. If you run Galaxie in Docker, see [DOCKER.md](DOCKER.md).

* **5.35:** the update makes the tables for webhooks, plugins, languages, wording and Journeys, and adds the columns for translations and visitor locations. Some of this happens when the blog starts, before you press the button; the Blog Updates window lists it. The old BlogCFC file manager is removed. See *Updating to 5.35* above for what to check.

## Tips for uploading the files

Most problems with an update come from the upload, not from the blog. These are the things that we have seen.

* **Upload into the right folder.** The files go directly into the folder that holds `Application.cfc` and `index.cfm`, or into the folder named `blog` if that is where you installed the blog. Do not extract an archive inside of the blog folder if the archive already starts with a `blog` folder, or you get a second folder, `blog/blog`, and the blog will find the incomplete copy there. If that happened, delete the extra folder, and then clear the caches of your server (see below).
* **Some servers do not let you overwrite a file that is already there.** The upload of that file fails with 'Access denied' or 'Permission denied', and it can work when you try again. When it keeps failing, delete the file on the server first (with your hosting control panel's file manager), and then upload it again.
* **Do not trust an FTP program that says 'same' or 'not transferred'.** Some programs (Dreamweaver, for example) remember what they uploaded before, and skip a file that they believe is already on the server, even when it is not, or when it is an old version. Use the program's **Put** command on the files or folders to force the upload, or use the file manager of your hosting control panel. Afterwards, look at the size of a few files on the server (the file manager shows it) and compare it with the size on your computer.
* **On Linux, upper and lower case letters count.** `latestVersionCheck.cfm` and `latestversioncheck.cfm` are two different files. Use the names exactly as they are in the download, and never rename a file to lower case, or let a program do it for you.
* **Leave your old `org/camden/blog/blog.ini.cfm` where it is** until 5.35 has started once. The blog copies your settings from it.
* **Upload every file.** Version 5.35 changed files in many places (the components in `models` and `api`, the templates, `assets`, the installer). If you only upload some of the files, the blog can start with a mix of old and new files, and stops with errors such as a field or a function that 'does not exist'. When you see an error like that, a file in that area is still the old version.
* **If you edited `robots.txt` yourself, keep your copy too.** The download has a standard `robots.txt` that would replace yours. You don't need the new one: from 5.03, when the blog restarts it only changes the old `Sitemap: https://www.gregoryalexander.com/blog/googlesitemap.cfm` line, if your copy still has it, to your own blog's sitemap, and leaves the rest of your file alone.
* **Restart, or clear the caches, after moving or deleting files.** ColdFusion and Lucee remember where they found a component, and the database mapping (the entities) is read when the application starts. After you fix files on the server, restart the ColdFusion or Lucee service (or ask your host to), or at least clear the template cache in the administrator, and open `/?reinit=1` after you signed in.
* **See the real error.** While the blog is starting, the error page only says that an error occurred. Add `?startupDebug=1` to the address (for example `https://yourdomain.com/?startupDebug=1`) and the real error is shown. It is also written to a log file named `galaxieBlogStartup.log` (errors while the blog starts) or `galaxieBlogErrors.log` in the logs folder of ColdFusion or Lucee. Please include that message when you ask for help.

## If something goes wrong

* **A blank page or an error after uploading the files:** you probably skipped step 3. Open `/?reinit=1` of the blog and try again.
* **The update page says that the blog has not finished starting:** open the home page once and reload the update page.
* **The update stops with an error:** the result window shows the step that failed. Nothing is deleted by the update except the unused files. Fix the problem (for example the database permissions) and press the button again, updates that were done are skipped.
* **You want to go back:** restore the database from your backup and upload the old files again.

Questions and problems are welcome at https://www.gregoryalexander.com/blog/.
