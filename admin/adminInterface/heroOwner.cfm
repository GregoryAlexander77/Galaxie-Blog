<!--- Whose hero a hero window edits (2026-12-09, owner: every hero editor works like the post's, through one pipeline). Included at the
top of the Hero window (13) and the windows it opens: Hero text (109), Hero style (120), Choose Animation (79), Insert/Edit Gradient
(77), Hero Cover Image (80 and 81) and Moving hero (119), and by admin/loadPreview.cfm. A post's windows are opened with its id in
optArgs; a Page Collection's with otherArgs or entityType 'pageCollection' as well (window.currentEnclosureEntityType).
Sets:
	heroOwner          { type (post or pageCollection), id, noun (post or collection), idName (postId or pageCollectionId), entity,
	                     movingHeroPrefix, features } - models/services/Heroes.cfc getOwner.
	heroOwnerJsArg     the owner for a jQuery.ajax data object, eg. postId: 12 or pageCollectionId: 3.
	heroOwnerUrlArg    the same for an address, eg. &postId=12 or &pageCollectionId=3.
	heroOwnerIsPost    true for a post or page.
	heroRows           the owner's row in an array, as getPostByPostId returns it (Heroes.cfc getHeroRows). --->
<cfsilent>
<cfscript>
	heroOwner = application.blog.heroes.ownerFromRequest(URL);
	heroOwnerIsPost = heroOwner.type eq "post";
	heroOwnerJsArg = heroOwner.idName & ": " & heroOwner.id;
	heroOwnerUrlArg = "&" & heroOwner.idName & "=" & heroOwner.id;
	heroRows = application.blog.heroes.getHeroRows(heroOwner);
</cfscript>
</cfsilent>
