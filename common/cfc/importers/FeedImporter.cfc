<cfcomponent displayName="FeedImporter" output="false" hint="Reads a blog's RSS or Atom feed and writes a Galaxie Blog package's content for BlogPackage.cfc to import (2026-11-19, owner: 'it would be a nice have to populate our test sites'). Works with almost any blog without a key or an export file. Posts with their title, date, author, categories and text, and the pictures in them on the blog's own site. Goes back through older posts where the feed allows it: Atom's next link, WordPress's ?paged=, and Galaxie's own ?page=. Each post gets a stable UUID from its id in the feed (BlogPackage.uuidFromKey), so importing the same feed again updates instead of copying. Old addresses are not kept: the posts still belong to the blog they came from.">

<!---
	What a feed can't give: comments, drafts, pages, and (on many blogs) the whole post. When a feed has only a summary, the summary is
	what comes in, and the summary at the end says how many. A Galaxie feed is read with mode=full, which has the whole post.
	Dates are moved into this blog's time. Pictures on the feed's own site are copied to enclosures/feeds/<site>/ when that's chosen.
--->

<cfset variables.maxPages = 200>

<cffunction name="init" access="public" returntype="any" output="false">
	<cfreturn this>
</cffunction>

<cffunction name="build" access="public" returntype="struct" output="false" hint="Reads the feed (and its older pages) and starts an import job. Returns BlogPackage.openContent's { jobId, preview }.">
	<cfargument name="feedUrl" type="string" required="true">
	<cfargument name="downloadPictures" type="boolean" required="false" default="true">
	<cfargument name="allPages" type="boolean" required="false" default="true" hint="Go back through older posts where the feed allows it.">
	<cfset var packager = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.BlogPackage" : "common.cfc.BlogPackage").init()>
	<cfset var address = trim(arguments.feedUrl)>
	<cfset var first = {}>
	<cfset var page = {}>
	<cfset var items = []>
	<cfset var seen = {}>
	<cfset var item = "">
	<cfset var added = 0>
	<cfset var nextUrl = "">
	<cfset var pagesRead = 1>
	<cfset var kind = "">
	<cfset var siteUrl = "">
	<cfset var host = "">
	<cfset var hosts = []>
	<cfset var prefix = "">
	<cfset var pkg = "">
	<cfset var remote = {}>
	<cfset var authors = {}>
	<cfset var categories = {}>
	<cfset var summaries = 0>
	<cfset var notes = []>
	<cfset var post = "">
	<cfset var started = getTickCount()>
	<cfset var stoppedEarly = false>

	<cfset variables.packager = packager>
	<cfif not reFindNoCase("^https?://[^/\s]+", address)>
		<cfthrow type="GalaxiePackage" message="Paste the feed's whole address, starting with https://. For example https://example.com/feed/ or https://example.com/rss.cfm.">
	</cfif>
	<cfset first = readPage(address)>
	<cfset kind = first.generator>
	<!--- A Galaxie feed sends a short version of each post unless asked for the whole one. --->
	<cfif kind eq "galaxie" and not reFindNoCase("[?&]mode=full", address)>
		<cfset address = address & (find("?", address) ? "&" : "?") & "mode=full">
		<cfset first = readPage(address)>
	</cfif>
	<cfset siteUrl = reReplace(len(first.siteUrl) ? first.siteUrl : reReplaceNoCase(address, "^(https?://[^/]+).*$", "\1"), "/+$", "")>
	<cfset host = lCase(reReplaceNoCase(siteUrl, "^https?://([^/:]+).*$", "\1"))>
	<cfset prefix = "feed:" & host & ":">
	<cfif len(host)>
		<cfset arrayAppend(hosts, host)>
		<cfset arrayAppend(hosts, left(host, 4) eq "www." ? mid(host, 5, len(host)) : "www." & host)>
	</cfif>
	<cfset variables.siteOrigin = reReplaceNoCase(siteUrl, "^(https?://[^/]+).*$", "\1")>

	<cfloop array="#first.items#" index="item">
		<cfif not structKeyExists(seen, item.id)><cfset seen[item.id] = true><cfset arrayAppend(items, item)></cfif>
	</cfloop>

	<!--- Older posts: Atom's next link, WordPress's ?paged=2, Galaxie's ?page=2. Stops at a page with nothing new, a page that isn't
	there (WordPress answers 404 after the last one), or after a few minutes. --->
	<cfif arguments.allPages>
		<cfset page = first>
		<cfloop from="2" to="#variables.maxPages#" index="local.n">
			<cfif len(page.nextLink)>
				<cfset nextUrl = page.nextLink>
			<cfelseif kind eq "wordpress">
				<cfset nextUrl = reReplaceNoCase(address, "([?&])paged=\d+&?", "\1") & (find("?", reReplaceNoCase(address, "([?&])paged=\d+&?", "\1")) ? "&" : "?") & "paged=" & local.n>
			<cfelseif kind eq "galaxie">
				<cfset nextUrl = reReplaceNoCase(address, "([?&])page=\d+&?", "\1") & (find("?", reReplaceNoCase(address, "([?&])page=\d+&?", "\1")) ? "&" : "?") & "page=" & local.n>
			<cfelse>
				<cfbreak>
			</cfif>
			<cfset nextUrl = reReplace(nextUrl, "[?&]$", "")>
			<cfif getTickCount() - started gt 240000><cfset stoppedEarly = true><cfbreak></cfif>
			<cftry>
				<cfset page = readPage(nextUrl)>
				<cfcatch type="any"><cfbreak></cfcatch>
			</cftry>
			<cfset added = 0>
			<cfloop array="#page.items#" index="item">
				<cfif not structKeyExists(seen, item.id)><cfset seen[item.id] = true><cfset arrayAppend(items, item)><cfset added++></cfif>
			</cfloop>
			<cfif not added><cfbreak></cfif>
			<cfset pagesRead++>
		</cfloop>
	</cfif>

	<cfif not arrayLen(items)>
		<cfthrow type="GalaxiePackage" message="That feed has no posts in it.">
	</cfif>

	<cfset pkg = { "format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": application.blog.getVersion(),
		"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
		"source": { "type": "feed", "title": first.title, "url": siteUrl, "downloadHosts": arguments.downloadPictures ? hosts : [] },
		"authors": [], "categories": [], "tags": [], "media": [], "posts": [], "commenters": [], "comments": [], "files": [], "remoteFiles": [] }>

	<cfloop array="#items#" index="item">
		<cfset local.key = prefix & "post:" & lCase(left(item.id, 400))>
		<cfset local.body = cleanContent(len(item.content) ? item.content : item.summary, hosts, arguments.downloadPictures, remote)>
		<!--- No separate full text: Galaxie's own feed (read with mode=full) and many others put the whole post in the description. --->
		<cfif not len(item.content) and kind neq "galaxie"><cfset summaries++></cfif>
		<!--- Galaxie's <more/> and WordPress's <!--more--> mark where the rest of the post starts. --->
		<cfset local.more = "">
		<cfset local.morePos = reFindNoCase("<more\s*/?>(</more>)?|<!--more(.*?)-->", local.body, 1, true)>
		<cfif local.morePos.pos[1]>
			<cfset local.more = trim(mid(local.body, local.morePos.pos[1] + local.morePos.len[1], len(local.body)))>
			<cfset local.body = local.morePos.pos[1] gt 1 ? trim(left(local.body, local.morePos.pos[1] - 1)) : "">
		</cfif>
		<cfset local.date = item.date>
		<cfset post = { "key": local.key, "authorKey": "", "enclosureKey": "", "categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [],
			"fields": {
				"PostUuid": packager.uuidFromKey(local.key),
				"Title": left(decodeText(item.title), 125),
				"PostAlias": aliasOf(slugOf(item.link), item.title),
				"Description": describe(item.summary, local.body),
				"Body": local.body, "MoreBody": local.more,
				"DatePosted": local.date, "BlogSortDate": local.date, "Date": local.date,
				"Released": "1", "AllowComment": "1", "Promote": "0", "IsBlogPost": "1", "IsPage": "0", "Remove": "0", "DisplayOnRss": "1"
			} }>
		<cfif len(item.author)>
			<cfset local.authorKey = prefix & "user:" & lCase(item.author)>
			<cfif not structKeyExists(authors, local.authorKey)>
				<cfset authors[local.authorKey] = true>
				<cfset arrayAppend(pkg.authors, { "key": local.authorKey, "userName": "", "displayName": item.author, "fullName": item.author, "firstName": "", "lastName": "", "email": "" })>
			</cfif>
			<cfset post.authorKey = local.authorKey>
		</cfif>
		<cfloop array="#item.categories#" index="local.cat">
			<cfset local.alias = aliasOf("", local.cat)>
			<cfif not len(local.alias)><cfcontinue></cfif>
			<cfset local.catKey = prefix & "category:" & local.alias>
			<cfif not structKeyExists(categories, local.catKey)>
				<cfset categories[local.catKey] = true>
				<cfset arrayAppend(pkg.categories, { "key": local.catKey, "parentKey": "",
					"fields": { "Category": left(decodeText(local.cat), 125), "CategoryAlias": local.alias, "CategoryDesc": "", "Date": isoNow() } })>
			</cfif>
			<cfif not arrayFind(post.categories, local.catKey)><cfset arrayAppend(post.categories, local.catKey)></cfif>
		</cfloop>
		<!--- A picture sent with the post (enclosure, media:content, media:thumbnail) is its cover, when it's on the blog's own site. --->
		<cfif len(item.picture) and arguments.downloadPictures>
			<cfset local.picture = pictureFor(absolute(item.picture), hosts, true, remote)>
			<cfif left(local.picture, 22) eq "{{galaxie-enclosures}}">
				<cfset arrayAppend(pkg.media, { "key": local.key & ":cover", "mediaType": "image", "mimeType": mimeOf(local.picture),
					"fields": { "MediaUrl": local.picture, "MediaPath": local.picture, "MediaTitle": left(decodeText(item.title), 125), "Date": local.date } })>
				<cfset post.enclosureKey = local.key & ":cover">
			</cfif>
		</cfif>
		<cfset arrayAppend(pkg.posts, post)>
	</cfloop>

	<cfloop collection="#remote#" item="local.rel"><cfset arrayAppend(pkg.remoteFiles, { "url": remote[local.rel], "rel": local.rel })></cfloop>
	<cfset arrayAppend(notes, "Read " & pagesRead & (pagesRead eq 1 ? " page" : " pages") & " of the feed: " & arrayLen(items) & (arrayLen(items) eq 1 ? " post." : " posts."))>
	<cfif not arguments.allPages or (pagesRead eq 1 and not len(first.nextLink) and not listFind("wordpress,galaxie", kind))>
		<cfset arrayAppend(notes, "A feed only lists a blog's newest posts, so older ones may not be here.")>
	</cfif>
	<cfif stoppedEarly>
		<cfset arrayAppend(notes, "Reading stopped after a few minutes, so the oldest posts may not be here. Importing the same feed again adds the rest of what it can reach without copying what's here.")>
	</cfif>
	<cfif summaries>
		<cfif kind eq "wordpress">
			<cfset arrayAppend(notes, summaries & (summaries eq 1 ? " post had" : " posts had") & " only a summary in the feed, so that's what came in. In WordPress, Settings > Reading > ""For each post in a feed, include"" set to Full text sends whole posts.")>
		<cfelse>
			<cfset arrayAppend(notes, summaries & (summaries eq 1 ? " post came" : " posts came") & " from the feed's description. If they look short, that blog's feed only sends a summary of each post.")>
		</cfif>
	</cfif>
	<cfset arrayAppend(notes, "Feeds don't carry comments, drafts or pages, so none came in.")>
	<cfif not arguments.downloadPictures>
		<cfset arrayAppend(notes, "The pictures were left on the old site, as you chose. The posts show them only while that site is up.")>
	</cfif>
	<cfset pkg["notes"] = notes>
	<cfreturn packager.openContent(pkg)>
