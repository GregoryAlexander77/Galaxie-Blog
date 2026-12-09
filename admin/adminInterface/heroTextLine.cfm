<!--- The Hero window's Hero text row, at the top (11-05, owner: the same as the gradient and animation windows). The post's heading
and the button that opens the window it is set in: the Hero text window, or for a moving hero the Moving hero window, whose heading
is the moving hero's own. Included by enclosureImageEditor.cfm, and by admin/loadPreview.cfm (previewId=6) when the Hero text or
the moving hero is saved. Needs getPost (getPostByPostId). --->
<cfsilent>
<cfscript>
	htPost = getPost[1];
	// A post's or a Page Collection's (2026-12-09: Heroes.cfc rows carry OwnerType and OwnerId).
	htOwner = application.blog.heroes.getOwner(htPost["OwnerType"] ?: "post", htPost["OwnerId"] ?: htPost["PostId"]);
	htPostId = htOwner.id;
	htMoving = application.blog.heroes.getOwnerHeroParallax(htOwner);
	if (htMoving.active) {
		htText = htMoving.heading;
		htWindow = 119;
	} else {
		htText = structKeyExists(htPost, "HeroOverlayText") and not isNull(htPost["HeroOverlayText"]) ? trim(toString(htPost["HeroOverlayText"])) : "";
		htWindow = 109;
	}
</cfscript>
</cfsilent>
<cfoutput>
Hero text:
<!--- heroTextRowButton: the ribbon's H and Format > Hero text click this button, so all three open the same window (11-06). --->
<button type="button" id="heroTextRowButton" class="k-button normalFontWeight" style="margin-left: 8px;" onclick="createAdminInterfaceWindow(#htWindow#, #htPostId#<cfif htMoving.active>, 'heading'</cfif>);"><i class="fontAwesomeIcon fas fa-heading" style="margin-right: 4px;"></i> Hero text...</button>
<span style="margin-left: 8px; display: inline-block; max-width: 60%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; vertical-align: middle;" title="#encodeForHtmlAttribute(htText)#">#len(htText) ? encodeForHtml(htText) : "None"#</span>
<cfif htMoving.active><span class="k-form-hint" style="display: block;">The moving hero's heading, set in its Moving hero window.</span></cfif>
</cfoutput>
