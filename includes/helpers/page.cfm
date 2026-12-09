<!---******************************************************************************************************
		Page Mode
******************************************************************************************************--->

<!--- 
Get the page mode which depends upon what the page is rendering. The page mode on the index.cfm page is 'blog', when the user is reading a post, the pageMode is post, etc.
Important note: the URL and param variables that are used in this function are set in three places, parseses.cfm, getMode.cfm, and in the getPost method in blog.cfc. I need to consolidate this logic in the future.
--->
<cfscript>
	public string function getPageMode() output="false" hint="Determines what the page is rendering." {
		if (pageTypeId eq 9 and isDefined("postId")) {
			// The postId is defined when using an external page
			pageMode = "post";
		} else if (not isDefined("URL.mode")) {
			pageMode = "blog";
		} else {
			switch (URL.mode) {
				// Note: when in post mode- we will create a new strucuture and get the data to display a single post. This applies to the next 3 blocks.
				case "page":
					pageMode = "post";
					break;
				case "alias":
					pageMode = "post";
					break;
				case "entry":
					pageMode = "post";
					break;
				// Cat is depracated
				case "cat":
					pageMode = "category";
					break;
				// Category replaces cat
				case "category":
					pageMode = "category";
					break;
				case "postedBy":
					pageMode = "postedBy";
					break;
				case "month":
					pageMode = "month";
					break;
				case "day":
					pageMode = "month";
					break;
				default:
					pageMode = "blog";
					break;
			}
		}
		// Return the pageMode value
		return pageMode;
	}

	// Determine if the post is a page. This uses URL variables, if available, to make this determination.
	public boolean function isPageMode() output="false" hint="Determine if the post is a page. This uses URL variables, if available, to make this determination." {
		// Preset the var
		isPage = false;
		// Reset it if the isPage URL var is set
		if (structKeyExists(URL, "isPage")) {
			if (URL.isPage) {
				isPage = true;
			}
		}
		return isPage;
	}

	// ******************************************************************************************************
	// 		Cache
	// ******************************************************************************************************
	// Builds a theme- and device-aware cache key, e.g. buildCacheKey("font", themeId) -> "fontThemeId=3Mobile".
	// Centralizes the mobile-suffix logic that was previously duplicated at each cache-key call site in index.cfm.
	public string function buildCacheKey(required string prefix hint="Cache key prefix, e.g. 'font', 'topMenu', 'footer'.", required string themeId hint="The current theme id.") output="false" hint="Builds a cache key of the form {prefix}ThemeId={themeId}[Mobile]." {
		return arguments.prefix & "ThemeId=" & arguments.themeId & (session.isMobile ? "Mobile" : "");
	}

	// Applies the "XML keyword overrides a database-derived fallback" pattern used throughout coreLogic.cfm's
	// video-metadata and SEO meta-tag sections. If keywordName is embedded in the post header XML, its value wins;
	// otherwise the caller-supplied fallback (already computed by the caller) is used.
	public string function getXmlOverride(required string xmlKeywords, required string postHeader, required string keywordName, string fallback="") output="false" hint="Returns the XML-embedded keyword value if present, otherwise the supplied fallback." {
		if (findNoCase(arguments.keywordName, arguments.xmlKeywords) gt 0) {
			return application.blog.posts.getXmlKeywordValue(arguments.postHeader, arguments.keywordName);
		}
		return arguments.fallback;
	}

	// ******************************************************************************************************
	// 		Templates
	// ******************************************************************************************************
	remote function getTemplatePathByPageName(required any pageName hint="What is the page name?") hint="Function to determine what page template that we should process." {
		switch (pageName) {
			case "login":
				templatePath = "/includes/templates/login.cfm";
				break;
			case "admin":
				templatePath = "/includes/templates/admin/index.cfm";
				break;
		}
		return templatePath;
	}

	// ******************************************************************************************************
	// 		Footer Scripts
	// ******************************************************************************************************
	remote function getTailEndScriptByPageName(required any pageName hint="What is the page name?") hint="Function to determine what script we are going to invoke at the very end of the page." {
		// Preset out return value.
		param name="tailEndScript" default="";
		// Get the tail end script that we want to invoke.
		switch (pageName) {
			// cfcase value="admin"
			// 	cfset tailEndScript = "createAdminInterfaceWindow(1, 'recentComments');"
			// cfcase
		}
		// Return it
		return tailEndScript;
	}

	// ******************************************************************************************************
	// 		Structured data functions
	// ******************************************************************************************************
	function removeMainEntityOfPageFromPostContent(required any postContent hint="Supply the post content.") required="yes" hint="Removes the mainEntityOfPage block from the ld json string. This is used when the blog owner (like me) hardcodes ld json, but needs to remove the mainEntityOfPage block of code when the blog is showing multipe posts (ie the homepage of the blog) as we can't have two different main identities." {
		// Set the strings that we're searching for.
		mainEntityStartString = '"mainEntityOfPage": {';
		mainEntityEndString = "},";
		// Find the start and end position of the mainEntityOfPage block.
		startPos = findNoCase(mainEntityStartString, arguments.postContent);
		endPos = findNoCase(mainEntityEndString, arguments.postContent);
		// And determine the count
		mainEntityValueCount = endPos - startPos;
		// Get the value in the string.
		mainEntityStringValue = mid(arguments.postContent, startPos, mainEntityValueCount+len(mainEntityEndString));
		// Remove the mainEntityOfPage code block from the string
		newJsonLdString = replaceNoCase(arguments.postContent, mainEntityStringValue, '');
		// Return it.
		return newJsonLdString;
	}

	// ******************************************************************************************************
	// 		Web Paths
	// ******************************************************************************************************
	// Helper function to get the base URL. This was found at https://blog.pengoworks.com/index.cfm/2008/5/8/Getting-the-URLweb-folder-path-in-ColdFusion
	public string function getWebPath(any url="" hint="Defaults to the current path_info", any ext="\.(cfml?.*|html?.*|[^.]+)" hint="Define the regex to find the extension. The default will work in most cases, unless you have really funky urls like: /folder/file.cfm/extra.path/info") output="false" hint="Gets the absolute path to the current web folder." {
		// // trim the path to be safe //
		var sPath = trim(arguments.url);
		// The current page's path. BoxLang's page context has no getRequestURI (2026-10-31); there it comes from the CGI scope.
		if (not len(sPath)) {
			try {
				sPath = getPageContext().getRequest().getRequestURI();
			} catch (any cfcatch) {
				sPath = cgi.script_name & cgi.path_info;
			}
		}
		// // find the where the filename starts (should be the last wherever the last period (".") is) //
		var sEndDir = reFind("/[^/]+#arguments.ext#$", sPath);
		return left(sPath, sEndDir);
	}

</cfscript>
