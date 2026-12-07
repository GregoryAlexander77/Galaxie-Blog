<cfcomponent displayName="WordPressImporter" output="false" hint="Reads a WordPress export file (WXR: Tools > Export > All content in the WordPress admin) and writes a Galaxie Blog package's content.json for BlogPackage.cfc to import (2026-11-17, owner). Posts, pages, categories (with their parents), tags, authors, comments (with replies), featured images and the pictures in posts. Pictures stored on the old site (wp-content/uploads) are downloaded into enclosures/wordpress/ during the import, and the posts point at them there. Each post keeps its old address and its ?p= short link, so old links are sent to the new address (Application.cfc moveOldAddress). WordPress ids become stable UUIDs (BlogPackage.uuidFromKey), so importing the same file again updates instead of copying.">

<cfset variables.blockTags = "p|div|ul|ol|li|h[1-6]|table|blockquote|pre|figure|hr|form|section|article|aside|header|footer|nav|iframe|script|style|dl|audio|video">

<!--- The WordPress class names those rules are for. --->
<cfset variables.wordPressClasses = "class=""[^""]*(wp-block-|wp-caption|align(left|right|center)|blocks-gallery|has-[a-z-]+-font-size|has-text-align)">

<!--- The few layout rules a WordPress theme gives its posts, for imported posts that use them (see readFile). They only touch WordPress's own class names. --->
<cfset variables.wordPressCss = arrayToList([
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
], chr(10))>

<cffunction name="init" access="public" returntype="any" output="false">
	<cfreturn this>
</cffunction>

