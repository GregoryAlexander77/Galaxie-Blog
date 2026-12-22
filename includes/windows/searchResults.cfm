<cfprocessingdirective pageencoding="utf-8">
<cfsilent>

<!---
	Name         : searchResults.cfm
	Author       : Gregory Alexander, logic from prior search.cfm template by Raymond Camden.
	Created      : December 4 2018
	Last Updated : 
	History      : Version 1 by Gregory Alexander
	Purpose		 : Provides search results.
--->

<cfscript>
	param name="URL.searchTerm" default="";
	param name="URL.category" default="";
	param name="URL.start" default="1";
	searchTerm = left(encodeForHTML(trim(URL.searchTerm)),255);
	cats = application.blog.categories.getCategories();
	// Create the params necessary for the getEntries cfc method.
	params = structNew();
	params.searchTerms = searchTerm;
	// The category is optional
	if (URL.category is not "") {
		params.byCat = URL.category;
	}
	params.startrow = URL.start;
	// Limit to 20 records (I want odd numbers due to the card grid)
	params.maxEntries = 21;
	// Only get released items
	params.releasedonly = true;
	if (len(searchTerm)) {
		// Get the posts
		// Original code: ( getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery) )
		// cfset results = application.blog.posts.getPost(params,false,false,false,false)
		cfinvoke(component=application.blog.posts, method="getPost", returnvariable="results") {
			cfinvokeargument(name="params", value=params);
			// Show all posts
			cfinvokeargument(name="showPages", value="true");
			cfinvokeargument(name="showBlogPosts", value="true");
			cfinvokeargument(name="showPendingPosts", value="false");
			cfinvokeargument(name="showRemovedPosts", value="false");
			cfinvokeargument(name="showJsonLd", value="true");
			cfinvokeargument(name="showPromoteAtTopOfQuery", value="false");
		}
		searched = true;
	} else {
		searched = false;
	}
	title = application.blog.t("search.results");
	// Instantiate the StringUtils cfc. We are going to remove the post data using the removeTag and getTextFromBody methods.
	StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
	// Also instantate the JSoup object. This will also be used to remove any HTML using the jsoupConvertHtmlToText method
	JSoupObj = createObject("component", application.jsoupComponentPath);
</cfscript>

</cfsilent>
<!---<cfdump var="#results#">--->
			
<script>
	$(document).ready(function() {
		
		<!--- create MultiSelect from select HTML element --->
        var categoryMultiselect = $("#category").kendoMultiSelect().data("kendoMultiSelect");
		
	});//..document.ready

</script>

<cfoutput>
<cfif searched>

#application.blog.t("search.resultCount", {count: arrayLen(results)})#
<div id="blogPost" class="widget k-content">

<cfif arrayLen(results)>
	<cfloop from="1" to="#arrayLen(results)#" index="i">
		<cfsilent>
		<!--- Set the values --->
		<cfscript>
			postId = results[i]["PostId"];
			title = results[i]["Title"];
			body = results[i]["Body"];
			// A members-only post (2026-11-19): the excerpt comes from its teaser for anyone who can't read it, and its title gets a lock.
			resultReadAccess = trim(results[i]["ReadAccess"] ?: "");
			// "Show only to" blocks (step 6): not in the excerpt for someone who can't see them.
			if (findNoCase("galaxieShowTo", body)) {
				body = createObject("component", application.rendererComponentPath).filterShowTo(body, structKeyExists(application, "members") ? application.members.searchAccess() : { all: false, members: false, groupIds: "" });
			}
			if (len(resultReadAccess) and not (structKeyExists(application, "members") and application.members.canReadPost(resultReadAccess))) {
				body = createObject("component", application.rendererComponentPath).getTeaserHtml(body, results[i]["MoreBody"] ?: "");
			}
			posted = results[i]["DatePosted"];
			// Remove the XML and google structured content from the post between the postData tag
			newBody = StringUtilsObj.removeTag(str=body, tag='postData');
			// Now, remove the html from result.
			newbody = reReplace(newBody, "<.*?>", "", "all");
			// Now use JSoup to get the wholeText with lines preserved.
			newBody = JsoupObj.jsoupConvertHtmlToText(newbody);
			// highlight search terms
			// Raymonds comment (the rest our mine): Before we "highlight" our matches in the body, we need to find the first match. We will create an except that begins 250 before and ends 250 after. This will give us slightly different sized excerpts, but between you, me, and the door, I think thats ok. It is also possible the match isn't in the entry but just the title.
			match = findNoCase(searchTerm, newbody);
			// If the search term is in the first 250 characters, set the match var to 1
			if (match lte 250) {
				match = 1;
			}
			// Set the end string. This will either be a 1 or something over 250
			end = match + len(searchTerm) + 500;
			// Is the body of the string greater than 500?
			if (len(newbody) gt 500) {
				if (match gt 1) {
					// The excerpt will be the occurance of the match minus 250 chars and the end of the string minus the match.
					excerpt = "..." & mid(newbody, match-250, end-match);
				} else {
					// Set the excerpt for strings less than 250 chars
					excerpt = left(newbody,end);
				}
				// Put an elipisis at the end of the string
				if (len(newbody) gt end) {
					excerpt = excerpt & "...";
				}
			} else {
				excerpt = newbody;
			}
			// For safety, now clean any html from the excerpt with lines preserved (using jSoups wholeText method)
			excerpt = JsoupObj.jsoupConvertHtmlToText(excerpt);
			// We switched to regular expressions to highlight our search terms. However, it is possible for someone to search
			// for a string that isn't a valid regex. So if we fail, we just don't bother highlighting. (RC)
			try {
				newtitle = reReplaceNoCase(title, "(#searchTerm#)", "<span class='k-primary'>\1</span>","all");
			} catch (any cfcatch) {
				// Set the title.
				newtitle = title;
			}
			excerpt = reReplaceNoCase(excerpt, "(#searchTerm#)", "<span class='k-primary'>\1</span>","all");
			if (len(resultReadAccess)) {
				newtitle = newtitle & ' <i class="fa-solid fa-lock" title="' & encodeForHtmlAttribute(application.blog.t('cards.forMembers')) & '" aria-label="' & encodeForHtmlAttribute(application.blog.t('cards.forMembers')) & '" style="font-size: .8em; opacity: .7;"></i>';
			}
		</cfscript>
		</cfsilent>
		
		<span id="blogContentContainer">
			
			<table align="center" width="100%" cellpadding="4" cellspacing="4" class="#iif(i MOD 2,DE('k-content'),DE('k-alt'))#">
				<tr>
					<td colspan="2">
						<h3 class="topContent">
							<a href="#application.blog.makeLink(postId)#" class="k-content">#newtitle#</a>
						</h3>
					</td>
				</tr>
				<tr>
					<td width="45px;">
						<p class="postDate">
							<!-- We are using Kendo's 'k-primary' class to render the primary accent color background. The primay color is set by the theme that is declared. -->
							<span class="month k-primary">#application.blog.formatPageMonth(posted)#</span>
							<span class="day k-alt">#day(posted)#</span>
						</p>
					</td>
					<td>
						<span id="postContent" style="padding-left: 25px">#excerpt#</span>
						<br/>
					</td>
				</tr>
			</table>

	<!--- End the div and create a new div for every record. --->
	<cfif i lt arrayLen(results)>
		</div><!-- <div id="blogPost" class="widget k-content"> -->

		<div id="blogPost" class="widget k-content">
	</cfif>

	</cfloop>
</cfif>
	
</cfif>
</cfoutput>