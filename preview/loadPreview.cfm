<cfsetting enablecfoutputonly=true>
<cfprocessingdirective pageencoding="utf-8">

<!--- This is designed to be extendable similiarly to the adminInterface.cfm template and takes several arguments: URL.previewId, URL.optArgs, URL.otherArgs, and URL.otherArgs1 --->
<!--- <cfdump var="#URL#" label="url"> --->

<!--- Send the postId in via the URL. --->
<cfscript>
	param name="URL.previewId" default="";
	param name="URL.optArgs" default="";
	param name="URL.otherArgs" default="";
	param name="URL.otherArgs1" default="";
</cfscript>

<cfswitch expression="#URL.previewId#">
	<cfcase value="1">
		<!--- Instantiate the Render.cfc. This will be used to create video and map thumbnails --->
		<cfscript>
			RendererObj = createObject("component", application.rendererComponentPath);
			// Get the post. The last argument should also show posts that are removed.
			getPost = application.blog.posts.getPostByPostId(URL.optArgs,true);
			// cfdump var="#getPost#"
			// Get the current blog theme
			kendoTheme = application.blog.themes.getSelectedKendoTheme();
			// Render the thumnbail HTML. Pass in the getPost obj and if you want to render the thumbnail
			thumbnailHtml = RendererObj.renderMediaPreview(kendoTheme, getPost, true);
		</cfscript>

		<cfoutput>#thumbnailHtml#</cfoutput>
	</cfcase>
	<cfcase value="2">
		<cfoutput></cfoutput>
	</cfcase>
</cfswitch>