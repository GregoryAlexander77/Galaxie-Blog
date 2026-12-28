
# Galaxie Blog
Galaxie Blog is intended to be the most beautiful and functional free, open-source ColdFusion-based blog in the world. While it can’t go toe-to-toe with Wordpress functionality, I believe that Galaxie Blog competes with Wordpress in core blogging functionality, especially with its abundant theme-related features and support for various rich media.

## Documentation

The Galaxie Blog documentation is at https://galaxieblog.org/. Gregory's Blog (https://www.gregoryalexander.com/blog) runs on the same codebase found here, and many of its how-to articles discuss how we have implemented some of the logic.

Where Galaxie goes next: see the [roadmap](ROADMAP.md), or the full version at https://galaxieblog.org/roadmap. Want to help? See [CONTRIBUTING.md](CONTRIBUTING.md).

## Installation

You must have a ColdFusion installed on a server.
Your web server must have ColdFusion installed. Galaxie Blog 5.35 has been tested on Adobe ColdFusion 2025 and on Lucee 7.1. Earlier 5.x versions were also tested on ColdFusion 2023 and Lucee 6, and older ones on ColdFusion 2016, 2018 and 2021.

Theoretically, the blog may support any ColdFusion edition starting from ColdFusion 9. However, your mileage may vary.
We have successfully tested using Apache, TomCat and IIS.
Galaxie Blog runs on Lucee, the open-source CFML engine, as well as on Adobe ColdFusion. https://galaxieblog.org/ runs on Lucee with MariaDB.

Many ISPs offer ColdFusion servers for as low as 12 dollars a month. I use Media3.net, and they have been terrific. You can find out more by searching the web for ColdFusion hosting.

1. Galaxie Blog can be downloaded from the Galaxie Blog Git Hub Repository.

2.  Once downloaded, upload the entire contents into your desired location on a web server
- You can install the contents in the root or in a folder in the root directory of your server.
- We have tested the blog in the root, and in 'blog' and 'galaxie' folders.

3. Create the database to install Galaxie Blog in.

