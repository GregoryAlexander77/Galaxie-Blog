<cfsetting enablecfoutputonly="true" showdebugoutput="false">
<cfprocessingdirective pageencoding="utf-8">
<!---
	The public API's docs (2026-11-23). Built from PublicApi.cfc getRoutes(), the same list the API answers from, so what this page
	says can't drift from what the API does. Ships with every blog; the address is shown in the Integrations window.
--->
<cfscript>
	docsApi = application.blog.publicApi;
	docsBase = docsApi.getBaseUrl();
	docsPathForm = docsApi.pathInfoWorks();
	docsPostsUrl = docsApi.routeUrl("/posts");
	docsChangesUrl = docsApi.routeUrl("/changes");
	docsJoin = docsPathForm ? "?" : "&";
	docsBlogName = application.BlogDbObj.getBlogTitle();
	cfcontent(reset="true", type="text/html; charset=utf-8");
</cfscript>
<cfoutput><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>API - #encodeForHtml(docsBlogName)#</title>
<style>
	:root { --text: ##1f2328; --muted: ##59636e; --line: ##d8dee4; --code: ##f3f5f7; --accent: ##0b5cad; --bg: ##ffffff; }
	@media (prefers-color-scheme: dark) { :root { --text: ##e6edf3; --muted: ##9198a1; --line: ##30363d; --code: ##161b22; --accent: ##4493f8; --bg: ##0d1117; } }
	body { margin: 0; background: var(--bg); color: var(--text); font: 16px/1.6 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }
	main { max-width: 860px; margin: 0 auto; padding: 32px 16px 64px; }
	h1 { font-size: 1.9em; margin: 0 0 4px; }
	h2 { font-size: 1.3em; margin: 40px 0 8px; padding-bottom: 6px; border-bottom: 1px solid var(--line); }
	h3 { font-size: 1.05em; margin: 28px 0 6px; }
	p, li { color: var(--text); }
	.lead { color: var(--muted); margin-top: 0; }
	a { color: var(--accent); }
	code, pre { font-family: ui-monospace, SFMono-Regular, Consolas, monospace; font-size: 0.9em; background: var(--code); border-radius: 6px; }
	code { padding: 1px 5px; }
	pre { padding: 12px 14px; overflow-x: auto; border: 1px solid var(--line); }
	pre code { padding: 0; background: none; }
	.route { border: 1px solid var(--line); border-radius: 8px; padding: 12px 16px; margin: 12px 0; }
	.route h3 { margin: 0 0 4px; font-family: ui-monospace, SFMono-Regular, Consolas, monospace; font-size: 1em; overflow-wrap: anywhere; }
	.route p { margin: 4px 0; }
	.badge { display: inline-block; font: 600 12px/1.8 system-ui, sans-serif; padding: 0 8px; border-radius: 10px; border: 1px solid var(--line); color: var(--muted); margin-left: 6px; vertical-align: 2px; }
	table { border-collapse: collapse; width: 100%; margin: 6px 0; }
	td { border-top: 1px solid var(--line); padding: 6px 8px 6px 0; vertical-align: top; }
	td:first-child { white-space: nowrap; width: 1%; }
</style>
</head>
<body>
<main>
	<h1>API</h1>
	<p class="lead">Read the posts, pages, categories and tags of #encodeForHtml(docsBlogName)# as JSON, from another site or an app. Version 1.</p>

	<h2>The address</h2>
	<p>The API answers at this address:</p>
	<pre><code>#encodeForHtml(docsBase)#</code></pre>
	<cfif docsPathForm>
		<p>The route comes after it, like <code>#encodeForHtml(docsBase)#/posts</code>. (<code>?route=/posts</code> works too.)</p>
	<cfelse>
		<p>The route goes in <code>route</code>, like <code>#encodeForHtml(docsPostsUrl)#</code>. Other options follow with <code>&amp;</code>.</p>
	</cfif>
	<p>For example, the newest five posts:</p>
	<pre><code>curl "#encodeForHtml(docsPostsUrl & docsJoin & "perPage=5")#"</code></pre>

	<h2>Tokens</h2>
	<p>Released posts and pages, categories, tags and search are readable by anyone, like the blog's RSS feed. Comments and changes need a token. The blog's owner makes tokens in the admin site (Integrations), chooses what each one may read, and can revoke one at any time. A token is shown only once, when it's made.</p>
	<p>Send the token in the <code>Authorization</code> header, never in the address:</p>
	<pre><code>curl -H "Authorization: Bearer glx_..." "#encodeForHtml(docsChangesUrl & docsJoin & "since=2026-11-20")#"</code></pre>
	<p>A blog in intranet mode needs a token for everything.</p>

	<h2>Changing pictures</h2>
	<p>A token with the <code>media:write</code> part can add pictures to the library and change or delete them. Such a token works as a user of the blog that the owner chooses, and can do only what that user may do. A picture that is used somewhere (a post, a theme, a gallery) can't be deleted: the answer lists where it's used.</p>
	<pre><code>curl -H "Authorization: Bearer glx_..." -F "file=@photo.jpg" -F "alt=A red bicycle" "#encodeForHtml(docsApi.routeUrl("/media"))#"</code></pre>
	<p>Changes are counted on their own: 60 a minute and 300 a day for each token, and at most 50 pictures a day.</p>

	<h2>Writing drafts</h2>
	<p>A token with the <code>drafts:write</code> part can start drafts and change them, for the authors the owner chose for it (or only its own user). A draft always carries a real author's byline. Drafts are never released and nobody is emailed: the blog's owner reads them and releases them in the admin site. A released post, or one set to be released at a time, can't be changed through the API. The HTML is cleaned: scripts, styles, forms and other active parts are taken out, and iframes may only show YouTube and Vimeo. Each change is kept as a revision of the post.</p>
	<pre><code>curl -H "Authorization: Bearer glx_..." -H "Content-Type: application/json" -d "{""title"": ""My trip"", ""description"": ""Three days on the coast."", ""html"": ""&lt;p&gt;Day one...&lt;/p&gt;"", ""categories"": [""travel""]}" "#encodeForHtml(docsApi.routeUrl("/drafts"))#"</code></pre>
	<p>Every change made with a token, and every refused one, is kept in a log the owner sees. The owner can also turn off all changes made with tokens at once; the answer is then 503 <code>writes_off</code>, and reading goes on.</p>

	<h2>Answers</h2>
	<p>Lists come with paging. Ask for the next page while <code>hasMore</code> is true:</p>
	<pre><code>{ "data": [ ... ], "paging": { "page": 1, "perPage": 10, "hasMore": true } }</code></pre>
	<p>One item:</p>
	<pre><code>{ "data": { ... } }</code></pre>
	<p>A problem comes with its HTTP status and a short code you can test for:</p>
	<pre><code>{ "error": { "code": "not_found", "message": "There's no such post." } }</code></pre>
	<table>
		<tr><td><code>400</code> bad_request</td><td>An option is missing or not right.</td></tr>
		<tr><td><code>401</code> token_required, bad_token</td><td>This route needs a token, or the token isn't valid or was revoked.</td></tr>
		<tr><td><code>403</code> not_allowed</td><td>The token may not read or change this part, or its user may not do this. <code>no_user</code>: the token works as nobody, so it can't change anything.</td></tr>
		<tr><td><code>404</code> not_found</td><td>No such route, post, page, category, tag or picture.</td></tr>
		<tr><td><code>409</code> in_use</td><td>The picture is used, so it wasn't deleted. <code>uses</code> says where.</td></tr>
		<tr><td><code>409</code> title_used, live, scheduled</td><td>Another post has this title; or the post is released, or set to be released at a time, so it isn't changed.</td></tr>
		<tr><td><code>403</code> author_not_allowed</td><td>The token may not write for that author. <code>400</code> author_required: send <code>authorId</code>, the token writes for more than one.</td></tr>
		<tr><td><code>400</code> unknown_term</td><td>A category or tag that doesn't exist.</td></tr>
		<tr><td><code>503</code> writes_off</td><td>The owner has turned off changes made with tokens for now.</td></tr>
		<tr><td><code>429</code> too_many_requests</td><td>Over the limit: wait the seconds in the <code>Retry-After</code> header.</td></tr>
	</table>
	<p>Dates are ISO 8601 in UTC, like <code>2026-11-23T17:59:52Z</code>. Field names never change within version 1: new fields may be added, nothing is removed or renamed.</p>
	<p>Members-only posts are listed, but their HTML is the teaser and a link, the same as in the feed. Their comments aren't given.</p>

	<h2>Limits</h2>
	<p>60 requests a minute from one address without a token, 600 a minute for each token. Each answer says how many are left in <code>X-RateLimit-Remaining</code>.</p>
	<p>Pages on other web sites can call the API from the browser only with a token whose list of web sites has that site (CORS). Nothing is open to other sites by default.</p>

	<h2>Routes</h2>
	<cfloop array="#docsApi.getRoutes()#" index="docsRoute">
		<div class="route">
			<h3>#encodeForHtml(docsRoute.method ?: "GET")# #encodeForHtml(docsRoute.path)#<cfif len(docsRoute.scope)><span class="badge">token: #encodeForHtml(docsRoute.scope)#</span></cfif></h3>
			<p>#encodeForHtml(docsRoute.about)#</p>
			<cfif arrayLen(docsRoute.options)>
				<table>
					<cfloop array="#docsRoute.options#" index="docsOption">
						<tr><td><code>#encodeForHtml(docsOption.name)#</code></td><td>#encodeForHtml(docsOption.about)#</td></tr>
					</cfloop>
				</table>
			</cfif>
		</div>
	</cfloop>

	<h3>A post in a list</h3>
	<pre><code>{
  "id": 12,
  "alias": "my-first-post",
  "title": "My first post",
  "description": "What it's about, in a sentence.",
  "url": "https://example.com/blog/index.cfm/2026/11/23/my-first-post",
  "isPage": false,
  "published": "2026-11-23T17:59:52Z",
  "author": { "name": "Jane Smith" },
  "categories": [ { "id": 3, "name": "News", "alias": "news" } ],
  "tags": [ { "id": 8, "name": "Docker", "alias": "docker" } ],
  "membersOnly": false,
  "image": "https://example.com/blog/images/cover.webp",
  "commentsAllowed": true
}</code></pre>
	<p>One post or page also has <code>"html"</code>: its text, with addresses made whole so it works on another site.</p>

	<h2>Webhooks</h2>
	<p>To be told when something happens instead of asking, the blog's owner can add a webhook in Integrations. The blog then sends a JSON POST to that address for each event it picked, signed with the webhook's secret:</p>
	<pre><code>X-Galaxie-Event: post.published
X-Galaxie-Delivery: (the event's id, the same on every try)
X-Galaxie-Timestamp: (seconds since 1970, UTC)
X-Galaxie-Signature: sha256=(HMAC-SHA256 of "timestamp.body" with the secret, lower-case hex)</code></pre>
	<p>Check the signature before trusting the message, and turn away old timestamps. An answer other than 2xx is tried again after 1, 5, 30 and 120 minutes.</p>
</main>
</body>
</html>
</cfoutput>
