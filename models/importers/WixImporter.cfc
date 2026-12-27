component displayName="WixImporter" output="false" hint="Reads a Wix blog through Wix's REST API and writes a Galaxie Blog package's content.json for BlogPackage.cfc to import (2026-11-17, owner). The site owner makes an API key in Wix's API Keys Manager (with the Wix Blog read permission) and copies the site ID from their dashboard's address. Brings every published post (Wix's posts API lists only published ones), its categories and tags, its cover picture and the pictures in it; Wix keeps posts as Ricos JSON, which ricosToHtml() turns into HTML. Pictures on Wix's picture server (static.wixstatic.com) are copied into enclosures/wix/. Each post keeps its Wix address for the redirect. Comments live in a separate Wix app and aren't brought over yet. Wix ids become stable UUIDs (BlogPackage.uuidFromKey), so importing again updates instead of copying. The key is used for this import only and never saved." {

	// 2026-11-21: converted from tags to script (no change in what it does).

	variables.apiBase = "https://www.wixapis.com";
	variables.mediaBase = "https://static.wixstatic.com/media/";
	variables.pictureHosts = ["static.wixstatic.com"];

	public any function init() output="false" {
		return this;
	}

	public struct function build(
		required string apiKey,
		required string siteId,
		boolean downloadPictures="true"
	) output="false"
			hint="Reads the blog from Wix and starts an import job. Returns BlogPackage.openContent's { jobId, preview }." {
		var posts = [];
		var categories = [];
		var tags = [];
		var page = "";
		var offset = 0;
		var notes = [];
		var postsPath = "/blog/v3/posts";
		if (not reFindNoCase("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", trim(arguments.siteId))) {
			throw(type="GalaxiePackage", message="The site ID looks like 1a2b3c4d-1a2b-1a2b-1a2b-1a2b3c4d5e6f. Copy it from your Wix dashboard's address, after /dashboard/.");
		}
		// Categories and tags first, so posts can point at them. Neither is required.
		try {
			page = callWix("GET", "/blog/v3/categories?paging.limit=100", arguments.apiKey, arguments.siteId);
			categories = page.categories ?: [];
		} catch (GalaxiePackage cfcatch) {
			rethrow;
		} catch (any cfcatch) {
			arrayAppend(notes, "Wix's categories couldn't be read, so posts come in without them.");
		}
		try {
			page = callWix("POST", "/blog/v3/tags/query", arguments.apiKey, arguments.siteId, { "paging": { "limit": 500 } });
			tags = page.tags ?: [];
		} catch (any cfcatch) {
			arrayAppend(notes, "Wix's tags couldn't be read, so posts come in without them.");
		}
		// Posts, 100 at a time, with their content and address.
		while (true) {
			// Wix's docs show the posts at /blog/v3/posts and at /v3/posts: the second is tried when the first isn't there.
			try {
				page = callWix("GET", postsPath & "?paging.limit=100&paging.offset=" & offset & "&fieldsets=RICH_CONTENT&fieldsets=URL&fieldsets=SEO", arguments.apiKey, arguments.siteId);
			} catch (WixNotFound cfcatch) {
				if (postsPath eq "/v3/posts") {
					throw(type="GalaxiePackage", message="#cfcatch.message#");
				}
				postsPath = "/v3/posts";
				continue;
			}
			arrayAppend(posts, page.posts ?: [], true);
			if (arrayLen(page.posts ?: []) lt 100 or offset gt 20000) {
				break;
			}
			offset += 100;
		}
		return buildFromData(posts, categories, tags, arguments.downloadPictures, notes);
	}

	public struct function buildFromData(
		required array posts,
		required array categories,
		required array tags,
		required boolean downloadPictures,
		array notes
	) output="false"
			hint="Makes the package from Wix's answers (posts, categories, tags as Wix returns them) and starts an import job. Separate from build() so it can be run on saved answers." {
		var packager = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.BlogPackage" : "models.BlogPackage").init();
		var pkg = "";
		var p = "";
		var c = "";
		var post = "";
		var remote = {};
		var siteUrl = "";
		var prefix = "";
		var cover = "";
		var html = "";
		var date = "";
		var address = "";
		var noteList = duplicate(arguments.notes ?: []);
		variables.packager = packager;
		if (not arrayLen(arguments.posts)) {
			throw(type="GalaxiePackage", message="Wix sent no published posts for this site. Check the site ID, and that the blog has published posts.");
		}
		// The site's address, from the first post's (url.base).
		for (p in arguments.posts) {
			if (isStruct(p.url ?: "") and len(p.url.base ?: "")) {
				siteUrl = reReplace(p.url.base, "/+$", "");
				break;
			}
		}
		prefix = "wix:" & lCase(reReplaceNoCase(siteUrl, "^https?://", "")) & ":";
		pkg = { "format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": application.blog.getVersion(),
			"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
			"source": { "type": "wix", "title": reReplaceNoCase(siteUrl, "^https?://", ""), "url": siteUrl, "downloadHosts": arguments.downloadPictures ? variables.pictureHosts : [] },
			"authors": [], "categories": [], "tags": [], "media": [], "posts": [], "commenters": [], "comments": [], "files": [], "remoteFiles": [] };

		for (c in arguments.categories) {
			if (len(c.id ?: "")) {
				arrayAppend(pkg.categories, { "key": prefix & "category:" & c.id, "parentKey": "",
					"fields": { "Category": firstOf(c.label ?: "", c.title ?: "", c.slug ?: ""), "CategoryAlias": aliasOf(c.slug ?: "", firstOf(c.label ?: "", c.title ?: "")),
						"CategoryDesc": c.description ?: "", "Date": isoNow() } });
			}
		}
		for (c in arguments.tags) {
			if (len(c.id ?: "")) {
				arrayAppend(pkg.tags, { "key": prefix & "tag:" & c.id,
					"fields": { "Tag": firstOf(c.label ?: "", c.slug ?: ""), "TagAlias": aliasOf(c.slug ?: "", c.label ?: ""), "Date": isoNow() } });
			}
		}

		for (p in arguments.posts) {
			html = ricosToHtml(isStruct(p.richContent ?: "") ? (p.richContent.nodes ?: []) : [], arguments.downloadPictures, remote);
			date = isoFrom(p.firstPublishedDate ?: "");
			post = { "key": prefix & "post:" & p.id, "authorKey": "", "enclosureKey": "", "categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [],
				"fields": {
					"PostUuid": packager.uuidFromKey(prefix & "post:" & p.id),
					"Title": p.title ?: "Untitled",
					"PostAlias": aliasOf(p.slug ?: "", p.title ?: ""),
					"Description": describe(p.excerpt ?: "", html),
					"Body": html, "MoreBody": "",
					"DatePosted": date, "BlogSortDate": date, "Date": date,
					"Released": "1",
					"AllowComment": (structKeyExists(p, "commentingEnabled") and isBoolean(p.commentingEnabled) and not p.commentingEnabled) ? "0" : "1",
					"Promote": ((p.pinned ?: false) or (p.featured ?: false)) ? "1" : "0",
					"IsBlogPost": "1", "IsPage": "0", "Remove": "0", "DisplayOnRss": "1"
				} };
			for (c in (p.categoryIds ?: [])) {
				arrayAppend(post.categories, prefix & "category:" & c);
			}
			for (c in (p.tagIds ?: [])) {
				arrayAppend(post.tags, prefix & "tag:" & c);
			}
			for (c in (p.relatedPostIds ?: [])) {
				arrayAppend(post.related, prefix & "post:" & c);
			}
			// Its Wix address, for the redirect
			if (isStruct(p.url ?: "") and len(p.url.path ?: "")) {
				arrayAppend(post.oldUrls, (p.url.base ?: "") & p.url.path);
			}
			// The cover picture: the post's cover media, else its hero image.
			cover = "";
			if (isStruct(p.media ?: "") and isStruct(p.media.wixMedia ?: "") and isStruct(p.media.wixMedia.image ?: "")) {
				cover = imageAddress(p.media.wixMedia.image);
			} else if (isStruct(p.heroImage ?: "")) {
				cover = imageAddress(p.heroImage);
			}
			if (len(cover)) {
				address = pictureFor(cover, arguments.downloadPictures, remote);
				arrayAppend(pkg.media, { "key": prefix & "media:" & p.id, "mediaType": "image", "mimeType": mimeOf(address),
					"fields": { "MediaUrl": address, "MediaPath": address, "MediaTitle": p.title ?: "", "Date": date } });
				post.enclosureKey = prefix & "media:" & p.id;
			}
			arrayAppend(pkg.posts, post);
		}

		for (local.rel in remote) {
			arrayAppend(pkg.remoteFiles, { "url": remote[local.rel], "rel": local.rel });
		}
		arrayAppend(noteList, "Comments stay on Wix: they're kept in a separate Wix app and aren't brought over yet.");
		if (not arguments.downloadPictures) {
			arrayAppend(noteList, "The pictures were left on Wix, as you chose. The posts show them only while the Wix site is up.");
		}
		pkg["notes"] = noteList;
		return packager.openContent(pkg);
	}

	/* //***********************************************************************************************
		Ricos (Wix's rich content) as HTML
	//************************************************************************************************ */

	public string function ricosToHtml(
		required array nodes,
		required boolean download,
		required struct remote
	) output="false"
			hint="Wix's rich content nodes as HTML. Kinds it doesn't know show their text, so nothing written is lost." {
		var out = [];
		var n = "";
		for (n in arguments.nodes) {
			if (isStruct(n)) {
				arrayAppend(out, nodeHtml(n, arguments.download, arguments.remote));
			}
		}
		return arrayToList(out, "");
	}

	private string function nodeHtml(
		required struct node,
		required boolean download,
		required struct remote
	) output="false" {
		var n = arguments.node;
		var inner = ricosToHtml(n.nodes ?: [], arguments.download, arguments.remote);
		var d = "";
		var src = "";
		var item = "";
		var level = 2;
		var parts = [];
		switch (uCase(n.type ?: '')) {
			case "TEXT":
				return textHtml(n.textData ?: {});
			case "PARAGRAPH":
				return len(trim(inner)) ? "<p>" & inner & "</p>" & chr(10) : "";
			case "HEADING":
				d = n.headingData ?: {};
				level = min(6, max(1, val(d.level ?: 2)));
				return "<h" & level & ">" & inner & "</h" & level & ">" & chr(10);
			case "BLOCKQUOTE":
				return "<blockquote>" & inner & "</blockquote>" & chr(10);
			case "BULLETED_LIST":
				return "<ul>" & inner & "</ul>" & chr(10);
			case "ORDERED_LIST":
				return "<ol>" & inner & "</ol>" & chr(10);
			// A list item holds paragraphs; one paragraph needs no <p> inside the <li>.
			case "LIST_ITEM":
				return "<li>" & reReplace(trim(inner), "^<p>([\s\S]*?)</p>$", "\1") & "</li>";
			case "CODE_BLOCK":
				return '<pre class="language-markup"><code>' & inner & '</code></pre>' & chr(10);
			case "DIVIDER":
				return "<hr>" & chr(10);
			case "IMAGE":
				d = n.imageData ?: {};
				src = imageAddress(d.image ?: {});
				if (not len(src)) {
					return "";
				}
				src = pictureFor(src, arguments.download, arguments.remote);
				local.img = '<img src="' & escapeHtml(src) & '" alt="' & escapeHtml(d.altText ?: "") & '">';
				if (isStruct(d.link ?: "") and len(d.link.url ?: "")) {
					local.img = '<a href="' & escapeHtml(d.link.url) & '">' & local.img & '</a>';
				}
				if (len(trim(inner)) or len(d.caption ?: "")) {
					return "<figure>" & local.img & "<figcaption>" & (len(trim(inner)) ? reReplace(inner, "</?p>", "", "all") : escapeHtml(d.caption)) & "</figcaption></figure>" & chr(10);
				}
				return "<p>" & local.img & "</p>" & chr(10);
			case "CAPTION":
				return inner;
			case "GALLERY":
				d = n.galleryData ?: {};
				for (item in (d.items ?: [])) {
					if (isStruct(item.image ?: "") and isStruct(item.image.media ?: "")) {
						src = imageAddress(item.image.media);
						if (len(src)) {
							arrayAppend(parts, '<img src="' & escapeHtml(pictureFor(src, arguments.download, arguments.remote)) & '" alt="' & escapeHtml(item.altText ?: (item.title ?: "")) & '">');
						}
					}
				}
				return arrayLen(parts) ? '<div class="wix-gallery">' & arrayToList(parts, "") & '</div>' & chr(10) : "";
			case "VIDEO":
				d = n.videoData ?: {};
				src = "";
				if (isStruct(d.video ?: "") and isStruct(d.video.src ?: "")) {
					src = d.video.src.url ?: "";
					if (not len(src) and len(d.video.src.id ?: "")) {
						src = "https://video.wixstatic.com/" & d.video.src.id;
					}
				}
				if (reFindNoCase("youtube\.com|youtu\.be|vimeo\.com", src)) {
					return '<p><a href="' & escapeHtml(src) & '">' & escapeHtml(src) & '</a></p>' & chr(10);
				}
				return len(src) ? '<video controls src="' & escapeHtml(src) & '"></video>' & chr(10) : "";
			case "HTML":
				d = n.htmlData ?: {};
				if (len(d.html ?: "")) {
					return d.html & chr(10);
				}
				return len(d.url ?: "") ? '<iframe src="' & escapeHtml(d.url) & '" style="width: 100%; min-height: 400px; border: 0;"></iframe>' & chr(10) : "";
			case "LINK_PREVIEW":
			case "EMBED":
				d = n.linkPreviewData ?: {};
				src = isStruct(d.link ?: "") ? (d.link.url ?: "") : "";
				local.title = d.title ?: src;
				if (not len(src) and isStruct(n.embedData ?: "")) {
					src = isSimpleValue(n.embedData.src ?: "") ? (n.embedData.src ?: "") : "";
				}
				if (not len(local.title)) {
					local.title = src;
				}
				return len(src) ? '<p><a href="' & escapeHtml(src) & '">' & escapeHtml(local.title) & '</a></p>' & chr(10) : inner;
			case "TABLE":
				return "<table>" & inner & "</table>" & chr(10);
			case "TABLE_ROW":
				return "<tr>" & inner & "</tr>";
			case "TABLE_CELL":
				return "<td>" & reReplace(trim(inner), "^<p>([\s\S]*?)</p>$", "\1") & "</td>";
			case "BUTTON":
				d = n.buttonData ?: {};
				src = isStruct(d.link ?: "") ? (d.link.url ?: "") : "";
				return len(src) ? '<p><a class="k-button" href="' & escapeHtml(src) & '">' & escapeHtml(len(d.text ?: "") ? d.text : src) & '</a></p>' & chr(10) : "";
		}
		// Any other kind: whatever text it holds.
		return inner;
	}

	private string function textHtml(
		required struct data
	) output="false"
			hint="A text node with its decorations: bold, italic, underline, strike-through, links." {
		var out = replace(escapeHtml(arguments.data.text ?: ""), chr(10), "<br>", "all");
		var dec = "";
		for (dec in (arguments.data.decorations ?: [])) {
			switch (uCase(dec.type ?: '')) {
				case "BOLD":
					if (val(dec.fontWeightValue ?: 700) ge 600) {
						out = "<strong>" & out & "</strong>";
					}
					break;
				// Adobe ColdFusion's ?: treats false as missing, so these are checked by name.
				case "ITALIC":
					if (not (structKeyExists(dec, "italicData") and isBoolean(dec.italicData) and not dec.italicData)) {
						out = "<em>" & out & "</em>";
					}
					break;
				case "UNDERLINE":
					if (not (structKeyExists(dec, "underlineData") and isBoolean(dec.underlineData) and not dec.underlineData)) {
						out = "<u>" & out & "</u>";
					}
					break;
				case "STRIKETHROUGH":
					out = "<s>" & out & "</s>";
					break;
				case "LINK":
					if (isStruct(dec.linkData ?: "") and isStruct(dec.linkData.link ?: "") and len(dec.linkData.link.url ?: "")) {
						out = '<a href="' & escapeHtml(dec.linkData.link.url) & '">' & out & '</a>';
					}
					break;
			}
		}
		return out;
	}

	private string function imageAddress(
		required struct image
	) output="false"
			hint="A Wix image's address: its url, or its Wix media id on Wix's picture server." {
		var src = arguments.image.src ?: arguments.image;
		if (not isStruct(src)) {
			return "";
		}
		if (len(src.url ?: "")) {
			return reFindNoCase("^https?://", src.url) ? src.url : variables.mediaBase & src.url;
		}
		if (len(src.id ?: "")) {
			return reFindNoCase("^https?://", src.id) ? src.id : variables.mediaBase & reReplace(src.id, "^wix:image://v1/([^/]+)/.*$", "\1");
		}
		return "";
	}

	private string function pictureFor(
		required string address,
		required boolean download,
		required struct remote
	) output="false"
			hint="For a picture on Wix's picture server: notes it for download and returns its package address ({{galaxie-enclosures}}/wix/name.jpg)." {
		var host = lCase(reReplaceNoCase(arguments.address, "^https?://([^/:]+).*$", "\1"));
		var name = "";
		var rel = "";
		if (not arguments.download or not arrayFindNoCase(variables.pictureHosts, host)) {
			return arguments.address;
		}
		// The media id is the file's name (eg. 11062b_0a1b2c~mv2.jpg); Wix's resizing path after it (/v1/fill/...) is dropped.
		name = listGetAt(mid(arguments.address, findNoCase("/media/", arguments.address & "/media/") + 7, len(arguments.address)) & "/x", 1, "/?##");
		name = reReplace(urlDecode(name), "[^A-Za-z0-9_.()+~-]", "-", "all");
		if (not find(".", name)) {
			name = name & ".jpg";
		}
		rel = "enclosures/wix/" & name;
		if (not variables.packager.isSafeEnclosurePath(rel)) {
			return arguments.address;
		}
		arguments.remote[rel] = variables.mediaBase & listGetAt(mid(arguments.address, findNoCase("/media/", arguments.address & "/media/") + 7, len(arguments.address)) & "/x", 1, "/?##");
		return "{{galaxie-enclosures}}/wix/" & name;
	}

	/* //***********************************************************************************************
		Wix's API
	//************************************************************************************************ */

	private struct function callWix(
		required string method,
		required string path,
		required string apiKey,
		required string siteId,
		struct body
	) output="false"
			hint="One call to Wix's REST API with the site's API key. Wix's answer as a struct; a refused key or an unknown site becomes a message the window can show." {
		var got = "";
		var status = 0;
		cfhttp(url="#variables.apiBase##arguments.path#", method="#arguments.method#", timeout="60", result="got", charset="utf-8") {
			cfhttpparam(type="header", name="Authorization", value="#trim(arguments.apiKey)#");
			cfhttpparam(type="header", name="wix-site-id", value="#trim(arguments.siteId)#");
			cfhttpparam(type="header", name="Accept", value="application/json");
			if (structKeyExists(arguments, "body")) {
				cfhttpparam(type="header", name="Content-Type", value="application/json");
				cfhttpparam(type="body", value="#serializeJSON(arguments.body)#");
			}
		}
		status = val(left(got.statusCode ?: "0", 3));
		if (status eq 401 or status eq 403) {
			throw(type="GalaxiePackage", message="Wix refused the API key (#status#). Check that it's copied whole, that it has the Wix Blog read permission, and that it's for this site.");
		}
		if (status eq 404) {
			throw(type="WixNotFound", message="Wix doesn't know #arguments.path# for this site (404). Check the site ID.");
		}
		if (status lt 200 or status ge 300) {
			throw(type="GalaxiePackage", message="Wix answered #got.statusCode#: #left(reReplace(toString(got.fileContent), '\s+', ' ', 'all'), 300)#");
		}
		return isJSON(toString(got.fileContent)) ? deserializeJSON(toString(got.fileContent)) : {};
	}

	/* //***********************************************************************************************
		Small helpers
	//************************************************************************************************ */

	private string function escapeHtml(
		required string text
	) output="false"
			hint="Text made safe in HTML and in an attribute: only &amp; &lt; &gt; and quotes are changed, the same on Adobe ColdFusion and Lucee (encodeForHtml also turns : / ( into entities on Adobe ColdFusion, which is safe but hard to edit later)." {
		return replaceList(arguments.text, "&,<,>,"",'", "&amp;,&lt;,&gt;,&quot;,&##39;");
	}

	private string function describe(
		required string excerpt,
		required string body
	) output="false" {
		var text = len(trim(arguments.excerpt)) ? arguments.excerpt : arguments.body;
		text = trim(reReplace(reReplace(text, "<[^>]*>", " ", "all"), "\s+", " ", "all"));
		if (len(text) gt 160) {
			text = left(text, 157);
			text = reReplace(text, "\s+\S*$", "") & "...";
		}
		return text;
	}

	private string function aliasOf(
		required string slug,
		required string title
	) output="false" {
		var a = lCase(reReplace(reReplace(trim(urlDecode(arguments.slug)), "[^A-Za-z0-9-]+", "-", "all"), "-{2,}", "-", "all"));
		a = reReplace(a, "^-|-$", "", "all");
		return len(a) ? left(a, 95) : left(application.blog.makeAddress(arguments.title), 95);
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

	private string function isoFrom(
		required string value
	) output="false"
			hint="Wix's UTC date (2023-05-01T12:00:00.000Z) in the blog's own time, as the package writes dates." {
		var v = reReplace(trim(arguments.value), "(\.\d+)?Z$", "");
		var utc = "";
		if (not reFind("^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$", v)) {
			return isoNow();
		}
		utc = parseDateTime(replace(v, "T", " "));
		// The blog's clock is ahead of (or behind) UTC by this much.
		utc = dateAdd("n", round(dateDiff("s", parseDateTime(dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd HH:nn:ss")), application.blog.blogNow()) / 60), utc);
		return dateTimeFormat(utc, "yyyy-mm-dd'T'HH:nn:ss");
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