</cffunction>

<!--- //***********************************************************************************************
	Reading a feed
//************************************************************************************************--->

<cffunction name="readPage" access="private" returntype="struct" output="false" hint="One page of a feed: { title, siteUrl, generator (galaxie, wordpress or other), nextLink, items: [{ id, title, link, date, author, categories, content, summary, picture }] }.">
	<cfargument name="address" type="string" required="true">
	<cfset var got = "">
	<cfset var text = "">
	<cfset var doc = "">
	<cfset var root = "">
	<cfset var out = { title: "", siteUrl: "", generator: "other", nextLink: "", items: [] }>
	<cfset var node = "">
	<cfset var nodes = []>
	<cfset var gen = "">
	<cfhttp url="#arguments.address#" method="get" result="got" timeout="30" charset="utf-8" redirect="true" useragent="Mozilla/5.0 (compatible; Galaxie Blog feed import)">
		<cfhttpparam type="header" name="Accept" value="application/rss+xml, application/atom+xml, application/rdf+xml, application/xml, text/xml, */*">
	</cfhttp>
	<cfif left(got.statusCode ?: "", 3) neq "200">
		<cfthrow type="GalaxiePackage" message="The feed couldn't be read: the site answered #encodeForHtml(got.statusCode ?: 'nothing')#. Check the address.">
	</cfif>
	<!--- Anything before the XML (a byte order mark, white space) would stop it being read. --->
	<cfset text = reReplace(toString(got.fileContent), "^[^<]+", "")>
	<cftry>
		<cfset doc = xmlParse(text)>
		<cfcatch type="any">
			<cfthrow type="GalaxiePackage" message="That address isn't a feed. On most blogs it's the address of the blog followed by /feed/, /rss, /rss.cfm or /atom.cfm.">
		</cfcatch>
	</cftry>
	<cfset root = doc.xmlRoot>

	<cfif listLast(root.xmlName, ":") eq "feed">
		<!--- Atom --->
		<cfset out.title = textOf(root, "title")>
		<cfset out.siteUrl = linkOf(root, "alternate")>
		<cfset out.nextLink = linkOf(root, "next")>
		<cfset gen = textOf(root, "generator")>
		<cfloop array="#root.xmlChildren#" index="node">
			<cfif listLast(node.xmlName, ":") eq "entry"><cfset arrayAppend(out.items, atomItem(node))></cfif>
		</cfloop>
	<cfelseif listLast(root.xmlName, ":") eq "rss" or listLast(root.xmlName, ":") eq "RDF">
		<!--- RSS 2.0 (items in the channel) and RSS 1.0 (items beside it) --->
		<cfset local.channel = "">
		<cfloop array="#root.xmlChildren#" index="node">
			<cfif listLast(node.xmlName, ":") eq "channel"><cfset local.channel = node><cfbreak></cfif>
		</cfloop>
		<cfif not isSimpleValue(local.channel)>
			<cfset out.title = textOf(local.channel, "title")>
			<cfset out.siteUrl = textOf(local.channel, "link")>
			<cfset gen = textOf(local.channel, "generator")>
			<cfset out.nextLink = linkOf(local.channel, "next")>
			<cfloop array="#local.channel.xmlChildren#" index="node">
				<cfif node.xmlName eq "item"><cfset arrayAppend(out.items, rssItem(node))></cfif>
			</cfloop>
		</cfif>
		<cfloop array="#root.xmlChildren#" index="node">
			<cfif listLast(node.xmlName, ":") eq "item"><cfset arrayAppend(out.items, rssItem(node))></cfif>
		</cfloop>
	<cfelse>
		<cfthrow type="GalaxiePackage" message="That address isn't an RSS or Atom feed.">
	</cfif>
	<cfif findNoCase("galaxie", gen)>
		<cfset out.generator = "galaxie">
	<cfelseif findNoCase("wordpress", gen)>
		<cfset out.generator = "wordpress">
	</cfif>
	<cfreturn out>
