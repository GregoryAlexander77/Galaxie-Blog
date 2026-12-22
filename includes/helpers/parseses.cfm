<cfsetting enablecfoutputonly=true>
<cfprocessingdirective pageencoding="utf-8">
<!---
	Name         : parseses.cfm
	Author       : Raymond Camden/Gregory Alexander 
				 : Other edits by Gregory Alexander, check GitHub for more information.
	Purpose		 : Attempts to find SES info in URL and set URL vars
	Desc		 : This template gets the number of forward slashes in a year and determines what is being sent by the positions of the elements in the URL.

If there is one forward slash this assumes it is a category: /galaxie-blog-2025-roadmap
Tags are sent via the URL like so: tag/galaxie-blog-2025-roadmap
Author links are: postedby/Gregory_Alexander
 
Important note: the URL and param variables that are used in this function are set in three places, parseses.cfm, getMode.cfm, and in the getPost method in blog.cfc. I need to consolidate this logic in the future.
--->

<cfscript>
	/**
	 * Parses my SES format. A blog post uses /YYYY/MMMM/TITLE or /YYYY/MMMM/DDDD/TITLE
	 * 
	 */ 
	function parseMySES() {
		var urlVars=reReplaceNoCase(trim(cgi.path_info), '.+\.cfm/? *', '');
		// A page in another language (5.35): the address without its /fr prefix (Application.cfc languageRequest).
		if (structKeyExists(request, "galaxieLanguagePath")) {
			urlVars = request.galaxieLanguagePath;
		}
		var r = structNew();
		var theLen = listLen(urlVars,"/");

		/** Debugging
		writeOutput('urlVars:' & urlVars);
		writeOutput('theLen:' & theLen);
		 */ 

		/* Return an empty struct if there are no URL vars or the number of URL variables exceeds 4 */
		// theLen, not len(theLen) (2026-12-10): len() of the count is its number of digits, so an address with 5 or more parts was
		// read as a post and, matching nothing, showed the home page. Now it matches nothing, and index.cfm answers 404.
		if (len(urlVars) is 0 or urlvars is "/" or theLen GT 4) return r;

		// handles categories and pages
		if (theLen is 1) {
			urlVars = replace(urlVars, "/","");
			// See if the page exists
			if (application.blog.posts.pageExists(postAlias=urlVars)){
				r.pageName = urlVars;	
			} else {
				// We assume that it's a category
				r.categoryName = urlVars;
			}
			return r;
		}

		// handles tags
		if (theLen is 2 and urlVars contains "tag") {
			urlVars = replace(urlVars, "/tag/","");
			r.tagName = urlVars;	
			return r;
		}

		// handles users (aka posters, authors)
		if (theLen is 2 and urlVars contains "postedby") {
			urlVars = replace(urlVars, "/postedby/","");
			r.postedby = urlVars;	
			return r;
		}

		r.year = listFirst(urlVars,"/");
		if (theLen gte 2) r.month = listGetAt(urlVars,2,"/");
		if (theLen gte 3) r.day = listGetAt(urlVars,3,"/");
		if (theLen gte 4) r.title = listLast(urlVars, "/");
		return r;
	}
	// cfdump var="#parseMySES()#" label="ses"
	// Try to load my info from the URL ...
	sesInfo = parseMySES();
</cfscript> 

<!--- I don't have the right info, so we are outa here! --->
<cfif structIsEmpty(sesInfo)>
	<cfsetting enablecfoutputonly=false>
	<cfexit method="exitTag">
</cfif>

<cfset params = structNew()>
	
<!--- Handle pages --->
<cfif structKeyExists(sesInfo, "pageName")>
	<cfscript>
		params.byAlias = sesInfo.pageName;
		url.mode = 'page';
		url.alias = params.byAlias;
	</cfscript>
	
<!--- Handle a category --->
<cfelseif structKeyExists(sesInfo, "categoryName")>

	<cfscript>
		if (len(trim(sesInfo.categoryName)) and len(trim(sesInfo.categoryName)) lte 50) {
			// Set the URL mode, get the categoryId and save it.
			getCategory = application.blog.categories.getCategory(CategoryAlias=sesInfo.categoryName);
			if (arrayLen(getCategory) and len(getCategory[1]["CategoryId"])) {
				url.mode = "category";
				url.categoryId = getCategory[1]["CategoryId"];
			}
		}
	</cfscript>
			
<!--- We have a tag --->
<cfelseif structKeyExists(sesInfo, "tagName")>
	
	<!--- Set the URL mode, get the tagId and save it. --->
	<cfscript>
		getTag = application.blog.tags.getTag(TagAlias=sesInfo.tagName);
		if (arrayLen(getTag) and len(getTag[1]["TagId"])) {
			url.mode = "tag";
			url.tagId = getTag[1]["TagId"];
		}
	</cfscript>
	
<!--- We have a blog poster/user/author --->
<cfelseif structKeyExists(sesInfo, "postedby")>

	<cfscript>
		if (len(trim(sesInfo.postedby)) and len(trim(sesInfo.postedby)) lte 50) {
			// Set the mode and user name
			username = application.blog.users.getUserByName(sesInfo.postedby);
			if (len(username)) {
				url.mode = "postedby";
				URL.authorName = sesInfo.postedby;
				url.postedby = username;
			}
		}
	</cfscript>

<!--- By month --->
<cfelseif not structKeyExists(sesInfo, "title")>

	<cfscript>
		url.month = sesInfo.month;
		url.year = sesInfo.year;
		if (structKeyExists(sesInfo, "day")) {
			url.day = sesInfo.day;
			url.mode = "day";
		} else {
			url.mode = "month";
		}
	</cfscript>
	
<!--- This is a full blog entry --->
<cfelse>

	<!--- The blog checks, but lets be extra careful --->
	<cfif not isNumeric(sesInfo.year) or not isNumeric(sesInfo.month) or not (sesInfo.month gte 1 and sesInfo.month lte 12) or not len(trim(sesInfo.title))>
		<cfsetting enablecfoutputonly=false>
		<cfexit method="exitTag">
	</cfif>
	
	<cfscript>
		params.byMonth = sesInfo.month;
		params.byYear = sesInfo.year;
		if (structKeyExists(sesInfo,"day")) {
			params.byDay = sesInfo.day;
		}
		params.byAlias = sesInfo.title;
		url.mode = "alias";
		url.alias = params.byAlias;
	</cfscript>

</cfif>	
<!---<cfdump var="#URL#" label="url set in parseses">--->

<!--- Return vars --->
<cfset caller.params = params>

<cfsetting enablecfoutputonly=false>
<cfexit method="exitTag">