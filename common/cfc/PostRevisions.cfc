<cfcomponent displayName="PostRevisions" output="false" hint="Revision history for posts and pages (2026-11-18, owner): a copy of the post each time someone saves it. Autosaves are never revisions (PostAutosave.cfc).">

<!---
	How it works:
	- Every Save in Edit Post, and in the Post Header, CSS and JavaScript windows, keeps a copy of the whole post row (title, description,
	  text, header, CSS, JavaScript, hero settings and the rest) with its categories and tags, who saved it and when. A save that changed
	  nothing is skipped (ContentHash).
	- The first time a post is saved after this was added, the post as it was before that save is kept first, as "Original".
	- Kind: Original, Saved, Released (the save that released it) or Restored (a save after Restore in the Revision history window).
	- The newest 50 per post are kept (setting revisionsToKeep).
	- The Revision history window (130, admin/adminInterface/postRevisions.cfm) lists them; View shows one; Restore puts its title,
	  description and text back in Edit Post, unsaved, so pressing Submit is what keeps it.
	The PostRevision table is made the first time it's needed (DatabaseUpdater createTableIfMissing, like PostOldUrl).
--->

<!--- Columns that change without anyone editing the post, so they're left out of the copy and its fingerprint. --->
<cfset variables.skipColumns = "PostId,BlogRef,NumViews,Mailed,Date">

<cffunction name="ensureTable" access="private" returntype="void" output="false">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "tableReady")><cfreturn></cfif>
	<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("PostRevision", {
		sqlServer: "CREATE TABLE PostRevision (PostRevisionId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NULL, Kind NVARCHAR(20) NULL, Title NVARCHAR(250) NULL, Snapshot NVARCHAR(MAX) NULL, ContentHash VARCHAR(32) NULL, Date DATETIME NULL)",
		mySql: "CREATE TABLE PostRevision (PostRevisionId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NULL, Kind VARCHAR(20) NULL, Title VARCHAR(250) NULL, Snapshot LONGTEXT NULL, ContentHash VARCHAR(32) NULL, Date DATETIME NULL, INDEX (PostRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE PostRevision (PostRevisionId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NULL, Kind VARCHAR(20) NULL, Title VARCHAR(250) NULL, Snapshot TEXT NULL, ContentHash VARCHAR(32) NULL, Date TIMESTAMP NULL)"
	})>
	<cfset variables.tableReady = true>
</cffunction>

<cffunction name="intParam" access="private" returntype="struct" output="false">
	<cfargument name="v" required="true">
	<cfreturn { value: val(arguments.v), cfsqltype: "cf_sql_integer" }>
</cffunction>

<cffunction name="blogId" access="private" returntype="numeric" output="false">
	<cfreturn application.BlogDbObj.getBlogId()>
</cffunction>

<cffunction name="keepCount" access="public" returntype="numeric" output="false" hint="How many revisions are kept per post (setting revisionsToKeep, 50).">
	<cfset var n = val(application.events.getSetting(0, "revisionsToKeep", "50"))>
	<cfreturn n gte 5 ? n : 50>
</cffunction>

<cffunction name="snapshot" access="private" returntype="struct" output="false" hint="The post as it is now: { columns, categories, tags }, or an empty struct when there's no such post.">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var q = queryExecute("SELECT * FROM Post WHERE PostId = :postId AND BlogRef = :blogId", { postId: intParam(arguments.postId), blogId: intParam(blogId()) }, { datasource: application.dsn })>
	<cfset var cols = {}>
	<cfset var col = "">
	<cfset var v = "">
	<cfset var cats = []>
	<cfset var tags = []>
	<cfset var r = "">
	<cfif not q.recordCount><cfreturn {}></cfif>
	<cfloop array="#getMetadata(q)#" index="col">
		<cfif not listFindNoCase(variables.skipColumns, col.name)>
			<cfset v = q[col.name][1]>
			<cfif isDate(v) and not isNumeric(v) and reFindNoCase("date|time", col.typeName ?: "")>
				<cfset v = dateTimeFormat(v, "yyyy-mm-dd HH:nn:ss")>
			</cfif>
			<cfset cols[col.name] = isNull(v) ? "" : v & "">
		</cfif>
	</cfloop>
	<cfset r = queryExecute("SELECT c.Category FROM PostCategoryLookup l INNER JOIN Category c ON c.CategoryId = l.CategoryRef WHERE l.PostRef = :postId ORDER BY c.Category",
		{ postId: intParam(arguments.postId) }, { datasource: application.dsn })>
	<cfloop query="r"><cfset arrayAppend(cats, r.Category & "")></cfloop>
	<cfset r = queryExecute("SELECT t.Tag FROM PostTagLookup l INNER JOIN Tag t ON t.TagId = l.TagRef WHERE l.PostRef = :postId ORDER BY t.Tag",
		{ postId: intParam(arguments.postId) }, { datasource: application.dsn })>
	<cfloop query="r"><cfset arrayAppend(tags, r.Tag & "")></cfloop>
	<cfreturn { columns: cols, categories: cats, tags: tags }>