</cffunction>

<cffunction name="rssItem" access="private" returntype="struct" output="false">
	<cfargument name="node" type="any" required="true">
	<cfset var child = "">
	<cfset var item = { id: "", title: textOf(arguments.node, "title"), link: textOf(arguments.node, "link"), date: "", author: "", categories: [],
		content: textOf(arguments.node, "content:encoded"), summary: textOf(arguments.node, "description"), picture: "" }>
	<cfset item.id = firstOf(textOf(arguments.node, "guid"), item.link, item.title)>
	<cfset item.date = feedDate(firstOf(textOf(arguments.node, "pubDate"), textOf(arguments.node, "dc:date")))>
	<!--- dc:creator is a name; RSS's own author is often "email (Name)". --->
	<cfset item.author = firstOf(textOf(arguments.node, "dc:creator"), reReplace(reReplace(textOf(arguments.node, "author"), "^.*\((.*)\)\s*$", "\1"), "^\S+@\S+$", ""))>
	<cfloop array="#arguments.node.xmlChildren#" index="child">
		<cfif child.xmlName eq "category" and len(trim(child.xmlText))>
			<cfset arrayAppend(item.categories, trim(child.xmlText))>
		<cfelseif child.xmlName eq "dc:subject" and len(trim(child.xmlText))>
			<cfset arrayAppend(item.categories, trim(child.xmlText))>
		<cfelseif not len(item.picture) and child.xmlName eq "enclosure" and reFindNoCase("^image/", child.xmlAttributes.type ?: "")>
			<cfset item.picture = child.xmlAttributes.url ?: "">
		<cfelseif not len(item.picture) and listFindNoCase("media:content,media:thumbnail", child.xmlName) and (reFindNoCase("^image", child.xmlAttributes.medium ?: child.xmlAttributes.type ?: "image") )>
			<cfset item.picture = child.xmlAttributes.url ?: "">
		</cfif>
	</cfloop>
	<cfreturn item>
