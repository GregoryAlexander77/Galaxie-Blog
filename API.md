# The Galaxie Blog API

Draft, 2026-12-09, for the next major version (after-5.25). The blog's own page at `/api/v1/docs.cfm` stays the reference for the routes: it is built from the code, so it never goes out of date. This page explains how to use them.

Galaxie Blog has a small web API. Anyone can read what is already public. With a token, a program can also read comments, the change log and backups, manage the picture library, and write drafts. **Nothing made through the API goes live on its own.** A draft waits for you to release it from the admin site.

## The address

Every route starts with your blog's address and `/api/v1`, for example:

```
https://www.example.com/api/v1/posts
```

Answers are JSON. A list looks like `{ "data": [ ... ], "paging": { "page": 1, "perPage": 10, "hasMore": true } }`, and one item looks like `{ "data": { ... } }`. Dates are ISO 8601 in UTC, for example `2026-11-23T17:59:52Z`.

## Tokens

You make tokens in the admin site, under **Integrations**, in the **API tokens** section. Each token has:

- **A name**, so you know later what uses it ("Claude", "Zapier", "My backup script").
- **Parts**: what the token may do. Tick only what the program needs.
- **Works as**: the user the token acts for. Any token that may change something has to have one, and it can only do what that user may do in the admin site.
- **Writes for**: the authors whose byline a draft may get. This appears when you tick *drafts:write*. If you tick nobody, drafts are written for the user the token works as.
- **Allowed sites** (optional): the web sites whose pages may call the API with this token from a browser.
- **Stops working**: in 30, 90 or 365 days, or never. A new token that may change things gets 90 days unless you choose otherwise; one that only reads gets no end date. After the date every request answers `401 token_expired`, and you can give the token a new date in Integrations.

The token is shown once, when you make it. It starts with `glx_`. Send it in the `Authorization` header, and never in the address:

```
curl -H "Authorization: Bearer glx_..." "https://www.example.com/api/v1/changes?since=2026-11-20"
```

