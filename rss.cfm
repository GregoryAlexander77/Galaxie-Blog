<cfsetting enablecfoutputonly=true showdebugoutput=false>
<!---
	Name         : RSS
	Author       : Raymond Camden / Gregory Alexander
	Created      : March 12, 2003
	Last Updated : Please see the Galaxie Blog Git hub repo.
	Purpose		 : Blog RSS feed.
--->

<cfscript>
	if (isDefined("url.mode") and url.mode is "full") {
		mode = "full";
	} else {
		mode = "short";
	}
	// only allow 1 or 2
	if (isDefined("url.version") and url.version is 1) {
		version = 1;
	} else {
		version = 2;
	}
	params = structNew();
	// // dgs: only get released items //
	params.releasedonly = true;
	additionalTitle = "";
	// Set params and get the data.
	if (isDefined("url.mode2")) {
		if (url.mode2 is "day" and isDefined("url.day") and isDefined("url.month") and isDefined("url.year")) {
			params.byDay = val(url.day);
			params.byMonth = val(url.month);
			params.byYear = val(url.year);
		} else if (url.mode2 is "month" and isDefined("url.month") and isDefined("url.year")) {
			params.byMonth = val(url.month);
			params.byYear = val(url.year);
		} else if (url.mode2 is "cat" and isDefined("url.catid")) {
			// can be a list
			additionalTitle = "";
			params.byCat = "";
			cfloop(index="x", from="1", to=listLen(url.catid)) {
				categoryId = listGetAt(url.catid, x);
				params.byCat = listAppend(params.byCat, categoryId);
				try {
					additionalTitle = additionalTitle & " - " & application.blog.categories.getCategory(categoryId)[1]["CategoryName"];
				} catch (any cfcatch) {
				}
			}
		} else if (url.mode2 is "entry") {
			params.byEntry = left(url.entry,35);
		}
	}
	// A custom feed (2026-12-14, Integrations > Custom feeds; models/services/CustomFeeds.cfc): ?feed=photography, or its address
	// /feed/photography (Application.cfc customFeedRequest sets url.feed). Its own posts (any of its categories or any of its tags),
	// whole posts or summaries as the feed says, its name after the blog's in the title, and its own address as the rel=self link.
	// The blog's other feeds don't change. A feed that doesn't exist (or was deleted) is "not found", never the whole blog.
	customFeed = {};
	selfUrl = "";
	if (structKeyExists(url, "feed") and len(trim(url.feed))) {
		if (structKeyExists(application.blog, "customFeeds")) {
			customFeed = application.blog.customFeeds.findFeed(url.feed);
		}
		if (structIsEmpty(customFeed)) {
			cfheader(statuscode="404");
			cfcontent(type="text/plain; charset=utf-8", reset="true");
			writeOutput(application.blog.t("notFound.feed"));
			abort;
		}
		mode = customFeed.full ? "full" : "short";
		structDelete(params, "byCat");
		structDelete(params, "byDay");
		structDelete(params, "byMonth");
		structDelete(params, "byYear");
		structDelete(params, "byEntry");
		structAppend(params, application.blog.customFeeds.postParams(customFeed), true);
		additionalTitle = " - " & customFeed.name;
		selfUrl = application.blog.customFeeds.feedUrl(customFeed.slug);
	}
	// Paging (2026-11-19): ?page=2 is the next set of posts, so a feed reader or another blog's feed import can go back through all of
	// them. How many in a set is Blog Options' "Posts in the feed" (15 unless changed).
	feedPage = (structKeyExists(url, "page") and isNumeric(url.page)) ? min(max(int(url.page), 1), 1000) : 1;
	params.maxEntries = application.blog.getFeedPostCount();
	if (feedPage gt 1) {
		params.startRow = (feedPage - 1) * params.maxEntries;
	}
	// A development site (Blog Settings, Is Production unchecked; 2026-11-18) shows an empty feed: the blog's title and no posts,
	// so feed readers and aggregators don't pick up a test site's posts. No post has the id 0.
	if (not application.blog.isProductionSite()) {
		params = { releasedonly: true, byEntry: 0 };
	}
	// Only cache if not isdefined mode 2
	// In other words, cache just the main view
	// Therefore, our cache name needs to just care about mode and version
	cachename = application.applicationname & "_rss_" & mode & version;
	if (structKeyExists(url, "mode2") or application.disableCache) {
		disabled = true;
	} else {
		disabled = false;
	}
</cfscript>

<!--- Note: this is being cached to the filesystem and I retrieve it using a cfinclude. Comment out this code and uncomment the line below it to see a realtime feed. --->
<cfsavecontent variable="variables.feedXML">
	<!---<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/rss/#cacheName#.cfm" timeout="#application.timeout#" disabled="#disabled#">--->
		<cfoutput>
			#application.blog.feeds.generateRSS(mode=mode,params=params,version=version,additionalTitle=additionalTitle,selfUrl=selfUrl)#
		</cfoutput>
	<!---</cfmodule>--->
</cfsavecontent> 

<!--- Reading the newest date back must never stop the feed (2026-11-19: a post with a character XML doesn't allow made this
fail with an error page; atom.cfm already does this inside its cftry). --->
<cfscript>
	try {
		variables.lastModified = XMLSearch ( XMLParse ( variables.feedXML ), '//item[1]/pubDate' );
	} catch (any cfcatch) {
		variables.lastModified = [];
	}
	if (arrayLen(variables.lastModified) is 0) {
		variables.lastModified = "";
	} else {
		variables.lastModified = variables.lastModified[1]["XMLText"];
	}
	variables.ETag = hash ( variables.lastModified );
	variables.request = getHTTPRequestData();
	variables.headers = variables.request.headers;
</cfscript>

<cfif structKeyExists ( variables.headers, 'If-Modified-Since' ) and variables.headers['If-Modified-Since'] eq variables.lastModified>
	<cfif structKeyExists ( variables.headers, 'If-None-Match' ) and variables.headers['If-None-Match'] eq variables.ETag>
		<cfheader statuscode="304" />
		<cfexit />
	</cfif>
</cfif>

<cftry>
	<cfscript>
		cfheader(name="Last-Modified", value=variables.lastModified);
		cfheader(name="ETag", value=variables.ETag);
		// Trimmed and reset (2026-10-13), as in atom.cfm: on Lucee the whitespace around generateRSS's output came first, and
		// an XML declaration that isn't at the very start makes strict feed readers reject the feed.
		cfcontent(type="text/xml; charset=utf-8", reset="true");
	</cfscript><cfoutput>#trim(variables.feedXML)#</cfoutput>
	<cfcatch>
		<!--- Logic is - if they filtered incorrectly, revert to default, if not, abort --->
		<cfscript>
			if (cgi.query_string neq "" and structIsEmpty(customFeed)) {
				location(url="rss.cfm", addToken="false");
			} else {
				abort;
			}
		</cfscript>
	</cfcatch>
</cftry>