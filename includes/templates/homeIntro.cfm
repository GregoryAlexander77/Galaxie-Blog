<!--- The home page's heading (H1) and introduction (2026-12-10, galaxieblog.org SEO audit: the home page had no H1, and nothing on it
said what the site is). Set in Blog Options, Search and Analytics (models/HomeSeo.cfc). Included at the top of the curated homepage
(curatedHomepageContentHtml.cfm) and the plain blog listing (blogContentHtml.cfm), only on the home page itself (index.cfm isSiteHome).
Nothing is drawn when no heading and no introduction are set. The introduction is a little smaller than the page's text, at most
70 characters wide (owner, 2026-12-11: it was as large as the cards' text and ran the full width), and its
left edge lines up with the section heading and cards under it. The introduction is HTML from a small editor in Blog Options since
2026-12-11 (paragraphs, bold, italic and links only, cleaned by HomeSeo.cleanIntroHtml); a plain-text one from before still shows. --->
<cfscript>
	homeIntroSettings = { heading: "", intro: "" };
	homeIntroBody = "";
	if (isDefined("isSiteHome") and isSiteHome) {
		try {
			homeIntroSettings = application.blog.getHomeSeo().get();
			// HTML from the Blog Options editor, cleaned again here (HomeSeo.introHtml); a plain-text one from before 2026-12-11 still works.
			homeIntroBody = application.blog.getHomeSeo().introHtml(homeIntroSettings.intro);
		} catch (any cfcatch) {}
	}
</cfscript>
<cfif len(homeIntroSettings.heading) or len(homeIntroBody)>
<cfoutput>
<style>.homeIntroText p { margin: 0 0 10px; }</style>
<section class="homeIntro" style="padding: 10px 0 4px;">
	<cfif len(homeIntroSettings.heading)><h1 class="homeIntroHeading" style="font-size: 1.5em; line-height: 1.25; margin: 6px 0 10px;">#application.blog.getHomeSeo().htmlText(homeIntroSettings.heading)#</h1></cfif>
	<cfif len(homeIntroBody)><div class="homeIntroText" style="font-size: 0.85em; line-height: 1.5; max-width: 70ch;">#homeIntroBody#</div></cfif>
</section>
</cfoutput>
</cfif>
