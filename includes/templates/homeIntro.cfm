<!--- The home page's heading (H1) and introduction (2026-12-10, galaxieblog.org SEO audit: the home page had no H1, and nothing on it
said what the site is). Set in Blog Options, Search and Analytics (models/HomeSeo.cfc). Included at the top of the curated homepage
(curatedHomepageContentHtml.cfm) and the plain blog listing (blogContentHtml.cfm), only on the home page itself (index.cfm isSiteHome).
Nothing is drawn when no heading and no introduction are set. The introduction is a little smaller than the page's text, at most
70 characters wide (owner, 2026-12-11: it was as large as the cards' text and ran the full width), and its
left edge lines up with the section heading and cards under it. Plain text only: a blank line in the introduction starts a new paragraph. --->
<cfscript>
	homeIntroSettings = { heading: "", intro: "" };
	if (isDefined("isSiteHome") and isSiteHome) {
		try {
			homeIntroSettings = application.blog.getHomeSeo().get();
		} catch (any cfcatch) {}
	}
	homeIntroParagraphs = [];
	if (len(homeIntroSettings.intro)) {
		for (homeIntroPart in listToArray(reReplace(homeIntroSettings.intro, "\r\n?", chr(10), "all"), chr(10) & chr(10), false, true)) {
			if (len(trim(homeIntroPart))) {
				homeIntroLines = [];
				for (homeIntroLine in listToArray(trim(homeIntroPart), chr(10))) {
					arrayAppend(homeIntroLines, application.blog.getHomeSeo().htmlText(trim(homeIntroLine)));
				}
				arrayAppend(homeIntroParagraphs, arrayToList(homeIntroLines, "<br/>"));
			}
		}
	}
</cfscript>
<cfif len(homeIntroSettings.heading) or arrayLen(homeIntroParagraphs)>
<cfoutput>
<section class="homeIntro" style="padding: 10px 0 4px;">
	<cfif len(homeIntroSettings.heading)><h1 class="homeIntroHeading" style="font-size: 1.5em; line-height: 1.25; margin: 6px 0 10px;">#application.blog.getHomeSeo().htmlText(homeIntroSettings.heading)#</h1></cfif>
	<cfloop array="#homeIntroParagraphs#" index="homeIntroParagraph"><p class="homeIntroText" style="font-size: 0.85em; line-height: 1.5; max-width: 70ch; margin: 0 0 10px;">#homeIntroParagraph#</p></cfloop>
</section>
</cfoutput>
</cfif>
