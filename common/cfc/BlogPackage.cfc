<cfcomponent displayName="BlogPackage" output="false" hint="Galaxie Blog packages (2026-11-17, owner): one zip format for backups, moving a blog to another server or database, and importing from other blog software. A package is a zip with content.json (the rows) and files/ (the pictures the posts use). Galaxie writes one with exportPackage(); the importers for other software (BlogCFC, WordPress, Wix...) write the same content.json, so one importer (openPackage, importStep) brings every source in. Stage 1 is the content: categories, tags, pictures, posts and pages, their links, commenters and comments. Run an import again and it updates what it brought in before instead of adding it twice: rows are matched by their UUID (or, for pictures and commenters, by address).">

<!---
	content.json
	{
		"format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": "5.07", "created": "2026-11-17T20:15:00",
		"source": { "type": "galaxie" | "blogcfc" | "wordpress" | ..., "title": "...", "url": "..." },
		"authors":    [ { "key", "userName", "displayName", "fullName", "firstName", "lastName", "email", "website", "biography" } ],
		"categories": [ { "key", "parentKey", "fields": { Category columns } } ],
		"tags":       [ { "key", "fields": { Tag columns } } ],
		"media":      [ { "key", "mediaType", "mimeType", "fields": { Media columns } } ],
		"posts":      [ { "key", "authorKey", "enclosureKey", "categories": [keys], "tags": [keys], "related": [keys], "assets": [keys], "oldUrls": [...], "fields": { Post columns } } ],
		"commenters": [ { "key", "fields": { Commenter columns } } ],
		"comments":   [ { "key", "postKey", "parentKey", "commenterKey", "authorKey", "fields": { Comment columns } } ],
		"files":      [ "enclosures/picture.webp", ... ],
		"memberGroups": { "id1": "Board" }
	}
	"fields" holds the table's own columns by their Galaxie names; ids and references are left out and travel as keys instead.
	A source that doesn't have a column leaves it out and the column keeps its default. Columns the receiving blog doesn't have
	are skipped, so an older or newer package still imports. Addresses of the blog's own pictures are written as
	{{galaxie-enclosures}}/name.webp and become the receiving blog's address on import.
--->

<cfset variables.formatVersion = 1>
<cfset variables.enclosureToken = "{{galaxie-enclosures}}/">
<!--- Rows per import request: small enough to finish well inside a request timeout. --->
<cfset variables.batch = { categories: 200, tags: 200, media: 100, files: 40, downloads: 5, posts: 20, links: 50, commenters: 200, comments: 200, parents: 500 }>
<!--- A picture downloaded from the old site (downloads step) may be at most this big. --->
<cfset variables.maxDownloadBytes = 25 * 1024 * 1024>
<!--- Only these files are ever written into enclosures/ from a package: pictures, video, sound and documents. Never code. --->
<cfset variables.allowedExtensions = "jpg,jpeg,png,gif,webp,avif,svg,bmp,ico,mp4,webm,ogg,ogv,mp3,wav,m4a,vtt,pdf,txt,zip">
<!--- Pictures are copied and downloaded before the picture records and posts are written, so a picture that couldn't be downloaded keeps its old address in them. --->
<cfset variables.steps = ["categories", "tags", "files", "downloads", "media", "posts", "links", "commenters", "comments", "parents", "finish"]>

<!--- The table columns that are references or ids: never copied as plain fields. --->
<cfset variables.skipColumns = {
	"Category": "CategoryId,BlogRef,ParentCategoryRef",
	"Tag": "TagId,BlogRef",
	"Media": "MediaId,MediaTypeRef,MimeTypeRef",
	"Post": "PostId,BlogRef,UserRef,EnclosureMediaRef,EnclosureMapRef,EnclosureCarouselRef",
	"Commenter": "CommenterId",
	"Comment": "CommentId,BlogRef,PostRef,UserRef,CommenterRef,ParentCommentRef"
}>

<cffunction name="init" access="public" returntype="any" output="false">
	<cfreturn this>
</cffunction>

<!--- //***********************************************************************************************
	Export: this blog's content as a package
//************************************************************************************************--->