</cffunction>

<cffunction name="fingerprint" access="private" returntype="string" output="false" hint="The same for two copies with the same content, whatever order the columns come back in.">
	<cfargument name="snap" type="struct" required="true">
	<cfset var keys = structKeyArray(arguments.snap.columns)>
	<cfset var s = "">
	<cfset var k = "">
	<cfset arraySort(keys, "textnocase")>
	<cfloop array="#keys#" index="k"><cfset s &= lCase(k) & "=" & arguments.snap.columns[k] & chr(1)></cfloop>
	<cfreturn hash(s & "|" & arrayToList(arguments.snap.categories, chr(2)) & "|" & arrayToList(arguments.snap.tags, chr(2)), "MD5")>
</cffunction>

<cffunction name="newest" access="private" returntype="query" output="false">
	<cfargument name="postId" type="numeric" required="true">
	<cfreturn queryExecute("SELECT PostRevisionId, Snapshot, ContentHash FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId ORDER BY PostRevisionId DESC",
		{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn, maxrows: 1 })>
</cffunction>

<cffunction name="keepOriginal" access="public" returntype="void" output="false" hint="Before a save: when a post has no revisions yet, keeps it as it is now, as Original.">
	<cfargument name="postId" type="numeric" required="true">
	<cftry>
		<cfset ensureTable()>
		<cfif val(arguments.postId) and not newest(arguments.postId).recordCount>
			<cfset record(arguments.postId, 0, "Original")>
		</cfif>
		<cfcatch type="any"><cflog file="galaxieBlogErrors" type="warning" text="Post #arguments.postId#: the original revision was not kept: #cfcatch.message#"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="record" access="public" returntype="void" output="false" hint="After a save: keeps the post as it is now, unless nothing changed since the newest revision. Never stops a save.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="userId" type="numeric" required="true">
	<cfargument name="kind" type="string" required="false" default="" hint="Original, Restored, or empty: Saved, or Released when this save released it.">
	<cfset var snap = "">
	<cfset var h = "">
	<cfset var last = "">
	<cfset var lastSnap = {}>
	<cfset var kindNow = arguments.kind>
	<cfset var ids = "">
	<cftry>
		<cfset ensureTable()>
		<cflock name="galaxiePostRevision_#application.applicationName#_#arguments.postId#" type="exclusive" timeout="10">
			<cfset snap = snapshot(arguments.postId)>
			<cfif structIsEmpty(snap)><cfreturn></cfif>
			<cfset h = fingerprint(snap)>
			<cfset last = newest(arguments.postId)>
			<cfif last.recordCount and last.ContentHash eq h><cfreturn></cfif>
			<cfif not len(kindNow)>
				<cfset kindNow = "Saved">
				<cfif last.recordCount>
					<cftry><cfset lastSnap = deserializeJSON(last.Snapshot)><cfcatch type="any"><cfset lastSnap = {}></cfcatch></cftry>
					<cfif isBoolean(snap.columns.Released ?: "") and snap.columns.Released and not (isBoolean(lastSnap.columns.Released ?: "") and lastSnap.columns.Released)>
						<cfset kindNow = "Released">
					</cfif>
				</cfif>
			</cfif>
			<cfset queryExecute("INSERT INTO PostRevision (BlogRef, PostRef, UserRef, Kind, Title, Snapshot, ContentHash, Date)
				VALUES (:blogId, :postId, :userId, :kind, :title, :snap, :h, :d)", {
					blogId: intParam(blogId()), postId: intParam(arguments.postId), userId: intParam(arguments.userId),
					kind: { value: kindNow, cfsqltype: "cf_sql_varchar" },
					title: { value: left(snap.columns.Title ?: "", 250), cfsqltype: "cf_sql_varchar" },
					snap: { value: serializeJSON(snap), cfsqltype: "cf_sql_longvarchar" },
					h: { value: h, cfsqltype: "cf_sql_varchar" },
					d: { value: now(), cfsqltype: "cf_sql_timestamp" } }, { datasource: application.dsn })>
			<!--- Only the newest ones are kept. --->
			<cfset ids = queryExecute("SELECT PostRevisionId FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId ORDER BY PostRevisionId DESC",
				{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn })>
			<cfif ids.recordCount gt keepCount()>
				<cfset queryExecute("DELETE FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId AND PostRevisionId <= :oldest",
					{ blogId: intParam(blogId()), postId: intParam(arguments.postId), oldest: intParam(ids.PostRevisionId[keepCount() + 1]) }, { datasource: application.dsn })>
			</cfif>
		</cflock>
		<cfcatch type="any"><cflog file="galaxieBlogErrors" type="warning" text="Post #arguments.postId#: the revision was not kept: #cfcatch.message#"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="count" access="public" returntype="numeric" output="false">
	<cfargument name="postId" type="numeric" required="true">
	<cftry>
		<cfset ensureTable()>
		<cfreturn val(queryExecute("SELECT COUNT(*) AS N FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId",
			{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn }).N)>
		<cfcatch type="any"><cfreturn 0></cfcatch>
	</cftry>
