/*
	PluginContext (2026-11-23): what a plugin gets in onLoad(plugin), onEnable(plugin) and onDisable(plugin), and what its admin.cfm
	finds as the variable "plugin". Everything a plugin should need from Galaxie goes through here, so the inside of the blog can
	change without breaking plugins. See plugins/README.md.

		plugin.getName()                            the plugin's folder name
		plugin.listen("post.published", "onPost")   calls the plugin's own function onPost(event) when it happens ("*" = every event)
		plugin.getSetting("apiKey", "")             a setting of this plugin, or the default
		plugin.setSetting("apiKey", "abc")          saves one (up to 4,000 characters)
		plugin.log("Sent the post to Mastodon")     a line in the galaxiePlugins log, with the plugin's name
		plugin.getBlog()                            { name, url, version }
		plugin.getAssetUrl("logo.png")              the web address of plugins/<name>/assets/logo.png
		plugin.getSecret("token") / setSecret(...)  a setting kept encrypted, for passwords and keys (2026-11-23)
		plugin.getPost(postId)                      a live post or page: { id, title, description, url, image, isPage, membersOnly, ... }
		plugin.getRecentPosts(10)                   the newest live posts, the same shape, at most 50
		plugin.notify("Title", "What happened")     a notice to the administrators who may manage plugins

	2026-12-13 (ActivityPub plan, Stage 0):
		plugin.getPost(postId, true)                the same, with "html": the post's HTML as the feeds give it
		plugin.routeUrl("/fediverse/actor")         the address of one of the plugin's public routes (plugin.json "routes")
		plugin.saveRecord / getRecord / findRecords / countRecords / deleteRecord / deleteRecords   rows of its own (PluginRecords.cfc)
		plugin.every(1, "onTick")                   calls onTick(plugin) every minute (or more), from the blog's recurring task
		plugin.http({ url, method, headers, body }) calls another site: { status, headers, body, error }; never this server's network
		plugin.addComment({ postId, ... })          adds a comment that came from somewhere else (see addComment)
		plugin.getComment(commentId) / changeComment(commentId, text, backToModeration) / removeComment(commentId)
		plugin.getProfile()                         the blog's name, description, address and owner, for a profile elsewhere

	2026-12-13 (owner: which posts go to which social network):
		plugin.getCategories()                      the blog's categories: [{ id, name }], by name
		plugin.getTags()                            the blog's tags: [{ id, name }], by name
		postEditor.cfm in the plugin's folder       a section of its own in the post editor (see plugins/README.md)

	2026-12-16 (Visitor locations plugin):
		plugin.download({ url, toFile, maxBytes })   a large file straight to its data folder, only from hosts in plugin.json "downloads"
		plugin.dataFolder()                         where it keeps large data files: outside the blog's folder when the server allows it
		plugin.inboxFolder()                        plugins/<name>/data/: where Files may put a data file for it with code uploads off
		plugin.javaClass(name) / newJava(name, [])  a Java class from the jars in its lib folder, with a class loader of its own
		plugin.json "provides": ["geo"]              its geoLookup(ip, plugin) answers application.blog.plugins.geo(ip)

	2026-12-17 (owner: LinkedIn's Connect button in Post to social media):
		plugin.signInReturnUrl()                    admin/oauthReturn.cfm: the one address to register with a service for "Connect"
		plugin.expectSignIn({ ... })                a new state for an OAuth sign-in, kept in this session for 30 minutes; the
		                                            service sends the person back to signInReturnUrl(), which calls the plugin's
		                                            onSignInReturn({ code, error, errorDescription, data }, plugin)
*/
component displayName="PluginContext" output="false" hint="What a plugin gets from Galaxie (2026-11-23): events, settings, its log and a few facts about the blog." {

	public any function init(required string name, required any hooks, required any plugins) output="false" {
		variables.name = arguments.name;
		variables.hooks = arguments.hooks;
		variables.plugins = arguments.plugins;
		return this;
	}

	public string function getName() output="false" {
		return variables.name;
	}

	/**
	 * @hint Calls the plugin's function (by name) with the event { name, data, occurred } each time the event happens. "*" gets every event.
	 */
	public void function listen(required string eventName, required string functionName) output="false" {
		var pluginName = variables.name;
		var method = arguments.functionName;
		// A closure that finds the plugin when the event happens, so the listener never runs an instance that was turned off.
		variables.hooks.listen(arguments.eventName, function (event) {
			if (structKeyExists(application, "galaxiePlugins") and structKeyExists(application.galaxiePlugins, pluginName)) {
				invoke(application.galaxiePlugins[pluginName].instance, method, { event: arguments.event });
			}
		}, "", "plugin:" & lcase(pluginName) & ":" & lcase(method));
	}

	public string function getSetting(required string settingName, string defaultValue = "") output="false" {
		return variables.plugins.getSetting(variables.name, arguments.settingName, arguments.defaultValue);
	}

	public void function setSetting(required string settingName, required string value) output="false" {
		variables.plugins.setSetting(variables.name, arguments.settingName, arguments.value);
	}

	/**
	 * @hint A setting kept encrypted with the blog's own key (passwords, access tokens). Empty when it was never set or can't be read.
	 */
	public string function getSecret(required string settingName) output="false" {
		var stored = getSetting("secret:" & arguments.settingName, "");
		return len(stored) ? application.signIn.decryptText(stored) : "";
	}

	public void function setSecret(required string settingName, required string value) output="false" {
		setSetting("secret:" & arguments.settingName, len(arguments.value) ? application.signIn.encryptText(arguments.value) : "");
	}

	/**
	 * @hint A live post or page by its id, as the API gives it (without the HTML), or an empty struct when it isn't public.
	 */
	public struct function getPost(required numeric postId, boolean withHtml = false) output="false" {
		var post = application.blog.publicApi.getPublicPost(arguments.postId);
		if (arguments.withHtml and not structIsEmpty(post)) {
			post["html"] = application.blog.publicApi.getPublicPostHtml(arguments.postId);
		}
		return post;
	}

	public array function getRecentPosts(numeric count = 10) output="false" {
		return application.blog.publicApi.getRecentPublicPosts(arguments.count);
	}

	/**
	 * @hint The blog's categories, by name: [{ id, name }] (2026-12-13).
	 */
	public array function getCategories() output="false" {
		var out = [];
		var row = "";
		for (row in ormExecuteQuery("SELECT new Map (Category.CategoryId as Id, Category.CategoryName as Name) FROM Category as Category
				WHERE Category.BlogRef.BlogId = #int(application.BlogDbObj.getBlogId())# ORDER BY Category.CategoryName")) {
			arrayAppend(out, { "id": javaCast("int", row["Id"]), "name": toString(row["Name"] ?: "") });
		}
		return out;
	}

	/**
	 * @hint The blog's tags, by name: [{ id, name }] (2026-12-13).
	 */
	public array function getTags() output="false" {
		var out = [];
		var row = "";
		for (row in ormExecuteQuery("SELECT new Map (Tag.TagId as Id, Tag.TagName as Name) FROM Tag as Tag
				WHERE Tag.BlogRef.BlogId = #int(application.BlogDbObj.getBlogId())# ORDER BY Tag.TagName")) {
			arrayAppend(out, { "id": javaCast("int", row["Id"]), "name": toString(row["Name"] ?: "") });
		}
		return out;
	}

	/**
	 * @hint A notice to the administrators (their open pages and the Notification Log), with the plugin's name in it.
	 */
	public void function notify(required string title, required string message) output="false" {
		try {
			application.blog.visitors.adminActivity({ "kind": "pluginNotice", "name": variables.name, "title": left(arguments.title, 100), "message": left(arguments.message, 500) }, true);
		} catch (any noteError) {}
	}

	public void function log(required string text, string type = "information") output="false" {
		cflog(file="galaxiePlugins", type=arguments.type, text=(request.galaxieLogSite ?: "") & "#variables.name#: #left(arguments.text, 1000)#");
	}

	public struct function getBlog() output="false" {
		return { "name": toString(application.BlogDbObj.getBlogTitle()), "url": toString(application.blogHostUrl ?: ""), "version": toString(application.blog.getVersion()) };
	}

	public string function getAssetUrl(required string fileName) output="false" {
		return (application.baseUrl ?: "") & "/plugins/" & variables.name & "/assets/" & arguments.fileName;
	}

	// ********************************************************************************************
	//	2026-12-13 (ActivityPub plan, Stage 0)
	// ********************************************************************************************

	/**
	 * @hint The address one of this plugin's public routes (plugin.json "routes") is reached at, eg. routeUrl("/fediverse/actor").
	 */
	public string function routeUrl(required string path) output="false" {
		return variables.plugins.routeUrl(arguments.path);
	}

	// Rows of the plugin's own (models/services/PluginRecords.cfc). kind: a short name of its choosing ("follower"); key: unique within the kind.

	public struct function saveRecord(required string kind, required string key, required struct body, struct options = {}) output="false" hint="options: ref1, ref2 (two short values to look it up by), dueAt, attempts." {
		return application.blog.pluginRecords.save(variables.name, arguments.kind, arguments.key, arguments.body, arguments.options);
	}

	public struct function getRecord(required string kind, required string key) output="false" hint="The record's body with _key, _ref1, _ref2, _dueAt, _attempts, _created and _updated, or {}." {
		return application.blog.pluginRecords.get(variables.name, arguments.kind, arguments.key);
	}

	public array function findRecords(required string kind, struct filter = {}) output="false" hint="filter: key, ref1, ref2, dueBefore, olderThanDays, max (100), order (newest, oldest, created, due)." {
		return application.blog.pluginRecords.find(variables.name, arguments.kind, arguments.filter);
	}

	public numeric function countRecords(required string kind, struct filter = {}) output="false" {
		return application.blog.pluginRecords.count(variables.name, arguments.kind, arguments.filter);
	}

	public void function deleteRecord(required string kind, required string key) output="false" {
		application.blog.pluginRecords.delete(variables.name, arguments.kind, arguments.key);
	}

	public numeric function deleteRecords(required string kind, struct filter = {}) output="false" hint="Every record of the kind that matches the filter (ref1, ref2, olderThanDays, dueBefore); an empty filter deletes them all." {
		return application.blog.pluginRecords.deleteMany(variables.name, arguments.kind, arguments.filter);
	}

	public void function keepNewestRecords(required string kind, required numeric keep) output="false" hint="Deletes all but the newest records of the kind." {
		application.blog.pluginRecords.keepNewest(variables.name, arguments.kind, arguments.keep);
	}

	/**
	 * @hint Calls the plugin's function (by name) every few minutes, with this PluginContext: onTick(plugin). Call it in onLoad.
	 */
	public void function every(required numeric minutes, required string functionName) output="false" {
		variables.plugins.every(variables.name, arguments.minutes, arguments.functionName);
	}

	/**
	 * @hint Calls another site: { url, method, headers, body, timeout, maxBytes }. Returns { status, headers, body, error }. Never
	 * follows a redirect, and never reaches this server's own network. Never throws.
	 */
	/**
	 * @hint The address a service sends the blog's owner back to after a plugin's "Connect" (2026-12-17): admin/oauthReturn.cfm. It never
	 * changes with the request, since it is registered with the service. A service that ignores the query string (LinkedIn) needs a real
	 * page, so it is one page for every plugin: expectSignIn says which plugin the answer is for.
	 */
	public string function signInReturnUrl() output="false" {
		return application.blogHostUrl & "/admin/oauthReturn.cfm";
	}

	/**
	 * @hint Starts an OAuth sign-in for this plugin: returns a new state (64 hex characters) to send to the service. The state, the plugin
	 * and data are kept in this person's session for 30 minutes (at most 5 at once); admin/oauthReturn.cfm takes them back once, checks
	 * that the person may manage plugins and calls onSignInReturn({ code, error, errorDescription, data }, plugin).
	 */
	public string function expectSignIn(struct data = {}) output="false" {
		var state = lCase(hash(createUUID() & randRange(1, 2147483647, "SHA1PRNG") & getTickCount(), "SHA-256"));
		var waiting = {};
		var key = "";
		var oldest = "";
		lock scope="session" type="exclusive" timeout="10" {
			if (not structKeyExists(session, "galaxiePluginSignIns") or not isStruct(session.galaxiePluginSignIns)) {
				session.galaxiePluginSignIns = {};
			}
			waiting = session.galaxiePluginSignIns;
			for (key in structKeyArray(waiting)) {
				if (not isStruct(waiting[key]) or dateDiff("n", waiting[key].at, now()) gt 30) {
					structDelete(waiting, key);
				}
			}
			while (structCount(waiting) ge 5) {
				oldest = "";
				for (key in waiting) {
					if (not len(oldest) or waiting[key].at lt waiting[oldest].at) {
						oldest = key;
					}
				}
				structDelete(waiting, oldest);
			}
			waiting[state] = { "plugin": variables.name, "at": now(), "data": duplicate(arguments.data) };
		}
		return state;
	}

	/**
	 * @hint Whether the timers ran in the last 3 minutes (the minute task, or page views when there's no scheduler).
	 */
	public boolean function timersRunning() output="false" {
		return variables.plugins.ticksRunning();
	}

	public struct function http(required struct args) output="false" {
		return variables.plugins.http(arguments.args);
	}

	/**
	 * @hint Downloads a large file to the plugin's data folder (2026-12-16): { url, toFile (a file name), maxBytes (300 MB), timeout
	 * (600 seconds) }. Only https, and only from the hosts in its plugin.json "downloads". Returns { status, bytes, file, error }.
	 */
	public struct function download(required struct args) output="false" {
		return variables.plugins.download(variables.name, arguments.args);
	}

	public string function dataFolder() output="false" hint="Where the plugin keeps large data files, with a slash at the end (see Plugins.cfc dataFolder)." {
		return variables.plugins.dataFolder(variables.name);
	}

	public string function inboxFolder() output="false" hint="plugins/<name>/data/, where Files may put a data file for the plugin." {
		return variables.plugins.inboxFolder(variables.name);
	}

	public any function javaClass(required string className) output="false" hint="A class from the jars in the plugin's lib folder." {
		return variables.plugins.javaClass(variables.name, arguments.className);
	}

	public any function newJava(required string className, array args = []) output="false" hint="A new object of a class from the plugin's lib folder." {
		return variables.plugins.newJava(variables.name, arguments.className, arguments.args);
	}

	/**
	 * @hint The blog, for a profile on another site: { name, description, url, owner, ownerUserName, version }.
	 */
	public struct function getProfile() output="false" {
		var owner = "";
		var ownerUserName = "";
		var rows = [];
		try {
			rows = application.blog.users.getBlogOwner();
			if (arrayLen(rows)) {
				owner = toString(rows[1]["FullName"] ?: rows[1]["UserName"] ?: "");
				ownerUserName = toString(rows[1]["UserName"] ?: "");
			}
		} catch (any ownerError) {}
		return {
			"name": toString(application.BlogDbObj.getBlogTitle()),
			"description": toString(application.BlogDbObj.getBlogDescription() ?: ""),
			"url": toString(application.blogHostUrl ?: ""),
			"owner": owner,
			"ownerUserName": ownerUserName,
			"version": toString(application.blog.getVersion())
		};
	}

	// Comments that come from somewhere else (a reply on the fediverse). They go through the blog's own comment code: the spam list,
	// the admin notification, the emails to the post's subscribers once approved, and the comment.added event.

	/**
	 * @hint Adds a comment. args: postId, parentCommentId (0), name, website (their profile), text (plain text: what they wrote),
	 * sourceKey (who they are there, eg. alice@example.social: their comments are kept under one commenter), approved (false:
	 * it waits in moderation even when the blog doesn't moderate comments). Returns the new comment's id. Throws when the post
	 * doesn't exist or take comments, or the spam list stops it.
	 */
	public numeric function addComment(required struct args) output="false" {
		var key = left(reReplace(lCase(toString(arguments.args.sourceKey ?: createUUID())), "[^a-z0-9._-]+", ".", "all"), 90);
		var approved = isBoolean(arguments.args.approved ?: "") and arguments.args.approved;
		return application.blog.comments.addComment(
			postId = int(val(arguments.args.postId ?: 0)),
			name = left(trim(toString(arguments.args.name ?: "Someone")), 125),
			// No address: comments from elsewhere get one that can't receive mail (.invalid), so nothing is ever sent to it.
			email = key & "@" & lCase(variables.name) & ".invalid",
			website = left(trim(toString(arguments.args.website ?: "")), 255),
			comments = toString(arguments.args.text ?: ""),
			subscribe = false,
			overrideModeration = approved,
			forceModeration = not approved,
			parentCommentId = int(val(arguments.args.parentCommentId ?: 0))
		);
	}

	/**
	 * @hint One comment: { id, postId, parentCommentId (the comment that starts its thread, or 0), text (as stored), html (as shown),
	 * name, website, approved, removed, byAdmin (written by someone signed in to the admin site), date }, or {} when there is none.
	 */
	public struct function getComment(required numeric commentId) output="false" {
		// An old comment with no Approved value is on the page, so it counts as approved (2026-12-21). Asked first: on Adobe ColdFusion
		// reading getApproved() makes it false, and the next save in the request would write that.
		var noApprovedValue = application.blog.comments.hasNoApprovedValue(int(val(arguments.commentId)));
		var comment = entityLoadByPK("Comment", javaCast("int", int(val(arguments.commentId))));
		var commenter = "";
		if (isNull(comment)) {
			return {};
		}
		commenter = comment.getCommenterRef();
		return {
			"id": comment.getCommentId(),
			"postId": isNull(comment.getPostRef()) ? 0 : comment.getPostRef().getPostId(),
			"parentCommentId": val(comment.getParentCommentRef() ?: 0),
			"text": toString(comment.getCommentString() ?: ""),
			"html": application.Udf.formatComment(toString(comment.getCommentString() ?: "")),
			"name": isNull(commenter) ? "" : toString(commenter.getFullName() ?: ""),
			"website": isNull(commenter) ? "" : toString(commenter.getWebsite() ?: ""),
			"approved": noApprovedValue or (isBoolean(comment.getApproved() ?: "") and comment.getApproved()),
			"removed": isBoolean(comment.getRemove() ?: "") and comment.getRemove(),
			"byAdmin": not isNull(comment.getUserRef()),
			"date": comment.getDatePosted()
		};
	}

	/**
	 * @hint Changes a comment's text (plain text, as for addComment). backToModeration: it stops showing until it's approved again.
	 */
	public boolean function changeComment(required numeric commentId, required string text, boolean backToModeration = false) output="false" {
		// Saving an old comment with no Approved value would write false and take it off the page (2026-12-21).
		var noApprovedValue = application.blog.comments.hasNoApprovedValue(int(val(arguments.commentId)));
		var comment = entityLoadByPK("Comment", javaCast("int", int(val(arguments.commentId))));
		if (isNull(comment)) {
			return false;
		}
		transaction {
			comment.setCommentString(encodeForHTML(arguments.text));
			if (arguments.backToModeration) {
				comment.setApproved(false);
			} else if (noApprovedValue) {
				comment.setApproved(true);
			}
			entitySave(comment);
		}
		try {
			application.blog.flushGalaxieCache(type = "comment", postId = comment.getPostRef().getPostId());
		} catch (any cacheError) {}
		return true;
	}

	/**
	 * @hint Takes a comment off the page (it is marked removed, as the comment window does).
	 */
	public boolean function removeComment(required numeric commentId) output="false" {
		// Saving an old comment with no Approved value would write false, and it stayed off the page when it was brought back (2026-12-21).
		var noApprovedValue = application.blog.comments.hasNoApprovedValue(int(val(arguments.commentId)));
		var comment = entityLoadByPK("Comment", javaCast("int", int(val(arguments.commentId))));
		if (isNull(comment)) {
			return false;
		}
		transaction {
			comment.setRemove(true);
			if (noApprovedValue) {
				comment.setApproved(true);
			}
			entitySave(comment);
		}
		try {
			application.blog.flushGalaxieCache(type = "comment", postId = comment.getPostRef().getPostId());
		} catch (any cacheError) {}
		return true;
	}

}