<cffunction name="build" access="public" returntype="struct" output="false" hint="Makes the package content from the export file and starts an import job. Returns BlogPackage.openContent's { jobId, preview }.">
	<cfargument name="xmlPath" type="string" required="true">
	<cfargument name="downloadPictures" type="boolean" required="false" default="true">
	<cfset var packager = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.BlogPackage" : "common.cfc.BlogPackage").init()>
	<cfset var doc = "">
	<cfset var channel = "">
	<cfset var node = "">
	<cfset var child = "">
	<cfset var item = "">
	<cfset var pkg = "">
	<cfset var siteUrl = "">
	<cfset var host = "">
	<cfset var hosts = []>
	<cfset var prefix = "">
	<cfset var attachments = {}>
	<cfset var attachedTo = {}>
	<cfset var remote = {}>
	<cfset var commenters = {}>
	<cfset var notes = []>
	<cfset var categoryParents = {}>
	<cfset var type = "">
	<cfset var status = "">
	<cfset var postId = "">
	<cfset var content = "">
	<cfset var more = "">
	<cfset var thumbId = "">
	<cfset var post = "">
	<cfset var c = "">
	<cfset var approved = "">
	<cfset var email = "">
	<cfset var commenterKey = "">
	<cfset var link = "">

	<cfset variables.packager = packager>
	<cftry>
		<cfset doc = xmlParse(fileRead(arguments.xmlPath, "utf-8"))>
		<cfcatch type="any">
			<cfthrow type="GalaxiePackage" message="This file couldn't be read as a WordPress export: #cfcatch.message#">
		</cfcatch>
	</cftry>
	<cfif not structKeyExists(doc, "rss") or not structKeyExists(doc.rss, "channel")>
		<cfthrow type="GalaxiePackage" message="This isn't a WordPress export file. In WordPress, use Tools > Export > All content.">
	</cfif>
	<cfset channel = doc.rss.channel>
	<cfset siteUrl = reReplace(firstOf(textOf(channel, "wp:base_blog_url"), textOf(channel, "wp:base_site_url"), textOf(channel, "link")), "/+$", "")>
	<cfif not len(textOf(channel, "wp:wxr_version")) and not len(siteUrl)>
		<cfthrow type="GalaxiePackage" message="This isn't a WordPress export file. In WordPress, use Tools > Export > All content.">
	</cfif>
	<cfset host = lCase(reReplaceNoCase(siteUrl, "^https?://([^/:]+).*$", "\1"))>
	<cfset prefix = "wordpress:" & host & ":">
	<!--- The old site's pictures may be linked with or without www. --->
	<cfif len(host)>
		<cfset arrayAppend(hosts, host)>
		<cfset arrayAppend(hosts, left(host, 4) eq "www." ? mid(host, 5, len(host)) : "www." & host)>
	</cfif>
	<cfloop list="#textOf(channel, 'wp:base_site_url')#" index="local.u">
		<cfset local.h = lCase(reReplaceNoCase(local.u, "^https?://([^/:]+).*$", "\1"))>
		<cfif len(local.h) and not arrayFindNoCase(hosts, local.h)><cfset arrayAppend(hosts, local.h)></cfif>
	</cfloop>

	<cfset pkg = { "format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": application.blog.getVersion(),
		"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
		"source": { "type": "wordpress", "title": textOf(channel, "title"), "url": siteUrl, "downloadHosts": arguments.downloadPictures ? hosts : [] },
		"authors": [], "categories": [], "tags": [], "media": [], "posts": [], "commenters": [], "comments": [], "files": [], "remoteFiles": [] }>

	<!--- Authors, categories and tags are listed once at the top of the file. --->
	<cfloop array="#channel.xmlChildren#" index="node">
		<cfswitch expression="#node.xmlName#">
			<cfcase value="wp:author">
				<cfset arrayAppend(pkg.authors, { "key": prefix & "user:" & lCase(textOf(node, "wp:author_login")), "userName": textOf(node, "wp:author_login"),
					"displayName": textOf(node, "wp:author_display_name"), "fullName": trim(textOf(node, "wp:author_first_name") & " " & textOf(node, "wp:author_last_name")),
					"firstName": textOf(node, "wp:author_first_name"), "lastName": textOf(node, "wp:author_last_name"), "email": textOf(node, "wp:author_email") })>
			</cfcase>
			<cfcase value="wp:category">
				<cfset local.slug = lCase(urlDecode(textOf(node, "wp:category_nicename")))>
				<cfif len(local.slug)>
					<cfset arrayAppend(pkg.categories, { "key": prefix & "category:" & local.slug,
						"parentKey": len(textOf(node, "wp:category_parent")) ? prefix & "category:" & lCase(urlDecode(textOf(node, "wp:category_parent"))) : "",
						"fields": { "Category": decodeText(textOf(node, "wp:cat_name")), "CategoryAlias": aliasOf(local.slug, textOf(node, "wp:cat_name")),
							"CategoryDesc": decodeText(textOf(node, "wp:category_description")), "Date": isoNow() } })>
				</cfif>
			</cfcase>
			<cfcase value="wp:tag">
				<cfset local.slug = lCase(urlDecode(textOf(node, "wp:tag_slug")))>
				<cfif len(local.slug)>
					<cfset arrayAppend(pkg.tags, { "key": prefix & "tag:" & local.slug,
						"fields": { "Tag": decodeText(textOf(node, "wp:tag_name")), "TagAlias": aliasOf(local.slug, textOf(node, "wp:tag_name")),
							"TagDesc": decodeText(textOf(node, "wp:tag_description")), "Date": isoNow() } })>
				</cfif>
			</cfcase>
		</cfswitch>
	</cfloop>

	<!--- Attachments first: the featured image of a post is an attachment's id. --->
	<cfloop array="#channel.xmlChildren#" index="node">
		<cfif node.xmlName eq "item" and textOf(node, "wp:post_type") eq "attachment" and len(textOf(node, "wp:attachment_url"))>
			<cfset attachments[textOf(node, "wp:post_id")] = { url: textOf(node, "wp:attachment_url"), title: textOf(node, "title") }>
			<!--- A [gallery] or [audio] without ids shows the files attached to its post. --->
			<cfset local.parentId = textOf(node, "wp:post_parent")>
			<cfif val(local.parentId)>
				<cfif not structKeyExists(attachedTo, local.parentId)><cfset attachedTo[local.parentId] = []></cfif>
				<cfset arrayAppend(attachedTo[local.parentId], textOf(node, "wp:post_id"))>
			</cfif>
		</cfif>
	</cfloop>

	<!--- Posts and pages --->
	<cfloop array="#channel.xmlChildren#" index="node">
		<cfif node.xmlName neq "item"><cfcontinue></cfif>
		<cfset type = textOf(node, "wp:post_type")>
		<cfset status = textOf(node, "wp:status")>
		<cfif not listFind("post,page", type) or listFindNoCase("trash,auto-draft,inherit", status)><cfcontinue></cfif>
		<cfset postId = textOf(node, "wp:post_id")>
		<cfset content = textOf(node, "content:encoded")>
		<!--- WordPress's "more" marker splits the post: the rest is Galaxie's More section. --->
		<cfset more = "">
		<cfset local.morePos = reFindNoCase("<!--more(.*?)-->", content)>
		<cfif local.morePos>
			<cfset more = mid(content, local.morePos, len(content))>
			<cfset more = reReplaceNoCase(more, "^<!--more(.*?)-->", "")>
			<cfset content = local.morePos gt 1 ? left(content, local.morePos - 1) : "">
		</cfif>
		<cfset local.files = { "attachments": attachments, "attached": attachedTo[postId] ?: [] }>
		<cfset content = cleanContent(content, hosts, arguments.downloadPictures, remote, local.files)>
		<cfset more = cleanContent(more, hosts, arguments.downloadPictures, remote, local.files)>
		<cfset local.date = wpDate(firstOf(textOf(node, "wp:post_date"), textOf(node, "pubDate")))>
		<cfset post = { "key": prefix & "post:" & postId, "authorKey": len(textOf(node, "dc:creator")) ? prefix & "user:" & lCase(textOf(node, "dc:creator")) : "",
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
			} }>
		<!--- WordPress's own layout (galleries, pictures on the left or right, captions, columns...) comes from its theme. Only a post that uses it gets a copy of those rules, in its Post CSS. --->
		<cfset local.usesWordPressLayout = reFindNoCase(variables.wordPressClasses, content & more) gt 0>
		<cfif local.usesWordPressLayout>
			<cfset post.fields["CSS"] = variables.wordPressCss>
		</cfif>
		<!--- Its old addresses: the permalink and WordPress's short link. --->
		<cfset link = textOf(node, "link")>
		<!--- Only a published post owns its pretty address: a draft's may be a date archive (eg. /2019/07/01/). --->
		<cfif len(link) and listFindNoCase("publish,future", status) and len(textOf(node, "wp:post_name"))><cfset arrayAppend(post.oldUrls, link)></cfif>
		<!--- The short link is from the WordPress site's own address, which may be in a folder (https://example.com/blog/?p=12). --->
		<cfset arrayAppend(post.oldUrls, siteUrl & (type eq "page" ? "/?page_id=" : "/?p=") & postId)>
		<cfset thumbId = "">
		<cfloop array="#node.xmlChildren#" index="child">
			<cfif child.xmlName eq "category" and len(child.xmlAttributes.nicename ?: "")>
				<cfif (child.xmlAttributes.domain ?: "") eq "category">
					<cfset arrayAppend(post.categories, prefix & "category:" & lCase(urlDecode(child.xmlAttributes.nicename)))>
				<cfelseif (child.xmlAttributes.domain ?: "") eq "post_tag">
					<cfset arrayAppend(post.tags, prefix & "tag:" & lCase(urlDecode(child.xmlAttributes.nicename)))>
				</cfif>
			<cfelseif child.xmlName eq "wp:postmeta" and textOf(child, "wp:meta_key") eq "_thumbnail_id">
				<cfset thumbId = textOf(child, "wp:meta_value")>
			<cfelseif child.xmlName eq "wp:comment">
				<cfset c = child>
				<cfset approved = textOf(c, "wp:comment_approved")>
				<!--- Spam, trash, pingbacks and trackbacks stay behind. --->
				<cfif listFindNoCase("spam,trash,post-trashed", approved) or listFindNoCase("pingback,trackback", textOf(c, "wp:comment_type"))><cfcontinue></cfif>
				<cfset email = lCase(trim(textOf(c, "wp:comment_author_email")))>
				<cfset commenterKey = prefix & "commenter:" & (len(email) ? email : lCase(trim(textOf(c, "wp:comment_author"))))>
				<cfif not structKeyExists(commenters, commenterKey)>
					<cfset commenters[commenterKey] = true>
					<cfset arrayAppend(pkg.commenters, { "key": commenterKey, "fields": { "FullName": decodeText(textOf(c, "wp:comment_author")), "Email": email,
						"Website": textOf(c, "wp:comment_author_url"), "Date": wpDate(textOf(c, "wp:comment_date")) } })>
				</cfif>
				<cfset arrayAppend(pkg.comments, { "key": prefix & "comment:" & textOf(c, "wp:comment_id"), "postKey": post.key,
					"parentKey": val(textOf(c, "wp:comment_parent")) ? prefix & "comment:" & textOf(c, "wp:comment_parent") : "",
					"commenterKey": commenterKey, "authorKey": "",
					"fields": { "CommentUuid": packager.uuidFromKey(prefix & "comment:" & textOf(c, "wp:comment_id")), "Comment": textOf(c, "wp:comment_content"),
						"DatePosted": wpDate(textOf(c, "wp:comment_date")), "Date": wpDate(textOf(c, "wp:comment_date")),
						"Approved": approved eq "1" ? "1" : "0", "Moderated": approved eq "1" ? "1" : "0",
						"Subscribe": "0", "Promote": "0", "Hide": "0", "Spam": "0", "Remove": "0" } })>
			</cfif>
		</cfloop>
		<!--- The featured image is the post's cover picture. --->
		<cfif len(thumbId) and structKeyExists(attachments, thumbId)>
			<cfset local.picture = pictureFor(attachments[thumbId].url, hosts, arguments.downloadPictures, remote)>
			<cfif len(local.picture)>
				<cfset arrayAppend(pkg.media, { "key": prefix & "media:" & thumbId, "mediaType": "image", "mimeType": mimeOf(local.picture),
					"fields": { "MediaUrl": local.picture, "MediaPath": local.picture, "MediaTitle": decodeText(attachments[thumbId].title), "Date": local.date } })>
				<cfset post.enclosureKey = prefix & "media:" & thumbId>
			</cfif>
		</cfif>
		<cfset arrayAppend(pkg.posts, post)>
	</cfloop>

	<cfif not arrayLen(pkg.posts)>
		<cfthrow type="GalaxiePackage" message="This WordPress export has no posts or pages in it. In WordPress, use Tools > Export > All content.">
	</cfif>
	<cfloop collection="#remote#" item="local.rel"><cfset arrayAppend(pkg.remoteFiles, { "url": remote[local.rel], "rel": local.rel })></cfloop>
	<cfif not arguments.downloadPictures>
		<cfset arrayAppend(notes, "The pictures were left on the old site, as you chose. The posts show them only while that site is up.")>
	</cfif>
	<cfset pkg["notes"] = notes>
	<cfreturn packager.openContent(pkg)>
