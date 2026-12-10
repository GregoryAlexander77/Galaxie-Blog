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
| `comment.added` | `commentId`, `postId`, `approved` |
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

## Pictures, scripts and styles

Put them in `assets/`. That folder is the only part of a plugin the web can read: Galaxie answers "not found" to any
`.cfm` or `.cfc` in `plugins/`, so a page or a remote function you leave there can't be called from outside.

## Not yet

Adding blocks to the page builder, and parts to themes (the page head, after a post), come in a later version.
