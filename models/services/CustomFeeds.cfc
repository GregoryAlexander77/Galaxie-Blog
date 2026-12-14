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
*/
component displayName="CustomFeeds" output="false" hint="Custom feeds (2026-12-14): RSS feeds of the posts with some categories or tags, at <blog>/feed/<name>. Reached as application.blog.customFeeds." {

	variables.maxFeeds = 20;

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
				arrayAppend(feeds, {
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
	 * @hint What getPost needs to choose a feed's posts (getPostFromWhere.cfm anyCat and anyTag): nothing when neither is picked.
	 */
	public struct function postParams(required struct feed) output="false" {
		var out = {};
		if (arrayLen(arguments.feed.cats) or arrayLen(arguments.feed.tags)) {
			out.anyCat = arrayToList(arguments.feed.cats);
			out.anyTag = arrayToList(arguments.feed.tags);
		}
		return out;
	}

	/**
	 * @hint How many posts a feed with these categories and tags has: live blog posts (not pages), not left out of feeds (the post's
	 * Display on RSS box), with one of the categories or one of the tags; every such post when neither is given.
	 */
	public numeric function countPosts(any cats = [], any tags = []) output="false" {
		var catList = arrayToList(idArray(arguments.cats));
		var tagList = arrayToList(idArray(arguments.tags));
		var hql = "SELECT count(Post.PostId) FROM Post as Post WHERE Post.BlogRef = #int(application.BlogDbObj.getBlogId())#
			AND Post.Remove = :no AND Post.Released = :yes AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.IsBlogPost = :yes
			AND Post.Title IS NOT NULL AND Post.DatePosted IS NOT NULL AND (Post.DisplayOnRss IS NULL OR Post.DisplayOnRss = :yes)";
		var rows = [];
		if (len(catList) or len(tagList)) {
			hql &= " AND (1 = 0";
			if (len(catList)) {
				hql &= " OR Post.PostId IN (SELECT PostRef FROM PostCategoryLookup WHERE CategoryRef IN (#catList#))";
			}
			if (len(tagList)) {
				hql &= " OR Post.PostId IN (SELECT PostRef FROM PostTagLookup WHERE TagRef IN (#tagList#))";
			}
			hql &= ")";
		}
		try {
			rows = ormExecuteQuery(hql, { "yes": true, "no": false });
			return arrayLen(rows) ? val(rows[1]) : 0;
		} catch (any cfcatch) {
			cflog(file = "galaxieBlogErrors", type = "warning", text = "Custom feeds: the post count failed: #cfcatch.message#");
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
				"name": feed.name, "slug": feed.slug, "cats": feed.cats, "tags": feed.tags,
				"full": javaCast("boolean", feed.full), "show": javaCast("boolean", feed.show),
				"url": feedUrl(feed.slug), "count": javaCast("int", countPosts(feed.cats, feed.tags))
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
			arrayAppend(clean, {
				"name": name,
				"slug": slug,
				"cats": arrayFilter(idArray(structKeyExists(row, "cats") ? row.cats : []), function (id) { return structKeyExists(knownCats, id); }),
				"tags": arrayFilter(idArray(structKeyExists(row, "tags") ? row.tags : []), function (id) { return structKeyExists(knownTags, id); }),
				"full": structKeyExists(row, "full") and isBoolean(row.full) ? row.full : true,
				"show": structKeyExists(row, "show") and isBoolean(row.show) and row.show
			});
		}
		if (arrayLen(problems)) {
			return { "success": false, "message": "Please check the feeds marked in red.", "problems": problems };
		}
		oldCount = val(application.events.getSetting(0, "customFeedCount", "0"));
		for (n = 1; n le arrayLen(clean); n++) {
			application.events.setSetting(0, "customFeed_" & n & "_name", clean[n].name);
			application.events.setSetting(0, "customFeed_" & n & "_slug", clean[n].slug);
			application.events.setSetting(0, "customFeed_" & n & "_cats", arrayToList(clean[n].cats));
			application.events.setSetting(0, "customFeed_" & n & "_tags", arrayToList(clean[n].tags));
			application.events.setSetting(0, "customFeed_" & n & "_full", clean[n].full ? "1" : "0");
			application.events.setSetting(0, "customFeed_" & n & "_show", clean[n].show ? "1" : "0");
		}
		// The feeds that were deleted leave no settings behind.
		for (n = arrayLen(clean) + 1; n le oldCount; n++) {
			for (var part in ["name", "slug", "cats", "tags", "full", "show"]) {
				application.events.deleteSetting(0, "customFeed_" & n & "_" & part);
			}
		}
		application.events.setSetting(0, "customFeedCount", arrayLen(clean));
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
		for (row in ormExecuteQuery("SELECT new Map (E.#idField# as Id, E.#nameField# as Name) FROM #nameField# as E
				WHERE E.BlogRef = #int(application.BlogDbObj.getBlogId())# ORDER BY E.#nameField#")) {
			arrayAppend(out, { "id": javaCast("int", row["Id"]), "name": toString(row["Name"] ?: "") });
		}
		return out;
	}

}
