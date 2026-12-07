<cfcomponent displayName="BlogCfcImporter" output="false" hint="Reads a BlogCFC blog straight from its database (a datasource added in the ColdFusion or Lucee Administrator) and writes a Galaxie Blog package's content.json for BlogPackage.cfc to import (2026-11-17, owner). Replaces the older two-step import (generateBlogCfcDataFiles.cfm + WDDX files + importBlogCfc.cfm). BlogCFC's own ids are UUIDs, so they become Galaxie's PostUuid, CategoryUuid and CommentUuid: running it again, or after the older import, updates instead of copying. Works on SQL Server and MySQL (plain SELECT *; only the columns a BlogCFC version has are read).">

<cffunction name="init" access="public" returntype="any" output="false">
	<cfreturn this>
</cffunction>

<cffunction name="blogsIn" access="public" returntype="array" output="false" hint="The blog names in a BlogCFC database (one BlogCFC install can hold several). Throws a GalaxiePackage error when it isn't one.">
	<cfargument name="dsn" type="string" required="true">
	<cfset var q = "">
	<cfset var names = []>
	<cftry>
		<cfset q = queryExecute("SELECT DISTINCT blog FROM tblblogentries", {}, { datasource: arguments.dsn })>
		<cfcatch type="any">
			<cfthrow type="GalaxiePackage" message="That datasource doesn't have BlogCFC's tables (tblblogentries): #cfcatch.message#">
		</cfcatch>
	</cftry>
	<cfloop query="q"><cfif len(trim(q.blog))><cfset arrayAppend(names, trim(q.blog))></cfif></cfloop>
	<cfreturn names>
</cffunction>

