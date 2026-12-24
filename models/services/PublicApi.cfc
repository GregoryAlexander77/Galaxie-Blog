/*
	The public API, version 1 (2026-11-23, public API design step 3; docs/api-public-design-2026-11-22.md).

	Read-only JSON at <blog>/api/v1/index.cfm/<route>, eg. /api/v1/index.cfm/posts?page=2. api/v1/index.cfm hands every request
	to handle() here and writes out what it answers. The routes are listed once, in getRoutes(): the router, the "/" answer and the
	docs page (api/v1/docs.cfm) all read that list, so the docs can't drift from what the API does.

	Who may read what (owner, 2026-11-22):
	- Released posts and pages, categories, tags and search are readable without a token, like the RSS feed.
	- Comments and /changes need a token with that part checked. Tokens are made in the Integrations window (window 133); only a
	  SHA-256 hash is kept, the token is shown once. Sent as "Authorization: Bearer <token>".
	- In intranet mode (Sign-in Options) everything needs a token: the API answers no one who isn't trusted.
	- Members-only posts are listed with their teaser only, never the rest (the same as the feed); their comments aren't given.
	- The API always answers as an anonymous visitor: a signed-in admin's cookie gives nothing more.

	Limits: 60 requests a minute from one address without a token, 600 a minute per token; over that, 429 with Retry-After.
	Browsers on other web sites may call it only with a token whose "Web sites" list has that site (CORS); nothing is open by default.

	Answers never change within v1: fields may be added, never removed or renamed. Lists: { "data": [...], "paging": { "page",
	"perPage", "hasMore" } }. One item: { "data": {...} }. Problems: { "error": { "code", "message" } } with the HTTP status.
	Dates are ISO 8601 in UTC ("2026-11-23T17:59:52Z").

	/changes reads the ApiChange table, written here from the blog's events (post.published, post.updated, post.unpublished,
	post.deleted) and kept for 90 days.

	Reached as application.blog.publicApi. Keeps nothing of its own between requests (see Webhooks.cfc for why).
*/
component displayName="PublicApi" output="false" hint="The public API, v1 (2026-11-23): routes, tokens, limits and the change log. It reads; since 2026-12-09 a token that works as a user may also manage the picture library (/media). Reached as application.blog.publicApi; called by api/v1/index.cfm." {

	variables.version = "1";
	variables.anonymousPerMinute = 60;
	variables.tokenPerMinute = 600;
	variables.maxPerPage = 50;
	variables.defaultPerPage = 10;
	// The error log (2026-12-11): limit or perPage up to this; q is checked again in the redacted text of at most this many newest matches.
	variables.maxErrorsPerPage = 200;
	variables.errorSearchMost = 1000;
	variables.keepChangesDays = 90;
	// The changes that can be tried first with ?dryRun=1 (2026-12-10): every check runs, nothing changes, nothing is logged or counted.
	variables.dryRunHandlers = "routeDraftCreate,routeDraftUpdate,routeTermCreate,routeTermUpdate,routePostTerms,routeCollectionCreate,routeCollectionUpdate,routeCollectionPagesAdd,routeCollectionPagesRemove,routeCollectionOrder,routeHomeOrder,routeRequestCreate";
	variables.scopeList = "sites,comments,changes,stats,errors,visitors,visitors:ip,backup,media,media:write,drafts,drafts:write,publish:request,delete:request,categories:write,tags:write,collections:write,order:write,keys:write";
	// The log of changes made with tokens (AiAction) is kept this long.
	variables.keepActionsDays = 365;
	// Changes (2026-12-09): a token that may change things, at most this many a minute and a day; uploads at most this many a day.
	variables.writesPerMinute = 60;
	variables.writesPerDay = 300;
	variables.uploadsPerDay = 50;
	// The largest picture the API takes (the admin site's own upload takes up to 25 MB).
	variables.uploadMaxBytes = 10 * 1024 * 1024;
	// A backup is a big answer: at most this many a minute for one token.
	variables.backupsPerMinute = 2;

	public any function init() output="false" {
		return this;
	}

	// ********************************************************************************************
	//	The routes (the router, the "/" answer and the docs page all read this)
	// ********************************************************************************************

	/**
	 * @hint Every route: path, what it does, the token part it needs (empty = public), and its query options.
	 */
	public array function getRoutes() output="false" {
		var paging = [
			{ "name": "page", "about": "Which page of results, from 1. Default 1." },
			{ "name": "perPage", "about": "How many on a page, 1 to 50. Default 10." }
		];
		return [
			{ "path": "/", "handler": "routeIndex", "scope": "", "about": "This list of routes, and the API's version.", "options": [] },
			{ "path": "/posts", "handler": "routePosts", "scope": "", "about": "Released blog posts, newest first. No post text: ask for one post to get it.",
				"options": joinArrays(paging, [
					{ "name": "category", "about": "Only posts in this category (its alias or id)." },
					{ "name": "tag", "about": "Only posts with this tag (its alias or id)." }
				]) },
			{ "path": "/posts/{alias}", "handler": "routePost", "scope": "", "about": "One released post, with its HTML. A members-only post gives its teaser only.", "options": [] },
			{ "path": "/posts/{alias}/comments", "handler": "routeComments", "scope": "comments", "about": "The approved comments of a post, oldest first.", "options": [] },
			{ "path": "/pages", "handler": "routePages", "scope": "", "about": "Released pages, by title.", "options": [] },
			{ "path": "/pages/{alias}", "handler": "routePage", "scope": "", "about": "One released page, with its HTML.", "options": [] },
			{ "path": "/categories", "handler": "routeCategories", "scope": "", "about": "The categories, with how many released posts each has.", "options": [] },
			{ "path": "/tags", "handler": "routeTags", "scope": "", "about": "The tags, with how many released posts each has.", "options": [] },
			{ "path": "/search", "handler": "routeSearch", "scope": "", "about": "Released posts and pages whose title or text has the words.",
				"options": joinArrays([ { "name": "q", "about": "The words to look for (required, 2 to 100 characters)." } ], paging) },
			{ "path": "/changes", "handler": "routeChanges", "scope": "changes", "about": "What was published, changed, unpublished or deleted since a time, oldest first (kept 90 days).",
				"options": joinArrays([ { "name": "since", "about": "Required. ISO 8601, eg. 2026-11-20T08:00:00Z, or a date, 2026-11-20 (UTC)." } ], paging) },
			{ "path": "/errors", "handler": "routeErrors", "scope": "errors", "about": "The error log, newest first: when, the error's type, message and page, how many times it happened, and whether it's marked resolved. No stack traces here: ask for one error. Passwords, keys, tokens, session and cookie values are replaced by [redacted].",
				"options": joinArrays(paging, [
					{ "name": "limit", "about": "The newest this many errors, 1 to 200 (the same as perPage on page 1)." },
					{ "name": "since", "about": "From this time: ISO 8601 (2026-12-01T08:00:00Z) or a date." },
					{ "name": "until", "about": "Up to this time, the same way." },
					{ "name": "type", "about": "Only errors whose type has these words (eg. database, expression)." },
					{ "name": "q", "about": "Only errors with these words in the message, detail, page address or file." },
					{ "name": "resolved", "about": "true or false: only resolved, or only open, errors." }
				]) },
			{ "path": "/errors/{id}", "handler": "routeError", "scope": "errors", "about": "One error with its detail, file and line, the event it happened in, its stack trace and the resolution notes, with secrets replaced by [redacted].", "options": [] },
			{ "path": "/visitors", "handler": "routeVisitors", "scope": "visitors", "about": "The visitor log, newest first: each page view with its time, the post or page (or the home page), the referrer, the visitor's browser, whether it's a bot, and the visitor's IP address with its last part hidden (whole with the visitors:ip part).",
				"options": joinArrays(paging, [
					{ "name": "since", "about": "From this time: ISO 8601 (2026-12-01T08:00:00Z) or a date." },
					{ "name": "until", "about": "Up to this time, the same way." },
					{ "name": "bot", "about": "true: only bots; false: only people." },
					{ "name": "post", "about": "Only views of this post or page (id or alias); home for the home page." },
					{ "name": "ip", "about": "Only this IP address, or the start of one (eg. 203.0.113.). Needs the visitors:ip part." },
					{ "name": "visitor", "about": "Only this visitor (the visitor id in the answers)." },
					{ "name": "country", "about": "Only visitors from this country: a two-letter code, eg. DE. While the Visitor locations plugin is on, each view has a location: the country, and the region, city and coordinates with the visitors:ip part." }
				]) },
			{ "path": "/stats", "handler": "routeStats", "scope": "stats", "about": "The most read posts and pages over a period: reads by people (not bots), totals only. Nothing about who read them.",
				"options": [
					{ "name": "days", "about": "The last how many days, 1 to 365. Default 30." },
					{ "name": "type", "about": "Only post or page." },
					{ "name": "perPage", "about": "How many, 1 to 50. Default 10." }
				] },
			{ "path": "/stats/{id}", "handler": "routeStatsPost", "scope": "stats", "about": "How often one released post or page was read, day by day, and in all (all time, as the blog counts its views).",
				"options": [ { "name": "days", "about": "The last how many days, 1 to 365. Default 30." } ] },
			{ "path": "/backup", "handler": "routeBackup", "scope": "backup", "about": "A Galaxie Blog package (a zip) of every post, page, picture and comment, the same as Import and Export makes. It isn't JSON. The galaxie backup command of CommandBox uses it.", "options": [] },
			{ "path": "/media", "handler": "routeMediaList", "scope": "media", "about": "The picture library, newest first.",
				"options": joinArrays(paging, [
					{ "name": "q", "about": "Only pictures with these words in their alt text or file name." },
					{ "name": "type", "about": "Only this kind: image or video." }
				]) },
			{ "path": "/media/{id}", "handler": "routeMediaItem", "scope": "media", "about": "One picture of the library, by its id.", "options": [] },
			{ "path": "/media", "method": "POST", "handler": "routeMediaUpload", "scope": "media:write", "about": "Adds a picture to the library: a jpg, png, gif or webp file of up to 10 MB sent as the form field file (multipart/form-data), or the address of a picture on another site as url. It gets the same copies as an upload in the admin site, WebP included. Answers 201 with the picture.",
				"options": [
					{ "name": "file", "about": "The picture (a form field of multipart/form-data)." },
					{ "name": "url", "about": "Or the http or https address of a picture on another web site. Local and private addresses are refused." },
					{ "name": "alt", "about": "The alt text: what the picture shows, for people who can't see it." },
					{ "name": "caption", "about": "A caption." }
				] },
			{ "path": "/media/{id}", "method": "PATCH", "handler": "routeMediaUpdate", "scope": "media:write", "about": "Changes a picture's alt text, caption or file name (JSON or form fields). A new name changes every saved address of the picture too (posts, themes, scenes).",
				"options": [
					{ "name": "alt", "about": "The alt text." },
					{ "name": "caption", "about": "The caption." },
					{ "name": "name", "about": "A new file name: letters, digits, dashes and underscores. The extension stays." }
				] },
			{ "path": "/media/{id}", "method": "DELETE", "handler": "routeMediaDelete", "scope": "media:write", "about": "Deletes a picture and its copies. A picture that is used (in a post, a theme, a gallery...) isn't deleted: the answer is 409 in_use, with the places.", "options": [] },
			{ "path": "/drafts", "handler": "routeDrafts", "scope": "drafts", "about": "Posts and pages that aren't released yet, last changed first. No text: ask for one draft to get it.",
				"options": joinArrays(paging, [ { "name": "type", "about": "Only post or page." } ]) },
			{ "path": "/drafts/{id}", "handler": "routeDraft", "scope": "drafts", "about": "One draft, with its HTML, categories and tags.", "options": [] },
			{ "path": "/drafts", "method": "POST", "handler": "routeDraftCreate", "scope": "drafts:write", "about": "Starts a draft (JSON or form fields). It is never released and nobody is emailed: the blog's owner releases it. The HTML is cleaned (no scripts, forms or styles; iframes only from YouTube and Vimeo). Answers 201 with the draft.",
				"options": [
					{ "name": "title", "about": "Required. Up to 125 characters, and not the title of another post." },
					{ "name": "description", "about": "Required. A sentence or two: the summary search engines and the feed show." },
					{ "name": "html", "about": "The text, as HTML. Put <more/> where the teaser ends. <media id=""12""/> puts library picture 12 there, with its alt text (and its caption, if it has one)." },
					{ "name": "type", "about": "post (the default) or page." },
					{ "name": "authorId", "about": "The id of the author whose byline it gets: one of the authors the token may write for. Left out, the token's only author or its own user." },
					{ "name": "categories", "about": "Categories, by id or alias: a JSON array or a comma list. They must exist already." },
					{ "name": "tags", "about": "Tags, by id or alias, the same way." },
					{ "name": "coverMediaId", "about": "The id of a library picture (GET /media) to show at the top of the post and on its cards." }
				] },
			{ "path": "/drafts/{id}", "method": "PATCH", "handler": "routeDraftUpdate", "scope": "drafts:write", "about": "Changes a draft: only what is sent changes. A released post, or one set to be released at a time, isn't changed (409). Each change is kept as a revision.",
				"options": [
					{ "name": "title", "about": "A new title. The draft's address follows it." },
					{ "name": "description", "about": "A new description." },
					{ "name": "html", "about": "The whole text, as HTML (cleaned as for POST)." },
					{ "name": "authorId", "about": "Another author the token may write for." },
					{ "name": "categories", "about": "Adds these categories (by id or alias)." },
					{ "name": "tags", "about": "Adds these tags (by id or alias)." },
					{ "name": "coverMediaId", "about": "The id of a library picture for the top of the post; 0 or empty takes it off." }
				] },
			{ "path": "/categories", "method": "POST", "handler": "routeTermCreate", "scope": "categories:write", "about": "Creates a category (JSON or form fields). Its address is made from the name. Answers 201 with it. Undo is in the log.",
				"options": [ { "name": "name", "about": "Required. Up to 50 characters of plain text, not the name of another category." }, { "name": "description", "about": "Plain text, up to 1250 characters." } ] },
			{ "path": "/categories/{id}", "method": "PATCH", "handler": "routeTermUpdate", "scope": "categories:write", "about": "Renames a category or changes its description. Its address stays the same, so links keep working. Deleting or merging one: POST /requests.",
				"options": [ { "name": "name", "about": "A new name." }, { "name": "description", "about": "A new description." } ] },
			{ "path": "/tags", "method": "POST", "handler": "routeTermCreate", "scope": "tags:write", "about": "Creates a tag, the same way as a category.",
				"options": [ { "name": "name", "about": "Required. Up to 50 characters of plain text, not the name of another tag." }, { "name": "description", "about": "Plain text, up to 1250 characters." } ] },
			{ "path": "/tags/{id}", "method": "PATCH", "handler": "routeTermUpdate", "scope": "tags:write", "about": "Renames a tag or changes its description. Its address stays the same.",
				"options": [ { "name": "name", "about": "A new name." }, { "name": "description", "about": "A new description." } ] },
			{ "path": "/posts/{id}/terms", "method": "PUT", "handler": "routePostTerms", "scope": "categories:write", "about": "Sets the categories and tags of any post or page, live ones too: each list sent replaces the one it has (send an empty list to clear it). Setting tags also needs tags:write.",
				"options": [ { "name": "categories", "about": "Categories by id or alias: a JSON array or a comma list, up to 50." }, { "name": "tags", "about": "Tags by id or alias, the same way." } ] },
			{ "path": "/collections", "handler": "routeCollections", "scope": "", "about": "The page collections, by title, with their pages in order. A token with collections:write sees the ones that don't have enough pages to be shown yet too.", "options": [] },
			{ "path": "/collections/{id}", "handler": "routeCollection", "scope": "", "about": "One page collection, with its pages in order.", "options": [] },
			{ "path": "/collections", "method": "POST", "handler": "routeCollectionCreate", "scope": "collections:write", "about": "Creates a page collection. It isn't in the top menu (that waits for approval) and it's shown once it has two pages. Answers 201 with it.",
				"options": [ { "name": "title", "about": "Required. Up to 125 characters of plain text." }, { "name": "description", "about": "Plain text, up to 1250 characters." } ] },
			{ "path": "/collections/{id}", "method": "PATCH", "handler": "routeCollectionUpdate", "scope": "collections:write", "about": "Renames a page collection or changes its description. Its address stays the same.",
				"options": [ { "name": "title", "about": "A new title." }, { "name": "description", "about": "A new description." } ] },
			{ "path": "/collections/{id}/pages", "method": "POST", "handler": "routeCollectionPagesAdd", "scope": "collections:write", "about": "Adds pages to a collection, at the end. Pages already in it are left where they are.",
				"options": [ { "name": "pages", "about": "Required. Page ids: a JSON array or a comma list, up to 50." } ] },
			{ "path": "/collections/{id}/pages", "method": "DELETE", "handler": "routeCollectionPagesRemove", "scope": "collections:write", "about": "Takes pages out of a collection. The pages themselves stay. A shown collection can't drop under two pages this way (409 too_few_pages): ask to delete it instead.",
				"options": [ { "name": "pages", "about": "Required. Page ids, the same way." } ] },
			{ "path": "/collections/{id}/order", "method": "PUT", "handler": "routeCollectionOrder", "scope": "collections:write", "about": "Puts a collection's pages in a new order. Send every page of it once: a list with pages missing or added is refused (409 wrong_list).",
				"options": [ { "name": "pages", "about": "Required. Every page id of the collection, in the new order." } ] },
			{ "path": "/home", "handler": "routeHome", "scope": "", "about": "What the home page shows: the pages put on it, and the newest blog posts in their order.",
				"options": [ { "name": "perPage", "about": "How many posts, 1 to 50. Default 10." } ] },
			{ "path": "/home/order", "method": "PUT", "handler": "routeHomeOrder", "scope": "order:write", "about": "Puts the newest blog posts on the home page in a new order. Send the ids of the newest 2 to 50 posts (as GET /home lists them), each once, in the order you want: they swap places among themselves. The date shown on each post doesn't change. Putting a page on the home page waits for approval (POST /requests, action pinPost).",
				"options": [ { "name": "posts", "about": "Required. The post ids, in the new order." } ] },
			{ "path": "/requests", "handler": "routeRequests", "scope": "requests", "about": "This token's approval requests, newest first: what it asked for, and whether it was approved, declined or is still waiting.",
				"options": joinArrays(paging, [ { "name": "status", "about": "Only waiting, approved, declined, withdrawn, failed or done." } ]) },
			{ "path": "/requests/{id}", "handler": "routeRequest", "scope": "requests", "about": "One of this token's approval requests.", "options": [] },
			{ "path": "/requests", "method": "POST", "handler": "routeRequestCreate", "scope": "requests", "about": "Asks for a change that a person has to approve: publishing, scheduling, taking down, deleting or re-addressing a post, and deleting or merging categories, tags and collections. Nothing changes until someone says yes in the admin site, and they get an email. Answers 202 with the request (status waiting). A token marked trusted to publish gets a publish or schedule of its maker's own post done at once (200, status done).",
				"options": [
					{ "name": "action", "about": "Required. publish, schedule, unpublish, alias or delete (posts and pages; publish:request or delete:request); deleteCategory or mergeCategories (categories:write); deleteTag or mergeTags (tags:write); deleteCollection or collectionMenu (collections:write); pinPost (order:write)." },
					{ "name": "id", "about": "Required. The id of the post, page, category, tag or collection." },
					{ "name": "at", "about": "schedule: when, ISO 8601 with a time, eg. 2026-12-12T09:00:00Z." },
					{ "name": "alias", "about": "alias: the new address (letters, digits and dashes)." },
					{ "name": "into", "about": "mergeCategories, mergeTags: the id of the one to merge into." },
					{ "name": "show", "about": "collectionMenu: true to show it in the top menu, false to hide it." },
					{ "name": "pin", "about": "pinPost: true to put the page on the home page, false to take it off." },
					{ "name": "note", "about": "A few words for the person who decides: why." }
				] },
			{ "path": "/requests/{id}", "method": "DELETE", "handler": "routeRequestWithdraw", "scope": "requests", "about": "Withdraws a request that is still waiting.", "options": [] },
			{ "path": "/status", "handler": "routeStatus", "scope": "sites", "about": "How this site is doing, for multi-site management: its build, Galaxie and database versions, the server software, errors in the last 24 hours and the newest one, the last time it could not start, and memory.", "options": [] },
			{ "path": "/keys", "handler": "routeKeys", "scope": "sites", "about": "This site's optional keys, for multi-site management: which are set, missing or failing their last test, and the last four characters. Never a key.", "options": [ { "name": "test", "about": "1 tests the keys that have a test first, at most once every 5 minutes." } ] },
			{ "path": "/keys/{alias}", "method": "POST", "handler": "routeKeyReplace", "scope": "keys:write", "about": "Replaces one of this site's keys. The new one is tested first where that's possible, and the old one stays if it fails. Only when acceptKeyChanges=yes is under [sites] in this site's config/galaxie.ini.cfm, and the token works as an Administrator.", "options": [ { "name": "newKey", "about": "Required. The new key." } ] },
			{ "path": "/plugins/{plugin}/...", "handler": "routePlugin", "scope": "", "about": "What a plugin that is turned on adds, under its own name. The plugin says what it answers and whether it needs a token.", "options": [] }
		];
	}

	/**
	 * @hint The address the API answers at, eg. https://example.com/blog/api/v1/index.cfm
	 */
	public string function getBaseUrl() output="false" {
		return (application.blogHostUrl ?: "") & "/api/v1/index.cfm";
	}

	/**
	 * @hint The whole address of a route, in the form that works on this server: index.cfm/posts, or index.cfm?route=/posts when the server doesn't pass on what comes after the page (pathInfoWorks). Add more options with & when it has a ?.
	 */
	public string function routeUrl(required string path) output="false" {
		return pathInfoWorks() ? getBaseUrl() & arguments.path : getBaseUrl() & "?route=" & arguments.path;
	}

	/**
	 * @hint Whether this server passes on what comes after api/v1/index.cfm (index.cfm/posts). Asked once per start of the blog, by calling the API's list of routes. Only the docs page and the Integrations window ask; the API itself takes both forms.
	 */
	public boolean function pathInfoWorks() output="false" {
		var answer = "";
		if (structKeyExists(application, "galaxieApiPathInfo")) {
			return application.galaxieApiPathInfo;
		}
		application.galaxieApiPathInfo = false;
		try {
			cfhttp(method="get", url=getBaseUrl() & "/", timeout=5, redirect=false, throwOnError=false, result="answer") {
				cfhttpparam(type="header", name="User-Agent", value="Mozilla/5.0 (compatible; Galaxie-Blog-API-check/1)");
			}
			application.galaxieApiPathInfo = left(answer.statusCode ?: "", 3) eq "200" and find('"Galaxie Blog"', toString(answer.fileContent ?: "")) gt 0;
		} catch (any checkError) {}
		return application.galaxieApiPathInfo;
	}

	// ********************************************************************************************
	//	Handling a request
	// ********************************************************************************************

	/**
	 * @hint Answers one request. Returns { status, headers (struct), body (struct, or empty for no body) }.
	 */
	public struct function handle(required string method, required string path, struct query = {}, struct requestHeaders = {}, struct body = {}) output="false" {
		var response = { "status": 200, "headers": { "Cache-Control": "no-store" }, "body": {} };
		var route = {};
		var token = {};
		var authHeader = headerValue(arguments.requestHeaders, "Authorization");
		var origin = headerValue(arguments.requestHeaders, "Origin");
		var limit = {};
		var cleanPath = normalizePath(arguments.path);
		try {
			// A browser asking first whether another web site may call (CORS preflight).
			if (arguments.method eq "OPTIONS") {
				response.status = 204;
				if (len(origin) and originAllowedByAnyToken(origin)) {
					response.headers["Access-Control-Allow-Origin"] = origin;
					response.headers["Access-Control-Allow-Methods"] = "GET, POST, PATCH, PUT, DELETE, OPTIONS";
					response.headers["Access-Control-Allow-Headers"] = "Authorization, Content-Type";
					response.headers["Access-Control-Max-Age"] = "600";
					response.headers["Vary"] = "Origin";
				}
				return response;
			}
			if (not listFind("GET,HEAD,POST,PATCH,PUT,DELETE", arguments.method)) {
				response.headers["Allow"] = "GET, POST, PATCH, PUT, DELETE, OPTIONS";
				return problem(response, 405, "method_not_allowed", "Use GET to read; POST, PATCH, PUT and DELETE change things where a route says so.");
			}

			// The token, when one was sent. A wrong or revoked one is refused, never treated as no token.
			if (len(authHeader)) {
				token = findToken(authHeader);
				if (structIsEmpty(token)) {
					response.headers["WWW-Authenticate"] = 'Bearer realm="Galaxie API"';
					return problem(response, 401, "bad_token", "That token isn't valid, or it was revoked.");
				}
				if (token.expired) {
					response.headers["WWW-Authenticate"] = 'Bearer realm="Galaxie API", error="invalid_token", error_description="The token expired"';
					return problem(response, 401, "token_expired", "This token's end date has passed. The blog's owner can give it a new one in the Integrations window.");
				}
				if (len(origin) and listFindNoCase(token.allowedOrigins, origin)) {
					response.headers["Access-Control-Allow-Origin"] = origin;
					response.headers["Vary"] = "Origin";
				}
			}

			limit = countRequest(structIsEmpty(token) ? "ip:" & clientAddress() : "token:" & token.tokenId, structIsEmpty(token) ? variables.anonymousPerMinute : variables.tokenPerMinute);
			response.headers["X-RateLimit-Limit"] = toString(limit.limit);
			response.headers["X-RateLimit-Remaining"] = toString(max(0, limit.limit - limit.count));
			if (limit.count gt limit.limit) {
				response.headers["Retry-After"] = toString(limit.retryAfter);
				return problem(response, 429, "too_many_requests", "Too many requests. Wait a minute and try again.");
			}

			route = findRoute(cleanPath, arguments.method eq "HEAD" ? "GET" : arguments.method);
			if (structIsEmpty(route)) {
				return problem(response, 404, "not_found", "There's no such address in the API. The list of routes is at " & routeUrl("/"));
			}
			if (structKeyExists(route, "allow")) {
				response.headers["Allow"] = route.allow;
				return problem(response, 405, "method_not_allowed", "This address takes " & route.allow & ".");
			}
			route.params.path = cleanPath;
			if (route.handler eq "routeBackup") {
				route.params.tokenId = token.tokenId ?: 0;
			}
			if (route.handler eq "routePlugin") {
				route.params.token = token;
				route.params.method = arguments.method;
			}
			if (structIsEmpty(token) and (len(route.scope) or intranetMode())) {
				response.headers["WWW-Authenticate"] = 'Bearer realm="Galaxie API"';
				return problem(response, 401, "token_required", "This part of the API needs a token. The blog's owner makes them in the Integrations window.");
			}
			if (len(route.scope) and not scopeAllows(token.scopes, route.scope)) {
				problem(response, 403, "not_allowed", "This token may not " & (route.method eq "GET" ? "read " & route.scope : "make this change (it needs " & route.scope & ")") & ". The blog's owner can change that in the Integrations window.");
				return route.method eq "GET" ? response : finishWrite(response, token, {}, arguments.method, cleanPath);
			}
			if (not structIsEmpty(token)) {
				noteTokenUsed(token);
			}
			// A change: the token works as its user, within limits of its own.
			if (route.method eq "GET") {
				route.params.token = token;
				return invoke(this, route.handler, { response: response, params: route.params, query: arguments.query });
			}
			// A change (2026-12-09): the token works as its user, within limits of its own, while changes are on, and every
			// change, or refusal, is kept in the log (AiAction).
			route.params.actor = tokenActor(token);
			route.params.token = token;
			if (not writesAllowed()) {
				response.headers["Retry-After"] = "3600";
				problem(response, 503, "writes_off", "The blog's owner has turned off changes made with tokens for now. Reading still works.");
				return finishWrite(response, token, route.params.actor, arguments.method, cleanPath);
			}
			if (structIsEmpty(route.params.actor)) {
				problem(response, 403, "no_user", "This token isn't set to work as a user of the blog, so it can't change anything. The blog's owner sets that in the Integrations window.");
				return finishWrite(response, token, route.params.actor, arguments.method, cleanPath);
			}
			// A dry run (2026-12-10): the same checks, then the route stops before it changes anything. Not counted, not logged.
			if (dryRunAsked(arguments.query)) {
				if (not listFind(variables.dryRunHandlers, route.handler)) {
					return problem(response, 400, "dry_run_unsupported", "This change can't be tried first. The routes that can are marked dryRun in the list at " & routeUrl("/") & ".");
				}
				route.params.body = arguments.body;
				request.galaxieApiDryRun = true;
				try {
					response = invoke(this, route.handler, { response: response, params: route.params, query: arguments.query });
				} catch (Galaxie.NotAllowed notAllowed) {
					problem(response, 403, "not_allowed", "The token's user may not do this. " & notAllowed.message);
				} finally {
					request.galaxieApiDryRun = false;
				}
				response.headers["X-Galaxie-Dry-Run"] = "1";
				structDelete(response, "audit");
				return response;
			}
			limit = countWrite(token.tokenId, route.handler eq "routeMediaUpload");
			if (len(limit.message)) {
				response.headers["Retry-After"] = toString(limit.retryAfter);
				problem(response, 429, "too_many_requests", limit.message);
				return finishWrite(response, token, route.params.actor, arguments.method, cleanPath);
			}
			route.params.body = arguments.body;
			// Who is making this change (2026-12-11): the blog's events (Hooks.cfc) carry it, so webhooks and plugins can tell a
			// change made with a token from one made in the admin site.
			request.galaxieApiActor = { "kind": "token", "tokenId": val(token.tokenId), "token": toString(token.name ?: ""), "userId": val(token.userRef ?: 0), "via": headerValue(arguments.requestHeaders, "X-Galaxie-Via") eq "mcp" ? "mcp" : "api" };
			try {
				response = invoke(this, route.handler, { response: response, params: route.params, query: arguments.query });
			} catch (Galaxie.NotAllowed notAllowed) {
				problem(response, 403, "not_allowed", "The token's user may not do this. " & notAllowed.message);
			} finally {
				structDelete(request, "galaxieApiActor");
			}
			return finishWrite(response, token, route.params.actor, arguments.method, cleanPath);
		} catch (any apiError) {
			try {
				cflog(file="galaxieApi", type="error", text=(request.galaxieLogSite ?: "") & "#cleanPath#: #apiError.message# #left(apiError.detail ?: '', 300)#");
			} catch (any logError) {}
			return problem(response, 500, "server_error", "Something went wrong on the blog. Try again later.");
		}
	}

	// ********************************************************************************************
	//	Routes (public so handle() can invoke them by name; not meant to be called from elsewhere)
	// ********************************************************************************************

	public struct function routeIndex(required struct response, required struct params, required struct query) output="false" {
		var routes = [];
		var route = "";
		for (route in getRoutes()) {
			arrayAppend(routes, { "method": route.method ?: "GET", "path": route.path, "url": routeUrl(route.path), "about": route.about, "needsToken": javaCast("boolean", len(route.scope) gt 0 or intranetMode()), "tokenPart": route.scope, "options": route.options, "dryRun": javaCast("boolean", listFind(variables.dryRunHandlers, route.handler) gt 0) });
		}
		arguments.response.body = { "data": { "api": "Galaxie Blog", "version": variables.version, "blog": blogInfo(), "docs": (application.blogHostUrl ?: "") & "/api/v1/docs.cfm", "routes": routes } };
		return arguments.response;
	}

	public struct function routePosts(required struct response, required struct params, required struct query) output="false" {
		var paging = pagingFrom(arguments.query);
		var postParams = {};
		var id = 0;
		if (len(queryValue(arguments.query, "category"))) {
			id = lookupId("Category", queryValue(arguments.query, "category"));
			if (not id) {
				return problem(arguments.response, 404, "not_found", "There's no such category.");
			}
			postParams.byCat = id;
		}
		if (len(queryValue(arguments.query, "tag"))) {
			id = lookupId("Tag", queryValue(arguments.query, "tag"));
			if (not id) {
				return problem(arguments.response, 404, "not_found", "There's no such tag.");
			}
			postParams.byTag = id;
		}
		return listAnswer(arguments.response, readPosts(postParams, paging, true, false), paging);
	}

	public struct function routePost(required struct response, required struct params, required struct query) output="false" {
		return oneAnswer(arguments.response, arguments.params.alias, false);
	}

	public struct function routePage(required struct response, required struct params, required struct query) output="false" {
		return oneAnswer(arguments.response, arguments.params.alias, true);
	}

	public struct function routePages(required struct response, required struct params, required struct query) output="false" {
		var rows = application.blog.posts.getPages("active");
		var out = [];
		var row = "";
		for (row in rows) {
			arrayAppend(out, {
				"id": javaCast("int", row["PostId"]),
				"alias": toString(row["PostAlias"]),
				"title": toString(row["Title"]),
				"url": application.blog.makeLink(row["PostId"]),
				"published": isoDate(row["DatePosted"] ?: "", false)
			});
		}
		arguments.response.body = { "data": out };
		return arguments.response;
	}

	public struct function routeComments(required struct response, required struct params, required struct query) output="false" {
		var post = readOne(arguments.params.alias, false);
		var rows = [];
		var row = "";
		var out = [];
		if (structIsEmpty(post) or len(trim(post.readAccess))) {
			return problem(arguments.response, 404, "not_found", "There's no such post.");
		}
		rows = ormExecuteQuery("
			SELECT new Map (
				Comment.CommentId as CommentId,
				Comment.ParentCommentRef as ParentCommentRef,
				Comment.CommentString as Comment,
				Comment.DatePosted as DatePosted,
				Commenter.FullName as CommenterName,
				Commenter.Website as Website,
				CommentUser.FullName as UserName
			)
			FROM Comment as Comment
			LEFT JOIN Comment.CommenterRef as Commenter
			LEFT JOIN Comment.UserRef as CommentUser
			WHERE Comment.PostRef.PostId = :postId
				AND Comment.Approved = :yes
				AND Comment.Remove = :no
				AND Comment.Spam = :no
				AND Comment.Hide = :no
				AND (Commenter.HideComments IS NULL OR Commenter.HideComments = :no)
				AND (Commenter.ShadowBanned IS NULL OR Commenter.ShadowBanned = :no)
			ORDER BY Comment.DatePosted ASC", { postId: javaCast("int", post.id), yes: true, no: false }, false, { maxresults: 1000 });
		for (row in rows) {
			arrayAppend(out, {
				"id": javaCast("int", row["CommentId"]),
				"replyTo": javaCast("int", val(row["ParentCommentRef"] ?: 0)),
				"name": len(trim(row["UserName"] ?: "")) ? toString(row["UserName"]) : toString(row["CommenterName"] ?: ""),
				"website": toString(row["Website"] ?: ""),
				"posted": isoDate(row["DatePosted"] ?: "", false),
				"html": toString(row["Comment"] ?: "")
			});
		}
		arguments.response.body = { "data": out };
		return arguments.response;
	}

	public struct function routePlugin(required struct response, required struct params, required struct query) output="false" {
		var instance = application.blog.plugins.getLoaded(arguments.params.plugin);
		var answer = {};
		var token = arguments.params.token ?: {};
		if (not isObject(instance) or not structKeyExists(instance, "api")) {
			return problem(arguments.response, 404, "not_found", "There's no plugin by that name turned on, or it has no API.");
		}
		try {
			answer = instance.api({
				"method": arguments.params.method,
				"path": len(arguments.params.rest) ? arguments.params.rest : "/",
				"query": duplicate(arguments.query),
				"token": structIsEmpty(token) ? {} : { "tokenId": token.tokenId, "scopes": token.scopes },
				"plugin": application.blog.plugins.getContext(arguments.params.plugin)
			});
		} catch (any pluginError) {
			try {
				cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#arguments.params.plugin# API: #pluginError.message#");
			} catch (any logError) {}
			return problem(arguments.response, 500, "plugin_error", "The plugin couldn't answer.");
		}
		if (isNull(answer) or not isStruct(answer)) {
			return problem(arguments.response, 500, "plugin_error", "The plugin gave no answer.");
		}
		arguments.response.status = (structKeyExists(answer, "status") and isNumeric(answer.status) and answer.status ge 200 and answer.status le 599) ? int(answer.status) : 200;
		arguments.response.body = structKeyExists(answer, "body") and (isStruct(answer.body) or isArray(answer.body)) ? answer.body : {};
		return arguments.response;
	}

	public struct function routeCategories(required struct response, required struct params, required struct query) output="false" {
		arguments.response.body = { "data": termList("Category") };
		return arguments.response;
	}

	public struct function routeTags(required struct response, required struct params, required struct query) output="false" {
		arguments.response.body = { "data": termList("Tag") };
		return arguments.response;
	}

	public struct function routeSearch(required struct response, required struct params, required struct query) output="false" {
		var words = trim(queryValue(arguments.query, "q"));
		var paging = pagingFrom(arguments.query);
		if (len(words) lt 2 or len(words) gt 100) {
			return problem(arguments.response, 400, "bad_request", "Send the words to look for as q, 2 to 100 characters.");
		}
		return listAnswer(arguments.response, readPosts({ "searchTerms": words, "don'tlogsearch": true }, paging, true, true), paging);
	}

	/**
	 * @hint The blog's content as a package zip (2026-11-23, for "galaxie backup"). The answer has "file" and "fileName" instead of a body: api/v1/index.cfm sends the file and deletes it.
	 */
	public struct function routeBackup(required struct response, required struct params, required struct query) output="false" {
		var made = {};
		var limit = countRequest("backup:" & arguments.params.tokenId, variables.backupsPerMinute);
		if (limit.count gt limit.limit) {
			arguments.response.headers["Retry-After"] = toString(limit.retryAfter);
			return problem(arguments.response, 429, "too_many_requests", "A backup was just made. Wait a minute and try again.");
		}
		cfsetting(requesttimeout="900");
		made = createObject("component", application.modelsComponentPath & ".BlogPackage").init().exportPackage();
		arguments.response.file = made.path;
		arguments.response.fileName = made.fileName;
		arguments.response.headers["X-Galaxie-Counts"] = serializeJSON(made.counts);
		return arguments.response;
	}

	public struct function routeChanges(required struct response, required struct params, required struct query) output="false" {
		var since = parseSince(queryValue(arguments.query, "since"));
		var paging = pagingFrom(arguments.query, 100);
		var rows = [];
		var postIds = [];
		var posts = {};
		var row = "";
		var info = "";
		var out = [];
		var item = {};
		var hasMore = false;
		if (not isDate(since)) {
			return problem(arguments.response, 400, "bad_request", "Send since as an ISO 8601 time (2026-11-20T08:00:00Z) or a date (2026-11-20).");
		}
		rows = ormExecuteQuery("FROM ApiChange WHERE BlogRef = :blogId AND Occurred >= :since ORDER BY ApiChangeId ASC",
			{ blogId: javaCast("int", blogId()), since: since }, false, { maxresults: paging.perPage + 1, offset: (paging.page - 1) * paging.perPage });
		hasMore = arrayLen(rows) gt paging.perPage;
		if (hasMore) {
			arrayDeleteAt(rows, arrayLen(rows));
		}
		for (row in rows) {
			arrayAppend(postIds, val(row.getPostRef()));
		}
		posts = postStates(postIds);
		for (row in rows) {
			info = posts[toString(val(row.getPostRef()))] ?: {};
			item = { "event": row.getEvent(), "postId": javaCast("int", val(row.getPostRef())), "occurred": isoDate(row.getOccurred(), true) };
			if (listFind("post.published,post.updated", row.getEvent())) {
				// Only what is public now; a draft being saved isn't anyone's business.
				if (structIsEmpty(info) or not info.public) {
					continue;
				}
				item["isPage"] = javaCast("boolean", info.isPage);
				item["alias"] = info.alias;
				item["title"] = info.title;
				item["url"] = application.blog.makeLink(row.getPostRef());
			} else if (not structIsEmpty(info)) {
				item["isPage"] = javaCast("boolean", info.isPage);
			}
			arrayAppend(out, item);
		}
		arguments.response.body = { "data": out, "paging": { "page": javaCast("int", paging.page), "perPage": javaCast("int", paging.perPage), "hasMore": javaCast("boolean", hasMore) } };
		return arguments.response;
	}

	// ********************************************************************************************
	//	The change log (from the blog's events)
	// ********************************************************************************************

	/**
	 * @hint Adds the change log's listener once per start of the blog (Galaxie.cfc init), like Webhooks.ensureListening.
	 */
	public void function ensureListening(required any hooks) output="false" {
		if (structKeyExists(application, "galaxieApiChangesListening")) {
			return;
		}
		lock name="galaxieApiChangesListen_#application.applicationName#" type="exclusive" timeout="5" {
			if (not structKeyExists(application, "galaxieApiChangesListening")) {
				// A closure that calls the CURRENT application.blog.publicApi (the listener outlives a reinit).
				arguments.hooks.listen("*", function (event) {
					if (structKeyExists(application, "blog") and structKeyExists(application.blog, "publicApi")) {
						application.blog.publicApi.onEvent(arguments.event);
					}
				});
				application.galaxieApiChangesListening = true;
			}
		}
	}

	public void function onEvent(required struct event) output="false" {
		var change = "";
		if (not listFind("post.published,post.updated,post.unpublished,post.deleted", arguments.event.name) or not val(arguments.event.data.postId ?: 0)) {
			return;
		}
		change = entityNew("ApiChange");
		change.setBlogRef(javaCast("int", blogId()));
		change.setEvent(arguments.event.name);
		change.setPostRef(javaCast("int", val(arguments.event.data.postId)));
		change.setOccurred(now());
		transaction {
			entitySave(change);
		}
		pruneChangesDaily();
	}

	// ********************************************************************************************
	//	Tokens (the Integrations window, through api/Integrations.cfc)
	// ********************************************************************************************

	/**
	 * @hint Every token of this blog, newest first. Never the token itself (only its first characters).
	 */
	public array function getTokens() output="false" {
		var rows = ormExecuteQuery("FROM ApiToken WHERE BlogRef = :blogId ORDER BY ApiTokenId DESC", { blogId: javaCast("int", blogId()) });
		var out = [];
		var row = "";
		for (row in rows) {
			arrayAppend(out, {
				"tokenId": javaCast("int", row.getApiTokenId()),
				"name": toString(row.getName()),
				"tokenStart": toString(row.getTokenStart()),
				"scopes": toString(row.getScopes()),
				"userId": val(row.getUserRef() ?: 0),
				"authorIds": toString(row.getAuthorIds() ?: ""),
				"trusted": javaCast("boolean", val(row.getTrusted() ?: 0) eq 1),
				"createdBy": val(row.getCreatedByRef() ?: 0),
				"allowedOrigins": toString(row.getAllowedOrigins()),
				"created": isNull(row.getCreated()) ? "" : dateTimeFormat(row.getCreated(), "yyyy-mm-dd HH:nn"),
				"lastUsed": isNull(row.getLastUsed()) ? "" : dateTimeFormat(row.getLastUsed(), "yyyy-mm-dd HH:nn"),
				"revoked": isNull(row.getRevokedAt()) ? "" : dateTimeFormat(row.getRevokedAt(), "yyyy-mm-dd HH:nn"),
				"expires": left(toString(row.getExpiresAt() ?: ""), 16),
				"expired": javaCast("boolean", tokenExpired(row.getExpiresAt() ?: ""))
			});
		}
		return out;
	}

	/**
	 * @hint The parts a token can be given, for the window: a short label, a line about it, and its group (read; change, as the user it works as; ask, each waits for a yes). 2026-12-10: grouped and shortened.
	 */
	public array function getScopeList() output="false" {
		return [
			{ "name": "sites", "group": "read", "label": "Site status", "about": "The build, versions, error count, last error and memory, for watching several sites from one place. Nothing about posts, people or visitors." },
			{ "name": "comments", "group": "read", "label": "Comments", "about": "The approved comments of each post." },
			{ "name": "changes", "group": "read", "label": "Changes", "about": "What was published, changed or deleted since a time." },
			{ "name": "drafts", "group": "read", "label": "Drafts", "about": "Posts and pages that aren't released yet." },
			{ "name": "media", "group": "read", "label": "Picture library", "about": "Every picture, with its alt text and caption." },
			{ "name": "stats", "group": "read", "label": "Traffic", "about": "How often each post and page was read. Totals only, nothing about who." },
			{ "name": "visitors", "group": "read", "label": "Visitor log", "about": "Each page view: time, page, referrer, browser and whether it was a bot. IP addresses have their last part hidden." },
			{ "name": "visitors:ip", "group": "read", "label": "Whole IP addresses", "about": "Shows the visitor log's IP addresses in full. Tick Visitor log too." },
			{ "name": "errors", "group": "read", "label": "Error log", "about": "The blog's errors, with messages and stack traces, read-only. Passwords, keys, tokens and session or cookie values are taken out. Never a visitor's address." },
			{ "name": "backup", "group": "read", "label": "Backup", "about": "Every post, page, picture and comment, with commenters' email addresses. For the galaxie backup command." },
			{ "name": "drafts:write", "group": "change", "label": "Start and change drafts", "about": "Never released, nobody emailed. Under the authors below.", "write": true },
			{ "name": "media:write", "group": "change", "label": "Add, change and delete pictures", "about": "Upload, change the alt text, caption and name, and delete pictures that aren't used.", "write": true },
			{ "name": "categories:write", "group": "change", "label": "Categories", "about": "Add and rename them, and set a post's categories. Deleting and merging wait for your yes.", "write": true },
			{ "name": "tags:write", "group": "change", "label": "Tags", "about": "Add and rename them, and set a post's tags. Deleting and merging wait for your yes.", "write": true },
			{ "name": "collections:write", "group": "change", "label": "Page collections", "about": "Add and rename them, and put pages in and take them out. Deleting and menu changes wait for your yes.", "write": true },
			{ "name": "order:write", "group": "change", "label": "Order", "about": "The order of the home page and of each collection. Putting a page on the home page waits for your yes.", "write": true },
			{ "name": "keys:write", "group": "change", "label": "Keys", "about": "Replace this blog's keys (maps, social media, sign-in) from another blog's Sites window. Choose an Administrator as its user. Works only with acceptKeyChanges=yes under [sites] in config/galaxie.ini.cfm.", "write": true },
			{ "name": "publish:request", "group": "ask", "label": "Ask to publish", "about": "Publish, schedule, take down or re-address a post.", "write": true },
			{ "name": "delete:request", "group": "ask", "label": "Ask to delete", "about": "Posts and pages.", "write": true }
		];
	}

	/**
	 * @hint Adds a token (tokenId 0) or changes one's name, parts and web sites. A new token answers with the token, once.
	 */
	public struct function saveToken(numeric tokenId = 0, string name = "", string scopes = "", string allowedOrigins = "", numeric userId = 0, string authorIds = "", boolean trusted = false, numeric createdBy = 0, string ends = "keep" hint="30, 90 or 365 (days from now), never, or keep (a new token: 90 days when it may change things, else never).") output="false" {
		var result = { "success": false, "message": "", "tokenId": 0, "token": "", "allowedOrigins": "" };
		var row = "";
		var tokenText = "";
		var cleanScopes = "";
		var cleanOrigins = "";
		var item = "";
		if (not len(trim(arguments.name))) {
			result.message = "Give the token a name, so you know later what uses it.";
			return result;
		}
		for (item in listToArray(arguments.scopes)) {
			if (listFindNoCase(variables.scopeList, trim(item)) and not listFindNoCase(cleanScopes, trim(item))) {
				cleanScopes = listAppend(cleanScopes, lCase(trim(item)));
			}
		}
		// A token that may change things works as a user (2026-12-09), and can do only what that user may.
		if (reFindNoCase("(^|,)[a-z]+:(write|request)(,|$)", cleanScopes) and not val(arguments.userId)) {
			result.message = "Choose the user the token works as: it can change only what that user may change.";
			return result;
		}
		if (val(arguments.userId) and not arrayLen(ormExecuteQuery("SELECT u.UserId FROM Users u WHERE u.UserId = :userId AND u.Active = :active", { userId: javaCast("int", arguments.userId), active: javaCast("boolean", true) }))) {
			result.message = "That user doesn't exist or isn't active.";
			return result;
		}
		// The authors it may write drafts for: active users only.
		local.cleanAuthors = "";
		for (item in listToArray(arguments.authorIds)) {
			if (reFind("^[0-9]{1,9}$", trim(item)) and not listFind(local.cleanAuthors, int(trim(item))) and arrayLen(ormExecuteQuery("SELECT u.UserId FROM Users u WHERE u.UserId = :userId AND u.Active = :active", { userId: javaCast("int", trim(item)), active: javaCast("boolean", true) }))) {
				local.cleanAuthors = listAppend(local.cleanAuthors, int(trim(item)));
			}
		}
		for (item in listToArray(arguments.allowedOrigins, ", #chr(10)##chr(13)##chr(9)#")) {
			item = lCase(reReplace(trim(item), "/+$", ""));
			if (reFind("^https?://[a-z0-9.-]+(:[0-9]{1,5})?$", item) and not listFind(cleanOrigins, item)) {
				cleanOrigins = listAppend(cleanOrigins, item);
			}
		}
		if (val(arguments.tokenId)) {
			row = entityLoadByPK("ApiToken", javaCast("int", arguments.tokenId));
			if (isNull(row) or row.getBlogRef() neq blogId()) {
				result.message = "That token doesn't exist any more.";
				return result;
			}
		} else {
			row = entityNew("ApiToken");
			row.setBlogRef(javaCast("int", blogId()));
			row.setCreated(now());
			tokenText = newTokenText();
			row.setTokenHash(lCase(hash(tokenText, "SHA-256", "UTF-8")));
			row.setTokenStart(left(tokenText, 10));
			row.setCreatedByRef(javaCast("int", val(arguments.createdBy)));
		}
		// Trusted to publish (2026-12-10): only a token that may ask to publish. Off unless ticked.
		row.setTrusted(javaCast("int", arguments.trusted and listFindNoCase(cleanScopes, "publish:request") ? 1 : 0));
		if (arguments.trusted and not val(row.getCreatedByRef() ?: 0)) {
			// A token made before 2026-12-10 has no maker: the person ticking Trusted becomes it.
			row.setCreatedByRef(javaCast("int", val(arguments.createdBy)));
		}
		row.setName(left(trim(arguments.name), 100));
		row.setScopes(cleanScopes);
		if (val(arguments.userId)) {
			row.setUserRef(javaCast("int", arguments.userId));
		} else {
			row.setUserRef(javaCast("null", ""));
		}
		row.setAllowedOrigins(left(cleanOrigins, 1000));
		row.setAuthorIds(left(local.cleanAuthors, 500));
		// Its end date (2026-12-10).
		if (arguments.ends eq "keep" and not val(arguments.tokenId)) {
			arguments.ends = reFindNoCase("(^|,)[a-z]+:(write|request)(,|$)", cleanScopes) ? "90" : "never";
		}
		if (listFind("30,90,365", arguments.ends)) {
			row.setExpiresAt(dateTimeFormat(dateAdd("d", int(arguments.ends), now()), "yyyy-mm-dd HH:nn:ss"));
		} else if (arguments.ends eq "never") {
			row.setExpiresAt("");
		}
		transaction {
			entitySave(row);
		}
		result.success = true;
		result.tokenId = javaCast("int", row.getApiTokenId());
		result.token = tokenText;
		result.allowedOrigins = cleanOrigins;
		return result;
	}

	/**
	 * @hint Revokes a token: refused from now on, kept in the list so the owner sees it was revoked.
	 */
	public boolean function revokeToken(required numeric tokenId) output="false" {
		var row = entityLoadByPK("ApiToken", javaCast("int", arguments.tokenId));
		if (isNull(row) or row.getBlogRef() neq blogId()) {
			return false;
		}
		if (isNull(row.getRevokedAt())) {
			row.setRevokedAt(now());
			transaction {
				entitySave(row);
			}
		}
		return true;
	}

	/**
	 * @hint Removes a token from the list (it stops working too).
	 */
	public boolean function deleteToken(required numeric tokenId) output="false" {
		var row = entityLoadByPK("ApiToken", javaCast("int", arguments.tokenId));
		if (isNull(row) or row.getBlogRef() neq blogId()) {
			return false;
		}
		transaction {
			entityDelete(row);
		}
		return true;
	}

	// ********************************************************************************************
	//	The picture library (2026-12-09): models/services/Media.cfc does the work, as the token's user
	// ********************************************************************************************

	public struct function routeMediaList(required struct response, required struct params, required struct query) output="false" {
		var paging = pagingFrom(arguments.query);
		var found = application.blog.media.listMedia(page = paging.page, pageSize = paging.perPage, search = left(queryValue(arguments.query, "q"), 100), mediaType = left(queryValue(arguments.query, "type"), 30));
		arguments.response.body = { "data": found.items, "paging": { "page": found.page, "perPage": found.pageSize, "total": found.total, "hasMore": javaCast("boolean", found.page * found.pageSize lt found.total) } };
		return arguments.response;
	}

	public struct function routeMediaItem(required struct response, required struct params, required struct query) output="false" {
		var item = reFind("^[0-9]{1,9}$", arguments.params.alias) ? application.blog.media.getMediaItem(arguments.params.alias) : {};
		if (structIsEmpty(item)) {
			return problem(arguments.response, 404, "not_found", "There's no such picture.");
		}
		arguments.response.body = { "data": item };
		return arguments.response;
	}

	public struct function routeMediaUpload(required struct response, required struct params, required struct query) output="false" {
		var body = arguments.params.body;
		var actor = arguments.params.actor;
		var saved = {};
		var upload = {};
		var tempFolder = "";
		var kind = "";
		var alt = left(trim(bodyValue(body, "alt")), 255);
		var address = trim(bodyValue(body, "url"));
		var item = {};
		var details = {};
		if (len(address)) {
			saved = application.blog.media.saveImageFromUrl(actor = actor, address = address, maxBytes = variables.uploadMaxBytes, mediaProcessType = "post", mediaTitle = alt);
		} else if (structKeyExists(form, "file") and len(form.file)) {
			tempFolder = getTempDirectory() & "galaxie-api-" & createUUID() & "/";
			directoryCreate(tempFolder);
			try {
				cffile(action="upload", fileField="file", destination=tempFolder, nameConflict="makeUnique", mode="644", result="upload");
				if (upload.fileSize gt variables.uploadMaxBytes) {
					return problem(arguments.response, 413, "too_large", "The picture is larger than #int(variables.uploadMaxBytes / 1048576)# MB.");
				}
				// The kind of picture is read from its bytes, not its name or the type the sender gave.
				kind = application.blog.media.imageKindOfFile(tempFolder & upload.serverFile);
				if (not len(kind)) {
					return problem(arguments.response, 415, "not_a_picture", "Send a jpg, png, gif or webp picture.");
				}
				local.fileName = reReplace(reReplace(upload.clientFileName, "[^A-Za-z0-9_-]+", "-", "all"), "^-+|-+$", "", "all");
				local.fileName = left(len(local.fileName) ? local.fileName : "picture", 60) & "." & kind;
				fileMove(tempFolder & upload.serverFile, tempFolder & local.fileName);
				saved = application.blog.media.saveImage(actor = actor, sourcePath = tempFolder & local.fileName, mediaProcessType = "post", mediaTitle = alt, makeWebp = true);
			} finally {
				try {
					directoryDelete(tempFolder, true);
				} catch (any cfcatch) {
				}
			}
		} else {
			return problem(arguments.response, 400, "bad_request", "Send the picture as the form field file (multipart/form-data), or its address as url.");
		}
		if (saved.error) {
			return problem(arguments.response, 400, "bad_request", reReplace(saved.errorMessage, "<[^>]*>", "", "all"));
		}
		if (structKeyExists(body, "caption") and len(trim(bodyValue(body, "caption")))) {
			application.blog.media.updateMediaDetails(actor = actor, mediaId = saved.mediaId, caption = bodyValue(body, "caption"));
		}
		item = application.blog.media.getMediaItem(saved.mediaId);
		arguments.response.audit = { target: "media " & (item.id ?: ""), summary: "Added the picture " & (item.fileName ?: item.id ?: "") };
		arguments.response.status = 201;
		arguments.response.headers["Location"] = routeUrl("/media/" & (item.id ?: ""));
		arguments.response.body = { "data": item };
		return arguments.response;
	}

	public struct function routeMediaUpdate(required struct response, required struct params, required struct query) output="false" {
		var body = arguments.params.body;
		var actor = arguments.params.actor;
		var mediaId = reFind("^[0-9]{1,9}$", arguments.params.alias) ? arguments.params.alias : 0;
		var details = {};
		var renamed = {};
		if (structIsEmpty(application.blog.media.getMediaItem(mediaId))) {
			return problem(arguments.response, 404, "not_found", "There's no such picture.");
		}
		if (not structKeyExists(body, "alt") and not structKeyExists(body, "caption") and not structKeyExists(body, "name")) {
			return problem(arguments.response, 400, "bad_request", "Send alt, caption or name.");
		}
		if (structKeyExists(body, "name") and len(trim(bodyValue(body, "name")))) {
			renamed = application.blog.media.renameMedia(actor = actor, mediaId = mediaId, newName = bodyValue(body, "name"));
			if (renamed.error) {
				return problem(arguments.response, 400, "bad_request", renamed.errorMessage);
			}
		}
		details = { actor: actor, mediaId: mediaId };
		if (structKeyExists(body, "alt")) {
			details.alt = bodyValue(body, "alt");
		}
		if (structKeyExists(body, "caption")) {
			details.caption = bodyValue(body, "caption");
		}
		arguments.response.body = { "data": application.blog.media.updateMediaDetails(argumentCollection = details) };
		arguments.response.audit = { target: "media " & mediaId, summary: "Changed the picture's " & listChangeOf(body, "alt,caption,name") };
		return arguments.response;
	}

	public struct function routeMediaDelete(required struct response, required struct params, required struct query) output="false" {
		var mediaId = reFind("^[0-9]{1,9}$", arguments.params.alias) ? arguments.params.alias : 0;
		var result = application.blog.media.deleteMedia(actor = arguments.params.actor, mediaId = mediaId);
		if (result.deleted) {
			arguments.response.audit = { target: "media " & mediaId, summary: "Deleted the picture" };
			arguments.response.status = 204;
			return arguments.response;
		}
		if (arrayLen(result.uses)) {
			problem(arguments.response, 409, "in_use", result.errorMessage);
			arguments.response.body.error["uses"] = result.uses;
			return arguments.response;
		}
		return problem(arguments.response, 404, "not_found", result.errorMessage);
	}

	// ********************************************************************************************
	//	Approval requests (2026-12-10): models/services/Approvals.cfc does the work
	// ********************************************************************************************

	public struct function routeRequests(required struct response, required struct params, required struct query) output="false" {
		var paging = pagingFrom(arguments.query);
		var status = lCase(queryValue(arguments.query, "status"));
		var found = {};
		if (len(status) and not listFind("waiting,approved,declined,withdrawn,failed,done", status)) {
			return problem(arguments.response, 400, "bad_request", "status is waiting, approved, declined, withdrawn, failed or done.");
		}
		found = application.blog.approvals.listForToken(tokenId = arguments.params.token.tokenId, status = status, page = paging.page, perPage = paging.perPage);
		arguments.response.body = { "data": found.items, "paging": { "page": paging.page, "perPage": paging.perPage, "total": found.total, "hasMore": javaCast("boolean", paging.page * paging.perPage lt found.total) } };
		return arguments.response;
	}

	public struct function routeRequest(required struct response, required struct params, required struct query) output="false" {
		var item = application.blog.approvals.getForToken(arguments.params.token.tokenId, val(arguments.params.alias));
		if (structIsEmpty(item)) {
			return problem(arguments.response, 404, "not_found", "There's no such request for this token.");
		}
		arguments.response.body = { "data": item };
		return arguments.response;
	}

	public struct function routeRequestCreate(required struct response, required struct params, required struct query) output="false" {
		var asked = application.blog.approvals.ask(arguments.params.token, arguments.params.body);
		if (structKeyExists(asked, "dryRun")) {
			arguments.response.body = { "data": asked.dryRun };
			return arguments.response;
		}
		if (len(asked.code)) {
			problem(arguments.response, asked.status, asked.code, asked.message);
			if (not structIsEmpty(asked.request)) {
				arguments.response.body.error["request"] = asked.request;
			}
			arguments.response.audit = { target: lCase(trim(bodyValue(arguments.params.body, "action"))) & " " & left(bodyValue(arguments.params.body, "id"), 20), summary: "Asked for approval, refused: " & asked.message };
			return arguments.response;
		}
		arguments.response.status = asked.status;
		arguments.response.headers["Location"] = routeUrl("/requests/" & asked.request.id);
		arguments.response.body = { "data": asked.request };
		arguments.response.audit = { target: asked.request.target.kind & " " & asked.request.target.id, summary: (asked.request.status eq "done" ? "Done at once (trusted): " : "Asked for approval: ") & asked.request.summary, authorId: asked.request.author.id ?: 0 };
		return arguments.response;
	}

	public struct function routeRequestWithdraw(required struct response, required struct params, required struct query) output="false" {
		var taken = application.blog.approvals.withdraw(arguments.params.token.tokenId, val(arguments.params.alias));
		if (len(taken.code)) {
			return problem(arguments.response, taken.status, taken.code, taken.message);
		}
		arguments.response.body = { "data": taken.request };
		arguments.response.audit = { target: "request " & taken.request.id, summary: "Withdrew the request: " & taken.request.summary };
		return arguments.response;
	}

	/**
	 * @hint Does an approved organizing change (Approvals.cfc run): delete or merge categories and tags, delete a collection, show it in the menu or not, put a page on the home page or take it off. { success, message }.
	 */
	public struct function runApprovedOrganizing(required struct actor, required string action, required numeric targetId, struct details = {}) output="false" {
		return application.blog.organizing.runApproved(actor = arguments.actor, action = arguments.action, targetId = arguments.targetId, details = arguments.details);
	}

	// ********************************************************************************************
	//	Organizing (2026-12-10): categories, tags, collections and the home page order. The work is in Organizing.cfc; each change
	//	is logged with what it replaced, so the log's Undo can put it back.
	// ********************************************************************************************

	// ********************************************************************************************
	//	Traffic (2026-12-10, the stats part): totals of reads by people, from the visitor log. Never an address, a place, a
	//	referrer or anything else about a reader.
	// ********************************************************************************************

	public struct function routeStats(required struct response, required struct params, required struct query) output="false" {
		var days = statsDays(arguments.query);
		var paging = pagingFrom(arguments.query);
		var type = lCase(trim(queryValue(arguments.query, "type")));
		var data = "";
		var items = [];
		var total = 0;
		if (days eq 0) {
			return problem(arguments.response, 400, "bad_request", "days is 1 to 365.");
		}
		if (len(type) and not listFind("post,page", type)) {
			return problem(arguments.response, 400, "bad_request", "type is post or page.");
		}
		try {
			data = queryExecute("
				SELECT p.PostId, p.Title, p.PostAlias, p.IsPage, COUNT(*) AS ReadCount
				FROM VisitorLog v JOIN Post p ON p.PostId = v.PostRef LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
				WHERE v.#application.sqlDate# >= :since AND p.BlogRef = :blogId AND p.Released = :yes AND p.Remove = :no AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)" & (len(type) ? " AND p.IsPage = :isPage" : "") & "
				GROUP BY p.PostId, p.Title, p.PostAlias, p.IsPage
				ORDER BY COUNT(*) DESC, p.PostId DESC",
				{ since: { value: dateAdd("d", -days, application.blog.blogNow()), cfsqltype: "cf_sql_timestamp" }, blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
					yes: { value: 1, cfsqltype: "cf_sql_bit" }, no: { value: 0, cfsqltype: "cf_sql_bit" }, isPage: { value: type eq "page" ? 1 : 0, cfsqltype: "cf_sql_bit" } },
				{ datasource: application.dsn });
		} catch (any statsError) {
			cflog(file="galaxieApi", type="warning", text=(request.galaxieLogSite ?: "") & "/stats: #statsError.message#");
			return problem(arguments.response, 503, "unavailable", "The traffic numbers can't be read right now.");
		}
		cfloop(query = "data") {
			total += val(data.ReadCount);
			if (arrayLen(items) lt paging.perPage) {
				arrayAppend(items, { "id": javaCast("int", data.PostId), "title": toString(data.Title), "alias": toString(data.PostAlias), "type": (isBoolean(data.IsPage) and data.IsPage) ? "page" : "post", "reads": javaCast("int", val(data.ReadCount)) });
			}
		}
		arguments.response.body = { "data": { "days": javaCast("int", days), "since": isoDate(dateAdd("d", -days, now()), true), "totalReads": javaCast("int", total), "top": items } };
		return arguments.response;
	}

	public struct function routeStatsPost(required struct response, required struct params, required struct query) output="false" {
		var days = statsDays(arguments.query);
		var post = entityLoadByPK("Post", javaCast("int", val(arguments.params.alias)));
		var data = "";
		var byDay = [];
		var total = 0;
		if (days eq 0) {
			return problem(arguments.response, 400, "bad_request", "days is 1 to 365.");
		}
		if (isNull(post) or post.getBlogRef().getBlogId() neq blogId() or not (isBoolean(post.getReleased() ?: "") and post.getReleased()) or (isBoolean(post.getRemove() ?: "") and post.getRemove())) {
			return problem(arguments.response, 404, "not_found", "There's no such released post or page.");
		}
		try {
			data = queryExecute("
				SELECT #application.sqlDayStart#v.#application.sqlDate##application.sqlDayEnd# AS ReadDay, COUNT(*) AS ReadCount
				FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
				WHERE v.PostRef = :postId AND v.#application.sqlDate# >= :since AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)
				GROUP BY #application.sqlDayStart#v.#application.sqlDate##application.sqlDayEnd#
				ORDER BY #application.sqlDayStart#v.#application.sqlDate##application.sqlDayEnd#",
				{ postId: { value: post.getPostId(), cfsqltype: "cf_sql_integer" }, since: { value: dateAdd("d", -days, application.blog.blogNow()), cfsqltype: "cf_sql_timestamp" } },
				{ datasource: application.dsn });
		} catch (any statsError) {
			cflog(file="galaxieApi", type="warning", text=(request.galaxieLogSite ?: "") & "/stats/#post.getPostId()#: #statsError.message#");
			return problem(arguments.response, 503, "unavailable", "The traffic numbers can't be read right now.");
		}
		cfloop(query = "data") {
			total += val(data.ReadCount);
			arrayAppend(byDay, { "day": dateFormat(data.ReadDay, "yyyy-mm-dd"), "reads": javaCast("int", val(data.ReadCount)) });
		}
		arguments.response.body = { "data": { "id": javaCast("int", post.getPostId()), "title": toString(post.getTitle() ?: ""), "days": javaCast("int", days), "reads": javaCast("int", total), "byDay": byDay, "allTimeViews": javaCast("int", val(post.getNumViews() ?: 0)) } };
		return arguments.response;
	}

	// ********************************************************************************************
	//	The error log (2026-12-10, owner: so an assistant can read the live error log instead of an
	//	exported spreadsheet). Read-only. Never a visitor's IP address or browser.
	//	2026-12-11: secrets are taken out of everything it answers (passwords, keys, tokens, session and
	//	cookie values; see redactSecrets), limit=N gives the newest N (up to 200), and the q search only
	//	counts words that are still there after that, so it can't be used to guess a secret.
	// ********************************************************************************************

	public struct function routeErrors(required struct response, required struct params, required struct query) output="false" {
		var paging = pagingFrom(arguments.query, variables.maxErrorsPerPage);
		var range = timeRange(arguments.query);
		var where = "1 = 1";
		var hqlParams = {};
		var text = lCase(trim(queryValue(arguments.query, "q")));
		var type = lCase(trim(queryValue(arguments.query, "type")));
		var resolved = lCase(trim(queryValue(arguments.query, "resolved")));
		var limit = trim(queryValue(arguments.query, "limit"));
		var secrets = knownSecrets();
		var total = 0;
		var rows = [];
		var items = [];
		var matched = [];
		var row = "";
		var i = 0;
		var capped = false;
		if (len(range.message)) {
			return problem(arguments.response, 400, "bad_request", range.message);
		}
		// limit is the newest N, the same as perPage on page 1.
		if (len(limit)) {
			if (not reFind("^[0-9]{1,4}$", limit) or val(limit) lt 1 or val(limit) gt variables.maxErrorsPerPage) {
				return problem(arguments.response, 400, "bad_request", "limit is 1 to " & variables.maxErrorsPerPage & ".");
			}
			if (not len(queryValue(arguments.query, "perPage"))) {
				paging.perPage = int(val(limit));
			}
		}
		if (isDate(range.since)) {
			where &= " AND e.Date >= :since";
			hqlParams.since = range.since;
		}
		if (isDate(range.until)) {
			where &= " AND e.Date <= :until";
			hqlParams.until = range.until;
		}
		if (len(type)) {
			where &= " AND lower(e.ErrorType) LIKE :type";
			hqlParams.type = "%" & left(type, 100) & "%";
		}
		if (len(text)) {
			where &= " AND (lower(e.ErrorMessage) LIKE :text OR lower(e.ErrorDetail) LIKE :text OR lower(e.ErrorURL) LIKE :text OR lower(e.ErrorTemplate) LIKE :text)";
			hqlParams.text = "%" & left(text, 100) & "%";
		}
		if (len(resolved)) {
			if (not isBoolean(resolved)) {
				return problem(arguments.response, 400, "bad_request", "resolved is true or false.");
			}
			where &= resolved ? " AND e.Resolved = :yes" : " AND (e.Resolved IS NULL OR e.Resolved = :no)";
			hqlParams[resolved ? "yes" : "no"] = javaCast("boolean", resolved);
		}
		if (len(text)) {
			// The saved text isn't redacted, so a row counts only when the words are still in its redacted text. Otherwise
			// q could find a password or key letter by letter.
			rows = ormExecuteQuery("SELECT e, a.IsBot FROM ErrorLog e LEFT JOIN e.AnonymousUserRef a WHERE " & where & " ORDER BY e.Date DESC, e.ErrorLogId DESC", hqlParams, false, { maxresults: variables.errorSearchMost });
			capped = arrayLen(rows) gte variables.errorSearchMost;
			for (row in rows) {
				if (findNoCase(left(text, 100), redactSecrets(toString(row[1].getErrorMessage() ?: "") & chr(10) & toString(row[1].getErrorDetail() ?: "") & chr(10) & toString(row[1].getErrorURL() ?: "") & chr(10) & toString(row[1].getErrorTemplate() ?: ""), secrets))) {
					arrayAppend(matched, row);
				}
			}
			total = arrayLen(matched);
			for (i = (paging.page - 1) * paging.perPage + 1; i lte min(total, paging.page * paging.perPage); i++) {
				arrayAppend(items, errorStruct(matched[i][1], arrayIsDefined(matched[i], 2) and isBoolean(matched[i][2]) and matched[i][2], false, secrets));
			}
		} else {
			total = val(ormExecuteQuery("SELECT COUNT(e.ErrorLogId) FROM ErrorLog e WHERE " & where, hqlParams, true));
			rows = ormExecuteQuery("SELECT e, a.IsBot FROM ErrorLog e LEFT JOIN e.AnonymousUserRef a WHERE " & where & " ORDER BY e.Date DESC, e.ErrorLogId DESC", hqlParams, false, { offset: (paging.page - 1) * paging.perPage, maxresults: paging.perPage });
			for (row in rows) {
				arrayAppend(items, errorStruct(row[1], arrayIsDefined(row, 2) and isBoolean(row[2]) and row[2], false, secrets));
			}
		}
		arguments.response.body = { "data": items, "paging": { "page": javaCast("int", paging.page), "perPage": javaCast("int", paging.perPage), "total": javaCast("int", total), "hasMore": javaCast("boolean", paging.page * paging.perPage lt total) } };
		if (capped) {
			arguments.response.body.paging["searched"] = javaCast("int", variables.errorSearchMost);
			arguments.response.body.paging["note"] = "q looked at the newest " & variables.errorSearchMost & " errors with these words. Add since or until to look further back.";
		}
		return arguments.response;
	}

	/**
	 * @hint GET /status (2026-12-22, multi-site management step 2): one site's health for the status page that watches every site.
	 */
	public struct function routeStatus(required struct response, required struct params, required struct query) output="false" {
		var stamp = {};
		var latest = [];
		var since = dateAdd("d", -1, now());
		var errors24 = 0;
		var secrets = knownSecrets();
		var engine = { "name": "", "version": "" };
		var memory = { "serverUsedMB": javaCast("null", ""), "serverMaxMB": javaCast("null", ""), "siteStartMB": javaCast("null", ""), "siteStartedAt": "" };
		var runtime = "";
		var startError = { "time": "", "error": "" };
		var startText = "";
		try { stamp = createObject("component", application.modelsComponentPath & ".services.BuildStamps").init().getCurrent(); } catch (any e) { stamp = {}; }
		try {
			if (structKeyExists(server, "lucee")) {
				engine = { "name": "Lucee", "version": toString(server.lucee.version) };
			} else {
				engine = { "name": toString(server.coldfusion.productName), "version": toString(server.coldfusion.productVersion) };
			}
		} catch (any e) {}
		try {
			errors24 = val(ormExecuteQuery("SELECT COUNT(e.ErrorLogId) FROM ErrorLog e WHERE e.Date >= :since", { since: since }, true));
			latest = ormExecuteQuery("FROM ErrorLog e ORDER BY e.Date DESC, e.ErrorLogId DESC", {}, false, { maxresults: 1 });
		} catch (any e) {}
		// The Java heap is shared by every site on the server, so the server's figures are exact and the site's is an estimate:
		// what the heap grew by while this site built its components when it started (Application.cfc buildServices).
		try {
			runtime = createObject("java", "java.lang.Runtime").getRuntime();
			memory.serverUsedMB = javaCast("int", int((runtime.totalMemory() - runtime.freeMemory()) / 1048576));
			memory.serverMaxMB = javaCast("int", int(runtime.maxMemory() / 1048576));
		} catch (any e) {}
		// structKeyExists, not ?: : Adobe ColdFusion's ?: takes a stored 0 for "not there" (msTest, 2026-12-22).
		if (structKeyExists(application, "galaxieStartMemory") and isStruct(application.galaxieStartMemory) and structKeyExists(application.galaxieStartMemory, "mb") and isNumeric(application.galaxieStartMemory.mb)) {
			memory.siteStartMB = javaCast("int", application.galaxieStartMemory.mb);
			memory.siteStartedAt = isoDate(application.galaxieStartMemory.at, true);
		}
		try {
			if (fileExists(application.rootDirectoryPath & "cache/lastStartupError.txt")) {
				startText = fileRead(application.rootDirectoryPath & "cache/lastStartupError.txt");
				startError = { "time": listFirst(startText, chr(10)), "error": trim(replaceNoCase(listGetAt(startText & chr(10) & " ", 2, chr(10)), "Error ", "")) };
			}
		} catch (any e) {}
		arguments.response.body = { "data": {
			"blog": blogInfo(),
			"time": isoDate(now(), true),
			"galaxie": { "version": toString(application.blog.getVersion()), "versionName": toString(application.blog.getVersionName()), "databaseVersion": toString(application.dbBlogVersion ?: "") },
			"build": structIsEmpty(stamp) ? {} : { "build": stamp.build, "package": stamp.package, "commit": stamp.commit },
			"engine": engine,
			"errors": {
				"last24Hours": javaCast("int", errors24),
				"latest": arrayLen(latest) ? { "time": isNull(latest[1].getDate()) ? "" : isoDate(latest[1].getDate(), true), "type": left(redactSecrets(toString(latest[1].getErrorType() ?: ""), secrets), 200), "message": left(redactSecrets(toString(latest[1].getErrorMessage() ?: ""), secrets), 300) } : {}
			},
			"lastStartupError": startError,
			"memory": memory
		} };
		return arguments.response;
	}

	private any function siteKeys() output="false" {
		return createObject("component", application.modelsComponentPath & ".services.SiteKeys").init();
	}

	public struct function routeKeys(required struct response, required struct params, required struct query) output="false" hint="2026-12-24, the Sites window's keys table." {
		var tested = {};
		var state = {};
		if (queryValue(arguments.query, "test") eq "1") {
			cfsetting(requestTimeout = 300);
			tested = siteKeys().testAll();
		}
		state = siteKeys().getState();
		if (not structIsEmpty(tested)) {
			state["tested"] = tested;
		}
		arguments.response.body = { "data": state };
		return arguments.response;
	}

	public struct function routeKeyReplace(required struct response, required struct params, required struct query) output="false" hint="2026-12-24: the new key is never logged or sent back." {
		var keys = siteKeys();
		var actor = arguments.params.actor;
		var item = keys.findKey(arguments.params.alias);
		var done = {};
		arguments.response.audit = { "target": left("key " & arguments.params.alias, 100) };
		if (not keys.acceptsChanges()) {
			return problem(arguments.response, 403, "key_changes_off", "This site doesn't let other sites change its keys. To allow it, put acceptKeyChanges=yes under [sites] in its config/galaxie.ini.cfm.");
		}
		if (not listFindNoCase(actor.roles ?: "", "Administrator") or not listFindNoCase(actor.capabilities ?: "", "EditServerSetting")) {
			return problem(arguments.response, 403, "not_allowed", "The Keys token has to work as an Administrator of this site who may change its server settings.");
		}
		cfsetting(requestTimeout = 120);
		try {
			done = keys.replaceKey(arguments.params.alias, bodyValue(arguments.params.body, "newKey"), "the token " & left(toString(arguments.params.token.name ?: ""), 100));
		} catch (any keyError) {
			// Not the message: it could hold the key.
			return problem(arguments.response, 500, "server_error", "The key couldn't be replaced. See that site's error log.");
		}
		arguments.response.audit["summary"] = (structIsEmpty(item) ? "" : item.label & ": ") & done.message;
		if (not done.success) {
			return problem(arguments.response, 422, done.result eq "kept" ? "key_kept" : "bad_key", done.message);
		}
		arguments.response.body = { "data": { "key": arguments.params.alias, "result": done.result, "message": done.message } };
		return arguments.response;
	}

	public struct function routeError(required struct response, required struct params, required struct query) output="false" {
		var row = entityLoadByPK("ErrorLog", javaCast("int", val(arguments.params.alias)));
		var visitor = "";
		if (isNull(row)) {
			return problem(arguments.response, 404, "not_found", "There's no such error in the log.");
		}
		visitor = row.getAnonymousUserRef();
		arguments.response.body = { "data": errorStruct(row, not isNull(visitor) and isBoolean(visitor.getIsBot() ?: "") and visitor.getIsBot(), true, knownSecrets()) };
		return arguments.response;
	}

	private struct function errorStruct(required any row, required boolean bot, required boolean whole, array secrets = []) output="false" {
		var out = {
			"id": javaCast("int", arguments.row.getErrorLogId()),
			"time": isNull(arguments.row.getDate()) ? "" : isoDate(arguments.row.getDate(), true),
			"type": redactSecrets(toString(arguments.row.getErrorType() ?: ""), arguments.secrets),
			"message": redactSecrets(toString(arguments.row.getErrorMessage() ?: ""), arguments.secrets),
			"url": redactSecrets(toString(arguments.row.getErrorURL() ?: ""), arguments.secrets),
			"count": javaCast("int", val(arguments.row.getNumErrors() ?: 1)),
			"resolved": javaCast("boolean", isBoolean(arguments.row.getResolved() ?: "") and arguments.row.getResolved()),
			"fromBot": javaCast("boolean", arguments.bot),
			"template": redactSecrets(toString(arguments.row.getErrorTemplate() ?: ""), arguments.secrets),
			"line": toString(arguments.row.getErrorLine() ?: "")
		};
		if (arguments.whole) {
			out["detail"] = redactSecrets(toString(arguments.row.getErrorDetail() ?: ""), arguments.secrets);
			out["event"] = redactSecrets(toString(arguments.row.getErrorEvent() ?: ""), arguments.secrets);
			// Redacted first, then cut, so a secret is never cut in half and left partly readable.
			out["stackTrace"] = left(redactSecrets(toString(arguments.row.getStacktrace() ?: ""), arguments.secrets), 20000);
			out["resolutionNotes"] = redactSecrets(toString(arguments.row.getResolutionNotes() ?: ""), arguments.secrets);
		} else {
			out["detail"] = left(redactSecrets(toString(arguments.row.getErrorDetail() ?: ""), arguments.secrets), 300);
		}
		return out;
	}

	public string function redactSecrets(required string text, array secrets = []) output="false" hint="The text with passwords, keys, tokens, session and cookie values replaced by [redacted]: first the blog's own saved secrets wherever they appear, then anything that looks like one (name=value pairs with a secret-like name, Authorization and Cookie headers, user:password@ in addresses, and well-known key and token shapes). Errs on taking out too much." {
		var out = arguments.text;
		var secret = "";
		var pattern = "";
		if (not len(out)) {
			return out;
		}
		for (secret in arguments.secrets) {
			if (find(secret, out)) {
				out = replace(out, secret, "[redacted]", "all");
			}
		}
		for (pattern in redactPatterns()) {
			out = pattern.regex.matcher(javaCast("string", out)).replaceAll(pattern.put);
		}
		return out;
	}

	private array function redactPatterns() output="false" hint="The patterns redactSecrets uses, compiled once (java.util.regex, so they work the same on ColdFusion and Lucee)." {
		var compile = "";
		var names = "";
		var list = [];
		var item = "";
		if (structKeyExists(variables, "redactPatternCache")) {
			return variables.redactPatternCache;
		}
		// Names whose value is a secret: password, pwd, passphrase, secret, token, api key, access key, private key,
		// client secret, signature, credential, authorization, session id, jsessionid, cfid, cftoken, csrf, cookie.
		// "auth" alone too, but not author.
		names = "[A-Za-z0-9_.\-\[\]]*(?:passw(?:or)?d|pwd|passphrase|secret|token|api[_\-]?key|access[_\-]?key|private[_\-]?key|license[_\-]?key|encryption[_\-]?(?:key|phrase)|signature|credential|authorization|auth(?!or)|session[_\-]?id|jsessionid|cfid|cftoken|csrf|cookie)[A-Za-z0-9_.\-\[\]]*";
		list = [
			// Cookie and Set-Cookie headers: the whole value.
			{ find: "(?i)\b((?:set-)?cookie)(\s*[:=]\s*)[^\r\n]+", put: "$1$2[redacted]" },
			// Authorization: Bearer xyz, Basic xyz.
			{ find: "(?i)\b(bearer|basic)\s+[A-Za-z0-9._~+/=\-]{8,}", put: "$1 [redacted]" },
			// name=value, name: value, "name": "value", name = 'value' (URLs, forms, JSON, SQL, dumps).
			{ find: "(?i)(?<![A-Za-z0-9])(" & names & ")(?<!\.cfc|\.cfm|\.cfml|\.java|\.js|\.bx|\.bxs|\.bxm)([""']?\s*(?:=|:)\s*)(""[^""]*""|'[^']*'|[^\s&;,""'<>(){}\[\]]+)", put: "$1$2[redacted]" },
			// user:password@host in an address.
			{ find: "(?i)(\b[a-z][a-z0-9+.\-]*://[^/\s:@]+:)[^@\s/]+@", put: "$1[redacted]@" },
			// Key and token shapes: Galaxie API tokens, Stripe, GitHub, Slack, AWS, Google, Facebook, Anthropic and
			// OpenAI style keys, and JSON web tokens.
			{ find: "\bglx_[A-Za-z0-9_\-]+", put: "[redacted]" },
			{ find: "\b(?:sk|rk|pk)_(?:live|test)_[A-Za-z0-9]+", put: "[redacted]" },
			{ find: "\bwhsec_[A-Za-z0-9]+", put: "[redacted]" },
			{ find: "\bgh[pousr]_[A-Za-z0-9]{20,}", put: "[redacted]" },
			{ find: "\bxox[abposr]-[A-Za-z0-9\-]+", put: "[redacted]" },
			{ find: "\b(?:AKIA|ASIA)[0-9A-Z]{16}\b", put: "[redacted]" },
			{ find: "\bAIza[0-9A-Za-z_\-]{30,}", put: "[redacted]" },
			{ find: "\bEAA[A-Za-z0-9]{30,}", put: "[redacted]" },
			{ find: "\bsk-[A-Za-z0-9_\-]{16,}", put: "[redacted]" },
			{ find: "\beyJ[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]+", put: "[redacted]" },
			// Long random-looking strings: 32 or more hex digits, or 40 or more letters and digits with at least 4 digits.
			{ find: "\b[0-9A-Fa-f]{32,}\b", put: "[redacted]" },
			{ find: "(?<![A-Za-z0-9_\-])(?=(?:[A-Za-z_\-]*[0-9]){4})(?=[0-9_\-]*[A-Za-z])[A-Za-z0-9_\-]{40,}(?![A-Za-z0-9_\-])", put: "[redacted]" }
		];
		compile = createObject("java", "java.util.regex.Pattern");
		for (item in list) {
			item.regex = compile.compile(item.find);
		}
		variables.redactPatternCache = list;
		return list;
	}

	public void function forgetKnownSecrets() output="false" hint="After a key is replaced (SiteKeys.cfc, 2026-12-24): the list of secrets to take out of the error log is read again, with the new key, not up to 5 minutes later." {
		structDelete(variables, "knownSecretsCache");
	}

	private array function knownSecrets() output="false" hint="The blog's own saved secrets in plain text (the database and mail passwords, the encryption phrase, map, Disqus and Stripe keys, webhook, sign-in and plugin secrets), longest first, so redactSecrets takes them out wherever they appear. Kept for 5 minutes." {
		var found = {};
		var list = [];
		var row = "";
		var source = "";
		var i = 0;
		var sources = [
			"SELECT b.BlogDsnPassword, b.BlogMailServerPassword, b.ServiceKeyEncryptionPhrase FROM Blog b",
			"SELECT o.AddThisApiKey, o.BingMapsApiKey, o.AzureMapsApiKey, o.DisqusApiKey, o.DisqusApiSecret, o.DisqusAuthTokenKey FROM BlogOption o",
			"SELECT p.StripeTestSecretKey, p.StripeTestWebhookSecret, p.StripeLiveSecretKey, p.StripeLiveWebhookSecret FROM PaymentSetting p",
			"SELECT w.Secret, w.Secret FROM Webhook w",
			"SELECT s.SettingValue, s.SettingValue FROM PluginSetting s WHERE s.SettingValue LIKE 'enc1:%'"
		];
		if (structKeyExists(variables, "knownSecretsCache") and dateDiff("s", variables.knownSecretsCache.at, now()) lt 300) {
			return variables.knownSecretsCache.list;
		}
		for (source in sources) {
			try {
				for (row in ormExecuteQuery(source)) {
					for (i = 1; i lte arrayLen(row); i++) {
						if (arrayIsDefined(row, i) and isSimpleValue(row[i])) {
							addKnownSecret(found, toString(row[i]));
						}
					}
				}
			} catch (any secretsError) {
				// A table this blog doesn't have yet: nothing to add from it.
			}
		}
		// Sign-in settings (directory passwords, client secrets) are plain SQL, not ORM.
		try {
			row = queryExecute("SELECT SettingValue FROM SignInSetting WHERE SettingValue LIKE 'enc1:%'", {}, { datasource: application.dsn });
			cfloop(query = "row") {
				addKnownSecret(found, toString(row.SettingValue));
			}
		} catch (any signInSecretsError) {
		}
		list = structKeyArray(found);
		arraySort(list, function(a, b) { return len(arguments.b) - len(arguments.a); });
		variables.knownSecretsCache = { at: now(), list: list };
		return list;
	}

	private void function addKnownSecret(required struct found, required string value) output="false" hint="Adds a saved secret, its decrypted value when it is stored encrypted (enc1:), and the value as it looks in an address." {
		var plain = trim(arguments.value);
		if (left(plain, 5) eq "enc1:") {
			// The stored (encrypted) text is a secret of its own too.
			if (len(plain) gte 6) {
				arguments.found[plain] = true;
			}
			try {
				plain = trim(application.signIn.decryptText(plain));
			} catch (any decryptError) {
				plain = "";
			}
		}
		// Short values (a 4-letter word) would take out too much of an ordinary message.
		if (len(plain) gte 6) {
			arguments.found[plain] = true;
			if (urlEncodedFormat(plain) neq plain) {
				arguments.found[urlEncodedFormat(plain)] = true;
			}
		}
	}

	public struct function routeVisitors(required struct response, required struct params, required struct query) output="false" {
		var paging = pagingFrom(arguments.query);
		var range = timeRange(arguments.query);
		var whole = listFindNoCase(arguments.params.token.scopes ?: "", "visitors:ip") gt 0;
		var where = "v.BlogRef.BlogId = :blogId";
		var hqlParams = { blogId: javaCast("int", blogId()) };
		var bot = lCase(trim(queryValue(arguments.query, "bot")));
		var postWanted = trim(queryValue(arguments.query, "post"));
		var ip = trim(queryValue(arguments.query, "ip"));
		var visitor = trim(queryValue(arguments.query, "visitor"));
		// Where visitors are (2026-12-16, the Visitor locations plugin): the country with visitors, the region, city and coordinates
		// with visitors:ip too, since with the whole address they say more. Only while a plugin provides locations.
		var geoOn = application.blog.plugins.hasGeo();
		var country = uCase(trim(queryValue(arguments.query, "country")));
		var place = {};
		// The visitor log keeps the blog's clock; since and until are on the server's.
		var offset = dateDiff("s", now(), application.blog.blogNow());
		var total = 0;
		var rows = [];
		var items = [];
		var row = "";
		if (len(range.message)) {
			return problem(arguments.response, 400, "bad_request", range.message);
		}
		if (isDate(range.since)) {
			where &= " AND v.Date >= :since";
			hqlParams.since = dateAdd("s", offset, range.since);
		}
		if (isDate(range.until)) {
			where &= " AND v.Date <= :until";
			hqlParams.until = dateAdd("s", offset, range.until);
		}
		if (len(bot)) {
			if (not isBoolean(bot)) {
				return problem(arguments.response, 400, "bad_request", "bot is true or false.");
			}
			where &= bot ? " AND a.IsBot = :yes" : " AND (a.IsBot IS NULL OR a.IsBot = :no)";
			hqlParams[bot ? "yes" : "no"] = javaCast("boolean", bot);
		}
		if (len(postWanted)) {
			if (postWanted eq "home") {
				where &= " AND v.VisitingHomePage = :yes";
				hqlParams.yes = javaCast("boolean", true);
			} else if (reFind("^[0-9]{1,9}$", postWanted)) {
				where &= " AND p.PostId = :postId";
				hqlParams.postId = javaCast("int", postWanted);
			} else if (reFind("^[A-Za-z0-9_-]{1,100}$", postWanted)) {
				where &= " AND p.PostAlias = :alias";
				hqlParams.alias = postWanted;
			} else {
				return problem(arguments.response, 400, "bad_request", "post is an id, an alias or home.");
			}
		}
		if (len(ip)) {
			// Searching by address would show hidden addresses one guess at a time, so it needs the whole-address part.
			if (not whole) {
				return problem(arguments.response, 403, "not_allowed", "Searching by IP address needs the visitors:ip part. The blog's owner can add it in the Integrations window.");
			}
			if (not reFind("^[0-9A-Fa-f.:]{2,45}$", ip)) {
				return problem(arguments.response, 400, "bad_request", "ip is an IP address or the start of one.");
			}
			where &= " AND i.IpAddressString LIKE :ip";
			// A whole IPv4 address matches only itself; anything shorter is the start of one.
			hqlParams.ip = (listLen(ip, ".") eq 4 and right(ip, 1) neq ".") ? ip : ip & "%";
		}
		if (len(country)) {
			if (not reFind("^[A-Z]{2}$", country)) {
				return problem(arguments.response, 400, "bad_request", "country is a two-letter country code, eg. DE.");
			}
			where &= " AND i.CountryCode = :countryCode";
			hqlParams.countryCode = country;
		}
		if (len(visitor)) {
			if (not reFind("^[0-9]{1,9}$", visitor)) {
				return problem(arguments.response, 400, "bad_request", "visitor is the visitor id from an earlier answer.");
			}
			where &= " AND a.AnonymousUserId = :visitorId";
			hqlParams.visitorId = javaCast("int", visitor);
		}
		local.from = " FROM VisitorLog v LEFT JOIN v.AnonymousUserRef a LEFT JOIN a.IpAddressRef i LEFT JOIN a.HttpUserAgentRef ua LEFT JOIN v.PostRef p LEFT JOIN v.HttpReferrerRef r WHERE " & where;
		total = val(ormExecuteQuery("SELECT COUNT(v.VisitorLogId)" & local.from, hqlParams, true));
		rows = ormExecuteQuery("SELECT v.VisitorLogId, v.Date, v.VisitingHomePage, p.PostId, p.Title, p.PostAlias, p.IsPage, r.HttpReferrerUrl, a.AnonymousUserId, a.IsBot, i.IpAddressString, ua.HttpUserAgentString, i.CountryCode, i.Country, i.Region, i.City, i.Latitude, i.Longitude" & local.from & " ORDER BY v.Date DESC, v.VisitorLogId DESC",
			hqlParams, false, { offset: (paging.page - 1) * paging.perPage, maxresults: paging.perPage });
		for (row in rows) {
			place = {};
			if (geoOn and arrayIsDefined(row, 13) and len(toString(row[13]))) {
				place = { "code": toString(row[13]), "name": arrayIsDefined(row, 14) ? toString(row[14]) : "" };
				if (whole) {
					place["region"] = arrayIsDefined(row, 15) ? toString(row[15]) : "";
					place["city"] = arrayIsDefined(row, 16) ? toString(row[16]) : "";
					if (arrayIsDefined(row, 17) and len(toString(row[17]))) {
						place["latitude"] = val(row[17]);
						place["longitude"] = arrayIsDefined(row, 18) ? val(row[18]) : javaCast("null", "");
					}
				}
			}
			arrayAppend(items, {
				"location": structIsEmpty(place) ? javaCast("null", "") : place,
				"id": javaCast("int", row[1]),
				"time": arrayIsDefined(row, 2) ? isoDate(row[2], false) : "",
				"page": arrayIsDefined(row, 4) ? { "id": javaCast("int", row[4]), "title": arrayIsDefined(row, 5) ? toString(row[5]) : "", "alias": arrayIsDefined(row, 6) ? toString(row[6]) : "", "type": (arrayIsDefined(row, 7) and isBoolean(row[7]) and row[7]) ? "page" : "post" }
					: ((arrayIsDefined(row, 3) and isBoolean(row[3]) and row[3]) ? { "home": true } : {}),
				"referrer": arrayIsDefined(row, 8) ? toString(row[8]) : "",
				"visitor": arrayIsDefined(row, 9) ? javaCast("int", row[9]) : javaCast("null", ""),
				"bot": javaCast("boolean", arrayIsDefined(row, 10) and isBoolean(row[10]) and row[10]),
				"ip": arrayIsDefined(row, 11) ? (whole ? toString(row[11]) : maskIp(toString(row[11]))) : "",
				"browser": arrayIsDefined(row, 12) ? toString(row[12]) : ""
			});
		}
		arguments.response.body = { "data": items, "paging": { "page": paging.page, "perPage": paging.perPage, "total": total, "hasMore": javaCast("boolean", paging.page * paging.perPage lt total) } };
		// The credit the location data needs where it's shown (DB-IP Lite, CC BY 4.0).
		if (geoOn and not structIsEmpty(application.blog.plugins.geoCredit())) {
			arguments.response.body["meta"] = { "attribution": application.blog.plugins.geoCredit() };
		}
		return arguments.response;
	}

	private string function maskIp(required string ip) output="false" hint="An IP address with its last part hidden: 203.0.113.x, or the first four groups of an IPv6 address and ::x." {
		if (find(":", arguments.ip)) {
			return listToArray(arguments.ip, ":").len() ? arrayToList(arraySlice(listToArray(arguments.ip, ":"), 1, min(4, listLen(arguments.ip, ":"))), ":") & "::x" : "";
		}
		if (listLen(arguments.ip, ".") eq 4) {
			return listDeleteAt(arguments.ip, 4, ".") & ".x";
		}
		return len(arguments.ip) ? "x" : "";
	}

	private struct function timeRange(required struct query) output="false" hint="since and until from the query, on the server's clock: { since, until, message (empty when good) }." {
		var out = { since: "", until: "", message: "" };
		var text = trim(queryValue(arguments.query, "since"));
		if (len(text)) {
			out.since = parseSince(text);
			if (not isDate(out.since)) {
				out.message = "Send since as an ISO 8601 time (2026-12-01T08:00:00Z) or a date (2026-12-01).";
				return out;
			}
		}
		text = trim(queryValue(arguments.query, "until"));
		if (len(text)) {
			// A date alone means up to the end of that day.
			out.until = reFind("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", text) ? parseSince(text & "T23:59:59Z") : parseSince(text);
			if (not isDate(out.until)) {
				out.message = "Send until as an ISO 8601 time or a date.";
			}
		}
		return out;
	}

	private numeric function statsDays(required struct query) output="false" hint="The days asked for, 30 when none, 0 when it isn't 1 to 365." {
		var value = trim(queryValue(arguments.query, "days"));
		if (not len(value)) {
			return 30;
		}
		return (reFind("^[0-9]{1,3}$", value) and int(value) ge 1 and int(value) le 365) ? int(value) : 0;
	}

	public struct function routeTermCreate(required struct response, required struct params, required struct query) output="false" {
		var kind = reFindNoCase("^/categories", arguments.params.path ?: "") ? "category" : "tag";
		return organized(arguments.response, application.blog.organizing.createTerm(actor = arguments.params.actor, kind = kind, name = bodyValue(arguments.params.body, "name"), description = bodyValue(arguments.params.body, "description")));
	}

	public struct function routeTermUpdate(required struct response, required struct params, required struct query) output="false" {
		var kind = reFindNoCase("^/categories", arguments.params.path ?: "") ? "category" : "tag";
		return organized(arguments.response, application.blog.organizing.updateTerm(actor = arguments.params.actor, kind = kind, id = val(arguments.params.alias), changes = sentOf(arguments.params.body, "name,description")));
	}

	public struct function routePostTerms(required struct response, required struct params, required struct query) output="false" {
		var body = arguments.params.body;
		var terms = {};
		if (structKeyExists(body, "tags") and not listFindNoCase(arguments.params.token.scopes, "tags:write")) {
			return problem(arguments.response, 403, "not_allowed", "Setting tags needs tags:write too. The blog's owner can change that in the Integrations window.");
		}
		if (arrayLen(listValues(body, "categories")) gt 50 or arrayLen(listValues(body, "tags")) gt 50) {
			return problem(arguments.response, 400, "bad_request", "Up to 50 categories and 50 tags.");
		}
		terms = termIds(body);
		if (len(terms.message)) {
			return problem(arguments.response, 400, "unknown_term", terms.message);
		}
		return organized(arguments.response, application.blog.organizing.setPostTerms(actor = arguments.params.actor, postId = val(arguments.params.alias),
			setCategories = structKeyExists(body, "categories"), categoryIds = terms.categoryIds, setTags = structKeyExists(body, "tags"), tagIds = terms.tagIds));
	}

	public struct function routeCollections(required struct response, required struct params, required struct query) output="false" {
		arguments.response.body = { "data": application.blog.organizing.listCollections(all = listFindNoCase(arguments.params.token.scopes ?: "", "collections:write") gt 0) };
		return arguments.response;
	}

	public struct function routeCollection(required struct response, required struct params, required struct query) output="false" {
		var item = application.blog.organizing.getCollection(val(arguments.params.alias));
		if (structIsEmpty(item) or (not item.shown and not listFindNoCase(arguments.params.token.scopes ?: "", "collections:write"))) {
			return problem(arguments.response, 404, "not_found", "There's no such collection.");
		}
		arguments.response.body = { "data": item };
		return arguments.response;
	}

	public struct function routeCollectionCreate(required struct response, required struct params, required struct query) output="false" {
		return organized(arguments.response, application.blog.organizing.createCollection(actor = arguments.params.actor, title = bodyValue(arguments.params.body, "title"), description = bodyValue(arguments.params.body, "description")));
	}

	public struct function routeCollectionUpdate(required struct response, required struct params, required struct query) output="false" {
		return organized(arguments.response, application.blog.organizing.updateCollection(actor = arguments.params.actor, id = val(arguments.params.alias), changes = sentOf(arguments.params.body, "title,description")));
	}

	public struct function routeCollectionPagesAdd(required struct response, required struct params, required struct query) output="false" {
		return organized(arguments.response, application.blog.organizing.addCollectionPages(actor = arguments.params.actor, id = val(arguments.params.alias), pageIds = listValues(arguments.params.body, "pages")));
	}

	public struct function routeCollectionPagesRemove(required struct response, required struct params, required struct query) output="false" {
		return organized(arguments.response, application.blog.organizing.removeCollectionPages(actor = arguments.params.actor, id = val(arguments.params.alias), pageIds = listValues(arguments.params.body, "pages")));
	}

	public struct function routeCollectionOrder(required struct response, required struct params, required struct query) output="false" {
		return organized(arguments.response, application.blog.organizing.orderCollection(actor = arguments.params.actor, id = val(arguments.params.alias), pageIds = listValues(arguments.params.body, "pages")));
	}

	public struct function routeHome(required struct response, required struct params, required struct query) output="false" {
		var paging = pagingFrom(arguments.query);
		arguments.response.body = { "data": application.blog.organizing.getHome(paging.perPage) };
		return arguments.response;
	}

	public struct function routeHomeOrder(required struct response, required struct params, required struct query) output="false" {
		return organized(arguments.response, application.blog.organizing.orderHome(actor = arguments.params.actor, postIds = listValues(arguments.params.body, "posts")));
	}

	private struct function organized(required struct response, required struct result) output="false" hint="An Organizing.cfc answer as the API's, logged with its undo." {
		if (len(arguments.result.code)) {
			problem(arguments.response, arguments.result.status, arguments.result.code, arguments.result.message);
			arguments.response.audit = { target: arguments.result.target, summary: "Not changed: " & arguments.result.message };
			return arguments.response;
		}
		arguments.response.status = arguments.result.status;
		arguments.response.body = { "data": arguments.result.data };
		arguments.response.audit = { target: arguments.result.target, summary: arguments.result.summary, undo: arguments.result.undo };
		return arguments.response;
	}

	private struct function sentOf(required struct body, required string names) output="false" hint="The simple values sent among these names." {
		var out = {};
		var name = "";
		for (name in listToArray(arguments.names)) {
			if (structKeyExists(arguments.body, name) and isSimpleValue(arguments.body[name])) {
				out[name] = toString(arguments.body[name]);
			}
		}
		return out;
	}

	/**
	 * @hint Undoes an organizing change from the log, as the person who clicked Undo (the Integrations window). { success, message }.
	 */
	public struct function undoAction(required struct actor, required numeric actionId) output="false" {
		var row = entityLoadByPK("AiAction", javaCast("int", arguments.actionId));
		var result = {};
		var data = {};
		if (isNull(row) or row.getBlogRef() neq blogId() or not len(row.getUndoData() ?: "") or not isJson(row.getUndoData())) {
			return { success: false, message: "This change can't be undone." };
		}
		if (len(row.getUndoneAt() ?: "")) {
			return { success: false, message: "It was undone already, on " & row.getUndoneAt() & "." };
		}
		data = deserializeJSON(row.getUndoData());
		result = application.blog.organizing.undoChange(actor = arguments.actor, undo = data);
		if (result.success) {
			transaction {
				row.setUndoneAt(dateTimeFormat(now(), "yyyy-mm-dd HH:nn"));
				row.setUndoneByRef(javaCast("int", val(arguments.actor.userId ?: 0)));
				entitySave(row);
			}
		}
		return result;
	}

	// ********************************************************************************************
	//	Helpers: changes made with a token (2026-12-09)
	// ********************************************************************************************

	private boolean function scopeAllows(required string tokenScopes, required string routeScope) output="false" hint="Whether the token's parts cover the route's: media:write covers media too. The approval request routes (requests) take any part that may ask: publish:request, delete:request, or an organizing part; the action itself checks its own." {
		if (arguments.routeScope eq "requests") {
			return reFindNoCase("(^|,)(publish:request|delete:request|categories:write|tags:write|collections:write|order:write)(,|$)", arguments.tokenScopes) gt 0;
		}
		return listFindNoCase(arguments.tokenScopes, arguments.routeScope) or listFindNoCase(arguments.tokenScopes, arguments.routeScope & ":write");
	}

	private struct function tokenActor(required struct token) output="false" hint="The user a token works as (models/services/galaxieServiceShared.cfm actorForUser), or an empty struct when it has none, or the user is gone or inactive." {
		var rows = [];
		if (not val(arguments.token.userRef ?: 0)) {
			return {};
		}
		rows = ormExecuteQuery("SELECT u.UserName FROM Users u WHERE u.UserId = :userId AND u.Active = :active", { userId: javaCast("int", arguments.token.userRef), active: javaCast("boolean", true) });
		if (not arrayLen(rows)) {
			return {};
		}
		return application.blog.media.actorForUser(rows[1], "api", arguments.token.tokenId);
	}

	private struct function countWrite(required numeric tokenId, boolean upload=false) output="false" hint="Counts a change made with a token: { message (empty when it may go on), retryAfter }." {
		var minute = dateTimeFormat(now(), "yyyymmddHHnn");
		var today = dateFormat(now(), "yyyymmdd");
		var key = "token:" & arguments.tokenId;
		var counts = {};
		var answer = { message: "", retryAfter: 60 - second(now()) };
		lock name="galaxieApiWrites_#application.applicationName#" type="exclusive" timeout="2" throwontimeout="false" {
			if (not structKeyExists(application, "galaxieApiWrites") or application.galaxieApiWrites.day neq today) {
				application.galaxieApiWrites = { day: today, minute: minute, perMinute: {}, perDay: {}, uploads: {} };
			}
			if (application.galaxieApiWrites.minute neq minute) {
				application.galaxieApiWrites.minute = minute;
				application.galaxieApiWrites.perMinute = {};
			}
			counts = application.galaxieApiWrites;
			counts.perMinute[key] = (counts.perMinute[key] ?: 0) + 1;
			counts.perDay[key] = (counts.perDay[key] ?: 0) + 1;
			if (arguments.upload) {
				counts.uploads[key] = (counts.uploads[key] ?: 0) + 1;
			}
			if (counts.perDay[key] gt variables.writesPerDay or (arguments.upload and counts.uploads[key] gt variables.uploadsPerDay)) {
				answer.message = "This token has made all the changes it may make today. Try again tomorrow.";
				answer.retryAfter = dateDiff("s", now(), dateAdd("d", 1, createDate(year(now()), month(now()), day(now()))));
			} else if (counts.perMinute[key] gt variables.writesPerMinute) {
				answer.message = "Too many changes. Wait a minute and try again.";
			}
		}
		return answer;
	}

	private string function bodyValue(required struct body, required string name) output="false" hint="A simple value sent in the request's JSON or form fields, or empty." {
		var value = structKeyExists(arguments.body, arguments.name) and not isNull(arguments.body[arguments.name]) ? arguments.body[arguments.name] : ""; // Not ?: : Adobe CF gives the default for a JSON false too.
		return isSimpleValue(value) ? toString(value) : "";
	}

	private string function listChangeOf(required struct body, required string names) output="false" hint="Which of these names were sent, for the log: alt and caption." {
		var sent = [];
		var name = "";
		for (name in listToArray(arguments.names)) {
			if (structKeyExists(arguments.body, name)) {
				arrayAppend(sent, name);
			}
		}
		return arrayLen(sent) gt 1 ? arrayToList(arraySlice(sent, 1, arrayLen(sent) - 1), ", ") & " and " & sent[arrayLen(sent)] : arrayToList(sent);
	}

	private array function listValues(required struct body, required string name) output="false" hint="A list sent as a JSON array or a comma list, trimmed, empty items left out." {
		var value = structKeyExists(arguments.body, arguments.name) and not isNull(arguments.body[arguments.name]) ? arguments.body[arguments.name] : ""; // Not ?: : Adobe CF gives the default for a JSON false too.
		var out = [];
		var item = "";
		if (isSimpleValue(value)) {
			value = listToArray(value);
		}
		if (not isArray(value)) {
			return out;
		}
		for (item in value) {
			if (isSimpleValue(item) and len(trim(item))) {
				arrayAppend(out, trim(item));
			}
		}
		return out;
	}

	// ********************************************************************************************
	//	Changes on or off, and the log of changes (2026-12-09, the AI management design's kill switch and audit table)
	// ********************************************************************************************

	/**
	 * @hint Whether tokens may change things now. The owner turns this off in the Integrations window to stop every change made with a token at once; reading goes on.
	 */
	public boolean function writesAllowed() output="false" {
		try {
			return application.blog.plugins.getSetting("_galaxie", "apiWritesOff", "0") neq "1";
		} catch (any settingError) {
			return false;
		}
	}

	public void function setWritesAllowed(required boolean allowed) output="false" {
		application.blog.plugins.setSetting("_galaxie", "apiWritesOff", arguments.allowed ? "0" : "1");
	}

	private struct function finishWrite(required struct response, required struct token, required struct actor, required string method, required string path) output="false" hint="Keeps a change, or a refused one, in the log (AiAction), and answers. A handler puts { target, summary, authorId, beforeRevisionId, afterRevisionId } in response.audit; it is taken out here." {
		var audit = arguments.response.audit ?: {};
		var row = "";
		var refusal = (isStruct(arguments.response.body) and structKeyExists(arguments.response.body, "error") and isStruct(arguments.response.body.error)) ? arguments.response.body.error : {};
		structDelete(arguments.response, "audit");
		try {
			row = entityNew("AiAction");
			row.setBlogRef(javaCast("int", blogId()));
			row.setOccurred(now());
			row.setApiTokenRef(javaCast("int", val(arguments.token.tokenId ?: 0)));
			row.setTokenName(left(arguments.token.name ?: "", 100));
			row.setUserRef(javaCast("int", val(arguments.actor.userId ?: 0)));
			row.setAuthorRef(javaCast("int", val(audit.authorId ?: 0)));
			row.setMethod(left(arguments.method, 10));
			row.setRoute(left(arguments.path, 200));
			row.setTarget(left(audit.target ?: "", 100));
			row.setSummary(left(audit.summary ?: (refusal.message ?: ""), 500));
			row.setBeforeRevisionRef(javaCast("int", val(audit.beforeRevisionId ?: 0)));
			row.setAfterRevisionRef(javaCast("int", val(audit.afterRevisionId ?: 0)));
			row.setStatus(javaCast("int", arguments.response.status));
			row.setResult(left(arguments.response.status lt 400 ? "ok" : (refusal.code ?: "error"), 60));
			row.setIpAddress(left(clientAddress(), 60));
			// What an organizing change replaced, for the log's Undo (2026-12-10). Too long to keep: no Undo.
			row.setUndoData("");
			if (arguments.response.status lt 400 and isStruct(audit.undo ?: "") and not structIsEmpty(audit.undo)) {
				local.undoJson = serializeJSON(audit.undo);
				row.setUndoData(len(local.undoJson) lte 4000 ? local.undoJson : "");
			}
			row.setUndoneAt("");
			row.setUndoneByRef(javaCast("int", 0));
			transaction {
				entitySave(row);
			}
		} catch (any logError) {
			try {
				cflog(file="galaxieApi", type="error", text=(request.galaxieLogSite ?: "") & "The change #arguments.method# #arguments.path# by token #arguments.token.tokenId ?: 0# was not logged: #logError.message#");
			} catch (any cfcatch) {}
		}
		pruneActionsDaily();
		return arguments.response;
	}

	/**
	 * @hint The newest changes made with tokens, for the Integrations window: [{ id, when, token, user, author, method, route, target, summary, status, result, address, beforeRevisionId, afterRevisionId }].
	 */
	public array function getActions(numeric most = 50) output="false" {
		var out = [];
		var row = "";
		var names = {};
		var user = "";
		var rows = ormExecuteQuery("FROM AiAction WHERE BlogRef = :blogId ORDER BY AiActionId DESC", { blogId: javaCast("int", blogId()) }, false, { maxresults: max(1, min(200, int(arguments.most))) });
		for (user in ormExecuteQuery("FROM Users")) {
			names[user.getUserId()] = trim((user.getFirstName() ?: "") & " " & (user.getLastName() ?: ""));
			if (not len(names[user.getUserId()])) {
				names[user.getUserId()] = user.getUserName();
			}
		}
		for (row in rows) {
			arrayAppend(out, {
				"id": javaCast("int", row.getAiActionId()),
				"when": dateTimeFormat(row.getOccurred(), "yyyy-mm-dd HH:nn"),
				"token": toString(row.getTokenName()),
				"user": names[val(row.getUserRef())] ?: "",
				"author": names[val(row.getAuthorRef())] ?: "",
				"method": toString(row.getMethod()),
				"route": toString(row.getRoute()),
				"target": toString(row.getTarget()),
				"summary": toString(row.getSummary()),
				"status": javaCast("int", val(row.getStatus())),
				"result": toString(row.getResult()),
				"address": toString(row.getIpAddress()),
				"beforeRevisionId": javaCast("int", val(row.getBeforeRevisionRef())),
				"afterRevisionId": javaCast("int", val(row.getAfterRevisionRef())),
				"canUndo": javaCast("boolean", len(row.getUndoData() ?: "") gt 0 and not len(row.getUndoneAt() ?: "")),
				"undone": toString(row.getUndoneAt() ?: "")
			});
		}
		return out;
	}

	private void function pruneActionsDaily() output="false" {
		var today = dateFormat(now(), "yyyy-mm-dd");
		if ((application.galaxieApiActionsPruned ?: "") eq today) {
			return;
		}
		application.galaxieApiActionsPruned = today;
		try {
			transaction {
				ormExecuteQuery("DELETE FROM AiAction WHERE Occurred < :oldest", { oldest: dateAdd("d", -variables.keepActionsDays, now()) });
			}
		} catch (any pruneError) {}
	}

	// ********************************************************************************************
	//	Drafts (2026-12-09): models/services/Posts.cfc does the work, as the token's user, for an author the token may write for
	// ********************************************************************************************

	public struct function routeDrafts(required struct response, required struct params, required struct query) output="false" {
		var paging = pagingFrom(arguments.query);
		var kind = lCase(queryValue(arguments.query, "type"));
		var where = "p.BlogRef.BlogId = :blogId AND p.Released = :no AND (p.Remove IS NULL OR p.Remove = :no)";
		var hqlParams = { blogId: javaCast("int", blogId()), no: javaCast("boolean", false) };
		var total = 0;
		var rows = [];
		var items = [];
		var row = "";
		if (kind eq "page") {
			where &= " AND p.IsPage = :yes";
			hqlParams.yes = javaCast("boolean", true);
		} else if (kind eq "post") {
			where &= " AND (p.IsPage IS NULL OR p.IsPage = :no)";
		}
		total = val(ormExecuteQuery("SELECT COUNT(p.PostId) FROM Post p WHERE " & where, hqlParams, true));
		rows = ormExecuteQuery("FROM Post p WHERE " & where & " ORDER BY p.Date DESC, p.PostId DESC", hqlParams, false, { offset: (paging.page - 1) * paging.perPage, maxresults: paging.perPage });
		for (row in rows) {
			arrayAppend(items, draftSummary(row, false));
		}
		arguments.response.body = { "data": items, "paging": { "page": paging.page, "perPage": paging.perPage, "total": total, "hasMore": javaCast("boolean", paging.page * paging.perPage lt total) } };
		return arguments.response;
	}

	public struct function routeDraft(required struct response, required struct params, required struct query) output="false" {
		var post = loadDraft(arguments.params.alias);
		if (isNull(post)) {
			return problem(arguments.response, 404, "not_found", "There's no such draft. Released posts are at /posts and /pages.");
		}
		arguments.response.body = { "data": draftSummary(post, true) };
		return arguments.response;
	}

	public struct function routeDraftCreate(required struct response, required struct params, required struct query) output="false" {
		var body = arguments.params.body;
		var actor = arguments.params.actor;
		var title = trim(bodyValue(body, "title"));
		var description = trim(bodyValue(body, "description"));
		var kind = lCase(trim(bodyValue(body, "type")));
		var author = {};
		var terms = {};
		var started = {};
		var saved = {};
		var changes = {};
		var postId = 0;
		var pictures = {};
		if (not len(kind)) {
			kind = "post";
		}
		if (not listFind("post,page", kind)) {
			return problem(arguments.response, 400, "bad_request", "type is post or page.");
		}
		if (not len(title) or len(title) gt 125) {
			return problem(arguments.response, 400, "bad_request", "Send a title of up to 125 characters.");
		}
		if (not len(description)) {
			return problem(arguments.response, 400, "bad_request", "Send a description: a sentence or two about the post.");
		}
		author = draftAuthor(arguments.params.token, actor, bodyValue(body, "authorId"));
		if (len(author.code)) {
			return problem(arguments.response, author.status, author.code, author.message);
		}
		terms = termIds(body);
		if (len(terms.message)) {
			return problem(arguments.response, 400, "unknown_term", terms.message);
		}
		// Library pictures (2026-12-10): the cover, and <media id="N"/> in the text.
		pictures = draftPictures(body);
		if (len(pictures.message)) {
			return problem(arguments.response, 400, "unknown_media", pictures.message);
		}
		if (dryRun()) {
			if (len(application.blog.posts.getPostTitle(title))) {
				return problem(arguments.response, 409, "title_used", "Another post already has this title.");
			}
			return wouldDo(arguments.response, "Start the " & kind & " '" & title & "' as a draft, for author " & author.userId, pictures);
		}
		started = application.blog.posts.insertNewPostAs(
			actor = actor,
			postType = kind eq "page" ? "page" : "blogPost",
			datePosted = dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd"),
			timePosted = dateTimeFormat(application.blog.blogNow(), "HH:nn"),
			author = author.userId,
			title = title,
			description = description
		);
		if (not started.success) {
			if (findNoCase("Title already exists", started.errorMessage)) {
				return problem(arguments.response, 409, "title_used", "Another post already has this title.");
			}
			return problem(arguments.response, 400, "bad_request", trim(reReplace(reReplace(started.errorMessage, "</li>", ". ", "all"), "<[^>]*>", "", "all")));
		}
		postId = val(started.postId);
		// The text, categories and tags go in with a save, so they get the editor's cleaning and a revision.
		if (structKeyExists(body, "html") or len(terms.categoryIds) or len(terms.tagIds) or structKeyExists(pictures, "coverMediaId")) {
			changes = { html: structKeyExists(pictures, "html") ? pictures.html : bodyValue(body, "html"), categoryIds: terms.categoryIds, tagIds: terms.tagIds };
			if (structKeyExists(pictures, "coverMediaId")) {
				changes.coverMediaId = pictures.coverMediaId;
			}
			if (not len(trim(changes.html))) {
				changes.html = "<p></p>";
			}
			saved = application.blog.posts.saveDraftAs(actor = actor, postId = postId, changes = changes);
			if (not saved.success) {
				arguments.response.audit = { target: "post " & postId, summary: "Started the draft '" & title & "' but its text wasn't saved: " & saved.errorMessage, authorId: author.userId };
				return problem(arguments.response, 400, "bad_request", "The draft was started (id " & postId & "), but its text wasn't saved: " & saved.errorMessage);
			}
		}
		arguments.response.status = 201;
		arguments.response.headers["Location"] = routeUrl("/drafts/" & postId);
		arguments.response.body = { "data": draftSummary(loadDraft(postId), true) };
		arguments.response.audit = { target: "post " & postId, summary: "Started the draft '" & title & "'", authorId: author.userId, beforeRevisionId: 0, afterRevisionId: saved.afterRevisionId ?: 0 };
		tellAuthor(arguments.params.token, author.userId, postId, title, "started");
		return arguments.response;
	}

	public struct function routeDraftUpdate(required struct response, required struct params, required struct query) output="false" {
		var body = arguments.params.body;
		var actor = arguments.params.actor;
		var postId = reFind("^[0-9]{1,9}$", arguments.params.alias) ? int(arguments.params.alias) : 0;
		var post = entityLoadByPK("Post", javaCast("int", postId));
		var changes = {};
		var author = {};
		var terms = {};
		var saved = {};
		var pictures = {};
		if (isNull(post) or post.getBlogRef().getBlogId() neq blogId()) {
			return problem(arguments.response, 404, "not_found", "There's no such draft.");
		}
		if (structKeyExists(body, "title")) {
			changes.title = trim(bodyValue(body, "title"));
			if (not len(changes.title) or len(changes.title) gt 125) {
				return problem(arguments.response, 400, "bad_request", "A title has up to 125 characters, and can't be empty.");
			}
			if (compare(changes.title, post.getTitle()) neq 0 and len(application.blog.posts.getPostTitle(changes.title))) {
				return problem(arguments.response, 409, "title_used", "Another post already has this title.");
			}
		}
		if (structKeyExists(body, "description")) {
			changes.description = trim(bodyValue(body, "description"));
			if (not len(changes.description)) {
				return problem(arguments.response, 400, "bad_request", "A description can't be empty.");
			}
		}
		if (structKeyExists(body, "html")) {
			changes.html = bodyValue(body, "html");
		}
		pictures = draftPictures(body);
		if (len(pictures.message)) {
			return problem(arguments.response, 400, "unknown_media", pictures.message);
		}
		if (structKeyExists(pictures, "html")) {
			changes.html = pictures.html;
		}
		if (structKeyExists(pictures, "coverMediaId")) {
			changes.coverMediaId = pictures.coverMediaId;
		}
		// The byline: the author the draft has stays unless another one is asked for, and the token may write only for its authors.
		author = draftAuthor(arguments.params.token, actor, structKeyExists(body, "authorId") ? bodyValue(body, "authorId") : post.getUserRef().getUserId());
		if (len(author.code)) {
			return problem(arguments.response, author.status, author.code, author.message);
		}
		changes.authorId = author.userId;
		terms = termIds(body);
		if (len(terms.message)) {
			return problem(arguments.response, 400, "unknown_term", terms.message);
		}
		// Categories and tags are added to the ones it has.
		if (len(terms.categoryIds)) {
			changes.categoryIds = mergeIds(currentTermIds(postId, "Category"), terms.categoryIds);
		}
		if (len(terms.tagIds)) {
			changes.tagIds = mergeIds(currentTermIds(postId, "Tag"), terms.tagIds);
		}
		if (structCount(changes) eq 1 and not structKeyExists(body, "authorId")) {
			return problem(arguments.response, 400, "bad_request", "Send title, description, html, authorId, categories, tags or coverMediaId.");
		}
		if (dryRun()) {
			if (isBoolean(post.getReleased() ?: "") and post.getReleased()) {
				return problem(arguments.response, 409, "live", "This post is released, so it isn't a draft.");
			}
			if (not isNull(post.getDatePosted()) and dateCompare(post.getDatePosted(), application.blog.blogNow()) eq 1) {
				return problem(arguments.response, 409, "scheduled", "This draft is set to be released at a set time, so only the blog's owner can change it now.");
			}
			return wouldDo(arguments.response, "Change the draft's " & listChangeOf(body, "title,description,html,authorId,categories,tags,coverMediaId"), pictures);
		}
		saved = application.blog.posts.saveDraftAs(actor = actor, postId = postId, changes = changes);
		if (not saved.success) {
			arguments.response.audit = { target: "post " & postId, summary: "Not changed: " & saved.errorMessage, authorId: author.userId };
			if (listFind("live,scheduled", saved.code)) {
				return problem(arguments.response, 409, saved.code, saved.errorMessage);
			}
			return problem(arguments.response, saved.code eq "not_found" ? 404 : 400, saved.code, saved.errorMessage);
		}
		arguments.response.body = { "data": draftSummary(loadDraft(postId), true) };
		arguments.response.audit = { target: "post " & postId, summary: "Changed the draft's " & listChangeOf(body, "title,description,html,authorId,categories,tags,coverMediaId"), authorId: author.userId, beforeRevisionId: saved.beforeRevisionId, afterRevisionId: saved.afterRevisionId };
		tellAuthor(arguments.params.token, author.userId, postId, structKeyExists(changes, "title") ? changes.title : post.getTitle(), "changed");
		return arguments.response;
	}

	private any function loadDraft(required any postId) output="false" hint="The Post entity of a draft of this blog (not released, not removed), or nothing." {
		var post = "";
		if (not reFind("^[0-9]{1,9}$", arguments.postId)) {
			return;
		}
		post = entityLoadByPK("Post", javaCast("int", arguments.postId));
		if (isNull(post) or post.getBlogRef().getBlogId() neq blogId() or (isBoolean(post.getReleased() ?: "") and post.getReleased()) or (isBoolean(post.getRemove() ?: "") and post.getRemove())) {
			return;
		}
		return post;
	}

	private struct function draftSummary(required any post, required boolean withText) output="false" {
		var user = arguments.post.getUserRef();
		var out = {
			"id": javaCast("int", arguments.post.getPostId()),
			"type": (isBoolean(arguments.post.getIsPage() ?: "") and arguments.post.getIsPage()) ? "page" : "post",
			"title": toString(arguments.post.getTitle() ?: ""),
			"alias": toString(arguments.post.getPostAlias() ?: ""),
			"description": toString(arguments.post.getDescription() ?: ""),
			"author": isNull(user) ? {} : { "id": javaCast("int", user.getUserId()), "name": trim((user.getFirstName() ?: "") & " " & (user.getLastName() ?: "")) },
			"datePosted": isNull(arguments.post.getDatePosted()) ? "" : isoDate(arguments.post.getDatePosted(), false),
			// The day it was last changed (the column keeps the day only).
			"lastChanged": isNull(arguments.post.getDate()) ? "" : dateFormat(arguments.post.getDate(), "yyyy-mm-dd"),
			"scheduled": javaCast("boolean", not isNull(arguments.post.getDatePosted()) and dateCompare(arguments.post.getDatePosted(), application.blog.blogNow()) eq 1)
		};
		if (arguments.withText) {
			out["html"] = toString(arguments.post.getBody() ?: "") & (len(arguments.post.getMoreBody() ?: "") ? "<more/>" & arguments.post.getMoreBody() : "");
			out["cover"] = isNull(arguments.post.getEnclosureMedia()) ? javaCast("null", "") : application.blog.media.mediaSummary(arguments.post.getEnclosureMedia());
			out["categories"] = termsOf(out.id, "Category");
			out["tags"] = termsOf(out.id, "Tag");
		}
		return out;
	}

	private array function termsOf(required numeric postId, required string kind hint="Category or Tag") output="false" {
		var out = [];
		var row = "";
		var rows = ormExecuteQuery("SELECT t.#arguments.kind#Id, t.#arguments.kind#Name, t.#arguments.kind#Alias FROM Post#arguments.kind#Lookup l JOIN l.#arguments.kind#Ref t WHERE l.PostRef.PostId = :postId ORDER BY t.#arguments.kind#Name", { postId: javaCast("int", arguments.postId) });
		for (row in rows) {
			arrayAppend(out, { "id": javaCast("int", row[1]), "name": toString(row[2] ?: ""), "alias": toString(row[3] ?: "") });
		}
		return out;
	}

	private string function currentTermIds(required numeric postId, required string kind) output="false" {
		var ids = "";
		var term = "";
		for (term in termsOf(arguments.postId, arguments.kind)) {
			ids = listAppend(ids, term.id);
		}
		return ids;
	}

	private string function mergeIds(required string first, required string second) output="false" {
		var out = arguments.first;
		var id = "";
		for (id in listToArray(arguments.second)) {
			if (not listFind(out, id)) {
				out = listAppend(out, id);
			}
		}
		return out;
	}

	private boolean function dryRunAsked(required struct query) output="false" {
		var value = trim(queryValue(arguments.query, "dryRun"));
		return len(value) and (value eq "1" or value eq "true" or value eq "yes");
	}

	private boolean function dryRun() output="false" hint="Whether this request is a dry run." {
		return structKeyExists(request, "galaxieApiDryRun") and request.galaxieApiDryRun is true;
	}

	private struct function wouldDo(required struct response, required string summary, struct pictures = {}) output="false" hint="A draft dry run's answer: what would happen, and the text as it would be saved." {
		var data = { "dryRun": true, "wouldDo": arguments.summary };
		if (structKeyExists(arguments.pictures, "html")) {
			data["html"] = createObject("component", application.jsoupComponentPath).cleanUntrustedHtml(arguments.pictures.html);
		}
		if (structKeyExists(arguments.pictures, "coverMediaId")) {
			data["coverMediaId"] = javaCast("int", arguments.pictures.coverMediaId);
		}
		arguments.response.body = { "data": data };
		return arguments.response;
	}

	private struct function draftPictures(required struct body) output="false" hint="The library pictures a draft asks for: { message (empty, or what's wrong), coverMediaId (when sent; 0 takes it off), html (when sent, with each <media id=""N""/> made into the picture) }." {
		var out = { message: "" };
		var value = "";
		var html = "";
		var found = [];
		var tag = "";
		var mediaId = 0;
		var item = {};
		var figure = "";
		if (structKeyExists(arguments.body, "coverMediaId")) {
			value = trim(bodyValue(arguments.body, "coverMediaId"));
			if (not len(value) or value eq "0") {
				out.coverMediaId = 0;
			} else if (not reFind("^[0-9]{1,9}$", value) or not isLibraryPicture(int(value))) {
				out.message = "coverMediaId " & left(value, 20) & " isn't a picture in the library (GET /media lists them).";
				return out;
			} else {
				out.coverMediaId = int(value);
			}
		}
		if (structKeyExists(arguments.body, "html")) {
			html = bodyValue(arguments.body, "html");
			found = reMatchNoCase("<media\b[^>]*>(\s*</media>)?", html);
			for (tag in found) {
				mediaId = reReplaceNoCase(tag, "^<media\b[^>]*\bid\s*=\s*[""']?([0-9]{1,9})[""']?.*$", "\1");
				if (not reFind("^[0-9]{1,9}$", mediaId) or not isLibraryPicture(int(mediaId))) {
					out.message = "The text has " & left(tag, 40) & ", which isn't a picture in the library (GET /media lists them).";
					return out;
				}
				item = application.blog.media.getMediaItem(int(mediaId));
				figure = '<img src="' & encodeForHTMLAttribute(item.url) & '" alt="' & encodeForHTMLAttribute(item.alt) & '"'
					& (item.width ? ' width="' & int(item.width) & '"' : "") & (item.height ? ' height="' & int(item.height) & '"' : "") & '>';
				if (len(item.caption)) {
					figure = "<figure>" & figure & "<figcaption>" & encodeForHTML(item.caption) & "</figcaption></figure>";
				}
				html = replace(html, tag, figure, "one");
			}
			if (arrayLen(found)) {
				out.html = html;
			}
		}
		return out;
	}

	private boolean function isLibraryPicture(required numeric mediaId) output="false" hint="Whether this is a picture (not a video) in the library." {
		var media = entityLoadByPK("Media", javaCast("int", arguments.mediaId));
		var kind = "";
		if (isNull(media) or not len(media.getMediaUrl() ?: "")) {
			return false;
		}
		kind = isNull(media.getMediaTypeRef()) ? "" : lCase(media.getMediaTypeRef().getMediaTypeStrId() ?: "");
		return kind eq "image" or (not len(kind) and reFindNoCase("\.(jpe?g|png|gif|webp)$", media.getMediaUrl()));
	}

	private struct function termIds(required struct body) output="false" hint="The categories and tags sent, as ids: { categoryIds, tagIds, message (empty, or which ones don't exist) }." {
		var out = { categoryIds: "", tagIds: "", message: "" };
		var missing = [];
		var value = "";
		var id = 0;
		for (value in listValues(arguments.body, "categories")) {
			id = lookupId("Category", value);
			if (id) {
				out.categoryIds = listFind(out.categoryIds, id) ? out.categoryIds : listAppend(out.categoryIds, id);
			} else {
				arrayAppend(missing, "category " & left(value, 50));
			}
		}
		for (value in listValues(arguments.body, "tags")) {
			id = lookupId("Tag", value);
			if (id) {
				out.tagIds = listFind(out.tagIds, id) ? out.tagIds : listAppend(out.tagIds, id);
			} else {
				arrayAppend(missing, "tag " & left(value, 50));
			}
		}
		if (arrayLen(missing)) {
			out.message = "These don't exist: " & arrayToList(missing, ", ") & ". Use the ids or aliases from /categories and /tags.";
		}
		return out;
	}

	private void function tellAuthor(required struct token, required numeric authorId, required numeric postId, required string title, required string what hint="started or changed") output="false" hint="Emails the author whose byline a draft carries when the token wasn't made by them (2026-12-11, design: a byline is a real author's, and they hear about it). At most one email a day for one draft. Never stops the change." {
		var maker = val(arguments.token.createdByRef ?: 0) ? val(arguments.token.createdByRef) : val(arguments.token.userRef ?: 0);
		var key = blogId() & ":" & arguments.postId & ":" & arguments.authorId & ":" & dateFormat(now(), "yyyymmdd");
		var rows = [];
		var to = "";
		var name = "";
		var link = (application.blogHostUrl ?: "") & "/admin/index.cfm";
		var summary = "";
		var body = "";
		if (not val(arguments.authorId) or arguments.authorId eq maker) {
			return;
		}
		try {
			if (not structKeyExists(application, "galaxieApiAuthorTold")) {
				application.galaxieApiAuthorTold = {};
			}
			// The day's keys only: yesterday's go when the first one of today is added.
			if (structKeyExists(application.galaxieApiAuthorTold, key)) {
				return;
			}
			if (structCount(application.galaxieApiAuthorTold) gt 1000) {
				application.galaxieApiAuthorTold = {};
			}
			application.galaxieApiAuthorTold[key] = true;
			rows = ormExecuteQuery("FROM Users WHERE UserId = :userId", { userId: javaCast("int", arguments.authorId) });
			if (not arrayLen(rows) or not (isBoolean(rows[1].getActive() ?: "") and rows[1].getActive())) {
				return;
			}
			to = trim(rows[1].getEmail() ?: "");
			// No blog email address yet: Utils.mail would write a message and stop the whole request.
			if (not isValid("email", to) or not len(application.BlogDbObj.getBlogEmail())) {
				return;
			}
			name = trim((rows[1].getFirstName() ?: "") & " " & (rows[1].getLastName() ?: ""));
			summary = (len(arguments.token.name ?: "") ? arguments.token.name : "A program") & (arguments.what eq "started" ? " started a draft under your name: " : " changed a draft under your name: ") & arguments.title;
			savecontent variable="body" {
				writeOutput("<p>#encodeForHtml(len(name) ? name : rows[1].getUserName())#,</p>
<p>#encodeForHtml(summary)#</p>
<p>It's a draft on #encodeForHtml(application.BlogDbObj.getBlogTitle())#: nobody sees it, and it isn't released under your name unless you say yes. You'll get at most one of these emails a day for this draft.</p>");
			}
			body = createObject("component", application.rendererComponentPath).renderEmail(email = to, emailTitle = "A draft under your name", emailTitleLink = link, emailDesc = summary, emailBody = body, callToActionText = "Open the administration site", callToActionLink = link);
			createObject("component", application.utilsComponentPath).mail(to = to, subject = left(summary, 150), body = body, cc = "", kind = "Draft under your name");
		} catch (any mailError) {
			try {
				cflog(file="galaxieApi", type="warning", text=(request.galaxieLogSite ?: "") & "The email to author #arguments.authorId# about draft #arguments.postId# wasn't sent: #mailError.message#");
			} catch (any cfcatch) {}
		}
	}

	private struct function draftAuthor(required struct token, required struct actor, any requested = "") output="false" hint="Whose byline a draft gets: one of the authors the token may write for (its AuthorIds; empty: its own user). { userId, code, status, message }." {
		var allowed = len(arguments.token.authorIds ?: "") ? arguments.token.authorIds : toString(val(arguments.actor.userId ?: 0));
		var out = { userId: 0, code: "", status: 200, message: "" };
		var wanted = trim(toString(arguments.requested));
		if (not len(wanted)) {
			if (listLen(allowed) eq 1) {
				wanted = allowed;
			} else if (listFind(allowed, val(arguments.actor.userId ?: 0))) {
				wanted = val(arguments.actor.userId);
			} else {
				out.code = "author_required";
				out.status = 400;
				out.message = "Send authorId: this token writes for more than one author (" & allowed & ").";
				return out;
			}
		}
		if (not reFind("^[0-9]{1,9}$", wanted) or not listFind(allowed, int(wanted))) {
			out.code = "author_not_allowed";
			out.status = 403;
			out.message = "This token may not write for that author. The blog's owner chooses its authors in the Integrations window.";
			return out;
		}
		if (not arrayLen(ormExecuteQuery("SELECT u.UserId FROM Users u WHERE u.UserId = :userId AND u.Active = :active", { userId: javaCast("int", wanted), active: javaCast("boolean", true) }))) {
			out.code = "author_not_allowed";
			out.status = 403;
			out.message = "That author isn't an active user of the blog.";
			return out;
		}
		out.userId = int(wanted);
		return out;
	}

	// ********************************************************************************************
	//	Helpers: reading posts
	// ********************************************************************************************

	private array function readPosts(required struct postParams, required struct paging, required boolean showBlogPosts, required boolean showPages) output="false" hint="A page of public posts (getPost, the same as the feed), plus one more to tell whether there's a next page." {
		var offset = (arguments.paging.page - 1) * arguments.paging.perPage;
		var rows = [];
		var dropFirst = false;
		var out = [];
		var row = "";
		var terms = {};
		arguments.postParams.maxEntries = arguments.paging.perPage + 1;
		// getPost takes startRow 1 as "from the start", so an offset of exactly 1 is asked as 0 with one more row.
		if (offset eq 1) {
			arguments.postParams.startRow = 0;
			arguments.postParams.maxEntries = arguments.paging.perPage + 2;
			dropFirst = true;
		} else {
			arguments.postParams.startRow = offset;
		}
		rows = application.blog.posts.getPost(params = arguments.postParams, showPages = arguments.showPages, showBlogPosts = arguments.showBlogPosts,
			showPendingPosts = false, showRemovedPosts = false, showJsonLd = false, showPromoteAtTopOfQuery = false);
		if (dropFirst and arrayLen(rows)) {
			arrayDeleteAt(rows, 1);
		}
		terms = termsForPosts(rows);
		for (row in rows) {
			arrayAppend(out, postSummary(row, terms));
		}
		return out;
	}

	/**
	 * @hint One live post or page by its id, in the API's shape (no HTML), or an empty struct when it isn't public. For plugins (PluginContext getPost, 2026-11-23).
	 */
	public struct function getPublicPost(required numeric postId) output="false" {
		var rows = [];
		if (not val(arguments.postId)) {
			return {};
		}
		rows = application.blog.posts.getPost(params = { byEntry: int(val(arguments.postId)), shownLanguagesOnly: true }, showPages = true, showBlogPosts = true,
			showPendingPosts = false, showRemovedPosts = false, showJsonLd = false, showPromoteAtTopOfQuery = false);
		if (not arrayLen(rows)) {
			return {};
		}
		return postSummary(rows[1], termsForPosts([rows[1]]));
	}

	/**
	 * @hint A live post's or page's HTML as the feeds give it (postHtml), or an empty string when it isn't public. For plugins
	 * (PluginContext getPost(postId, true), 2026-12-13).
	 */
	public string function getPublicPostHtml(required numeric postId) output="false" {
		var rows = [];
		if (not val(arguments.postId)) {
			return "";
		}
		rows = application.blog.posts.getPost(params = { byEntry: int(val(arguments.postId)), shownLanguagesOnly: true }, showPages = true, showBlogPosts = true,
			showPendingPosts = false, showRemovedPosts = false, showJsonLd = false, showPromoteAtTopOfQuery = false);
		return arrayLen(rows) ? postHtml(rows[1]) : "";
	}

	/**
	 * @hint The newest live posts (not pages), newest first by the date they went live, in the API's shape, at most 50. For plugins (PluginContext getRecentPosts).
	 */
	public array function getRecentPublicPosts(numeric count = 10) output="false" {
		var perPage = max(1, min(50, int(val(arguments.count))));
		// By the date they went live, not the home page's order (Sort Date), 2026-12-14.
		var items = readPosts({ newestFirst: true }, { page: 1, perPage: perPage }, true, false);
		return arrayLen(items) gt perPage ? arraySlice(items, 1, perPage) : items;
	}

	private struct function readOne(required string alias, required boolean isPage) output="false" hint="One public post or page by its alias, with its HTML, or an empty struct." {
		var rows = [];
		if (not reFind("^[A-Za-z0-9_-]{1,100}$", arguments.alias)) {
			return {};
		}
		rows = application.blog.posts.getPost(params = { byAlias: arguments.alias }, showPages = arguments.isPage, showBlogPosts = not arguments.isPage,
			showPendingPosts = false, showRemovedPosts = false, showJsonLd = false, showPromoteAtTopOfQuery = false);
		if (not arrayLen(rows)) {
			return {};
		}
		return { id: rows[1]["PostId"], readAccess: toString(rows[1]["ReadAccess"] ?: ""), row: rows[1] };
	}

	private struct function oneAnswer(required struct response, required string alias, required boolean isPage) output="false" {
		var found = readOne(arguments.alias, arguments.isPage);
		var item = {};
		if (structIsEmpty(found)) {
			return problem(arguments.response, 404, "not_found", arguments.isPage ? "There's no such page." : "There's no such post.");
		}
		item = postSummary(found.row, termsForPosts([found.row]));
		item["html"] = postHtml(found.row);
		arguments.response.body = { "data": item };
		return arguments.response;
	}

	private struct function postSummary(required struct row, required struct terms) output="false" {
		var id = toString(arguments.row["PostId"]);
		var author = len(trim(arguments.row["DisplayName"] ?: "")) ? arguments.row["DisplayName"] : (arguments.row["FullName"] ?: "");
		var image = "";
		var field = "";
		for (field in ["HeroCoverImageUrl", "MediaUrl", "MediaThumbnailUrl", "MediaPath"]) {
			if (len(trim(arguments.row[field] ?: "")) and not len(image)) {
				image = wholeAddress(trim(arguments.row[field]));
			}
		}
		return {
			"id": javaCast("int", arguments.row["PostId"]),
			"alias": toString(arguments.row["PostAlias"] ?: ""),
			"title": toString(arguments.row["Title"] ?: ""),
			"description": toString(arguments.row["Description"] ?: ""),
			"url": application.blog.makeLink(arguments.row["PostId"]),
			"isPage": javaCast("boolean", isBoolean(arguments.row["IsPage"] ?: "") and arguments.row["IsPage"]),
			"published": isoDate(arguments.row["DatePosted"] ?: "", false),
			"author": { "name": toString(author) },
			"categories": arguments.terms.categories[id] ?: [],
			"tags": arguments.terms.tags[id] ?: [],
			"membersOnly": javaCast("boolean", len(trim(arguments.row["ReadAccess"] ?: "")) gt 0),
			"image": image,
			"commentsAllowed": javaCast("boolean", isBoolean(arguments.row["AllowComment"] ?: "") and arguments.row["AllowComment"])
		};
	}

	private string function postHtml(required struct row) output="false" hint="The post's HTML as the feed gives it: forms become links, 'Show only to' blocks for others go, a members-only post gives its teaser and a link." {
		var link = application.blog.makeLink(arguments.row["PostId"]);
		var body = toString(arguments.row["Body"] ?: "");
		var more = toString(arguments.row["MoreBody"] ?: "");
		var renderer = createObject("component", application.rendererComponentPath);
		var nobody = { all: false, members: false, groupIds: "" };
		if (structKeyExists(application, "webForms")) {
			body = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(body, link), arguments.row["PostId"], link);
			more = application.webForms.replacePlaceholders(more, link);
		}
		body = renderer.filterShowTo(body, nobody);
		more = renderer.filterShowTo(more, nobody);
		if (len(trim(arguments.row["ReadAccess"] ?: ""))) {
			return wholeAddresses(renderer.getTeaserHtml(body, more) & '<p><em>The rest of this post is for members: <a href="' & encodeForHtmlAttribute(link) & '">read it on the site</a>.</em></p>');
		}
		return wholeAddresses(body & (len(trim(more)) ? chr(10) & more : ""));
	}

	private struct function termsForPosts(required array rows) output="false" hint="{ categories: { postId: [...] }, tags: { postId: [...] } } for these posts, in two queries." {
		var ids = [];
		var row = "";
		var out = { categories: {}, tags: {} };
		var key = "";
		for (row in arguments.rows) {
			arrayAppend(ids, int(val(row["PostId"])));
		}
		if (not arrayLen(ids)) {
			return out;
		}
		// The ids are whole numbers read from the database, so they can go in the query as they are.
		for (row in ormExecuteQuery("SELECT new Map (Lookup.PostRef.PostId as PostId, Term.CategoryId as Id, Term.CategoryName as Name, Term.CategoryAlias as Alias)
				FROM PostCategoryLookup as Lookup JOIN Lookup.CategoryRef as Term WHERE Lookup.PostRef.PostId IN (#arrayToList(ids)#) ORDER BY Term.CategoryName")) {
			key = toString(row["PostId"]);
			if (not structKeyExists(out.categories, key)) { out.categories[key] = []; }
			arrayAppend(out.categories[key], { "id": javaCast("int", row["Id"]), "name": toString(row["Name"] ?: ""), "alias": toString(row["Alias"] ?: "") });
		}
		for (row in ormExecuteQuery("SELECT new Map (Lookup.PostRef.PostId as PostId, Term.TagId as Id, Term.TagName as Name, Term.TagAlias as Alias)
				FROM PostTagLookup as Lookup JOIN Lookup.TagRef as Term WHERE Lookup.PostRef.PostId IN (#arrayToList(ids)#) ORDER BY Term.TagName")) {
			key = toString(row["PostId"]);
			if (not structKeyExists(out.tags, key)) { out.tags[key] = []; }
			arrayAppend(out.tags[key], { "id": javaCast("int", row["Id"]), "name": toString(row["Name"] ?: ""), "alias": toString(row["Alias"] ?: "") });
		}
		return out;
	}

	private array function termList(required string kind hint="Category or Tag") output="false" hint="Every category or tag of the blog, by name, with how many released blog posts each has." {
		var counts = {};
		var row = "";
		var out = [];
		var lookup = arguments.kind eq "Category" ? "PostCategoryLookup" : "PostTagLookup";
		var refName = arguments.kind eq "Category" ? "CategoryRef" : "TagRef";
		// Not the posts of a language that isn't shown.
		var termLanguages = len(application.blog.shownLanguagesHql()) ? " AND Lookup.PostRef.PostId IN (SELECT Post.PostId FROM Post as Post WHERE 1 = 1 #application.blog.shownLanguagesHql()#)" : "";
		for (row in ormExecuteQuery("SELECT new Map (Lookup.#refName#.#arguments.kind#Id as Id, count(Lookup.PostRef) as PostCount) FROM #lookup# as Lookup
				WHERE Lookup.PostRef.Released = :yes AND Lookup.PostRef.Remove = :no AND (Lookup.PostRef.IsPage = :no OR Lookup.PostRef.IsPage IS NULL) #termLanguages#
				GROUP BY Lookup.#refName#.#arguments.kind#Id", { yes: true, no: false })) {
			counts[toString(row["Id"])] = val(row["PostCount"]);
		}
		for (row in ormExecuteQuery("SELECT new Map (Term.#arguments.kind#Id as Id, Term.#arguments.kind#Name as Name, Term.#arguments.kind#Alias as Alias) FROM #arguments.kind# as Term
				WHERE Term.BlogRef.BlogId = #int(blogId())# ORDER BY Term.#arguments.kind#Name")) {
			arrayAppend(out, {
				"id": javaCast("int", row["Id"]),
				"name": toString(row["Name"] ?: ""),
				"alias": toString(row["Alias"] ?: ""),
				"postCount": javaCast("int", counts[toString(row["Id"])] ?: 0)
			});
		}
		return out;
	}

	private numeric function lookupId(required string kind hint="Category or Tag", required string value) output="false" hint="The id of a category or tag given by its id or its alias, or 0." {
		var rows = [];
		if (reFind("^[0-9]{1,9}$", arguments.value)) {
			rows = ormExecuteQuery("SELECT Term.#arguments.kind#Id FROM #arguments.kind# as Term WHERE Term.#arguments.kind#Id = :id AND Term.BlogRef.BlogId = #int(blogId())#", { id: javaCast("int", arguments.value) });
		} else if (reFind("^[A-Za-z0-9_-]{1,100}$", arguments.value)) {
			rows = ormExecuteQuery("SELECT Term.#arguments.kind#Id FROM #arguments.kind# as Term WHERE Term.#arguments.kind#Alias = :alias AND Term.BlogRef.BlogId = #int(blogId())#", { alias: arguments.value });
		}
		return arrayLen(rows) ? int(val(rows[1])) : 0;
	}

	private struct function postStates(required array ids) output="false" hint="{ postId: { public, isPage, alias, title } } for the posts that still exist." {
		var out = {};
		var row = "";
		var clean = [];
		var id = "";
		for (id in arguments.ids) {
			if (val(id) and not arrayFind(clean, int(val(id)))) { arrayAppend(clean, int(val(id))); }
		}
		if (not arrayLen(clean)) {
			return out;
		}
		for (row in ormExecuteQuery("SELECT new Map (Post.PostId as PostId, Post.PostAlias as PostAlias, Post.Title as Title, Post.IsPage as IsPage, Post.Released as Released, Post.Remove as Remove)
				FROM Post as Post WHERE Post.PostId IN (#arrayToList(clean)#)")) {
			out[toString(row["PostId"])] = {
				public: (isBoolean(row["Released"] ?: "") and row["Released"]) and not (isBoolean(row["Remove"] ?: "") and row["Remove"])
					and not application.blog.postIsHidden(row["PostId"]),
				isPage: isBoolean(row["IsPage"] ?: "") and row["IsPage"],
				alias: toString(row["PostAlias"] ?: ""),
				title: toString(row["Title"] ?: "")
			};
		}
		return out;
	}

	// ********************************************************************************************
	//	Helpers: answers, tokens, limits
	// ********************************************************************************************

	private struct function listAnswer(required struct response, required array items, required struct paging) output="false" {
		var hasMore = arrayLen(arguments.items) gt arguments.paging.perPage;
		if (hasMore) {
			arrayDeleteAt(arguments.items, arrayLen(arguments.items));
		}
		arguments.response.body = { "data": arguments.items, "paging": { "page": javaCast("int", arguments.paging.page), "perPage": javaCast("int", arguments.paging.perPage), "hasMore": javaCast("boolean", hasMore) } };
		return arguments.response;
	}

	private array function joinArrays(required array first, required array second) output="false" hint="A new array: the first, then the second (arrayMerge is Lucee only)." {
		var out = duplicate(arguments.first);
		var item = "";
		for (item in arguments.second) {
			arrayAppend(out, duplicate(item));
		}
		return out;
	}

	private struct function problem(required struct response, required numeric status, required string code, required string message) output="false" {
		arguments.response.status = arguments.status;
		arguments.response.body = { "error": { "code": arguments.code, "message": arguments.message } };
		return arguments.response;
	}

	private struct function pagingFrom(required struct query, numeric most = variables.maxPerPage) output="false" {
		var page = queryValue(arguments.query, "page");
		var perPage = queryValue(arguments.query, "perPage");
		return {
			page: reFind("^[0-9]{1,6}$", page) ? min(max(int(page), 1), 100000) : 1,
			perPage: reFind("^[0-9]{1,4}$", perPage) ? min(max(int(perPage), 1), arguments.most) : variables.defaultPerPage
		};
	}

	private string function queryValue(required struct query, required string name) output="false" {
		var key = "";
		for (key in arguments.query) {
			if (key eq arguments.name and isSimpleValue(arguments.query[key])) {
				return trim(arguments.query[key]);
			}
		}
		return "";
	}

	private string function headerValue(required struct headers, required string name) output="false" {
		var key = "";
		for (key in arguments.headers) {
			if (key eq arguments.name and isSimpleValue(arguments.headers[key])) {
				return trim(arguments.headers[key]);
			}
		}
		return "";
	}

	private string function normalizePath(required string path) output="false" {
		var clean = reReplace(trim(arguments.path), "/+$", "");
		return len(clean) ? (left(clean, 1) eq "/" ? clean : "/" & clean) : "/";
	}

	private struct function findRoute(required string path, string method="GET") output="false" hint="{ handler, scope, method, params } for the path and method; { allow } when the path is there but not for this method; or an empty struct." {
		var route = "";
		var pattern = "";
		var found = [];
		var routeMethod = "";
		var allow = "";
		// A plugin's own routes (2026-11-23): /plugins/<its folder name>, and whatever comes after is the plugin's to read.
		if (reFind("^/plugins/[A-Za-z][A-Za-z0-9_-]{0,49}(/.*)?$", arguments.path)) {
			// A plugin's routes only read.
			if (arguments.method neq "GET") {
				return { allow: "GET" };
			}
			return { handler: "routePlugin", scope: "", method: "GET", params: { plugin: listGetAt(arguments.path, 2, "/"), rest: reReplace(arguments.path, "^/plugins/[^/]+", "") } };
		}
		for (route in getRoutes()) {
			// {alias} matches one part of the address made of letters, digits, dashes and underscores.
			pattern = "^" & replace(replace(route.path, "{alias}", "([A-Za-z0-9_-]{1,100})", "all"), "{id}", "([0-9]{1,9})", "all") & "$";
			found = reMatchNoCase(pattern, arguments.path);
			if (arrayLen(found)) {
				routeMethod = route.method ?: "GET";
				if (routeMethod neq arguments.method) {
					allow = listAppend(allow, routeMethod, ", ");
					continue;
				}
				return { handler: route.handler, scope: route.scope, method: routeMethod, params: reFind("\{(alias|id)\}", route.path) ? { alias: reReplaceNoCase(arguments.path, pattern, "\1") } : {} };
			}
		}
		if (len(allow)) {
			return { allow: allow };
		}
		return {};
	}

	private struct function findToken(required string authHeader) output="false" hint="{ tokenId, scopes, allowedOrigins, lastUsed } for a valid token, or an empty struct." {
		var text = trim(reReplaceNoCase(arguments.authHeader, "^Bearer\s+", ""));
		var rows = [];
		if (not reFind("^glx_[a-f0-9]{64}$", text)) {
			return {};
		}
		rows = ormExecuteQuery("FROM ApiToken WHERE TokenHash = :tokenHash AND BlogRef = :blogId", { tokenHash: lCase(hash(text, "SHA-256", "UTF-8")), blogId: javaCast("int", blogId()) });
		if (not arrayLen(rows) or not isNull(rows[1].getRevokedAt())) {
			return {};
		}
		return { expired: tokenExpired(rows[1].getExpiresAt() ?: ""), tokenId: rows[1].getApiTokenId(), scopes: toString(rows[1].getScopes()), allowedOrigins: toString(rows[1].getAllowedOrigins()), lastUsed: rows[1].getLastUsed(), userRef: val(rows[1].getUserRef() ?: 0), name: toString(rows[1].getName()), authorIds: toString(rows[1].getAuthorIds() ?: ""), trusted: val(rows[1].getTrusted() ?: 0), createdByRef: val(rows[1].getCreatedByRef() ?: 0) };
	}

	private boolean function tokenExpired(required string expiresAt) output="false" hint="Whether a token's end date (yyyy-mm-dd HH:nn:ss) has passed. No date: never." {
		if (not len(arguments.expiresAt) or not isDate(arguments.expiresAt)) {
			return false;
		}
		return dateCompare(parseDateTime(arguments.expiresAt), now()) neq 1;
	}

	private void function noteTokenUsed(required struct token) output="false" hint="Sets the token's last-used time, at most every 5 minutes." {
		var row = "";
		if (not isNull(arguments.token.lastUsed) and isDate(arguments.token.lastUsed) and dateDiff("n", arguments.token.lastUsed, now()) lt 5) {
			return;
		}
		try {
			row = entityLoadByPK("ApiToken", javaCast("int", arguments.token.tokenId));
			if (not isNull(row)) {
				row.setLastUsed(now());
				transaction {
					entitySave(row);
				}
			}
		} catch (any saveError) {}
	}

	private boolean function originAllowedByAnyToken(required string origin) output="false" {
		var row = "";
		for (row in ormExecuteQuery("SELECT AllowedOrigins FROM ApiToken WHERE BlogRef = :blogId AND RevokedAt IS NULL AND AllowedOrigins #application.sqlNotBlank#", { blogId: javaCast("int", blogId()) })) {
			if (listFindNoCase(row, arguments.origin)) {
				return true;
			}
		}
		return false;
	}

	private struct function countRequest(required string key, required numeric limit) output="false" hint="Counts a request for this address or token in the current minute: { count, limit, retryAfter }." {
		var minute = dateTimeFormat(now(), "yyyymmddHHnn");
		var count = 0;
		var name = "";
		lock name="galaxieApiRate_#application.applicationName#" type="exclusive" timeout="2" throwontimeout="false" {
			if (not structKeyExists(application, "galaxieApiRate") or application.galaxieApiRate.minute neq minute) {
				application.galaxieApiRate = { minute: minute, counts: {} };
			}
			application.galaxieApiRate.counts[arguments.key] = (application.galaxieApiRate.counts[arguments.key] ?: 0) + 1;
			count = application.galaxieApiRate.counts[arguments.key];
		}
		return { count: count, limit: arguments.limit, retryAfter: 60 - second(now()) };
	}

	private string function clientAddress() output="false" {
		return toString(cgi.remote_addr);
	}

	private boolean function intranetMode() output="false" {
		try {
			return structKeyExists(application, "signIn") and application.signIn.getSetting("windowsIntranet", "0") eq "1";
		} catch (any settingError) {
			// Can't tell: play it safe.
			return true;
		}
	}

	private struct function blogInfo() output="false" {
		return { "name": toString(application.BlogDbObj.getBlogTitle()), "url": toString(application.blogHostUrl ?: "") };
	}

	private string function newTokenText() output="false" {
		var random = createObject("java", "java.security.SecureRandom").init();
		var raw = createObject("java", "java.lang.reflect.Array").newInstance(createObject("java", "java.lang.Byte").TYPE, javaCast("int", 32));
		random.nextBytes(raw);
		return "glx_" & lCase(binaryEncode(raw, "hex"));
	}

	public any function parseSince(required string text) output="false" hint="The time as a date on this server's clock, or an empty string." {
		var instant = "";
		if (reFind("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", arguments.text)) {
			arguments.text = arguments.text & "T00:00:00Z";
		}
		if (not reFind("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2}(\.[0-9]{1,9})?)?(Z|[+-][0-9]{2}:[0-9]{2})?$", arguments.text)) {
			return "";
		}
		if (not reFind("(Z|[+-][0-9]{2}:[0-9]{2})$", arguments.text)) {
			arguments.text = arguments.text & "Z";
		}
		try {
			instant = createObject("java", "java.time.OffsetDateTime").parse(arguments.text).toInstant();
			return createObject("java", "java.util.Date").init(javaCast("long", instant.toEpochMilli()));
		} catch (any parseError) {
			return "";
		}
	}

	public string function isoDate(required any value, required boolean serverClock hint="true: the date is on this server's clock (now()); false: on the blog's clock (post dates).") output="false" {
		var zoneId = "";
		var localTime = "";
		if (isNull(arguments.value) or not isDate(arguments.value)) {
			return "";
		}
		try {
			zoneId = arguments.serverClock ? "" : application.blog.getBlogTimeZoneId();
			if (not len(zoneId)) {
				zoneId = application.blog.getServerJavaTimeZone().getID();
			}
			localTime = createObject("java", "java.time.LocalDateTime").of(javaCast("int", year(arguments.value)), javaCast("int", month(arguments.value)), javaCast("int", day(arguments.value)),
				javaCast("int", hour(arguments.value)), javaCast("int", minute(arguments.value)), javaCast("int", second(arguments.value)));
			return localTime.atZone(createObject("java", "java.time.ZoneId").of(zoneId)).toInstant().toString();
		} catch (any dateError) {
			return dateTimeFormat(dateConvert("local2utc", arguments.value), "yyyy-mm-dd'T'HH:nn:ss'Z'");
		}
	}

	private string function siteOrigin() output="false" {
		return reReplace(application.blogHostUrl ?: "", "^(https?://[^/]+).*$", "\1");
	}

	private string function wholeAddress(required string address) output="false" hint="An address from the site's root made whole (/images/x.webp to https://example.com/images/x.webp)." {
		if (left(arguments.address, 1) eq "/" and left(arguments.address, 2) neq "//") {
			return siteOrigin() & arguments.address;
		}
		return arguments.address;
	}

	private string function wholeAddresses(required string html) output="false" hint="Every src and href from the site's root made whole, so the HTML works on another site." {
		return reReplace(arguments.html, '(src|href)="/([^/])', '\1="' & siteOrigin() & '/\2', "all");
	}

	private void function pruneChangesDaily() output="false" {
		var today = dateFormat(now(), "yyyy-mm-dd");
		if ((application.galaxieApiChangesPruned ?: "") eq today) {
			return;
		}
		application.galaxieApiChangesPruned = today;
		try {
			transaction {
				ormExecuteQuery("DELETE FROM ApiChange WHERE Occurred < :oldest", { oldest: dateAdd("d", -variables.keepChangesDays, now()) });
			}
		} catch (any pruneError) {}
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

}
