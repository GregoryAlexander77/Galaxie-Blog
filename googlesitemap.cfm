<cfsetting enablecfoutputonly=true showdebugoutput=false>
<cfprocessingdirective pageencoding="utf-8">
<!--- Note to self- don't forget to add pages when they come online in the next version. I should probably update this again in the next version as well --->

<cfscript>
	params = structNew();
	// This should be good for a while....
	params.maxEntries = 99999;
	// Every language's posts (5.35), each with its translations as xhtml:link alternates below.
	sitemapLanguages = application.blog.languagesOn();
	if (sitemapLanguages) {
		params.anyLanguage = true;
	}
	// Get the posts ( getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery) ).
	// Original code: cfset getPosts = application.blog.posts.getPost(params, false, false, false, false)
	// A development site (Blog Settings, Is Production unchecked; 2026-11-18) gets an empty sitemap, so search engines aren't
	// handed a list of a test site's addresses.
	isProductionSite = application.blog.isProductionSite();
	getPosts = [];
	if (isProductionSite) {
		cfinvoke(component=application.blog.posts, method="getPost", returnvariable="getPosts") {
			cfinvokeargument(name="params", value=params);
			// Show both blog posts and pages
			cfinvokeargument(name="showPages", value="true");
			cfinvokeargument(name="showBlogPosts", value="true");
			cfinvokeargument(name="showPendingPosts", value="false");
			cfinvokeargument(name="showRemovedPosts", value="false");
			cfinvokeargument(name="showJsonLd", value="false");
			cfinvokeargument(name="showPromoteAtTopOfQuery", value="false");
		}
	}
	// Time zone logic
	// A copy (2026-12-27): BoxLang doesn't let the struct getTimeZoneInfo() gives be changed.
	z = duplicate(getTimeZoneInfo());
	if (not find("-", z.utcHourOffset)) {
		utcPrefix = "-";
	} else {
		z.utcHourOffset = right(z.utcHourOffset, len(z.utcHourOffset) -1 );
		utcPrefix = "+";
	}
	// lastmod (2026-11-09, owner: "how does google know when to search the docs after an update"): the day a post or page was
	// last saved (Post.Date, which every save sets, and which the JSON-LD's dateModified already uses), or the day it was posted when
	// that is later (a post scheduled for the future). It used to be the date posted only, so an edited page never looked changed to
	// Google. A date without a time is valid in a sitemap and avoids getting the time zone wrong. The home page gets the newest of them.
	string function sitemapLastMod(required struct post) output="false" {
		var lastDate = arguments.post["DatePosted"];
		if (isDate(arguments.post["Date"] ?: "") and (not isDate(lastDate) or dateCompare(arguments.post["Date"], lastDate, "d") gt 0)) {
			lastDate = arguments.post["Date"];
		}
		return isDate(lastDate) ? dateFormat(lastDate, "yyyy-mm-dd") : dateFormat(now(), "yyyy-mm-dd");
	}

	dateStr = dateFormat(now(), "yyyy-mm-dd");
	if (arrayLen(getPosts)) {
		dateStr = "";
		cfloop(from="1", to=arrayLen(getPosts), index="i") {
			thisLastMod = sitemapLastMod(getPosts[i]);
			if (thisLastMod gt dateStr) {
				dateStr = thisLastMod;
			}
		}
	}
	// If the application.serverRewriteRuleInPlace variable has been set to true, we need to eliminate 'index.cfm' from the URL
	if (application.serverRewriteRuleInPlace) {
		blogUrl = replaceNoCase(application.blogHostUrl, 'index.cfm', '');
	} else {
		blogUrl = application.blogHostUrl;
	}
	// Page Collections (2026-12-10, SEO audit): a collection's own address (eg. /docs-writing-and-editing-posts) is a real page that
	// lists its pages, and search engines only found it through links. Only ones that show (2+ pages) and aren't a link elsewhere.
	sitemapCollections = [];
	if (isProductionSite) {
		try {
			for (oneCollection in application.blog.pageCollections.getAllPageCollections()) {
				if ((oneCollection.visible ?: false) and len(oneCollection.collectionAlias ?: "") and not len(oneCollection.externalUrl ?: "")) {
					collectionLink = application.blog.makeCollectionLink(oneCollection.pageCollectionId);
					if (application.serverRewriteRuleInPlace) {
						collectionLink = replaceNoCase(collectionLink, '/index.cfm', '');
					}
					arrayAppend(sitemapCollections, collectionLink);
				}
			}
		} catch (any cfcatch) {}
	}
	cfcontent(type="text/xml", reset="true");
