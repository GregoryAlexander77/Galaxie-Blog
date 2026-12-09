<cfsilent>
	<!---<cfdump var="#URL#">--->
		
	<!--- Get the post. The last argument should also show posts that are removed ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ). --->
	<cfscript>
		getPost = application.blog.posts.getPostByPostId(URL.optArgs,true,true);
		// cfdump var="#getPost#"
		// Get the content
		contentVar = getPost[1]["CSS"];
		// Set the editor name
		editorName = "postCssEditor";
		// Set the name of the window. This is the window specified in the blogJsContent.cfm template that opens the window interface
		windowInterfaceName = "postCssWindow";
		// Set the name
		windowTitle = "Post CSS";
		description = 'You may apply custom CSS to a particular post that will over-ride ColdFusion#chr(39)#s built in Global Script Protection. Do not include the opending and ending style tag, the blog will do this for you. If you choose to create your own CSS, make sure that the CSS is not impacting other blog posts on the blog landing page. You may also want to <a href="https://jigsaw.w3.org/css-validator/validator">validate</a> your CSS.';
		// Set the processing URL, typically a cfc
		postUrl = application.baseUrl & "/api/Posts.cfc?method=savePostCss&csrfToken=" & csrfToken;
		// What is the post function name?
		postFunctionName = "PostCss";
		// The server expects a code variable used to append the code to. This is the name of the argument that the server expects to digest the code.
		codeVarOnServer = "postCss";
		// Specify the arguments from the URL. There should be at least one argument that needs to be named. These are used to process data server-side and are typically arguments in the cfc (such as postId). If the URL variable is not used leave it blank
		urlOptArgsDataColumn = "postId";
		urlOtherArgsDataColumn = "";
		urlOtherArgs1DataColumn = "";
		editorHeight = "420";
	</cfscript>
</cfsilent>		
<cfinclude template="codeMirrorEditor.cfm">