Galaxie Blog 5.35 is tested on ColdFusion 2025 and Lucee with each of these:
- Microsoft SQL Server
- MySQL and MariaDB
- PostgreSQL
- Oracle
- IBM Db2 11.5 or later (make the database with 32 K pages: `CREATE DATABASE GALAXIE PAGESIZE 32 K`; on Adobe ColdFusion, also add `progressiveStreaming=2` to the datasource's address)
- SQLite and Apache Derby, which need no database server. Keep the database outside your web folder.

Oracle, Db2, SQLite and Derby may need a driver (a .jar file) that your server doesn't come with. See [Which Database?](https://galaxieblog.org/installing-galaxie-blog-466#databases).

Create a **new, empty** database for the blog. The installer only installs into an empty database: it checks the datasource that you enter and stops if the database already contains a Galaxie Blog, so that it can never overwrite an existing blog. Use a database name made of letters and numbers (no dots).

4. Create a datasource for the new database in the ColdFusion (or Lucee) administrator, and make sure that it verifies. The installer asks for its name and checks that it exists and connects before going on.
- **Adobe ColdFusion: allow Create, Drop and Alter.** Open the datasource, press **Show Advanced Settings**, and under **Allowed SQL** check **Create**, **Drop** and **Alter** (leave the others as they are). Newer ColdFusion versions can leave them off, and then the install stops part way with *Executing the SQL statement is not allowed*, and the blog afterwards shows *This site is being updated*. Galaxie creates a few tables itself, and later updates add and change columns.
- **Adobe ColdFusion and SQL Server:** under **Show Advanced Settings**, also check **Enable High ASCII characters and Unicode for data sources configured for non-Latin characters**. Without it, text such as Arabic, Chinese or Russian turns into question marks.
- **Adobe ColdFusion 2025 and MySQL/MariaDB:** ColdFusion 2025 no longer includes the MySQL driver. Download MySQL Connector/J (https://www.adobe.com/go/mysql_connector), put the jar in ColdFusion's `cfusion\lib` folder, and restart ColdFusion before you make the datasource.
5. Make sure the web server serves WebP pictures and web fonts
Galaxie Blog uses WebP pictures (the sample logos, theme pictures and the copies it makes of your uploads) and web fonts. The web server needs a mime type for each of these; without one, IIS answers *404.3* and the pictures show as broken and some text doesn't display. Most web servers already have them; older IIS installs may not.

- .webp (use image/webp as the mime type).
- .woff (use font/woff as the mime type).
- .woff2 (use font/woff2 as the mime type).

On IIS, add them for the whole server in a PowerShell window opened as administrator (one line at a time; if a line says the entry already exists, that type was already set up):

```powershell
& "$env:windir\system32\inetsrv\appcmd.exe" set config /section:staticContent /+"[fileExtension='.webp',mimeType='image/webp']"
& "$env:windir\system32\inetsrv\appcmd.exe" set config /section:staticContent /+"[fileExtension='.woff',mimeType='font/woff']"
& "$env:windir\system32\inetsrv\appcmd.exe" set config /section:staticContent /+"[fileExtension='.woff2',mimeType='font/woff2']"
```

Or by hand: IIS Manager, select the server, open **MIME Types**, and **Add** each one.

6. Installing the software

- Migrate to the URL of your uploaded blog, and the blog should automatically open the installer. For example, if you uploaded the files to the root directory, go to http://yourdomain.com/.
- If you uploaded to a blog directory in your root, go to http://yourdomain.com/blog/, etc.
- The installer will guide you and ask you to enter information, such as your URL, blog name, and other information. 
The installer has four short steps: your site, the database, your account, and Install. It should not take more than five minutes. Afterwards the Site Wizard opens to help you make the site your own.
Be sure to write down your chosen user name and password. You will need to retain this information. Galaxie Blog does not retain passwords—they are hashed using the strongest publicly available encryption process and cannot be recovered.
- Once you are done, the installer will automatically create the database and import the needed data. The final step may take a while for the software to be installed. If there is a time-out error, refresh the browser, and the installation should continue.
- If you get **File not found: /index.cfm** right after uploading (most often when you replace a site's files in the same folder, as for a reinstall), ColdFusion is still using its template cache from the old files. This happens when *Trusted Cache* is on. In the ColdFusion administrator, open Server Settings, Caching, and press **Clear Template Cache Now** (or restart ColdFusion), then reload the page. Lucee: Settings, Performance/Caching, clear the template cache.
- If the blog shows *This site is not available right now* while it starts, the reason is written to the `galaxieBlogStartup.log` file in the logs folder of ColdFusion or Lucee, and is shown when you add `?startupDebug=1` to the address.

7. Once installed, you should see your new blog with a 'No Entries' message on the front page. You will not see any blog posts until you make them using the administrative site; see below.
8. Check the blog's email address. The Site Wizard's first screen fills it in with your own email; if you skipped it, open Blog Settings and fill in the Blog Email Address. The blog sends no email until it is filled in (member sign-in links, comment notices, subscriber email and error summaries). If you leave the Mail Server empty, the blog uses the mail server set in the ColdFusion or Lucee administrator.
    
## What's new in 5.35, the Snow Dog Edition

A major update. **Before you update, read the 5.35 notes in [UPGRADING.md](UPGRADING.md):** the settings file and many other files have moved, the server needs a restart, and Editors can publish posts.

- **Journeys.** A road trip that plays in a post's hero: a car drives the real road on a map, with your pictures, place cards, optional detours, other roads to choose from, elevation and the weather at each stop. You don't need an Azure Maps key to make one. Satellite pictures cover the United States; elsewhere, use the street map. Galaxie's own backup doesn't include maps, journeys or carousels yet, so back up your database and the `enclosures` folder too.
- **Statistics.** Charts of what people read, where they come from and when, built in, so you don't need Google Analytics. Click a point to see what's behind it.
- **Roles.** See what each role can do, change a role, or make your own.
- **More than one language.** English, French, Spanish and German come with Galaxie, and you can add others. Each post can have a translation with its own address. Native speakers haven't checked the French, Spanish and German yet.
- **More databases.** PostgreSQL, Oracle, IBM Db2, SQLite and Apache Derby, as well as SQL Server, MySQL and MariaDB. On SQL Server, text in every script is saved as you typed it.
- **BoxLang, new in this version.** Galaxie now runs on BoxLang too. It has been tested there far less than on ColdFusion and Lucee, so try it on a test site first. Give the blog a database user that can see only that blog's database, or the tables aren't made.
- **Files and documents.** A file manager in the administrative site, and documents your readers can download, for everyone or only for some groups.
- **Social media.** Share a new post on Bluesky, Mastodon, LinkedIn, X, a Facebook Page, Threads and Instagram. People on Mastodon and similar sites can follow your blog.
- **An API, webhooks and plugins,** so other programs can work with your blog and you can add to it without changing its files.
- **Several sites in one place.** The Sites window shows all your Galaxie blogs and emails you when one goes down.
- **Your Azure Maps key stays on your server.** Earlier versions showed it in your pages, so replace the key after you update.
- **CommandBox.** Start Galaxie with one command, and update it with `galaxie update`. See [COMMANDBOX.md](COMMANDBOX.md).
- **Code in script.** Most of Galaxie is now cfscript, in smaller components and a cleaner folder layout.

The full list is in the [Release Notes: 5.35](https://galaxieblog.org/release-notes-535).

## What's new in 5.2, the Watch Dog Edition

A major update. Update as usual (see [UPGRADING.md](UPGRADING.md)). **If you email new posts to subscribers, read the note about confirmed subscribers there.**

- **Members-only posts and pages.** Choose who can read each post or page: everyone, signed-in members, or the member groups you pick. Groups can be filled by hand, by rules, or by a booking, an event sign-up or a purchase. Parts of a page can be shown only to some people, and the blog can run inside a company intranet.
- **More ways for members to sign in.** An emailed link, Google, Microsoft, GitHub, a passkey, or another OpenID Connect service such as Okta or Keycloak. Set them up in **Sign-in Options**.
- **A safer administrative site.** Two-step sign-in with an authenticator app or a passkey, recovery codes, and Windows sign-in for company networks (IIS with Active Directory).
- **Autosave and revision history.** Edit Post keeps a copy as you type, so a crash or a closed browser doesn't lose your work. Every save is kept too: compare two copies and restore an older one. A deleted post can be brought back for 30 days.
- **Backup, Import and Export.** Put a whole blog's content in one zip file, and import it into another Galaxie blog, on any database. You can also import from WordPress, Wix, BlogCFC, or any RSS or Atom feed.
- **Notifications** in the administrative site for comments, subscribers, bookings, sign-ups, orders, form messages and errors, and for members when someone replies to them. Each administrator chooses which ones to get.
- **Writing.** Tabs and callouts (Info, Tip, Warning, Important) in posts, simpler Create and Edit Post windows, and hover tips in the administrative site.
- **Comments.** A thumbs up or down under each comment, and members' own pictures.
- **Post cards.** The author's picture, name and date sit at the bottom, and the whole card opens the post.
- **Search engines.** IndexNow tells Bing and others when a post or page changes. A development site stays out of feeds and sitemaps, and doesn't email your readers.
- **Smaller pictures.** Pictures are made smaller in your browser as you upload them, and your readers get a small WebP copy. It works on every server, also on ColdFusion 2023 and older, which can't make WebP. Share pictures and emails still use a JPG or PNG.
- **Faster pages.** A post's top picture loads first, pages don't jump while their styles load, and Galaxie in Docker compresses and caches its files.
- **A ready-made Petition form,** and an option to let only signed-in people send a form.
- **Feeds.** Choose how many posts a feed has, and feed readers can ask for older ones with `?page=2`.
- **Visitor counts.** New visitors are recorded by their own browser, so most bots are no longer counted. Expect lower numbers after the update: that's the bots leaving.
- **Admin home.** Choose which cards show under *Up next*.
- **Cover pictures.** Use a still of a post's hero or scene as its cover, with the hero's words on it if you like.
- **Free pictures.** Sample logos and theme backgrounds you can use on your own blog, under the same Apache 2.0 license as Galaxie. We're making more.
- **Fixes and security improvements.** The grids in the administrative site save and keep their rows filled in, the Confirm Subscription link works, new post emails don't stop at one bad address, and many more. We recommend that everyone updates.

## What's new in 5.07, the Sea Dog Edition: now with Docker

A big update, with several planned updates combined into one. There are no 5.03 to 5.06. Update as usual (see [UPGRADING.md](UPGRADING.md)).

- **Galaxie in Docker.** Try Galaxie on your own computer with one command: Lucee, MariaDB and a mail catcher, so nothing the blog sends leaves your computer. See [DOCKER.md](DOCKER.md).
- **Comments.** Bold, italics, code blocks and links for everyone, while comments stay plain text underneath. New comments appear on their own while people read, and a setting in Blog Options turns this off or changes how often it checks. You can reply from the administrative site in its own window, and **Trusted Commenters** lets members you choose post without waiting for approval while they are signed in.
- **Scenes.** A Scene wizard, and a **Layout** choice in Create and Edit Post, so an article or page can be a full scrolling scene. Insert, Scene puts a scene in the text.
- **Heroes.** A Moving hero (a picture or layers that move as you scroll) with its own wizard, gradients that move, one Hero text window for every kind of hero, a new Parallax hero style, and a post's hero and cover image side by side in Edit Post.
- **A Forms wizard** for building a form step by step.
- **The post editor.** TinyMCE 5.10.9, and a code editor for Source code. Create and Edit Post now share the same layout at the top.
- **Author.** The author's photo in a small circle next to "by ..." on the post cards, and who wrote each post in the Recent Posts pod. Pages no longer show a byline.
- **Safer by default.** A confirmation before every delete or remove in the administrative site, and error reports to the project only if you choose to send them.
- **Faster on SQL Server and PostgreSQL:** indexes on the tables that link posts to their categories, tags, pictures and comments, added automatically when the blog starts.
- **Say hello and cfblogs.org in Blog Options,** for blogs that were updated rather than installed.
- **Fixes:** robots.txt points to your own blog's sitemap, and admin icons no longer go blank after opening a grid.

## What's new in 5.02

A small update to 5.01. Update as usual (see [UPGRADING.md](UPGRADING.md)).

- **A Privacy page.** Every blog gets a released page named Privacy, linked from the footer. It says what the blog keeps about visitors and for how long, written from the features your blog uses. A page already titled Privacy is used as it is. Edit it like any other page.
- **Google Analytics asks first.** When the blog uses Google Analytics, visitors see a small banner and Analytics only starts after they choose OK. It can be switched off in Blog Options.
- **Email Log.** A new window in the Logs group lists every email the blog sent or failed to send, such as new posts to subscribers, bookings, orders and test emails. Rows are kept for 90 days.
- **Author and date on the post cards.** The card grid, the home page cards and the Popular strip show who wrote each post and when it was published.
- **Hero editor:** a parallax hero can be held on screen and then give way to the post with a soft edge, a sharp edge or a fade, and an **Open in the Scene editor** button opens the scene a post shows.
- **Fixes:** a held scene hero's soft edge fades into the post instead of a dark band, and the post's links under it can be clicked; the hero style cards no longer show the blog's style twice.
- **Getting ready for BoxLang:** the blog no longer depends on page context methods BoxLang lacks, and date columns no longer have an empty default. Nothing changes on Adobe ColdFusion or Lucee.

## What's new in 5.01

A small update to 5.0, mostly fixes. Update from 5.0 as usual (see [UPGRADING.md](UPGRADING.md)), then **run the card tool once** (below).

- **Card pictures are small again.** Cards on the home page and in collections no longer load the full-size upload: each picture gets a 640px card copy in `/enclosures/cards/` (WebP where the server can write it, JPG on ColdFusion 2023). New uploads get theirs by themselves. For the pictures you already have, sign in and open `/common/cfc/TestUtility.cfc?method=makeCardImages&confirm=true` (`/tools/TestUtility.cfc` from 5.35) once (run it again if it says there are more), then reinit.
- **Share pictures** (Facebook, LinkedIn, X) use the JPG or PNG copy before the WebP one, and say their size.
- **Export to Excel** on the Error Log, Visitor Log, Subscribers and Comments grids.
- **Popular Blogs** stays hidden until your blog has enough posts (20 by default, Blog Options).
- **Signed out in the middle of something?** The administrative site signs you back in where you were.
- **Site Wizard:** two opt-in boxes, to say hello to the Galaxie Blog project and to ask for your blog to be added to cfblogs.org. Both are off unless you check them.
- **Fixes:** the Scene editor's Save closes the window, links to comments go to the comment, the image quality slider on phones, the traffic cards on the administrative home page refresh themselves one at a time, scenes in posts sit under the floating menu, a comment's cached list is cleared when it's approved, and a reinit no longer stops clearing the cache at the first file it can't delete.

## What's new in 5.0 (Howl at the Moon Edition)

Galaxie Blog 5.0 is about how your blog looks and moves.

- **Scenes.** Scrolling stories at the top of a post or page, animated with GreenSock: layered heroes whose layers move at different speeds, photo, animated, gradient and video heroes, text blocks, slideshows, maps, forms and products. Every blog starts with six ready-made scenes, the gallery has many more, and the Scene editor builds your own with a live preview.
- **Post heroes.** The Enclosure is now the Hero, with four styles (Classic, Tall and held, Tall band, Magazine), hero text with its own font, color, shadow and glow, and a parallax hero picked from ready-made pictures right in the Hero editor.
- **The Site Wizard.** A new blog is set up in a few screens: name, theme, logo, about you, starter content and home page, with a live preview. The installer is now one page. Until your first post, the home page shows a getting-started post with what's left to set up.
- **The Shop.** Products, downloads and services, a cart and checkout through your own Stripe account, orders with shipping and refunds, and download links.
- **A new administrative home page** with Up next and this week's visitors, a Themes window with a live preview, one-step Delete in the grids, test buttons for the mail, database and Stripe settings, and private notes.
- **Comment replies,** a Remember me that works, and visitors see only approved comments.
- **Faster and lighter:** the home page reads its posts in two quick steps, the visitor logs get the indexes they need, the cfblogs.org feed is read in the background, the visitor log is tidied once a day instead of on every visit to the administrative site, and the Visitors grid loads one page at a time. Public pages always use the lighter Kendo Core, even when you're signed in.
- **When a page gets slow:** `?galaxieTimings=1` shows where a page spends its time, and single features can be switched off in `galaxie.ini.cfm` while you look into it.

The full list is in the [Release Notes: 5.0](https://galaxieblog.org/release-notes-50).

## What's new in 4.9 (Join the Pack Edition)

Galaxie Blog 4.9 turns the blog into a place where visitors can do things: send a form, sign up for an event, book a time with you, and pay. Everyone who does is brought together in one list, Members.

- **Forms.** A dozen ready-made forms (Contact, Request a quote, Feedback, RSVP and more), placed with *Insert, Form* and used as they are, or changed with *Edit this form*. Ten field types, required fields, choice limits, public sign-up lists, and submissions exported to CSV.
- **Events.** A post can be an event, with a date, time, time zone, location and host: an event card with Add to Google Calendar, sign-ups with capacity, guests and paid places, an Events page, a calendar feed and an Upcoming Events pod.
- **Bookings.** Booking types, locations (in person, online or by phone), weekly hours and booking pages; approval, reminders, cancel and reschedule links, and a bookings calendar.
- **Payments.** Paid bookings and paid events through your own Stripe account, with deposits, tax, test mode and automatic refunds.
- **Members.** Everyone who books, signs up, subscribes or sends a form, in one list. Visitors can sign in with an emailed link, no passwords, to see their bookings and sign-ups.
- **Error emails as a nightly summary,** with one email right away only when many errors happen at once.
- A cleaner administrative site that reads properly on phones, and many fixes.

The full list is in the [Release Notes: 4.9](https://galaxieblog.org/release-notes-49).

## What's new in 4.8 (Bella's Pawtrait Edition)

- **Page Collections and a curated home page.** Group pages into collections, show them as card grids, and choose what the home page shows (featured pages, collections, recent blog posts) with *Configure Homepage*. Related pages are shown under each page of a collection.
- **A configurable top menu.** *Configure Menu* sets your own menu links (for example to your other sites), the name of the collections menu, and the combined menu that phones show. Collections can be shown in the menu.
- **Hero images, gradients and animations.** Posts and collections can have a cover image, a generated gradient, or an animated (Vanta) background, with overlay text.
- **Uploads with Uppy**, including galleries and carousels; large images are resized when they are uploaded, and WebP copies and social media sharing images are created.
- **An Atom feed** (`/atom.cfm`) next to RSS, **scheduled releases**, canonical tags, and accessibility improvements.
- **A neutral default footer.** Your own footer lives in *Themes, Composite Footer*.
- **A safer installer.** It checks the datasource, will not install into a database that already holds a blog, inserts its starter data only once, and removes the password from `galaxie.ini.cfm` when it is done.
- Many fixes for Lucee and for MySQL/MariaDB.

Updating an existing blog? See [UPGRADING.md](UPGRADING.md).

## Acknowledgements

This blog would not have been possible without Raymond Camden. Raymond developed BlogCfc, on which this platform was originally based. Raymond is a ColdFusion enthusiast who has authored thousands of ColdFusion-related posts on the Internet. Like every senior ColdFusion web developer, I have found his posts invaluable and have based many of my own ColdFusion libraries on his approach.

## Authors

- [@gregoryalexander](https://github.com/GregoryAlexander77)

Gregory Alexander