</cffunction>

<cffunction name="atomItem" access="private" returntype="struct" output="false">
	<cfargument name="node" type="any" required="true">
	<cfset var child = "">
	<cfset var item = { id: textOf(arguments.node, "id"), title: textOf(arguments.node, "title"), link: linkOf(arguments.node, "alternate"), date: "", author: "", categories: [],
		content: "", summary: "", picture: "" }>
	<cfset item.date = feedDate(firstOf(textOf(arguments.node, "published"), textOf(arguments.node, "updated")))>
	<cfloop array="#arguments.node.xmlChildren#" index="child">
		<cfswitch expression="#listLast(child.xmlName, ':')#">
			<cfcase value="content"><cfset item.content = atomText(child)></cfcase>
			<cfcase value="summary"><cfset item.summary = atomText(child)></cfcase>
			<cfcase value="author">
				<cfif not len(item.author)><cfset item.author = textOf(child, "name")></cfif>
			</cfcase>
			<cfcase value="category">
				<cfset local.c = firstOf(child.xmlAttributes.label ?: "", child.xmlAttributes.term ?: "")>
				<cfif len(local.c)><cfset arrayAppend(item.categories, local.c)></cfif>
			</cfcase>
			<cfcase value="link">
				<cfif not len(item.picture) and (child.xmlAttributes.rel ?: "") eq "enclosure" and reFindNoCase("^image/", child.xmlAttributes.type ?: "")>
					<cfset item.picture = child.xmlAttributes.href ?: "">
				</cfif>
			</cfcase>
		</cfswitch>
	</cfloop>
	<cfif not len(item.id)><cfset item.id = firstOf(item.link, item.title)></cfif>
	<cfreturn item>
