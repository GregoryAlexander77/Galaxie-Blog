<cfcomponent displayName="WixImporter" output="false" hint="Reads a Wix blog through Wix's REST API and writes a Galaxie Blog package's content.json for BlogPackage.cfc to import (2026-11-17, owner). The site owner makes an API key in Wix's API Keys Manager (with the Wix Blog read permission) and copies the site ID from their dashboard's address. Brings every published post (Wix's posts API lists only published ones), its categories and tags, its cover picture and the pictures in it; Wix keeps posts as Ricos JSON, which ricosToHtml() turns into HTML. Pictures on Wix's picture server (static.wixstatic.com) are copied into enclosures/wix/. Each post keeps its Wix address for the redirect. Comments live in a separate Wix app and aren't brought over yet. Wix ids become stable UUIDs (BlogPackage.uuidFromKey), so importing again updates instead of copying. The key is used for this import only and never saved.">

<cfset variables.apiBase = "https://www.wixapis.com">
<cfset variables.mediaBase = "https://static.wixstatic.com/media/">
<cfset variables.pictureHosts = ["static.wixstatic.com"]>

<cffunction name="init" access="public" returntype="any" output="false">
	<cfreturn this>
</cffunction>

<cffunction name="build" access="public" returntype="struct" output="false" hint="Reads the blog from Wix and starts an import job. Returns BlogPackage.openContent's { jobId, preview }.">
	<cfargument name="apiKey" type="string" required="true">
	<cfargument name="siteId" type="string" required="true">
	<cfargument name="downloadPictures" type="boolean" required="false" default="true">
	<cfset var posts = []>
	<cfset var categories = []>
	<cfset var tags = []>
	<cfset var page = "">
	<cfset var offset = 0>
	<cfset var notes = []>
	<cfset var postsPath = "/blog/v3/posts">
	<cfif not reFindNoCase("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", trim(arguments.siteId))>
		<cfthrow type="GalaxiePackage" message="The site ID looks like 1a2b3c4d-1a2b-1a2b-1a2b-1a2b3c4d5e6f. Copy it from your Wix dashboard's address, after /dashboard/.">
	</cfif>
	<!--- Categories and tags first, so posts can point at them. Neither is required. --->
	<cftry>
		<cfset page = callWix("GET", "/blog/v3/categories?paging.limit=100", arguments.apiKey, arguments.siteId)>
		<cfset categories = page.categories ?: []>
		<cfcatch type="GalaxiePackage"><cfrethrow></cfcatch>
		<cfcatch type="any"><cfset arrayAppend(notes, "Wix's categories couldn't be read, so posts come in without them.")></cfcatch>
	</cftry>
	<cftry>
		<cfset page = callWix("POST", "/blog/v3/tags/query", arguments.apiKey, arguments.siteId, { "paging": { "limit": 500 } })>
		<cfset tags = page.tags ?: []>
		<cfcatch type="any"><cfset arrayAppend(notes, "Wix's tags couldn't be read, so posts come in without them.")></cfcatch>
	</cftry>
	<!--- Posts, 100 at a time, with their content and address. --->
	<cfloop condition="true">
		<!--- Wix's docs show the posts at /blog/v3/posts and at /v3/posts: the second is tried when the first isn't there. --->
		<cftry>
			<cfset page = callWix("GET", postsPath & "?paging.limit=100&paging.offset=" & offset & "&fieldsets=RICH_CONTENT&fieldsets=URL&fieldsets=SEO", arguments.apiKey, arguments.siteId)>
			<cfcatch type="WixNotFound">
				<cfif postsPath eq "/v3/posts"><cfthrow type="GalaxiePackage" message="#cfcatch.message#"></cfif>
				<cfset postsPath = "/v3/posts">
				<cfcontinue>
			</cfcatch>
		</cftry>
		<cfset arrayAppend(posts, page.posts ?: [], true)>
		<cfif arrayLen(page.posts ?: []) lt 100 or offset gt 20000><cfbreak></cfif>
		<cfset offset += 100>
	</cfloop>
	<cfreturn buildFromData(posts, categories, tags, arguments.downloadPictures, notes)>
</cffunction>

