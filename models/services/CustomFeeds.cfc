/*
	Custom feeds (2026-12-14, owner: "allow blog authors to create custom RSS feeds. I have wanted this for awhile now"). An RSS feed of
	the blog's own posts chosen the same way Post to social media chooses which posts go to a network: a post is in a feed when it
	has one of the feed's categories or one of its tags; a feed with neither picked has every post. Made under Integrations > Custom
	feeds (admin/adminInterface/integrations.cfm, api/Integrations.cfc).

	Each feed has a name, an address (a short name such as photography), its categories and tags, the whole post or a summary, and
	"Show on the site". Its address is <blog>/feed/photography: the site's rewrite rule hands /feed/photography to index.cfm, and
	Application.cfc (customFeedRequest) answers it before the page starts. Without a rewrite rule (Blog Options, Server Rewrite Rule
	in place unticked), the address given out is <blog>/rss.cfm?feed=photography, which always works, with or without the rule;
	<blog>/index.cfm/feed/photography works too. rss.cfm makes the feed (Feeds.cfc generateRSS, with the posts filter below and the
	feed's own rel=self link); the blog's usual feeds (rss.cfm, ?mode2=cat, atom.cfm) are unchanged.

	A feed shown on the site is in the page head as <link rel="alternate" type="application/rss+xml"> (head.cfm), so feed readers
	find it from the blog's address, and in the sidebar's Subscribe box, under the email form (pods/subscribe.cfm).

	Settings in BlogEventSetting (post 0), like Your profiles, so there's no table to add. A value there is at most 500 characters,
	so each feed is several settings: customFeedCount, and for each feed n (1, 2... in the owner's order) customFeed_<n>_name,
	_slug, _cats and _tags (lists of ids), _full (1 or 0) and _show (1 or 0). Read once into application.galaxieCustomFeeds and kept
	until they are saved. Reached as application.blog.customFeeds.

	Each feed also has an id (customFeed_<n>_id) that stays the same when it is renamed or moved, for the posts' own picks below.
	A feed saved before ids existed goes by "s-" and its address until it is next saved.

	A post's own picks (2026-12-14, owner: "add an individual post to a feed or a group of feeds in the post editor"): Edit Post has a
	Feeds row, a tile for the blog's main feed (the post's Include in feed, Post.DisplayOnRss) and one for each custom feed. The custom
	tiles start from each feed's rule; when the author changes one, the post's picks are kept, one record a feed (the plugin record store,
	models/services/PluginRecords.cfc, owner "galaxie-customfeeds", kind postFeed, key <postId>-<feedId>, ref1 the feed's id, ref2 the
	post's id, body { in: true|false }). A pick of true puts the post in that feed even when the rule doesn't take it; false keeps it out
	even when the rule does. With no picks, the rule decides, and a post left out of the main feed is left out of the custom feeds too
	(as before). The feed itself (rss.cfm, getPostFromWhere.cfm) and the count in Integrations both go by the picks.
*/
component displayName="CustomFeeds" output="false" hint="Custom feeds (2026-12-14): RSS feeds of the posts with some categories or tags, at <blog>/feed/<name>. Reached as application.blog.customFeeds." {

	variables.maxFeeds = 20;
	variables.recordOwner = "galaxie-customfeeds";

	public any function init() output="false" {
		// Made again by a reinit: read the settings again too.
		structDelete(application, "galaxieCustomFeeds");
		return this;
	}

	// ********************************************************************************************
	//	Reading
	// ********************************************************************************************

	/**
	 * @hint Every feed in the owner's order: [{ name, slug, cats: [ids], tags: [ids], full, show }]. Read once and kept until saved.
	 */
	public array function getFeeds() output="false" {
		var feeds = [];
		var count = 0;
		var n = 0;
		if (structKeyExists(application, "galaxieCustomFeeds") and isArray(application.galaxieCustomFeeds)) {
			return application.galaxieCustomFeeds;
		}
		try {
			count = min(val(application.events.getSetting(0, "customFeedCount", "0")), variables.maxFeeds);
			for (n = 1; n le count; n++) {
				var slug = cleanSlug(application.events.getSetting(0, "customFeed_" & n & "_slug", ""));
				if (not len(slug)) {
					continue;
				}
				var feedId = lCase(trim(toString(application.events.getSetting(0, "customFeed_" & n & "_id", ""))));
				arrayAppend(feeds, {
					"id": reFind("^[a-z0-9-]{1,50}$", feedId) ? feedId : "s-" & slug,
					"name": toString(application.events.getSetting(0, "customFeed_" & n & "_name", slug)),
					"slug": slug,
					"cats": idArray(application.events.getSetting(0, "customFeed_" & n & "_cats", "")),
					"tags": idArray(application.events.getSetting(0, "customFeed_" & n & "_tags", "")),
					"full": application.events.getSetting(0, "customFeed_" & n & "_full", "1") eq "1",
					"show": application.events.getSetting(0, "customFeed_" & n & "_show", "0") eq "1"
				});
			}
		} catch (any cfcatch) {
			return [];
		}
		application.galaxieCustomFeeds = feeds;
		return feeds;
	}

	/**
	 * @hint The feed with this address (its short name), or an empty struct.
	 */
	public struct function findFeed(required string slug) output="false" {
		var feed = "";
		var wanted = lCase(trim(arguments.slug));
		if (not len(wanted) or len(wanted) gt 60) {
			return {};
		}
		for (feed in getFeeds()) {
			if (feed.slug eq wanted) {
				return feed;
			}
		}
		return {};
	}

	/**
	 * @hint A feed's address: <blog>/feed/<name> with a rewrite rule in place, <blog>/rss.cfm?feed=<name> without one.
	 */
	public string function feedUrl(required string slug) output="false" {
		var host = reReplace(application.blogHostUrl ?: "", "/+$", "");
		if (structKeyExists(application, "serverRewriteRuleInPlace") and isBoolean(application.serverRewriteRuleInPlace) and application.serverRewriteRuleInPlace) {
			return host & "/feed/" & arguments.slug;
		}
		return host & "/rss.cfm?feed=" & arguments.slug;
	}

	/**
	 * @hint The feeds ticked Show on the site, with their addresses and titles: [{ name, slug, url, title }].
	 */
	public array function getShownFeeds() output="false" {
		var out = [];
		var feed = "";
		for (feed in getFeeds()) {
			if (feed.show) {
				arrayAppend(out, { "name": feed.name, "slug": feed.slug, "url": feedUrl(feed.slug), "title": feedTitle(feed) });
			}
		}
		return out;
	}

	/**
	 * @hint The feed's title, in feed readers and the page head: the blog's name, a dash and the feed's name.
	 */
	public string function feedTitle(required struct feed) output="false" {
		var blogName = "";
		try {
			blogName = application.BlogDbObj.getBlogTitle();
		} catch (any cfcatch) {
			blogName = "";
		}
		return len(blogName) ? blogName & " - " & arguments.feed.name : arguments.feed.name;
	}

	/**
	 * @hint A <link rel="alternate"> for each feed shown on the site, for the page head, so feed readers find them from the blog's address.
	 */
	public string function headLinks() output="false" {
		var out = "";
		var feed = "";
		for (feed in getShownFeeds()) {
			// Only & < > and quotes encoded, so the title and address read as they are in the page source (encodeForHtmlAttribute also
			// encodes spaces, : and /).
			out &= '<link rel="alternate" type="application/rss+xml" title="' & replaceList(feed.title, "&,<,>,"",'", "&amp;,&lt;,&gt;,&quot;,&##39;") & '" href="' & replaceList(feed.url, "&,<,>,"",'", "&amp;,&lt;,&gt;,&quot;,&##39;") & '" />' & chr(10);
		}
		return out;
	}

	/**
	 * @hint What getPost needs to choose a feed's posts (getPostFromWhere.cfm): anyCat and anyTag (the rule; neither when it takes every
	 * post), feedAdd and feedDrop (the posts' own picks, lists of post ids) and customFeed.
	 */
	public struct function postParams(required struct feed) output="false" {
		var picks = feedPicks(arguments.feed.id ?: "");
		var out = { "customFeed": true, "feedAdd": arrayToList(picks.add), "feedDrop": arrayToList(picks.drop) };
		if (arrayLen(arguments.feed.cats) or arrayLen(arguments.feed.tags)) {
			out.anyCat = arrayToList(arguments.feed.cats);
			out.anyTag = arrayToList(arguments.feed.tags);
		}
		return out;
	}

	/**
	 * @hint The posts picked into a feed and out of it in Edit Post: { add: [post ids], drop: [post ids] }.
	 */
	public struct function feedPicks(required string feedId) output="false" {
		var out = { "add": [], "drop": [] };
		var row = "";
		if (not len(arguments.feedId)) {
			return out;
		}
		try {
			for (row in application.blog.pluginRecords.find(variables.recordOwner, "postFeed", { ref1: arguments.feedId, max: 1000 })) {
				if (reFind("^[0-9]{1,9}$", row._ref2 ?: "")) {
					if (structKeyExists(row, "in") and isBoolean(row["in"]) and row["in"]) {
						arrayAppend(out.add, int(row._ref2));
					} else {
						arrayAppend(out.drop, int(row._ref2));
					}
				}
			}
		} catch (any cfcatch) {
			cflog(file = "galaxieBlogErrors", type = "warning", text = (request.galaxieLogSite ?: "") & "Custom feeds: the posts' picks could not be read: #cfcatch.message#");
		}
		return out;
	}

	/**
	 * @hint For Edit Post's Feeds row: every feed ({ id, name, cats, tags }) and this post's own picks ({ chosen, feeds: { id: true|false } }).
	 */
	public struct function getPostState(required numeric postId) output="false" {
		var out = { "feeds": [], "chosen": javaCast("boolean", false), "picks": {} };
		var feed = "";
		var row = "";
		for (feed in getFeeds()) {
			arrayAppend(out.feeds, { "id": feed.id, "name": feed.name, "cats": feed.cats, "tags": feed.tags });
		}
		if (arguments.postId gt 0 and arrayLen(out.feeds)) {
			try {
				for (row in application.blog.pluginRecords.find(variables.recordOwner, "postFeed", { ref2: int(arguments.postId), max: 1000 })) {
					out.picks[row._ref1] = javaCast("boolean", structKeyExists(row, "in") and isBoolean(row["in"]) and row["in"]);
					out.chosen = javaCast("boolean", true);
				}
			} catch (any cfcatch) {}
		}
		return out;
	}

	/**
	 * @hint Saves a post's own picks from Edit Post: picks = { chosen, feeds: { feedId: true|false } }. Not chosen ("Use the feed rules")
	 * removes them, so the feeds' rules decide again.
	 */
	public void function savePostPicks(required numeric postId, required struct picks) output="false" {
		var feed = "";
		var id = int(arguments.postId);
		var wanted = isStruct(arguments.picks.feeds ?: "") ? arguments.picks.feeds : {};
		if (id le 0) {
			return;
		}
		application.blog.pluginRecords.deleteMany(variables.recordOwner, "postFeed", { ref2: id });
		if (not (isBoolean(arguments.picks.chosen ?: "") and arguments.picks.chosen)) {
			return;
		}
		for (feed in getFeeds()) {
			if (structKeyExists(wanted, feed.id) and isBoolean(wanted[feed.id])) {
				application.blog.pluginRecords.save(variables.recordOwner, "postFeed", id & "-" & feed.id, { "in": javaCast("boolean", wanted[feed.id]) }, { ref1: feed.id, ref2: id });
			}
		}
	}

	/**
	 * @hint How many posts a feed with these categories and tags has: live blog posts (not pages), in the main feed (the post's
	 * Include in feed), with one of the categories or one of the tags (every such post when neither is given); and, for a saved feed
	 * (feedId), the posts picked into it in Edit Post, less the ones picked out of it.
	 */
	public numeric function countPosts(any cats = [], any tags = [], string feedId = "") output="false" {
		var catList = arrayToList(idArray(arguments.cats));
		var tagList = arrayToList(idArray(arguments.tags));
		var picks = feedPicks(arguments.feedId);
		var hql = "SELECT count(Post.PostId) FROM Post as Post WHERE Post.BlogRef.BlogId = #int(application.BlogDbObj.getBlogId())#
			AND Post.Remove = :no AND Post.Released = :yes AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.IsBlogPost = :yes
			AND Post.Title IS NOT NULL AND Post.DatePosted IS NOT NULL";
		var rule = "(Post.DisplayOnRss IS NULL OR Post.DisplayOnRss = :yes)";
		var rows = [];
		if (len(catList) or len(tagList)) {
			rule &= " AND (1 = 0";
			if (len(catList)) {
				rule &= " OR Post.PostId IN (SELECT PostCategoryLookup.PostRef.PostId FROM PostCategoryLookup as PostCategoryLookup WHERE PostCategoryLookup.CategoryRef.CategoryId IN (#catList#))";
			}
			if (len(tagList)) {
				rule &= " OR Post.PostId IN (SELECT PostTagLookup.PostRef.PostId FROM PostTagLookup as PostTagLookup WHERE PostTagLookup.TagRef.TagId IN (#tagList#))";
			}
			rule &= ")";
		}
		hql &= " AND ((" & rule & ")" & (arrayLen(picks.add) ? " OR Post.PostId IN (#arrayToList(picks.add)#)" : "") & ")";
		if (arrayLen(picks.drop)) {
			hql &= " AND Post.PostId NOT IN (#arrayToList(picks.drop)#)";
		}
		try {
			rows = ormExecuteQuery(hql, { "yes": true, "no": false });
			return arrayLen(rows) ? val(rows[1]) : 0;
		} catch (any cfcatch) {
			cflog(file = "galaxieBlogErrors", type = "warning", text = (request.galaxieLogSite ?: "") & "Custom feeds: the post count failed: #cfcatch.message#");
			return 0;
		}
	}

	// ********************************************************************************************
	//	The Integrations window
	// ********************************************************************************************

	/**
	 * @hint The feeds with their addresses and how many posts each has, the blog's categories and tags, and the start of an address.
	 */
	public struct function getForAdmin() output="false" {
		var out = { "feeds": [], "categories": namedRows("Category"), "tags": namedRows("Tag"), "max": javaCast("int", variables.maxFeeds), "addressStart": "", "rewrite": javaCast("boolean", false) };
		var feed = "";
		out.rewrite = javaCast("boolean", structKeyExists(application, "serverRewriteRuleInPlace") and isBoolean(application.serverRewriteRuleInPlace) and application.serverRewriteRuleInPlace);
		out.addressStart = reReplace(feedUrl("x"), "x$", "");
		for (feed in getFeeds()) {
			arrayAppend(out.feeds, {
				"id": feed.id, "name": feed.name, "slug": feed.slug, "cats": feed.cats, "tags": feed.tags,
				"full": javaCast("boolean", feed.full), "show": javaCast("boolean", feed.show),
				"url": feedUrl(feed.slug), "count": javaCast("int", countPosts(feed.cats, feed.tags, feed.id))
			});
		}
		return out;
	}

	/**
	 * @hint Saves every feed at once, in this order. typed: [{ name, slug, cats, tags, full, show }]. A row with a problem stops the save,
	 * and is named in problems ({ index (from 0), field, message }), so nothing is half saved. { success, message, problems }.
	 */
	public struct function save(required array typed) output="false" {
		var problems = [];
		var clean = [];
		var seen = {};
		var i = 0;
		var row = "";
		var name = "";
		var slug = "";
		var oldCount = 0;
		var n = 0;
		var knownCats = idSet("Category");
		var knownTags = idSet("Tag");
		var ids = {};
		var oldIds = {};
		var nextId = val(application.events.getSetting(0, "customFeedNextId", "0"));
		var feedId = "";
		var rowCats = [];
		var rowTags = [];
		var rowFull = true;
		var rowShow = false;
		var cleanRow = {};
		if (arrayLen(arguments.typed) gt variables.maxFeeds) {
			return { "success": false, "message": "A blog can have up to #variables.maxFeeds# custom feeds.", "problems": [] };
		}
		for (i = 1; i le arrayLen(arguments.typed); i++) {
			row = isStruct(arguments.typed[i]) ? arguments.typed[i] : {};
			// structKeyExists, not ?: (Adobe ColdFusion's ?: also takes false as missing, so "A summary" was saved as the whole post).
			name = left(trim(reReplace(structKeyExists(row, "name") ? toString(row.name) : "", "[\r\n\t<>]", " ", "all")), 60);
			slug = cleanSlug(structKeyExists(row, "slug") and len(trim(toString(row.slug))) ? row.slug : name);
			if (not len(name)) {
				arrayAppend(problems, { "index": i - 1, "field": "name", "message": "Give the feed a name." });
				continue;
			}
			if (not len(slug)) {
				arrayAppend(problems, { "index": i - 1, "field": "slug", "message": "The address needs a letter or a number." });
				continue;
			}
			if (structKeyExists(seen, slug)) {
				arrayAppend(problems, { "index": i - 1, "field": "slug", "message": "Another feed has this address. Choose another." });
				continue;
			}
			seen[slug] = true;
			// The feed's id: the one it had (sent back by Integrations), or a new one.
			feedId = lCase(trim(structKeyExists(row, "id") ? toString(row.id) : ""));
			if (not reFind("^[a-z0-9-]{1,50}$", feedId) or structKeyExists(ids, feedId)) {
				nextId++;
				feedId = "f" & nextId;
			}
			ids[feedId] = true;
			// Worked out first, then the struct made from them (2026-12-14): Adobe ColdFusion 2023 can't compile a closure inside a
			// struct written in a function's arguments ("Either argument or name is missing"), so GA couldn't start custom feeds.
			rowCats = arrayFilter(idArray(structKeyExists(row, "cats") ? row.cats : []), function (id) { return structKeyExists(knownCats, id); });
			rowTags = arrayFilter(idArray(structKeyExists(row, "tags") ? row.tags : []), function (id) { return structKeyExists(knownTags, id); });
			rowFull = structKeyExists(row, "full") and isBoolean(row.full) ? row.full : true;
			rowShow = structKeyExists(row, "show") and isBoolean(row.show) and row.show;
			cleanRow = { "id": feedId, "name": name, "slug": slug, "cats": rowCats, "tags": rowTags, "full": rowFull, "show": rowShow };
			arrayAppend(clean, cleanRow);
		}
		if (arrayLen(problems)) {
			return { "success": false, "message": "Please check the feeds marked in red.", "problems": problems };
		}
		oldCount = val(application.events.getSetting(0, "customFeedCount", "0"));
		for (row in getFeeds()) {
			oldIds[row.id] = true;
		}
		for (n = 1; n le arrayLen(clean); n++) {
			application.events.setSetting(0, "customFeed_" & n & "_id", clean[n].id);
			application.events.setSetting(0, "customFeed_" & n & "_name", clean[n].name);
			application.events.setSetting(0, "customFeed_" & n & "_slug", clean[n].slug);
			application.events.setSetting(0, "customFeed_" & n & "_cats", arrayToList(clean[n].cats));
			application.events.setSetting(0, "customFeed_" & n & "_tags", arrayToList(clean[n].tags));
			application.events.setSetting(0, "customFeed_" & n & "_full", clean[n].full ? "1" : "0");
			application.events.setSetting(0, "customFeed_" & n & "_show", clean[n].show ? "1" : "0");
		}
		// The feeds that were deleted leave no settings behind.
		for (n = arrayLen(clean) + 1; n le oldCount; n++) {
			for (var part in ["id", "name", "slug", "cats", "tags", "full", "show"]) {
				application.events.deleteSetting(0, "customFeed_" & n & "_" & part);
			}
		}
		application.events.setSetting(0, "customFeedCount", arrayLen(clean));
		application.events.setSetting(0, "customFeedNextId", nextId);
		// A deleted feed's picks in posts go with it.
		for (feedId in oldIds) {
			if (not structKeyExists(ids, feedId)) {
				try {
					application.blog.pluginRecords.deleteMany(variables.recordOwner, "postFeed", { ref1: feedId });
				} catch (any cfcatch) {}
			}
		}
		structDelete(application, "galaxieCustomFeeds");
		// The page head and the Subscribe box are in the page cache.
		try {
			application.blog.flushGalaxieCache(type = "all");
		} catch (any flushError) {}
		structDelete(application, "galaxieCache");
		return { "success": true, "message": "Saved.", "problems": [] };
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	/**
	 * @hint An address's short name: lower case letters, numbers and dashes, at most 40 (Photography & Travel becomes photography-travel).
	 */
	public string function cleanSlug(required string typed) output="false" {
		var slug = lCase(trim(arguments.typed));
		slug = reReplace(slug, "[^a-z0-9]+", "-", "all");
		slug = reReplace(slug, "^-+|-+$", "", "all");
		return reReplace(left(slug, 40), "-+$", "");
	}

	/**
	 * @hint Whole positive numbers from a list or an array, each once.
	 */
	private array function idArray(any values) output="false" {
		var out = [];
		var value = "";
		var list = isArray(arguments.values) ? arguments.values : listToArray(isNull(arguments.values) ? "" : toString(arguments.values));
		for (value in list) {
			value = trim(toString(value));
			if (reFind("^[0-9]{1,9}$", value) and val(value) gt 0 and not arrayFind(out, int(value))) {
				arrayAppend(out, int(value));
			}
		}
		return out;
	}

	private struct function idSet(required string entity) output="false" {
		var out = {};
		var row = "";
		for (row in namedRows(arguments.entity)) {
			out[row.id] = true;
		}
		return out;
	}

	/**
	 * @hint The blog's categories or tags, by name: [{ id, name }].
	 */
	private array function namedRows(required string entity) output="false" {
		var out = [];
		var row = "";
		var nameField = arguments.entity eq "Tag" ? "Tag" : "Category";
		var idField = arguments.entity eq "Tag" ? "TagId" : "CategoryId";
		for (row in ormExecuteQuery("SELECT new Map (E.#idField# as Id, E.#nameField#Name as Name) FROM #nameField# as E
				WHERE E.BlogRef.BlogId = #int(application.BlogDbObj.getBlogId())# ORDER BY E.#nameField#Name")) {
			arrayAppend(out, { "id": javaCast("int", row["Id"]), "name": toString(row["Name"] ?: "") });
		}
		return out;
	}

}
