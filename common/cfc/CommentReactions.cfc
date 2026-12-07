<cfcomponent displayName="CommentReactions" output="false" hint="Comment reactions (2026-11-16, owner; planned 10-22): a thumbs up or down on each comment and reply, with counts. One per visitor (the visitor-tracking gauid cookie, as for post reactions - ProxyController getReactionVisitorId); the same choice again takes it back, the other one switches it. Kept in CommentRating, made the first time it's needed. The comment html is cached and shared by every visitor, so the counts and the visitor's own choice are fetched after the page loads, one request per post (common/js/galaxieCommentReactions.js). Liked by (2026-12-07, owner): a like made while signed in as a member (or as the blog's author) keeps who made it (MemberRef, UserRef), and the comment shows their name, 'Liked by Ann, Bob and 3 others'. Only names people already show on the site: a member's own name, unless they turned it off in My account (MemberLikeName); a like made while not signed in has no name and counts as one of the others. The blog owner can turn the names off in Blog Options > Member Accounts (setting commentLikeNames). Thumbs down never shows a name. My reactions in My account lists a member's likes, with Remove (getForMember, removeForMember).">

	<cffunction name="init" access="public" returntype="any" output="false">
		<cfreturn this>
	</cffunction>

	<cffunction name="getForPost" access="public" returntype="struct" output="false"
			hint="Every reacted-to comment of a post: { commentId: { up, down, mine, names, namedUp } }, mine = 1, -1 or 0. names are the people whose names show (at most 25, oldest like first), namedUp the likes they account for: the rest of up are 'others'. Comments nobody reacted to are left out (they show 0).">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="visitorId" type="string" required="false" default="">
		<cfset var result = {}>
		<cfset var rows = "">
		<cfset var key = "">
		<cfset var name = "">
		<cfset var who = "">
		<cfset var seen = {}>
		<cfset ensureTable()>
		<cfset rows = queryExecute("SELECT r.CommentRef, SUM(CASE WHEN r.Vote > 0 THEN 1 ELSE 0 END) AS Up, SUM(CASE WHEN r.Vote < 0 THEN 1 ELSE 0 END) AS Down
			FROM CommentRating r JOIN Comment c ON c.CommentId = r.CommentRef
			WHERE r.BlogRef = :blogId AND c.PostRef = :postId
			GROUP BY r.CommentRef",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } })>
		<cfloop query="rows">
			<cfset result[toString(rows.CommentRef)] = { "up": val(rows.Up), "down": val(rows.Down), "mine": 0, "names": [], "namedUp": 0 }>
		</cfloop>
		<cfif isNumeric(arguments.visitorId)>
			<cfset rows = queryExecute("SELECT r.CommentRef, r.Vote FROM CommentRating r JOIN Comment c ON c.CommentId = r.CommentRef
				WHERE r.BlogRef = :blogId AND c.PostRef = :postId AND r.AnonymousUserRef = :visitor",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
				  visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" } })>
			<cfloop query="rows">
				<cfset key = toString(rows.CommentRef)>
				<cfif structKeyExists(result, key)><cfset result[key].mine = rows.Vote gt 0 ? 1 : -1></cfif>
			</cfloop>
		</cfif>
		<!--- Liked by: the names, when the owner has them on. A member who turned their name off, or was blocked or deleted, has none. --->
		<cfif namesOn() and not structIsEmpty(result)>
			<cfset rows = queryExecute("SELECT r.CommentRef, r.MemberRef, r.UserRef, m.Name AS MemberName, u.DisplayName, u.FullName, n.ShowName
				FROM CommentRating r JOIN Comment c ON c.CommentId = r.CommentRef
				LEFT JOIN BlogMember m ON m.MemberId = r.MemberRef AND m.BlogRef = r.BlogRef AND m.Status = 'active'
				LEFT JOIN Users u ON u.UserId = r.UserRef
				LEFT JOIN MemberLikeName n ON n.MemberRef = r.MemberRef AND n.BlogRef = r.BlogRef
				WHERE r.BlogRef = :blogId AND c.PostRef = :postId AND r.Vote > 0 AND (r.MemberRef IS NOT NULL OR r.UserRef IS NOT NULL)
				ORDER BY r.CommentRatingId",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } })>
			<cfloop query="rows">
				<cfset key = toString(rows.CommentRef)>
				<cfset name = "">
				<cfset who = "">
				<cfif val(rows.MemberRef) and len(trim(rows.MemberName & "")) and (not len(trim(rows.ShowName & "")) or val(rows.ShowName & "") neq 0)>
					<cfset name = trim(rows.MemberName)>
					<cfset who = "m" & rows.MemberRef>
				<cfelseif not val(rows.MemberRef) and val(rows.UserRef)>
					<cfset name = len(trim(rows.DisplayName & "")) ? trim(rows.DisplayName) : trim(rows.FullName & "")>
					<cfset who = "u" & rows.UserRef>
				</cfif>
				<cfif len(name) and structKeyExists(result, key)>
					<cfset result[key].namedUp = result[key].namedUp + 1>
					<cfif not structKeyExists(seen, key & who) and arrayLen(result[key].names) lt 25>
						<cfset seen[key & who] = true>
						<cfset arrayAppend(result[key].names, left(name, 60))>
					</cfif>
				</cfif>
			</cfloop>
		</cfif>
		<cfreturn result>
	</cffunction>

	<cffunction name="vote" access="public" returntype="struct" output="false"
			hint="This visitor's thumbs up (1) or down (-1) on a comment: the same again takes it back, the other one switches it. Only on an approved comment of this blog. memberId and userId (2026-12-07): who is signed in, kept with the vote for Liked by (0 when nobody is). A vote changed while signed out (or through the old ProxyController call) keeps the name it had. Returns { success, up, down, mine }.">
		<cfargument name="commentId" type="numeric" required="true">
		<cfargument name="visitorId" type="numeric" required="true">
		<cfargument name="vote" type="numeric" required="true">
		<cfargument name="memberId" type="numeric" required="false" default="0">
		<cfargument name="userId" type="numeric" required="false" default="0">
		<cfset var result = { "success": false, "up": 0, "down": 0, "mine": 0 }>
		<cfset var comment = "">
		<cfset var mine = "">
		<cfset var choice = arguments.vote gt 0 ? 1 : -1>
		<cfset var counts = "">
		<cfset var memberRef = { value = arguments.memberId, cfsqltype = "cf_sql_integer", null = arguments.memberId lte 0 }>
		<cfset var userRef = { value = arguments.userId, cfsqltype = "cf_sql_integer", null = arguments.userId lte 0 }>
		<cfset ensureTable()>
		<cfset comment = queryExecute("SELECT CommentId FROM Comment WHERE CommentId = :id AND BlogRef = :blogId AND Approved = 1
			AND (Remove = 0 OR Remove IS NULL) AND (Spam = 0 OR Spam IS NULL)",
			{ id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } })>
		<cfif not comment.recordCount><cfreturn result></cfif>
		<cflock name="galaxieCommentReaction_#arguments.commentId#_#arguments.visitorId#" type="exclusive" timeout="5">
			<cfset mine = queryExecute("SELECT CommentRatingId, Vote FROM CommentRating WHERE CommentRef = :id AND AnonymousUserRef = :visitor",
				{ id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" }, visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" } })>
			<cfif mine.recordCount and (mine.Vote gt 0 ? 1 : -1) eq choice>
				<!--- The same choice again: take it back. --->
				<cfset queryExecute("DELETE FROM CommentRating WHERE CommentRatingId = :rid", { rid = { value = mine.CommentRatingId, cfsqltype = "cf_sql_integer" } })>
				<cfset result.mine = 0>
			<cfelseif mine.recordCount>
				<cfset queryExecute("UPDATE CommentRating SET Vote = :vote, Date = :now, MemberRef = COALESCE(:memberRef, MemberRef), UserRef = COALESCE(:userRef, UserRef) WHERE CommentRatingId = :rid",
					{ vote = { value = choice, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" }, rid = { value = mine.CommentRatingId, cfsqltype = "cf_sql_integer" },
					  memberRef = memberRef, userRef = userRef })>
				<cfset result.mine = choice>
			<cfelse>
				<cfset queryExecute("INSERT INTO CommentRating (BlogRef, CommentRef, AnonymousUserRef, Vote, Date, MemberRef, UserRef) VALUES (:blogId, :id, :visitor, :vote, :now, :memberRef, :userRef)",
					{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" },
					  visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" }, vote = { value = choice, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" },
					  memberRef = memberRef, userRef = userRef })>
				<cfset result.mine = choice>
			</cfif>
		</cflock>
		<cfset counts = queryExecute("SELECT SUM(CASE WHEN Vote > 0 THEN 1 ELSE 0 END) AS Up, SUM(CASE WHEN Vote < 0 THEN 1 ELSE 0 END) AS Down FROM CommentRating WHERE CommentRef = :id",
			{ id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" } })>
		<cfset result.up = val(counts.Up)>
		<cfset result.down = val(counts.Down)>
		<cfset result.success = true>
		<cfreturn result>
	</cffunction>

	<!--- ********************************************************************************************************************
		My reactions (2026-12-07, owner): what a member liked, in My account. Comments they liked while signed in (on any device), and
		posts liked on this device (a post like keeps only the visitor, never a name). Each with Remove.
	********************************************************************************************************************* --->
	<cffunction name="getForMember" access="public" returntype="struct" output="false"
			hint="{ comments: [{ commentId, postTitle, url, commenter, excerpt, date }], posts: [{ postId, title, url, date }], showName, namesOn }, newest first, at most 100 of each.">
		<cfargument name="memberId" type="numeric" required="true">
		<cfargument name="visitorId" type="string" required="false" default="">
		<cfset var result = { "comments": [], "posts": [], "showName": getShowName(arguments.memberId), "namesOn": namesOn() }>
		<cfset var rows = "">
		<cfset var seen = {}>
		<cfset var postUrl = "">
		<cfset var urls = {}>
		<cfset var text = "">
		<cfset ensureTable()>
		<cfset rows = queryExecute("SELECT r.CommentRef, r.Date, c.PostRef, c.Comment, p.Title, cm.FullName AS CommenterName
			FROM CommentRating r JOIN Comment c ON c.CommentId = r.CommentRef JOIN Post p ON p.PostId = c.PostRef
			LEFT JOIN Commenter cm ON cm.CommenterId = c.CommenterRef
			WHERE r.BlogRef = :blogId AND r.MemberRef = :memberId AND r.Vote > 0 AND c.Approved = 1
				AND (c.Remove = 0 OR c.Remove IS NULL) AND (c.Spam = 0 OR c.Spam IS NULL) AND (p.Remove = 0 OR p.Remove IS NULL)
			ORDER BY r.Date DESC",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } })>
		<cfloop query="rows">
			<cfif structKeyExists(seen, rows.CommentRef) or arrayLen(result.comments) gte 100><cfcontinue></cfif>
			<cfset seen[rows.CommentRef] = true>
			<cfset postUrl = postLink(rows.PostRef, urls)>
			<cfset text = trim(reReplace(reReplace(rows.Comment & "", "<[^>]*>", " ", "all"), "\s+", " ", "all"))>
			<cfset arrayAppend(result.comments, {
				"commentId": rows.CommentRef,
				"postTitle": rows.Title & "",
				"url": len(postUrl) ? postUrl & "##c" & rows.CommentRef : "",
				"commenter": rows.CommenterName & "",
				"excerpt": len(text) gt 140 ? left(text, 137) & "..." : text,
				"date": isDate(rows.Date) ? dateFormat(rows.Date, "mmmm d, yyyy") : ""
			})>
		</cfloop>
		<cfif isNumeric(arguments.visitorId)>
			<cfset rows = queryExecute("SELECT r.PostRef, r.Date, p.Title FROM PostRating r JOIN Post p ON p.PostId = r.PostRef
				WHERE r.AnonymousUserRef = :visitor AND r.Helpful = 1 AND p.BlogRef = :blogId AND (p.Remove = 0 OR p.Remove IS NULL)
				ORDER BY r.Date DESC",
				{ visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } })>
			<cfset seen = {}>
			<cfloop query="rows">
				<cfif structKeyExists(seen, rows.PostRef) or arrayLen(result.posts) gte 100><cfcontinue></cfif>
				<cfset seen[rows.PostRef] = true>
				<cfset arrayAppend(result.posts, {
					"postId": rows.PostRef,
					"title": rows.Title & "",
					"url": postLink(rows.PostRef, urls),
					"date": isDate(rows.Date) ? dateFormat(rows.Date, "mmmm d, yyyy") : ""
				})>
			</cfloop>
		</cfif>
		<cfreturn result>
	</cffunction>

	<cffunction name="removeForMember" access="public" returntype="boolean" output="false"
			hint="Takes back one of a member's likes: kind 'comment' (theirs from any device, and this device's) or 'post' (this device's).">
		<cfargument name="memberId" type="numeric" required="true">
		<cfargument name="visitorId" type="string" required="true">
		<cfargument name="kind" type="string" required="true">
		<cfargument name="id" type="numeric" required="true">
		<cfset var visitor = { value = val(arguments.visitorId), cfsqltype = "cf_sql_integer" }>
		<cfset ensureTable()>
		<cfif arguments.kind eq "comment">
			<cfset queryExecute("DELETE FROM CommentRating WHERE BlogRef = :blogId AND CommentRef = :id AND Vote > 0 AND (MemberRef = :memberId OR AnonymousUserRef = :visitor)",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, id = { value = arguments.id, cfsqltype = "cf_sql_integer" },
				  memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" }, visitor = visitor })>
			<cfreturn true>
		<cfelseif arguments.kind eq "post" and isNumeric(arguments.visitorId)>
			<cfset queryExecute("DELETE FROM PostRating WHERE PostRef = :id AND AnonymousUserRef = :visitor AND Helpful = 1",
				{ id = { value = arguments.id, cfsqltype = "cf_sql_integer" }, visitor = visitor })>
			<cfreturn true>
		</cfif>
		<cfreturn false>
	</cffunction>

	<cffunction name="getShowName" access="public" returntype="boolean" output="false" hint="Whether a member's name shows on the comments they like. Yes unless they turned it off.">
		<cfargument name="memberId" type="numeric" required="true">
		<cfset var rows = "">
		<cfset ensureTable()>
		<cfset rows = queryExecute("SELECT ShowName FROM MemberLikeName WHERE BlogRef = :blogId AND MemberRef = :memberId",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } })>
		<cfreturn not rows.recordCount or val(rows.ShowName) neq 0>
	</cffunction>

	<cffunction name="setShowName" access="public" returntype="void" output="false">
		<cfargument name="memberId" type="numeric" required="true">
		<cfargument name="show" type="boolean" required="true">
		<cfset var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" }, show = { value = arguments.show ? 1 : 0, cfsqltype = "cf_sql_integer" } }>
		<cfset ensureTable()>
		<cflock name="galaxieMemberLikeName_#arguments.memberId#" type="exclusive" timeout="5">
			<cfif queryExecute("SELECT MemberRef FROM MemberLikeName WHERE BlogRef = :blogId AND MemberRef = :memberId", params).recordCount>
				<cfset queryExecute("UPDATE MemberLikeName SET ShowName = :show WHERE BlogRef = :blogId AND MemberRef = :memberId", params)>
			<cfelse>
				<cfset queryExecute("INSERT INTO MemberLikeName (BlogRef, MemberRef, ShowName) VALUES (:blogId, :memberId, :show)", params)>
			</cfif>
		</cflock>
	</cffunction>

	<cffunction name="namesOn" access="public" returntype="boolean" output="false" hint="Blog Options > Member Accounts: show names on comment likes. On unless the owner turned it off. Kept in application.galaxieCommentLikeNames until saved.">
		<cfif not structKeyExists(application, "galaxieCommentLikeNames")>
			<cftry>
				<cfset application.galaxieCommentLikeNames = application.events.getSetting(0, "commentLikeNames", "1") neq "0">
				<cfcatch type="any"><cfreturn true></cfcatch>
			</cftry>
		</cfif>
		<cfreturn application.galaxieCommentLikeNames>
	</cffunction>

	<cffunction name="setNamesOn" access="public" returntype="void" output="false">
		<cfargument name="on" type="boolean" required="true">
		<cfset application.events.setSetting(0, "commentLikeNames", arguments.on ? "1" : "0")>
		<cfset application.galaxieCommentLikeNames = arguments.on>
	</cffunction>

	<cffunction name="postLink" access="private" returntype="string" output="false" hint="A post's address, once per post.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="urls" type="struct" required="true">
		<cfif not structKeyExists(arguments.urls, arguments.postId)>
			<cftry>
				<cfset arguments.urls[arguments.postId] = application.blog.getPostUrlByPostId(arguments.postId)>
				<cfcatch type="any"><cfset arguments.urls[arguments.postId] = ""></cfcatch>
			</cftry>
		</cfif>
		<cfreturn arguments.urls[arguments.postId]>
	</cffunction>

	<cffunction name="blogId" access="private" returntype="numeric" output="false">
		<cfreturn application.BlogDbObj.getBlogId()>
	</cffunction>

	<cffunction name="ensureTable" access="private" returntype="void" output="false" hint="Creates CommentRating the first time it's needed, once per application start. 2026-12-07: adds MemberRef and UserRef to it (Liked by), and the MemberLikeName table.">
		<cfset var updater = "">
		<cfset var column = "">
		<cfif structKeyExists(application, "commentRatingNamesReady")>
			<cfreturn>
		</cfif>
		<cflock name="galaxieCommentRatingTable_#application.applicationName#" type="exclusive" timeout="30">
			<cfif not structKeyExists(application, "commentRatingNamesReady")>
				<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
				<cfif not len(application.databaseType ?: "")>
					<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
				</cfif>
				<cfset updater.createTableIfMissing("CommentRating", {
					sqlServer: "CREATE TABLE CommentRating (CommentRatingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date DATETIME NOT NULL, MemberRef INT NULL, UserRef INT NULL)",
					mySql: "CREATE TABLE CommentRating (CommentRatingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date DATETIME NOT NULL, MemberRef INT NULL, UserRef INT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE CommentRating (CommentRatingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date TIMESTAMP NOT NULL, MemberRef INT NULL, UserRef INT NULL)"
				})>
				<!--- A table made before 2026-12-07 has no MemberRef and UserRef: add them (empty for the likes made before). --->
				<cfloop list="MemberRef,UserRef" index="column">
					<cftry>
						<cfset queryExecute("SELECT #column# FROM CommentRating WHERE 1 = 0")>
						<cfcatch type="any">
							<cfset queryExecute("ALTER TABLE CommentRating ADD #column# INT NULL")>
						</cfcatch>
					</cftry>
				</cfloop>
				<cfset updater.createTableIfMissing("MemberLikeName", {
					sqlServer: "CREATE TABLE MemberLikeName (BlogRef INT NOT NULL, MemberRef INT NOT NULL, ShowName SMALLINT NOT NULL, PRIMARY KEY (BlogRef, MemberRef))",
					mySql: "CREATE TABLE MemberLikeName (BlogRef INT NOT NULL, MemberRef INT NOT NULL, ShowName SMALLINT NOT NULL, PRIMARY KEY (BlogRef, MemberRef)) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE MemberLikeName (BlogRef INT NOT NULL, MemberRef INT NOT NULL, ShowName SMALLINT NOT NULL, PRIMARY KEY (BlogRef, MemberRef))"
				})>
				<!--- The scripts' ?v= versions are kept until the server restarts; clear them so pages load the new galaxieCommentReactions.js and members.js (2026-12-07). --->
				<cfset structDelete(application, "commentReactionsJsVersion")>
				<cfset structDelete(application, "membersJsVersion")>
				<cfset application.commentRatingTableReady = true>
				<cfset application.commentRatingNamesReady = true>
			</cfif>
		</cflock>
	</cffunction>

</cfcomponent>
