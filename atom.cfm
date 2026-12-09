<cfsetting enablecfoutputonly=true showdebugoutput=false>
<!---
	Name         : Atom
	Author       : Gregory Alexander
	Created      : October 9, 2026
	Purpose		 : Blog Atom 1.0 feed, alongside rss.cfm (added on request). Takes the same URL options as rss.cfm -
				   mode=full, mode2=day/month/cat/entry, category=, tag= - and lists the same posts; see
				   blog.cfc's generateAtom().
--->

<cfscript>
	if (isDefined("url.mode") and url.mode is "full") {
		mode = "full";
	} else {
		mode = "short";
	}
	params = structNew();
	params.releasedonly = true;
	additionalTitle = "";
	if (isDefined("url.mode2")) {
		if (url.mode2 is "day" and isDefined("url.day") and isDefined("url.month") and isDefined("url.year")) {
			params.byDay = val(url.day);
			params.byMonth = val(url.month);
			params.byYear = val(url.year);
		} else if (url.mode2 is "month" and isDefined("url.month") and isDefined("url.year")) {
			params.byMonth = val(url.month);
			params.byYear = val(url.year);
		} else if (url.mode2 is "cat" and isDefined("url.catid")) {
			params.byCat = "";
			cfloop(index="x", from="1", to=listLen(url.catid)) {
				categoryId = listGetAt(url.catid, x);
				params.byCat = listAppend(params.byCat, categoryId);
				try {
					additionalTitle = additionalTitle & " - " & application.blog.categories.getCategory(categoryId)[1]["CategoryName"];
				} catch (any cfcatch) {
				}
			}
		} else if (url.mode2 is "entry" and isDefined("url.entry")) {
			params.byEntry = left(url.entry,35);
		}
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
	// The feed's own address, for Atom's rel="self" link and the feed id.
	selfUrl = replaceNoCase(application.blogHostUrl, "/index.cfm", "") & "/atom.cfm" & (len(cgi.query_string) ? "?" & cgi.query_string : "");
</cfscript>

<cftry>
	<cfscript>
		feedXML = application.blog.feeds.generateAtom(mode=mode, params=params, additionalTitle=additionalTitle, selfUrl=selfUrl);
		// Let feed readers skip downloading an unchanged feed: the ETag changes whenever the newest entry's date does.
		newestUpdated = XMLSearch(XMLParse(feedXML), "/*[local-name()='feed']/*[local-name()='updated']");
		eTag = '"' & hash(arrayLen(newestUpdated) ? newestUpdated[1].XmlText & mode & cgi.query_string : now()) & '"';
		requestHeaders = getHTTPRequestData().headers;
	</cfscript>
	<cfif structKeyExists(requestHeaders, "If-None-Match") and requestHeaders["If-None-Match"] eq eTag>
		<cfheader statuscode="304">
		<cfexit>
	</cfif>
	<cfscript>
		cfheader(name="ETag", value=eTag);
		cfcontent(type="application/atom+xml; charset=utf-8", reset="true");
	</cfscript><cfoutput>#feedXML#</cfoutput>
	<cfcatch>
		<!--- Same as rss.cfm: a bad filter falls back to the plain feed; otherwise stop. --->
		<cfscript>
			if (cgi.query_string neq "") {
				location(url="atom.cfm", addtoken="false");
			} else {
				abort;
			}
		</cfscript>
	</cfcatch>
</cftry>