</cffunction>

<cffunction name="atomText" access="private" returntype="string" output="false" hint="An Atom content or summary as HTML: type html is escaped HTML, type xhtml is markup inside a div, type text is plain text.">
	<cfargument name="node" type="any" required="true">
	<cfset var type = lCase(arguments.node.xmlAttributes.type ?: "text")>
	<cfset var out = "">
	<cfset var child = "">
	<cfif type eq "xhtml">
		<cfloop array="#arguments.node.xmlChildren#" index="child">
			<cfset out &= reReplace(toString(child), "<\?xml[^>]*\?>", "")>
		</cfloop>
		<!--- The wrapping div and the XHTML namespace aren't part of the post. --->
		<cfset out = reReplaceNoCase(out, "^\s*<div[^>]*>([\s\S]*)</div>\s*$", "\1")>
		<cfset out = reReplace(out, "\s+xmlns(:\w+)?=""[^""]*""", "", "all")>
		<cfreturn trim(out)>
	</cfif>
	<cfset out = len(trim(arguments.node.xmlText)) ? trim(arguments.node.xmlText) : (structKeyExists(arguments.node, "xmlCdata") ? trim(arguments.node.xmlCdata) : "")>
	<cfif type eq "text" and len(out)>
		<cfset out = textToHtml(out)>
	</cfif>
	<cfreturn out>
</cffunction>