<cffunction name="buildFromData" access="public" returntype="struct" output="false" hint="Makes the package from Wix's answers (posts, categories, tags as Wix returns them) and starts an import job. Separate from build() so it can be run on saved answers.">
	<cfargument name="posts" type="array" required="true">
	<cfargument name="categories" type="array" required="true">
	<cfargument name="tags" type="array" required="true">
	<cfargument name="downloadPictures" type="boolean" required="true">
	<cfargument name="notes" type="array" required="false">
	<cfset var packager = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.BlogPackage" : "common.cfc.BlogPackage").init()>
	<cfset var pkg = "">
	<cfset var p = "">
	<cfset var c = "">
	<cfset var post = "">
	<cfset var remote = {}>
	<cfset var siteUrl = "">
	<cfset var prefix = "">
	<cfset var cover = "">
	<cfset var html = "">
	<cfset var date = "">
	<cfset var address = "">
	<cfset var noteList = duplicate(arguments.notes ?: [])>
	<cfset variables.packager = packager>
	<cfif not arrayLen(arguments.posts)>
		<cfthrow type="GalaxiePackage" message="Wix sent no published posts for this site. Check the site ID, and that the blog has published posts.">
	</cfif>
	<!--- The site's address, from the first post's (url.base). --->
	<cfloop array="#arguments.posts#" index="p">
		<cfif isStruct(p.url ?: "") and len(p.url.base ?: "")><cfset siteUrl = reReplace(p.url.base, "/+$", "")><cfbreak></cfif>
	</cfloop>
	<cfset prefix = "wix:" & lCase(reReplaceNoCase(siteUrl, "^https?://", "")) & ":">
	<cfset pkg = { "format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": application.blog.getVersion(),
		"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
		"source": { "type": "wix", "title": reReplaceNoCase(siteUrl, "^https?://", ""), "url": siteUrl, "downloadHosts": arguments.downloadPictures ? variables.pictureHosts : [] },
		"authors": [], "categories": [], "tags": [], "media": [], "posts": [], "commenters": [], "comments": [], "files": [], "remoteFiles": [] }>

	<cfloop array="#arguments.categories#" index="c">
		<cfif len(c.id ?: "")>
			<cfset arrayAppend(pkg.categories, { "key": prefix & "category:" & c.id, "parentKey": "",
				"fields": { "Category": firstOf(c.label ?: "", c.title ?: "", c.slug ?: ""), "CategoryAlias": aliasOf(c.slug ?: "", firstOf(c.label ?: "", c.title ?: "")),
					"CategoryDesc": c.description ?: "", "Date": isoNow() } })>
		</cfif>
	</cfloop>
	<cfloop array="#arguments.tags#" index="c">
		<cfif len(c.id ?: "")>
			<cfset arrayAppend(pkg.tags, { "key": prefix & "tag:" & c.id,
				"fields": { "Tag": firstOf(c.label ?: "", c.slug ?: ""), "TagAlias": aliasOf(c.slug ?: "", c.label ?: ""), "Date": isoNow() } })>
		</cfif>
	</cfloop>

	<cfloop array="#arguments.posts#" index="p">
		<cfset html = ricosToHtml(isStruct(p.richContent ?: "") ? (p.richContent.nodes ?: []) : [], arguments.downloadPictures, remote)>
		<cfset date = isoFrom(p.firstPublishedDate ?: "")>
		<cfset post = { "key": prefix & "post:" & p.id, "authorKey": "", "enclosureKey": "", "categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [],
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
			} }>
		<cfloop array="#p.categoryIds ?: []#" index="c"><cfset arrayAppend(post.categories, prefix & "category:" & c)></cfloop>
		<cfloop array="#p.tagIds ?: []#" index="c"><cfset arrayAppend(post.tags, prefix & "tag:" & c)></cfloop>
		<cfloop array="#p.relatedPostIds ?: []#" index="c"><cfset arrayAppend(post.related, prefix & "post:" & c)></cfloop>
		<!--- Its Wix address, for the redirect --->
		<cfif isStruct(p.url ?: "") and len(p.url.path ?: "")>
			<cfset arrayAppend(post.oldUrls, (p.url.base ?: "") & p.url.path)>
		</cfif>
		<!--- The cover picture: the post's cover media, else its hero image. --->
		<cfset cover = "">
		<cfif isStruct(p.media ?: "") and isStruct(p.media.wixMedia ?: "") and isStruct(p.media.wixMedia.image ?: "")>
			<cfset cover = imageAddress(p.media.wixMedia.image)>
		<cfelseif isStruct(p.heroImage ?: "")>
			<cfset cover = imageAddress(p.heroImage)>
		</cfif>
		<cfif len(cover)>
			<cfset address = pictureFor(cover, arguments.downloadPictures, remote)>
			<cfset arrayAppend(pkg.media, { "key": prefix & "media:" & p.id, "mediaType": "image", "mimeType": mimeOf(address),
				"fields": { "MediaUrl": address, "MediaPath": address, "MediaTitle": p.title ?: "", "Date": date } })>
			<cfset post.enclosureKey = prefix & "media:" & p.id>
		</cfif>
		<cfset arrayAppend(pkg.posts, post)>
	</cfloop>

	<cfloop collection="#remote#" item="local.rel"><cfset arrayAppend(pkg.remoteFiles, { "url": remote[local.rel], "rel": local.rel })></cfloop>
	<cfset arrayAppend(noteList, "Comments stay on Wix: they're kept in a separate Wix app and aren't brought over yet.")>
	<cfif not arguments.downloadPictures>
		<cfset arrayAppend(noteList, "The pictures were left on Wix, as you chose. The posts show them only while the Wix site is up.")>
	</cfif>
	<cfset pkg["notes"] = noteList>
	<cfreturn packager.openContent(pkg)>