<cffunction name="buildPackage" access="public" returntype="struct" output="false" hint="This blog's content as a package struct, without writing anything: { pkg, files } (files: the enclosures/ paths the content mentions). postId: only that post or page (Download this post, and the copy kept when a post is deleted, 2026-11-18).">
	<cfargument name="postId" type="numeric" required="false" default="0">
	<cfset var pkg = { "format": "galaxie-blog-package", "formatVersion": variables.formatVersion, "galaxieVersion": application.blog.getVersion(),
		"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
		"source": { "type": "galaxie", "title": application.BlogDbObj.getBlogTitle(), "url": application.blogHostUrl } }>
	<cfset var blogId = application.BlogDbObj.getBlogId()>
	<cfset var q = "">
	<cfset var row = "">
	<cfset var item = "">
	<cfset var files = {}>
	<cfset var linkQ = "">

	<!--- Authors: everyone who wrote a post or a comment as a user. Never passwords or anything that signs in. --->
	<cfset pkg["authors"] = []>
	<cfset q = queryExecute("SELECT UserId, UserName, DisplayName, FullName, FirstName, LastName, Email, Website, Biography FROM Users WHERE BlogRef = :blogId ORDER BY UserId", { blogId: intParam(blogId) })>
	<cfloop query="q">
		<cfset arrayAppend(pkg.authors, { "key": "user:" & q.UserId, "userName": toString(q.UserName), "displayName": toString(q.DisplayName), "fullName": toString(q.FullName),
			"firstName": toString(q.FirstName), "lastName": toString(q.LastName), "email": toString(q.Email), "website": toString(q.Website), "biography": toString(q.Biography) })>
	</cfloop>

	<!--- Categories and tags --->
	<cfset pkg["categories"] = []>
	<cfset q = queryExecute("SELECT * FROM Category WHERE BlogRef = :blogId ORDER BY CategoryId", { blogId: intParam(blogId) })>
	<cfloop query="q">
		<cfset row = rowFields(q, q.currentRow, "Category")>
		<cfset arrayAppend(pkg.categories, { "key": keyFor(q.CategoryUuid, "category:" & q.CategoryId), "parentKey": val(q.ParentCategoryRef) ? "id:" & q.ParentCategoryRef : "", "fields": row })>
	</cfloop>
	<!--- The parent is written as id:<CategoryId> above; turn it into the parent's key. --->
	<cfset resolveIdKeys(pkg.categories, "parentKey", "category", q, "CategoryId", "CategoryUuid")>

	<cfset pkg["tags"] = []>
	<cfset q = queryExecute("SELECT * FROM Tag WHERE BlogRef = :blogId ORDER BY TagId", { blogId: intParam(blogId) })>
	<cfloop query="q">
		<cfset arrayAppend(pkg.tags, { "key": keyFor(q.TagUuid, "tag:" & q.TagId), "fields": rowFields(q, q.currentRow, "Tag") })>
	</cfloop>

	<!--- Posts and pages --->
	<cfset pkg["posts"] = []>
	<cfset var posts = arguments.postId
		? queryExecute("SELECT * FROM Post WHERE BlogRef = :blogId AND PostId = :postId", { blogId: intParam(blogId), postId: intParam(arguments.postId) })
		: queryExecute("SELECT * FROM Post WHERE BlogRef = :blogId ORDER BY PostId", { blogId: intParam(blogId) })>
	<cfset var postKeys = {}>
	<cfloop query="posts">
		<cfset postKeys[posts.PostId] = keyFor(posts.PostUuid, "post:" & posts.PostId)>
	</cfloop>
	<cfset var mediaIds = {}>
	<cfloop query="posts">
		<cfset item = { "key": postKeys[posts.PostId], "authorKey": val(posts.UserRef) ? "user:" & posts.UserRef : "",
			"enclosureKey": val(posts.EnclosureMediaRef) ? "media:" & posts.EnclosureMediaRef : "",
			"categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [], "fields": rowFields(posts, posts.currentRow, "Post") }>
		<cfif val(posts.EnclosureMediaRef)><cfset mediaIds[posts.EnclosureMediaRef] = true></cfif>
		<cfset arrayAppend(pkg.posts, item)>
	</cfloop>
	<!--- Each post's categories, tags, related posts and pictures, read once per table. --->
	<cfset var byPost = {}>
	<cfloop array="#pkg.posts#" index="item"><cfset byPost[item.key] = item></cfloop>
	<cfset linkQ = queryExecute("SELECT l.PostRef, c.CategoryId, c.CategoryUuid FROM PostCategoryLookup l INNER JOIN Category c ON c.CategoryId = l.CategoryRef INNER JOIN Post p ON p.PostId = l.PostRef WHERE p.BlogRef = :blogId", { blogId: intParam(blogId) })>
	<cfloop query="linkQ">
		<cfif structKeyExists(postKeys, linkQ.PostRef)><cfset arrayAppend(byPost[postKeys[linkQ.PostRef]].categories, keyFor(linkQ.CategoryUuid, "category:" & linkQ.CategoryId))></cfif>
	</cfloop>
	<cfset linkQ = queryExecute("SELECT l.PostRef, t.TagId, t.TagUuid FROM PostTagLookup l INNER JOIN Tag t ON t.TagId = l.TagRef INNER JOIN Post p ON p.PostId = l.PostRef WHERE p.BlogRef = :blogId", { blogId: intParam(blogId) })>
	<cfloop query="linkQ">
		<cfif structKeyExists(postKeys, linkQ.PostRef)><cfset arrayAppend(byPost[postKeys[linkQ.PostRef]].tags, keyFor(linkQ.TagUuid, "tag:" & linkQ.TagId))></cfif>
	</cfloop>
	<cfset linkQ = queryExecute("SELECT r.PostRef, r.RelatedPostRef FROM RelatedPost r INNER JOIN Post p ON p.PostId = r.PostRef WHERE p.BlogRef = :blogId", { blogId: intParam(blogId) })>
	<cfloop query="linkQ">
		<cfif structKeyExists(postKeys, linkQ.PostRef) and structKeyExists(postKeys, linkQ.RelatedPostRef)><cfset arrayAppend(byPost[postKeys[linkQ.PostRef]].related, postKeys[linkQ.RelatedPostRef])></cfif>
	</cfloop>
	<!--- Old addresses (imported from WordPress or another blog) travel with their post, so a backup keeps the redirects. --->
	<cftry>
		<cfset linkQ = queryExecute("SELECT o.PostRef, o.OldPath FROM PostOldUrl o WHERE o.BlogRef = :blogId", { blogId: intParam(blogId) })>
		<cfloop query="linkQ">
			<cfif structKeyExists(postKeys, linkQ.PostRef)><cfset arrayAppend(byPost[postKeys[linkQ.PostRef]].oldUrls, linkQ.OldPath)></cfif>
		</cfloop>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfset linkQ = queryExecute("SELECT m.PostRef, m.MediaRef FROM PostMedia m INNER JOIN Post p ON p.PostId = m.PostRef WHERE p.BlogRef = :blogId", { blogId: intParam(blogId) })>
	<cfloop query="linkQ">
		<cfif structKeyExists(postKeys, linkQ.PostRef) and val(linkQ.MediaRef)>
			<cfset arrayAppend(byPost[postKeys[linkQ.PostRef]].assets, "media:" & linkQ.MediaRef)>
			<cfset mediaIds[linkQ.MediaRef] = true>
		</cfif>
	</cfloop>

	<!--- One post: only the authors, categories (with their parents) and tags it uses. --->
	<cfif arguments.postId>
		<cfset local.usedCats = {}>
		<cfset local.usedTags = {}>
		<cfloop array="#pkg.posts#" index="item">
			<cfloop array="#item.categories#" index="local.k"><cfset local.usedCats[local.k] = true></cfloop>
			<cfloop array="#item.tags#" index="local.k"><cfset local.usedTags[local.k] = true></cfloop>
		</cfloop>
		<cfset local.catByKey = {}>
		<cfloop array="#pkg.categories#" index="item"><cfset local.catByKey[item.key] = item></cfloop>
		<cfloop collection="#duplicate(local.usedCats)#" item="local.k">
			<cfset local.walk = local.k>
			<cfloop condition="structKeyExists(local.catByKey, local.walk) and len(local.catByKey[local.walk].parentKey) and not structKeyExists(local.usedCats, local.catByKey[local.walk].parentKey)">
				<cfset local.walk = local.catByKey[local.walk].parentKey>
				<cfset local.usedCats[local.walk] = true>
			</cfloop>
		</cfloop>
		<cfset pkg.categories = arrayFilter(pkg.categories, function (x) { return structKeyExists(usedCats, x.key); })>
		<cfset pkg.tags = arrayFilter(pkg.tags, function (x) { return structKeyExists(usedTags, x.key); })>
	</cfif>

	<!--- The pictures the posts point at --->
	<cfset pkg["media"] = []>
	<cfif structCount(mediaIds)>
		<cfset q = queryExecute("SELECT m.*, t.MediaTypeStrId AS PackageMediaType, mt.MimeType AS PackageMimeType FROM Media m LEFT JOIN MediaType t ON t.MediaTypeId = m.MediaTypeRef LEFT JOIN MimeType mt ON mt.MimeTypeId = m.MimeTypeRef WHERE m.MediaId IN (" & listQualifyIds(structKeyList(mediaIds)) & ") ORDER BY m.MediaId")>
		<cfloop query="q">
			<cfset arrayAppend(pkg.media, { "key": "media:" & q.MediaId, "mediaType": toString(q.PackageMediaType), "mimeType": toString(q.PackageMimeType), "fields": rowFields(q, q.currentRow, "Media") })>
		</cfloop>
	</cfif>

	<!--- Commenters and comments --->
	<cfset pkg["commenters"] = []>
	<cfset pkg["comments"] = []>
	<cfset var comments = queryExecute("SELECT c.* FROM Comment c WHERE c.BlogRef = :blogId ORDER BY c.CommentId", { blogId: intParam(blogId) })>
	<cfset var commentKeys = {}>
	<cfset var commenterIds = {}>
	<cfloop query="comments">
		<cfset commentKeys[comments.CommentId] = keyFor(comments.CommentUuid, "comment:" & comments.CommentId)>
		<cfif val(comments.CommenterRef)><cfset commenterIds[comments.CommenterRef] = true></cfif>
	</cfloop>
	<cfloop query="comments">
		<cfif structKeyExists(postKeys, comments.PostRef)>
			<cfset arrayAppend(pkg.comments, { "key": commentKeys[comments.CommentId], "postKey": postKeys[comments.PostRef],
				"parentKey": (val(comments.ParentCommentRef) and structKeyExists(commentKeys, comments.ParentCommentRef)) ? commentKeys[comments.ParentCommentRef] : "",
				"commenterKey": val(comments.CommenterRef) ? "commenter:" & comments.CommenterRef : "",
				"authorKey": val(comments.UserRef) ? "user:" & comments.UserRef : "",
				"fields": rowFields(comments, comments.currentRow, "Comment") })>
		</cfif>
	</cfloop>
	<cfif structCount(commenterIds)>
		<cfset q = queryExecute("SELECT * FROM Commenter WHERE CommenterId IN (" & listQualifyIds(structKeyList(commenterIds)) & ") ORDER BY CommenterId")>
		<cfloop query="q">
			<cfset arrayAppend(pkg.commenters, { "key": "commenter:" & q.CommenterId, "fields": rowFields(q, q.currentRow, "Commenter") })>
		</cfloop>
	</cfif>

	<cfif arguments.postId>
		<cfset local.usedAuthors = {}>
		<cfloop list="posts,comments" index="local.part">
			<cfloop array="#pkg[local.part]#" index="item"><cfif len(item.authorKey ?: "")><cfset local.usedAuthors[item.authorKey] = true></cfif></cfloop>
		</cfloop>
		<cfset pkg.authors = arrayFilter(pkg.authors, function (x) { return structKeyExists(usedAuthors, x.key); })>
	</cfif>

	<cfset pkg["memberGroups"] = groupNames(pkg.posts)>

	<!--- Every picture under enclosures/ that a post, page, picture row or comment mentions. --->
	<cfloop list="posts,media,comments" index="local.part">
		<cfloop array="#pkg[local.part]#" index="item">
			<cfloop collection="#item.fields#" item="local.col">
				<cfif isSimpleValue(item.fields[local.col]) and findNoCase("enclosures", item.fields[local.col])>
					<cfset item.fields[local.col] = tokenizeEnclosures(item.fields[local.col], files)>
				</cfif>
			</cfloop>
		</cfloop>
	</cfloop>
	<cfset pkg["files"] = listToArray(listSort(structKeyList(files, chr(10)), "textnocase", "asc", chr(10)), chr(10))>
	<cfset pkg["extraFiles"] = extraFilesFor(pkg.files, files)>
	<cfreturn { pkg: pkg, files: files }>
</cffunction>

<cffunction name="extraFilesFor" access="private" returntype="array" output="false" hint="What Galaxie made from the pictures when they were uploaded: the JPG or PNG beside a WebP, the front page card and the share pictures. Posts don't mention them by name, so a restored blog would be without them.">
	<cfargument name="rels" type="array" required="true">
	<cfargument name="known" type="struct" required="true">
	<cfset var root = enclosureFolder() & "/">
	<cfset var out = {}>
	<cfset var rel = "">
	<cfloop array="#arguments.rels#" index="rel">
		<cfset local.inner = mid(rel, len("enclosures/") + 1, len(rel))>
		<cfif reFindNoCase("\.(jpe?g|png|webp|gif)$", local.inner) and not isMadePicture(local.inner)>
			<cfset local.base = reReplace(local.inner, "\.[^.]+$", "")>
			<cfset local.places = [local.base, "cards/" & listLast(local.base, "/")]>
			<cfloop list="facebook,twitter,pinterest,classic,google/16_9,google/4_3,google/1_1" index="local.folder"><cfset arrayAppend(local.places, local.folder & "/" & local.base)></cfloop>
			<cfloop array="#local.places#" index="local.place">
				<!--- A different picture may have the same name with another ending, so only a WebP's own JPG or PNG comes along. --->
				<cfif local.place neq local.base or reFindNoCase("\.webp$", local.inner)>
					<cfloop list="jpg,jpeg,png,webp,gif" index="local.ending">
						<cfset local.extra = "enclosures/" & local.place & "." & local.ending>
						<cfif not structKeyExists(arguments.known, local.extra) and not structKeyExists(out, local.extra) and isSafeEnclosurePath(local.extra) and fileExists(root & local.place & "." & local.ending)>
							<cfset out[local.extra] = true>
						</cfif>
					</cfloop>
				</cfif>
			</cfloop>
		</cfif>
	</cfloop>
	<cfreturn listToArray(structKeyList(out, chr(10)), chr(10))>
</cffunction>

<cffunction name="isMadePicture" access="private" returntype="boolean" output="false" hint="Is this one of the pictures Galaxie made from another one (a thumbnail, card or share picture)?">
	<cfargument name="inner" type="string" required="true" hint="The path inside enclosures/.">
	<cfreturn reFindNoCase("^(thumbnails|cards|facebook|twitter|pinterest|classic|google|instagram|linkedin|lowres|mediumres|preview|temp)/", arguments.inner) gt 0>
</cffunction>

<cffunction name="exportPackage" access="public" returntype="struct" output="false" hint="Writes this blog's content to a zip in the server's temp folder. Returns { path, fileName, counts }. The caller sends it and the zip is deleted. postId: only that post or page (2026-11-18).">
	<cfargument name="postId" type="numeric" required="false" default="0">
	<cfset var built = buildPackage(arguments.postId)>
	<cfset var pkg = built.pkg>
	<cfset var work = getTempDirectory() & "galaxie-export-" & createUUID()>
	<cfset var zipPath = "">
	<cfset var rel = "">
	<cfset var fileName = "galaxie-" & reReplace(lCase(application.BlogDbObj.getBlogTitle()), "[^a-z0-9]+", "-", "all") & "-" & dateFormat(application.blog.blogNow(), "yyyy-mm-dd") & ".zip">
	<cfif arguments.postId and arrayLen(pkg.posts)>
		<cfset local.isPage = structKeyExists(pkg.posts[1].fields, "IsPage") and isBoolean(pkg.posts[1].fields.IsPage) and pkg.posts[1].fields.IsPage>
		<cfset fileName = "galaxie-" & (local.isPage ? "page" : "post") & "-" & left(reReplace(lCase(pkg.posts[1].fields.PostAlias ?: "post"), "[^a-z0-9]+", "-", "all"), 80) & "-" & dateFormat(application.blog.blogNow(), "yyyy-mm-dd") & ".zip">
	</cfif>

	<!--- Write it --->
	<cfdirectory action="create" directory="#work#/files/enclosures" recurse="true">
	<cffile action="write" file="#work#/content.json" output="#serializeJSON(pkg)#" charset="utf-8">
	<cfset var enclosureRoot = enclosureFolder()>
	<cfset var copied = 0>
	<cfloop array="#listForStep(pkg, 'files')#" index="rel">
		<cfset local.from = enclosureRoot & "/" & mid(rel, len("enclosures/") + 1, len(rel))>
		<cfif fileExists(local.from)>
			<cfset local.to = work & "/files/" & rel>
			<cfif not directoryExists(getDirectoryFromPath(local.to))><cfdirectory action="create" directory="#getDirectoryFromPath(local.to)#" recurse="true"></cfif>
			<cffile action="copy" source="#local.from#" destination="#local.to#">
			<cfif structKeyExists(built.files, rel)><cfset copied++></cfif>
		</cfif>
	</cfloop>
	<cfset zipPath = getTempDirectory() & "galaxie-export-" & createUUID() & ".zip">
	<cfzip action="zip" file="#zipPath#" source="#work#" recurse="true" overwrite="true">
	<cfdirectory action="delete" directory="#work#" recurse="true">
	<cfreturn { path: zipPath, fileName: fileName, counts: countsOf(pkg, copied) }>
</cffunction>

<!--- //***********************************************************************************************
	Import: open a package, preview it, then bring it in a batch at a time
//************************************************************************************************--->

<cffunction name="savePart" access="public" returntype="numeric" output="false" hint="Adds one piece to a file that's uploaded in pieces (a server may refuse a big upload, IIS over 30 MB). Returns how much of the file is here now; a piece that doesn't start there isn't added.">
	<cfargument name="uploadId" type="string" required="true">
	<cfargument name="offset" type="numeric" required="true">
	<cfargument name="partPath" type="string" required="true">
	<cfset var path = uploadPath(arguments.uploadId)>
	<cfset var old = "">
	<cfset var size = 0>
	<cfif arguments.offset eq 0>
		<!--- Uploads that were never finished: gone after two days. --->
		<cftry>
			<cfdirectory action="list" directory="#getTempDirectory()#" filter="galaxie-upload-*" type="file" name="old">
			<cfloop query="old">
				<cfif dateDiff("d", old.dateLastModified, now()) ge 2><cfset fileDelete(old.directory & "/" & old.name)></cfif>
			</cfloop>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfif fileExists(path)><cfset fileDelete(path)></cfif>
	<cfelseif fileExists(path)>
		<cfset size = getFileInfo(path).size>
	</cfif>
	<cfif size neq arguments.offset><cfreturn size></cfif>
	<cfif size>
		<cfset fileAppend(path, fileReadBinary(arguments.partPath))>
	<cfelse>
		<cffile action="copy" source="#arguments.partPath#" destination="#path#">
	</cfif>
	<cfreturn getFileInfo(path).size>
</cffunction>

<cffunction name="uploadPath" access="public" returntype="string" output="false" hint="Where a file uploaded in pieces is put together.">
	<cfargument name="uploadId" type="string" required="true">
	<cfif not reFind("^[a-f0-9]{32}$", arguments.uploadId)><cfthrow type="GalaxiePackage" message="Unknown upload."></cfif>
	<cfreturn replace(getTempDirectory(), "\", "/", "all") & "galaxie-upload-" & arguments.uploadId>
</cffunction>

<cffunction name="openPackage" access="public" returntype="struct" output="false" hint="Unpacks an uploaded package into a job folder (only content.json and pictures under files/enclosures; nothing else in the zip is written anywhere) and returns { jobId, preview }.">
	<cfargument name="zipPath" type="string" required="true">
	<cfset var jobId = lCase(replace(createUUID(), "-", "", "all"))>
	<cfset var work = jobFolder(jobId)>
	<cfset var entries = "">
	<cfset var pkg = "">
	<cfset var name = "">
	<cfset var rel = "">
	<cfset var old = "">
	<!--- Packages opened more than two days ago and never imported (or finished): their folders go. --->
	<cftry>
		<cfdirectory action="list" directory="#getTempDirectory()#" filter="galaxie-import-*" type="dir" name="old">
		<cfloop query="old">
			<cfif dateDiff("d", old.dateLastModified, now()) ge 2 and reFind("^galaxie-import-[a-f0-9]{32}$", old.name)>
				<cfdirectory action="delete" directory="#old.directory#/#old.name#" recurse="true">
			</cfif>
		</cfloop>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfdirectory action="create" directory="#work#/files" recurse="true">
	<cfzip action="list" file="#arguments.zipPath#" name="entries">
	<cfloop query="entries">
		<cfset name = replace(entries.name, "\", "/", "all")>
		<cfif not len(name) or right(name, 1) eq "/" or listFindNoCase("dir,directory", entries.type)><cfcontinue></cfif>
		<cfif name eq "content.json">
			<cfzip action="unzip" file="#arguments.zipPath#" destination="#work#" entrypath="#entries.name#" overwrite="true">
		<cfelseif left(name, 17) eq "files/enclosures/" and isSafeEnclosurePath(mid(name, 7, len(name)))>
			<cfset rel = mid(name, 7, len(name))>
			<cfif not directoryExists(getDirectoryFromPath(work & "/files/" & rel))><cfdirectory action="create" directory="#getDirectoryFromPath(work & '/files/' & rel)#" recurse="true"></cfif>
			<cfzip action="unzip" file="#arguments.zipPath#" destination="#work#" entrypath="#entries.name#" overwrite="true">
		</cfif>
	</cfloop>
	<cfif not fileExists(work & "/content.json")>
		<cfdirectory action="delete" directory="#work#" recurse="true">
		<cfthrow type="GalaxiePackage" message="This zip isn't a Galaxie Blog package: it has no content.json.">
	</cfif>
	<cfset pkg = readPackage(jobId)>
	<cfset saveState(jobId, { "step": 1, "index": 1, "maps": { "categories": {}, "tags": {}, "media": {}, "posts": {}, "commenters": {}, "comments": {}, "authors": {} },
		"done": {}, "notes": [], "started": dateTimeFormat(now(), "yyyy-mm-dd'T'HH:nn:ss"), "finished": false })>
	<cfreturn { jobId: jobId, preview: previewOf(pkg) }>
</cffunction>

<cffunction name="openContent" access="public" returntype="struct" output="false" hint="For the importers of other software: starts a job from a content struct they built (no zip), with files they already copied into the job folder's files/enclosures. Returns { jobId, preview }.">
	<cfargument name="pkg" type="struct" required="true">
	<cfargument name="jobId" type="string" required="false" default="">
	<cfset var id = len(arguments.jobId) ? arguments.jobId : lCase(replace(createUUID(), "-", "", "all"))>
	<cfset var work = jobFolder(id)>
	<cfif not directoryExists(work & "/files")><cfdirectory action="create" directory="#work#/files" recurse="true"></cfif>
	<cffile action="write" file="#work#/content.json" output="#serializeJSON(arguments.pkg)#" charset="utf-8">
	<!--- The importer's own notes (eg. pictures it couldn't find) start the summary. --->
	<cfset saveState(id, { "step": 1, "index": 1, "maps": { "categories": {}, "tags": {}, "media": {}, "posts": {}, "commenters": {}, "comments": {}, "authors": {} },
		"done": {}, "notes": isArray(arguments.pkg.notes ?: "") ? arguments.pkg.notes : [], "started": dateTimeFormat(now(), "yyyy-mm-dd'T'HH:nn:ss"), "finished": false })>
	<cfreturn { jobId: id, preview: previewOf(readPackage(id)) }>
</cffunction>

<cffunction name="newJobFolder" access="public" returntype="string" output="false" hint="A new job id; its folder (with files/enclosures) is made. For importers that copy pictures in before calling openContent.">
	<cfset var id = lCase(replace(createUUID(), "-", "", "all"))>
	<cfdirectory action="create" directory="#jobFolder(id)#/files/enclosures" recurse="true">
	<cfreturn id>
</cffunction>

<cffunction name="jobFilesFolder" access="public" returntype="string" output="false">
	<cfargument name="jobId" type="string" required="true">
	<cfreturn jobFolder(arguments.jobId) & "/files">
</cffunction>

<cffunction name="importStep" access="public" returntype="struct" output="false" hint="Does the next batch of an import. Call it until finished is true. Returns { finished, step, stepLabel, percent, counts, notes }. With makeWebp it stops once, when the pictures are in and the posts aren't yet, and returns the pictures without a WebP copy (pictures); the window makes them and calls again with webpDone.">
	<cfargument name="jobId" type="string" required="true">
	<cfargument name="makeWebp" type="boolean" required="false" default="false">
	<cfargument name="webpDone" type="boolean" required="false" default="false">
	<cfset var pkg = readPackage(arguments.jobId)>
	<cfset var state = loadState(arguments.jobId)>
	<cfset var stepName = "">
	<cfset var list = []>
	<cfset var size = 0>
	<cfset var last = 0>
	<cfset var i = 0>
	<cfset var started = getTickCount()>
	<!--- The authors travel with the state while it runs, for authorId(); saveState leaves them out. --->
	<cfset state["authors"] = pkg.authors>
	<cfset state["allowedHosts"] = isArray(pkg.source.downloadHosts ?: "") ? pkg.source.downloadHosts : []>
	<cfset state["memberGroups"] = isStruct(pkg.memberGroups ?: "") ? pkg.memberGroups : {}>
	<cfset state["keepGroupIds"] = not isStruct(pkg.memberGroups ?: "") and (pkg.source.url ?: "") eq application.blogHostUrl>
	<!--- Makes the groups' tables before a transaction starts. --->
	<cfif structCount(state.memberGroups) and structKeyExists(application, "memberGroups")><cfset application.memberGroups.getGroups()></cfif>
	<cfif state.finished><cfreturn progressOf(state, pkg)></cfif>
	<cfsetting requesttimeout="300">
	<!--- Several small batches per request while there's time: fewer round trips, still well inside the timeout. --->
	<cfloop condition="not state.finished and getTickCount() - started lt 15000">
		<cfset stepName = variables.steps[state.step]>
		<cfif stepName eq "media" and arguments.makeWebp and not structKeyExists(state, "webp")>
			<cfif not arguments.webpDone>
				<cfset saveState(arguments.jobId, state)>
				<cfset local.answer = progressOf(state, pkg)>
				<cfset local.answer["pictures"] = webpCandidates(pkg, false)>
				<cfreturn local.answer>
			</cfif>
			<!--- The addresses to use instead, as the posts and picture records are written. --->
			<cfset state["webp"] = {}>
			<cfloop array="#webpCandidates(pkg, true)#" index="local.picture">
				<cfset state.webp[mid(local.picture.rel, len("enclosures/") + 1, len(local.picture.rel))] = true>
			</cfloop>
		</cfif>
		<cfif stepName eq "finish">
			<cfset finishImport(state)>
			<cfset state.finished = true>
			<cfbreak>
		</cfif>
		<cfset list = listForStep(pkg, stepName)>
		<cfset size = variables.batch[stepName]>
		<cfset last = min(arrayLen(list), state.index + size - 1)>
		<cftransaction>
			<cfloop from="#state.index#" to="#last#" index="i">
				<cfset importOne(stepName, list[i], state, arguments.jobId)>
			</cfloop>
		</cftransaction>
		<cfset state.done[stepName] = max(0, last)>
		<cfif last gte arrayLen(list)>
			<cfset state.step++>
			<cfset state.index = 1>
		<cfelse>
			<cfset state.index = last + 1>
		</cfif>
		<cfset saveState(arguments.jobId, state)>
	</cfloop>
	<cfset saveState(arguments.jobId, state)>
	<cfif state.finished>
		<cftry><cfdirectory action="delete" directory="#jobFolder(arguments.jobId)#/files" recurse="true"><cfcatch type="any"></cfcatch></cftry>
	</cfif>
	<cfreturn progressOf(state, pkg)>
</cffunction>

<cffunction name="discard" access="public" returntype="void" output="false" hint="Deletes a job's folder (a preview that wasn't imported).">
	<cfargument name="jobId" type="string" required="true">
	<cfif reFind("^[a-f0-9]{32}$", arguments.jobId) and directoryExists(jobFolder(arguments.jobId))>
		<cfdirectory action="delete" directory="#jobFolder(arguments.jobId)#" recurse="true">
	</cfif>
</cffunction>

<!--- //***********************************************************************************************
	One row of one step
//************************************************************************************************--->

<cffunction name="importOne" access="private" returntype="void" output="false">
	<cfargument name="step" type="string" required="true">
	<cfargument name="item" type="any" required="true">
	<cfargument name="state" type="struct" required="true">
	<cfargument name="jobId" type="string" required="true">
	<cfset var maps = arguments.state.maps>
	<cfset var blogId = application.BlogDbObj.getBlogId()>
	<cfset var id = 0>
	<cfset var refs = {}>
	<cfset var fields = "">
	<cfset var k = "">
	<cfswitch expression="#arguments.step#">

		<cfcase value="categories">
			<cfset fields = item.fields ?: {}>
			<cfset id = findId("Category", "CategoryId", "CategoryUuid", item.key)>
			<!--- A category with the same alias is the same category (moving a blog into one that already has "ColdFusion"): the
			package's posts go in it, and it stays as this blog has it. --->
			<cfif not id and len(fields.CategoryAlias ?: "")>
				<cfset id = scalar("SELECT MIN(CategoryId) AS v FROM Category WHERE BlogRef = :blogId AND CategoryAlias = :alias", { blogId: intParam(blogId), alias: textParam(fields.CategoryAlias) })>
				<cfif id><cfset maps.categories[item.key] = id><cfreturn></cfif>
			</cfif>
			<cfset fields["CategoryUuid"] = len(fields.CategoryUuid ?: "") ? fields.CategoryUuid : uuidFromKey(item.key)>
			<cfset id = writeRow("Category", "CategoryId", id, fields, { "BlogRef": blogId })>
			<cfset maps.categories[item.key] = id>
		</cfcase>

		<cfcase value="tags">
			<cfset fields = item.fields ?: {}>
			<cfset id = findId("Tag", "TagId", "TagUuid", item.key)>
			<cfif not id and len(fields.TagAlias ?: "")>
				<cfset id = scalar("SELECT MIN(TagId) AS v FROM Tag WHERE BlogRef = :blogId AND TagAlias = :alias", { blogId: intParam(blogId), alias: textParam(fields.TagAlias) })>
				<cfif id><cfset maps.tags[item.key] = id><cfreturn></cfif>
			</cfif>
			<cfset fields["TagUuid"] = len(fields.TagUuid ?: "") ? fields.TagUuid : uuidFromKey(item.key)>
			<cfset id = writeRow("Tag", "TagId", id, fields, { "BlogRef": blogId })>
			<cfset maps.tags[item.key] = id>
		</cfcase>

		<cfcase value="media">
			<cfset local.oldUrl = "">
			<cfset local.mimeType = item.mimeType ?: "">
			<cfset fields = untokenizeAll(item.fields ?: {}, arguments.state.failedDownloads ?: {}, arguments.state.webp ?: {})>
			<cfif structCount(arguments.state.webp ?: {}) and reFindNoCase("\.webp$", fields.MediaUrl ?: "") and not reFindNoCase("\.webp$", item.fields.MediaUrl)>
				<cfset local.oldUrl = untokenizeAll({ "u": item.fields.MediaUrl }, {}).u>
				<cfset local.mimeType = "image/webp">
				<cfset fields["MediaPath"] = urlDecode(fields.MediaUrl)>
				<cftry>
					<cfset fields["MediaSize"] = getFileInfo(localEnclosurePath(urlDecode(fields.MediaUrl))).size>
					<cfset local.size = createObject("component", application.rendererComponentPath).getLocalImageSize(urlDecode(fields.MediaUrl))>
					<cfif isNumeric(local.size.width)>
						<cfset fields["MediaWidth"] = local.size.width>
						<cfset fields["MediaHeight"] = local.size.height>
					</cfif>
					<cfcatch type="any"></cfcatch>
				</cftry>
			</cfif>
			<cfif len(fields.MediaPath ?: "")>
				<cfset fields["MediaPath"] = localEnclosurePath(fields.MediaPath)>
			</cfif>
			<cfset id = 0>
			<cfif len(fields.MediaUrl ?: "")>
				<cfset id = scalar("SELECT MIN(MediaId) AS v FROM Media WHERE MediaUrl = :url", { url: textParam(fields.MediaUrl) })>
				<!--- Imported before without a WebP copy: the same record. --->
				<cfif not id and len(local.oldUrl)>
					<cfset id = scalar("SELECT MIN(MediaId) AS v FROM Media WHERE MediaUrl = :url", { url: textParam(local.oldUrl) })>
				</cfif>
			</cfif>
			<cfset refs = {}>
			<cfif len(item.mediaType ?: "")><cfset refs["MediaTypeRef"] = scalar("SELECT MIN(MediaTypeId) AS v FROM MediaType WHERE MediaTypeStrId = :t", { t: textParam(item.mediaType) })></cfif>
			<cfif len(local.mimeType)><cfset refs["MimeTypeRef"] = scalar("SELECT MIN(MimeTypeId) AS v FROM MimeType WHERE MimeType = :t", { t: textParam(local.mimeType) })></cfif>
			<cfloop collection="#refs#" item="k"><cfif not val(refs[k])><cfset structDelete(refs, k)></cfif></cfloop>
			<cfset id = writeRow("Media", "MediaId", id, fields, refs)>
			<cfset maps.media[item.key] = id>
		</cfcase>

		<cfcase value="files">
			<cfset copyPackageFile(arguments.jobId, item, arguments.state)>
		</cfcase>

		<cfcase value="downloads">
			<cfset downloadFile(item, arguments.state)>
		</cfcase>

		<cfcase value="posts">
			<cfset fields = untokenizeAll(item.fields ?: {}, arguments.state.failedDownloads ?: {}, arguments.state.webp ?: {})>
			<cfset id = findId("Post", "PostId", "PostUuid", item.key)>
			<cfset fields["PostUuid"] = len(fields.PostUuid ?: "") ? fields.PostUuid : uuidFromKey(item.key)>
			<cfif not len(fields.PostAlias ?: "")><cfset fields["PostAlias"] = application.blog.makeAlias(fields.Title ?: "post")></cfif>
			<cfset local.wantedAlias = fields.PostAlias>
			<cfset fields["PostAlias"] = uniqueAlias(fields.PostAlias, id)>
			<cfif fields.PostAlias neq local.wantedAlias>
				<cfset note(arguments.state, """" & (fields.Title ?: local.wantedAlias) & """ is at " & fields.PostAlias & ": this blog already has something at " & local.wantedAlias & ".")>
			</cfif>
			<cfloop list="ReadAccess,Body,MoreBody" index="local.col">
				<cfif structKeyExists(fields, local.col)><cfset fields[local.col] = mapGroups(fields[local.col], arguments.state)></cfif>
			</cfloop>
			<!--- A theme only if this blog has it; otherwise the blog's own. --->
			<cfif val(fields.ThemeRef ?: 0) and not themeExists(val(fields.ThemeRef))>
				<cfset fields["ThemeRef"] = 0>
			</cfif>
			<cfset refs = { "BlogRef": blogId, "UserRef": authorId(item.authorKey ?: "", arguments.state) }>
			<cfif len(item.enclosureKey ?: "") and structKeyExists(maps.media, item.enclosureKey)><cfset refs["EnclosureMediaRef"] = maps.media[item.enclosureKey]></cfif>
			<cfset id = writeRow("Post", "PostId", id, fields, refs)>
			<cfset maps.posts[item.key] = id>
		</cfcase>

		<cfcase value="links">
			<cfif not structKeyExists(maps.posts, item.key)><cfreturn></cfif>
			<cfset id = maps.posts[item.key]>
			<cfset relink("PostCategoryLookup", "CategoryRef", id, item.categories ?: [], maps.categories)>
			<cfset relink("PostTagLookup", "TagRef", id, item.tags ?: [], maps.tags)>
			<cfset relink("RelatedPost", "RelatedPostRef", id, item.related ?: [], maps.posts)>
			<cfset relink("PostMedia", "MediaRef", id, item.assets ?: [], maps.media)>
			<cfif isArray(item.oldUrls ?: "") and arrayLen(item.oldUrls)>
				<cfset saveOldUrls(id, item.oldUrls)>
			</cfif>
		</cfcase>

		<cfcase value="commenters">
			<cfset fields = item.fields ?: {}>
			<cfset id = 0>
			<cfif len(trim(fields.Email ?: ""))>
				<cfset id = scalar("SELECT MIN(CommenterId) AS v FROM Commenter WHERE Email = :email", { email: textParam(trim(fields.Email)) })>
			</cfif>
			<!--- An existing commenter keeps their own bans and settings; only a new one gets the package's. --->
			<cfif not id>
				<cfset id = writeRow("Commenter", "CommenterId", 0, fields, {})>
			</cfif>
			<cfset maps.commenters[item.key] = id>
		</cfcase>

		<cfcase value="comments">
			<cfif not structKeyExists(maps.posts, item.postKey ?: "")>
				<cfset note(arguments.state, "A comment was skipped: its post isn't in the package.")>
				<cfreturn>
			</cfif>
			<cfset fields = untokenizeAll(item.fields ?: {}, arguments.state.failedDownloads ?: {}, arguments.state.webp ?: {})>
			<cfset id = findId("Comment", "CommentId", "CommentUuid", item.key)>
			<cfset fields["CommentUuid"] = len(fields.CommentUuid ?: "") ? fields.CommentUuid : uuidFromKey(item.key)>
			<cfset refs = { "BlogRef": blogId, "PostRef": maps.posts[item.postKey] }>
			<cfif len(item.commenterKey ?: "") and structKeyExists(maps.commenters, item.commenterKey)><cfset refs["CommenterRef"] = maps.commenters[item.commenterKey]></cfif>
			<cfif len(item.authorKey ?: "")><cfset refs["UserRef"] = authorId(item.authorKey, arguments.state, false)></cfif>
			<cfif not val(refs.UserRef ?: 0)><cfset structDelete(refs, "UserRef")></cfif>
			<cfset id = writeRow("Comment", "CommentId", id, fields, refs)>
			<cfset maps.comments[item.key] = id>
		</cfcase>

		<cfcase value="parents">
			<!--- Replies point at their parent comment, and child categories at their parent, once all of them exist. --->
			<cfif structKeyExists(item, "postKey")>
				<cfif len(item.parentKey ?: "") and structKeyExists(maps.comments, item.key) and structKeyExists(maps.comments, item.parentKey)>
					<cfset queryExecute("UPDATE Comment SET ParentCommentRef = :p WHERE CommentId = :id", { p: intParam(maps.comments[item.parentKey]), id: intParam(maps.comments[item.key]) })>
				</cfif>
			<cfelseif len(item.parentKey ?: "") and structKeyExists(maps.categories, item.key) and structKeyExists(maps.categories, item.parentKey)>
				<cfset queryExecute("UPDATE Category SET ParentCategoryRef = :p WHERE CategoryId = :id", { p: intParam(maps.categories[item.parentKey]), id: intParam(maps.categories[item.key]) })>
			</cfif>
		</cfcase>
	</cfswitch>
</cffunction>

<cffunction name="finishImport" access="private" returntype="void" output="false" hint="After the last row: the cached pages are cleared so the imported posts show.">
	<cfargument name="state" type="struct" required="true">
	<cftry><cfcache action="flush"></cfcache><cfcatch type="any"></cfcatch></cftry>
	<!--- The old addresses are read again on the next request (Application.cfc moveOldAddress). --->
	<cfset structDelete(application, "galaxieOldUrls")>
	<cfset structDelete(application, "galaxiePackageHelper")>
	<cfset arguments.state["ended"] = dateTimeFormat(now(), "yyyy-mm-dd'T'HH:nn:ss")>
</cffunction>

<!--- //***********************************************************************************************
	Rows
//************************************************************************************************--->

<cffunction name="writeRow" access="private" returntype="numeric" output="false" hint="Inserts or updates one row from package fields plus references. Only columns this blog's table has are written, each with its own type.">
	<cfargument name="table" type="string" required="true">
	<cfargument name="idColumn" type="string" required="true">
	<cfargument name="id" type="numeric" required="true" hint="0 to insert.">
	<cfargument name="fields" type="struct" required="true">
	<cfargument name="refs" type="struct" required="true">
	<cfset var cols = tableColumns(arguments.table)>
	<cfset var skip = variables.skipColumns[arguments.table] ?: "">
	<cfset var names = []>
	<cfset var params = {}>
	<cfset var name = "">
	<cfset var p = 0>
	<cfloop collection="#arguments.fields#" item="name">
		<cfif structKeyExists(cols, name) and not listFindNoCase(skip, name) and name neq arguments.idColumn>
			<cfset p++>
			<cfset arrayAppend(names, cols[name].name)>
			<cfset params["v" & p] = typedParam(arguments.fields[name], cols[name])>
		</cfif>
	</cfloop>
	<cfloop collection="#arguments.refs#" item="name">
		<cfif structKeyExists(cols, name)>
			<cfset p++>
			<cfset arrayAppend(names, cols[name].name)>
			<cfset params["v" & p] = intParam(arguments.refs[name])>
		</cfif>
	</cfloop>
	<!--- Galaxie's own default for every column the package leaves out (eg. "" for PostHeader), as a save through the post editor
	would give it: Galaxie's pages expect those columns to have a value, and Lucee stops on a missing one. --->
	<cfset var defaults = entityDefaults(arguments.table)>
	<cfif arguments.id>
		<cfset var sets = []>
		<cfset var n = 0>
		<cfloop from="1" to="#arrayLen(names)#" index="n"><cfset arrayAppend(sets, names[n] & " = :v" & n)></cfloop>
		<!--- An existing row keeps what it has; only an empty (NULL) column gets the default. --->
		<cfset n = 0>
		<cfloop collection="#defaults#" item="name">
			<cfif structKeyExists(cols, name) and not arrayFindNoCase(names, cols[name].name) and not listFindNoCase(skip, name) and name neq arguments.idColumn>
				<cfset n++>
				<cfset arrayAppend(sets, cols[name].name & " = COALESCE(" & cols[name].name & ", :d" & n & ")")>
				<cfset params["d" & n] = typedParam(defaults[name], cols[name])>
			</cfif>
		</cfloop>
		<cfif arrayLen(sets)>
			<cfset params["rowId"] = intParam(arguments.id)>
			<cfset queryExecute("UPDATE " & arguments.table & " SET " & arrayToList(sets, ", ") & " WHERE " & arguments.idColumn & " = :rowId", params)>
		</cfif>
		<cfreturn arguments.id>
	</cfif>
	<cfloop collection="#defaults#" item="name">
		<cfif structKeyExists(cols, name) and not arrayFindNoCase(names, cols[name].name) and not listFindNoCase(skip, name) and name neq arguments.idColumn>
			<cfset p++>
			<cfset arrayAppend(names, cols[name].name)>
			<cfset params["v" & p] = typedParam(defaults[name], cols[name])>
		</cfif>
	</cfloop>
	<cfquery result="local.added">
		INSERT INTO #arguments.table# (#arrayToList(names, ", ")#)
		VALUES (<cfloop from="1" to="#arrayLen(names)#" index="p"><cfif p gt 1>, </cfif><cfqueryparam attributeCollection="#params['v' & p]#"></cfloop>)
	</cfquery>
	<cfif isStruct(local.added ?: "")>
		<cfif structKeyExists(local.added, "generatedKey") and val(local.added.generatedKey)><cfreturn val(local.added.generatedKey)></cfif>
		<cfif structKeyExists(local.added, "identitycol") and val(local.added.identitycol)><cfreturn val(local.added.identitycol)></cfif>
	</cfif>
	<cfreturn scalar("SELECT MAX(" & arguments.idColumn & ") AS v FROM " & arguments.table, {})>
</cffunction>

<cffunction name="relink" access="private" returntype="void" output="false" hint="Makes a post's links in one lookup table exactly the package's (the ones this import knows; links to things the package doesn't have are left alone).">
	<cfargument name="table" type="string" required="true">
	<cfargument name="refColumn" type="string" required="true">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="keys" type="array" required="true">
	<cfargument name="map" type="struct" required="true">
	<cfset var wanted = {}>
	<cfset var key = "">
	<cfset var have = "">
	<cfset var hasDate = structKeyExists(tableColumns(arguments.table), "Date")>
	<cfloop array="#arguments.keys#" index="key">
		<cfif structKeyExists(arguments.map, key)><cfset wanted[arguments.map[key]] = true></cfif>
	</cfloop>
	<cfset have = queryExecute("SELECT " & arguments.refColumn & " AS v FROM " & arguments.table & " WHERE PostRef = :postId", { postId: intParam(arguments.postId) })>
	<cfloop query="have">
		<cfif structKeyExists(wanted, have.v)><cfset structDelete(wanted, have.v)></cfif>
	</cfloop>
	<cfloop collection="#wanted#" item="key">
		<cfif hasDate>
			<cfset queryExecute("INSERT INTO " & arguments.table & " (PostRef, " & arguments.refColumn & ", Date) VALUES (:postId, :ref, :d)", { postId: intParam(arguments.postId), ref: intParam(key), d: { value: now(), cfsqltype: "cf_sql_timestamp" } })>
		<cfelse>
			<cfset queryExecute("INSERT INTO " & arguments.table & " (PostRef, " & arguments.refColumn & ") VALUES (:postId, :ref)", { postId: intParam(arguments.postId), ref: intParam(key) })>
		</cfif>
	</cfloop>
</cffunction>

<cffunction name="findId" access="private" returntype="numeric" output="false" hint="The row with this UUID in this blog, or 0.">
	<cfargument name="table" type="string" required="true">
	<cfargument name="idColumn" type="string" required="true">
	<cfargument name="uuidColumn" type="string" required="true">
	<cfargument name="key" type="string" required="true">
	<cfset var uuid = reFindNoCase("^[A-F0-9-]{35,36}$", arguments.key) ? arguments.key : uuidFromKey(arguments.key)>
	<cfreturn scalar("SELECT MIN(" & arguments.idColumn & ") AS v FROM " & arguments.table & " WHERE " & arguments.uuidColumn & " = :uuid AND BlogRef = :blogId",
		{ uuid: textParam(uuid), blogId: intParam(application.BlogDbObj.getBlogId()) })>
</cffunction>

<cffunction name="authorId" access="private" returntype="numeric" output="false" hint="This blog's user for a package author: the same user name, else the same email, else (for posts) the person importing.">
	<cfargument name="authorKey" type="string" required="true">
	<cfargument name="state" type="struct" required="true">
	<cfargument name="fallBackToImporter" type="boolean" required="false" default="true">
	<cfset var maps = arguments.state.maps>
	<cfset var author = "">
	<cfset var a = "">
	<cfset var id = 0>
	<cfif len(arguments.authorKey) and structKeyExists(maps.authors, arguments.authorKey)>
		<cfreturn maps.authors[arguments.authorKey]>
	</cfif>
	<cfif len(arguments.authorKey)>
		<cfloop array="#arguments.state.authors ?: []#" index="a">
			<cfif a.key eq arguments.authorKey><cfset author = a></cfif>
		</cfloop>
		<cfif isStruct(author)>
			<cfif len(author.userName ?: "")>
				<cfset id = scalar("SELECT MIN(UserId) AS v FROM Users WHERE BlogRef = :blogId AND UserName = :u", { blogId: intParam(application.BlogDbObj.getBlogId()), u: textParam(author.userName) })>
			</cfif>
			<cfif not id and len(author.email ?: "")>
				<cfset id = scalar("SELECT MIN(UserId) AS v FROM Users WHERE BlogRef = :blogId AND Email = :e", { blogId: intParam(application.BlogDbObj.getBlogId()), e: textParam(author.email) })>
			</cfif>
			<cfif not id and arguments.fallBackToImporter>
				<cfset note(arguments.state, "Posts by " & (len(author.displayName ?: "") ? author.displayName : (author.userName ?: "an author")) & " are under your name: this blog has no user with that user name or email.")>
			</cfif>
		</cfif>
	</cfif>
	<cfif not id and arguments.fallBackToImporter>
		<cfset id = val(session.userId ?: 0)>
		<cfif not id><cfset id = scalar("SELECT MIN(UserId) AS v FROM Users WHERE BlogRef = :blogId", { blogId: intParam(application.BlogDbObj.getBlogId()) })></cfif>
	</cfif>
	<cfif len(arguments.authorKey)><cfset maps.authors[arguments.authorKey] = id></cfif>
	<cfreturn id>
</cffunction>

<!--- //***********************************************************************************************
	Member groups: a post or a "Show only to" block names them by id (groups:,1,4,), and another blog's ids are other groups
//************************************************************************************************--->

<cffunction name="groupNames" access="private" returntype="struct" output="false" hint="The member groups the posts mention: { 'id1': 'Board' }.">
	<cfargument name="posts" type="array" required="true">
	<cfset var names = {}>
	<cfset var used = {}>
	<cfset var item = "">
	<cfset var found = "">
	<cfset var id = "">
	<cfif not structKeyExists(application, "memberGroups")><cfreturn names></cfif>
	<cfloop array="#arguments.posts#" index="item">
		<cfloop list="ReadAccess,Body,MoreBody" index="local.col">
			<cfloop array="#reMatch('groups:,[0-9,]+', item.fields[local.col] ?: '')#" index="found">
				<cfloop list="#listRest(found, ':')#" index="id"><cfset used["id" & id] = true></cfloop>
			</cfloop>
		</cfloop>
	</cfloop>
	<cfif structCount(used)>
		<cfloop array="#application.memberGroups.getGroups()#" index="item">
			<cfif structKeyExists(used, "id" & item.groupId)><cfset names["id" & item.groupId] = item.name></cfif>
		</cfloop>
	</cfif>
	<cfreturn names>
</cffunction>

<cffunction name="mapGroups" access="private" returntype="string" output="false" hint="The value with this blog's ids for the package's member groups.">
	<cfargument name="value" type="string" required="true">
	<cfargument name="state" type="struct" required="true">
	<cfset var v = arguments.value>
	<cfset var out = "">
	<cfset var found = "">
	<cfset var ids = "">
	<cfset var id = "">
	<cfset var pos = 1>
	<!--- A package without the names: its ids are right only on the blog it came from (a deleted post brought back). --->
	<cfif not find("groups:,", v) or (arguments.state.keepGroupIds ?: false)><cfreturn v></cfif>
	<cfloop condition="true">
		<cfset found = reFind("groups:,[0-9,]+", v, pos, true)>
		<cfif not found.pos[1]><cfbreak></cfif>
		<cfset ids = "">
		<cfloop list="#mid(v, found.pos[1] + 8, found.len[1])#" index="id">
			<cfif isNumeric(id)><cfset ids = listAppend(ids, groupFor(id, arguments.state))></cfif>
		</cfloop>
		<!--- 0 is no group: only admins can read it. --->
		<cfset out &= mid(v, pos, found.pos[1] - pos) & "groups:," & (len(ids) ? ids : "0") & ",">
		<cfset pos = found.pos[1] + found.len[1]>
	</cfloop>
	<cfreturn out & mid(v, pos, len(v))>
</cffunction>

<cffunction name="groupFor" access="private" returntype="numeric" output="false" hint="This blog's group with the same name; a new, empty one when there's none. 0 when the package doesn't say which it was.">
	<cfargument name="packageId" type="string" required="true">
	<cfargument name="state" type="struct" required="true">
	<cfset var key = "id" & arguments.packageId>
	<cfset var name = arguments.state.memberGroups[key] ?: "">
	<cfset var group = "">
	<cfset var saved = "">
	<cfif not len(name) or not structKeyExists(application, "memberGroups")>
		<cfset note(arguments.state, "A post is for a member group this package doesn't name, so only you and the other admins can read it. Pick who can read it in Edit Post.")>
		<cfreturn 0>
	</cfif>
	<cfloop array="#application.memberGroups.getGroups()#" index="group">
		<cfif compareNoCase(group.name, name) eq 0><cfreturn group.groupId></cfif>
	</cfloop>
	<cfset saved = application.memberGroups.saveGroup(0, name)>
	<cfset note(arguments.state, "The member group " & name & " was added, with nobody in it yet. Choose who is in it in Member Groups.")>
	<cfreturn val(saved.groupId)>
</cffunction>

<!--- These two are functions because ColdFusion 2023 works out a { } inside a cfif before the cfswitch or cfloop around it starts,
when the values in it aren't there yet. --->
<cffunction name="themeExists" access="private" returntype="boolean" output="false">
	<cfargument name="themeId" type="numeric" required="true">
	<cfset var params = { id: intParam(arguments.themeId) }>
	<cfreturn scalar("SELECT COUNT(*) AS v FROM Theme WHERE ThemeId = :id", params) gt 0>
</cffunction>

<cffunction name="oldUrlExists" access="private" returntype="boolean" output="false">
	<cfargument name="path" type="string" required="true">
	<cfset var params = { blogId: intParam(application.BlogDbObj.getBlogId()), path: textParam(arguments.path) }>
	<cfreturn scalar("SELECT COUNT(*) AS v FROM PostOldUrl WHERE BlogRef = :blogId AND OldPath = :path", params) gt 0>
</cffunction>

<cffunction name="uniqueAlias" access="private" returntype="string" output="false" hint="The alias, with -2, -3... added when another post in this blog already has it.">
	<cfargument name="alias" type="string" required="true">
	<cfargument name="ownId" type="numeric" required="true">
	<cfset var candidate = left(arguments.alias, 100)><!--- PostAlias holds 100 --->
	<cfset var n = 1>
	<cfloop condition="aliasTaken(candidate, arguments.ownId)">
		<cfset n++>
		<cfset candidate = left(arguments.alias, 95) & "-" & n>
	</cfloop>
	<cfreturn candidate>
</cffunction>

<cffunction name="aliasTaken" access="private" returntype="boolean" output="false">
	<cfargument name="alias" type="string" required="true">
	<cfargument name="ownId" type="numeric" required="true">
	<cfreturn scalar("SELECT COUNT(*) AS v FROM Post WHERE BlogRef = :blogId AND PostAlias = :alias AND PostId <> :own",
		{ blogId: intParam(application.BlogDbObj.getBlogId()), alias: textParam(arguments.alias), own: intParam(arguments.ownId) }) gt 0>
</cffunction>

<!--- //***********************************************************************************************
	Pictures
//************************************************************************************************--->

<cffunction name="copyPackageFile" access="private" returntype="void" output="false" hint="Copies one picture from the job into this blog's enclosures folder. A file that's already there is kept.">
	<cfargument name="jobId" type="string" required="true">
	<cfargument name="rel" type="string" required="true" hint="enclosures/...">
	<cfargument name="state" type="struct" required="true">
	<cfset var from = jobFolder(arguments.jobId) & "/files/" & arguments.rel>
	<cfset var to = "">
	<cfif not isSafeEnclosurePath(arguments.rel) or not fileExists(from)><cfreturn></cfif>
	<cfset to = enclosureFolder() & "/" & mid(arguments.rel, len("enclosures/") + 1, len(arguments.rel))>
	<cfif fileExists(to)><cfreturn></cfif>
	<cfif not directoryExists(getDirectoryFromPath(to))><cfdirectory action="create" directory="#getDirectoryFromPath(to)#" recurse="true" mode="755"></cfif>
	<!--- Readable by the web server: on Linux the copy was private to ColdFusion. --->
	<cffile action="copy" source="#from#" destination="#to#" mode="644">
</cffunction>

<cffunction name="webpCandidates" access="private" returntype="array" output="false" hint="The import's JPG and PNG pictures: [{ rel, url, hero }], the ones with a WebP copy or the ones without. hero: it's a post's main picture.">
	<cfargument name="pkg" type="struct" required="true">
	<cfargument name="withCopy" type="boolean" required="true">
	<cfset var out = []>
	<cfset var rels = duplicate(arguments.pkg.files)>
	<cfset var heroes = {}>
	<cfset var rel = "">
	<cfset var item = "">
	<cfset var root = enclosureFolder() & "/">
	<cfloop array="#arguments.pkg.remoteFiles#" index="item"><cfset arrayAppend(rels, item.rel ?: "")></cfloop>
	<cfloop array="#arguments.pkg.media#" index="item"><cfset heroes["p:" & replace(urlDecode(item.fields.MediaUrl ?: ""), variables.enclosureToken, "")] = true></cfloop>
	<cfloop array="#arguments.pkg.posts#" index="item"><cfset heroes["p:" & replace(urlDecode(item.fields.HeroCoverImageUrl ?: ""), variables.enclosureToken, "")] = true></cfloop>
	<cfloop array="#rels#" index="rel">
		<cfset local.inner = mid(rel, len("enclosures/") + 1, len(rel))>
		<cfif reFindNoCase("\.(jpe?g|png)$", rel) and isSafeEnclosurePath(rel) and not isMadePicture(local.inner) and fileExists(root & local.inner)>
			<cfset local.base = reReplace(local.inner, "\.[^.]+$", "")>
			<!--- photo.jpg and photo.png would share one WebP, so those two stay as they are. --->
			<cfset local.sameName = 0>
			<cfloop list="jpg,jpeg,png" index="local.ending"><cfif fileExists(root & local.base & "." & local.ending)><cfset local.sameName++></cfif></cfloop>
			<cfif local.sameName lte 1 and fileExists(root & local.base & ".webp") eq arguments.withCopy>
				<cfset arrayAppend(out, { "rel": rel, "url": (application.baseUrl ?: "") & "/enclosures/" & replace(replace(encodeForURL(local.inner), "%2F", "/", "all"), "+", "%20", "all"), "hero": structKeyExists(heroes, "p:" & local.inner) })>
			</cfif>
		</cfif>
	</cfloop>
	<cfreturn out>
</cffunction>

<cffunction name="saveWebpCopy" access="public" returntype="boolean" output="false" hint="Puts the WebP copy the browser made next to an imported picture. Without one (Safari) the server makes it where it can. A post's main picture also gets its card and the share picture emails use, when it has none.">
	<cfargument name="jobId" type="string" required="true">
	<cfargument name="rel" type="string" required="true" hint="enclosures/...">
	<cfargument name="copyPath" type="string" required="true" hint="The uploaded WebP, or empty.">
	<cfargument name="hero" type="boolean" required="true">
	<cfset var inner = mid(arguments.rel, len("enclosures/") + 1, len(arguments.rel))>
	<cfset var picture = enclosureFolder() & "/" & inner>
	<cfset var target = reReplace(picture, "\.[^.]+$", "") & ".webp">
	<cfset var copy = arguments.copyPath>
	<cfset var start = "">
	<cfset var ImageObj = createObject("component", application.imageComponentPath)>
	<cfif not directoryExists(jobFolder(arguments.jobId)) or not isSafeEnclosurePath(arguments.rel) or not reFindNoCase("\.(jpe?g|png)$", inner) or not fileExists(picture) or fileExists(target)><cfreturn false></cfif>
	<cfif not len(copy) and application.imageEngineSupportsWebP and application.serverSupportsWebP>
		<cfset copy = ImageObj.createWebpCopy(picture)>
	</cfif>
	<cfif not len(copy)><cfreturn false></cfif>
	<!--- A WebP file starts with RIFF, its size and WEBP. --->
	<cfset start = left(binaryEncode(fileReadBinary(copy), "hex"), 24)>
	<cfif left(start, 8) neq "52494646" or right(start, 8) neq "57454250"><cfreturn false></cfif>
	<cffile action="copy" source="#copy#" destination="#target#" mode="644">
	<cfif copy neq arguments.copyPath><cfset fileDelete(copy)></cfif>
	<cfif arguments.hero>
		<cftry>
			<cfif not find("/", inner) and ImageObj.getCardImageUrl("/enclosures/" & inner) eq "/enclosures/" & inner><cfset ImageObj.createCardImage(picture)></cfif>
			<cfif structIsEmpty(application.blog.getHeroes().getShareCrop((application.baseUrl ?: "") & "/enclosures/" & inner, "classic"))>
				<cfset ImageObj.createSocialMediaImages(expandPath((application.baseUrl ?: "") & "/enclosures") & "\" & replace(inner, "/", "\", "all"), "classic")>
			</cfif>
			<cfcatch type="any"><!--- The page still has its picture. ---></cfcatch>
		</cftry>
	</cfif>
	<cfreturn true>
</cffunction>

<cffunction name="isSafeEnclosurePath" access="public" returntype="boolean" output="false" hint="enclosures/ followed by plain folder and file names with an allowed extension: no .., no drive, no code.">
	<cfargument name="rel" type="string" required="true">
	<cfset var r = replace(arguments.rel, "\", "/", "all")>
	<cfif left(r, 11) neq "enclosures/" or find("..", r) or find(":", r) or find("//", r)><cfreturn false></cfif>
	<cfif not reFind("^enclosures/[A-Za-z0-9 _.()+~-]+(/[A-Za-z0-9 _.()+~-]+)*$", r)><cfreturn false></cfif>
	<cfreturn listFindNoCase(variables.allowedExtensions, listLast(r, ".")) gt 0>
</cffunction>

<cffunction name="tokenizeEnclosures" access="private" returntype="string" output="false" hint="This blog's picture addresses become {{galaxie-enclosures}}/..., and each file is noted for the zip.">
	<cfargument name="value" type="string" required="true">
	<cfargument name="files" type="struct" required="true">
	<cfset var v = arguments.value>
	<cfset var prefixes = []>
	<cfset var prefix = "">
	<cfset var found = "">
	<cfset var pos = 1>
	<cfset var rel = "">
	<!--- Older posts can have a double slash (/blog//enclosures/). --->
	<cfset v = reReplaceNoCase(v, "([^:/])//+enclosures/", "\1/enclosures/", "all")>
	<!--- Longest first: the server's folder (a MediaPath), then the full address, then the address from the site's root. --->
	<cfset arrayAppend(prefixes, enclosureFolder() & "/")>
	<!--- The full address, also as old posts may have it: http or https, with or without www. --->
	<cfif len(application.blogHostUrl ?: "")>
		<cfset local.host = reReplaceNoCase(application.blogHostUrl, "^https?://(www\.)?", "")>
		<cfloop list="https://www.,https://,http://www.,http://" index="local.start">
			<cfset arrayAppend(prefixes, local.start & local.host & "/enclosures/")>
		</cfloop>
	</cfif>
	<!--- A Windows path to the enclosures folder: written with forward slashes so the prefix matches. --->
	<cfif find("\", v) and findNoCase(enclosureFolder(), replace(v, "\", "/", "all"))>
		<cfset v = replace(v, "\", "/", "all")>
	</cfif>
	<cfloop array="#prefixes#" index="prefix">
		<cfset v = replaceNoCase(v, prefix, variables.enclosureToken, "all")>
	</cfloop>
	<!--- The address from the site's root (/blog/enclosures/ or /enclosures/), only where an address starts: at the start, or
	after a quote, a bracket, a tag (the share pictures in a post's header), an equals sign or a space. --->
	<cfset v = reReplaceNoCase(v, "(^|[""'(=>\s])" & reEscape((application.baseUrl ?: "") & "/enclosures/"), "\1" & variables.enclosureToken, "all")>
	<!--- Note each file the value points at. --->
	<cfset pos = 1>
	<cfloop condition="true">
		<cfset found = reFind("\{\{galaxie-enclosures\}\}/([^""'<>\s?##)]+)", v, pos, true)>
		<cfif not found.pos[1]><cfbreak></cfif>
		<cfset rel = "enclosures/" & urlDecode(mid(v, found.pos[2], found.len[2]))>
		<cfif isSafeEnclosurePath(rel)><cfset arguments.files[rel] = true></cfif>
		<cfset pos = found.pos[1] + found.len[1]>
	</cfloop>
	<cfreturn v>
</cffunction>

<cffunction name="untokenizeAll" access="private" returntype="struct" output="false">
	<cfargument name="fields" type="struct" required="true">
	<cfargument name="failed" type="struct" required="false" hint="Pictures that couldn't be downloaded: { 'wix/name.jpg': 'https://old/address' }.">
	<cfargument name="webp" type="struct" required="false" default="#structNew()#" hint="Pictures with a WebP copy: { 'name.jpg': true }. The address becomes the copy's.">
	<cfset var out = duplicate(arguments.fields)>
	<cfset var failedPictures = arguments.failed ?: {}>
	<cfset var k = "">
	<cfset var rel = "">
	<cfset var target = (application.baseUrl ?: "") & "/enclosures/">
	<cfloop collection="#out#" item="k">
		<cfif isSimpleValue(out[k]) and find(variables.enclosureToken, out[k])>
			<cfloop collection="#failedPictures#" item="rel">
				<cfset out[k] = replace(out[k], variables.enclosureToken & rel, failedPictures[rel], "all")>
			</cfloop>
		</cfif>
		<!--- Not in the header, which can hold a share picture, nor for thumbnails and video covers: those stay as they were uploaded. --->
		<cfif structCount(arguments.webp) and isSimpleValue(out[k]) and find(variables.enclosureToken, out[k]) and not listFindNoCase("PostHeader,MediaThumbnailUrl,MediaVideoCoverUrl", k)>
			<cfset local.mentioned = reMatchNoCase("\{\{galaxie-enclosures\}\}/[^""'<>?##]+?\.(jpe?g|png)", out[k])>
			<cfloop array="#local.mentioned#" index="rel">
				<cfif structKeyExists(arguments.webp, urlDecode(mid(rel, len(variables.enclosureToken) + 1, len(rel))))>
					<cfset out[k] = replace(out[k], rel, reReplace(rel, "\.[^.]+$", ".webp"), "all")>
				</cfif>
			</cfloop>
		</cfif>
		<cfif isSimpleValue(out[k]) and find(variables.enclosureToken, out[k])>
			<cfset out[k] = replace(out[k], variables.enclosureToken, target, "all")>
		</cfif>
	</cfloop>
	<cfreturn out>
</cffunction>

<cffunction name="localEnclosurePath" access="private" returntype="string" output="false" hint="A picture's MediaPath on this server, from its address or the package's path.">
	<cfargument name="value" type="string" required="true">
	<cfset var v = replace(arguments.value, "\", "/", "all")>
	<cfset var marker = "/enclosures/">
	<cfset var pos = findNoCase(marker, v)>
	<cfif pos>
		<cfreturn enclosureFolder() & "/" & mid(v, pos + len(marker), len(v))>
	</cfif>
	<cfreturn arguments.value>
</cffunction>

<cffunction name="enclosureFolder" access="private" returntype="string" output="false">
	<cfreturn reReplace(replace(expandPath((application.baseUrl ?: "") & "/enclosures"), "\", "/", "all"), "/$", "")>
</cffunction>

<!--- //***********************************************************************************************
	Old addresses: an imported post's address on the old blog sends visitors (and search engines) to its new one
//************************************************************************************************--->

<cffunction name="normalizeOldPath" access="public" returntype="string" output="false" hint="How an old address is stored and looked up: the path from the site's root, lower case, without the last slash; only a ?p= or ?page_id= number is kept from the query string (WordPress's plain links). Empty when there's nothing to keep.">
	<cfargument name="address" type="string" required="true" hint="A full address or a path, with or without a query string.">
	<cfset var a = trim(arguments.address)>
	<cfset var path = "">
	<cfset var query = "">
	<cfset var keep = []>
	<cfset a = reReplaceNoCase(a, "^https?://[^/]+", "")>
	<cfset path = listFirst(a & " ", "?##")>
	<cfset path = trim(path)>
	<cfif find("?", a)>
		<cfset query = listFirst(listRest(a, "?") & " ", "##")>
		<cfset keep = reMatchNoCase("(^|&)(p|page_id)=[0-9]+", trim(query))>
	</cfif>
	<!--- A server may hand a folder-style address over as .../index.cfm; old addresses never end that way. --->
	<cfset path = reReplaceNoCase(path, "/index\.cfm$", "")>
	<cfset path = lCase(reReplace(urlDecode(path), "/+$", ""))>
	<cfif arrayLen(keep)>
		<cfreturn path & "?" & lCase(reReplace(keep[1], "^&", ""))>
	</cfif>
	<cfreturn len(path) ? path : "">
</cffunction>

<cffunction name="saveOldUrls" access="private" returntype="void" output="false">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="addresses" type="array" required="true">
	<cfset var a = "">
	<cfset var path = "">
	<cfset ensureOldUrlTable()>
	<cfloop array="#arguments.addresses#" index="a">
		<cfset path = left(normalizeOldPath(a), 500)>
		<cfif len(path) and not oldUrlExists(path)>
			<cfset queryExecute("INSERT INTO PostOldUrl (BlogRef, PostRef, OldPath, Date) VALUES (:blogId, :postId, :path, :d)",
				{ blogId: intParam(application.BlogDbObj.getBlogId()), postId: intParam(arguments.postId), path: textParam(path), d: { value: now(), cfsqltype: "cf_sql_timestamp" } })>
		</cfif>
	</cfloop>
</cffunction>

<cffunction name="ensureOldUrlTable" access="private" returntype="void" output="false" hint="Makes the PostOldUrl table the first time it's needed.">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "oldUrlTableReady")><cfreturn></cfif>
	<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("PostOldUrl", {
		sqlServer: "CREATE TABLE PostOldUrl (PostOldUrlId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, OldPath NVARCHAR(500) NOT NULL, Date DATETIME NULL)",
		mySql: "CREATE TABLE PostOldUrl (PostOldUrlId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, OldPath VARCHAR(500) NOT NULL, Date DATETIME NULL, INDEX (OldPath(190))) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE PostOldUrl (PostOldUrlId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, OldPath VARCHAR(500) NOT NULL, Date TIMESTAMP NULL)"
	})>
	<cfset variables.oldUrlTableReady = true>
</cffunction>

<!--- //***********************************************************************************************
	Pictures from the old site
//************************************************************************************************--->

<cffunction name="downloadFile" access="private" returntype="void" output="false" hint="Downloads one picture the posts use from the old site into enclosures/. Only from the hosts the importer named (the old site), only pictures and documents, at most 25 MB; one that's already here is kept.">
	<cfargument name="item" type="struct" required="true" hint="{ url, rel }">
	<cfargument name="state" type="struct" required="true">
	<cfset var target = "">
	<cfset var got = "">
	<cfset var host = lCase(reReplaceNoCase(arguments.item.url ?: "", "^https?://([^/:]+).*$", "\1"))>
	<cfif not reFindNoCase("^https?://", arguments.item.url ?: "") or not isSafeEnclosurePath(arguments.item.rel ?: "")><cfreturn></cfif>
	<cfif not arrayFindNoCase(arguments.state.allowedHosts ?: [], host)>
		<cfset note(arguments.state, "Pictures on other sites (eg. " & host & ") were left where they are.")>
		<cfreturn>
	</cfif>
	<cfset target = enclosureFolder() & "/" & mid(arguments.item.rel, len("enclosures/") + 1, len(arguments.item.rel))>
	<cfif fileExists(target)><cfset arguments.state["downloaded"] = val(arguments.state.downloaded ?: 0) + 1><cfreturn></cfif>
	<cftry>
		<cfhttp url="#arguments.item.url#" method="get" getasbinary="yes" timeout="30" redirect="true" result="got" useragent="Galaxie Blog import">
		<cfif left(got.statusCode, 3) neq "200" or not isBinary(got.fileContent)>
			<cfset downloadFailed(arguments.state, arguments.item, got.statusCode)>
			<cfreturn>
		</cfif>
		<cfif arrayLen(got.fileContent) gt variables.maxDownloadBytes>
			<cfset downloadFailed(arguments.state, arguments.item, "larger than 25 MB")>
			<cfreturn>
		</cfif>
		<cfif not directoryExists(getDirectoryFromPath(target))><cfdirectory action="create" directory="#getDirectoryFromPath(target)#" recurse="true" mode="755"></cfif>
		<cffile action="write" file="#target#" output="#got.fileContent#" mode="644">
		<cfset arguments.state["downloaded"] = val(arguments.state.downloaded ?: 0) + 1>
		<cfcatch type="any">
			<cfset downloadFailed(arguments.state, arguments.item, cfcatch.message)>
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="downloadFailed" access="private" returntype="void" output="false" hint="A picture that couldn't be copied: the posts keep its address on the old site (untokenizeAll), and the summary says so once.">
	<cfargument name="state" type="struct" required="true">
	<cfargument name="item" type="struct" required="true">
	<cfargument name="why" type="string" required="true">
	<cfif not isStruct(arguments.state.failedDownloads ?: "")><cfset arguments.state["failedDownloads"] = {}></cfif>
	<cfset arguments.state.failedDownloads[mid(arguments.item.rel, len("enclosures/") + 1, len(arguments.item.rel))] = arguments.item.url>
	<cfif structCount(arguments.state.failedDownloads) eq 1>
		<cfset note(arguments.state, "Some pictures couldn't be copied from the old site (eg. " & arguments.item.url & ": " & arguments.why & "). Those posts still show them from the old site, while it's up.")>
	</cfif>
</cffunction>

<!--- //***********************************************************************************************
	Package, state, preview
//************************************************************************************************--->

<cffunction name="jobFolder" access="private" returntype="string" output="false">
	<cfargument name="jobId" type="string" required="true">
	<cfif not reFind("^[a-f0-9]{32}$", arguments.jobId)><cfthrow type="GalaxiePackage" message="Unknown import."></cfif>
	<cfreturn replace(getTempDirectory(), "\", "/", "all") & "galaxie-import-" & arguments.jobId>
</cffunction>

<cffunction name="readPackage" access="private" returntype="struct" output="false">
	<cfargument name="jobId" type="string" required="true">
	<cfset var path = jobFolder(arguments.jobId) & "/content.json">
	<cfset var pkg = "">
	<cfif not fileExists(path)><cfthrow type="GalaxiePackage" message="This import has expired. Please upload the package again."></cfif>
	<cfset pkg = deserializeJSON(fileRead(path, "utf-8"))>
	<cfif (pkg.format ?: "") neq "galaxie-blog-package">
		<cfthrow type="GalaxiePackage" message="This file isn't a Galaxie Blog package.">
	</cfif>
	<cfif val(pkg.formatVersion ?: 0) gt variables.formatVersion>
		<cfthrow type="GalaxiePackage" message="This package was made by a newer Galaxie Blog (#encodeForHtml(pkg.galaxieVersion ?: '')#). Please update this blog first.">
	</cfif>
	<cfloop list="authors,categories,tags,media,posts,commenters,comments,files,extraFiles,remoteFiles" index="local.part">
		<cfif not isArray(pkg[local.part] ?: "")><cfset pkg[local.part] = []></cfif>
	</cfloop>
	<cfreturn pkg>
</cffunction>

<cffunction name="loadState" access="private" returntype="struct" output="false">
	<cfargument name="jobId" type="string" required="true">
	<cfset var path = jobFolder(arguments.jobId) & "/state.json">
	<cfset var state = "">
	<cfif not fileExists(path)><cfthrow type="GalaxiePackage" message="This import has expired. Please upload the package again."></cfif>
	<cfreturn deserializeJSON(fileRead(path, "utf-8"))>
</cffunction>

<cffunction name="saveState" access="private" returntype="void" output="false">
	<cfargument name="jobId" type="string" required="true">
	<cfargument name="state" type="struct" required="true">
	<cfset var copy = duplicate(arguments.state)>
	<cfset structDelete(copy, "authors")>
	<cfset structDelete(copy, "allowedHosts")>
	<cfset structDelete(copy, "memberGroups")>
	<cffile action="write" file="#jobFolder(arguments.jobId)#/state.json" output="#serializeJSON(copy)#" charset="utf-8">
</cffunction>

<cffunction name="listForStep" access="private" returntype="array" output="false">
	<cfargument name="pkg" type="struct" required="true">
	<cfargument name="step" type="string" required="true">
	<cfset var parents = []>
	<cfset var item = "">
	<cfswitch expression="#arguments.step#">
		<cfcase value="links"><cfreturn arguments.pkg.posts></cfcase>
		<cfcase value="files">
			<cfset parents = duplicate(arguments.pkg.files)>
			<cfloop array="#arguments.pkg.extraFiles#" index="item"><cfset arrayAppend(parents, item)></cfloop>
			<cfreturn parents>
		</cfcase>
		<cfcase value="downloads"><cfreturn arguments.pkg.remoteFiles></cfcase>
		<cfcase value="parents">
			<cfloop array="#arguments.pkg.categories#" index="item"><cfif len(item.parentKey ?: "")><cfset arrayAppend(parents, item)></cfif></cfloop>
			<cfloop array="#arguments.pkg.comments#" index="item"><cfif len(item.parentKey ?: "")><cfset arrayAppend(parents, item)></cfif></cfloop>
			<cfreturn parents>
		</cfcase>
	</cfswitch>
	<cfreturn arguments.pkg[arguments.step]>
</cffunction>

<cffunction name="previewOf" access="private" returntype="struct" output="false" hint="What the package holds and how much of it this blog already has.">
	<cfargument name="pkg" type="struct" required="true">
	<cfset var p = arguments.pkg>
	<cfset var existing = 0>
	<cfset var item = "">
	<cfset var pages = 0>
	<cfloop array="#p.posts#" index="item">
		<cfif isBoolean(item.fields.IsPage ?: false) and (item.fields.IsPage ?: false)><cfset pages++></cfif>
		<cfif findId("Post", "PostId", "PostUuid", len(item.fields.PostUuid ?: "") ? item.fields.PostUuid : item.key)><cfset existing++></cfif>
	</cfloop>
	<cfreturn {
		"source": p.source ?: {},
		"galaxieVersion": p.galaxieVersion ?: "",
		"created": p.created ?: "",
		"posts": javacast("int", arrayLen(p.posts) - pages),
		"pages": javacast("int", pages),
		"postsAlreadyHere": javacast("int", existing),
		"categories": javacast("int", arrayLen(p.categories)),
		"tags": javacast("int", arrayLen(p.tags)),
		"comments": javacast("int", arrayLen(p.comments)),
		"pictures": javacast("int", arrayLen(p.files) + arrayLen(p.remoteFiles)),
		"authors": javacast("int", arrayLen(p.authors))
	}>
</cffunction>

<cffunction name="progressOf" access="private" returntype="struct" output="false">
	<cfargument name="state" type="struct" required="true">
	<cfargument name="pkg" type="struct" required="true">
	<cfset var total = 0>
	<cfset var done = 0>
	<cfset var s = "">
	<cfset var labels = { "categories": "Categories", "tags": "Tags", "media": "Picture records", "files": "Pictures", "downloads": "Pictures from the old site", "posts": "Posts and pages",
		"links": "Categories, tags and related posts", "commenters": "Commenters", "comments": "Comments", "parents": "Replies", "finish": "Finishing" }>
	<cfloop array="#variables.steps#" index="s">
		<cfif s neq "finish">
			<cfset total += arrayLen(listForStep(arguments.pkg, s))>
			<cfset done += val(arguments.state.done[s] ?: 0)>
		</cfif>
	</cfloop>
	<cfreturn {
		"finished": arguments.state.finished,
		"stepLabel": arguments.state.finished ? "Done" : labels[variables.steps[min(arguments.state.step, arrayLen(variables.steps))]],
		"percent": arguments.state.finished ? 100 : (total ? min(99, int(done * 100 / total)) : 99),
		"counts": {
			"posts": structCount(arguments.state.maps.posts), "categories": structCount(arguments.state.maps.categories), "tags": structCount(arguments.state.maps.tags),
			"comments": structCount(arguments.state.maps.comments), "pictures": javacast("int", min(val(arguments.state.done.files ?: 0), arrayLen(arguments.pkg.files)) + val(arguments.state.downloaded ?: 0))
		},
		"notes": arguments.state.notes
	}>
</cffunction>

<cffunction name="countsOf" access="private" returntype="struct" output="false">
	<cfargument name="pkg" type="struct" required="true">
	<cfargument name="filesCopied" type="numeric" required="true">
	<cfreturn { "posts": arrayLen(arguments.pkg.posts), "categories": arrayLen(arguments.pkg.categories), "tags": arrayLen(arguments.pkg.tags),
		"comments": arrayLen(arguments.pkg.comments), "pictures": arguments.filesCopied }>
</cffunction>

<cffunction name="note" access="private" returntype="void" output="false" hint="A message for the summary, once.">
	<cfargument name="state" type="struct" required="true">
	<cfargument name="text" type="string" required="true">
	<cfif not arrayFind(arguments.state.notes, arguments.text) and arrayLen(arguments.state.notes) lt 50>
		<cfset arrayAppend(arguments.state.notes, arguments.text)>
	</cfif>
</cffunction>

<!--- //***********************************************************************************************
	Small helpers
//************************************************************************************************--->

<cffunction name="tableColumns" access="private" returntype="struct" output="false" hint="This blog's columns for a table: { name: { name, type } }, read once per request from an empty select.">
	<cfargument name="table" type="string" required="true">
	<cfset var q = "">
	<cfset var meta = "">
	<cfset var col = "">
	<cfset var cols = {}>
	<cfif not structKeyExists(request, "galaxiePackageColumns")><cfset request.galaxiePackageColumns = {}></cfif>
	<cfif structKeyExists(request.galaxiePackageColumns, arguments.table)><cfreturn request.galaxiePackageColumns[arguments.table]></cfif>
	<cfset q = queryExecute("SELECT * FROM " & arguments.table & " WHERE 1 = 0")>
	<cfset meta = getMetadata(q)>
	<cfloop array="#meta#" index="col">
		<cfset cols[col.name] = { name: col.name, type: lCase(col.typeName ?: "") }>
	</cfloop>
	<cfset request.galaxiePackageColumns[arguments.table] = cols>
	<cfreturn cols>
</cffunction>

<cffunction name="entityDefaults" access="private" returntype="struct" output="false" hint="The default of each column Galaxie's ORM entity for this table gives one (common/cfc/db/galaxieDb/<Table>.cfc), once per request.">
	<cfargument name="table" type="string" required="true">
	<cfset var defaults = {}>
	<cfset var prop = "">
	<cfset var meta = "">
	<cfif not structKeyExists(request, "galaxiePackageDefaults")><cfset request.galaxiePackageDefaults = {}></cfif>
	<cfif structKeyExists(request.galaxiePackageDefaults, arguments.table)><cfreturn request.galaxiePackageDefaults[arguments.table]></cfif>
	<cftry>
		<cfset meta = getComponentMetadata((len(application.baseProxyUrl) ? application.baseComponentPath & "." : "") & "common.cfc.db.galaxieDb." & arguments.table)>
		<cfloop array="#meta.properties ?: []#" index="prop">
			<cfif structKeyExists(prop, "default") and not structKeyExists(prop, "fieldtype")>
				<cfset defaults[prop.name] = prop.default>
			</cfif>
		</cfloop>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfset request.galaxiePackageDefaults[arguments.table] = defaults>
	<cfreturn defaults>
</cffunction>

<cffunction name="rowFields" access="private" returntype="struct" output="false" hint="One query row's own columns (not ids or references), with dates as text and empty values left out.">
	<cfargument name="q" type="query" required="true">
	<cfargument name="row" type="numeric" required="true">
	<cfargument name="table" type="string" required="true">
	<cfset var out = {}>
	<cfset var cols = tableColumns(arguments.table)>
	<cfset var name = "">
	<cfset var value = "">
	<cfset var skip = variables.skipColumns[arguments.table] ?: "">
	<cfloop collection="#cols#" item="name">
		<cfif listFindNoCase(skip, name) or not listFindNoCase(arguments.q.columnList, name)><cfcontinue></cfif>
		<cfset value = arguments.q[name][arguments.row]>
		<cfif isDate(value) and reFindNoCase("date|time", cols[name].type)>
			<cfset out[name] = dateTimeFormat(value, "yyyy-mm-dd'T'HH:nn:ss")>
		<cfelseif isBinary(value)>
			<cfcontinue>
		<cfelseif len(toString(value))>
			<cfset out[name] = toString(value)>
		</cfif>
	</cfloop>
	<cfreturn out>
</cffunction>

<cffunction name="typedParam" access="private" returntype="struct" output="false" hint="A query param for a package value, typed by the receiving column.">
	<cfargument name="value" type="any" required="true">
	<cfargument name="col" type="struct" required="true">
	<cfset var t = arguments.col.type>
	<cfset var v = isSimpleValue(arguments.value) ? toString(arguments.value) : serializeJSON(arguments.value)>
	<cfif reFindNoCase("bit|bool", t)>
		<cfreturn { value: (isBoolean(v) and v) ? 1 : 0, cfsqltype: "cf_sql_bit", null: not len(v) }>
	<cfelseif reFindNoCase("date|time", t)>
		<cfif len(v) and isDate(replace(v, "T", " "))>
			<cfreturn { value: parseDateTime(replace(v, "T", " ")), cfsqltype: "cf_sql_timestamp" }>
		</cfif>
		<cfreturn { value: "", cfsqltype: "cf_sql_timestamp", null: true }>
	<cfelseif reFindNoCase("^(int|integer|smallint|tinyint|bigint|mediumint)", t)>
		<cfreturn { value: val(v), cfsqltype: "cf_sql_bigint", null: not len(v) }>
	<cfelseif reFindNoCase("decimal|numeric|float|double|real|money", t)>
		<cfreturn { value: val(v), cfsqltype: "cf_sql_double", null: not len(v) }>
	</cfif>
	<cfreturn { value: v, cfsqltype: (len(v) gt 3900 or reFindNoCase("text|max|clob|ntext", t)) ? "cf_sql_longvarchar" : "cf_sql_varchar" }>
</cffunction>

<cffunction name="keyFor" access="private" returntype="string" output="false" hint="A row's package key: its UUID when it has one.">
	<cfargument name="uuid" type="any" required="true">
	<cfargument name="fallback" type="string" required="true">
	<cfreturn len(toString(arguments.uuid)) ? toString(arguments.uuid) : arguments.fallback>
</cffunction>

<cffunction name="uuidFromKey" access="public" returntype="string" output="false" hint="The same 35-character UUID every time for the same key (eg. wordpress:example.com:post:42), so a second import finds what the first one made.">
	<cfargument name="key" type="string" required="true">
	<cfset var h = uCase(hash(arguments.key, "MD5"))>
	<cfreturn mid(h, 1, 8) & "-" & mid(h, 9, 4) & "-" & mid(h, 13, 4) & "-" & mid(h, 17, 16)>
</cffunction>

<cffunction name="resolveIdKeys" access="private" returntype="void" output="false" hint="Turns id:<n> parent references into the parent's key.">
	<cfargument name="items" type="array" required="true">
	<cfargument name="field" type="string" required="true">
	<cfargument name="prefix" type="string" required="true">
	<cfargument name="q" type="query" required="true">
	<cfargument name="idColumn" type="string" required="true">
	<cfargument name="uuidColumn" type="string" required="true">
	<cfset var keys = {}>
	<cfset var item = "">
	<cfloop query="arguments.q"><cfset keys[arguments.q[arguments.idColumn][arguments.q.currentRow]] = keyFor(arguments.q[arguments.uuidColumn][arguments.q.currentRow], arguments.prefix & ":" & arguments.q[arguments.idColumn][arguments.q.currentRow])></cfloop>
	<cfloop array="#arguments.items#" index="item">
		<cfif left(item[arguments.field], 3) eq "id:">
			<cfset item[arguments.field] = keys[mid(item[arguments.field], 4, 20)] ?: "">
		</cfif>
	</cfloop>
</cffunction>

<cffunction name="scalar" access="private" returntype="numeric" output="false">
	<cfargument name="sql" type="string" required="true">
	<cfargument name="params" type="struct" required="true">
	<cfset var q = queryExecute(arguments.sql, arguments.params)>
	<cfreturn q.recordCount ? val(q.v) : 0>
</cffunction>

<cffunction name="listQualifyIds" access="private" returntype="string" output="false" hint="A comma list of whole numbers only, for an IN ().">
	<cfargument name="ids" type="string" required="true">
	<cfset var out = []>
	<cfset var id = "">
	<cfloop list="#arguments.ids#" index="id"><cfif isValid("integer", id)><cfset arrayAppend(out, int(id))></cfif></cfloop>
	<cfreturn arrayLen(out) ? arrayToList(out) : "0">
</cffunction>

<cffunction name="reEscape" access="private" returntype="string" output="false" hint="Text made safe to use inside a regular expression.">
	<cfargument name="text" type="string" required="true">
	<cfreturn reReplace(arguments.text, "([.*+?^${}()|\[\]\\/])", "\\\1", "all")>
</cffunction>

<cffunction name="intParam" access="private" returntype="struct" output="false">
	<cfargument name="value" type="any" required="true">
	<cfreturn { value: val(arguments.value), cfsqltype: "cf_sql_integer" }>
</cffunction>

<cffunction name="textParam" access="private" returntype="struct" output="false">
	<cfargument name="value" type="any" required="true">
	<cfreturn { value: toString(arguments.value), cfsqltype: "cf_sql_varchar" }>
</cffunction>

</cfcomponent>
