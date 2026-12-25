<cfsetting enablecfoutputonly=true>

<!--- This is designed to be extendable similiarly to the adminInterface.cfm template and takes several arguments: URL.previewId, URL.optArgs, URL.otherArgs, and URL.otherArgs1 --->
<!--- <cfdump var="#URL#" label="url"> --->

<!--- Send the postId in via the URL. --->
<cfscript>
	param name="URL.previewId" default="";
	param name="URL.optArgs" default="";
	param name="URL.otherArgs" default="";
	param name="URL.otherArgs1" default="";
	param name="URL.entityType" default="";
</cfscript>

<cfswitch expression="#URL.previewId#">
	<cfcase value="1">
		<!--- Instantiate the Render.cfc. This will be used to create video and map thumbnails --->
		<cfscript>
			RendererObj = createObject("component", application.rendererComponentPath);
			// Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )
			getPost = application.blog.posts.getPostByPostId(URL.optArgs,true,true);
			// cfdump var="#getPost#"
			// Get the current blog theme
			kendoTheme = application.blog.themes.getSelectedKendoTheme();
		</cfscript>

		<!--- The Edit Post window's hero and cover block (11-02), the same template postDetail.cfm shows first. --->
		<cfsetting enablecfoutputonly="false">
		<cfinclude template="adminInterface/heroCoverBlock.cfm">
		<cfsetting enablecfoutputonly="true">
	</cfcase>
	<cfcase value="2">
		<!--- A Page Collection's hero preview: the reload target of pageCollectionDetail.cfm's #pcHeroPreview-<id> div after any hero save
		(reloadPageCollectionHeroPreview). URL.optArgs is the pageCollectionId. The same template that window draws first. --->
		<cfscript>
			RendererObj = createObject("component", application.rendererComponentPath);
			pcPreviewId = val(URL.optArgs);
		</cfscript>
		<cfsetting enablecfoutputonly="false">
		<cfinclude template="adminInterface/pageCollectionHeroPreview.cfm">
		<cfsetting enablecfoutputonly="true">
	</cfcase>
	<cfcase value="3">
		<!--- The Hero editor's preview for a post with a map (2026-12-25), or with no picture, video or carousel (11-04): its scene, gradient, animation or
		cover, the same as enclosureImageEditor.cfm shows when it opens. Called by galaxieRefreshHeroEditorPreview() after the moving
		hero or the cover is saved. URL.optArgs is the postId. --->
		<cfscript>
			RendererObj = createObject("component", application.rendererComponentPath);
			// A post's, or a Page Collection's with entityType=pageCollection (2026-12-09, Heroes.cfc: the same row for both).
			getPost = application.blog.heroes.getHeroRows(application.blog.heroes.ownerFromRequest(URL));
		</cfscript>
		<!--- A map hero, as enclosureImageEditor.cfm shows it when it opens (2026-12-25, owner: after saving a journey "the preview did not
		show"). Without this, the editor showed only the cover, or nothing for a journey without pictures. --->
		<cfif arrayLen(getPost) and val(getPost[1]["EnclosureMapId"] ?: 0) gt 0 and application.blog.getHeroes().getHero(getPost[1]).kind eq "map">
			<cfoutput>#RendererObj.renderMapPreview(getPost[1]["EnclosureMapId"])#</cfoutput>
		<cfelseif arrayLen(getPost)>
			<cfoutput>#RendererObj.renderHeroEditorFallback(getPost)#</cfoutput>
		</cfif>
	</cfcase>
	<cfcase value="6">
		<!--- The Hero window's Hero text row (11-05): the heading and its window. URL.optArgs is the postId (or a collection's id, with
		entityType=pageCollection). --->
		<cfset getPost = application.blog.heroes.getHeroRows(application.blog.heroes.ownerFromRequest(URL))>
		<cfif arrayLen(getPost)>
			<cfsetting enablecfoutputonly="false">
			<cfinclude template="adminInterface/heroTextLine.cfm">
			<cfsetting enablecfoutputonly="true">
		</cfif>
	</cfcase>
	<cfcase value="5">
		<!--- The Hero window's line under the preview (11-04): what the hero is, and the cover. URL.optArgs is the postId (or a
		collection's id, with entityType=pageCollection). --->
		<cfset getPost = application.blog.heroes.getHeroRows(application.blog.heroes.ownerFromRequest(URL))>
		<cfif arrayLen(getPost)>
			<cfsetting enablecfoutputonly="false">
			<cfinclude template="adminInterface/heroStatusLine.cfm">
			<cfsetting enablecfoutputonly="true">
		</cfif>
	</cfcase>
	<cfcase value="4">
		<!--- The post's cover picture, as JSON (11-04): the Moving hero wizard's cover step reads it again after the cover window saves.
		URL.optArgs is the postId. --->
		<cfscript>
			getPost = application.blog.heroes.getHeroRows(application.blog.heroes.ownerFromRequest(URL));
			cfcontent(type="application/json", reset="true");
		</cfscript>
		<cfoutput>#serializeJSON({ "coverUrl": arrayLen(getPost) ? (getPost[1]["HeroCoverImageUrl"] ?: "") : "" })#</cfoutput>
	</cfcase>
</cfswitch>