/*
	The MCP endpoint (2026-12-10, the AI management design's step 7): Claude and other assistants connect to the blog at
	/api/mcp/ with an API token, and use the blog's tools. Model Context Protocol over Streamable HTTP: one POST per JSON-RPC
	message, answered as JSON (no event streams, no sessions).

	Each tool is one route of the public API (PublicApi.cfc): a call is passed to publicApi.handle with the same token, so the
	token's parts, its user, the switches, the limits and the log are the same as for the API. Nothing here changes the blog.
	Left out on purpose: comments (the easiest way to slip instructions to an assistant), the backup, and deleting pictures.

	Versions: 2026-07-28, where every request names its version in _meta and server/discover replaces initialize; and the
	2025 versions, where a client starts with initialize. Both are answered.
*/
component displayName="Mcp" output="false" hint="The blog's MCP endpoint (2026-12-10): tools that are the public API's routes. Used by api/mcp/index.cfm." {

	variables.versions = [ "2026-07-28", "2025-11-25", "2025-06-18", "2025-03-26" ];
	variables.metaVersion = "io.modelcontextprotocol/protocolVersion";
	// The tools whose change can be tried first (the API's ?dryRun=1): they take dryRun.
	variables.dryRunTools = "create_draft,update_draft,create_category,update_category,create_tag,update_tag,set_post_terms,create_collection,update_collection,add_collection_pages,remove_collection_pages,order_collection,order_home,request_approval";

	public any function init() output="false" {
		return this;
	}

	/**
	 * @hint Answers one HTTP request to the endpoint: { status, headers, body (a struct, or empty for none) }.
	 */
	public struct function answer(required string method, required struct headers, required string content) output="false" {
		var out = { status: 200, headers: { "Cache-Control": "no-store" }, body: {} };
		var message = {};
		// The message's id; "" until there is one (a variable can't hold null on Adobe CF).
		var id = "";
		var hasId = false;
		var version = "";
		var headerVersion = trim(headerValue(arguments.headers, "MCP-Protocol-Version"));
		var origin = trim(headerValue(arguments.headers, "Origin"));
		var auth = trim(headerValue(arguments.headers, "Authorization"));
		var result = {};
		if (arguments.method neq "POST") {
			out.status = 405;
			out.headers["Allow"] = "POST";
			return out;
		}
		// A web page of another site may not use it (DNS rebinding): only the blog's own pages, or none (a program).
		if (len(origin) and compareNoCase(origin, blogOrigin()) neq 0) {
			out.status = 403;
			out.body = rpcError(id, -32600, "Requests from other web sites aren't accepted.");
			return out;
		}
		if (not len(trim(arguments.content)) or len(arguments.content) gt 200000 or not isJson(arguments.content)) {
			out.status = 400;
			out.body = rpcError(id, -32700, "Send one JSON-RPC message as JSON.");
			return out;
		}
		message = deserializeJSON(arguments.content);
		if (not isStruct(message)) {
			out.status = 400;
			out.body = rpcError(id, -32600, "Send one JSON-RPC message (batches aren't accepted).");
			return out;
		}
		if (structKeyExists(message, "id") and not isNull(message.id) and isSimpleValue(message.id)) {
			id = message.id;
			hasId = true;
		}
		if ((message.jsonrpc ?: "") neq "2.0" or not isSimpleValue(message.method ?: {}) or not len(message.method ?: "")) {
			out.status = 400;
			out.body = rpcError(id, -32600, "Not a JSON-RPC 2.0 message.");
			return out;
		}
		// Notifications (no id) are taken and need no answer.
		if (not hasId) {
			out.status = 202;
			return out;
		}
		// Every message needs the token: the tools are the blog's, and each runs as the token's user.
		if (not len(auth)) {
			out.status = 401;
			out.headers["WWW-Authenticate"] = 'Bearer realm="Galaxie MCP"';
			out.body = rpcError(id, -32001, "Send an API token: Authorization: Bearer glx_... The blog's owner makes them in the Integrations window.");
			return out;
		}
		// The version: in _meta (2026-07-28), or the header (2025), or the oldest the header rules allow.
		version = toString(isStruct(message.params ?: "") and isStruct(message.params._meta ?: "") ? (message.params._meta[variables.metaVersion] ?: "") : "");
		if (len(version)) {
			if (not arrayFind(variables.versions, version)) {
				out.status = 400;
				out.body = rpcError(id, -32022, "This server speaks MCP " & arrayToList(variables.versions, ", ") & ".", { "supported": variables.versions, "requested": version });
				return out;
			}
			if (len(headerVersion) and compare(headerVersion, version) neq 0) {
				out.status = 400;
				out.body = rpcError(id, -32020, "MCP-Protocol-Version doesn't match the request's _meta.");
				return out;
			}
			if (version eq "2026-07-28" and not headersMatch(arguments.headers, message)) {
				out.status = 400;
				out.body = rpcError(id, -32020, "Mcp-Method (and Mcp-Name for tools/call) must match the request.");
				return out;
			}
		} else if (len(headerVersion) and not arrayFind(variables.versions, headerVersion)) {
			out.status = 400;
			out.body = rpcError(id, -32022, "This server speaks MCP " & arrayToList(variables.versions, ", ") & ".", { "supported": variables.versions, "requested": headerVersion });
			return out;
		}
		out.headers["Content-Type"] = "application/json";
		switch (message.method) {
			case "initialize":
				result = {
					"protocolVersion": arrayFind(variables.versions, toString(message.params.protocolVersion ?: "")) ? toString(message.params.protocolVersion) : "2025-11-25",
					"capabilities": { "tools": { "listChanged": false } },
					"serverInfo": serverInfo(),
					"instructions": instructions()
				};
				break;
			case "server/discover":
				result = {
					"supportedVersions": variables.versions,
					"protocolVersions": variables.versions,
					"capabilities": { "tools": { "listChanged": false } },
					"serverInfo": serverInfo(),
					"instructions": instructions(),
					"ttlMs": javaCast("int", 3600000),
					"cacheScope": "public"
				};
				break;
			case "ping":
				result = {};
				break;
			case "tools/list":
				result = { "tools": toolList(), "ttlMs": javaCast("int", 3600000), "cacheScope": "public" };
				break;
			case "tools/call":
				if (not isStruct(message.params ?: "") or not isSimpleValue(message.params.name ?: {}) or not structKeyExists(toolMap(), message.params.name ?: "")) {
					out.body = rpcError(id, -32602, "Unknown tool: " & left(toString(isStruct(message.params ?: "") and isSimpleValue(message.params.name ?: {}) ? (message.params.name ?: "") : ""), 80));
					return out;
				}
				result = callTool(message.params.name, isStruct(message.params.arguments ?: "") ? message.params.arguments : {}, arguments.headers);
				break;
			default:
				out.status = 404;
				out.body = rpcError(id, -32601, "Not a method of this server: " & left(message.method, 80));
				return out;
		}
		result["resultType"] = "complete";
		result["_meta"] = { "io.modelcontextprotocol/serverInfo": serverInfo() };
		out.body = { "jsonrpc": "2.0", "id": id, "result": result };
		return out;
	}

	// ********************************************************************************************
	//	The tools: one route each
	// ********************************************************************************************

	public array function getTools() output="false" hint="name, method, path, title, description, arguments [{ name, type, about, required }], readOnly." {
		var page = [ { name: "page", type: "integer", about: "Which page of results, from 1." }, { name: "perPage", type: "integer", about: "How many on a page, 1 to 50." } ];
		var idArg = function (about) { return { name: "id", type: "integer", about: about, required: true }; };
		return [
			{ name: "list_posts", method: "GET", path: "/posts", title: "List posts", description: "Released blog posts, newest first, without their text.", readOnly: true,
				arguments: arrayMerge(page, [ { name: "category", type: "string", about: "Only posts in this category (alias or id)." }, { name: "tag", type: "string", about: "Only posts with this tag (alias or id)." } ]) },
			{ name: "get_post", method: "GET", path: "/posts/{alias}", title: "Read a post", description: "One released post with its HTML.", readOnly: true,
				arguments: [ { name: "alias", type: "string", about: "The post's alias (from list_posts).", required: true } ] },
			{ name: "list_pages", method: "GET", path: "/pages", title: "List pages", description: "Released pages, by title.", readOnly: true, arguments: [] },
			{ name: "get_page", method: "GET", path: "/pages/{alias}", title: "Read a page", description: "One released page with its HTML.", readOnly: true,
				arguments: [ { name: "alias", type: "string", about: "The page's alias.", required: true } ] },
			{ name: "search", method: "GET", path: "/search", title: "Search", description: "Released posts and pages whose title or text has the words.", readOnly: true,
				arguments: arrayMerge([ { name: "q", type: "string", about: "The words, 2 to 100 characters.", required: true } ], page) },
			{ name: "list_categories", method: "GET", path: "/categories", title: "List categories", description: "The categories, with their ids, aliases and how many posts each has.", readOnly: true, arguments: [] },
			{ name: "list_tags", method: "GET", path: "/tags", title: "List tags", description: "The tags, with their ids, aliases and how many posts each has.", readOnly: true, arguments: [] },
			{ name: "list_collections", method: "GET", path: "/collections", title: "List page collections", description: "The page collections with their pages, in order.", readOnly: true, arguments: [] },
			{ name: "get_collection", method: "GET", path: "/collections/{id}", title: "Read a page collection", description: "One page collection with its pages, in order.", readOnly: true, arguments: [ idArg("The collection's id.") ] },
			{ name: "get_home", method: "GET", path: "/home", title: "Read the home page order", description: "The pages put on the home page, and the newest blog posts in their order.", readOnly: true,
				arguments: [ { name: "perPage", type: "integer", about: "How many posts, 1 to 50." } ] },
			{ name: "list_changes", method: "GET", path: "/changes", title: "List recent changes", description: "What was published, changed, unpublished or deleted since a time.", readOnly: true,
				arguments: arrayMerge([ { name: "since", type: "string", about: "ISO 8601 time or date, eg. 2026-11-20T08:00:00Z.", required: true } ], page) },
			{ name: "list_visitors", method: "GET", path: "/visitors", title: "Read the visitor log", description: "Page views, newest first: time, post or page, referrer, browser, bot or person, visitor id, and the IP address (last part hidden unless the token has visitors:ip).", readOnly: true,
				arguments: arrayMerge(page, [ { name: "since", type: "string", about: "From this time: ISO 8601 or a date." }, { name: "until", type: "string", about: "Up to this time." },
					{ name: "bot", type: "boolean", about: "true: only bots; false: only people." }, { name: "post", type: "string", about: "A post or page id or alias, or home." },
					{ name: "ip", type: "string", about: "An IP address or its start (needs visitors:ip)." }, { name: "visitor", type: "integer", about: "A visitor id from an earlier answer." } ]) },
			{ name: "list_errors", method: "GET", path: "/errors", title: "Read the error log", description: "The blog's error log, newest first: type, message, page, how many times, resolved or not. No stack traces: use get_error for one.", readOnly: true,
				arguments: arrayMerge(page, [ { name: "limit", type: "integer", about: "The newest this many errors, 1 to 200." }, { name: "since", type: "string", about: "From this time: ISO 8601 or a date." }, { name: "until", type: "string", about: "Up to this time." },
					{ name: "type", type: "string", about: "Only errors whose type has these words." }, { name: "q", type: "string", about: "Words in the message, detail, page address or file." },
					{ name: "resolved", type: "boolean", about: "true: only resolved; false: only open." } ]) },
			{ name: "get_error", method: "GET", path: "/errors/{id}", title: "Read one error", description: "One error with its detail, file and line, event and stack trace.", readOnly: true, arguments: [ idArg("The error's id (from list_errors).") ] },
			{ name: "get_stats", method: "GET", path: "/stats", title: "Read the most read posts", description: "The most read released posts and pages over the last days, by people (not bots): totals only.", readOnly: true,
				arguments: [ { name: "days", type: "integer", about: "The last how many days, 1 to 365 (30 when left out)." }, { name: "type", type: "string", about: "Only post or page." }, { name: "perPage", type: "integer", about: "How many, 1 to 50." } ] },
			{ name: "get_post_stats", method: "GET", path: "/stats/{id}", title: "Read one post's reads", description: "How often one released post or page was read, day by day.", readOnly: true,
				arguments: [ idArg("The post's or page's id."), { name: "days", type: "integer", about: "The last how many days, 1 to 365." } ] },
			{ name: "list_media", method: "GET", path: "/media", title: "List pictures", description: "The picture library, newest first.", readOnly: true,
				arguments: arrayMerge(page, [ { name: "q", type: "string", about: "Words in the alt text or file name." }, { name: "type", type: "string", about: "image or video." } ]) },
			{ name: "get_media", method: "GET", path: "/media/{id}", title: "Read a picture", description: "One picture of the library.", readOnly: true, arguments: [ idArg("The picture's id.") ] },
			{ name: "add_media_from_url", method: "POST", path: "/media", title: "Add a picture from an address", description: "Adds a jpg, png, gif or webp picture (up to 10 MB) from another web site to the library, with the same copies as an upload.", readOnly: false,
				arguments: [ { name: "url", type: "string", about: "The http or https address of the picture.", required: true }, { name: "alt", type: "string", about: "What the picture shows, for people who can't see it." }, { name: "caption", type: "string", about: "A caption." } ] },
			{ name: "update_media", method: "PATCH", path: "/media/{id}", title: "Change a picture's text", description: "Changes a picture's alt text, caption or file name.", readOnly: false,
				arguments: [ idArg("The picture's id."), { name: "alt", type: "string", about: "The alt text." }, { name: "caption", type: "string", about: "The caption." }, { name: "name", type: "string", about: "A new file name: letters, digits, dashes and underscores." } ] },
			{ name: "list_drafts", method: "GET", path: "/drafts", title: "List drafts", description: "Posts and pages that aren't released yet, last changed first.", readOnly: true,
				arguments: arrayMerge(page, [ { name: "type", type: "string", about: "post or page." } ]) },
			{ name: "get_draft", method: "GET", path: "/drafts/{id}", title: "Read a draft", description: "One draft with its HTML, categories and tags.", readOnly: true, arguments: [ idArg("The draft's id.") ] },
			{ name: "create_draft", method: "POST", path: "/drafts", title: "Start a draft", description: "Starts a post or page as a draft. It is never released and nobody is emailed: a person publishes it. Scripts, forms and styles are removed from the HTML.", readOnly: false,
				arguments: [ { name: "title", type: "string", about: "Up to 125 characters.", required: true }, { name: "description", type: "string", about: "A sentence or two for search engines and the feed.", required: true },
					{ name: "html", type: "string", about: "The text as HTML. Put <more/> where the teaser ends, and <media id=""12""/> where library picture 12 goes." }, { name: "type", type: "string", about: "post (the default) or page." },
					{ name: "authorId", type: "integer", about: "Whose byline: one of the authors the token writes for." }, { name: "categories", type: "array", about: "Category ids or aliases." }, { name: "tags", type: "array", about: "Tag ids or aliases." },
					{ name: "coverMediaId", type: "integer", about: "A library picture (list_media) for the top of the post and its cards." } ] },
			{ name: "update_draft", method: "PATCH", path: "/drafts/{id}", title: "Change a draft", description: "Changes only what is sent. A released or scheduled post isn't changed. Each change is kept as a revision. Categories and tags sent are added.", readOnly: false,
				arguments: [ idArg("The draft's id."), { name: "title", type: "string", about: "A new title." }, { name: "description", type: "string", about: "A new description." }, { name: "html", type: "string", about: "The whole text, as HTML." },
					{ name: "authorId", type: "integer", about: "Another author the token writes for." }, { name: "categories", type: "array", about: "Categories to add." }, { name: "tags", type: "array", about: "Tags to add." },
					{ name: "coverMediaId", type: "integer", about: "A library picture for the top of the post; 0 takes it off." } ] },
			{ name: "create_category", method: "POST", path: "/categories", title: "Create a category", description: "Creates a category. It can be undone from the blog's log.", readOnly: false,
				arguments: [ { name: "name", type: "string", about: "Up to 50 characters of plain text.", required: true }, { name: "description", type: "string", about: "Plain text." } ] },
			{ name: "update_category", method: "PATCH", path: "/categories/{id}", title: "Rename a category", description: "Renames a category or changes its description. Its address stays.", readOnly: false,
				arguments: [ idArg("The category's id."), { name: "name", type: "string", about: "A new name." }, { name: "description", type: "string", about: "A new description." } ] },
			{ name: "create_tag", method: "POST", path: "/tags", title: "Create a tag", description: "Creates a tag.", readOnly: false,
				arguments: [ { name: "name", type: "string", about: "Up to 50 characters of plain text.", required: true }, { name: "description", type: "string", about: "Plain text." } ] },
			{ name: "update_tag", method: "PATCH", path: "/tags/{id}", title: "Rename a tag", description: "Renames a tag or changes its description. Its address stays.", readOnly: false,
				arguments: [ idArg("The tag's id."), { name: "name", type: "string", about: "A new name." }, { name: "description", type: "string", about: "A new description." } ] },
			{ name: "set_post_terms", method: "PUT", path: "/posts/{id}/terms", title: "Set a post's categories and tags", description: "Each list sent replaces the one the post has (an empty list clears it).", readOnly: false,
				arguments: [ idArg("The post's id."), { name: "categories", type: "array", about: "Category ids or aliases." }, { name: "tags", type: "array", about: "Tag ids or aliases." } ] },
			{ name: "create_collection", method: "POST", path: "/collections", title: "Create a page collection", description: "Creates a page collection, not in the menu. It's shown once it has two pages.", readOnly: false,
				arguments: [ { name: "title", type: "string", about: "Up to 125 characters of plain text.", required: true }, { name: "description", type: "string", about: "Plain text." } ] },
			{ name: "update_collection", method: "PATCH", path: "/collections/{id}", title: "Rename a page collection", description: "Renames a collection or changes its description. Its address stays.", readOnly: false,
				arguments: [ idArg("The collection's id."), { name: "title", type: "string", about: "A new title." }, { name: "description", type: "string", about: "A new description." } ] },
			{ name: "add_collection_pages", method: "POST", path: "/collections/{id}/pages", title: "Add pages to a collection", description: "Adds pages at the end of a collection.", readOnly: false,
				arguments: [ idArg("The collection's id."), { name: "pages", type: "array", about: "Page ids, up to 50.", required: true } ] },
			{ name: "remove_collection_pages", method: "DELETE", path: "/collections/{id}/pages", title: "Take pages out of a collection", description: "Takes pages out of a collection; the pages stay. A shown collection keeps at least two.", readOnly: false,
				arguments: [ idArg("The collection's id."), { name: "pages", type: "array", about: "Page ids.", required: true } ] },
			{ name: "order_collection", method: "PUT", path: "/collections/{id}/order", title: "Reorder a collection", description: "Puts a collection's pages in a new order. Send every page of it once.", readOnly: false,
				arguments: [ idArg("The collection's id."), { name: "pages", type: "array", about: "Every page id of the collection, in the new order.", required: true } ] },
			{ name: "order_home", method: "PUT", path: "/home/order", title: "Reorder the home page", description: "Puts the newest blog posts in a new order: send the newest 2 to 50 post ids from get_home, each once. The dates shown don't change.", readOnly: false,
				arguments: [ { name: "posts", type: "array", about: "The post ids, in the new order.", required: true } ] },
			{ name: "request_approval", method: "POST", path: "/requests", title: "Ask a person to approve a change", description: "Asks for a change a person must approve in the admin site (they get an email): publish, schedule, unpublish, alias or delete a post; deleteCategory, mergeCategories, deleteTag, mergeTags; deleteCollection, collectionMenu; pinPost. Nothing changes until they say yes.", readOnly: false,
				arguments: [ { name: "action", type: "string", about: "publish, schedule, unpublish, alias, delete, deleteCategory, mergeCategories, deleteTag, mergeTags, deleteCollection, collectionMenu or pinPost.", required: true },
					{ name: "id", type: "integer", about: "The post, category, tag or collection.", required: true }, { name: "at", type: "string", about: "schedule: ISO 8601 with a time." },
					{ name: "alias", type: "string", about: "alias: the new address." }, { name: "into", type: "integer", about: "merge: the id to merge into." },
					{ name: "show", type: "boolean", about: "collectionMenu: show it in the menu or not." }, { name: "pin", type: "boolean", about: "pinPost: put the page on the home page or take it off." },
					{ name: "note", type: "string", about: "A few words for the person who decides." } ] },
			{ name: "list_requests", method: "GET", path: "/requests", title: "List my approval requests", description: "This token's requests, newest first, and how they were answered.", readOnly: true,
				arguments: arrayMerge(page, [ { name: "status", type: "string", about: "waiting, approved, declined, withdrawn, failed or done." } ]) },
			{ name: "get_request", method: "GET", path: "/requests/{id}", title: "Read an approval request", description: "One of this token's requests.", readOnly: true, arguments: [ idArg("The request's id.") ] },
			{ name: "withdraw_request", method: "DELETE", path: "/requests/{id}", title: "Withdraw an approval request", description: "Withdraws a request that still waits.", readOnly: false, arguments: [ idArg("The request's id.") ] }
		];
	}

	private struct function toolMap() output="false" {
		var out = {};
		var tool = "";
		for (tool in getTools()) {
			out[tool.name] = tool;
		}
		return out;
	}

	private array function toolList() output="false" {
		var out = [];
		var tool = "";
		var arg = "";
		var properties = {};
		var required = [];
		var schema = {};
		for (tool in getTools()) {
			properties = {};
			required = [];
			for (arg in tool.arguments) {
				properties[arg.name] = { "type": arg.type, "description": arg.about };
				if (arg.type eq "array") {
					properties[arg.name]["items"] = { "type": [ "string", "integer" ] };
				}
				if (arg.required ?: false) {
					arrayAppend(required, arg.name);
				}
			}
			if (listFind(variables.dryRunTools, tool.name)) {
				properties["dryRun"] = { "type": "boolean", "description": "true to check it without changing anything: the answer says what would happen." };
			}
			schema = { "type": "object", "properties": properties, "additionalProperties": false };
			if (arrayLen(required)) {
				schema["required"] = required;
			}
			arrayAppend(out, {
				"name": tool.name,
				"title": tool.title,
				"description": tool.description,
				"inputSchema": schema,
				"annotations": { "title": tool.title, "readOnlyHint": javaCast("boolean", tool.readOnly), "destructiveHint": javaCast("boolean", false), "openWorldHint": javaCast("boolean", tool.name eq "add_media_from_url") }
			});
		}
		return out;
	}

	private struct function callTool(required string name, required struct args, required struct headers) output="false" hint="Runs the tool's route with the caller's token: a tools/call result." {
		var tool = toolMap()[arguments.name];
		var path = tool.path;
		var query = {};
		var body = {};
		var key = "";
		var answer = {};
		var arg = "";
		var allowed = {};
		var text = "";
		if (listFind(variables.dryRunTools, arguments.name)) {
			allowed["dryRun"] = true;
		}
		for (arg in tool.arguments) {
			allowed[arg.name] = true;
			if ((arg.required ?: false) and not structKeyExists(arguments.args, arg.name)) {
				return toolError("Send " & arg.name & ": " & arg.about);
			}
		}
		for (key in arguments.args) {
			if (not structKeyExists(allowed, key)) {
				return toolError(arguments.name & " doesn't take " & left(key, 40) & ".");
			}
			if (isNull(arguments.args[key])) {
				continue;
			}
			if (key eq "dryRun") {
				if (isBoolean(arguments.args[key]) and arguments.args[key]) {
					query["dryRun"] = "1";
				}
			} else if (find("{" & key & "}", path)) {
				if (not isSimpleValue(arguments.args[key]) or not reFind("^[A-Za-z0-9_-]{1,100}$", toString(arguments.args[key]))) {
					return toolError(key & " isn't valid.");
				}
				path = replace(path, "{" & key & "}", toString(arguments.args[key]));
			} else if (tool.method eq "GET") {
				if (isSimpleValue(arguments.args[key])) {
					query[key] = toString(arguments.args[key]);
				}
			} else {
				body[key] = arguments.args[key];
			}
		}
		answer = application.blog.publicApi.handle(method = tool.method, path = path, query = query, requestHeaders = { "Authorization": headerValue(arguments.headers, "Authorization"), "X-Galaxie-Via": "mcp" }, body = body);
		if (answer.status eq 204 or not isStruct(answer.body) or structIsEmpty(answer.body)) {
			return { "content": [ { "type": "text", "text": "Done." } ], "isError": javaCast("boolean", answer.status gte 400) };
		}
		text = serializeJSON(answer.body);
		if (answer.status gte 400) {
			return { "content": [ { "type": "text", "text": "#answer.status#: " & (answer.body.error.message ?: text) } ], "structuredContent": answer.body, "isError": javaCast("boolean", true) };
		}
		return { "content": [ { "type": "text", "text": text } ], "structuredContent": answer.body, "isError": javaCast("boolean", false) };
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	private struct function toolError(required string message) output="false" {
		return { "content": [ { "type": "text", "text": arguments.message } ], "isError": javaCast("boolean", true) };
	}

	private struct function rpcError(any id = "", required numeric code, required string message, struct data) output="false" {
		var out = { "jsonrpc": "2.0", "id": (isSimpleValue(arguments.id) and len(arguments.id)) ? arguments.id : javaCast("null", ""), "error": { "code": javaCast("int", arguments.code), "message": arguments.message } };
		if (not isNull(arguments.data)) {
			out.error["data"] = arguments.data;
		}
		return out;
	}

	private boolean function headersMatch(required struct headers, required struct message) output="false" hint="2026-07-28: Mcp-Method is the method, and Mcp-Name is the tool's name for tools/call." {
		if (compare(trim(headerValue(arguments.headers, "Mcp-Method")), arguments.message.method) neq 0) {
			return false;
		}
		if (arguments.message.method eq "tools/call" and compare(trim(headerValue(arguments.headers, "Mcp-Name")), toString(arguments.message.params.name ?: "")) neq 0) {
			return false;
		}
		return true;
	}

	private string function headerValue(required struct headers, required string name) output="false" {
		var key = "";
		for (key in arguments.headers) {
			if (compareNoCase(key, arguments.name) eq 0 and isSimpleValue(arguments.headers[key])) {
				return toString(arguments.headers[key]);
			}
		}
		return "";
	}

	private string function blogOrigin() output="false" {
		var found = reMatchNoCase("^https?://[^/]+", toString(application.blogHostUrl ?: ""));
		return arrayLen(found) ? found[1] : "";
	}

	private struct function serverInfo() output="false" {
		return { "name": "galaxie-blog", "title": toString(application.BlogDbObj.getBlogTitle() ?: "Galaxie Blog"), "version": toString(application.blog.getVersion() ?: "") };
	}

	private string function instructions() output="false" {
		return "Tools for the blog '" & toString(application.BlogDbObj.getBlogTitle() ?: "") & "'. Everything you write is a draft: a person publishes it. "
			& "Publishing, scheduling, deleting and similar changes go through request_approval and wait for a person's yes. "
			& "Organizing changes (categories, tags, collections, the home page order) happen at once and the owner can undo them. "
			& "Each tool works only if the token has its part.";
	}

	private array function arrayMerge(required array a, required array b) output="false" {
		var out = duplicate(arguments.a);
		var item = "";
		for (item in arguments.b) {
			arrayAppend(out, item);
		}
		return out;
	}
}
