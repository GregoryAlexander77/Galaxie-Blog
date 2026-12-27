component displayName="Feeds" output="true" hint="The RSS and Atom feeds. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.feeds." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	// //*****************************************************************************************
	// 	RSS
	// //******************************************************************************************

	private string function feedHtml(required string body, string moreBody="") output="false" hint="A post's HTML for a full feed (2026-11-19): its text and the rest after a <more/>, with addresses from the site's root made whole so they work anywhere." {
		var html = arguments.body & (len(trim(arguments.moreBody)) ? "<more/>" & arguments.moreBody : "");
		var origin = reReplaceNoCase(application.blogHostUrl, "^(https?://[^/]+).*$", "\1");
		return xmlSafe(reReplaceNoCase(html, "(\s(src|href|poster)\s*=\s*[""'])/(?!/)", "\1" & origin & "/", "all"));
	}

	private string function xmlSafe(required string text) output="false" hint="Text without the characters XML doesn't allow (2026-11-19): control characters other than tab and line breaks, and U+FFFE/U+FFFF. One backspace in an old GA post (a \b in a pasted Windows path) made the full feed unreadable." {
		return javaCast("string", arguments.text).replaceAll("[\x00-\x08\x0B\x0C\x0E-\x1F￾￿]", "");
	}

	private struct function journeyPictureOf(required struct post) output="false" hint="The picture of a post whose hero is a journey (2026-12-26, owner), for its enclosure: { url (the full address), type, size }. An empty url for any other post." {
		var out = { "url": "", "type": "image/jpeg", "size": 0 };
		var picture = "";
		if (not val(arguments.post["EnclosureMapId"] ?: 0) or not structKeyExists(variables.blog, "journeys")) {
			return out;
		}
		picture = variables.blog.journeys.getCover(arguments.post["EnclosureMapId"], "share");
		if (not len(picture)) {
			return out;
		}
		out.url = left(picture, 1) eq "/" ? reReplaceNoCase(application.blogHostUrl, "^(https?://[^/]+).*$", "\1") & picture : picture;
		picture = listFirst(picture, "?");
		if (reFindNoCase("\.(webp|png|gif)$", picture)) {
			out.type = "image/" & lCase(listLast(picture, "."));
		}
		try {
			out.size = getFileInfo(expandPath(picture)).size;
		} catch (any cfcatch) {
			// A picture on another site.
		}
		return out;
	}

	public string function generateRSS(string mode="short" hint="If mode=short, show EXCERPT chars of entries. Otherwise, show all. Note: don't confuse this with the URL.mode for posts. This particular argument only applies to the RSS feed.", numeric excerpt="750" hint="If mode=short, this how many chars to show. The excerpt only applies to the body.", struct params=structNew() hint="Passed to getPost. Note, maxEntries can't be bigger than 30 and is always 9 on the landing page with the card layout.", numeric version="2" hint="Depracated. No longer supporting version 1", string additionalTitle="" hint="Adds a title to the end of your blog title. Used mainly by the cat view.", string selfUrl="" hint="A custom feed's own address (2026-12-14, CustomFeeds.cfc), for the atom:link rel=self that feed validators look for. Empty for the blog's usual feeds, which stay exactly as they were.") output="true" hint="Generates RSSa 2 feeds. This was updated and validated in Galaxie Blog 3.0" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var blogTimeZone = "";
		var blogTimeZoneId = "";
		var blogTimeZoneList = "";
		var body = "";
		var datePosted = "";
		var description = "";
		var email = "";
		var fullName = "";
		var getCategoriesArray = "";
		var getPost = "";
		var i = "";
		var mediaPath = "";
		var mediaSize = "";
		var mediaType = "";
		var mimeType = "";
		var moreBody = "";
		var postId = "";
		var thisDesc = "";
		var title = "";
		var xmlLink = "";
		// Important note: the feed now works with a ?category=categoryId in the url (ie https://gregoryalexander.com/blog/rss.cfm?category=59)
		// You can also use the original method to restrict by category, such as https://www.gregoryalexander.com/blog/rss.cfm?mode=full&mode2=cat&catid=59.
		var articles = "";
		var z = getTimeZoneInfo();
		var header = "";
		var channel = "";
		var items = "";
		var dateStr = "";
		var rssStr = "";
		// Note: we are not using the UTC Previx in v3. Keeping around just in case
		var utcPrefix = "";
		var rootUrl = "";
		var cat = "";
		var categoryId = "";
		var catlist = "";
		// Include the string utilities cfc.
		StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
		// Include the time zone cfc so we can compute a DST-aware GMT offset per date instead of a single fixed offset.
		TimeZoneObj = createObject("component", application.timeZoneComponentPath);
		// Get the blog time zone
		blogTimeZone = application.BlogDbObj.getBlogTimeZone();
		// The blog time zone is stored as a raw GMT offset (eg -8), which doesn't say whether that zone observes DST.
		// Resolve it to a real IANA zone id sharing that raw offset so getTZOffset() below can give the correct offset,
		// DST or not, for any specific date (same approach already used by variables.blog.getServerDateTime()).
		// 2026-10-12: Blog Settings now stores a time zone id; variables.blog.getBlogTimeZoneId() also handles the old numeric setting. With no time zone set, the post dates are server times.
		blogTimeZoneId = variables.blog.getBlogTimeZoneId();
		if (not len(blogTimeZoneId)) {
			blogTimeZoneId = variables.blog.getServerJavaTimeZone().getID();
		}
		// Right now, we force this in. Useful to limit throughput of RSS feed. I may remove this later.
		// How many: the Blog Options setting (2026-11-19, 15 unless changed), never more than 50. rss.cfm passes it, with ?page=.
		if (not structKeyExists(arguments.params,"maxEntries") or not val(arguments.params.maxEntries)) {
			arguments.params.maxEntries = variables.blog.getFeedPostCount();
		}
		arguments.params.maxEntries = min(val(arguments.params.maxEntries), 50);
		// Newest first by the date each post went live (2026-12-14), not the home page's order (Sort Date): see getPostOrderBy.cfm.
		arguments.params.newestFirst = true;
		// Allow the feed to be queried by the category alias. This is a new feature added in version GB 3.57. Note: this must use the categoryId, not the category name! This may be a list.
		if (structKeyExists(url, 'category') and trim(url.category) neq "") {
			arguments.params.byCat = URL.category;
		}
		// Filter by tag (new feature 3.9). This uses the tagId. This can be a list.
		if (structKeyExists(url, 'tag') and trim(url.tag) neq "") {
			arguments.params.byTag = URL.tag;
		}
		// Debugging carriage
		// cfdump var="#params#" label="params"
		// cfabort
		// Original code
		// Get the array from the database. Do not show the promoted posts at the top of the query (variables.blog.posts.getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery)).
		// cfset getPost = application.blog.posts.getPost(arguments.params,false,false,false,false)
		cfinvoke(component=application.blog.posts, method="getPost", returnvariable="getPost") {
			cfinvokeargument(name="params", value=arguments.params);
			// Show blog posts and pages
			cfinvokeargument(name="showPages", value="false");
			cfinvokeargument(name="showBlogPosts", value="true");
			cfinvokeargument(name="showPendingPosts", value="false");
			cfinvokeargument(name="showRemovedPosts", value="false");
			cfinvokeargument(name="showJsonLd", value="false");
			cfinvokeargument(name="showPromoteAtTopOfQuery", value="false");
		}
		// Debugging carriage
		// cfdump var="#params#"
		// cfdump var="#getPost#" label="getPost"
		// cfabort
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
		// The channel header below (lastBuildDate/managingEditor/webMaster) needs the first post that will
		// actually appear in the feed, not just getPost[1] - a post can be excluded via Post.DisplayOnRss (the admin
		// checkbox in postDetail.cfm), and using the raw first row would show that excluded post's date/author in the
		// header even though it isn't in the item list below, out of sync with what readers actually see.
		firstVisiblePost = "";
		cfloop(from="1", to=arrayLen(getPost), index="i") {
			// A custom feed's posts were chosen by the query already, Include in feed and the posts' own picks with them (2026-12-14).
			if (structKeyExists(arguments.params, "customFeed") or not (structKeyExists(getPost[i], "DisplayOnRss") and not getPost[i]["DisplayOnRss"])) {
				firstVisiblePost = getPost[i];
				break;
			}
		}
		// A custom feed's rel=self link (2026-12-14). Nothing at all for the usual feeds.
		var atomNamespace = len(arguments.selfUrl) ? ' xmlns:atom="http://www.w3.org/2005/Atom"' : "";
		var atomSelfLink = len(arguments.selfUrl) ? '<atom:link href="' & xmlFormat(arguments.selfUrl) & '" rel="self" type="application/rss+xml" />' : "";
		savecontent variable="header" {
			writeOutput("<?xml version=""1.0"" encoding=""utf-8""?>

			<rss version=""2.0"" xmlns:rdf=""http://www.w3.org/1999/02/22-rdf-syntax-ns##"" xmlns:cc=""http://web.resource.org/cc/"" xmlns:itunes=""http://www.itunes.com/dtds/podcast-1.0.dtd"" xmlns:content=""http://purl.org/rss/1.0/modules/content/""#atomNamespace#>

			<channel>
			<title>#xmlFormat(instance.blogTitle)##xmlFormat(arguments.additionalTitle)#</title>
			<link>#StringUtilsObj.trimStr(xmlFormat(len(variables.blog.getPageLanguageCode()) ? variables.blog.getHomeLink() : application.blogHostUrl))#</link>#atomSelfLink#
			<description>#xmlFormat(instance.blogDescription)#</description>
			<language>#xmlFormat(variables.blog.getPageLanguage())#</language>
			<pubDate>#dateFormat(variables.blog.blogNow(),"ddd, dd mmm yyyy") & " " & timeFormat(variables.blog.blogNow(),"HH:mm:ss") & " " & formatRSSOffset(variables.blog.blogNow())#</pubDate>
			<lastBuildDate>{LAST_BUILD_DATE}</lastBuildDate>
			<generator>Galaxie Blog</generator>
			<docs>http://blogs.law.harvard.edu/tech/rss</docs>
			<managingEditor>#xmlFormat(instance.owneremail)# ");
			if (isStruct(firstVisiblePost)) {
				writeOutput("(#xmlFormat(firstVisiblePost["FullName"])#)");
			}
			writeOutput("</managingEditor>
			<webMaster>#xmlFormat(instance.owneremail)# ");
			if (isStruct(firstVisiblePost)) {
				writeOutput("(#xmlFormat(firstVisiblePost["FullName"])#)");
			}
			writeOutput("</webMaster>
			");
		}
		savecontent variable="items" {
			cfloop(from="1", to=arrayLen(getPost), index="i") {
				// Skip posts explicitly marked out of the RSS feed (Post.DisplayOnRss, admin checkbox in postDetail.cfm) - structKeyExists guards a pre-existing row from before this column existed, same defensive pattern already used for Promoted/AllowComment elsewhere in this file.
				if (not structKeyExists(arguments.params, "customFeed") and structKeyExists(getPost[i], "DisplayOnRss") and not getPost[i]["DisplayOnRss"]) {
					continue;
				}
				// Extract data from the post
				postId = getPost[i]["PostId"];
				fullName = getPost[i]["FullName"];
				email = getPost[i]["Email"];
				mediaPath = getPost[i]["MediaPath"];
				mediaType = getPost[i]["MediaType"];
				mediaSize = getPost[i]["MediaSize"];
				mimeType = getPost[i]["MimeType"];
				title = getPost[i]["Title"];
				description = getPost[i]["Description"];
				// A form placed in the post can't work in a feed reader: it becomes "Fill in the form "Title" on the website" (2026-10-13, WebForms.cfc).
				if (structKeyExists(application, "webForms")) {
					local.htmlBody = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(getPost[i]["Body"], variables.blog.makeLink(postId)), postId, variables.blog.makeLink(postId));
					local.htmlMore = application.webForms.replacePlaceholders(getPost[i]["MoreBody"], variables.blog.makeLink(postId));
				} else {
					local.htmlBody = getPost[i]["Body"];
					local.htmlMore = getPost[i]["MoreBody"];
				}
				// "Show only to" blocks (step 6): a feed reader isn't signed in.
				local.htmlBody = RendererObj.filterShowTo(local.htmlBody, { all: false, members: false, groupIds: "" });
				local.htmlMore = RendererObj.filterShowTo(local.htmlMore, { all: false, members: false, groupIds: "" });
				// A members-only post (2026-11-19): the teaser and a link, never the rest. Feed readers and cfblogs.org aren't signed in.
				if (len(trim(getPost[i]["ReadAccess"] ?: ""))) {
					local.htmlBody = RendererObj.getTeaserHtml(local.htmlBody, local.htmlMore) & '<p><em>The rest of this post is for members: <a href="' & encodeForHtmlAttribute(variables.blog.makeLink(postId)) & '">read it on the site</a>.</em></p>';
					local.htmlMore = "";
				}
				body = StringUtilsObj.getTextFromBody(local.htmlBody);
				moreBody = StringUtilsObj.getTextFromBody(local.htmlMore);
				datePosted = getPost[i]["DatePosted"];
				// We need to remove the 'index.cfm' string when a rewrite rule is in place.
				if (application.serverRewriteRuleInPlace) {
					xmlLink = xmlFormat(replaceNoCase(xmlFormat(variables.blog.makeLink(postId)), '/index.cfm', ''));
				} else {
					xmlLink = xmlFormat(variables.blog.makeLink(postId));
				}
				dateStr = dateFormat(datePosted,"ddd, dd mmm yyyy") & " " & timeFormat(datePosted,"HH:mm:ss") & " " & formatRSSOffset(datePosted);
				// Description.
				if (len(description)) {
					thisDesc = description;
				} else {
					// Set the description if it is not available.
					if (arguments.mode is "short" and len(body) gte arguments.excerpt) {
						// Remove the HTML tags and get the first x characters of the text.
						thisDesc = left( body, arguments.excerpt ) & "...";
					} else {
						thisDesc = body & morebody;
					}
				}
				// The text still has the post's HTML entities (eg. &nbsp; from an empty paragraph), which xmlFormat would encode again, so feed readers showed "&nbsp;" (2026-10-13).
				thisDesc = feedPlainText(thisDesc);
				writeOutput("
			<item>
				<title>#xmlFormat(title)#</title>
				<link>#xmlLink#</link>
				<description>#xmlFormat(thisDesc)#</description>
				");
				// The whole post as HTML, for mode=full only (2026-11-19): what feed readers show in full and what another blog's feed
				// import brings in (FeedImporter.cfc). A <more/> marks where the rest of the post starts.
				if (arguments.mode neq "short") {
					writeOutput("<content:encoded><![CDATA[#replace(feedHtml(local.htmlBody, local.htmlMore), "]]>", "]]]]><![CDATA[>", "all")#]]></content:encoded>");
				}
				getCategoriesArray = application.blog.categories.getCategoriesByPostId(postId);
				// Its own name, not the post loop's i, which is read again below (2026-12-27: a post got another post's journey picture, or none at all
				// and an error when there were fewer posts than categories).
				for (local.postCategory in getCategoriesArray) {
					writeOutput("
				<category>#xmlFormat(local.postCategory["Category"])#</category>
			");
				}
				writeOutput("
				<pubDate>#dateStr#</pubDate>
				<guid>#xmlLink#</guid>
				<author>#xmlFormat(email)# (#xmlFormat(fullName)#)</author>
				");
				if (len(mediaPath)) {
					if (mimetype neq "") {
						writeOutput("
				<enclosure url=""#xmlFormat( application.blogHostUrl & '/enclosures/' & getFileFromPath(mediaPath) )#"" length=""#mediaSize#"" type=""#mimetype#""></enclosure>
				");
					} else {
						// cfif len(mediaPath)
						writeOutput("
				<enclosure url=""#xmlFormat( application.blogHostUrl & '/enclosures/' & getFileFromPath(mediaPath) )#"" length=""#mediaSize#"" type=""image/jpeg""></enclosure>
				");
					}
					// cfif len(mimetype)
				} else {
					// A journey's picture (2026-12-26, owner).
					local.journeyPicture = journeyPictureOf(getPost[i]);
					if (len(local.journeyPicture.url)) {
					writeOutput("
				<enclosure url=""#xmlFormat(local.journeyPicture.url)#"" length=""#local.journeyPicture.size#"" type=""#local.journeyPicture.type#""></enclosure>
				");
					}
				}
				// cfif len(mediaPath)
				writeOutput("
			</item>
			");
			}
		}
		if (isStruct(firstVisiblePost)) {
			header = replace(header,'{LAST_BUILD_DATE}','#dateFormat(firstVisiblePost["DatePosted"],"ddd, dd mmm yyyy") & " " & timeFormat(firstVisiblePost["DatePosted"],"HH:mm:ss") & " " & formatRSSOffset(firstVisiblePost["DatePosted"])#','one');
		} else {
			// Every post on this page is excluded from RSS (or there are none) - fall back to now rather than leaving the literal {LAST_BUILD_DATE} placeholder in the output.
			header = replace(header,'{LAST_BUILD_DATE}','#dateFormat(variables.blog.blogNow(),"ddd, dd mmm yyyy") & " " & timeFormat(variables.blog.blogNow(),"HH:mm:ss") & " " & formatRSSOffset(variables.blog.blogNow())#','one');
		}
		rssStr = trim(header & items & "</channel></rss>");
		return rssStr;
	}

	private string function feedPlainText(required string text) output="false" hint="Readies a post's text for the RSS and Atom feeds (2026-10-13): getTextFromBody removes the tags but leaves HTML entities such as &nbsp; and &amp;, which xmlFormat would then encode a second time, so feed readers showed them as text. This decodes them, and turns non-breaking spaces into plain ones. Only for the feeds: the text is xmlFormatted afterwards, so decoding is safe here; it would not be on a web page." {
		var plainText = arguments.text;
		try {
			plainText = decodeForHtml(plainText);
		} catch (any cfcatch) {
			// Leave the text as it was rather than break the feed.
		}
		return xmlSafe(replace(plainText, chr(160), " ", "all"));
	}

	public string function generateAtom(string mode="short" hint="short: a plain-text summary of each post (excerpt characters). full: the whole post as plain text, same as the RSS feed.", numeric excerpt="750", struct params=structNew() hint="Passed to getPost, same as generateRSS. maxEntries is capped at 15.", string additionalTitle="", string selfUrl="" hint="The feed's own address, for the rel=self link Atom expects.") output="false" hint="Generates an Atom 1.0 feed (RFC 4287) - added 2026-10-09 on request. Same posts, filters, excerpt rules and DisplayOnRss checkbox as generateRSS, so the two feeds always list the same posts; only the XML differs. Atom requires a permanent id and an updated date for the feed and every entry: posts have no last-edited date, so DatePosted is used for both published and updated." {
		var StringUtilsObj = "";
		var TimeZoneObj = "";
		var blogTimeZoneId = "";
		var getPost = "";
		var visiblePosts = [];
		var thisPost = "";
		var postLink = "";
		var body = "";
		var atomBody = "";
		var atomMoreBody = "";
		var text = "";
		var postDate = "";
		var feedUpdated = "";
		var postCategories = "";
		var thisCategory = "";
		var enclosureType = "";
		var feedHostUrl = "";
		var entries = "";
		var feed = "";
		StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
		TimeZoneObj = createObject("component", application.timeZoneComponentPath);
		// Same DST-aware blog time zone lookup generateRSS uses.
		blogTimeZoneId = variables.blog.getBlogTimeZoneId();
		if (not len(blogTimeZoneId)) {
			blogTimeZoneId = variables.blog.getServerJavaTimeZone().getID();
		}
		// Same as generateRSS (2026-11-19): the Blog Options setting, never more than 50.
		if (not structKeyExists(arguments.params, "maxEntries") or not val(arguments.params.maxEntries)) {
			arguments.params.maxEntries = variables.blog.getFeedPostCount();
		}
		arguments.params.maxEntries = min(val(arguments.params.maxEntries), 50);
		// Newest first by the date each post went live (2026-12-14), not the home page's order (Sort Date): see getPostOrderBy.cfm.
		arguments.params.newestFirst = true;
		// ?category= and ?tag= work on this feed too, same as rss.cfm.
		if (structKeyExists(url, "category") and trim(url.category) neq "") {
			arguments.params.byCat = url.category;
		}
		if (structKeyExists(url, "tag") and trim(url.tag) neq "") {
			arguments.params.byTag = url.tag;
		}
		cfinvoke(component=application.blog.posts, method="getPost", returnvariable="getPost") {
			cfinvokeargument(name="params", value=arguments.params);
			cfinvokeargument(name="showPages", value="false");
			cfinvokeargument(name="showBlogPosts", value="true");
			cfinvokeargument(name="showPendingPosts", value="false");
			cfinvokeargument(name="showRemovedPosts", value="false");
			cfinvokeargument(name="showJsonLd", value="false");
			cfinvokeargument(name="showPromoteAtTopOfQuery", value="false");
		}
		// Skip posts unchecked for the feed (Post.DisplayOnRss), same as generateRSS.
		for (thisPost in getPost) {
			if (not (structKeyExists(thisPost, "DisplayOnRss") and not thisPost["DisplayOnRss"])) {
				arrayAppend(visiblePosts, thisPost);
			}
		}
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
		feedHostUrl = StringUtilsObj.trimStr(application.blogHostUrl);
		feedUpdated = arrayLen(visiblePosts) ? formatAtomDate(visiblePosts[1]["DatePosted"]) : formatAtomDate(variables.blog.blogNow());
		savecontent variable="entries" {
			for (thisPost in visiblePosts) {
				if (application.serverRewriteRuleInPlace) {
					postLink = replaceNoCase(variables.blog.makeLink(thisPost["PostId"]), "/index.cfm", "");
				} else {
					postLink = variables.blog.makeLink(thisPost["PostId"]);
				}
				postDate = formatAtomDate(thisPost["DatePosted"]);
				// A form placed in the post becomes "Fill in the form "Title" on the website", as in generateRSS (2026-10-13, WebForms.cfc).
				atomBody = thisPost["Body"];
				atomMoreBody = thisPost["MoreBody"];
				if (structKeyExists(application, "webForms")) {
					atomBody = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(atomBody, postLink), thisPost["PostId"], postLink);
					atomMoreBody = application.webForms.replacePlaceholders(atomMoreBody, postLink);
				}
				// "Show only to" blocks (step 6), as in generateRSS.
				atomBody = RendererObj.filterShowTo(atomBody, { all: false, members: false, groupIds: "" });
				atomMoreBody = RendererObj.filterShowTo(atomMoreBody, { all: false, members: false, groupIds: "" });
				// A members-only post (2026-11-19): the teaser and a link, never the rest, as in generateRSS.
				if (len(trim(thisPost["ReadAccess"] ?: ""))) {
					atomBody = RendererObj.getTeaserHtml(atomBody, atomMoreBody) & '<p><em>The rest of this post is for members: <a href="' & encodeForHtmlAttribute(postLink) & '">read it on the site</a>.</em></p>';
					atomMoreBody = "";
				}
				body = StringUtilsObj.getTextFromBody(atomBody);
				// Same text rules as generateRSS: the post's description if it has one, otherwise an excerpt (short) or the whole post (full).
				if (len(thisPost["Description"])) {
					text = thisPost["Description"];
				} else if (arguments.mode is "short" and len(body) gte arguments.excerpt) {
					text = left(body, arguments.excerpt) & "...";
				} else {
					text = body & StringUtilsObj.getTextFromBody(atomMoreBody);
				}
				// Decode the post's HTML entities before xmlFormat, as in generateRSS (2026-10-13).
				text = feedPlainText(text);
				postCategories = variables.blog.categories.getCategoriesByPostId(thisPost["PostId"]);
				writeOutput("
	<entry>
		<title type=""text"">#xmlFormat(thisPost["Title"])#</title>
		<link rel=""alternate"" type=""text/html"" href=""#xmlFormat(postLink)#""/>
		<id>#xmlFormat(postLink)#</id>
		<published>#postDate#</published>
		<updated>#postDate#</updated>
		<author><name>#xmlFormat(thisPost["FullName"])#</name></author>
		");
				for (thisCategory in postCategories) {
					writeOutput("<category term=""#xmlFormat(thisCategory["Category"])#""/>
		");
				}
				if (arguments.mode is "short") {
					writeOutput("<summary type=""text"">#xmlFormat(text)#</summary>");
				} else {
					writeOutput("<summary type=""text"">#xmlFormat(text)#</summary><content type=""html"">#xmlFormat(feedHtml(atomBody, atomMoreBody))#</content>");
				}
				if (len(thisPost["MediaPath"])) {
					enclosureType = len(thisPost["MimeType"]) ? thisPost["MimeType"] : "image/jpeg";
					writeOutput("<link rel=""enclosure"" type=""#xmlFormat(enclosureType)#""");
					if (isNumeric(thisPost["MediaSize"])) {
						writeOutput(" length=""#thisPost["MediaSize"]#""");
					}
					writeOutput(" href=""#xmlFormat(feedHostUrl & '/enclosures/' & getFileFromPath(thisPost["MediaPath"]))#""/>");
				} else {
					local.journeyPicture = journeyPictureOf(thisPost);
					if (len(local.journeyPicture.url)) {
						writeOutput("<link rel=""enclosure"" type=""#local.journeyPicture.type#"" length=""#local.journeyPicture.size#"" href=""#xmlFormat(local.journeyPicture.url)#""/>");
					}
				}
				writeOutput("
	</entry>");
			}
		}
		savecontent variable="feed" {
			writeOutput("<?xml version=""1.0"" encoding=""utf-8""?>
<feed xmlns=""http://www.w3.org/2005/Atom"" xml:lang=""#xmlFormat(variables.blog.getPageLanguage())#"">
	<title type=""text"">#xmlFormat(instance.blogTitle)##xmlFormat(arguments.additionalTitle)#</title>
	<subtitle type=""text"">#xmlFormat(instance.blogDescription)#</subtitle>
	<link rel=""alternate"" type=""text/html"" href=""#xmlFormat(len(variables.blog.getPageLanguageCode()) ? variables.blog.getHomeLink() : feedHostUrl)#""/>
	");
			if (len(arguments.selfUrl)) {
				writeOutput("<link rel=""self"" type=""application/atom+xml"" href=""#xmlFormat(arguments.selfUrl)#""/>");
			}
			writeOutput("
	<id>#xmlFormat(len(arguments.selfUrl) ? arguments.selfUrl : feedHostUrl & "/atom.cfm")#</id>
	<updated>#feedUpdated#</updated>
	<generator uri=""https://galaxieblog.org/"">Galaxie Blog</generator>
#entries#
</feed>");
		}
		return trim(feed);
	}
}