<cffunction name="linkOf" access="private" returntype="string" output="false" hint="The href of an Atom link with this rel (alternate is also a link with no rel), or an empty string.">
	<cfargument name="node" type="any" required="true">
	<cfargument name="rel" type="string" required="true">
	<cfset var child = "">
	<cfloop array="#arguments.node.xmlChildren#" index="child">
		<cfif listLast(child.xmlName, ":") eq "link" and structKeyExists(child.xmlAttributes, "href")>
			<cfif (child.xmlAttributes.rel ?: "alternate") eq arguments.rel><cfreturn trim(child.xmlAttributes.href)></cfif>
		</cfif>
	</cfloop>
	<cfreturn "">
</cffunction>

<!--- //***********************************************************************************************
	Content
//************************************************************************************************--->

<cffunction name="cleanContent" access="private" returntype="string" output="false" hint="A post's text from the feed: plain text gets paragraphs, addresses from the site's root (/...) get the site in front, and the site's own pictures are pointed at their copies here.">
	<cfargument name="text" type="string" required="true">
	<cfargument name="hosts" type="array" required="true">
	<cfargument name="download" type="boolean" required="true">
	<cfargument name="remote" type="struct" required="true">
	<cfset var out = trim(arguments.text)>
	<cfset var found = "">
	<cfset var pos = 1>
	<cfset var address = "">
	<cfif not len(out)><cfreturn ""></cfif>
	<cfif not reFind("<[a-zA-Z/!]", out)>
		<cfset out = textToHtml(out)>
	</cfif>
	<!--- src="/enclosures/a.jpg" means the old site's address. --->
	<cfif len(variables.siteOrigin ?: "")>
		<cfset out = reReplaceNoCase(out, "(\s(src|href|poster)\s*=\s*[""'])/(?!/)", "\1" & variables.siteOrigin & "/", "all")>
	</cfif>
	<cfif arguments.download and arrayLen(arguments.hosts)>
		<cfset pos = 1>
		<cfloop condition="true">
			<cfset found = reFindNoCase("(https?:)?//([a-z0-9.-]+)(:[0-9]+)?/[^""'\s<>()?##]+\.(jpe?g|png|gif|webp|svg|avif)", out, pos, true)>
			<cfif not found.pos[1]><cfbreak></cfif>
			<cfset address = mid(out, found.pos[1], found.len[1])>
			<cfif arrayFindNoCase(arguments.hosts, mid(out, found.pos[3], found.len[3]))>
				<cfset local.picture = pictureFor((left(address, 2) eq "//" ? "https:" : "") & address, arguments.hosts, true, arguments.remote)>
				<cfif local.picture neq address>
					<cfset out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & local.picture & mid(out, found.pos[1] + found.len[1], len(out))>
					<cfset pos = found.pos[1] + len(local.picture)>
					<cfcontinue>
				</cfif>
			</cfif>
			<cfset pos = found.pos[1] + found.len[1]>
		</cfloop>
	</cfif>
	<cfreturn out>
</cffunction>

<cffunction name="pictureFor" access="private" returntype="string" output="false" hint="For a picture on the blog's own site: notes it for download and returns its package address ({{galaxie-enclosures}}/feeds/<site>/<path>). Any other address comes back as it was.">
	<cfargument name="address" type="string" required="true">
	<cfargument name="hosts" type="array" required="true">
	<cfargument name="download" type="boolean" required="true">
	<cfargument name="remote" type="struct" required="true">
	<cfset var host = lCase(reReplaceNoCase(arguments.address, "^https?://([^/:]+).*$", "\1"))>
	<cfset var path = "">
	<cfset var rel = "">
	<cfif not arguments.download or not arrayFindNoCase(arguments.hosts, host)>
		<cfreturn arguments.address>
	</cfif>
	<cfset path = listFirst(reReplaceNoCase(arguments.address, "^https?://[^/]+/", "") & " ", "?##")>
	<cfset path = trim(urlDecode(path))>
	<cfset rel = "enclosures/feeds/" & reReplace(arguments.hosts[1], "[^a-z0-9.-]", "-", "all") & "/" & reReplace(reReplace(path, "[^A-Za-z0-9/_.()+~-]", "-", "all"), "/{2,}", "/", "all")>
	<cfif not variables.packager.isSafeEnclosurePath(rel)>
		<cfreturn arguments.address>
	</cfif>
	<cfset arguments.remote[rel] = listFirst(arguments.address, "?##")>
	<cfreturn "{{galaxie-enclosures}}/" & mid(rel, len("enclosures/") + 1, len(rel))>
