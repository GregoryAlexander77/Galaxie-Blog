<!--- The home page's heading (H1) and introduction (2026-12-10, galaxieblog.org SEO audit: the home page had no H1, and nothing on it
said what the site is). Set in Configure Homepage, Site Introduction (models/HomeSeo.cfc). Included at the top of the curated homepage
(curatedHomepageContentHtml.cfm) and the plain blog listing (blogContentHtml.cfm), only on the home page itself (index.cfm isSiteHome).
Nothing is drawn when no heading and no introduction are set. The introduction's text is the same size and spacing as the cards' text (owner, 2026-12-11, after trying it smaller), and
as wide as the cards and the line under it (owner, 2026-12-11; it was at most 70 characters wide), and its
left edge lines up with the section heading and cards under it. The heading is an h1.topContent the same size as the section headings under it (h2.topContent, 1.2em: Featured Collections, All Blogs; owner, 2026-12-11), its own size set here as the theme's h1 is 18pt,
and a bottomContent line (the thin #e2e2e2 divider used under posts) closes the block (owner, 2026-12-11). Its line spacing is the normal one, the same as the cards' text (owner, 2026-12-11: 1.5 looked out of place). The cards' own class, blog-content, isn't used: its white-space: pre-wrap would turn the editor's line breaks into blank lines. The introduction is HTML from a small editor in Configure Homepage since
2026-12-11 (paragraphs, bold, italic and links only, cleaned by HomeSeo.cleanIntroHtml); a plain-text one from before still shows. --->
<cfscript>
	homeIntroSettings = { heading: "", intro: "" };
	homeIntroBody = "";
	if (isDefined("isSiteHome") and isSiteHome) {
		try {
			homeIntroSettings = application.blog.getHomeSeo().get();
			// HTML from the Configure Homepage editor, cleaned again here (HomeSeo.introHtml); a plain-text one from before 2026-12-11 still works.
			homeIntroBody = application.blog.getHomeSeo().introHtml(homeIntroSettings.intro);
		} catch (any cfcatch) {}
	}
</cfscript>
<cfif len(homeIntroSettings.heading) or len(homeIntroBody)>
<cfoutput>
<style>.homeIntroText p { margin: 0 0 10px; } .homeIntro .bottomContent { margin: 6px 0 0; padding: 0; border-top: 1px solid ##e2e2e2; }</style>
<section class="homeIntro" style="padding: 10px 0 4px;">
	<cfif len(homeIntroSettings.heading)><h1 class="homeIntroHeading topContent" style="font-size: 1.2em; margin: 6px 0 10px;">#application.blog.getHomeSeo().htmlText(homeIntroSettings.heading)#</h1></cfif>
	<cfif len(homeIntroBody)><div class="homeIntroText">#homeIntroBody#</div></cfif>
	<div class="bottomContent"></div>
</section>
</cfoutput>
</cfif>
