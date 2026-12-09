<cfsetting enablecfoutputonly="false" showdebugoutput="false">
<!---
	Live updates for comments (2026-11-07): after api/pulse.cfm says a post's comments changed, a page showing them asks
	here for the fresh list (assets/js/galaxieLiveComments.js). The same markup as the page itself (includes/templates/content/
	postComments.cfm): approved comments only. Not a page view, so nothing is logged.

	?postId=14              -> { "success": true, "postId": 14, "count": 3, "ids": [12, 13, 15], "html": "<table ...>" }
	?part=recentComments    -> { "success": true, "html": "..." }  (the Recent Comments pod's list)
--->
<cfset liveAnswer = { "success": false }>
<cftry>
	<!--- The same in-memory ban check pages use. --->
	<cfif application.blog.visitors.isVisitorBanned(ipAddress = application.blog.getIpAddress(), httpUserAgent = CGI.Http_User_Agent)>
		<cfscript>
			cfheader(statuscode="403");
			cfcontent(reset="true", type="application/json; charset=utf-8");
		</cfscript><cfoutput>{"success":false}</cfoutput><cfabort>
	</cfif>
	<cfscript>
		if (not application.blog.visitors.getLiveUpdates().on) {
			throw(message="Live updates are off.");
		}
	</cfscript>
	<cfif (URL.part ?: "") eq "recentComments">
		<!--- What the pod's template gets from the page (pods/index.cfm): the side bar's kind and the theme's look, sent back by the page. --->
		<cfscript>
			sideBarType = (URL.sideBar ?: "") eq "panel" ? "panel" : "div";
			modernTheme = (URL.modern ?: "") eq "1";
			darkTheme = (URL.dark ?: "") eq "1";
			scriptTypeString = application.blog.getScriptTypeString();
		</cfscript>
		<cfsavecontent variable="liveHtml"><cfoutput><cfinclude template="../includes/templates/content/pods/recentcomments.cfm"></cfoutput></cfsavecontent>
		<cfset liveAnswer = { "success": true, "html": trim(liveHtml) }>
	<cfelseif isValid("integer", URL.postId ?: "") and URL.postId gt 0>
		<cfscript>
			postId = int(URL.postId);
			// Released, not removed: getPostByPostId(postId, showPendingPosts, showRemovedPosts).
			livePost = application.blog.posts.getPostByPostId(postId, false, false);
		</cfscript>
		<!--- A members-only post (2026-11-19): its comments only for someone who can read it. --->
		<cfif arrayLen(livePost) and (not len(trim(livePost[1]["ReadAccess"] ?: "")) or (structKeyExists(application, "members") and application.members.canReadPost(livePost[1]["ReadAccess"])))>
			<cfscript>
				allowComment = not structKeyExists(livePost[1], "AllowComment") or livePost[1]["AllowComment"] eq true;
				postLink = application.blog.makeLink(postId);
				if (application.serverRewriteRuleInPlace) {
					postLink = replaceNoCase(postLink, "/index.cfm", "");
				}
			</cfscript>
			<cfsavecontent variable="liveHtml"><cfoutput><cfinclude template="../includes/templates/content/postComments.cfm"></cfoutput></cfsavecontent>
			<cfscript>
				liveIds = [];
				for (liveComment in comments ?: []) {
					arrayAppend(liveIds, liveComment["CommentId"]);
				}
				liveAnswer = { "success": true, "postId": postId, "count": arrayLen(liveIds), "ids": liveIds, "html": trim(liveHtml) };
			</cfscript>
		</cfif>
	</cfif>
	<cfcatch type="any">
		<cfset liveAnswer = { "success": false }>
	</cfcatch>
</cftry>
<cfscript>
	cfheader(name="Cache-Control", value="no-store");
	cfcontent(reset="true", type="application/json; charset=utf-8");
</cfscript><cfoutput>#serializeJSON(liveAnswer)#</cfoutput>