</cffunction>

<!--- //***********************************************************************************************
	Content
//************************************************************************************************--->

<cffunction name="cleanContent" access="private" returntype="string" output="false" hint="WordPress's stored text as Galaxie shows it: block-editor markers taken out, [caption] as a picture with a caption, paragraphs for the classic editor's plain text (what WordPress's wpautop does when it shows a post), and the old site's pictures pointed at their copies here.">
	<cfargument name="text" type="string" required="true">
	<cfargument name="hosts" type="array" required="true">
	<cfargument name="download" type="boolean" required="true">
	<cfargument name="remote" type="struct" required="true">
	<cfargument name="files" type="struct" required="false" default="#{ attachments: {}, attached: [] }#" hint="The export's attachments by id, and the ids attached to this post, for [gallery] and [audio].">
	<cfset var out = arguments.text>
	<cfset var found = "">
	<cfset var pos = 1>
	<cfset var address = "">
	<cfif not len(trim(out))><cfreturn ""></cfif>
	<cfset out = mediaShortcodes(out, arguments.files)>
	<cfset var isBlocks = find("<!-- wp:", out) gt 0>
	<!--- The block editor's markers --->
	<cfset out = reReplace(out, "<!--\s*/?wp:[^>]*?-->", "", "all")>
	<!--- [caption ...]<img ...> The caption[/caption] --->
	<cfset out = reReplaceNoCase(out, "\[caption[^\]]*\]\s*((<a[^>]*>)?\s*<img[^>]*>\s*(</a>)?)\s*([\s\S]*?)\[/caption\]", '<figure class="wp-caption">\1<figcaption>\4</figcaption></figure>', "all")>
	<!--- [embed]https://...[/embed] is the address on its own line --->
	<cfset out = reReplaceNoCase(out, "\[embed[^\]]*\]([\s\S]*?)\[/embed\]", "\1", "all")>
	<cfif not isBlocks>
		<cfset out = autoParagraphs(out)>
	</cfif>
	<!--- The old site's pictures: every address under wp-content/uploads on its own host(s), in src, href and srcset alike. --->
	<cfif arguments.download and arrayLen(arguments.hosts)>
		<cfset pos = 1>
		<cfloop condition="true">
			<cfset found = reFindNoCase("(https?:)?//([a-z0-9.-]+)(:[0-9]+)?/[^""'\s<>()]*?wp-content/uploads/[^""'\s<>()?]+", out, pos, true)>
			<cfif not found.pos[1]><cfbreak></cfif>
			<cfset address = mid(out, found.pos[1], found.len[1])>
			<cfif arrayFindNoCase(arguments.hosts, mid(out, found.pos[3], found.len[3]))>
				<cfset local.picture = pictureFor((left(address, 2) eq "//" ? "https:" : "") & address, arguments.hosts, true, arguments.remote)>
				<cfif len(local.picture)>
					<cfset out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & local.picture & mid(out, found.pos[1] + found.len[1], len(out))>
					<cfset pos = found.pos[1] + len(local.picture)>
					<cfcontinue>
				</cfif>
			</cfif>
			<cfset pos = found.pos[1] + found.len[1]>
		</cfloop>
	</cfif>
	<cfreturn trim(out)>
