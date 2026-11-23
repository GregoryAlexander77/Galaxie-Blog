<cfcomponent displayName="Feeds" extends="GalaxieService" output="true" hint="The RSS and Atom feeds. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.feeds.">

			
	<!---//*****************************************************************************************
		RSS
	//******************************************************************************************--->

	<cffunction name="feedHtml" access="private" returnType="string" output="false" hint="A post's HTML for a full feed (2026-11-19): its text and the rest after a <more/>, with addresses from the site's root made whole so they work anywhere.">
		<cfargument name="body" type="string" required="true">
		<cfargument name="moreBody" type="string" required="false" default="">
		<cfset var html = arguments.body & (len(trim(arguments.moreBody)) ? "<more/>" & arguments.moreBody : "")>
		<cfset var origin = reReplaceNoCase(application.blogHostUrl, "^(https?://[^/]+).*$", "\1")>
		<cfreturn xmlSafe(reReplaceNoCase(html, "(\s(src|href|poster)\s*=\s*[""'])/(?!/)", "\1" & origin & "/", "all"))>
	</cffunction>

	<cffunction name="xmlSafe" access="private" returnType="string" output="false" hint="Text without the characters XML doesn't allow (2026-11-19): control characters other than tab and line breaks, and U+FFFE/U+FFFF. One backspace in an old GA post (a \b in a pasted Windows path) made the full feed unreadable.">
		<cfargument name="text" type="string" required="true">
		<cfreturn javaCast("string", arguments.text).replaceAll("[\x00-\x08\x0B\x0C\x0E-\x1F￾￿]", "")>
	</cffunction>

	<cffunction name="generateRSS" access="public" returnType="string" output="true"
			hint="Generates RSSa 2 feeds. This was updated and validated in Galaxie Blog 3.0">
		<cfargument name="mode" type="string" required="false" default="short" hint="If mode=short, show EXCERPT chars of entries. Otherwise, show all. Note: don't confuse this with the URL.mode for posts. This particular argument only applies to the RSS feed.">
		<cfargument name="excerpt" type="numeric" required="false" default="750" hint="If mode=short, this how many chars to show. The excerpt only applies to the body.">
		<cfargument name="params" type="struct" required="false" default="#structNew()#" hint="Passed to getPost. Note, maxEntries can't be bigger than 30 and is always 9 on the landing page with the card layout.">
		<cfargument name="version" type="numeric" required="false" default="2" hint="Depracated. No longer supporting version 1">
		<cfargument name="additionalTitle" type="string" required="false" default="" hint="Adds a title to the end of your blog title. Used mainly by the cat view.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var blogTimeZone = "">
		<cfset var blogTimeZoneId = "">
		<cfset var blogTimeZoneList = "">
		<cfset var body = "">
		<cfset var datePosted = "">
		<cfset var description = "">
		<cfset var email = "">
		<cfset var fullName = "">
		<cfset var getCategoriesArray = "">
		<cfset var getPost = "">
		<cfset var i = "">
		<cfset var mediaPath = "">
		<cfset var mediaSize = "">
		<cfset var mediaType = "">
		<cfset var mimeType = "">
		<cfset var moreBody = "">
		<cfset var postId = "">
		<cfset var thisDesc = "">
		<cfset var title = "">
		<cfset var xmlLink = "">
			
		<!--- 
		Important note: the feed now works with a ?category=categoryId in the url (ie https://gregoryalexander.com/blog/rss.cfm?category=59)
		You can also use the original method to restrict by category, such as https://www.gregoryalexander.com/blog/rss.cfm?mode=full&mode2=cat&catid=59.
		--->

		<cfset var articles = "">
		<cfset var z = getTimeZoneInfo()>
		<cfset var header = "">
		<cfset var channel = "">
		<cfset var items = "">
		<cfset var dateStr = "">
		<cfset var rssStr = "">
		<!--- Note: we are not using the UTC Previx in v3. Keeping around just in case --->
		<cfset var utcPrefix = "">
		<cfset var rootUrl = "">
		<cfset var cat = "">
		<cfset var categoryId = "">
		<cfset var catlist = "">
			
		<!--- Include the string utilities cfc. --->
		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
		<!--- Include the time zone cfc so we can compute a DST-aware GMT offset per date instead of a single fixed offset. --->
		<cfobject component="#application.timeZoneComponentPath#" name="TimeZoneObj">
		<!--- Get the blog time zone --->
		<cfset blogTimeZone = application.BlogDbObj.getBlogTimeZone()>
		<!--- The blog time zone is stored as a raw GMT offset (eg -8), which doesn't say whether that zone observes DST.
		Resolve it to a real IANA zone id sharing that raw offset so getTZOffset() below can give the correct offset,
		DST or not, for any specific date (same approach already used by variables.blog.getServerDateTime()). --->
		<!--- 2026-10-12: Blog Settings now stores a time zone id; variables.blog.getBlogTimeZoneId() also handles the old numeric setting. With no time zone set, the post dates are server times. --->
		<cfset blogTimeZoneId = variables.blog.getBlogTimeZoneId()>
		<cfif not len(blogTimeZoneId)><cfset blogTimeZoneId = variables.blog.getServerJavaTimeZone().getID()></cfif>

		<!--- Right now, we force this in. Useful to limit throughput of RSS feed. I may remove this later. --->
		<!--- How many: the Blog Options setting (2026-11-19, 15 unless changed), never more than 50. rss.cfm passes it, with ?page=. --->
		<cfif not structKeyExists(arguments.params,"maxEntries") or not val(arguments.params.maxEntries)>
			<cfset arguments.params.maxEntries = variables.blog.getFeedPostCount()>
		</cfif>
		<cfset arguments.params.maxEntries = min(val(arguments.params.maxEntries), 50)>
		<!--- Allow the feed to be queried by the category alias. This is a new feature added in version GB 3.57. Note: this must use the categoryId, not the category name! This may be a list. --->
		<cfif structKeyExists(url, 'category') and trim(url.category) neq "">
			<cfset arguments.params.byCat = URL.category>
		</cfif>
		<!--- Filter by tag (new feature 3.9). This uses the tagId. This can be a list. --->
		<cfif structKeyExists(url, 'tag') and trim(url.tag) neq "">
			<cfset arguments.params.byTag = URL.tag>
		</cfif>
		<!--- 
		Debugging carriage
		<cfdump var="#params#" label="params">
		<cfabort>
		--->
			
		<!---
		Original code
		Get the array from the database. Do not show the promoted posts at the top of the query (variables.blog.posts.getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery)).  
		<cfset getPost = application.blog.posts.getPost(arguments.params,false,false,false,false)>
		--->
		<cfinvoke component="#application.blog.posts#" method="getPost" returnvariable="getPost">
			<cfinvokeargument name="params" value="#arguments.params#">
			<!--- Show blog posts and pages --->
			<cfinvokeargument name="showPages" value="false">
			<cfinvokeargument name="showBlogPosts" value="true">
			<cfinvokeargument name="showPendingPosts" value="false">
			<cfinvokeargument name="showRemovedPosts" value="false">
			<cfinvokeargument name="showJsonLd" value="false">
			<cfinvokeargument name="showPromoteAtTopOfQuery" value="false">
		</cfinvoke>
		
		<!---
		Debugging carriage
		<cfdump var="#params#">
		<cfdump var="#getPost#" label="getPost">
		<cfabort>
		--->

		<cfscript>
			// Returns the RFC 822 GMT offset (eg "-0700" or "+0530") for the blog time zone, correct for
			// whatever date is passed in - so posts published during DST get a different offset than ones
			// published during standard time, instead of the feed always using one fixed offset.
			// A closure, not a plain nested function (2026-10-09): Lucee doesn't let a function declared inside another
			// see that function's local (var) variables, so blogTimeZoneId was "undefined" and the whole RSS feed
			// failed on Lucee (Adobe ColdFusion allowed it). A closure carries them with it on both engines.
			var formatRSSOffset = function(thisDate) {
				var offsetHours = TimeZoneObj.getTZOffset(arguments.thisDate, blogTimeZoneId);
				var sign = (offsetHours < 0) ? "-" : "+";
				var absOffsetMinutes = round(abs(offsetHours) * 60);
				var oHours = int(absOffsetMinutes / 60);
				var oMinutes = absOffsetMinutes mod 60;
				return sign & numberFormat(oHours, "00") & numberFormat(oMinutes, "00");
			};
		</cfscript>

		<!--- The channel header below (lastBuildDate/managingEditor/webMaster) needs the first post that will
		actually appear in the feed, not just getPost[1] - a post can be excluded via Post.DisplayOnRss (the admin
		checkbox in postDetail.cfm), and using the raw first row would show that excluded post's date/author in the
		header even though it isn't in the item list below, out of sync with what readers actually see. --->
		<cfset firstVisiblePost = "">
		<cfloop from="1" to="#arrayLen(getPost)#" index="i">
			<cfif not (structKeyExists(getPost[i], "DisplayOnRss") and not getPost[i]["DisplayOnRss"])>
				<cfset firstVisiblePost = getPost[i]>
				<cfbreak>
			</cfif>
		</cfloop>

		<cfsavecontent variable="header">
			<cfoutput><?xml version="1.0" encoding="utf-8"?>

			<rss version="2.0" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns##" xmlns:cc="http://web.resource.org/cc/" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd" xmlns:content="http://purl.org/rss/1.0/modules/content/">

			<channel>
			<title>#xmlFormat(instance.blogTitle)##xmlFormat(arguments.additionalTitle)#</title>
			<link>#StringUtilsObj.trimStr(xmlFormat(application.blogHostUrl))#</link>
			<description>#xmlFormat(instance.blogDescription)#</description>
			<language>en</language>
			<pubDate>#dateFormat(variables.blog.blogNow(),"ddd, dd mmm yyyy") & " " & timeFormat(variables.blog.blogNow(),"HH:mm:ss") & " " & formatRSSOffset(variables.blog.blogNow())#</pubDate>
			<lastBuildDate>{LAST_BUILD_DATE}</lastBuildDate>
			<generator>Galaxie Blog</generator>
			<docs>http://blogs.law.harvard.edu/tech/rss</docs>
			<managingEditor>#xmlFormat(instance.owneremail)# <cfif isStruct(firstVisiblePost)>(#xmlFormat(firstVisiblePost["FullName"])#)</cfif></managingEditor>
			<webMaster>#xmlFormat(instance.owneremail)# <cfif isStruct(firstVisiblePost)>(#xmlFormat(firstVisiblePost["FullName"])#)</cfif></webMaster>
			</cfoutput>
		</cfsavecontent>

		<cfsavecontent variable="items">
		<cfloop from="1" to="#arrayLen(getPost)#" index="i">
			<!--- Skip posts explicitly marked out of the RSS feed (Post.DisplayOnRss, admin checkbox in postDetail.cfm) - structKeyExists guards a pre-existing row from before this column existed, same defensive pattern already used for Promoted/AllowComment elsewhere in this file. --->
			<cfif structKeyExists(getPost[i], "DisplayOnRss") and not getPost[i]["DisplayOnRss"]>
				<cfcontinue>
			</cfif>
			<!--- Extract data from the post --->
			<cfset postId = getPost[i]["PostId"]>
			<cfset fullName = getPost[i]["FullName"]>
			<cfset email = getPost[i]["Email"]>
			<cfset mediaPath = getPost[i]["MediaPath"]>
			<cfset mediaType = getPost[i]["MediaType"]>
			<cfset mediaSize = getPost[i]["MediaSize"]>
			<cfset mimeType = getPost[i]["MimeType"]>
			<cfset title = getPost[i]["Title"]>
			<cfset description = getPost[i]["Description"]>
			<!--- A form placed in the post can't work in a feed reader: it becomes "Fill in the form "Title" on the website" (2026-10-13, WebForms.cfc). --->
			<cfif structKeyExists(application, "webForms")>
				<cfset local.htmlBody = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(getPost[i]["Body"], variables.blog.makeLink(postId)), postId, variables.blog.makeLink(postId))>
				<cfset local.htmlMore = application.webForms.replacePlaceholders(getPost[i]["MoreBody"], variables.blog.makeLink(postId))>
			<cfelse>
				<cfset local.htmlBody = getPost[i]["Body"]>
				<cfset local.htmlMore = getPost[i]["MoreBody"]>
			</cfif>
			<!--- "Show only to" blocks (step 6): a feed reader isn't signed in. --->
			<cfset local.htmlBody = RendererObj.filterShowTo(local.htmlBody, { all: false, members: false, groupIds: "" })>
			<cfset local.htmlMore = RendererObj.filterShowTo(local.htmlMore, { all: false, members: false, groupIds: "" })>
			<!--- A members-only post (2026-11-19): the teaser and a link, never the rest. Feed readers and cfblogs.org aren't signed in. --->
			<cfif len(trim(getPost[i]["ReadAccess"] ?: ""))>
				<cfset local.htmlBody = RendererObj.getTeaserHtml(local.htmlBody, local.htmlMore) & '<p><em>The rest of this post is for members: <a href="' & encodeForHtmlAttribute(variables.blog.makeLink(postId)) & '">read it on the site</a>.</em></p>'>
				<cfset local.htmlMore = "">
			</cfif>
			<cfset body = StringUtilsObj.getTextFromBody(local.htmlBody)>
			<cfset moreBody = StringUtilsObj.getTextFromBody(local.htmlMore)>
			<cfset datePosted = getPost[i]["DatePosted"]>
			<!--- We need to remove the 'index.cfm' string when a rewrite rule is in place. --->
			<cfif application.serverRewriteRuleInPlace>
				<cfset xmlLink = xmlFormat(replaceNoCase(xmlFormat(variables.blog.makeLink(postId)), '/index.cfm', ''))>
			<cfelse>
				<cfset xmlLink = xmlFormat(variables.blog.makeLink(postId))>
			</cfif>
				
			<cfset dateStr = dateFormat(datePosted,"ddd, dd mmm yyyy") & " " & timeFormat(datePosted,"HH:mm:ss") & " " & formatRSSOffset(datePosted)>
				
			<!--- Description. --->
			<cfif len(description)>
				<cfset thisDesc = description>
			<cfelse>
				<!--- Set the description if it is not available. --->
				<cfif arguments.mode is "short" and len(body) gte arguments.excerpt>
					<!--- Remove the HTML tags and get the first x characters of the text. --->
					<cfset thisDesc = left( body, arguments.excerpt ) & "...">
				<cfelse>
					<cfset thisDesc = body & morebody>
				</cfif>
			</cfif>
			<!--- The text still has the post's HTML entities (eg. &nbsp; from an empty paragraph), which xmlFormat would encode again, so feed readers showed "&nbsp;" (2026-10-13). --->
			<cfset thisDesc = feedPlainText(thisDesc)>

			<cfoutput>
			<item>
				<title>#xmlFormat(title)#</title>
				<link>#xmlLink#</link>
				<description>#xmlFormat(thisDesc)#</description>
				<!--- The whole post as HTML, for mode=full only (2026-11-19): what feed readers show in full and what another blog's feed
				import brings in (FeedImporter.cfc). A <more/> marks where the rest of the post starts. --->
				<cfif arguments.mode neq "short"><content:encoded><![CDATA[#replace(feedHtml(local.htmlBody, local.htmlMore), "]]>", "]]]]><![CDATA[>", "all")#]]></content:encoded></cfif>
			<cfset getCategoriesArray = application.blog.categories.getCategoriesByPostId(postId)>
			<!--- Note: this reuses the post loop's i. Nothing below reads getPost[i], so it does no harm, but use another name if that changes. --->
			<cfloop from="1" to="#arrayLen(getCategoriesArray)#" index="i">
				<category>#xmlFormat(getCategoriesArray[i]["Category"])#</category>
			</cfloop>
				<pubDate>#dateStr#</pubDate>
				<guid>#xmlLink#</guid>
				<author>#xmlFormat(email)# (#xmlFormat(fullName)#)</author>
				<cfif len(mediaPath)>
				<cfif mimetype neq "">
				<enclosure url="#xmlFormat( application.blogHostUrl & '/enclosures/' & getFileFromPath(mediaPath) )#" length="#mediaSize#" type="#mimetype#"></enclosure>
				<cfelse><!---<cfif len(mediaPath)>--->
				<enclosure url="#xmlFormat( application.blogHostUrl & '/enclosures/' & getFileFromPath(mediaPath) )#" length="#mediaSize#" type="image/jpeg"></enclosure>
				</cfif><!---<cfif len(mimetype)>--->
				</cfif><!---<cfif len(mediaPath)>--->
			</item>
			</cfoutput>
		 	</cfloop>
		</cfsavecontent>

		<cfif isStruct(firstVisiblePost)>
			<cfset header = replace(header,'{LAST_BUILD_DATE}','#dateFormat(firstVisiblePost["DatePosted"],"ddd, dd mmm yyyy") & " " & timeFormat(firstVisiblePost["DatePosted"],"HH:mm:ss") & " " & formatRSSOffset(firstVisiblePost["DatePosted"])#','one')>
		<cfelse>
			<!--- Every post on this page is excluded from RSS (or there are none) - fall back to now rather than leaving the literal {LAST_BUILD_DATE} placeholder in the output. --->
			<cfset header = replace(header,'{LAST_BUILD_DATE}','#dateFormat(variables.blog.blogNow(),"ddd, dd mmm yyyy") & " " & timeFormat(variables.blog.blogNow(),"HH:mm:ss") & " " & formatRSSOffset(variables.blog.blogNow())#','one')>
		</cfif>
		<cfset rssStr = trim(header & items & "</channel></rss>")>

		<cfreturn rssStr>

	</cffunction>

	<cffunction name="feedPlainText" access="private" returnType="string" output="false"
			hint="Readies a post's text for the RSS and Atom feeds (2026-10-13): getTextFromBody removes the tags but leaves HTML entities such as &nbsp; and &amp;, which xmlFormat would then encode a second time, so feed readers showed them as text. This decodes them, and turns non-breaking spaces into plain ones. Only for the feeds: the text is xmlFormatted afterwards, so decoding is safe here; it would not be on a web page.">
		<cfargument name="text" type="string" required="true">
		<cfset var plainText = arguments.text>
		<cftry>
			<cfset plainText = decodeForHtml(plainText)>
			<cfcatch type="any">
				<!--- Leave the text as it was rather than break the feed. --->
			</cfcatch>
		</cftry>
		<cfreturn xmlSafe(replace(plainText, chr(160), " ", "all"))>
	</cffunction>

	<cffunction name="generateAtom" access="public" returnType="string" output="false"
			hint="Generates an Atom 1.0 feed (RFC 4287) - added 2026-10-09 on request. Same posts, filters, excerpt rules and DisplayOnRss checkbox as generateRSS, so the two feeds always list the same posts; only the XML differs. Atom requires a permanent id and an updated date for the feed and every entry: posts have no last-edited date, so DatePosted is used for both published and updated.">
		<cfargument name="mode" type="string" required="false" default="short" hint="short: a plain-text summary of each post (excerpt characters). full: the whole post as plain text, same as the RSS feed.">
		<cfargument name="excerpt" type="numeric" required="false" default="750">
		<cfargument name="params" type="struct" required="false" default="#structNew()#" hint="Passed to getPost, same as generateRSS. maxEntries is capped at 15.">
		<cfargument name="additionalTitle" type="string" required="false" default="">
		<cfargument name="selfUrl" type="string" required="false" default="" hint="The feed's own address, for the rel=self link Atom expects.">
		<cfset var StringUtilsObj = "">
		<cfset var TimeZoneObj = "">
		<cfset var blogTimeZoneId = "">
		<cfset var getPost = "">
		<cfset var visiblePosts = []>
		<cfset var thisPost = "">
		<cfset var postLink = "">
		<cfset var body = "">
		<cfset var atomBody = "">
		<cfset var atomMoreBody = "">
		<cfset var text = "">
		<cfset var postDate = "">
		<cfset var feedUpdated = "">
		<cfset var postCategories = "">
		<cfset var thisCategory = "">
		<cfset var enclosureType = "">
		<cfset var feedHostUrl = "">
		<cfset var entries = "">
		<cfset var feed = "">

		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
		<cfobject component="#application.timeZoneComponentPath#" name="TimeZoneObj">
		<!--- Same DST-aware blog time zone lookup generateRSS uses. --->
		<cfset blogTimeZoneId = variables.blog.getBlogTimeZoneId()>
		<cfif not len(blogTimeZoneId)><cfset blogTimeZoneId = variables.blog.getServerJavaTimeZone().getID()></cfif>

		<!--- Same as generateRSS (2026-11-19): the Blog Options setting, never more than 50. --->
		<cfif not structKeyExists(arguments.params, "maxEntries") or not val(arguments.params.maxEntries)>
			<cfset arguments.params.maxEntries = variables.blog.getFeedPostCount()>
		</cfif>
		<cfset arguments.params.maxEntries = min(val(arguments.params.maxEntries), 50)>
		<!--- ?category= and ?tag= work on this feed too, same as rss.cfm. --->
		<cfif structKeyExists(url, "category") and trim(url.category) neq "">
			<cfset arguments.params.byCat = url.category>
		</cfif>
		<cfif structKeyExists(url, "tag") and trim(url.tag) neq "">
			<cfset arguments.params.byTag = url.tag>
		</cfif>

		<cfinvoke component="#application.blog.posts#" method="getPost" returnvariable="getPost">
			<cfinvokeargument name="params" value="#arguments.params#">
			<cfinvokeargument name="showPages" value="false">
			<cfinvokeargument name="showBlogPosts" value="true">
			<cfinvokeargument name="showPendingPosts" value="false">
			<cfinvokeargument name="showRemovedPosts" value="false">
			<cfinvokeargument name="showJsonLd" value="false">
			<cfinvokeargument name="showPromoteAtTopOfQuery" value="false">
		</cfinvoke>

		<!--- Skip posts unchecked for the feed (Post.DisplayOnRss), same as generateRSS. --->
		<cfloop array="#getPost#" item="thisPost">
			<cfif not (structKeyExists(thisPost, "DisplayOnRss") and not thisPost["DisplayOnRss"])>
				<cfset arrayAppend(visiblePosts, thisPost)>
			</cfif>
		</cfloop>

		<cfscript>
			// RFC 3339 date-time, which Atom requires (eg 2026-10-09T14:05:00-07:00), with the blog time zone's
			// DST-aware offset for that particular date.
			// A closure, not a nested function - see formatRSSOffset in generateRSS: on Lucee a nested function can't see
			// this function's local TimeZoneObj/blogTimeZoneId.
			var formatAtomDate = function(thisDate) {
				var offsetHours = TimeZoneObj.getTZOffset(arguments.thisDate, blogTimeZoneId);
				var sign = (offsetHours < 0) ? "-" : "+";
				var absOffsetMinutes = round(abs(offsetHours) * 60);
				return dateFormat(arguments.thisDate, "yyyy-mm-dd") & "T" & timeFormat(arguments.thisDate, "HH:mm:ss")
					& sign & numberFormat(int(absOffsetMinutes / 60), "00") & ":" & numberFormat(absOffsetMinutes mod 60, "00");
			};
		</cfscript>

		<cfset feedHostUrl = StringUtilsObj.trimStr(application.blogHostUrl)>
		<cfset feedUpdated = arrayLen(visiblePosts) ? formatAtomDate(visiblePosts[1]["DatePosted"]) : formatAtomDate(variables.blog.blogNow())>

		<cfsavecontent variable="entries">
		<cfloop array="#visiblePosts#" item="thisPost">
			<cfif application.serverRewriteRuleInPlace>
				<cfset postLink = replaceNoCase(variables.blog.makeLink(thisPost["PostId"]), "/index.cfm", "")>
			<cfelse>
				<cfset postLink = variables.blog.makeLink(thisPost["PostId"])>
			</cfif>
			<cfset postDate = formatAtomDate(thisPost["DatePosted"])>
			<!--- A form placed in the post becomes "Fill in the form "Title" on the website", as in generateRSS (2026-10-13, WebForms.cfc). --->
			<cfset atomBody = thisPost["Body"]>
			<cfset atomMoreBody = thisPost["MoreBody"]>
			<cfif structKeyExists(application, "webForms")>
				<cfset atomBody = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(atomBody, postLink), thisPost["PostId"], postLink)>
				<cfset atomMoreBody = application.webForms.replacePlaceholders(atomMoreBody, postLink)>
			</cfif>
			<!--- "Show only to" blocks (step 6), as in generateRSS. --->
			<cfset atomBody = RendererObj.filterShowTo(atomBody, { all: false, members: false, groupIds: "" })>
			<cfset atomMoreBody = RendererObj.filterShowTo(atomMoreBody, { all: false, members: false, groupIds: "" })>
			<!--- A members-only post (2026-11-19): the teaser and a link, never the rest, as in generateRSS. --->
			<cfif len(trim(thisPost["ReadAccess"] ?: ""))>
				<cfset atomBody = RendererObj.getTeaserHtml(atomBody, atomMoreBody) & '<p><em>The rest of this post is for members: <a href="' & encodeForHtmlAttribute(postLink) & '">read it on the site</a>.</em></p>'>
				<cfset atomMoreBody = "">
			</cfif>
			<cfset body = StringUtilsObj.getTextFromBody(atomBody)>
			<!--- Same text rules as generateRSS: the post's description if it has one, otherwise an excerpt (short) or the whole post (full). --->
			<cfif len(thisPost["Description"])>
				<cfset text = thisPost["Description"]>
			<cfelseif arguments.mode is "short" and len(body) gte arguments.excerpt>
				<cfset text = left(body, arguments.excerpt) & "...">
			<cfelse>
				<cfset text = body & StringUtilsObj.getTextFromBody(atomMoreBody)>
			</cfif>
			<!--- Decode the post's HTML entities before xmlFormat, as in generateRSS (2026-10-13). --->
			<cfset text = feedPlainText(text)>
			<cfset postCategories = variables.blog.categories.getCategoriesByPostId(thisPost["PostId"])>
			<cfoutput>
	<entry>
		<title type="text">#xmlFormat(thisPost["Title"])#</title>
		<link rel="alternate" type="text/html" href="#xmlFormat(postLink)#"/>
		<id>#xmlFormat(postLink)#</id>
		<published>#postDate#</published>
		<updated>#postDate#</updated>
		<author><name>#xmlFormat(thisPost["FullName"])#</name></author>
		<cfloop array="#postCategories#" item="thisCategory"><category term="#xmlFormat(thisCategory["Category"])#"/>
		</cfloop><cfif arguments.mode is "short"><summary type="text">#xmlFormat(text)#</summary><cfelse><summary type="text">#xmlFormat(text)#</summary><content type="html">#xmlFormat(feedHtml(atomBody, atomMoreBody))#</content></cfif>
		<cfif len(thisPost["MediaPath"])><cfset enclosureType = len(thisPost["MimeType"]) ? thisPost["MimeType"] : "image/jpeg"><link rel="enclosure" type="#xmlFormat(enclosureType)#"<cfif isNumeric(thisPost["MediaSize"])> length="#thisPost["MediaSize"]#"</cfif> href="#xmlFormat(feedHostUrl & '/enclosures/' & getFileFromPath(thisPost["MediaPath"]))#"/></cfif>
	</entry></cfoutput>
		</cfloop>
		</cfsavecontent>

		<cfsavecontent variable="feed"><cfoutput><?xml version="1.0" encoding="utf-8"?>
<feed xmlns="http://www.w3.org/2005/Atom" xml:lang="en">
	<title type="text">#xmlFormat(instance.blogTitle)##xmlFormat(arguments.additionalTitle)#</title>
	<subtitle type="text">#xmlFormat(instance.blogDescription)#</subtitle>
	<link rel="alternate" type="text/html" href="#xmlFormat(feedHostUrl)#"/>
	<cfif len(arguments.selfUrl)><link rel="self" type="application/atom+xml" href="#xmlFormat(arguments.selfUrl)#"/></cfif>
	<id>#xmlFormat(len(arguments.selfUrl) ? arguments.selfUrl : feedHostUrl & "/atom.cfm")#</id>
	<updated>#feedUpdated#</updated>
	<generator uri="https://galaxieblog.org/">Galaxie Blog</generator>
#entries#
</feed></cfoutput></cfsavecontent>

		<cfreturn trim(feed)>
	</cffunction>
</cfcomponent>
