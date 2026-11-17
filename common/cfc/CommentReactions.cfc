<cfcomponent displayName="CommentReactions" output="false" hint="Comment reactions (2026-11-16, owner; planned 10-22): a thumbs up or down on each comment and reply, with counts. One per visitor (the visitor-tracking gauid cookie, as for post reactions - ProxyController getReactionVisitorId); the same choice again takes it back, the other one switches it. Kept in CommentRating, made the first time it's needed. The comment html is cached and shared by every visitor, so the counts and the visitor's own choice are fetched after the page loads, one request per post (common/js/galaxieCommentReactions.js).">

	<cffunction name="init" access="public" returntype="any" output="false">
		<cfreturn this>
	</cffunction>

	<cffunction name="getForPost" access="public" returntype="struct" output="false"
			hint="Every reacted-to comment of a post: { commentId: { up, down, mine } }, mine = 1, -1 or 0. Comments nobody reacted to are left out (they show 0).">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="visitorId" type="string" required="false" default="">
		<cfset var result = {}>
		<cfset var rows = "">
		<cfset var key = "">
		<cfset ensureTable()>
		<cfset rows = queryExecute("SELECT r.CommentRef, SUM(CASE WHEN r.Vote > 0 THEN 1 ELSE 0 END) AS Up, SUM(CASE WHEN r.Vote < 0 THEN 1 ELSE 0 END) AS Down
			FROM CommentRating r JOIN Comment c ON c.CommentId = r.CommentRef
			WHERE r.BlogRef = :blogId AND c.PostRef = :postId
			GROUP BY r.CommentRef",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } })>
		<cfloop query="rows">
			<cfset result[toString(rows.CommentRef)] = { "up": val(rows.Up), "down": val(rows.Down), "mine": 0 }>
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
		<cfreturn result>
	</cffunction>

	<cffunction name="vote" access="public" returntype="struct" output="false"
			hint="This visitor's thumbs up (1) or down (-1) on a comment: the same again takes it back, the other one switches it. Only on an approved comment of this blog. Returns { success, up, down, mine }.">
		<cfargument name="commentId" type="numeric" required="true">
		<cfargument name="visitorId" type="numeric" required="true">
		<cfargument name="vote" type="numeric" required="true">
		<cfset var result = { "success": false, "up": 0, "down": 0, "mine": 0 }>
		<cfset var comment = "">
		<cfset var mine = "">
		<cfset var choice = arguments.vote gt 0 ? 1 : -1>
		<cfset var counts = "">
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
				<cfset queryExecute("UPDATE CommentRating SET Vote = :vote, Date = :now WHERE CommentRatingId = :rid",
					{ vote = { value = choice, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" }, rid = { value = mine.CommentRatingId, cfsqltype = "cf_sql_integer" } })>
				<cfset result.mine = choice>
			<cfelse>
				<cfset queryExecute("INSERT INTO CommentRating (BlogRef, CommentRef, AnonymousUserRef, Vote, Date) VALUES (:blogId, :id, :visitor, :vote, :now)",
					{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" },
					  visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" }, vote = { value = choice, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } })>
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

	<cffunction name="blogId" access="private" returntype="numeric" output="false">
		<cfreturn application.BlogDbObj.getBlogId()>
	</cffunction>

	<cffunction name="ensureTable" access="private" returntype="void" output="false" hint="Creates CommentRating the first time it's needed, once per application start.">
		<cfset var updater = "">
		<cfif structKeyExists(application, "commentRatingTableReady")>
			<cfreturn>
		</cfif>
		<cflock name="galaxieCommentRatingTable_#application.applicationName#" type="exclusive" timeout="30">
			<cfif not structKeyExists(application, "commentRatingTableReady")>
				<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
				<cfif not len(application.databaseType ?: "")>
					<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
				</cfif>
				<cfset updater.createTableIfMissing("CommentRating", {
					sqlServer: "CREATE TABLE CommentRating (CommentRatingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date DATETIME NOT NULL)",
					mySql: "CREATE TABLE CommentRating (CommentRatingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE CommentRating (CommentRatingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date TIMESTAMP NOT NULL)"
				})>
				<cfset application.commentRatingTableReady = true>
			</cfif>
		</cflock>
	</cffunction>

</cfcomponent>