</cfscript><cfoutput><?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"<cfif sitemapLanguages> xmlns:xhtml="http://www.w3.org/1999/xhtml"</cfif>>
	</cfoutput>
	<cfif isProductionSite><cfoutput>
	<url>
		<loc>#blogUrl#/</loc>
    	<lastmod>#dateStr#</lastmod>
		<changefreq>hourly</changefreq>
		<priority>0.8</priority>
	</url>
	</cfoutput>
	<!--- The home page in the blog's other languages (5.35): /fr/ and so on. --->
	<cfif sitemapLanguages><cfloop array="#application.blog.getAlternateLinks(0)#" index="sitemapHome"><cfif not sitemapHome.isMain><cfoutput>
	<url>
		<loc>#xmlFormat(sitemapHome.href)#</loc>
		<changefreq>hourly</changefreq>
	</url>
	</cfoutput></cfif></cfloop></cfif>
	</cfif>
	<!--- Loop through the posts array --->
	<cfloop array="#sitemapCollections#" index="collectionLink"><cfoutput>
	<url>
		<loc>#xmlFormat(collectionLink)#</loc>
	</url>
	</cfoutput></cfloop>
	<cfloop from="1" to="#arrayLen(getPosts)#" index="i">
		<!--- A post that sends its visitors elsewhere (Redirect in the editor) is not a page of its own (2026-12-10). --->
		<cfif len(trim(getPosts[i]["RedirectUrl"] ?: ""))><cfcontinue></cfif>
		<!--- Set the link to the post --->
		<!--- The following original code required an additional query to the database
		<cfset postLink = application.blog.makeLink(getPosts[i]["PostId"])>
		--->
		<cfscript>
			sitemapAlternates = [];
			if (sitemapLanguages) {
				// The post's own language decides its address (/fr/...); makeLink reads it with the post.
				postLink = application.blog.makeLink(getPosts[i]["PostId"]);
				sitemapAlternates = application.blog.getAlternateLinks(getPosts[i]["PostId"]);
			} else {
			postLink = application.blog.makeLink(
			   isPage=getPosts[i]["IsPage"], 
			   postAlias=getPosts[i]["PostAlias"], 
			   datePosted=getPosts[i]["DatePosted"]
		);
			}
			// If the application.serverRewriteRuleInPlace variable has been set to true, we need to eliminate 'index.cfm' from the URL
			if (application.serverRewriteRuleInPlace) {
				postLink = replaceNoCase(postLink, '/index.cfm', '');
			} else {
				postLink = postLink;
			}
			dateStr = sitemapLastMod(getPosts[i]);
		</cfscript>
		<cfoutput>
		<url>
		<loc>#xmlFormat(postLink)#</loc>
		<lastmod>#dateStr#</lastmod><cfloop array="#sitemapAlternates#" index="sitemapAlternate">
		<xhtml:link rel="alternate" hreflang="#xmlFormat(sitemapAlternate.code)#" href="#xmlFormat(application.serverRewriteRuleInPlace ? replaceNoCase(sitemapAlternate.href, '/index.cfm', '') : sitemapAlternate.href)#"/></cfloop>
		</url>
		</cfoutput>
	</cfloop>
<cfoutput>
</urlset>
</cfoutput>
<cfsetting enablecfoutputonly=false showdebugoutput=false>