| Part | What it allows |
|---|---|
| (none) | Released posts, pages, categories, tags and search. No token is needed for these. |
| `comments` | The approved comments of a post. |
| `changes` | The change log: what was published, changed, unpublished or deleted since a time. |
| `visitors` | The visitor log, read-only: `GET /visitors` (newest first; filters `since`, `until`, `bot`, `post`, `visitor` and `country`). Each view's time, page, referrer, browser, whether it was a bot, and the IP address with its last part hidden (203.0.113.x). While the Visitor locations plugin is on, each view also has `location`: `{ code, name }` of the country, and the answer has `meta.attribution`, the credit DB-IP asks for. |
| `visitors:ip` | With `visitors`: whole IP addresses, the `ip` filter, and the region, city and (when the owner saves them) coordinates in `location`. |
| `errors` | The error log, read-only: `GET /errors` (newest first; filters `since`, `until`, `type`, `q`, `resolved` and `limit`) and `GET /errors/{id}` (one error with its stack trace). Secrets are taken out (see [Reading the error log](#reading-the-error-log)). Never a visitor's address or browser. |
| `sites` | How the site is doing, for watching several sites from one place: `GET /status` gives the build, the Galaxie and database versions, the server software (Lucee or Adobe ColdFusion), the number of errors in the last 24 hours and the newest one (secrets taken out), the last time the blog could not start (its time and error number), and memory: the server's Java heap in use and its maximum, and an estimate of what this site added when it started. Nothing about posts, people or visitors. `GET /keys` says which of the optional keys (maps, social media, sign-in and others) are set, missing or failing, with the last four characters of a secret one, never the key; `?test=1` tests them first, at most once every 5 minutes. |
| `keys:write` | Replacing one of those keys: `POST /keys/{key}` with `newKey`. For another blog's Sites window. Refused unless `acceptKeyChanges=yes` is under `[sites]` in this blog's `config/galaxie.ini.cfm` and the token works as an Administrator. A key that has a test is tried first, and the old one stays if it fails. The key is never logged or sent back. |
| `stats` | Traffic, read-only: `GET /stats` (the most read posts and pages over the last 1 to 365 days) and `GET /stats/{id}` (one post's reads, day by day). Reads by people, not bots, and totals only: nothing about who read them. |
| `backup` | A full backup package (a zip). The `galaxie backup` command of CommandBox uses it. |
| `media` | Reading the picture library. |
| `media:write` | Adding pictures, changing their alt text, caption or file name, and deleting pictures that aren't used. |
| `drafts` | Reading posts and pages that aren't released yet. |
| `drafts:write` | Starting drafts and changing drafts. |

## Reading the error log

A token with only the *errors* part can read the error log and nothing else. It changes nothing, so it needs no *Works as* user and gets no end date unless you give it one. That makes it the token to give an assistant that helps you fix errors.

```
curl -H "Authorization: Bearer glx_..." "https://www.example.com/api/v1/errors?since=2026-12-10T00:00:00Z&limit=50"
curl -H "Authorization: Bearer glx_..." "https://www.example.com/api/v1/errors/1234"
```

- **Newest first.** `limit=N` gives the newest N errors (1 to 200). `since` and `until` take an ISO 8601 time or a date. `type`, `q` and `resolved=false` narrow it further, and `page` goes further back.
- **A list leaves out the stack trace.** Ask for one error (`/errors/{id}`) to get its detail, event and stack trace.
- **Secrets are taken out.** Before an error is sent, the message, detail, page address, event, stack trace and notes have these replaced by `[redacted]`:
  - the blog's own saved secrets wherever they appear: the database and mail passwords, the encryption phrase, map, Disqus and Stripe keys, and webhook, sign-in and plugin secrets;
  - the value after any name like password, pwd, secret, token, api key, signature, authorization, session id, CFID, CFTOKEN, csrf or cookie, in addresses, forms, JSON and SQL;
  - Authorization and Cookie headers, `user:password@` in addresses, and the shapes of known keys and tokens (`glx_`, Stripe, GitHub, AWS, Google, Facebook, JSON web tokens, long random strings).
  It errs on taking out too much. `q` only finds words that are still there after this, so it can't be used to guess a secret.
- **Reading isn't logged as a change.** The token's *last used* time shows in Integrations.

## Changing pictures

Send a picture as the form field `file` (multipart/form-data), or send the address of a picture on another site as `url`. Pictures can be jpg, png, gif or webp, up to 10 MB. A picture gets the same copies as an upload in the admin site, WebP included.

```
curl -H "Authorization: Bearer glx_..." -F "file=@photo.jpg" -F "alt=A red bicycle" "https://www.example.com/api/v1/media"
```

- **Renaming**: `PATCH /media/{id}` with `name` renames the file. Every saved address of the picture (in posts, themes and scenes) changes with it.
- **Deleting**: a picture that is still used isn't deleted. The answer is `409 in_use`, with the places it is used.
- **Addresses from other sites**: local and private addresses (localhost, 10.x, 192.168.x and so on) are refused.

## Writing drafts

A token with *drafts:write* can start a post or page and change it until you release it.

```
curl -H "Authorization: Bearer glx_..." -H "Content-Type: application/json" \
  -d '{"title": "My trip", "description": "Three days on the coast.", "html": "<p>Day one...</p><more/><p>Day two...</p>", "categories": ["travel"]}' \
  "https://www.example.com/api/v1/drafts"
```

- **Starting a draft**: `POST /drafts` needs a `title` and a `description`. `html`, `type` (post or page), `authorId`, `categories` and `tags` are optional. Categories and tags are given by id or alias, as a JSON array or a comma list, and they must exist already. The answer is `201` with the draft.
- **Changing a draft**: `PATCH /drafts/{id}` changes only what you send. Categories and tags you send are added to the ones the draft already has. Every change is kept as a revision, so you can see it and undo it in the editor.
- **What is never done**:
  - A draft is never released.
  - Nobody is emailed.
  - A post that is already live, or one set to be released at a time, can't be changed (`409`).
- **The HTML is cleaned**:
  - Scripts, styles, forms and event attributes (`onclick` and the like) are removed.
  - `javascript:` and `data:` addresses are removed. Pictures sent as `data:image` are kept.
  - Iframes are kept only from YouTube and Vimeo, over https.
  - `<more/>` marks where the teaser ends.
- **Pictures from the library**:
  - `coverMediaId` puts a library picture at the top of the post and on its cards (`0` takes it off). It takes the place of any other hero, as in the editor.
  - `<media id="12"/>` in the HTML puts picture 12 there. The blog writes its address, size and alt text, and its caption when it has one.
  - A picture that isn't in the library is refused with `400 unknown_media`. GET /media lists them, and `POST /media` adds one.
- **The byline** comes from the request's `authorId`, which must be one of the token's *Writes for* authors. If the token has only one author, that author is used. With no authors ticked, the byline is the user the token works as. When the byline is someone other than the person who made the token, that author gets an email about it (at most one a day for one draft).

## Organizing

Four token parts let a program tidy how the blog is organized: *categories:write*, *tags:write*, *collections:write* and *order:write*. These changes happen at once. Each one is in the log with what it replaced, and the log has an **Undo** button for it.

| Route | What it does | Token part |
|---|---|---|
| `POST /categories`, `POST /tags` | Creates one: `name` (plain text, up to 50 characters), `description` | *categories:write*, *tags:write* |
| `PATCH /categories/{id}`, `PATCH /tags/{id}` | Renames one or changes its description. The address stays the same | *categories:write*, *tags:write* |
| `PUT /posts/{id}/terms` | Sets a post's `categories` and `tags` (ids or aliases). Each list sent replaces the one it has | *categories:write* (and *tags:write* for tags) |
| `GET /collections`, `GET /collections/{id}` | The page collections and their pages, in order | none |
| `POST /collections` | Creates a collection: `title`, `description`. It isn't in the menu | *collections:write* |
| `PATCH /collections/{id}` | Renames it or changes its description. The address stays the same | *collections:write* |
| `POST /collections/{id}/pages` | Adds `pages` (page ids) at the end | *collections:write* |
| `DELETE /collections/{id}/pages` | Takes `pages` out. The pages themselves stay | *collections:write* |
| `PUT /collections/{id}/order` | Puts its `pages` in a new order | *collections:write* |
| `GET /home` | The pages on the home page and the newest posts, in order | none |
| `PUT /home/order` | Puts the newest `posts` in a new order | *order:write* |

- **Input is strict.** Names and descriptions are plain text: HTML is removed. Every id must exist. A list has at most 50 items.
- **An order is the whole list.** `PUT /collections/{id}/order` takes every page of the collection once. `PUT /home/order` takes the newest 2 to 50 posts, as `GET /home` lists them. A list with something missing or added is refused (`409 wrong_list`), so nothing drops out by accident.
- **The home page order** swaps the posts' sort dates among themselves, as **Sort Date** does in the editor. The date shown on a post never changes.
- **A shown collection keeps two pages.** Taking out a page that would leave it with fewer gives `409 too_few_pages`, because that would delete it. Ask to delete it instead.
- **These wait for your approval** (see below): deleting or merging categories and tags, deleting a collection, showing or hiding a collection in the top menu, and putting a page on the home page.
- **Undo** puts back what the change replaced. If something changed it again since, that later change is replaced too. A new category or tag that is on posts by then isn't deleted.

## Asking for approval

Some changes never happen on a token's say alone. A program asks for them with `POST /requests`, and a person says yes or no. The request waits on the admin home page under **Waiting for you**, and an email goes out too. Nothing changes until someone approves it.

```
curl -H "Authorization: Bearer glx_..." -H "Content-Type: application/json" \
  -d '{"action": "publish", "id": 42, "note": "Ready when you are."}' \
  "https://www.example.com/api/v1/requests"
```

The answer is `202` with the request, and its `status` is `waiting`. Ask `GET /requests/{id}` later to see the answer, or listen for the `approval.decided` webhook. `GET /requests` lists the token's requests, newest first. `DELETE /requests/{id}` withdraws one that still waits. Asking for the same thing again while it waits gives back the request already there.

| Action | What it does | Send too | Token part |
|---|---|---|---|
| `publish` | Publishes a draft now | | *publish:request* |
| `schedule` | Publishes a draft at a time | `at`, an ISO time in the future | *publish:request* |
| `unpublish` | Takes a live post down (it becomes a draft) | | *publish:request* |
| `alias` | Changes a post's address | `alias` | *publish:request* |
| `delete` | Deletes a post. It can be brought back for 30 days | | *delete:request* |
| `deleteCategory`, `deleteTag` | Deletes a category or tag | | *categories:write*, *tags:write* |
| `mergeCategories`, `mergeTags` | Moves every post to another one, then deletes this one | `into`, the other's id | *categories:write*, *tags:write* |
| `deleteCollection` | Deletes a page collection | | *collections:write* |
| `collectionMenu` | Shows or hides a collection in the menu | `show`, true or false | *collections:write* |
| `pinPost` | Pins a post to the front page, or unpins it | `pin`, true or false | *order:write* |

`id` is the post, category, tag or collection. `note` (optional, plain text) is shown to the person who decides.

- **Who decides.** A publish or schedule of a post under another author's name waits for that author's own yes, if they may publish. Everything else can be approved by anyone who may make that change in the admin site. Approving does the change as the person who approved it.
- **Trusted tokens.** In **Integrations** you can mark a token *trusted to publish*. Then a publish or schedule of your own posts is done at once: the answer is `200` with `status` `done`. It only covers your own posts, never someone else's, and never taking down, re-addressing or deleting. The switch **Trusted tokens may publish** turns this off for every token at once.
- **Limits.** A token may have 50 requests waiting. A request nobody answers in 30 days is declined.
- **Answers.** `status` is one of `waiting`, `approved`, `done` (a trusted token's, done at once), `declined`, `withdrawn` or `failed` (approved, but the change couldn't be made: `result` says why).

## The log, and turning writes off

Every change made with a token is written to a log. Refused requests are logged too. Each entry has the time, the token, the route, what it changed and the result. Draft changes also record the revisions from before and after. To see it, go to **Integrations**, then **Changes made with tokens**, then **Show the log**. Entries are kept for a year.

The same section has a switch, **Tokens may change things**. Untick it and every token that changes something gets `503 writes_off` right away, while reading still works. Tick it again to turn writes back on. Nothing else needs to change.

## Answers when something is wrong

Problems answer `{ "error": { "code": "...", "message": "..." } }` with the HTTP status.

| Status | Code | Why |
|---|---|---|
| 400 | `bad_request` | A required value is missing or wrong. The message says which. |
| 400 | `author_required` | The token writes for more than one author, and no `authorId` was sent. |
| 400 | `unknown_term` | A category or tag that doesn't exist. |
| 400 | `unknown_media` | A picture that isn't in the library. |
| 400 | `dry_run_unsupported` | `?dryRun=1` on a change that can't be tried first. |
| 401 | `token_required` / `bad_token` | No token, or a token that doesn't exist or was revoked. |
| 401 | `token_expired` | The token's end date has passed. |
| 403 | `not_allowed` | The token doesn't have the part the route needs, or its user may not do this. |
| 403 | `author_not_allowed` | That author isn't one the token writes for. |
| 403 | `no_user` | The token may change things but isn't set to work as a user. |
| 404 | `not_found` | No such post, page, picture or draft. |
| 405 | `method_not_allowed` | The route doesn't take that method (GET, POST, PATCH or DELETE). |
| 409 | `title_used` | Another post already has that title. |
| 409 | `live` / `scheduled` | The post is released, or set to be released, so it can't be changed through the API. |
| 409 | `in_use` | The picture is used somewhere and wasn't deleted. |
| 413 | `too_large` | The picture is over 10 MB. |
| 415 | `not_a_picture` | The file isn't a jpg, png, gif or webp picture. |
| 429 | `too_many_requests` | Over a limit. Wait for the time in `Retry-After`. |
| 503 | `writes_off` | Changes through the API are turned off in Integrations. |

## Limits

| Who | Limit |
|---|---|
| Without a token, per address | 60 requests a minute |
| With a token | 600 requests a minute |
| Changes, per token | 60 a minute and 300 a day |
| Uploads, per token | 50 a day |
| Backups, per token | 2 a minute |
| Lists | up to 50 items on a page, 10 by default |

## Webhooks

A webhook sends a POST to an address of yours when something happens on the blog. You add webhooks in **Integrations**, where you can also send a test, see the last deliveries and make a new secret.

The events:

| Event | When |
|---|---|
| `post.published` | A post or page went live |
| `post.updated` | A post or page was saved |
| `post.unpublished` | A post or page stopped being live |
| `post.created` | A new post or page was started |
| `post.deleted` | A post or page was deleted |
| `comment.added` | A comment was posted |
| `comment.approved` | A comment was approved |
| `post.followed` | Someone follows the comments on a post |
| `post.emailed` | A post was emailed to the subscribers |
| `subscriber.added` | Someone subscribed |
| `access.requested` | A member asked to read a members-only post |
| `form.submitted` | A form was sent |
| `booking.made` | A booking was made |
| `rsvp.made` | Someone signed up for an event |
| `order.paid` | An order was paid |
| `approval.requested` | A program asked for a change that waits for approval |
| `approval.decided` | A waiting change was approved or declined |
| `error.summary` | Errors happened (at most once every 5 minutes) |

The body:

```
{ "id": "(the event's id)", "event": "post.published", "occurred": "2026-11-22T21:15:00Z",
  "blog": { "name": "...", "url": "..." }, "data": { "postId": 12, "isPage": false },
  "actor": { "kind": "token", "tokenId": 3, "token": "Claude", "userId": 1, "via": "mcp" } }
```

`actor` says who made the change: `token` (with an API token, through the API or the MCP endpoint), `user` (someone in the admin site, with their `userId`) or `system` (a scheduled release, a visitor, the blog itself).

The headers:

```
X-Galaxie-Event: post.published
X-Galaxie-Delivery: (the event's id, the same on every try)
X-Galaxie-Timestamp: (seconds since 1970, UTC)
X-Galaxie-Signature: sha256=(HMAC-SHA256 of "timestamp.body" with the secret, lower-case hex)
```

To check a delivery:

1. Work out the HMAC-SHA256 of the timestamp, a dot and the raw body, using your secret.
2. Compare it with the signature.
3. Refuse it if the timestamp is more than five minutes old.

Answer with any 2xx status. A delivery that fails is tried again after 1, 5, 30 and 120 minutes. The delivery id stays the same, so you can ignore one you've already seen.

## Connecting Claude and other assistants (MCP)

The blog has an MCP endpoint, so Claude and other assistants that speak the Model Context Protocol can use it directly:

```
https://www.example.com/api/mcp/
```

Add it as a custom connector (remote MCP server) and give it a token: `Authorization: Bearer glx_...`. Make the token in **Integrations** with the parts you want the assistant to have, and the user it works as. Every tool is one of the routes above, so the token's parts, the switches, the limits and the log all apply the same way. A tool the token has no part for answers with an error the assistant can read.

- **Tools:** reading posts, pages, categories, tags, collections, the home page, pictures, drafts and recent changes; adding a picture from an address and changing its text; starting and changing drafts; the organizing routes; asking for approval, and reading or withdrawing those requests.
- **Left out on purpose:** comments (the easiest way to slip instructions to an assistant), the backup, and deleting pictures.
- **Protocol:** Streamable HTTP with JSON answers, no sessions. Versions 2026-07-28 (with `server/discover`) and 2025-11-25, 2025-06-18 and 2025-03-26 (with `initialize`). Requests from another web site's pages (an `Origin` that isn't the blog's) are refused.

## Trying a change first

Add `?dryRun=1` to a change to check it without making it. Every check runs (the token, its parts, its user, the values sent), and the answer is `200` with `{ "data": { "dryRun": true, "wouldDo": "..." } }`, or the same error the change would get. Nothing is saved, nobody is emailed, and the attempt isn't logged or counted against the limits. A draft's dry run also answers with the HTML as it would be saved.

These can be tried first: starting and changing drafts, the organizing routes, and `POST /requests`. The route list (`GET /api/v1/`) marks them with `"dryRun": true`. Pictures can't (`400 dry_run_unsupported`). Through MCP, these tools take `dryRun: true`.

## Plugins

A plugin that is turned on can add its own routes under `/api/v1/plugins/{plugin}/...`. The plugin says what they answer and whether they need a token.
