component displayName="FeedImporter" output="false" hint="Reads a blog's RSS or Atom feed and writes a Galaxie Blog package's content for BlogPackage.cfc to import (2026-11-19, owner: 'it would be a nice have to populate our test sites'). Works with almost any blog without a key or an export file. Posts with their title, date, author, categories and text, and the pictures in them on the blog's own site. Goes back through older posts where the feed allows it: Atom's next link, WordPress's ?paged=, and Galaxie's own ?page=. Each post gets a stable UUID from its id in the feed (BlogPackage.uuidFromKey), so importing the same feed again updates instead of copying. Old addresses are not kept: the posts still belong to the blog they came from." {

	/*
		What a feed can't give: comments, drafts, pages, and (on many blogs) the whole post. When a feed has only a summary, the summary is
		what comes in, and the summary at the end says how many. A Galaxie feed is read with mode=full, which has the whole post.
		Dates are moved into this blog's time. Pictures on the feed's own site are copied to enclosures/feeds/<site>/ when that's chosen.
		2026-11-21: converted from tags to script (no change in what it does).
	*/

	variables.maxPages = 200;

	public any function init() output="false" {
		return this;
	}

	public struct function build(
		required string feedUrl,
		boolean downloadPictures="true",
		boolean allPages="true" hint="Go back through older posts where the feed allows it."
	) output="false"
			hint="Reads the feed (and its older pages) and starts an import job. Returns BlogPackage.openContent's { jobId, preview }." {
		var packager = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.BlogPackage" : "models.BlogPackage").init();
		var address = trim(arguments.feedUrl);
		var first = {};
		var page = {};
		var items = [];
		var seen = {};
		var item = "";
		var added = 0;
		var nextUrl = "";
		var pagesRead = 1;
		var kind = "";
		var siteUrl = "";
		var host = "";
		var hosts = [];
		var prefix = "";
		var pkg = "";
		var remote = {};
		var authors = {};
		var categories = {};
		var summaries = 0;
		var notes = [];
		var post = "";
		var started = getTickCount();
		var stoppedEarly = false;

		variables.packager = packager;
		if (not reFindNoCase("^https?://[^/\s]+", address)) {
			throw(type="GalaxiePackage", message="Paste the feed's whole address, starting with https://. For example https://example.com/feed/ or https://example.com/rss.cfm.");
		}
		first = readPage(address);
		kind = first.generator;
		// A Galaxie feed sends a short version of each post unless asked for the whole one.
		if (kind eq "galaxie" and not reFindNoCase("[?&]mode=full", address)) {
			address = address & (find("?", address) ? "&" : "?") & "mode=full";
			first = readPage(address);
		}
		siteUrl = reReplace(len(first.siteUrl) ? first.siteUrl : reReplaceNoCase(address, "^(https?://[^/]+).*$", "\1"), "/+$", "");
		host = lCase(reReplaceNoCase(siteUrl, "^https?://([^/:]+).*$", "\1"));
		prefix = "feed:" & host & ":";
		if (len(host)) {
			arrayAppend(hosts, host);
			arrayAppend(hosts, left(host, 4) eq "www." ? mid(host, 5, len(host)) : "www." & host);
		}
		variables.siteOrigin = reReplaceNoCase(siteUrl, "^(https?://[^/]+).*$", "\1");

		for (item in first.items) {
			if (not structKeyExists(seen, item.id)) {
				seen[item.id] = true;
				arrayAppend(items, item);
			}
		}

		/* Older posts: Atom's next link, WordPress's ?paged=2, Galaxie's ?page=2. Stops at a page with nothing new, a page that isn't
		there (WordPress answers 404 after the last one), or after a few minutes. */
		if (arguments.allPages) {
			page = first;
			for (local.n = 2; local.n <= variables.maxPages; local.n++) {
				if (len(page.nextLink)) {
					nextUrl = page.nextLink;
				} else if (kind eq "wordpress") {
					nextUrl = reReplaceNoCase(address, "([?&])paged=\d+&?", "\1") & (find("?", reReplaceNoCase(address, "([?&])paged=\d+&?", "\1")) ? "&" : "?") & "paged=" & local.n;
				} else if (kind eq "galaxie") {
					nextUrl = reReplaceNoCase(address, "([?&])page=\d+&?", "\1") & (find("?", reReplaceNoCase(address, "([?&])page=\d+&?", "\1")) ? "&" : "?") & "page=" & local.n;
				} else {
					break;
				}
				nextUrl = reReplace(nextUrl, "[?&]$", "");
				if (getTickCount() - started gt 240000) {
					stoppedEarly = true;
					break;
				}
				try {
					page = readPage(nextUrl);
				} catch (any cfcatch) {
					break;
				}
				added = 0;
				for (item in page.items) {
					if (not structKeyExists(seen, item.id)) {
						seen[item.id] = true;
						arrayAppend(items, item);
						added++;
					}
				}
				if (not added) {
					break;
				}
				pagesRead++;
			}
		}

		if (not arrayLen(items)) {
			throw(type="GalaxiePackage", message="That feed has no posts in it.");
		}

		pkg = { "format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": application.blog.getVersion(),
			"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
			"source": { "type": "feed", "title": first.title, "url": siteUrl, "downloadHosts": arguments.downloadPictures ? hosts : [] },
			"authors": [], "categories": [], "tags": [], "media": [], "posts": [], "commenters": [], "comments": [], "files": [], "remoteFiles": [] };

		for (item in items) {
			local.key = prefix & "post:" & lCase(left(item.id, 400));
			local.body = cleanContent(len(item.content) ? item.content : item.summary, hosts, arguments.downloadPictures, remote);
			// No separate full text: Galaxie's own feed (read with mode=full) and many others put the whole post in the description.
			if (not len(item.content) and kind neq "galaxie") {
				summaries++;
			}
			// Galaxie's <more/> and WordPress's <!--more--> mark where the rest of the post starts.
			local.more = "";
			local.morePos = reFindNoCase("<more\s*/?>(</more>)?|<!--more(.*?)-->", local.body, 1, true);
			if (local.morePos.pos[1]) {
				local.more = trim(mid(local.body, local.morePos.pos[1] + local.morePos.len[1], len(local.body)));
				local.body = local.morePos.pos[1] gt 1 ? trim(left(local.body, local.morePos.pos[1] - 1)) : "";
			}
			local.date = item.date;
			post = { "key": local.key, "authorKey": "", "enclosureKey": "", "categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [],
				"fields": {
					"PostUuid": packager.uuidFromKey(local.key),
					"Title": left(decodeText(item.title), 125),
					"PostAlias": aliasOf(slugOf(item.link), item.title),
					"Description": describe(item.summary, local.body),
					"Body": local.body, "MoreBody": local.more,
					"DatePosted": local.date, "BlogSortDate": local.date, "Date": local.date,
					"Released": "1", "AllowComment": "1", "Promote": "0", "IsBlogPost": "1", "IsPage": "0", "Remove": "0", "DisplayOnRss": "1"
				} };
			if (len(item.author)) {
				local.authorKey = prefix & "user:" & lCase(item.author);
				if (not structKeyExists(authors, local.authorKey)) {
					authors[local.authorKey] = true;
					arrayAppend(pkg.authors, { "key": local.authorKey, "userName": "", "displayName": item.author, "fullName": item.author, "firstName": "", "lastName": "", "email": "" });
				}
				post.authorKey = local.authorKey;
			}
			for (local.cat in item.categories) {
				local.alias = aliasOf("", local.cat);
				// The key as it always was made, so importing a feed again finds its categories. A name without letters or digits of
				// ours (Chinese, Russian) is its own key; the import gives it an address.
				local.catKey = left(application.blog.makeAlias(decodeText(local.cat)), 95);
				if (not len(local.catKey)) {
					local.catKey = lCase(trim(decodeText(local.cat)));
				}
				if (not len(local.catKey)) {
					continue;
				}
				local.catKey = prefix & "category:" & local.catKey;
				if (not structKeyExists(categories, local.catKey)) {
					categories[local.catKey] = true;
					arrayAppend(pkg.categories, { "key": local.catKey, "parentKey": "",
						"fields": { "Category": left(decodeText(local.cat), 125), "CategoryAlias": local.alias, "CategoryDesc": "", "Date": isoNow() } });
				}
				if (not arrayFind(post.categories, local.catKey)) {
					arrayAppend(post.categories, local.catKey);
				}
			}
			// A picture sent with the post (enclosure, media:content, media:thumbnail) is its cover, when it's on the blog's own site.
			if (len(item.picture) and arguments.downloadPictures) {
				local.picture = pictureFor(absolute(item.picture), hosts, true, remote);
				if (left(local.picture, 22) eq "{{galaxie-enclosures}}") {
					arrayAppend(pkg.media, { "key": local.key & ":cover", "mediaType": "image", "mimeType": mimeOf(local.picture),
						"fields": { "MediaUrl": local.picture, "MediaPath": local.picture, "MediaTitle": left(decodeText(item.title), 125), "Date": local.date } });
					post.enclosureKey = local.key & ":cover";
				}
			}
			arrayAppend(pkg.posts, post);
		}

		for (local.rel in remote) {
			arrayAppend(pkg.remoteFiles, { "url": remote[local.rel], "rel": local.rel });
		}
		arrayAppend(notes, "Read " & pagesRead & (pagesRead eq 1 ? " page" : " pages") & " of the feed: " & arrayLen(items) & (arrayLen(items) eq 1 ? " post." : " posts."));
		if (not arguments.allPages or (pagesRead eq 1 and not len(first.nextLink) and not listFind("wordpress,galaxie", kind))) {
			arrayAppend(notes, "A feed only lists a blog's newest posts, so older ones may not be here.");
		}
		if (stoppedEarly) {
			arrayAppend(notes, "Reading stopped after a few minutes, so the oldest posts may not be here. Importing the same feed again adds the rest of what it can reach without copying what's here.");
		}
		if (summaries) {
			if (kind eq "wordpress") {
				arrayAppend(notes, summaries & (summaries eq 1 ? " post had" : " posts had") & " only a summary in the feed, so that's what came in. In WordPress, Settings > Reading > ""For each post in a feed, include"" set to Full text sends whole posts.");
			} else {
				arrayAppend(notes, summaries & (summaries eq 1 ? " post came" : " posts came") & " from the feed's description. If they look short, that blog's feed only sends a summary of each post.");
			}
		}
		arrayAppend(notes, "Feeds don't carry comments, drafts or pages, so none came in.");
		if (not arguments.downloadPictures) {
			arrayAppend(notes, "The pictures were left on the old site, as you chose. The posts show them only while that site is up.");
		}
		pkg["notes"] = notes;
		return packager.openContent(pkg);
	}

	/* //***********************************************************************************************
		Reading a feed
	//************************************************************************************************ */

	private struct function readPage(
		required string address
	) output="false"
			hint="One page of a feed: { title, siteUrl, generator (galaxie, wordpress or other), nextLink, items: [{ id, title, link, date, author, categories, content, summary, picture }] }." {
		var got = "";
		var text = "";
		var doc = "";
		var root = "";
		var out = { title: "", siteUrl: "", generator: "other", nextLink: "", items: [] };
		var node = "";
		var nodes = [];
		var gen = "";
		cfhttp(url="#arguments.address#", method="get", result="got", timeout="30", charset="utf-8", redirect="true", useragent="Mozilla/5.0 (compatible; Galaxie Blog feed import)") {
			cfhttpparam(type="header", name="Accept", value="application/rss+xml, application/atom+xml, application/rdf+xml, application/xml, text/xml, */*");
		}
		if (left(got.statusCode ?: "", 3) neq "200") {
			throw(type="GalaxiePackage", message="The feed couldn't be read: the site answered #encodeForHtml(got.statusCode ?: 'nothing')#. Check the address.");
		}
		// Anything before the XML (a byte order mark, white space) would stop it being read.
		text = reReplace(toString(got.fileContent), "^[^<]+", "");
		try {
			doc = xmlParse(text);
		} catch (any cfcatch) {
			throw(type="GalaxiePackage", message="That address isn't a feed. On most blogs it's the address of the blog followed by /feed/, /rss, /rss.cfm or /atom.cfm.");
		}
		root = doc.xmlRoot;

		if (listLast(root.xmlName, ":") eq "feed") {
			// Atom
			out.title = textOf(root, "title");
			out.siteUrl = linkOf(root, "alternate");
			out.nextLink = linkOf(root, "next");
			gen = textOf(root, "generator");
			for (node in root.xmlChildren) {
				if (listLast(node.xmlName, ":") eq "entry") {
					arrayAppend(out.items, atomItem(node));
				}
			}
		} else if (listLast(root.xmlName, ":") eq "rss" or listLast(root.xmlName, ":") eq "RDF") {
			// RSS 2.0 (items in the channel) and RSS 1.0 (items beside it)
			local.channel = "";
			for (node in root.xmlChildren) {
				if (listLast(node.xmlName, ":") eq "channel") {
					local.channel = node;
					break;
				}
			}
			if (not isSimpleValue(local.channel)) {
				out.title = textOf(local.channel, "title");
				out.siteUrl = textOf(local.channel, "link");
				gen = textOf(local.channel, "generator");
				out.nextLink = linkOf(local.channel, "next");
				for (node in local.channel.xmlChildren) {
					if (node.xmlName eq "item") {
						arrayAppend(out.items, rssItem(node));
					}
				}
			}
			for (node in root.xmlChildren) {
				if (listLast(node.xmlName, ":") eq "item") {
					arrayAppend(out.items, rssItem(node));
				}
			}
		} else {
			throw(type="GalaxiePackage", message="That address isn't an RSS or Atom feed.");
		}
		if (findNoCase("galaxie", gen)) {
			out.generator = "galaxie";
		} else if (findNoCase("wordpress", gen)) {
			out.generator = "wordpress";
		}
		return out;
	}

	private struct function rssItem(
		required any node
	) output="false" {
		var child = "";
		var item = { id: "", title: textOf(arguments.node, "title"), link: textOf(arguments.node, "link"), date: "", author: "", categories: [],
			content: textOf(arguments.node, "content:encoded"), summary: textOf(arguments.node, "description"), picture: "" };
		item.id = firstOf(textOf(arguments.node, "guid"), item.link, item.title);
		item.date = feedDate(firstOf(textOf(arguments.node, "pubDate"), textOf(arguments.node, "dc:date")));
		// dc:creator is a name; RSS's own author is often "email (Name)".
		item.author = firstOf(textOf(arguments.node, "dc:creator"), reReplace(reReplace(textOf(arguments.node, "author"), "^.*\((.*)\)\s*$", "\1"), "^\S+@\S+$", ""));
		for (child in arguments.node.xmlChildren) {
			if (child.xmlName eq "category" and len(trim(child.xmlText))) {
				arrayAppend(item.categories, trim(child.xmlText));
			} else if (child.xmlName eq "dc:subject" and len(trim(child.xmlText))) {
				arrayAppend(item.categories, trim(child.xmlText));
			} else if (not len(item.picture) and child.xmlName eq "enclosure" and reFindNoCase("^image/", child.xmlAttributes.type ?: "")) {
				item.picture = child.xmlAttributes.url ?: "";
			} else if (not len(item.picture) and listFindNoCase("media:content,media:thumbnail", child.xmlName) and (reFindNoCase("^image", child.xmlAttributes.medium ?: child.xmlAttributes.type ?: "image") )) {
				item.picture = child.xmlAttributes.url ?: "";
			}
		}
		return item;
	}

	private struct function atomItem(
		required any node
	) output="false" {
		var child = "";
		var item = { id: textOf(arguments.node, "id"), title: textOf(arguments.node, "title"), link: linkOf(arguments.node, "alternate"), date: "", author: "", categories: [],
			content: "", summary: "", picture: "" };
		item.date = feedDate(firstOf(textOf(arguments.node, "published"), textOf(arguments.node, "updated")));
		for (child in arguments.node.xmlChildren) {
			switch (listLast(child.xmlName, ':')) {
				case "content":
					item.content = atomText(child);
					break;
				case "summary":
					item.summary = atomText(child);
					break;
				case "author":
					if (not len(item.author)) {
						item.author = textOf(child, "name");
					}
					break;
				case "category":
					local.c = firstOf(child.xmlAttributes.label ?: "", child.xmlAttributes.term ?: "");
					if (len(local.c)) {
						arrayAppend(item.categories, local.c);
					}
					break;
				case "link":
					if (not len(item.picture) and (child.xmlAttributes.rel ?: "") eq "enclosure" and reFindNoCase("^image/", child.xmlAttributes.type ?: "")) {
						item.picture = child.xmlAttributes.href ?: "";
					}
					break;
			}
		}
		if (not len(item.id)) {
			item.id = firstOf(item.link, item.title);
		}
		return item;
	}

	private string function atomText(
		required any node
	) output="false"
			hint="An Atom content or summary as HTML: type html is escaped HTML, type xhtml is markup inside a div, type text is plain text." {
		var type = lCase(arguments.node.xmlAttributes.type ?: "text");
		var out = "";
		var child = "";
		if (type eq "xhtml") {
			for (child in arguments.node.xmlChildren) {
				out &= reReplace(toString(child), "<\?xml[^>]*\?>", "");
			}
			// The wrapping div and the XHTML namespace aren't part of the post.
			out = reReplaceNoCase(out, "^\s*<div[^>]*>([\s\S]*)</div>\s*$", "\1");
			out = reReplace(out, "\s+xmlns(:\w+)?=""[^""]*""", "", "all");
			return trim(out);
		}
		out = len(trim(arguments.node.xmlText)) ? trim(arguments.node.xmlText) : (structKeyExists(arguments.node, "xmlCdata") ? trim(arguments.node.xmlCdata) : "");
		if (type eq "text" and len(out)) {
			out = textToHtml(out);
		}
		return out;
	}

	private string function linkOf(
		required any node,
		required string rel
	) output="false"
			hint="The href of an Atom link with this rel (alternate is also a link with no rel), or an empty string." {
		var child = "";
		for (child in arguments.node.xmlChildren) {
			if (listLast(child.xmlName, ":") eq "link" and structKeyExists(child.xmlAttributes, "href")) {
				if ((child.xmlAttributes.rel ?: "alternate") eq arguments.rel) {
					return trim(child.xmlAttributes.href);
				}
			}
		}
		return "";
	}

	/* //***********************************************************************************************
		Content
	//************************************************************************************************ */

	private string function cleanContent(
		required string text,
		required array hosts,
		required boolean download,
		required struct remote
	) output="false"
			hint="A post's text from the feed: plain text gets paragraphs, addresses from the site's root (/...) get the site in front, and the site's own pictures are pointed at their copies here." {
		var out = trim(arguments.text);
		var found = "";
		var pos = 1;
		var address = "";
		if (not len(out)) {
			return "";
		}
		if (not reFind("<[a-zA-Z/!]", out)) {
			out = textToHtml(out);
		}
		// src="/enclosures/a.jpg" means the old site's address.
		if (len(variables.siteOrigin ?: "")) {
			out = reReplaceNoCase(out, "(\s(src|href|poster)\s*=\s*[""'])/(?!/)", "\1" & variables.siteOrigin & "/", "all");
		}
		if (arguments.download and arrayLen(arguments.hosts)) {
			pos = 1;
			while (true) {
				found = reFindNoCase("(https?:)?//([a-z0-9.-]+)(:[0-9]+)?/[^""'\s<>()?##]+\.(jpe?g|png|gif|webp|svg|avif)", out, pos, true);
				if (not found.pos[1]) {
					break;
				}
				address = mid(out, found.pos[1], found.len[1]);
				if (arrayFindNoCase(arguments.hosts, mid(out, found.pos[3], found.len[3]))) {
					local.picture = pictureFor((left(address, 2) eq "//" ? "https:" : "") & address, arguments.hosts, true, arguments.remote);
					if (local.picture neq address) {
						out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & local.picture & mid(out, found.pos[1] + found.len[1], len(out));
						pos = found.pos[1] + len(local.picture);
						continue;
					}
				}
				pos = found.pos[1] + found.len[1];
			}
		}
		return out;
	}

	private string function pictureFor(
		required string address,
		required array hosts,
		required boolean download,
		required struct remote
	) output="false"
			hint="For a picture on the blog's own site: notes it for download and returns its package address ({{galaxie-enclosures}}/feeds/<site>/<path>). Any other address comes back as it was." {
		var host = lCase(reReplaceNoCase(arguments.address, "^https?://([^/:]+).*$", "\1"));
		var path = "";
		var rel = "";
		if (not arguments.download or not arrayFindNoCase(arguments.hosts, host)) {
			return arguments.address;
		}
		path = listFirst(reReplaceNoCase(arguments.address, "^https?://[^/]+/", "") & " ", "?##");
		path = trim(urlDecode(path));
		rel = "enclosures/feeds/" & reReplace(arguments.hosts[1], "[^a-z0-9.-]", "-", "all") & "/" & reReplace(reReplace(path, "[^A-Za-z0-9/_.()+~-]", "-", "all"), "/{2,}", "/", "all");
		if (not variables.packager.isSafeEnclosurePath(rel)) {
			return arguments.address;
		}
		arguments.remote[rel] = listFirst(arguments.address, "?##");
		return "{{galaxie-enclosures}}/" & mid(rel, len("enclosures/") + 1, len(rel));
	}

	private string function textToHtml(
		required string text
	) output="false"
			hint="Plain text as paragraphs, escaped." {
		var parts = [];
		var part = "";
		for (part in listToArray(reReplace(replace(arguments.text, chr(13), '', 'all'), '\n\s*\n', chr(30), 'all'), chr(30))) {
			if (len(trim(part))) {
				arrayAppend(parts, "<p>" & replace(replaceList(trim(part), "&,<,>", "&amp;,&lt;,&gt;"), chr(10), "<br>", "all") & "</p>");
			}
		}
		return arrayToList(parts, chr(10));
	}

	private string function describe(
		required string summary,
		required string body
	) output="false"
			hint="The summary, else the start of the text, as plain text of at most 160 characters." {
		var text = len(trim(arguments.summary)) ? arguments.summary : arguments.body;
		text = trim(reReplace(reReplace(text, "<[^>]*>", " ", "all"), "\s+", " ", "all"));
		text = decodeText(text);
		if (len(text) gt 160) {
			text = left(text, 157);
			text = reReplace(text, "\s+\S*$", "") & "...";
		}
		return text;
	}

	// ***********************************************************************************************
	//	Small helpers
	// ************************************************************************************************

	private string function absolute(
		required string address
	) output="false" {
		if (left(arguments.address, 2) eq "//") {
			return "https:" & arguments.address;
		}
		if (left(arguments.address, 1) eq "/" and len(variables.siteOrigin ?: "")) {
			return variables.siteOrigin & arguments.address;
		}
		return arguments.address;
	}

	private string function slugOf(
		required string link
	) output="false"
			hint="The last part of a post's address, without .html or .cfm (eg. my-first-post), or an empty string." {
		var path = listFirst(reReplaceNoCase(arguments.link, "^https?://[^/]+", "") & " ", "?##");
		path = trim(reReplace(path, "/+$", ""));
		if (not len(path) or not find("/", path)) {
			return "";
		}
		path = reReplaceNoCase(listLast(path, "/"), "\.(html?|cfm|php|aspx?)$", "");
		return reFind("^\d+$", path) or path eq "index" ? "" : urlDecode(path);
	}

	private string function textOf(
		required any node,
		required string name
	) output="false"
			hint="The text of a node's first child with this name (eg. dc:creator), or an empty string." {
		var child = "";
		var shortName = listLast(arguments.name, ":");
		for (child in arguments.node.xmlChildren) {
			if (child.xmlName eq arguments.name or (find(":", arguments.name) and child.xmlName eq shortName) or (not find(":", arguments.name) and listLast(child.xmlName, ":") eq arguments.name and not find(":", child.xmlName))) {
				if (len(trim(child.xmlText))) {
					return trim(child.xmlText);
				}
				return structKeyExists(child, "xmlCdata") ? trim(child.xmlCdata) : "";
			}
		}
		return "";
	}

	private string function firstOf() output="false" {
		var i = 0;
		for (i = 1; i <= structCount(arguments); i++) {
			if (isSimpleValue(arguments[i]) and len(trim(arguments[i]))) {
				return trim(arguments[i]);
			}
		}
		return "";
	}

	private string function aliasOf(
		required string slug,
		required string title
	) output="false"
			hint="The slug as Galaxie writes aliases, else one made from the title." {
		var a = lCase(reReplace(reReplace(trim(arguments.slug), "[^A-Za-z0-9-]+", "-", "all"), "-{2,}", "-", "all"));
		a = reReplace(a, "^-|-$", "", "all");
		return len(a) ? left(a, 95) : left(application.blog.makeAddress(decodeText(arguments.title)), 95);
	}

	private string function decodeText(
		required string text
	) output="false"
			hint="Text with HTML entities (named and numbered) turned back into characters." {
		var out = arguments.text;
		var found = "";
		while (reFind('&##([0-9]{2,6});', out)) {
			found = reFind("&##([0-9]{2,6});", out, 1, true);
			out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & chr(val(mid(out, found.pos[2], found.len[2]))) & mid(out, found.pos[1] + found.len[1], len(out));
		}
		while (reFindNoCase('&##x([0-9a-f]{2,6});', out)) {
			found = reFindNoCase("&##x([0-9a-f]{2,6});", out, 1, true);
			out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & chr(inputBaseN(mid(out, found.pos[2], found.len[2]), 16)) & mid(out, found.pos[1] + found.len[1], len(out));
		}
		out = replaceList(out, "&quot;,&lt;,&gt;,&nbsp;,&hellip;,&ndash;,&mdash;,&rsquo;,&lsquo;,&rdquo;,&ldquo;,&amp;", """,<,>, ,...,-,-,',',"","",&");
		return out;
	}

	private string function feedDate(
		required string value
	) output="false"
			hint="A feed's date (RSS: Tue, 18 Nov 2026 10:00:00 -0800; Atom: 2026-11-18T10:00:00-08:00) in this blog's time, as the package writes dates." {
		var v = trim(arguments.value);
		var m = "";
		var d = "";
		var offset = 0;
		var zone = "";
		var months = "jan,feb,mar,apr,may,jun,jul,aug,sep,oct,nov,dec";
		var zones = { "GMT": 0, "UT": 0, "UTC": 0, "Z": 0, "EST": -300, "EDT": -240, "CST": -360, "CDT": -300, "MST": -420, "MDT": -360, "PST": -480, "PDT": -420 };
		if (not len(v)) {
			return isoNow();
		}
		m = reFind("^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?(?:\.\d+)?)?\s*(Z|[+-]\d{2}:?\d{2})?$", v, 1, true);
		if (m.pos[1]) {
			d = createDateTime(mid(v, m.pos[2], 4), mid(v, m.pos[3], 2), mid(v, m.pos[4], 2), m.pos[5] ? mid(v, m.pos[5], 2) : 0, m.pos[6] ? mid(v, m.pos[6], 2) : 0, m.pos[7] ? mid(v, m.pos[7], 2) : 0);
			zone = m.pos[8] ? mid(v, m.pos[8], m.len[8]) : "";
		} else {
			m = reFindNoCase("^(?:[a-z]{3},?\s*)?(\d{1,2})\s+([a-z]{3})[a-z]*\s+(\d{2,4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([+-]\d{4}|[a-z]{1,4})?", v, 1, true);
			if (not m.pos[1] or not listFindNoCase(months, mid(v, m.pos[3], 3))) {
				return isoNow();
			}
			local.year = val(mid(v, m.pos[4], m.len[4]));
			if (local.year lt 100) {
				local.year += 2000;
			}
			d = createDateTime(local.year, listFindNoCase(months, mid(v, m.pos[3], 3)), mid(v, m.pos[2], m.len[2]), mid(v, m.pos[5], m.len[5]), mid(v, m.pos[6], 2), m.pos[7] ? mid(v, m.pos[7], 2) : 0);
			zone = m.pos[8] ? uCase(mid(v, m.pos[8], m.len[8])) : "";
		}
		// To UTC, then to this blog's clock. A date with no zone is taken as UTC.
		if (reFind("^[+-]\d{2}:?\d{2}$", zone)) {
			local.z = replace(zone, ":", "");
			offset = (left(local.z, 1) eq "-" ? -1 : 1) * (val(mid(local.z, 2, 2)) * 60 + val(mid(local.z, 4, 2)));
		} else if (structKeyExists(zones, zone)) {
			offset = zones[zone];
		}
		d = dateAdd("n", -offset, d);
		d = dateAdd("n", round(dateDiff("s", parseDateTime(dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd HH:nn:ss")), application.blog.blogNow()) / 60), d);
		return dateTimeFormat(d, "yyyy-mm-dd'T'HH:nn:ss");
	}

	private string function mimeOf(
		required string address
	) output="false" {
		var ext = lCase(listLast(listFirst(arguments.address, "?"), "."));
		var types = { "jpg": "image/jpeg", "jpeg": "image/jpeg", "png": "image/png", "gif": "image/gif", "webp": "image/webp", "svg": "image/svg+xml", "avif": "image/avif" };
		return types[ext] ?: "";
	}

	private string function isoNow() output="false" {
		return dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss");
	}

}