</cffunction>

<cffunction name="textToHtml" access="private" returntype="string" output="false" hint="Plain text as paragraphs, escaped.">
	<cfargument name="text" type="string" required="true">
	<cfset var parts = []>
	<cfset var part = "">
	<cfloop array="#listToArray(reReplace(replace(arguments.text, chr(13), '', 'all'), '\n\s*\n', chr(30), 'all'), chr(30))#" index="part">
		<cfif len(trim(part))>
			<cfset arrayAppend(parts, "<p>" & replace(replaceList(trim(part), "&,<,>", "&amp;,&lt;,&gt;"), chr(10), "<br>", "all") & "</p>")>
		</cfif>
	</cfloop>
	<cfreturn arrayToList(parts, chr(10))>
</cffunction>

<cffunction name="describe" access="private" returntype="string" output="false" hint="The summary, else the start of the text, as plain text of at most 160 characters.">
	<cfargument name="summary" type="string" required="true">
	<cfargument name="body" type="string" required="true">
	<cfset var text = len(trim(arguments.summary)) ? arguments.summary : arguments.body>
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

<cffunction name="absolute" access="private" returntype="string" output="false">
	<cfargument name="address" type="string" required="true">
	<cfif left(arguments.address, 2) eq "//"><cfreturn "https:" & arguments.address></cfif>
	<cfif left(arguments.address, 1) eq "/" and len(variables.siteOrigin ?: "")><cfreturn variables.siteOrigin & arguments.address></cfif>
	<cfreturn arguments.address>
</cffunction>

<cffunction name="slugOf" access="private" returntype="string" output="false" hint="The last part of a post's address, without .html or .cfm (eg. my-first-post), or an empty string.">
	<cfargument name="link" type="string" required="true">
	<cfset var path = listFirst(reReplaceNoCase(arguments.link, "^https?://[^/]+", "") & " ", "?##")>
	<cfset path = trim(reReplace(path, "/+$", ""))>
	<cfif not len(path) or not find("/", path)><cfreturn ""></cfif>
	<cfset path = reReplaceNoCase(listLast(path, "/"), "\.(html?|cfm|php|aspx?)$", "")>
	<cfreturn reFind("^\d+$", path) or path eq "index" ? "" : urlDecode(path)>
</cffunction>

<cffunction name="textOf" access="private" returntype="string" output="false" hint="The text of a node's first child with this name (eg. dc:creator), or an empty string.">
	<cfargument name="node" type="any" required="true">
	<cfargument name="name" type="string" required="true">
	<cfset var child = "">
	<cfset var shortName = listLast(arguments.name, ":")>
	<cfloop array="#arguments.node.xmlChildren#" index="child">
		<cfif child.xmlName eq arguments.name or (find(":", arguments.name) and child.xmlName eq shortName) or (not find(":", arguments.name) and listLast(child.xmlName, ":") eq arguments.name and not find(":", child.xmlName))>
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

<cffunction name="aliasOf" access="private" returntype="string" output="false" hint="The slug as Galaxie writes aliases, else one made from the title.">
	<cfargument name="slug" type="string" required="true">
	<cfargument name="title" type="string" required="true">
	<cfset var a = lCase(reReplace(reReplace(trim(arguments.slug), "[^A-Za-z0-9-]+", "-", "all"), "-{2,}", "-", "all"))>
	<cfset a = reReplace(a, "^-|-$", "", "all")>
	<cfreturn len(a) ? left(a, 95) : left(application.blog.makeAlias(decodeText(arguments.title)), 95)>
</cffunction>

