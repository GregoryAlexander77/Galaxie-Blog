# Galaxie Blog plugins

A plugin adds something to Galaxie Blog without changing Galaxie's own files, so it keeps working when the blog is updated.
It can act when something happens on the blog, keep its own settings, have a settings page in the admin site, and answer in
the blog's API.

Plugins are off until someone turns them on in the admin site (Plugins). Only the blog's owner can do that, and the
roles given the Manage plugins capability in Roles (5.3).

The longer guide, with examples, is [Writing a Plugin](https://galaxieblog.org/writing-a-plugin) on galaxieblog.org.

**A plugin runs with all of the blog's rights.** CFML has no way to fence one folder off from the rest, so a plugin can read
and change anything the blog can. Only install plugins you trust.

## The smallest plugin

Make a folder in `plugins/` (letters, digits, dashes and underscores; it starts with a letter). Put two files in it.

`plugins/hello/plugin.json`:

```json
{
	"name": "hello",
	"title": "Hello",
	"version": "1.0",
	"author": "Your name",
	"description": "What it does, in a sentence or two.",
	"homepage": "https://example.com",
	"requires": "5.07"
}
```

The Plugins window lists each plugin on one line and shows the rest in its Details window. These keys are optional and
fill that window in; a plugin.json without them still works, and the list then shows the description's first sentence:

```json
	"summary": "One line for the list.",
	"does": ["What it does, one short line each."],
	"doesNot": ["What it doesn't do, so the owner knows what to expect."],
	"sends": ["What it sends to other sites, and to which ones. Say \"Nothing\" if it sends nothing."]
```

Each list keeps its first 12 lines, of up to 300 characters each.

`plugins/hello/Plugin.cfc`:

```cfml
component {
	function onLoad(plugin) {
		plugin.listen("post.published", "onPublished");
	}
	function onPublished(event) {
		// event.name is "post.published", event.data.postId the post, event.occurred the time (UTC).
	}
}
```

Then open Plugins in the admin site and turn it on. `plugins/example/` is a complete plugin to copy, and
`plugins/autopost/` (Auto-post to social media) is a real one: it listens to `post.published`, keeps tokens with `setSecret`,
calls other services in the background, and tells the administrators when something fails.

With CommandBox, `galaxie plugin create <name>` copies the example plugin under a new name, and `galaxie plugin install`
puts a plugin from a zip into this folder (see [COMMANDBOX.md](../COMMANDBOX.md)).

## What Galaxie calls

All are optional.

| Function | When |
|---|---|
| `onEnable(plugin)` | Once, when someone turns the plugin on. Set things up here. If it throws, the plugin stays off and the message is shown. |
| `onLoad(plugin)` | Each time the blog starts with the plugin on, and after any plugin is turned on or off. Start listening here. If it throws, the plugin is turned off and the administrators get a notice. |
| `onDisable(plugin)` | Once, when someone turns it off. Its settings are kept. |
| `api(call)` | A request to `/api/v1/index.cfm/plugins/<name>/...` (see below). |
| `adminAction(action, data, plugin)` | What its settings page sends (see below). |
| `onRequest(req)` | A request to one of the addresses in its `routes` (see Addresses of its own, 5.3). |
| `headTags(page, plugin)` | Tags for the `<head>` of each blog page (see Tags in the page head, 5.3). |
| `onSignInReturn(answer, plugin)` | A service sent the owner back after the plugin's own Connect button (see `plugin.expectSignIn`, 5.3). `answer` is `{ code, error, errorDescription, data }`; return `{ success, message, network, account }`. |

## The `plugin` object

Every function above gets a `PluginContext` for this plugin only (`models/services/PluginContext.cfc`):

| | |
|---|---|
| `plugin.getName()` | The folder name. |
| `plugin.listen(eventName, functionName)` | Calls your function with the event each time it happens. `"*"` gets every event. |
| `plugin.getSetting(name, default)` | One of your settings. |
| `plugin.setSetting(name, value)` | Saves one, up to 4,000 characters. Keep a list or a struct as JSON. |
| `plugin.log(text)` | A line in the `galaxiePlugins` log, with your plugin's name. |
| `plugin.getBlog()` | `{ name, url, version }` |
| `plugin.getAssetUrl(fileName)` | The web address of a file in your `assets/` folder. |
| `plugin.getSecret(name)` / `plugin.setSecret(name, value)` | A setting kept encrypted with the blog's own key, for passwords and access tokens. Never write one into a page. |
| `plugin.getPost(postId)` | A live post or page as the API gives it (`id`, `title`, `description`, `url`, `image`, `isPage`, `membersOnly`, `categories`, `tags`...), or `{}` when it isn't public. |
| `plugin.getRecentPosts(count)` | The newest live posts, the same way, at most 50. |
| `plugin.notify(title, message)` | A blue notice to the administrators who may manage plugins, also kept in the Notification Log. |
| `plugin.getPost(postId, true)` | The same, with `html`: the post's whole HTML as the blog shows it (5.3). |
| `plugin.getProfile()` | `{ name, description, url, owner, ownerUserName, version }`, for a profile of the blog on another site (5.3). |
| `plugin.routeUrl(path)` | The full web address of one of your routes, eg. `routeUrl("/myplugin/feed")` (5.3). |
| `plugin.every(minutes, functionName)` | Calls your function about every so many minutes, with `{ plugin }` (see Timers, 5.3). |
| `plugin.signInReturnUrl()` | `admin/oauthReturn.cfm`: the one address to register with a service for an OAuth Connect button (5.3). |
| `plugin.expectSignIn(data)` | Starts an OAuth sign-in: a random state to send to the service, kept in the person's session for 30 minutes with `data`. When the service sends them back to `signInReturnUrl()`, Galaxie checks the state and that they may manage plugins, then calls your `onSignInReturn` (5.3). |
| `plugin.http({ url, method, headers, body, timeout, maxBytes })` | Calls another site. Returns `{ status, headers, body, error }`; addresses on the blog's own private network are refused (5.3). |
| `plugin.saveRecord(kind, key, body, options)` and the other record functions | Your own rows in the blog's database (see Records, 5.3). |
| `plugin.addComment({ postId, parentCommentId, name, website, text, sourceKey, approved })` | Adds a comment from somewhere else. It waits for approval unless `approved` is true. Returns the comment's id (5.3). |
| `plugin.getComment(id)`, `plugin.changeComment(id, text, backToModeration)`, `plugin.removeComment(id)` | One comment as `{ id, postId, parentCommentId, text, html, name, website, approved, removed, byAdmin, date }`; change its text, or remove it (5.3). |
| `plugin.getCategories()` | The blog's categories, by name: `[{ id, name }]` (5.3). |
| `plugin.getTags()` | The blog's tags, by name: `[{ id, name }]` (5.3). |

Keep to these. Galaxie's own components (`application.blog...`) can change between versions; this object won't.

## Events

Each listener gets one struct: `{ name, data, occurred, actor }`. `actor` says who made the change: `{ kind: "token", tokenId, token, userId, via }` for an API token (via is `api` or `mcp`), `{ kind: "user", userId }` for someone in the admin site, or `{ kind: "system" }`. The data holds ids and a few plain values. A listener that throws is
written to the `galaxieHooks` log and skipped; it never stops the save that caused the event.

| Event | Data |
|---|---|
| `post.created` | `postId` |
| `post.published` | `postId`, `isPage` |
| `post.updated` | `postId`, `isPage`, `live` |
| `post.unpublished` | `postId`, `isPage` |
| `post.deleted` | `postId` |
| `comment.added` | `commentId`, `postId`, `approved`, `repliedTo` (the comment it answers, or 0; replies are kept one level deep, so this can differ from the comment's parent) |
| `comment.approved` | `commentId`, `postId` |
| `post.followed`, `subscriber.added`, `post.emailed`, `access.requested`, `form.submitted`, `booking.made`, `rsvp.made`, `order.paid` | The admin notification's fields, and its `title` and `message` |
| `error.summary` | At most once every 5 minutes: `count`, `kinds`, `latest`, `title`, `message` |

The webhooks in Integrations get the same events.

## A settings page

Put `admin.cfm` in your folder. The Plugins window shows a Settings button for it, and it opens in a window of its own. The
page finds `plugin` (your PluginContext) and `csrfToken`. To save, post to `api/Plugins.cfc?method=pluginAction` with
`csrfToken`, `name` (your folder name), `action` and `data` (JSON). Galaxie calls your `adminAction(action, data, plugin)` and
sends back the struct it returns, such as `{ "success": true, "message": "Saved." }`. `plugins/example/admin.cfm` does this.

Only someone who may turn plugins on and off can open the page or send an action.

### A card in Integrations (5.3)

A plugin that connects the blog to another service can show its settings in Integrations instead, with the others. Add
`integration` to plugin.json and put the card in `settings.cfm`:

```json
	"integration": { "title": "Fediverse", "order": 20, "offText": "What it does, shown while the plugin is off." }
```

While the plugin is on, Integrations includes `settings.cfm` (it finds `plugin` and `csrfToken`, and saves the same way as
admin.cfm). While it's off, the card shows `offText` and a button that opens Plugins. `order` places it: Post to social media
is 10, the fediverse 20, Webhooks always last. `plugins/autopost/` and `plugins/fediverse/` do this.

### A section in the post editor (5.3)

Put `postEditor.cfm` in your folder, and while the plugin is on, the post editor (Edit Post) includes it just above its Submit
button. It finds `plugin`, `csrfToken`, `smallScreen` (a phone or tablet), and `postEditorPost`:
`{ id, isPage, released, categoryIds, tagIds }` (the post always has its id, even when it's new). Write table rows with two cells,
like the editor's own: before each row, set `thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)` and use it as the
cells' class, so the colors keep alternating. A section that throws is left out and logged.

To save with the post, add a function to `window.galaxiePostEditorBeforeSave`. It gets the post id and returns a jQuery
promise; the editor waits for it (at most 10 seconds) before saving the post, so what you save is there when the post goes live.
Post to `api/Plugins.cfc?method=postEditorAction` with `csrfToken`, `name`, `action` and `data` (JSON): Galaxie calls your
`postEditorAction(action, data, plugin)`. Anyone who may edit or release posts can send it, so check what you're given.
`plugins/autopost/postEditor.cfm` (Post to social media) does this.

## Answering in the API

`/api/v1/index.cfm/plugins/<name>/<anything>` comes to your `api(call)`:

```
call.method   "GET"
call.path     "/" or whatever came after your name, eg. "/stats"
call.query    the query string, as a struct
call.token    {} without a token, or { tokenId, scopes } with a valid one
call.plugin   your PluginContext
```

Return `{ status: 200, body: { data: ... } }`. Follow the API's own shapes, so your answers look like the rest of it:
`{ "data": ... }`, or `{ "error": { "code", "message" } }` with a 4xx status. The API's request limits apply. To answer only
with a token, return 401 when `call.token` is empty.

## Addresses of its own (5.3)

A plugin can answer at addresses outside the API, for formats other sites expect at a fixed place. List them in plugin.json:

```json
	"routes": ["/.well-known/webfinger", "/myplugin/*"]
```

A route is a path that starts with `/`; one ending in `/*` takes everything under it. At most 20 a plugin. Requests come to
`route.cfm` at the blog's root, so the web server needs a rewrite rule for each route (the blog's `route.cfm?p=/path` also
works without one, for testing). Galaxie calls your `onRequest(req)`:

```
req.method      "GET", "POST"...
req.path        the route, eg. "/myplugin/feed"
req.query       the query string as a struct; req.headers (names in lower case)
req.body        the body as text (at most 256 KB); req.bodyBytes, the body as it came, to check a signature
req.target      the path and query as asked for; req.rawTarget, as the web server first saw it
req.remoteIp, req.plugin
```

Return `{ status, contentType, headers, body }`; a struct or array body is sent as JSON. `plugins/fediverse/server-rules.txt`
has the rules for IIS, Apache and nginx.

## Tags in the page head (5.3)

`headTags(page, plugin)` returns HTML for the `<head>` of every blog page, eg. a `<link rel="alternate">`. `page` is
`{ mode, postId, url }`: `mode` is `blog` on the home page and the post's mode on a post. Keep it short and fast, since it runs on
every page; an error leaves the tags out and is logged.

## Timers (5.3)

`plugin.every(minutes, "functionName")` in `onLoad` calls your function about that often. A scheduled task the blog makes
(`galaxiePlugins<blogId>`) calls `api/pluginsRun.cfm` once a minute, which runs whatever is due. A timer never runs twice at once.
When that task hasn't run for 3 minutes (a server whose scheduler is off), the next request to the blog runs the timers in the
background instead. `plugin.timersRunning()` says whether they ran in the last 3 minutes. `?reinit=1` loads the plugins again
from their files.

## Records (5.3)

A plugin that keeps more than a few settings can keep rows of its own in the blog's `PluginRecord` table, made the first time
it's used. Each record has a kind, a key (any text up to 1,000 characters), a body (a struct, kept as JSON), two short values to
search by (`ref1`, `ref2`), and an optional time it's due (`dueAt`) with a count of tries (`attempts`).

```
plugin.saveRecord("follower", actorId, { name: "..." }, { ref1: inbox, ref2: host })   adds it or replaces the one with that key
plugin.getRecord("follower", actorId)          the body, with _key, _ref1, _ref2, _dueAt, _attempts, _created and _updated; {} if none
plugin.findRecords("delivery", { ref1: "queued", dueBefore: now(), max: 50, order: "due" })   order: due, newest, oldest
plugin.countRecords(kind, filter), plugin.deleteRecord(kind, key), plugin.deleteRecords(kind, filter)
plugin.keepNewestRecords(kind, count)          deletes all but the newest
```

A filter can have `key`, `ref1`, `ref2`, `dueBefore` and `olderThanDays`. Records belong to the plugin and stay when it's
turned off.

## Large files, data and Java libraries (5.3)

For a plugin that keeps a large data file, such as a database it downloads (`plugins/geolocation`, Visitor locations, does all of
this):

```
plugin.dataFolder()        where to keep it, with a slash at the end: outside the blog's folder when the server allows it
                           (pluginDataFolder in galaxie.ini, else galaxie-data/<the blog's folder>/<plugin> beside it)
plugin.inboxFolder()       plugins/<name>/data/: Files lets whoever may manage plugins upload a data file (.mmdb,
                           .mmdb.gz) there, even with code uploads off, and the web server is told not to send what's in it
plugin.download({ url, toFile, maxBytes, timeout, progress })   streams a file to dataFolder() & toFile: https only, from the hosts listed
                           in plugin.json "downloads", 300 MB and 600 seconds at most by default. { status, bytes, file, error }
plugin.javaClass("com.example.Thing") / plugin.newJava("com.example.Thing", [args])   classes from the .jar files in lib/,
                           with a class loader of the plugin's own (no change to Application.cfc, no restart)
```

Keep data files out of git: `.gitignore` already leaves out `plugins/*/data/`, `galaxie-data/` and `*.mmdb`.

## What a plugin provides (5.3)

`"provides": ["geo"]` in plugin.json, with a `geoLookup(ip, plugin)` function that returns `{ countryCode, country, region, city,
latitude, longitude, source }` (or `{}`), makes the plugin where the blog gets visitor locations: Galaxie calls it once for each
new IP address in the visitor log, and shows the Country and City columns while it's on. `geoCredit()` returns `{ text, url }`,
the credit the data needs wherever it's shown.

## Pictures, scripts and styles

Put them in `assets/`. That folder is the only part of a plugin the web can read: Galaxie answers "not found" to any
`.cfm` or `.cfc` in `plugins/`, so a page or a remote function you leave there can't be called from outside.

## Not yet

Adding blocks to the page builder, and parts to themes (after a post), come in a later version.
