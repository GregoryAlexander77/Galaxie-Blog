<cfcomponent displayName="PostAutosave" output="false" hint="Autosave for Edit Post (2026-11-18, owner): a copy of what someone is typing, kept in case the browser or computer crashes. Never a revision, never the live post.">

<!---
	How it works:
	- Edit Post keeps two copies while you type: one in the browser (localStorage, a couple of seconds after you stop typing) and
	  one here (every 30 seconds when something changed, and when the window closes). Both are replaced each time; there is only
	  ever one autosave per post per person.
	- It holds the title, description and the editor's content. It never changes the post, isn't a revision, and nothing is sent
	  (feeds, IndexNow, subscriber email) because of it.
	- Pressing Save in Edit Post deletes your autosave of that post (ProxyController savePost), and so does Discard. Deleting a post
	  deletes every autosave of it.
	- When Edit Post opens and finds an autosave that differs from the post, a bar offers to restore it or throw it away.
	The PostAutosave table is made the first time it's needed (DatabaseUpdater createTableIfMissing, like PostOldUrl).
--->

<cffunction name="ensureTable" access="private" returntype="void" output="false">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "tableReady")><cfreturn></cfif>
	<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("PostAutosave", {
		sqlServer: "CREATE TABLE PostAutosave (PostAutosaveId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NOT NULL, Title NVARCHAR(250) NULL, Description NVARCHAR(1250) NULL, Body NVARCHAR(MAX) NULL, ClientStamp BIGINT NULL, Date DATETIME NULL)",
		mySql: "CREATE TABLE PostAutosave (PostAutosaveId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NOT NULL, Title VARCHAR(250) NULL, Description VARCHAR(1250) NULL, Body LONGTEXT NULL, ClientStamp BIGINT NULL, Date DATETIME NULL, INDEX (PostRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE PostAutosave (PostAutosaveId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NOT NULL, Title VARCHAR(250) NULL, Description VARCHAR(1250) NULL, Body TEXT NULL, ClientStamp BIGINT NULL, Date TIMESTAMP NULL)"
	})>
	<cfset variables.tableReady = true>
</cffunction>

<cffunction name="keys" access="private" returntype="struct" output="false">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="userId" type="numeric" required="true">
	<cfreturn {
		blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
		postId: { value: arguments.postId, cfsqltype: "cf_sql_integer" },
		userId: { value: arguments.userId, cfsqltype: "cf_sql_integer" }
	}>
</cffunction>

<cffunction name="save" access="public" returntype="void" output="false" hint="Keeps this person's autosave of a post, replacing the one before.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="userId" type="numeric" required="true">
	<cfargument name="title" type="string" required="true">
	<cfargument name="description" type="string" required="true">
	<cfargument name="body" type="string" required="true">
	<cfargument name="clientStamp" type="numeric" required="true" hint="When the browser took the copy (milliseconds), so the browser's own copy and this one can be told apart.">
	<cfset var p = keys(arguments.postId, arguments.userId)>
	<cfset ensureTable()>
	<cfset p.title = { value: left(arguments.title, 250), cfsqltype: "cf_sql_varchar" }>
	<cfset p.description = { value: left(arguments.description, 1250), cfsqltype: "cf_sql_varchar" }>
	<cfset p.body = { value: arguments.body, cfsqltype: "cf_sql_longvarchar" }>
	<cfset p.stamp = { value: arguments.clientStamp, cfsqltype: "cf_sql_bigint" }>
	<cfset p.d = { value: now(), cfsqltype: "cf_sql_timestamp" }>
	<cflock name="galaxiePostAutosave_#application.applicationName#_#arguments.postId#_#arguments.userId#" type="exclusive" timeout="10">
		<cfif queryExecute("SELECT COUNT(*) AS N FROM PostAutosave WHERE BlogRef = :blogId AND PostRef = :postId AND UserRef = :userId", p, { datasource: application.dsn }).N>
			<cfset queryExecute("UPDATE PostAutosave SET Title = :title, Description = :description, Body = :body, ClientStamp = :stamp, Date = :d
				WHERE BlogRef = :blogId AND PostRef = :postId AND UserRef = :userId", p, { datasource: application.dsn })>
		<cfelse>
			<cfset queryExecute("INSERT INTO PostAutosave (BlogRef, PostRef, UserRef, Title, Description, Body, ClientStamp, Date)
				VALUES (:blogId, :postId, :userId, :title, :description, :body, :stamp, :d)", p, { datasource: application.dsn })>
		</cfif>
	</cflock>
</cffunction>

<cffunction name="get" access="public" returntype="struct" output="false" hint="This person's autosave of a post: { title, description, body, clientStamp, date }, or an empty struct.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="userId" type="numeric" required="true">
	<cfset var q = "">
	<cfset ensureTable()>
	<cfset q = queryExecute("SELECT Title, Description, Body, ClientStamp, Date FROM PostAutosave WHERE BlogRef = :blogId AND PostRef = :postId AND UserRef = :userId",
		keys(arguments.postId, arguments.userId), { datasource: application.dsn })>
	<cfset var out = {}>
	<cfif not q.recordCount><cfreturn out></cfif>
	<!--- Every key, always, with text for a NULL (2026-11-19: Edit Post on GA failed with "Element TITLE is undefined in POSTAUTOSAVE"). --->
	<cfset out["title"] = isNull(q["Title"][1]) ? "" : toString(q["Title"][1])>
	<cfset out["description"] = isNull(q["Description"][1]) ? "" : toString(q["Description"][1])>
	<cfset out["body"] = isNull(q["Body"][1]) ? "" : toString(q["Body"][1])>
	<cfset out["clientStamp"] = isNull(q["ClientStamp"][1]) ? 0 : val(q["ClientStamp"][1])>
	<cfset out["date"] = isNull(q["Date"][1]) ? "" : q["Date"][1]>
	<cfreturn out>
</cffunction>

<cffunction name="discard" access="public" returntype="void" output="false" hint="Deletes this person's autosave of a post (Save or Discard in Edit Post).">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="userId" type="numeric" required="true">
	<cfset ensureTable()>
	<cfset queryExecute("DELETE FROM PostAutosave WHERE BlogRef = :blogId AND PostRef = :postId AND UserRef = :userId",
		keys(arguments.postId, arguments.userId), { datasource: application.dsn })>
</cffunction>

<cffunction name="discardPost" access="public" returntype="void" output="false" hint="Deletes everyone's autosave of a post (the post was deleted).">
	<cfargument name="postId" type="numeric" required="true">
	<cfset ensureTable()>
	<cfset queryExecute("DELETE FROM PostAutosave WHERE BlogRef = :blogId AND PostRef = :postId",
		{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }, postId: { value: arguments.postId, cfsqltype: "cf_sql_integer" } },
		{ datasource: application.dsn })>
</cffunction>

</cfcomponent>
