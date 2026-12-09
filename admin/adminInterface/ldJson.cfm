<cfsilent>
	<!---<cfdump var="#URL#">--->
		
	<!--- Get the post. The last argument should also show posts that are removed ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ). --->
	<cfscript>
		getPost = application.blog.posts.getPostByPostId(URL.optArgs,true,true);
		// cfdump var="#getPost#"
		// Get the content. This logic is unique to this temlate. Typically, I just use the contentVar
		if (len(getPost[1]["JsonLd"])) {
			contentVar = getPost[1]["JsonLd"];
		} else {
			// Render the LD JSON
			RendererObj = createObject("component", application.rendererComponentPath);
			// The true argument will prettify the code for the editor.
			contentVar = RendererObj.renderLdJson(getPost, false);
			// cfdump var="#jsonLd#"
		}
		// Set the editor name
		editorName = "postJsonLdEditor";
		// Set the name of the window. This is the window specified in the blogJsContent.cfm template that opens the window interface
		windowInterfaceName = "jsonLdWindow";
		// Set the name
		windowTitle = "Post JSON-LD";
		description = 'LD-JSON is used by the search engines to better understand the structure of your web page. Galaxie Blog automatically generates compressed LD-JSON for your blog postings. You may edit this LD Json here.';
		// Set the processing URL, typically a cfc
		postUrl = application.baseUrl & "/api/Settings.cfc?method=saveJsonLd&csrfToken=" & csrfToken;
		// What is the post function name?
		postFunctionName = "SaveJSONLd";
		// The server expects a code variable used to append the code to. This is the name of the argument that the server expects to digest the code.
		codeVarOnServer = "jsonLd";
		// Specify the arguments from the URL. There should be at least one argument that needs to be named. These are used to process data server-side and are typically arguments in the cfc (such as postId). If the URL variable is not used leave it blank
		urlOptArgsDataColumn = "postId";
		urlOtherArgsDataColumn = "";
		urlOtherArgs1DataColumn = "";
		editorHeight = "420";
	</cfscript>
</cfsilent>	
<!--- Include the template --->
<cfinclude template="codeMirrorEditor.cfm">