</cffunction>

<cffunction name="pictureFor" access="private" returntype="string" output="false" hint="For a picture on the old site: notes it for download and returns its package address ({{galaxie-enclosures}}/wordpress/2019/05/name.jpg). Returns the address as it was when it isn't the old site's, or isn't downloaded.">
	<cfargument name="address" type="string" required="true">
	<cfargument name="hosts" type="array" required="true">
	<cfargument name="download" type="boolean" required="true">
	<cfargument name="remote" type="struct" required="true">
	<cfset var host = lCase(reReplaceNoCase(arguments.address, "^https?://([^/:]+).*$", "\1"))>
	<cfset var path = "">
	<cfset var rel = "">
	<cfif not arguments.download or not arrayFindNoCase(arguments.hosts, host) or not findNoCase("/wp-content/uploads/", arguments.address)>
		<cfreturn arguments.address>
	</cfif>
	<cfset path = listFirst(mid(arguments.address, findNoCase("/wp-content/uploads/", arguments.address) + 20, len(arguments.address)) & " ", "?##")>
	<cfset path = trim(urlDecode(path))>
	<!--- Names this blog can serve and the import accepts: plain letters, digits and a few signs. --->
	<cfset rel = "enclosures/wordpress/" & reReplace(reReplace(path, "[^A-Za-z0-9/_.()+~-]", "-", "all"), "/{2,}", "/", "all")>
	<cfif not variables.packager.isSafeEnclosurePath(rel)>
		<cfreturn arguments.address>
	</cfif>
	<cfset arguments.remote[rel] = listFirst(arguments.address, "?##")>
	<cfreturn "{{galaxie-enclosures}}/" & mid(rel, len("enclosures/") + 1, len(rel))>