<cffunction name="build" access="public" returntype="struct" output="false" hint="Makes the package content and starts an import job. Returns BlogPackage.openContent's { jobId, preview }.">
	<cfargument name="dsn" type="string" required="true">
	<cfargument name="blogName" type="string" required="false" default="" hint="Which blog, when the database holds several.">
	<cfargument name="enclosureFolder" type="string" required="false" default="" hint="Optional: the old blog's enclosures folder on this server, for the pictures attached to entries.">
	<cfset var packager = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.BlogPackage" : "common.cfc.BlogPackage").init()>
	<cfset var jobId = packager.newJobFolder()>
	<cfset var filesFolder = packager.jobFilesFolder(jobId)>
	<cfset var opts = { datasource: arguments.dsn }>
	<cfset var blogs = blogsIn(arguments.dsn)>
	<cfset var chosenBlog = arguments.blogName>
	<cfset var where = "">
	<cfset var params = {}>
	<cfset var q = "">
	<cfset var pkg = "">
	<cfset var item = "">
	<cfset var byKey = {}>
	<cfset var commenters = {}>
	<cfset var files = {}>
	<cfset var media = []>
	<cfset var notes = []>
	<cfset var name = "">
	<cfset var entryIds = {}>

	<cfif arrayLen(blogs) gt 1 and not len(chosenBlog)>
		<cfthrow type="GalaxiePackage" message="This BlogCFC database holds #arrayLen(blogs)# blogs (#arrayToList(blogs, ', ')#). Type the name of the one to import.">
	</cfif>
	<cfif not len(chosenBlog) and arrayLen(blogs) eq 1><cfset chosenBlog = blogs[1]></cfif>
	<cfif len(chosenBlog)>
		<cfif not arrayFindNoCase(blogs, chosenBlog)><cfthrow type="GalaxiePackage" message="There's no blog called #encodeForHtml(chosenBlog)# in that database. It has: #encodeForHtml(arrayToList(blogs, ', '))#."></cfif>
		<cfset where = " WHERE blog = :blog">
		<cfset params = { blog: { value: chosenBlog, cfsqltype: "cf_sql_varchar" } }>
	</cfif>

	<cfset pkg = { "format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": application.blog.getVersion(),
		"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
		"source": { "type": "blogcfc", "title": len(chosenBlog) ? chosenBlog : "BlogCFC", "url": "" },
		"authors": [], "categories": [], "tags": [], "media": [], "posts": [], "commenters": [], "comments": [], "files": [] }>

	<!--- Authors: BlogCFC's users. Matched to this blog's users by user name. --->
	<cftry>
		<cfset q = queryExecute("SELECT * FROM tblusers" & where, params, opts)>
		<cfloop query="q">
			<cfset arrayAppend(pkg.authors, { "key": "user:" & lCase(q.username), "userName": toString(q.username),
				"displayName": columnOr(q, "name", q.currentRow), "fullName": columnOr(q, "name", q.currentRow), "email": columnOr(q, "email", q.currentRow) })>
		</cfloop>
		<cfcatch type="any"><cfset arrayAppend(notes, "BlogCFC's users table couldn't be read, so every entry is under your name.")></cfcatch>
	</cftry>

	<!--- Categories --->
	<cfset q = queryExecute("SELECT * FROM tblblogcategories" & where, params, opts)>
	<cfloop query="q">
		<cfset arrayAppend(pkg.categories, { "key": toString(q.categoryid), "parentKey": "", "fields": {
			"Category": toString(q.categoryname),
			"CategoryAlias": len(columnOr(q, "categoryalias", q.currentRow)) ? columnOr(q, "categoryalias", q.currentRow) : application.blog.makeAlias(q.categoryname),
			"CategoryUuid": toString(q.categoryid), "Date": isoNow() } })>
	</cfloop>

	<!--- Entries --->
	<cfset q = queryExecute("SELECT * FROM tblblogentries" & where, params, opts)>
	<cfloop query="q">
		<cfset item = { "key": toString(q.id), "authorKey": len(columnOr(q, "username", q.currentRow)) ? "user:" & lCase(q.username) : "",
			"enclosureKey": "", "categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [],
			"fields": {
				"PostUuid": toString(q.id),
				"Title": toString(q.title),
				"PostAlias": len(columnOr(q, "alias", q.currentRow)) ? columnOr(q, "alias", q.currentRow) : application.blog.makeAlias(q.title),
				"Description": describe(columnOr(q, "summary", q.currentRow), q.body),
				"Body": cleanBody(toString(q.body)),
				"MoreBody": cleanBody(columnOr(q, "morebody", q.currentRow)),
				"DatePosted": isoDate(q.posted), "BlogSortDate": isoDate(q.posted), "Date": isoDate(q.posted),
				"Released": bitOf(columnOr(q, "released", q.currentRow, "1")),
				"AllowComment": bitOf(columnOr(q, "allowcomments", q.currentRow, "1")),
				"Mailed": bitOf(columnOr(q, "mailed", q.currentRow, "0")),
				"NumViews": val(columnOr(q, "views", q.currentRow, "0")),
				"IsBlogPost": "1", "IsPage": "0", "Promote": "0", "Remove": "0", "DisplayOnRss": "1"
			} }>
		<cfset entryIds[q.id] = true>
		<!--- The picture attached to the entry, when its file is in the folder given. --->
		<cfset name = getFileFromPath(replace(columnOr(q, "enclosure", q.currentRow), "\", "/", "all"))>
		<cfif len(name)>
			<cfif len(arguments.enclosureFolder) and fileExists(arguments.enclosureFolder & "/" & name) and packager.isSafeEnclosurePath("enclosures/" & name)>
				<cfif not structKeyExists(files, "enclosures/" & name)>
					<cffile action="copy" source="#arguments.enclosureFolder#/#name#" destination="#filesFolder#/enclosures/#name#">
					<cfset files["enclosures/" & name] = true>
				</cfif>
				<cfset arrayAppend(pkg.media, { "key": "media:" & q.id, "mediaType": "image", "mimeType": columnOr(q, "mimetype", q.currentRow),
					"fields": { "MediaUrl": "{{galaxie-enclosures}}/" & name, "MediaPath": "{{galaxie-enclosures}}/" & name, "MediaTitle": toString(q.title),
						"MediaSize": val(columnOr(q, "filesize", q.currentRow, "0")), "Date": isoDate(q.posted) } })>
				<cfset item.enclosureKey = "media:" & q.id>
			<cfelse>
				<cfset arrayAppend(notes, "Pictures attached to entries weren't found" & (len(arguments.enclosureFolder) ? " in " & arguments.enclosureFolder : ": give the old blog's enclosures folder to bring them") & ".")>
			</cfif>
		</cfif>
		<cfset arrayAppend(pkg.posts, item)>
		<cfset byKey[item.key] = item>
	</cfloop>

	<!--- Pages (BlogCFC 5.9 and later) --->
	<cftry>
		<cfset q = queryExecute("SELECT * FROM tblblogpages" & where, params, opts)>
		<cfloop query="q">
			<cfset arrayAppend(pkg.posts, { "key": toString(q.id), "authorKey": "", "enclosureKey": "", "categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [],
				"fields": { "PostUuid": toString(q.id), "Title": toString(q.title),
					"PostAlias": len(columnOr(q, "alias", q.currentRow)) ? columnOr(q, "alias", q.currentRow) : application.blog.makeAlias(q.title),
					"Description": describe("", q.body), "Body": cleanBody(toString(q.body)),
					"DatePosted": isoNow(), "BlogSortDate": isoNow(), "Date": isoNow(),
					"Released": "1", "AllowComment": "0", "IsBlogPost": "0", "IsPage": "1", "Promote": "0", "Remove": "0", "DisplayOnRss": "0" } })>
		</cfloop>
		<cfcatch type="any"></cfcatch>
	</cftry>

	<!--- Each entry's categories and related entries --->
	<cfset q = queryExecute("SELECT categoryidfk, entryidfk FROM tblblogentriescategories", {}, opts)>
	<cfloop query="q">
		<cfif structKeyExists(byKey, q.entryidfk)><cfset arrayAppend(byKey[q.entryidfk].categories, toString(q.categoryidfk))></cfif>
	</cfloop>
	<cftry>
		<cfset q = queryExecute("SELECT entryid, relatedid FROM tblblogentriesrelated", {}, opts)>
		<cfloop query="q">
			<cfif structKeyExists(byKey, q.entryid) and structKeyExists(byKey, q.relatedid)><cfset arrayAppend(byKey[q.entryid].related, toString(q.relatedid))></cfif>
		</cfloop>
		<cfcatch type="any"></cfcatch>
	</cftry>

	<!--- Comments. A row that only subscribed someone to an entry (subscribeonly) isn't a comment. --->
	<cfset q = queryExecute("SELECT * FROM tblblogcomments", {}, opts)>
	<cfloop query="q">
		<cfif not structKeyExists(entryIds, q.entryidfk) or bitOf(columnOr(q, "subscribeonly", q.currentRow, "0")) eq "1"><cfcontinue></cfif>
		<cfset name = lCase(trim(len(columnOr(q, "email", q.currentRow)) ? q.email : columnOr(q, "name", q.currentRow)))>
		<cfif len(name) and not structKeyExists(commenters, name)>
			<cfset commenters[name] = "commenter:" & name>
			<cfset arrayAppend(pkg.commenters, { "key": "commenter:" & name, "fields": { "FullName": columnOr(q, "name", q.currentRow), "Email": columnOr(q, "email", q.currentRow),
				"Website": columnOr(q, "website", q.currentRow), "Date": isoDate(q.posted) } })>
		</cfif>
		<!--- BlogCFC shows a comment once it's moderated (approved). --->
		<cfset local.approved = bitOf(columnOr(q, "moderated", q.currentRow, "1"))>
		<cfset arrayAppend(pkg.comments, { "key": toString(q.id), "postKey": toString(q.entryidfk), "parentKey": "", "commenterKey": len(name) ? commenters[name] : "", "authorKey": "",
			"fields": { "CommentUuid": toString(q.id), "Comment": toString(q.comment), "DatePosted": isoDate(q.posted), "Date": isoDate(q.posted),
				"Approved": local.approved, "Moderated": local.approved, "Subscribe": bitOf(columnOr(q, "subscribe", q.currentRow, "0")),
				"Promote": "0", "Hide": "0", "Spam": "0", "Remove": "0" } })>
	</cfloop>

	<cfset pkg.files = structKeyArray(files)>
	<cfset pkg["notes"] = []>
	<cfloop array="#notes#" index="name"><cfif not arrayFind(pkg.notes, name)><cfset arrayAppend(pkg.notes, name)></cfif></cfloop>
	<cfreturn packager.openContent(pkg, jobId)>
</cffunction>

<!--- //***********************************************************************************************
	Helpers
//************************************************************************************************--->

<cffunction name="cleanBody" access="private" returntype="string" output="false" hint="BlogCFC's text as Galaxie shows it: each <code> block becomes a Prism code block with the code shown as text, and an entry written as plain text gets its paragraphs from its blank lines, as BlogCFC's own pages did. HTML around the code is left as it is.">
	<cfargument name="body" type="string" required="true">
	<cfset var out = arguments.body>
	<cfset var blocks = []>
	<cfset var found = "">
	<cfset var code = "">
	<cfset var i = 0>
	<!--- Set the code blocks aside, so the paragraph step below doesn't touch them. --->
	<cfloop condition="true">
		<!--- [\s\S] rather than . so a block that spans lines is found on Adobe ColdFusion and Lucee alike. --->
		<cfset found = reFindNoCase("<code>([\s\S]*?)</code>", out, 1, true)>
		<cfif not found.pos[1]><cfbreak></cfif>
		<cfset code = mid(out, found.pos[2], found.len[2])>
		<!--- Raw tags in the code (<cfset ...>) are shown as text; code already written with &lt; stays as it is. --->
		<cfif find("<", code)>
			<cfset code = replace(replace(replace(code, "&", "&amp;", "all"), "<", "&lt;", "all"), ">", "&gt;", "all")>
		</cfif>
		<cfset arrayAppend(blocks, '<pre class="language-markup"><code>' & code & '</code></pre>')>
		<cfset out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & "%%galaxieCode" & arrayLen(blocks) & "%%" & mid(out, found.pos[1] + found.len[1], len(out))>
	</cfloop>
	<!--- Plain text (no paragraphs, breaks, lists, headings or divs of its own): blank lines make paragraphs, single line breaks stay. --->
	<cfif len(trim(out)) and not reFindNoCase("<(p|br|div|ul|ol|h[1-6]|table|blockquote)[\s>/]", out)>
		<cfset out = replace(out, chr(13), "", "all")>
		<cfset local.parts = []>
		<cfloop array="#listToArray(reReplace(out, "\n\s*\n", chr(30), "all"), chr(30))#" index="local.part">
			<cfif len(trim(local.part))>
				<cfset arrayAppend(local.parts, reFind("^\s*%%galaxieCode\d+%%\s*$", local.part) ? trim(local.part) : "<p>" & replace(trim(local.part), chr(10), "<br>", "all") & "</p>")>
			</cfif>
		</cfloop>
		<cfset out = arrayToList(local.parts, chr(10))>
	</cfif>
	<cfloop from="#arrayLen(blocks)#" to="1" step="-1" index="i">
		<cfset out = replace(out, "%%galaxieCode" & i & "%%", blocks[i], "all")>
	</cfloop>
	<cfreturn out>
</cffunction>

<cffunction name="describe" access="private" returntype="string" output="false" hint="The entry's summary, else the start of its text.">
	<cfargument name="summary" type="string" required="true">
	<cfargument name="body" type="string" required="true">
	<cfset var text = len(trim(arguments.summary)) ? arguments.summary : arguments.body>
	<cfset text = trim(reReplace(reReplace(text, "<[^>]*>", " ", "all"), "\s+", " ", "all"))>
	<cfif len(text) gt 160>
		<cfset text = left(text, 157)>
		<cfset text = reReplace(text, "\s+\S*$", "") & "...">
	</cfif>
	<cfreturn text>
</cffunction>

<cffunction name="columnOr" access="private" returntype="string" output="false" hint="A column's value, or the default when this BlogCFC version doesn't have the column.">
	<cfargument name="q" type="query" required="true">
	<cfargument name="column" type="string" required="true">
	<cfargument name="row" type="numeric" required="true">
	<cfargument name="default" type="string" required="false" default="">
	<cfif listFindNoCase(arguments.q.columnList, arguments.column)>
		<cfreturn toString(arguments.q[arguments.column][arguments.row])>
	</cfif>
	<cfreturn arguments.default>
</cffunction>

<cffunction name="bitOf" access="private" returntype="string" output="false">
	<cfargument name="value" type="string" required="true">
	<cfreturn (isBoolean(arguments.value) and arguments.value) ? "1" : "0">
</cffunction>

<cffunction name="isoDate" access="private" returntype="string" output="false">
	<cfargument name="value" type="any" required="true">
	<cfreturn isDate(arguments.value) ? dateTimeFormat(arguments.value, "yyyy-mm-dd'T'HH:nn:ss") : isoNow()>
</cffunction>

<cffunction name="isoNow" access="private" returntype="string" output="false">
	<cfreturn dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss")>
</cffunction>

</cfcomponent>