<cffunction name="decodeText" access="private" returntype="string" output="false" hint="Text with HTML entities (named and numbered) turned back into characters.">
	<cfargument name="text" type="string" required="true">
	<cfset var out = arguments.text>
	<cfset var found = "">
	<cfloop condition="reFind('&##([0-9]{2,6});', out)">
		<cfset found = reFind("&##([0-9]{2,6});", out, 1, true)>
		<cfset out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & chr(val(mid(out, found.pos[2], found.len[2]))) & mid(out, found.pos[1] + found.len[1], len(out))>
	</cfloop>
	<cfloop condition="reFindNoCase('&##x([0-9a-f]{2,6});', out)">
		<cfset found = reFindNoCase("&##x([0-9a-f]{2,6});", out, 1, true)>
		<cfset out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & chr(inputBaseN(mid(out, found.pos[2], found.len[2]), 16)) & mid(out, found.pos[1] + found.len[1], len(out))>
	</cfloop>
	<cfset out = replaceList(out, "&quot;,&lt;,&gt;,&nbsp;,&hellip;,&ndash;,&mdash;,&rsquo;,&lsquo;,&rdquo;,&ldquo;,&amp;", """,<,>, ,...,-,-,',',"","",&")>
	<cfreturn out>
</cffunction>

<cffunction name="feedDate" access="private" returntype="string" output="false" hint="A feed's date (RSS: Tue, 18 Nov 2026 10:00:00 -0800; Atom: 2026-11-18T10:00:00-08:00) in this blog's time, as the package writes dates.">
	<cfargument name="value" type="string" required="true">
	<cfset var v = trim(arguments.value)>
	<cfset var m = "">
	<cfset var d = "">
	<cfset var offset = 0>
	<cfset var zone = "">
	<cfset var months = "jan,feb,mar,apr,may,jun,jul,aug,sep,oct,nov,dec">
	<cfset var zones = { "GMT": 0, "UT": 0, "UTC": 0, "Z": 0, "EST": -300, "EDT": -240, "CST": -360, "CDT": -300, "MST": -420, "MDT": -360, "PST": -480, "PDT": -420 }>
	<cfif not len(v)><cfreturn isoNow()></cfif>
	<cfset m = reFind("^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?(?:\.\d+)?)?\s*(Z|[+-]\d{2}:?\d{2})?$", v, 1, true)>
	<cfif m.pos[1]>
		<cfset d = createDateTime(mid(v, m.pos[2], 4), mid(v, m.pos[3], 2), mid(v, m.pos[4], 2), m.pos[5] ? mid(v, m.pos[5], 2) : 0, m.pos[6] ? mid(v, m.pos[6], 2) : 0, m.pos[7] ? mid(v, m.pos[7], 2) : 0)>
		<cfset zone = m.pos[8] ? mid(v, m.pos[8], m.len[8]) : "">
	<cfelse>
		<cfset m = reFindNoCase("^(?:[a-z]{3},?\s*)?(\d{1,2})\s+([a-z]{3})[a-z]*\s+(\d{2,4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([+-]\d{4}|[a-z]{1,4})?", v, 1, true)>
		<cfif not m.pos[1] or not listFindNoCase(months, mid(v, m.pos[3], 3))>
			<cfreturn isoNow()>
		</cfif>
		<cfset local.year = val(mid(v, m.pos[4], m.len[4]))>
		<cfif local.year lt 100><cfset local.year += 2000></cfif>
		<cfset d = createDateTime(local.year, listFindNoCase(months, mid(v, m.pos[3], 3)), mid(v, m.pos[2], m.len[2]), mid(v, m.pos[5], m.len[5]), mid(v, m.pos[6], 2), m.pos[7] ? mid(v, m.pos[7], 2) : 0)>
		<cfset zone = m.pos[8] ? uCase(mid(v, m.pos[8], m.len[8])) : "">
	</cfif>
	<!--- To UTC, then to this blog's clock. A date with no zone is taken as UTC. --->
	<cfif reFind("^[+-]\d{2}:?\d{2}$", zone)>
		<cfset local.z = replace(zone, ":", "")>
		<cfset offset = (left(local.z, 1) eq "-" ? -1 : 1) * (val(mid(local.z, 2, 2)) * 60 + val(mid(local.z, 4, 2)))>
	<cfelseif structKeyExists(zones, zone)>
		<cfset offset = zones[zone]>
	</cfif>
	<cfset d = dateAdd("n", -offset, d)>
	<cfset d = dateAdd("n", dateDiff("n", dateConvert("local2utc", now()), application.blog.blogNow()), d)>
	<cfreturn dateTimeFormat(d, "yyyy-mm-dd'T'HH:nn:ss")>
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
