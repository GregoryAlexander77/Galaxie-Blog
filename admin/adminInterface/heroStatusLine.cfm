<!--- The Hero window's one line under the preview (11-04, owner: the window had "a lot of stuff at the bottom" that the wizards and
windows made confusing): what the post's hero is, and its cover, with the cover's window as a link. Included by
enclosureImageEditor.cfm, and by admin/loadPreview.cfm (previewId=5) when galaxieRefreshHeroEditorPreview() redraws it after a save.
Needs getPost (getPostByPostId). --->
<cfsilent>
<!--- From Hero.cfc (2026-11-06, the hero pipeline): the same answer as the Edit Post row, the cards and sharing. --->
<cfscript>
	hsHero = application.blog.getHeroes().getAdminHero(getPost[1]);
	// A post's or a Page Collection's (2026-12-09): the windows opened from here get the collection through entityType.
	hsPostId = val(getPost[1]["OwnerId"] ?: getPost[1]["PostId"]);
	hsNoun = (getPost[1]["OwnerType"] ?: "post") eq "pageCollection" ? "collection" : "post";
	hsLink = function (text) { return ' <a href="javascript:createAdminInterfaceWindow(80, ' & hsPostId & ');">' & text & '</a>'; };
	hsHeroText = hsHero.kind eq "none" ? "none yet. Use the buttons above to add one" : hsHero.sentence;
	if (hsHero.cover.unused) {
		hsCover = hsHero.cover.state & "." & hsLink("Cover");
	} else if (len(hsHero.coverUrl)) {
		hsCover = "set." & hsLink("Change the cover");
	} else if (hsHero.cover.state eq "the hero picture") {
		hsCover = "the hero picture, so no cover is needed";
	} else if (hsHero.cover.state eq "none" and hsHero.cardShowsMedia) {
		hsCover = "none yet, so sharing has no picture (cards show the " & hsHero.mediaKind & ")." & hsLink("Add a cover");
	} else if (hsHero.cover.state eq "none") {
		hsCover = "none yet, so cards and sharing have no picture." & hsLink("Add a cover");
	} else {
		hsCover = hsHero.cover.state & ", for sharing." & hsLink("Use a different cover");
	}
	// A video typed into the post's header (older posts) shows on the post page instead of any hero saved here (owner, 11-06: warn, never
	// edit the header without asking). Post Header is window 42.
	hsHeaderVideo = hsHero.headerVideo and hsNoun eq "post" ? ' <b>A video is typed into the post''s <a href="javascript:createAdminInterfaceWindow(42, ' & hsPostId & ');">Post Header</a>, so the post page shows that video instead of a hero added here.</b> Take it out of the header to use this window''s hero.' : '';
</cfscript>
</cfsilent>
<cfoutput><span id="heroStatusLine">Hero: #encodeForHtml(hsHeroText)#. Cover: #hsCover##hsHeaderVideo#</span></cfoutput>