</cffunction>

<!--- //***********************************************************************************************
	Ricos (Wix's rich content) as HTML
//************************************************************************************************--->

<cffunction name="ricosToHtml" access="public" returntype="string" output="false" hint="Wix's rich content nodes as HTML. Kinds it doesn't know show their text, so nothing written is lost.">
	<cfargument name="nodes" type="array" required="true">
	<cfargument name="download" type="boolean" required="true">
	<cfargument name="remote" type="struct" required="true">
	<cfset var out = []>
	<cfset var n = "">
	<cfloop array="#arguments.nodes#" index="n">
		<cfif isStruct(n)><cfset arrayAppend(out, nodeHtml(n, arguments.download, arguments.remote))></cfif>
	</cfloop>
	<cfreturn arrayToList(out, "")>
</cffunction>

<cffunction name="nodeHtml" access="private" returntype="string" output="false">
	<cfargument name="node" type="struct" required="true">
	<cfargument name="download" type="boolean" required="true">
	<cfargument name="remote" type="struct" required="true">
	<cfset var n = arguments.node>
	<cfset var inner = ricosToHtml(n.nodes ?: [], arguments.download, arguments.remote)>
	<cfset var d = "">
	<cfset var src = "">
	<cfset var item = "">
	<cfset var level = 2>
	<cfset var parts = []>
	<cfswitch expression="#uCase(n.type ?: '')#">
		<cfcase value="TEXT"><cfreturn textHtml(n.textData ?: {})></cfcase>
		<cfcase value="PARAGRAPH"><cfreturn len(trim(inner)) ? "<p>" & inner & "</p>" & chr(10) : ""></cfcase>
		<cfcase value="HEADING">
			<cfset d = n.headingData ?: {}>
			<cfset level = min(6, max(1, val(d.level ?: 2)))>
			<cfreturn "<h" & level & ">" & inner & "</h" & level & ">" & chr(10)>
		</cfcase>
		<cfcase value="BLOCKQUOTE"><cfreturn "<blockquote>" & inner & "</blockquote>" & chr(10)></cfcase>
		<cfcase value="BULLETED_LIST"><cfreturn "<ul>" & inner & "</ul>" & chr(10)></cfcase>
		<cfcase value="ORDERED_LIST"><cfreturn "<ol>" & inner & "</ol>" & chr(10)></cfcase>
		<!--- A list item holds paragraphs; one paragraph needs no <p> inside the <li>. --->
		<cfcase value="LIST_ITEM"><cfreturn "<li>" & reReplace(trim(inner), "^<p>([\s\S]*?)</p>$", "\1") & "</li>"></cfcase>
		<cfcase value="CODE_BLOCK"><cfreturn '<pre class="language-markup"><code>' & inner & '</code></pre>' & chr(10)></cfcase>
		<cfcase value="DIVIDER"><cfreturn "<hr>" & chr(10)></cfcase>
		<cfcase value="IMAGE">
			<cfset d = n.imageData ?: {}>
			<cfset src = imageAddress(d.image ?: {})>
			<cfif not len(src)><cfreturn ""></cfif>
			<cfset src = pictureFor(src, arguments.download, arguments.remote)>
			<cfset local.img = '<img src="' & escapeHtml(src) & '" alt="' & escapeHtml(d.altText ?: "") & '">'>
			<cfif isStruct(d.link ?: "") and len(d.link.url ?: "")>
				<cfset local.img = '<a href="' & escapeHtml(d.link.url) & '">' & local.img & '</a>'>
			</cfif>
			<cfif len(trim(inner)) or len(d.caption ?: "")>
				<cfreturn "<figure>" & local.img & "<figcaption>" & (len(trim(inner)) ? reReplace(inner, "</?p>", "", "all") : escapeHtml(d.caption)) & "</figcaption></figure>" & chr(10)>
			</cfif>
			<cfreturn "<p>" & local.img & "</p>" & chr(10)>
		</cfcase>
		<cfcase value="CAPTION"><cfreturn inner></cfcase>
		<cfcase value="GALLERY">
			<cfset d = n.galleryData ?: {}>
			<cfloop array="#d.items ?: []#" index="item">
				<cfif isStruct(item.image ?: "") and isStruct(item.image.media ?: "")>
					<cfset src = imageAddress(item.image.media)>
					<cfif len(src)>
						<cfset arrayAppend(parts, '<img src="' & escapeHtml(pictureFor(src, arguments.download, arguments.remote)) & '" alt="' & escapeHtml(item.altText ?: (item.title ?: "")) & '">')>
					</cfif>
				</cfif>
			</cfloop>
			<cfreturn arrayLen(parts) ? '<div class="wix-gallery">' & arrayToList(parts, "") & '</div>' & chr(10) : "">
		</cfcase>
		<cfcase value="VIDEO">
			<cfset d = n.videoData ?: {}>
			<cfset src = "">
			<cfif isStruct(d.video ?: "") and isStruct(d.video.src ?: "")>
				<cfset src = d.video.src.url ?: "">
				<cfif not len(src) and len(d.video.src.id ?: "")><cfset src = "https://video.wixstatic.com/" & d.video.src.id></cfif>
			</cfif>
			<cfif reFindNoCase("youtube\.com|youtu\.be|vimeo\.com", src)>
				<cfreturn '<p><a href="' & escapeHtml(src) & '">' & escapeHtml(src) & '</a></p>' & chr(10)>
			</cfif>
			<cfreturn len(src) ? '<video controls src="' & escapeHtml(src) & '"></video>' & chr(10) : "">
		</cfcase>
		<cfcase value="HTML">
			<cfset d = n.htmlData ?: {}>
			<cfif len(d.html ?: "")><cfreturn d.html & chr(10)></cfif>
			<cfreturn len(d.url ?: "") ? '<iframe src="' & escapeHtml(d.url) & '" style="width: 100%; min-height: 400px; border: 0;"></iframe>' & chr(10) : "">
		</cfcase>
		<cfcase value="LINK_PREVIEW,EMBED">
			<cfset d = n.linkPreviewData ?: {}>
			<cfset src = isStruct(d.link ?: "") ? (d.link.url ?: "") : "">
			<cfset local.title = d.title ?: src>
			<cfif not len(src) and isStruct(n.embedData ?: "")><cfset src = isSimpleValue(n.embedData.src ?: "") ? (n.embedData.src ?: "") : ""></cfif>
			<cfif not len(local.title)><cfset local.title = src></cfif>
			<cfreturn len(src) ? '<p><a href="' & escapeHtml(src) & '">' & escapeHtml(local.title) & '</a></p>' & chr(10) : inner>
		</cfcase>
		<cfcase value="TABLE"><cfreturn "<table>" & inner & "</table>" & chr(10)></cfcase>
		<cfcase value="TABLE_ROW"><cfreturn "<tr>" & inner & "</tr>"></cfcase>
		<cfcase value="TABLE_CELL"><cfreturn "<td>" & reReplace(trim(inner), "^<p>([\s\S]*?)</p>$", "\1") & "</td>"></cfcase>
		<cfcase value="BUTTON">
			<cfset d = n.buttonData ?: {}>
			<cfset src = isStruct(d.link ?: "") ? (d.link.url ?: "") : "">
			<cfreturn len(src) ? '<p><a class="k-button" href="' & escapeHtml(src) & '">' & escapeHtml(len(d.text ?: "") ? d.text : src) & '</a></p>' & chr(10) : "">
		</cfcase>
	</cfswitch>
	<!--- Any other kind: whatever text it holds. --->
	<cfreturn inner>
</cffunction>

<cffunction name="textHtml" access="private" returntype="string" output="false" hint="A text node with its decorations: bold, italic, underline, strike-through, links.">
	<cfargument name="data" type="struct" required="true">
	<cfset var out = replace(escapeHtml(arguments.data.text ?: ""), chr(10), "<br>", "all")>
	<cfset var dec = "">
	<cfloop array="#arguments.data.decorations ?: []#" index="dec">
		<cfswitch expression="#uCase(dec.type ?: '')#">
			<cfcase value="BOLD"><cfif val(dec.fontWeightValue ?: 700) ge 600><cfset out = "<strong>" & out & "</strong>"></cfif></cfcase>
			<!--- Adobe ColdFusion's ?: treats false as missing, so these are checked by name. --->
			<cfcase value="ITALIC"><cfif not (structKeyExists(dec, "italicData") and isBoolean(dec.italicData) and not dec.italicData)><cfset out = "<em>" & out & "</em>"></cfif></cfcase>
			<cfcase value="UNDERLINE"><cfif not (structKeyExists(dec, "underlineData") and isBoolean(dec.underlineData) and not dec.underlineData)><cfset out = "<u>" & out & "</u>"></cfif></cfcase>
			<cfcase value="STRIKETHROUGH"><cfset out = "<s>" & out & "</s>"></cfcase>
			<cfcase value="LINK">
				<cfif isStruct(dec.linkData ?: "") and isStruct(dec.linkData.link ?: "") and len(dec.linkData.link.url ?: "")>
					<cfset out = '<a href="' & escapeHtml(dec.linkData.link.url) & '">' & out & '</a>'>
				</cfif>
			</cfcase>
		</cfswitch>
	</cfloop>
	<cfreturn out>
</cffunction>

<cffunction name="imageAddress" access="private" returntype="string" output="false" hint="A Wix image's address: its url, or its Wix media id on Wix's picture server.">
	<cfargument name="image" type="struct" required="true">
	<cfset var src = arguments.image.src ?: arguments.image>
	<cfif not isStruct(src)><cfreturn ""></cfif>
	<cfif len(src.url ?: "")>
		<cfreturn reFindNoCase("^https?://", src.url) ? src.url : variables.mediaBase & src.url>
	</cfif>
	<cfif len(src.id ?: "")>
		<cfreturn reFindNoCase("^https?://", src.id) ? src.id : variables.mediaBase & reReplace(src.id, "^wix:image://v1/([^/]+)/.*$", "\1")>
	</cfif>
	<cfreturn "">
</cffunction>

<cffunction name="pictureFor" access="private" returntype="string" output="false" hint="For a picture on Wix's picture server: notes it for download and returns its package address ({{galaxie-enclosures}}/wix/name.jpg).">
	<cfargument name="address" type="string" required="true">
	<cfargument name="download" type="boolean" required="true">
	<cfargument name="remote" type="struct" required="true">
	<cfset var host = lCase(reReplaceNoCase(arguments.address, "^https?://([^/:]+).*$", "\1"))>
	<cfset var name = "">
	<cfset var rel = "">
	<cfif not arguments.download or not arrayFindNoCase(variables.pictureHosts, host)><cfreturn arguments.address></cfif>
	<!--- The media id is the file's name (eg. 11062b_0a1b2c~mv2.jpg); Wix's resizing path after it (/v1/fill/...) is dropped. --->
	<cfset name = listGetAt(mid(arguments.address, findNoCase("/media/", arguments.address & "/media/") + 7, len(arguments.address)) & "/x", 1, "/?##")>
	<cfset name = reReplace(urlDecode(name), "[^A-Za-z0-9_.()+~-]", "-", "all")>
	<cfif not find(".", name)><cfset name = name & ".jpg"></cfif>
	<cfset rel = "enclosures/wix/" & name>
	<cfif not variables.packager.isSafeEnclosurePath(rel)><cfreturn arguments.address></cfif>
	<cfset arguments.remote[rel] = variables.mediaBase & listGetAt(mid(arguments.address, findNoCase("/media/", arguments.address & "/media/") + 7, len(arguments.address)) & "/x", 1, "/?##")>
	<cfreturn "{{galaxie-enclosures}}/wix/" & name>
</cffunction>

<!--- //***********************************************************************************************
	Wix's API
//************************************************************************************************--->

<cffunction name="callWix" access="private" returntype="struct" output="false" hint="One call to Wix's REST API with the site's API key. Wix's answer as a struct; a refused key or an unknown site becomes a message the window can show.">
	<cfargument name="method" type="string" required="true">
	<cfargument name="path" type="string" required="true">
	<cfargument name="apiKey" type="string" required="true">
	<cfargument name="siteId" type="string" required="true">
	<cfargument name="body" type="struct" required="false">
	<cfset var got = "">
	<cfset var status = 0>
	<cfhttp url="#variables.apiBase##arguments.path#" method="#arguments.method#" timeout="60" result="got" charset="utf-8">
		<cfhttpparam type="header" name="Authorization" value="#trim(arguments.apiKey)#">
		<cfhttpparam type="header" name="wix-site-id" value="#trim(arguments.siteId)#">
		<cfhttpparam type="header" name="Accept" value="application/json">
		<cfif structKeyExists(arguments, "body")>
			<cfhttpparam type="header" name="Content-Type" value="application/json">
			<cfhttpparam type="body" value="#serializeJSON(arguments.body)#">
		</cfif>
	</cfhttp>
	<cfset status = val(left(got.statusCode ?: "0", 3))>
	<cfif status eq 401 or status eq 403>
		<cfthrow type="GalaxiePackage" message="Wix refused the API key (#status#). Check that it's copied whole, that it has the Wix Blog read permission, and that it's for this site.">
	</cfif>
	<cfif status eq 404>
		<cfthrow type="WixNotFound" message="Wix doesn't know #arguments.path# for this site (404). Check the site ID.">
	</cfif>
	<cfif status lt 200 or status ge 300>
		<cfthrow type="GalaxiePackage" message="Wix answered #got.statusCode#: #left(reReplace(toString(got.fileContent), '\s+', ' ', 'all'), 300)#">
	</cfif>
	<cfreturn isJSON(toString(got.fileContent)) ? deserializeJSON(toString(got.fileContent)) : {}>
</cffunction>

<!--- //***********************************************************************************************
	Small helpers
//************************************************************************************************--->

<cffunction name="escapeHtml" access="private" returntype="string" output="false" hint="Text made safe in HTML and in an attribute: only &amp; &lt; &gt; and quotes are changed, the same on Adobe ColdFusion and Lucee (encodeForHtml also turns : / ( into entities on Adobe ColdFusion, which is safe but hard to edit later).">
	<cfargument name="text" type="string" required="true">
	<cfreturn replaceList(arguments.text, "&,<,>,"",'", "&amp;,&lt;,&gt;,&quot;,&##39;")>
</cffunction>

<cffunction name="describe" access="private" returntype="string" output="false">
	<cfargument name="excerpt" type="string" required="true">
	<cfargument name="body" type="string" required="true">
	<cfset var text = len(trim(arguments.excerpt)) ? arguments.excerpt : arguments.body>
	<cfset text = trim(reReplace(reReplace(text, "<[^>]*>", " ", "all"), "\s+", " ", "all"))>
	<cfif len(text) gt 160>
		<cfset text = left(text, 157)>
		<cfset text = reReplace(text, "\s+\S*$", "") & "...">
	</cfif>
	<cfreturn text>
</cffunction>

<cffunction name="aliasOf" access="private" returntype="string" output="false">
	<cfargument name="slug" type="string" required="true">
	<cfargument name="title" type="string" required="true">
	<cfset var a = lCase(reReplace(reReplace(trim(urlDecode(arguments.slug)), "[^A-Za-z0-9-]+", "-", "all"), "-{2,}", "-", "all"))>
	<cfset a = reReplace(a, "^-|-$", "", "all")>
	<cfreturn len(a) ? left(a, 95) : left(application.blog.makeAlias(arguments.title), 95)>
</cffunction>

<cffunction name="firstOf" access="private" returntype="string" output="false">
	<cfset var i = 0>
	<cfloop from="1" to="#structCount(arguments)#" index="i">
		<cfif isSimpleValue(arguments[i]) and len(trim(arguments[i]))><cfreturn trim(arguments[i])></cfif>
	</cfloop>
	<cfreturn "">
</cffunction>

<cffunction name="isoFrom" access="private" returntype="string" output="false" hint="Wix's UTC date (2023-05-01T12:00:00.000Z) in the blog's own time, as the package writes dates.">
	<cfargument name="value" type="string" required="true">
	<cfset var v = reReplace(trim(arguments.value), "(\.\d+)?Z$", "")>
	<cfset var utc = "">
	<cfif not reFind("^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$", v)><cfreturn isoNow()></cfif>
	<cfset utc = parseDateTime(replace(v, "T", " "))>
	<!--- The blog's clock is ahead of (or behind) UTC by this much. --->
	<cfset utc = dateAdd("n", dateDiff("n", dateConvert("local2utc", now()), application.blog.blogNow()), utc)>
	<cfreturn dateTimeFormat(utc, "yyyy-mm-dd'T'HH:nn:ss")>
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
