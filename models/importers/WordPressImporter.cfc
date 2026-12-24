component displayName="WordPressImporter" output="false" hint="Reads a WordPress export file (WXR: Tools > Export > All content in the WordPress admin) and writes a Galaxie Blog package's content.json for BlogPackage.cfc to import (2026-11-17, owner). Posts, pages, categories (with their parents), tags, authors, comments (with replies), featured images and the pictures in posts. Pictures stored on the old site (wp-content/uploads) are downloaded into enclosures/wordpress/ during the import, and the posts point at them there. Each post keeps its old address and its ?p= short link, so old links are sent to the new address (Application.cfc moveOldAddress). WordPress ids become stable UUIDs (BlogPackage.uuidFromKey), so importing the same file again updates instead of copying." {

	// 2026-11-21: converted from tags to script (no change in what it does).

	variables.blockTags = "p|div|ul|ol|li|h[1-6]|table|blockquote|pre|figure|hr|form|section|article|aside|header|footer|nav|iframe|script|style|dl|audio|video";

	// The WordPress class names those rules are for.
	variables.wordPressClasses = "class=""[^""]*(wp-block-|wp-caption|align(left|right|center)|blocks-gallery|has-[a-z-]+-font-size|has-text-align)";

	// The few layout rules a WordPress theme gives its posts, for imported posts that use them (see build). They only touch WordPress's own class names.
	variables.wordPressCss = arrayToList([
		"/* WordPress layout, added by the WordPress import */",
		".wp-block-gallery, .blocks-gallery-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; margin: 1em 0; padding: 0; list-style: none; }",
		".wp-block-gallery.columns-1 { grid-template-columns: 1fr; } .wp-block-gallery.columns-2 { grid-template-columns: repeat(2, 1fr); } .wp-block-gallery.columns-4 { grid-template-columns: repeat(4, 1fr); }",
		".wp-block-gallery.columns-5 { grid-template-columns: repeat(5, 1fr); } .wp-block-gallery.columns-6, .wp-block-gallery.columns-7, .wp-block-gallery.columns-8, .wp-block-gallery.columns-9 { grid-template-columns: repeat(6, 1fr); }",
		".wp-block-gallery .blocks-gallery-grid { margin: 0; grid-column: 1 / -1; }",
		".wp-block-gallery figure, .blocks-gallery-item { margin: 0; position: relative; }",
		".wp-block-gallery img, .blocks-gallery-item img { display: block; width: 100%; height: 100%; aspect-ratio: 1; object-fit: cover; }",
		".wp-block-gallery.columns-1 img { aspect-ratio: auto; height: auto; }",
		".blocks-gallery-item__caption, .wp-block-gallery figure figcaption { font-size: 0.85em; text-align: center; }",
		".blocks-gallery-caption { grid-column: 1 / -1; text-align: center; font-size: 0.9em; }",
		"@media (max-width: 600px) { .wp-block-gallery, .blocks-gallery-grid { grid-template-columns: repeat(2, 1fr) !important; } .wp-block-gallery.columns-1 { grid-template-columns: 1fr !important; } }",
		".alignleft { float: left; margin: 0.3em 1.5em 1em 0; } .alignright { float: right; margin: 0.3em 0 1em 1.5em; }",
		".aligncenter { display: block; margin-left: auto; margin-right: auto; text-align: center; }",
		".alignleft, .alignright, .aligncenter, .wp-caption, .wp-block-image img { max-width: 100%; height: auto; }",
		".wp-caption, .wp-block-image { margin-bottom: 1em; } .wp-caption img { display: block; }",
		".wp-caption figcaption, .wp-caption-text, .wp-element-caption { font-size: 0.85em; text-align: center; opacity: 0.8; margin-top: 0.4em; }",
		".wp-block-columns { display: flex; flex-wrap: wrap; gap: 2em; margin: 1em 0; } .wp-block-column { flex: 1 1 0; min-width: 220px; }",
		".wp-block-media-text { display: grid; grid-template-columns: 1fr 1fr; gap: 1.5em; align-items: center; margin: 1em 0; } .wp-block-media-text img { width: 100%; height: auto; }",
		".wp-block-cover { position: relative; display: flex; align-items: center; justify-content: center; min-height: 300px; overflow: hidden; color: white; margin: 1em 0; }",
		".wp-block-cover__image-background, .wp-block-cover__video-background { position: absolute; top: 0; left: 0; width: 100%; height: 100%; object-fit: cover; }",
		".wp-block-cover__background { position: absolute; top: 0; left: 0; width: 100%; height: 100%; background: black; opacity: 0.5; }",
		".wp-block-cover__inner-container { position: relative; padding: 1em; }",
		".wp-block-buttons { display: flex; flex-wrap: wrap; gap: 0.5em; margin: 1em 0; }",
		".wp-block-button__link { display: inline-block; padding: 0.6em 1.3em; border-radius: 4px; background: rgb(50, 55, 60); color: white; text-decoration: none; }",
		".is-style-outline .wp-block-button__link { background: transparent; color: inherit; border: 2px solid currentColor; }",
		".wp-block-pullquote { text-align: center; border-top: 4px solid; border-bottom: 4px solid; padding: 1.5em 0; margin: 1.5em 0; }",
		".has-text-align-center { text-align: center; } .has-text-align-right { text-align: right; }",
		".has-small-font-size { font-size: 0.85em; } .has-large-font-size { font-size: 1.6em; } .has-x-large-font-size { font-size: 2em; }",
		"@media (max-width: 600px) { .alignleft, .alignright { float: none; margin: 1em auto; display: block; } .wp-block-media-text { grid-template-columns: 1fr; } }"
	], chr(10));

	public any function init() output="false" {
		return this;
	}

	public struct function build(
		required string xmlPath,
		boolean downloadPictures="true"
	) output="false"
			hint="Makes the package content from the export file and starts an import job. Returns BlogPackage.openContent's { jobId, preview }." {
		var packager = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.BlogPackage" : "models.BlogPackage").init();
		var doc = "";
		var channel = "";
		var node = "";
		var child = "";
		var item = "";
		var pkg = "";
		var siteUrl = "";
		var host = "";
		var hosts = [];
		var prefix = "";
		var attachments = {};
		var attachedTo = {};
		var remote = {};
		var commenters = {};
		var notes = [];
		var categoryParents = {};
		var type = "";
		var status = "";
		var postId = "";
		var content = "";
		var more = "";
		var thumbId = "";
		var post = "";
		var c = "";
		var approved = "";
		var email = "";
		var commenterKey = "";
		var link = "";

		variables.packager = packager;
		try {
			doc = xmlParse(fileRead(arguments.xmlPath, "utf-8"));
		} catch (any cfcatch) {
			throw(type="GalaxiePackage", message="This file couldn't be read as a WordPress export: #cfcatch.message#");
		}
		if (not structKeyExists(doc, "rss") or not structKeyExists(doc.rss, "channel")) {
			throw(type="GalaxiePackage", message="This isn't a WordPress export file. In WordPress, use Tools > Export > All content.");
		}
		channel = doc.rss.channel;
		siteUrl = reReplace(firstOf(textOf(channel, "wp:base_blog_url"), textOf(channel, "wp:base_site_url"), textOf(channel, "link")), "/+$", "");
		if (not len(textOf(channel, "wp:wxr_version")) and not len(siteUrl)) {
			throw(type="GalaxiePackage", message="This isn't a WordPress export file. In WordPress, use Tools > Export > All content.");
		}
		host = lCase(reReplaceNoCase(siteUrl, "^https?://([^/:]+).*$", "\1"));
		prefix = "wordpress:" & host & ":";
		// The old site's pictures may be linked with or without www.
		if (len(host)) {
			arrayAppend(hosts, host);
			arrayAppend(hosts, left(host, 4) eq "www." ? mid(host, 5, len(host)) : "www." & host);
		}
		cfloop(list="#textOf(channel, 'wp:base_site_url')#", index="local.u") {
			local.h = lCase(reReplaceNoCase(local.u, "^https?://([^/:]+).*$", "\1"));
			if (len(local.h) and not arrayFindNoCase(hosts, local.h)) {
				arrayAppend(hosts, local.h);
			}
		}

		pkg = { "format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": application.blog.getVersion(),
			"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
			"source": { "type": "wordpress", "title": textOf(channel, "title"), "url": siteUrl, "downloadHosts": arguments.downloadPictures ? hosts : [] },
			"authors": [], "categories": [], "tags": [], "media": [], "posts": [], "commenters": [], "comments": [], "files": [], "remoteFiles": [] };

		// Authors, categories and tags are listed once at the top of the file.
		for (node in channel.xmlChildren) {
			switch (node.xmlName) {
				case "wp:author":
					arrayAppend(pkg.authors, { "key": prefix & "user:" & lCase(textOf(node, "wp:author_login")), "userName": textOf(node, "wp:author_login"),
						"displayName": textOf(node, "wp:author_display_name"), "fullName": trim(textOf(node, "wp:author_first_name") & " " & textOf(node, "wp:author_last_name")),
						"firstName": textOf(node, "wp:author_first_name"), "lastName": textOf(node, "wp:author_last_name"), "email": textOf(node, "wp:author_email") });
					break;
				case "wp:category":
					local.slug = lCase(urlDecode(textOf(node, "wp:category_nicename")));
					if (len(local.slug)) {
						arrayAppend(pkg.categories, { "key": prefix & "category:" & local.slug,
							"parentKey": len(textOf(node, "wp:category_parent")) ? prefix & "category:" & lCase(urlDecode(textOf(node, "wp:category_parent"))) : "",
							"fields": { "Category": decodeText(textOf(node, "wp:cat_name")), "CategoryAlias": aliasOf(local.slug, textOf(node, "wp:cat_name")),
								"CategoryDesc": decodeText(textOf(node, "wp:category_description")), "Date": isoNow() } });
					}
					break;
				case "wp:tag":
					local.slug = lCase(urlDecode(textOf(node, "wp:tag_slug")));
					if (len(local.slug)) {
						arrayAppend(pkg.tags, { "key": prefix & "tag:" & local.slug,
							"fields": { "Tag": decodeText(textOf(node, "wp:tag_name")), "TagAlias": aliasOf(local.slug, textOf(node, "wp:tag_name")),
								"TagDesc": decodeText(textOf(node, "wp:tag_description")), "Date": isoNow() } });
					}
					break;
			}
		}

		// Attachments first: the featured image of a post is an attachment's id.
		for (node in channel.xmlChildren) {
			if (node.xmlName eq "item" and textOf(node, "wp:post_type") eq "attachment" and len(textOf(node, "wp:attachment_url"))) {
				attachments[textOf(node, "wp:post_id")] = { url: textOf(node, "wp:attachment_url"), title: textOf(node, "title") };
				// A [gallery] or [audio] without ids shows the files attached to its post.
				local.parentId = textOf(node, "wp:post_parent");
				if (val(local.parentId)) {
					if (not structKeyExists(attachedTo, local.parentId)) {
						attachedTo[local.parentId] = [];
					}
					arrayAppend(attachedTo[local.parentId], textOf(node, "wp:post_id"));
				}
			}
		}

		// Posts and pages
		for (node in channel.xmlChildren) {
			if (node.xmlName neq "item") {
				continue;
			}
			type = textOf(node, "wp:post_type");
			status = textOf(node, "wp:status");
			if (not listFind("post,page", type) or listFindNoCase("trash,auto-draft,inherit", status)) {
				continue;
			}
			postId = textOf(node, "wp:post_id");
			content = textOf(node, "content:encoded");
			// WordPress's "more" marker splits the post: the rest is Galaxie's More section.
			more = "";
			local.morePos = reFindNoCase("<!--more(.*?)-->", content);
			if (local.morePos) {
				more = mid(content, local.morePos, len(content));
				more = reReplaceNoCase(more, "^<!--more(.*?)-->", "");
				content = local.morePos gt 1 ? left(content, local.morePos - 1) : "";
			}
			local.files = { "attachments": attachments, "attached": attachedTo[postId] ?: [] };
			content = cleanContent(content, hosts, arguments.downloadPictures, remote, local.files);
			more = cleanContent(more, hosts, arguments.downloadPictures, remote, local.files);
			local.date = wpDate(firstOf(textOf(node, "wp:post_date"), textOf(node, "pubDate")));
			post = { "key": prefix & "post:" & postId, "authorKey": len(textOf(node, "dc:creator")) ? prefix & "user:" & lCase(textOf(node, "dc:creator")) : "",
				"enclosureKey": "", "categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [],
				"fields": {
					"PostUuid": packager.uuidFromKey(prefix & "post:" & postId),
					"Title": decodeText(textOf(node, "title")),
					"PostAlias": aliasOf(urlDecode(textOf(node, "wp:post_name")), textOf(node, "title")),
					"Description": describe(textOf(node, "excerpt:encoded"), content),
					"Body": content, "MoreBody": more,
					"DatePosted": local.date, "BlogSortDate": local.date, "Date": local.date,
					"Released": listFindNoCase("publish,future", status) ? "1" : "0",
					"AllowComment": textOf(node, "wp:comment_status") eq "open" ? "1" : "0",
					"Promote": textOf(node, "wp:is_sticky") eq "1" ? "1" : "0",
					"IsBlogPost": type eq "post" ? "1" : "0", "IsPage": type eq "page" ? "1" : "0",
					"Remove": "0", "DisplayOnRss": type eq "post" ? "1" : "0"
				} };
				// WordPress's own layout (galleries, pictures on the left or right, captions, columns...) comes from its theme. Only a post that uses it gets a copy of those rules, in its Post CSS.
				local.usesWordPressLayout = reFindNoCase(variables.wordPressClasses, content & more) gt 0;
				if (local.usesWordPressLayout) {
					post.fields["CSS"] = variables.wordPressCss;
				}
			// Its old addresses: the permalink and WordPress's short link.
			link = textOf(node, "link");
			// Only a published post owns its pretty address: a draft's may be a date archive (eg. /2019/07/01/).
			if (len(link) and listFindNoCase("publish,future", status) and len(textOf(node, "wp:post_name"))) {
				arrayAppend(post.oldUrls, link);
			}
			// The short link is from the WordPress site's own address, which may be in a folder (https://example.com/blog/?p=12).
			arrayAppend(post.oldUrls, siteUrl & (type eq "page" ? "/?page_id=" : "/?p=") & postId);
			thumbId = "";
			for (child in node.xmlChildren) {
				if (child.xmlName eq "category" and len(child.xmlAttributes.nicename ?: "")) {
					if ((child.xmlAttributes.domain ?: "") eq "category") {
						arrayAppend(post.categories, prefix & "category:" & lCase(urlDecode(child.xmlAttributes.nicename)));
					} else if ((child.xmlAttributes.domain ?: "") eq "post_tag") {
						arrayAppend(post.tags, prefix & "tag:" & lCase(urlDecode(child.xmlAttributes.nicename)));
					}
				} else if (child.xmlName eq "wp:postmeta" and textOf(child, "wp:meta_key") eq "_thumbnail_id") {
					thumbId = textOf(child, "wp:meta_value");
				} else if (child.xmlName eq "wp:comment") {
					c = child;
					approved = textOf(c, "wp:comment_approved");
					// Spam, trash, pingbacks and trackbacks stay behind.
					if (listFindNoCase("spam,trash,post-trashed", approved) or listFindNoCase("pingback,trackback", textOf(c, "wp:comment_type"))) {
						continue;
					}
					email = lCase(trim(textOf(c, "wp:comment_author_email")));
					commenterKey = prefix & "commenter:" & (len(email) ? email : lCase(trim(textOf(c, "wp:comment_author"))));
					if (not structKeyExists(commenters, commenterKey)) {
						commenters[commenterKey] = true;
						arrayAppend(pkg.commenters, { "key": commenterKey, "fields": { "FullName": decodeText(textOf(c, "wp:comment_author")), "Email": email,
							"Website": textOf(c, "wp:comment_author_url"), "Date": wpDate(textOf(c, "wp:comment_date")) } });
					}
					arrayAppend(pkg.comments, { "key": prefix & "comment:" & textOf(c, "wp:comment_id"), "postKey": post.key,
						"parentKey": val(textOf(c, "wp:comment_parent")) ? prefix & "comment:" & textOf(c, "wp:comment_parent") : "",
						"commenterKey": commenterKey, "authorKey": "",
						"fields": { "CommentUuid": packager.uuidFromKey(prefix & "comment:" & textOf(c, "wp:comment_id")), "Comment": textOf(c, "wp:comment_content"),
							"DatePosted": wpDate(textOf(c, "wp:comment_date")), "Date": wpDate(textOf(c, "wp:comment_date")),
							"Approved": approved eq "1" ? "1" : "0", "Moderated": approved eq "1" ? "1" : "0",
							"Subscribe": "0", "Promote": "0", "Hide": "0", "Spam": "0", "Remove": "0" } });
				}
			}
			// The featured image is the post's cover picture.
			if (len(thumbId) and structKeyExists(attachments, thumbId)) {
				local.picture = pictureFor(attachments[thumbId].url, hosts, arguments.downloadPictures, remote);
				if (len(local.picture)) {
					arrayAppend(pkg.media, { "key": prefix & "media:" & thumbId, "mediaType": "image", "mimeType": mimeOf(local.picture),
						"fields": { "MediaUrl": local.picture, "MediaPath": local.picture, "MediaTitle": decodeText(attachments[thumbId].title), "Date": local.date } });
					post.enclosureKey = prefix & "media:" & thumbId;
				}
			}
			arrayAppend(pkg.posts, post);
		}

		if (not arrayLen(pkg.posts)) {
			throw(type="GalaxiePackage", message="This WordPress export has no posts or pages in it. In WordPress, use Tools > Export > All content.");
		}
		for (local.rel in remote) {
			arrayAppend(pkg.remoteFiles, { "url": remote[local.rel], "rel": local.rel });
		}
		if (not arguments.downloadPictures) {
			arrayAppend(notes, "The pictures were left on the old site, as you chose. The posts show them only while that site is up.");
		}
		pkg["notes"] = notes;
		return packager.openContent(pkg);
	}

	/* //***********************************************************************************************
		Content
	//************************************************************************************************ */

	private string function cleanContent(
		required string text,
		required array hosts,
		required boolean download,
		required struct remote,
		struct files={} hint="The export's attachments by id, and the ids attached to this post, for [gallery] and [audio]. Empty means none."
	) output="false"
			hint="WordPress's stored text as Galaxie shows it: block-editor markers taken out, [caption] as a picture with a caption, paragraphs for the classic editor's plain text (what WordPress's wpautop does when it shows a post), and the old site's pictures pointed at their copies here." {
		var out = arguments.text;
		var found = "";
		var pos = 1;
		var address = "";
		if (not len(trim(out))) {
			return "";
		}
		if (structIsEmpty(arguments.files)) {
			arguments.files = { attachments: {}, attached: [] };
		}
		out = mediaShortcodes(out, arguments.files);
		var isBlocks = find("<!-- wp:", out) gt 0;
		// The block editor's markers
		out = reReplace(out, "<!--\s*/?wp:[^>]*?-->", "", "all");
		// [caption ...]<img ...> The caption[/caption]
		out = reReplaceNoCase(out, "\[caption[^\]]*\]\s*((<a[^>]*>)?\s*<img[^>]*>\s*(</a>)?)\s*([\s\S]*?)\[/caption\]", '<figure class="wp-caption">\1<figcaption>\4</figcaption></figure>', "all");
		// [embed]https://...[/embed] is the address on its own line
		out = reReplaceNoCase(out, "\[embed[^\]]*\]([\s\S]*?)\[/embed\]", "\1", "all");
		if (not isBlocks) {
			out = autoParagraphs(out);
		}
		// The old site's pictures: every address under wp-content/uploads on its own host(s), in src, href and srcset alike.
		if (arguments.download and arrayLen(arguments.hosts)) {
			pos = 1;
			while (true) {
				found = reFindNoCase("(https?:)?//([a-z0-9.-]+)(:[0-9]+)?/[^""'\s<>()]*?wp-content/uploads/[^""'\s<>()?]+", out, pos, true);
				if (not found.pos[1]) {
					break;
				}
				address = mid(out, found.pos[1], found.len[1]);
				if (arrayFindNoCase(arguments.hosts, mid(out, found.pos[3], found.len[3]))) {
					local.picture = pictureFor((left(address, 2) eq "//" ? "https:" : "") & address, arguments.hosts, true, arguments.remote);
					if (len(local.picture)) {
						out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & local.picture & mid(out, found.pos[1] + found.len[1], len(out));
						pos = found.pos[1] + len(local.picture);
						continue;
					}
				}
				pos = found.pos[1] + found.len[1];
			}
		}
		return trim(out);
	}

	private string function pictureFor(
		required string address,
		required array hosts,
		required boolean download,
		required struct remote
	) output="false"
			hint="For a picture on the old site: notes it for download and returns its package address ({{galaxie-enclosures}}/wordpress/2019/05/name.jpg). Returns the address as it was when it isn't the old site's, or isn't downloaded." {
		var host = lCase(reReplaceNoCase(arguments.address, "^https?://([^/:]+).*$", "\1"));
		var path = "";
		var rel = "";
		if (not arguments.download or not arrayFindNoCase(arguments.hosts, host) or not findNoCase("/wp-content/uploads/", arguments.address)) {
			return arguments.address;
		}
		path = listFirst(mid(arguments.address, findNoCase("/wp-content/uploads/", arguments.address) + 20, len(arguments.address)) & " ", "?##");
		path = trim(urlDecode(path));
		// Names this blog can serve and the import accepts: plain letters, digits and a few signs.
		rel = "enclosures/wordpress/" & reReplace(reReplace(path, "[^A-Za-z0-9/_.()+~-]", "-", "all"), "/{2,}", "/", "all");
		if (not variables.packager.isSafeEnclosurePath(rel)) {
			return arguments.address;
		}
		arguments.remote[rel] = listFirst(arguments.address, "?##");
		return "{{galaxie-enclosures}}/" & mid(rel, len("enclosures/") + 1, len(rel));
	}

	private string function mediaShortcodes(required string text, required struct files) output="false" hint="WordPress's [gallery], [audio] and [video] shortcodes as plain HTML: a gallery is a grid of the pictures it names (ids=...) or else of the pictures attached to the post, and audio and video get the browser's own player. The pictures' addresses are still the old site's here; cleanContent points them at their copies afterwards." {
		var out = arguments.text;
		var found = "";
		var code = "";
		var html = "";
		var ids = [];
		var id = "";
		var att = "";
		var columns = 0;
		var src = "";
		var kind = "";
		var pos = 1;
		if (not reFindNoCase("\[(gallery|audio|video)[\s\]]", out)) {
			return out;
		}
		while (true) {
			found = reFindNoCase("\[(gallery|audio|video)(\s[^\]]*)?\](\s*\[/(audio|video)\])?", out, pos, true);
			if (not found.pos[1]) {
				break;
			}
			kind = lCase(mid(out, found.pos[2], found.len[2]));
			code = found.len[3] ? mid(out, found.pos[3], found.len[3]) : "";
			html = "";
			if (kind eq "gallery") {
				// ids="1,2" (or include=) names the pictures; without them it's the pictures attached to the post.
				ids = listToArray(reReplace(firstOf(shortcodeValue(code, "ids"), shortcodeValue(code, "include")), "[^0-9,]", "", "all"));
				if (not arrayLen(ids)) {
					ids = arguments.files.attached;
				}
				columns = val(shortcodeValue(code, "columns"));
				columns = columns lt 1 ? 3 : min(columns, 9);
				for (id in ids) {
					if (structKeyExists(arguments.files.attachments, id)) {
						att = arguments.files.attachments[id];
						if (reFindNoCase("\.(jpe?g|png|gif|webp|avif)$", listFirst(att.url, "?##"))) {
							html &= '<figure class="wp-block-image"><a href="' & att.url & '"><img src="' & att.url & '" alt="' & encodeForHtmlAttribute(decodeText(att.title)) & '" loading="lazy"></a></figure>' & chr(10);
						}
					}
				}
				if (len(html)) {
					html = '<figure class="wp-block-gallery columns-' & columns & '">' & chr(10) & html & '</figure>';
				}
			} else {
				// [audio src="..."], [audio mp3="..."], [audio https://...], or the post's own attached file.
				src = firstOf(shortcodeValue(code, "src"), shortcodeValue(code, "mp3"), shortcodeValue(code, "m4a"), shortcodeValue(code, "ogg"), shortcodeValue(code, "wav"), shortcodeValue(code, "mp4"), shortcodeValue(code, "webm"));
				if (not len(src) and reFindNoCase("^\s*https?://\S+", code)) {
					src = listFirst(trim(code), " ");
				}
				if (not len(src)) {
					for (id in arguments.files.attached) {
						if (structKeyExists(arguments.files.attachments, id) and reFindNoCase(kind eq "audio" ? "\.(mp3|m4a|ogg|oga|wav)$" : "\.(mp4|m4v|webm|ogv|mov)$", listFirst(arguments.files.attachments[id].url, "?##"))) {
							src = arguments.files.attachments[id].url;
							break;
						}
					}
				}
				if (len(src)) {
					html = '<' & kind & ' controls preload="none" src="' & encodeForHtmlAttribute(src) & '" style="width: 100%;"></' & kind & '>';
				}
			}
			// A shortcode with nothing to show is taken out rather than left as text.
			out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & html & mid(out, found.pos[1] + found.len[1], len(out));
			pos = found.pos[1] + len(html);
		}
		return out;
	}

	private string function shortcodeValue(required string code, required string name) output="false" hint="An attribute of a shortcode: name=""""value"""", name='value' or name=value." {
		var found = reFindNoCase("(^|\s)" & arguments.name & "\s*=\s*(""([^""]*)""|'([^']*)'|([^\s""']+))", arguments.code, 1, true);
		if (not found.pos[1]) {
			return "";
		}
		cfloop(from="4", to="6", index="local.i") {
			if (found.len[local.i]) {
				return trim(mid(arguments.code, found.pos[local.i], found.len[local.i]));
			}
		}
		return "";
	}

	private string function autoParagraphs(
		required string text
	) output="false"
			hint="The classic editor's text has blank lines between paragraphs and WordPress adds the paragraphs when it shows a post. Each block of text becomes a paragraph (single line breaks stay as breaks); blocks that are already HTML blocks (headings, lists, tables...) are left alone. Text inside <pre> is never touched." {
		var out = replace(arguments.text, chr(13), "", "all");
		var keep = [];
		var found = "";
		var parts = [];
		var part = "";
		var i = 0;
		while (true) {
			found = reFindNoCase("<pre[\s>][\s\S]*?</pre>", out, 1, true);
			if (not found.pos[1]) {
				break;
			}
			arrayAppend(keep, mid(out, found.pos[1], found.len[1]));
			out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & chr(10) & chr(10) & "%%galaxieKeep" & arrayLen(keep) & "%%" & chr(10) & chr(10) & mid(out, found.pos[1] + found.len[1], len(out));
		}
		// Like wpautop: a block tag always starts or ends a paragraph, so text next to a heading or list is not wrapped with it, and the line breaks between list items do not become <br>s.
		out = reReplaceNoCase(out, "(<(" & variables.blockTags & ")[\s/>])", chr(10) & chr(10) & "\1", "all");
		out = reReplaceNoCase(out, "(</(" & variables.blockTags & ")>)", "\1" & chr(10) & chr(10), "all");
		for (part in listToArray(reReplace(out, "\n\s*\n", chr(30), "all"), chr(30))) {
			part = trim(part);
			if (not len(part)) {
				continue;
			}
			if (reFind("^%%galaxieKeep\d+%%$", part) or reFindNoCase("^</?(" & variables.blockTags & ")[\s>/]", part)) {
				arrayAppend(parts, part);
			} else if (reFindNoCase("</(" & variables.blockTags & ")>$", part)) {
				// Text that ends a block, such as the last line of a quote: the paragraph goes inside it.
				found = reFindNoCase("^([\s\S]*?)((</(" & variables.blockTags & ")>\s*)+)$", part, 1, true);
				arrayAppend(parts, "<p>" & replace(trim(mid(part, found.pos[2], found.len[2])), chr(10), "<br>" & chr(10), "all") & "</p>" & mid(part, found.pos[3], found.len[3]));
			} else {
				arrayAppend(parts, "<p>" & replace(part, chr(10), "<br>" & chr(10), "all") & "</p>");
			}
		}
		out = arrayToList(parts, chr(10));
		for (i = arrayLen(keep); i >= 1; i--) {
			out = replace(out, "%%galaxieKeep" & i & "%%", keep[i], "all");
		}
		return out;
	}

	private string function describe(
		required string excerpt,
		required string body
	) output="false"
			hint="The excerpt, else the start of the text." {
		var text = len(trim(arguments.excerpt)) ? arguments.excerpt : arguments.body;
		text = trim(reReplace(reReplace(text, "<[^>]*>", " ", "all"), "\s+", " ", "all"));
		text = decodeText(text);
		if (len(text) gt 160) {
			text = left(text, 157);
			text = reReplace(text, "\s+\S*$", "") & "...";
		}
		return text;
	}

	/* //***********************************************************************************************
		Small helpers
	//************************************************************************************************ */

	private string function textOf(
		required any node,
		required string name
	) output="false"
			hint="The text of a node's first child with this name (eg. wp:post_id), or an empty string." {
		var child = "";
		var shortName = listLast(arguments.name, ":");
		for (child in arguments.node.xmlChildren) {
			if (child.xmlName eq arguments.name or (child.xmlName eq shortName and find(":", arguments.name))) {
				// WordPress wraps most text in CDATA; Adobe ColdFusion and Lucee report it in xmlText or xmlCdata.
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
			hint="The WordPress slug as Galaxie writes aliases, else one made from the title." {
		var a = lCase(reReplace(reReplace(trim(arguments.slug), "[^A-Za-z0-9-]+", "-", "all"), "-{2,}", "-", "all"));
		a = reReplace(a, "^-|-$", "", "all");
		return len(a) ? left(a, 95) : left(application.blog.makeAddress(decodeText(arguments.title)), 95);
	}

	private string function decodeText(
		required string text
	) output="false"
			hint="Text with the HTML entities WordPress writes (named ones and numbered ones) turned back into characters." {
		var out = arguments.text;
		var found = "";
		while (reFind('&##([0-9]{2,6});', out)) {
			found = reFind("&##([0-9]{2,6});", out, 1, true);
			out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & chr(val(mid(out, found.pos[2], found.len[2]))) & mid(out, found.pos[1] + found.len[1], len(out));
		}
		out = replaceList(out, "&amp;,&quot;,&lt;,&gt;,&nbsp;,&hellip;,&ndash;,&mdash;,&rsquo;,&lsquo;,&rdquo;,&ldquo;", "&,"",<,>, ,...,-,-,',',"",""");
		return out;
	}

	private string function wpDate(
		required string value
	) output="false"
			hint="A WordPress date (2019-05-18 14:30:00, or an RSS date) as the package writes dates." {
		var v = trim(arguments.value);
		if (reFind("^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$", v) and left(v, 4) gt 1900) {
			return replace(v, " ", "T");
		}
		if (len(v) and isDate(v)) {
			return dateTimeFormat(parseDateTime(v), "yyyy-mm-dd'T'HH:nn:ss");
		}
		return isoNow();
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
