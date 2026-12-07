<cfcomponent displayName="ReactionsProxy" output="false" hint="The browser's calls for comment reactions and My reactions (2026-12-07, owner): Liked by names on comments, the member's own list of likes in My account, and the Blog Options switch. Kept out of ProxyController.cfc so this change ships on its own. The work is in CommentReactions.cfc. Every method declares every argument the pages send (Adobe ColdFusion refuses a remote call with an undeclared one), and answers a struct on Lucee and serialized JSON on Adobe ColdFusion, like ProxyController.">

	<cffunction name="getCommentReactions" access="remote" returnformat="json" output="false"
			hint="Every comment of a post that has reactions: { commentId: { up, down, mine, names, namedUp } }, and me: { signedIn, member, named } - whether a like from this visitor shows their name (for the notice by the buttons). Asked once per post after the page loads (the comment html is cached).">
		<cfargument name="postId" required="false" default="0">
		<cfset var response = {}>
		<cfset var reactions = "">
		<cfset var member = {}>
		<cftry>
			<cfif isNumeric(arguments.postId)>
				<cfset reactions = createObject("component", "CommentReactions").init()>
				<cfset response = reactions.getForPost(val(arguments.postId), visitorId())>
				<cfset member = currentMember()>
				<!--- member (2026-12-07): a signed-in member, who has My account; the blog's author signed in to the admin site is signedIn but not a member. --->
				<cfset response["me"] = { "signedIn": not structIsEmpty(member) or val(adminUserId()) gt 0, "member": not structIsEmpty(member), "named": false, "namesOn": reactions.namesOn() }>
				<cfif reactions.namesOn()>
					<cfif not structIsEmpty(member)>
						<cfset response["me"]["named"] = len(trim(member.name ?: "")) gt 0 and reactions.getShowName(member.memberId)>
					<cfelseif adminUserId() gt 0>
						<cfset response["me"]["named"] = true>
					</cfif>
				</cfif>
			</cfif>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="ReactionsProxy.getCommentReactions: #cfcatch.message#">
				<cfset response = {}>
			</cfcatch>
		</cftry>
		<cfheader name="Cache-Control" value="no-store">
		<cfreturn answer(response)>
	</cffunction>

	<cffunction name="saveCommentReaction" access="remote" returnformat="json" output="false"
			hint="A visitor's thumbs up (vote=1) or down (vote=-1) on a comment; the same again takes it back. POST only; the visitor comes from the gauid cookie, and the signed-in member (or the blog's author) is kept with it for Liked by. { success, up, down, mine, names, namedUp }.">
		<cfargument name="commentId" required="false" default="0">
		<cfargument name="vote" required="false" default="0">
		<cfargument name="postId" required="false" default="0">
		<cfset var response = { "success": false, "up": 0, "down": 0, "mine": 0 }>
		<cfset var visitor = visitorId()>
		<cfset var member = {}>
		<cfset var reactions = "">
		<cfset var all = {}>
		<cftry>
			<cfif cgi.request_method eq "POST" and len(visitor) and isNumeric(arguments.commentId) and listFind("1,-1", arguments.vote)>
				<cfset member = currentMember()>
				<cfset reactions = createObject("component", "CommentReactions").init()>
				<cfset response = reactions.vote(val(arguments.commentId), val(visitor), val(arguments.vote),
					structIsEmpty(member) ? 0 : val(member.memberId), structIsEmpty(member) ? adminUserId() : 0)>
				<!--- The names again, so the line under the comment changes at once. --->
				<cfif response.success and isNumeric(arguments.postId) and val(arguments.postId) gt 0>
					<cfset all = reactions.getForPost(val(arguments.postId), visitor)>
					<cfif structKeyExists(all, toString(int(arguments.commentId)))>
						<cfset response["names"] = all[toString(int(arguments.commentId))].names>
						<cfset response["namedUp"] = all[toString(int(arguments.commentId))].namedUp>
					<cfelse>
						<cfset response["names"] = []>
						<cfset response["namedUp"] = 0>
					</cfif>
				</cfif>
			</cfif>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="ReactionsProxy.saveCommentReaction: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfreturn answer(response)>
	</cffunction>

	<cffunction name="memberReactions" access="remote" returnformat="json" output="false"
			hint="My account > My reactions: { success, comments, posts, showName, namesOn } for the signed-in member. POST with the member's csrf.">
		<cfargument name="csrf" required="false" default="">
		<cfset var response = { "success": false }>
		<cfset var member = {}>
		<cftry>
			<cfif cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf)>
				<cfset member = application.members.getCurrentMember()>
				<cfif not structIsEmpty(member)>
					<cfset response = createObject("component", "CommentReactions").init().getForMember(val(member.memberId), visitorId())>
					<cfset response["success"] = true>
				</cfif>
			</cfif>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="ReactionsProxy.memberReactions: #cfcatch.message#">
				<cfset response = { "success": false }>
			</cfcatch>
		</cftry>
		<cfheader name="Cache-Control" value="no-store">
		<cfreturn answer(response)>
	</cffunction>

	<cffunction name="memberRemoveReaction" access="remote" returnformat="json" output="false"
			hint="My reactions: the signed-in member takes back a like. kind = comment or post. { success }.">
		<cfargument name="csrf" required="false" default="">
		<cfargument name="kind" required="false" default="">
		<cfargument name="id" required="false" default="0">
		<cfset var response = { "success": false }>
		<cfset var member = {}>
		<cftry>
			<cfif cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf)
				and listFind("comment,post", arguments.kind) and isNumeric(arguments.id)>
				<cfset member = application.members.getCurrentMember()>
				<cfif not structIsEmpty(member)>
					<cfset response["success"] = createObject("component", "CommentReactions").init().removeForMember(val(member.memberId), visitorId(), arguments.kind, val(arguments.id))>
				</cfif>
			</cfif>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="ReactionsProxy.memberRemoveReaction: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfreturn answer(response)>
	</cffunction>

	<cffunction name="memberSetLikeName" access="remote" returnformat="json" output="false"
			hint="My reactions: whether the signed-in member's name shows on the comments they like (show = 1 or 0). Changes their past likes too. { success, showName }.">
		<cfargument name="csrf" required="false" default="">
		<cfargument name="show" required="false" default="">
		<cfset var response = { "success": false }>
		<cfset var member = {}>
		<cfset var reactions = "">
		<cftry>
			<cfif cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf) and listFind("0,1", arguments.show)>
				<cfset member = application.members.getCurrentMember()>
				<cfif not structIsEmpty(member)>
					<cfset reactions = createObject("component", "CommentReactions").init()>
					<cfset reactions.setShowName(val(member.memberId), arguments.show eq "1")>
					<cfset response = { "success": true, "showName": reactions.getShowName(val(member.memberId)) }>
				</cfif>
			</cfif>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="ReactionsProxy.memberSetLikeName: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfreturn answer(response)>
	</cffunction>

	<cffunction name="saveCommentLikeNames" access="remote" returnformat="json" output="false"
			hint="Blog Options > Member Accounts: show names on comment likes (on = 1 or 0). Saved when Blog Options is saved; an administrator who can edit the blog options only. { success }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="on" required="false" default="">
		<cfset var response = { "success": false }>
		<cftry>
			<cfif cgi.request_method eq "POST" and listFind("0,1", arguments.on) and len(trim(arguments.csrfToken)) and CSRFVerifyToken(trim(arguments.csrfToken), "admin")
				and application.Udf.isLoggedIn() and structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditServerSetting")>
				<cfset createObject("component", "CommentReactions").init().setNamesOn(arguments.on eq "1")>
				<cfset response["success"] = true>
			</cfif>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="ReactionsProxy.saveCommentLikeNames: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfreturn answer(response)>
	</cffunction>

	<!--- The visitor: the gauid cookie that visitor tracking sets (as ProxyController getReactionVisitorId), never anything in the page. --->
	<cffunction name="visitorId" access="private" returntype="string" output="false">
		<cfif structKeyExists(cookie, "gauid") and isNumeric(cookie.gauid) and cookie.gauid gt 0 and cookie.gauid lt 2147483647>
			<cfif queryExecute("SELECT AnonymousUserId FROM AnonymousUser WHERE AnonymousUserId = :id", { id = { value = int(cookie.gauid), cfsqltype = "cf_sql_integer" } }).recordCount>
				<cfreturn toString(int(cookie.gauid))>
			</cfif>
		</cfif>
		<cfreturn "">
	</cffunction>

	<cffunction name="currentMember" access="private" returntype="struct" output="false">
		<cftry>
			<cfif structKeyExists(application, "members")>
				<cfreturn application.members.getCurrentMember()>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfreturn {}>
	</cffunction>

	<!--- The blog's author or administrator, when signed in to the admin site in this browser: 0 otherwise. --->
	<cffunction name="adminUserId" access="private" returntype="numeric" output="false">
		<cftry>
			<cfif application.Udf.isLoggedIn() and structKeyExists(session, "userId") and isNumeric(session.userId)>
				<cfreturn int(session.userId)>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfreturn 0>
	</cffunction>

	<cffunction name="answer" access="private" returntype="any" output="false">
		<cfargument name="response" type="struct" required="true">
		<cfif application.serverProduct eq 'Lucee'><cfreturn arguments.response><cfelse><cfreturn serializeJSON(arguments.response)></cfif>
	</cffunction>

</cfcomponent>