</cffunction>

<cffunction name="mediaShortcodes" access="private" returntype="string" output="false" hint="WordPress's [gallery], [audio] and [video] shortcodes as plain HTML: a gallery is a grid of the pictures it names (ids=...) or else of the pictures attached to the post, and audio and video get the browser's own player. The pictures' addresses are still the old site's here; cleanContent points them at their copies afterwards.">
	<cfargument name="text" type="string" required="true">
	<cfargument name="files" type="struct" required="true">
	<cfset var out = arguments.text>
	<cfset var found = "">
	<cfset var code = "">
	<cfset var html = "">
	<cfset var ids = []>
	<cfset var id = "">
	<cfset var att = "">
	<cfset var columns = 0>
	<cfset var src = "">
	<cfset var kind = "">
	<cfset var pos = 1>
	<cfif not reFindNoCase("\[(gallery|audio|video)[\s\]]", out)><cfreturn out></cfif>
	<cfloop condition="true">
		<cfset found = reFindNoCase("\[(gallery|audio|video)(\s[^\]]*)?\](\s*\[/(audio|video)\])?", out, pos, true)>
		<cfif not found.pos[1]><cfbreak></cfif>
		<cfset kind = lCase(mid(out, found.pos[2], found.len[2]))>
		<cfset code = found.len[3] ? mid(out, found.pos[3], found.len[3]) : "">
		<cfset html = "">
		<cfif kind eq "gallery">
			<!--- ids="1,2" (or include=) names the pictures; without them it's the pictures attached to the post. --->
			<cfset ids = listToArray(reReplace(firstOf(shortcodeValue(code, "ids"), shortcodeValue(code, "include")), "[^0-9,]", "", "all"))>
			<cfif not arrayLen(ids)><cfset ids = arguments.files.attached></cfif>
			<cfset columns = val(shortcodeValue(code, "columns"))>
			<cfset columns = columns lt 1 ? 3 : min(columns, 9)>
			<cfloop array="#ids#" index="id">
				<cfif structKeyExists(arguments.files.attachments, id)>
					<cfset att = arguments.files.attachments[id]>
					<cfif reFindNoCase("\.(jpe?g|png|gif|webp|avif)$", listFirst(att.url, "?##"))>
						<cfset html &= '<figure class="wp-block-image"><a href="' & att.url & '"><img src="' & att.url & '" alt="' & encodeForHtmlAttribute(decodeText(att.title)) & '" loading="lazy"></a></figure>' & chr(10)>
					</cfif>
				</cfif>
			</cfloop>
			<cfif len(html)>
				<cfset html = '<figure class="wp-block-gallery columns-' & columns & '">' & chr(10) & html & '</figure>'>
			</cfif>
		<cfelse>
			<!--- [audio src="..."], [audio mp3="..."], [audio https://...], or the post's own attached file. --->
			<cfset src = firstOf(shortcodeValue(code, "src"), shortcodeValue(code, "mp3"), shortcodeValue(code, "m4a"), shortcodeValue(code, "ogg"), shortcodeValue(code, "wav"), shortcodeValue(code, "mp4"), shortcodeValue(code, "webm"))>
			<cfif not len(src) and reFindNoCase("^\s*https?://\S+", code)>
				<cfset src = listFirst(trim(code), " ")>
			</cfif>
			<cfif not len(src)>
				<cfloop array="#arguments.files.attached#" index="id">
					<cfif structKeyExists(arguments.files.attachments, id) and reFindNoCase(kind eq "audio" ? "\.(mp3|m4a|ogg|oga|wav)$" : "\.(mp4|m4v|webm|ogv|mov)$", listFirst(arguments.files.attachments[id].url, "?##"))>
						<cfset src = arguments.files.attachments[id].url>
						<cfbreak>
					</cfif>
				</cfloop>
			</cfif>
			<cfif len(src)>
				<cfset html = '<' & kind & ' controls preload="none" src="' & encodeForHtmlAttribute(src) & '" style="width: 100%;"></' & kind & '>'>
			</cfif>
		</cfif>
		<!--- A shortcode with nothing to show is taken out rather than left as text. --->
		<cfset out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & html & mid(out, found.pos[1] + found.len[1], len(out))>
		<cfset pos = found.pos[1] + len(html)>
	</cfloop>
	<cfreturn out>
</cffunction>

<cffunction name="shortcodeValue" access="private" returntype="string" output="false" hint="An attribute of a shortcode: name=""value"", name='value' or name=value.">
	<cfargument name="code" type="string" required="true">
	<cfargument name="name" type="string" required="true">
	<cfset var found = reFindNoCase("(^|\s)" & arguments.name & "\s*=\s*(""([^""]*)""|'([^']*)'|([^\s""']+))", arguments.code, 1, true)>
	<cfif not found.pos[1]><cfreturn ""></cfif>
	<cfloop from="4" to="6" index="local.i">
		<cfif found.len[local.i]><cfreturn trim(mid(arguments.code, found.pos[local.i], found.len[local.i]))></cfif>
	</cfloop>
	<cfreturn "">
</cffunction>

<cffunction name="autoParagraphs" access="private" returntype="string" output="false" hint="The classic editor's text has blank lines between paragraphs and WordPress adds the paragraphs when it shows a post. Each block of text becomes a paragraph (single line breaks stay as breaks); blocks that are already HTML blocks (headings, lists, tables...) are left alone. Text inside <pre> is never touched.">
	<cfargument name="text" type="string" required="true">
	<cfset var out = replace(arguments.text, chr(13), "", "all")>
	<cfset var keep = []>
	<cfset var found = "">
	<cfset var parts = []>
	<cfset var part = "">
	<cfset var i = 0>
	<cfloop condition="true">
		<cfset found = reFindNoCase("<pre[\s>][\s\S]*?</pre>", out, 1, true)>
		<cfif not found.pos[1]><cfbreak></cfif>
		<cfset arrayAppend(keep, mid(out, found.pos[1], found.len[1]))>
		<cfset out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & chr(10) & chr(10) & "%%galaxieKeep" & arrayLen(keep) & "%%" & chr(10) & chr(10) & mid(out, found.pos[1] + found.len[1], len(out))>
	</cfloop>
	<!--- Like wpautop: a block tag always starts or ends a paragraph, so text next to a heading or list is not wrapped with it, and the line breaks between list items do not become <br>s. --->
	<cfset out = reReplaceNoCase(out, "(<(" & variables.blockTags & ")[\s/>])", chr(10) & chr(10) & "\1", "all")>
	<cfset out = reReplaceNoCase(out, "(</(" & variables.blockTags & ")>)", "\1" & chr(10) & chr(10), "all")>
	<cfloop array="#listToArray(reReplace(out, "\n\s*\n", chr(30), "all"), chr(30))#" index="part">
		<cfset part = trim(part)>
		<cfif not len(part)><cfcontinue></cfif>
		<cfif reFind("^%%galaxieKeep\d+%%$", part) or reFindNoCase("^</?(" & variables.blockTags & ")[\s>/]", part)>
			<cfset arrayAppend(parts, part)>
		<cfelseif reFindNoCase("</(" & variables.blockTags & ")>$", part)>
			<!--- Text that ends a block, such as the last line of a quote: the paragraph goes inside it. --->
			<cfset found = reFindNoCase("^([\s\S]*?)((</(" & variables.blockTags & ")>\s*)+)$", part, 1, true)>
			<cfset arrayAppend(parts, "<p>" & replace(trim(mid(part, found.pos[2], found.len[2])), chr(10), "<br>" & chr(10), "all") & "</p>" & mid(part, found.pos[3], found.len[3]))>
		<cfelse>
			<cfset arrayAppend(parts, "<p>" & replace(part, chr(10), "<br>" & chr(10), "all") & "</p>")>
		</cfif>
	</cfloop>
	<cfset out = arrayToList(parts, chr(10))>
	<cfloop from="#arrayLen(keep)#" to="1" step="-1" index="i">
		<cfset out = replace(out, "%%galaxieKeep" & i & "%%", keep[i], "all")>
	</cfloop>
	<cfreturn out>
</cffunction>

<cffunction name="describe" access="private" returntype="string" output="false" hint="The excerpt, else the start of the text.">
	<cfargument name="excerpt" type="string" required="true">
	<cfargument name="body" type="string" required="true">
	<cfset var text = len(trim(arguments.excerpt)) ? arguments.excerpt : arguments.body>
	<cfset text = trim(reReplace(reReplace(text, "<[^>]*>", " ", "all"), "\s+", " ", "all"))>
	<cfset text = decodeText(text)>
	<cfif len(text) gt 160>
		<cfset text = left(text, 157)>
		<cfset text = reReplace(text, "\s+\S*$", "") & "...">
	</cfif>
	<cfreturn text>
</cffunction>

<!--- //***********************************************************************************************
	Small helpers
//************************************************************************************************--->

<cffunction name="textOf" access="private" returntype="string" output="false" hint="The text of a node's first child with this name (eg. wp:post_id), or an empty string.">
	<cfargument name="node" type="any" required="true">
	<cfargument name="name" type="string" required="true">
	<cfset var child = "">
	<cfset var shortName = listLast(arguments.name, ":")>
	<cfloop array="#arguments.node.xmlChildren#" index="child">
		<cfif child.xmlName eq arguments.name or (child.xmlName eq shortName and find(":", arguments.name))>
			<!--- WordPress wraps most text in CDATA; Adobe ColdFusion and Lucee report it in xmlText or xmlCdata. --->
			<cfif len(trim(child.xmlText))><cfreturn trim(child.xmlText)></cfif>
			<cfreturn structKeyExists(child, "xmlCdata") ? trim(child.xmlCdata) : "">
		</cfif>
	</cfloop>
	<cfreturn "">
</cffunction>

<cffunction name="firstOf" access="private" returntype="string" output="false">
	<cfset var i = 0>
	<cfloop from="1" to="#structCount(arguments)#" index="i">
		<cfif isSimpleValue(arguments[i]) and len(trim(arguments[i]))><cfreturn trim(arguments[i])></cfif>
	</cfloop>
	<cfreturn "">
</cffunction>

<cffunction name="aliasOf" access="private" returntype="string" output="false" hint="The WordPress slug as Galaxie writes aliases, else one made from the title.">
	<cfargument name="slug" type="string" required="true">
	<cfargument name="title" type="string" required="true">
	<cfset var a = lCase(reReplace(reReplace(trim(arguments.slug), "[^A-Za-z0-9-]+", "-", "all"), "-{2,}", "-", "all"))>
	<cfset a = reReplace(a, "^-|-$", "", "all")>
	<cfreturn len(a) ? left(a, 95) : left(application.blog.makeAlias(decodeText(arguments.title)), 95)>
</cffunction>

<cffunction name="decodeText" access="private" returntype="string" output="false" hint="Text with the HTML entities WordPress writes (named ones and numbered ones) turned back into characters.">
	<cfargument name="text" type="string" required="true">
	<cfset var out = arguments.text>
	<cfset var found = "">
	<cfloop condition="reFind('&##([0-9]{2,6});', out)">
		<cfset found = reFind("&##([0-9]{2,6});", out, 1, true)>
		<cfset out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & chr(val(mid(out, found.pos[2], found.len[2]))) & mid(out, found.pos[1] + found.len[1], len(out))>
	</cfloop>
	<cfset out = replaceList(out, "&amp;,&quot;,&lt;,&gt;,&nbsp;,&hellip;,&ndash;,&mdash;,&rsquo;,&lsquo;,&rdquo;,&ldquo;", "&,"",<,>, ,...,-,-,',',"",""")>
	<cfreturn out>
</cffunction>

<cffunction name="wpDate" access="private" returntype="string" output="false" hint="A WordPress date (2019-05-18 14:30:00, or an RSS date) as the package writes dates.">
	<cfargument name="value" type="string" required="true">
	<cfset var v = trim(arguments.value)>
	<cfif reFind("^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$", v) and left(v, 4) gt 1900>
		<cfreturn replace(v, " ", "T")>
	</cfif>
	<cfif len(v) and isDate(v)>
		<cfreturn dateTimeFormat(parseDateTime(v), "yyyy-mm-dd'T'HH:nn:ss")>
	</cfif>
	<cfreturn isoNow()>
</cffunction>

<cffunction name="mimeOf" access="private" returntype="string" output="false">
	<cfargument name="address" type="string" required="true">
	<cfset var ext = lCase(listLast(listFirst(arguments.address, "?"), "."))>
	<cfset var types = { "jpg": "image/jpeg", "jpeg": "image/jpeg", "png": "image/png", "gif": "image/gif", "webp": "image/webp", "svg": "image/svg+xml", "avif": "image/avif" }>
	<cfreturn types[ext] ?: "">
</cffunction>

<cffunction name="isoNow" access="private" returntype="string" output="false">
	<cfreturn dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss")>
</cffunction>

</cfcomponent>