</cffunction>

<cffunction name="list" access="public" returntype="array" output="false" hint="A post's revisions, newest first: [{ id, kind, title, who, date, words }].">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var q = "">
	<cfset var out = []>
	<cfset var snap = {}>
	<cfset var text = "">
	<cfset ensureTable()>
	<cfset q = queryExecute("SELECT r.PostRevisionId, r.Kind, r.Title, r.Snapshot, r.Date, u.FullName, u.DisplayName, u.UserName
		FROM PostRevision r LEFT OUTER JOIN Users u ON u.UserId = r.UserRef
		WHERE r.BlogRef = :blogId AND r.PostRef = :postId ORDER BY r.PostRevisionId DESC",
		{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn })>
	<cfloop query="q">
		<cftry><cfset snap = deserializeJSON(q.Snapshot)><cfcatch type="any"><cfset snap = { columns: {} }></cfcatch></cftry>
		<cfset text = trim(reReplace(reReplace((snap.columns.Body ?: "") & " " & (snap.columns.MoreBody ?: ""), "<[^>]*>", " ", "all"), "&[a-zA-Z0-9##]+;", " ", "all"))>
		<cfset arrayAppend(out, {
			id: q.PostRevisionId, kind: q.Kind & "", title: q.Title & "",
			who: len(trim(q.DisplayName & "")) ? trim(q.DisplayName) : (len(trim(q.FullName & "")) ? trim(q.FullName) : trim(q.UserName & "")),
			date: q.Date, words: len(text) ? listLen(text, " #chr(9)##chr(10)##chr(13)#") : 0 })>
	</cfloop>
	<cfreturn out>
</cffunction>

<cffunction name="get" access="public" returntype="struct" output="false" hint="One revision of a post: { id, kind, date, columns, categories, tags }, or an empty struct.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="revisionId" type="numeric" required="true">
	<cfset var q = "">
	<cfset var snap = {}>
	<cfset ensureTable()>
	<cfset q = queryExecute("SELECT PostRevisionId, Kind, Snapshot, Date FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId AND PostRevisionId = :id",
		{ blogId: intParam(blogId()), postId: intParam(arguments.postId), id: intParam(arguments.revisionId) }, { datasource: application.dsn })>
	<cfif not q.recordCount><cfreturn {}></cfif>
	<cftry><cfset snap = deserializeJSON(q.Snapshot)><cfcatch type="any"><cfreturn {}></cfcatch></cftry>
	<cfreturn { id: q.PostRevisionId, kind: q.Kind & "", date: q.Date, columns: snap.columns ?: {}, categories: snap.categories ?: [], tags: snap.tags ?: [] }>
</cffunction>

</cfcomponent>
