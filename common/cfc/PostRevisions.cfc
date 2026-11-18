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
	- Deleted posts (step 4, 2026-11-18): deleting a post keeps a last copy, kind Deleted, with a one-post Galaxie Blog package of it
	  (BlogPackage buildPackage: the post, its comments, categories, tags and pictures' rows). The Deleted posts and pages window (131)
	  lists the ones deleted in the last 30 days; Bring back imports that package, so the post returns with the same address, its
	  comments, categories and tags, and its revision history moves to it. After 30 days a deleted post's copies are removed.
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
	<cfargument name="kind" type="string" required="false" default="" hint="Original, Restored, Deleted, Brought back, or empty: Saved, or Released when this save released it.">
	<cfargument name="force" type="boolean" required="false" default="false" hint="Keep it even when nothing changed (Deleted, Brought back).">
	<cfargument name="extra" type="struct" required="false" default="#structNew()#" hint="Added to the copy (Deleted: the package).">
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
			<cfif last.recordCount and last.ContentHash eq h and not arguments.force><cfreturn></cfif>
			<cfset structAppend(snap, arguments.extra, true)>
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
			<!--- Only the newest ones are kept (a Deleted copy is always the newest, so it stays). --->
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

<!--- //***********************************************************************************************
	Deleted posts and pages (step 4)
//************************************************************************************************--->

<cffunction name="keepDays" access="public" returntype="numeric" output="false" hint="How long a deleted post can be brought back (30 days).">
	<cfreturn 30>
</cffunction>

<cffunction name="keepDeleted" access="public" returntype="void" output="false" hint="Before a post is deleted (blog.cfc deletePost): its last copy, with a one-post package to bring it back from. Never stops a delete.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="userId" type="numeric" required="true">
	<cfset var built = "">
	<cftry>
		<cfset ensureTable()>
		<cfset built = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.BlogPackage" : "common.cfc.BlogPackage").init().buildPackage(arguments.postId)>
		<cfif arrayLen(built.pkg.posts)>
			<cfset record(arguments.postId, arguments.userId, "Deleted", true, { "package": built.pkg })>
		</cfif>
		<cfset purgeDeleted()>
		<cfcatch type="any"><cflog file="galaxieBlogErrors" type="warning" text="Post #arguments.postId#: the copy kept before deleting it was not made: #cfcatch.message#"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="deletedIds" access="private" returntype="query" output="false" hint="Deleted posts: the PostRef and newest Deleted copy of each post that's no longer there.">
	<cfreturn queryExecute("SELECT r.PostRef, MAX(r.PostRevisionId) AS RevisionId, MAX(r.Date) AS DeletedOn FROM PostRevision r
		WHERE r.BlogRef = :blogId AND r.Kind = 'Deleted' AND NOT EXISTS (SELECT 1 FROM Post p WHERE p.PostId = r.PostRef)
		GROUP BY r.PostRef", { blogId: intParam(blogId()) }, { datasource: application.dsn })>
</cffunction>

<cffunction name="purgeDeleted" access="public" returntype="void" output="false" hint="Removes every copy of posts deleted more than keepDays() ago.">
	<cfset var q = "">
	<cfset var old = []>
	<cftry>
		<cfset ensureTable()>
		<cfset q = deletedIds()>
		<cfloop query="q">
			<cfif isDate(q.DeletedOn) and dateDiff("d", q.DeletedOn, now()) gt keepDays()><cfset arrayAppend(old, val(q.PostRef))></cfif>
		</cfloop>
		<cfif arrayLen(old)>
			<cfset queryExecute("DELETE FROM PostRevision WHERE BlogRef = :blogId AND PostRef IN (" & arrayToList(old) & ")", { blogId: intParam(blogId()) }, { datasource: application.dsn })>
		</cfif>
		<cfcatch type="any"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="deletedList" access="public" returntype="array" output="false" hint="Posts and pages deleted in the last keepDays() days, newest first: [{ postId, title, isPage, deletedOn, who, daysLeft }].">
	<cfset var q = "">
	<cfset var r = "">
	<cfset var out = []>
	<cfset var snap = {}>
	<cfset ensureTable()>
	<cfset purgeDeleted()>
	<cfset q = deletedIds()>
	<cfloop query="q">
		<cfset r = queryExecute("SELECT r.Title, r.Snapshot, r.Date, u.FullName, u.DisplayName, u.UserName FROM PostRevision r LEFT OUTER JOIN Users u ON u.UserId = r.UserRef WHERE r.PostRevisionId = :id",
			{ id: intParam(q.RevisionId) }, { datasource: application.dsn })>
		<cfif r.recordCount>
			<cftry><cfset snap = deserializeJSON(r.Snapshot)><cfcatch type="any"><cfset snap = { columns: {} }></cfcatch></cftry>
			<cfset arrayAppend(out, { postId: val(q.PostRef), title: r.Title & "", deletedOn: r.Date,
				isPage: isBoolean(snap.columns.IsPage ?: "") and snap.columns.IsPage,
				who: len(trim(r.DisplayName & "")) ? trim(r.DisplayName) : (len(trim(r.FullName & "")) ? trim(r.FullName) : trim(r.UserName & "")),
				daysLeft: max(0, keepDays() - dateDiff("d", r.Date, now())) })>
		</cfif>
	</cfloop>
	<cfset arraySort(out, function (a, b) { return dateCompare(b.deletedOn, a.deletedOn); })>
	<cfreturn out>
</cffunction>

<cffunction name="isDeleted" access="public" returntype="boolean" output="false" hint="The post is gone and its Deleted copy is still kept.">
	<cfargument name="postId" type="numeric" required="true">
	<cfset ensureTable()>
	<cfreturn queryExecute("SELECT COUNT(*) AS N FROM PostRevision r WHERE r.BlogRef = :blogId AND r.PostRef = :postId AND r.Kind = 'Deleted' AND NOT EXISTS (SELECT 1 FROM Post p WHERE p.PostId = r.PostRef)",
		{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn }).N gt 0>
</cffunction>

<cffunction name="bringBack" access="public" returntype="struct" output="false" hint="Brings a deleted post back from its Deleted copy: { success, postId, message }.">
	<cfargument name="postId" type="numeric" required="true" hint="The deleted post's old id.">
	<cfargument name="userId" type="numeric" required="true">
	<cfset var q = "">
	<cfset var snap = {}>
	<cfset var bp = "">
	<cfset var job = "">
	<cfset var progress = {}>
	<cfset var i = 0>
	<cfset var newId = 0>
	<cfset ensureTable()>
	<cfif not isDeleted(arguments.postId)>
		<cfreturn { success: false, postId: 0, message: "That post isn't in the deleted list any more." }>
	</cfif>
	<cfset q = queryExecute("SELECT Snapshot FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId AND Kind = 'Deleted' ORDER BY PostRevisionId DESC",
		{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn, maxrows: 1 })>
	<cftry><cfset snap = deserializeJSON(q.Snapshot)><cfcatch type="any"><cfset snap = {}></cfcatch></cftry>
	<cfif not isStruct(snap.package ?: "") or not arrayLen(snap.package.posts ?: [])>
		<cfreturn { success: false, postId: 0, message: "The copy kept when it was deleted can't be read." }>
	</cfif>
	<cflock name="galaxiePostBringBack_#application.applicationName#_#arguments.postId#" type="exclusive" timeout="120">
		<!--- The same import as Import and Export uses, for this one post: it comes back with its address, comments, categories and tags. --->
		<cfset bp = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.BlogPackage" : "common.cfc.BlogPackage").init()>
		<cfset job = bp.openContent(snap.package)>
		<cfloop from="1" to="100" index="i">
			<cfset progress = bp.importStep(job.jobId)>
			<cfif progress.finished ?: false><cfbreak></cfif>
		</cfloop>
		<cftry><cfset bp.discard(job.jobId)><cfcatch type="any"></cfcatch></cftry>
		<cfset newId = val(queryExecute("SELECT PostId FROM Post WHERE BlogRef = :blogId AND PostUuid = :uuid",
			{ blogId: intParam(blogId()), uuid: { value: snap.columns.PostUuid ?: "", cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn, maxrows: 1 }).PostId)>
		<cfif not newId>
			<cfreturn { success: false, postId: 0, message: "It couldn't be brought back." }>
		</cfif>
		<!--- Its history comes with it. --->
		<cfset queryExecute("UPDATE PostRevision SET PostRef = :newId WHERE BlogRef = :blogId AND PostRef = :oldId",
			{ newId: intParam(newId), blogId: intParam(blogId()), oldId: intParam(arguments.postId) }, { datasource: application.dsn })>
		<cfset record(newId, arguments.userId, "Brought back", true)>
	</cflock>
	<cfreturn { success: true, postId: newId, message: "" }>
</cffunction>

</cfcomponent>
