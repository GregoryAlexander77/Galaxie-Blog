component displayName="BlogPackage" output="false" hint="Galaxie Blog packages (2026-11-17, owner): one zip format for backups, moving a blog to another server or database, and importing from other blog software. A package is a zip with content.json (the rows) and files/ (the pictures the posts use). Galaxie writes one with exportPackage(); the importers for other software (BlogCFC, WordPress, Wix...) write the same content.json, so one importer (openPackage, importStep) brings every source in. Stage 1 is the content: categories, tags, pictures, posts and pages, their links, commenters and comments. Run an import again and it updates what it brought in before instead of adding it twice: rows are matched by their UUID (or, for pictures and commenters, by address)." {

/*
	2026-11-21: converted from tags to script (no change in what it does).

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
		"files":      [ "enclosures/picture.webp", ... ]
	}
	"fields" holds the table's own columns by their Galaxie names; ids and references are left out and travel as keys instead.
	A source that doesn't have a column leaves it out and the column keeps its default. Columns the receiving blog doesn't have
	are skipped, so an older or newer package still imports. Addresses of the blog's own pictures are written as
	{{galaxie-enclosures}}/name.webp and become the receiving blog's address on import.
*/

variables.formatVersion = 1;
variables.enclosureToken = "{{galaxie-enclosures}}/";
// Rows per import request: small enough to finish well inside a request timeout.
variables.batch = { categories: 200, tags: 200, media: 100, files: 40, downloads: 5, posts: 20, links: 50, commenters: 200, comments: 200, parents: 500 };
// A picture downloaded from the old site (downloads step) may be at most this big.
variables.maxDownloadBytes = 25 * 1024 * 1024;
// Only these files are ever written into enclosures/ from a package: pictures, video, sound and documents. Never code.
variables.allowedExtensions = "jpg,jpeg,png,gif,webp,avif,svg,bmp,ico,mp4,webm,ogg,ogv,mp3,wav,m4a,vtt,pdf,txt,zip";
// Pictures are copied and downloaded before the picture records and posts are written, so a picture that couldn't be downloaded keeps its old address in them.
variables.steps = ["categories", "tags", "files", "downloads", "media", "posts", "links", "commenters", "comments", "parents", "finish"];

// The table columns that are references or ids: never copied as plain fields.
variables.skipColumns = {
	"Category": "CategoryId,BlogRef,ParentCategoryRef",
	"Tag": "TagId,BlogRef",
	"Media": "MediaId,MediaTypeRef,MimeTypeRef",
	"Post": "PostId,BlogRef,UserRef,EnclosureMediaRef,EnclosureMapRef,EnclosureCarouselRef",
	"Commenter": "CommenterId",
	"Comment": "CommentId,BlogRef,PostRef,UserRef,CommenterRef,ParentCommentRef"
};

public any function init() output="false" {
	return this;
}

//***********************************************************************************************
//	Export: this blog's content as a package
//************************************************************************************************

	public struct function buildPackage(numeric postId="0") output="false" hint="This blog's content as a package struct, without writing anything: { pkg, files } (files: the enclosures/ paths the content mentions). postId: only that post or page (Download this post, and the copy kept when a post is deleted, 2026-11-18)." {
		var pkg = { "format": "galaxie-blog-package", "formatVersion": variables.formatVersion, "galaxieVersion": application.blog.getVersion(),
		"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
		"source": { "type": "galaxie", "title": application.BlogDbObj.getBlogTitle(), "url": application.blogHostUrl } };
		var blogId = application.BlogDbObj.getBlogId();
		var q = "";
		var row = "";
		var item = "";
		var files = {};
		var linkQ = "";
		// Authors: everyone who wrote a post or a comment as a user. Never passwords or anything that signs in.
		pkg["authors"] = [];
		q = queryExecute("SELECT UserId, UserName, DisplayName, FullName, FirstName, LastName, Email, Website, Biography FROM Users WHERE BlogRef = :blogId ORDER BY UserId", { blogId: intParam(blogId) });
		cfloop(query="q") {
			arrayAppend(pkg.authors, { "key": "user:" & q.UserId, "userName": toString(q.UserName), "displayName": toString(q.DisplayName), "fullName": toString(q.FullName),
			"firstName": toString(q.FirstName), "lastName": toString(q.LastName), "email": toString(q.Email), "website": toString(q.Website), "biography": toString(q.Biography) });
		}
		// Categories and tags
		pkg["categories"] = [];
		q = queryExecute("SELECT * FROM Category WHERE BlogRef = :blogId ORDER BY CategoryId", { blogId: intParam(blogId) });
		cfloop(query="q") {
			row = rowFields(q, q.currentRow, "Category");
			arrayAppend(pkg.categories, { "key": keyFor(q.CategoryUuid, "category:" & q.CategoryId), "parentKey": val(q.ParentCategoryRef) ? "id:" & q.ParentCategoryRef : "", "fields": row });
		}
		// The parent is written as id:<CategoryId> above; turn it into the parent's key.
		resolveIdKeys(pkg.categories, "parentKey", "category", q, "CategoryId", "CategoryUuid");
		pkg["tags"] = [];
		q = queryExecute("SELECT * FROM Tag WHERE BlogRef = :blogId ORDER BY TagId", { blogId: intParam(blogId) });
		cfloop(query="q") {
			arrayAppend(pkg.tags, { "key": keyFor(q.TagUuid, "tag:" & q.TagId), "fields": rowFields(q, q.currentRow, "Tag") });
		}
		// Posts and pages
		pkg["posts"] = [];
		var posts = arguments.postId
		? queryExecute("SELECT * FROM Post WHERE BlogRef = :blogId AND PostId = :postId", { blogId: intParam(blogId), postId: intParam(arguments.postId) })
		: queryExecute("SELECT * FROM Post WHERE BlogRef = :blogId ORDER BY PostId", { blogId: intParam(blogId) });
		var postKeys = {};
		cfloop(query="posts") {
			postKeys[posts.PostId] = keyFor(posts.PostUuid, "post:" & posts.PostId);
		}
		var mediaIds = {};
		cfloop(query="posts") {
			item = { "key": postKeys[posts.PostId], "authorKey": val(posts.UserRef) ? "user:" & posts.UserRef : "",
			"enclosureKey": val(posts.EnclosureMediaRef) ? "media:" & posts.EnclosureMediaRef : "",
			"categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [], "fields": rowFields(posts, posts.currentRow, "Post") };
			if (val(posts.EnclosureMediaRef)) {
				mediaIds[posts.EnclosureMediaRef] = true;
			}
			arrayAppend(pkg.posts, item);
		}
		// Each post's categories, tags, related posts and pictures, read once per table.
		var byPost = {};
		for (item in pkg.posts) {
			byPost[item.key] = item;
		}
		linkQ = queryExecute("SELECT l.PostRef, c.CategoryId, c.CategoryUuid FROM PostCategoryLookup l INNER JOIN Category c ON c.CategoryId = l.CategoryRef INNER JOIN Post p ON p.PostId = l.PostRef WHERE p.BlogRef = :blogId", { blogId: intParam(blogId) });
		cfloop(query="linkQ") {
			if (structKeyExists(postKeys, linkQ.PostRef)) {
				arrayAppend(byPost[postKeys[linkQ.PostRef]].categories, keyFor(linkQ.CategoryUuid, "category:" & linkQ.CategoryId));
			}
		}
		linkQ = queryExecute("SELECT l.PostRef, t.TagId, t.TagUuid FROM PostTagLookup l INNER JOIN Tag t ON t.TagId = l.TagRef INNER JOIN Post p ON p.PostId = l.PostRef WHERE p.BlogRef = :blogId", { blogId: intParam(blogId) });
		cfloop(query="linkQ") {
			if (structKeyExists(postKeys, linkQ.PostRef)) {
				arrayAppend(byPost[postKeys[linkQ.PostRef]].tags, keyFor(linkQ.TagUuid, "tag:" & linkQ.TagId));
			}
		}
		linkQ = queryExecute("SELECT r.PostRef, r.RelatedPostRef FROM RelatedPost r INNER JOIN Post p ON p.PostId = r.PostRef WHERE p.BlogRef = :blogId", { blogId: intParam(blogId) });
		cfloop(query="linkQ") {
			if (structKeyExists(postKeys, linkQ.PostRef) and structKeyExists(postKeys, linkQ.RelatedPostRef)) {
				arrayAppend(byPost[postKeys[linkQ.PostRef]].related, postKeys[linkQ.RelatedPostRef]);
			}
		}
		// Old addresses (imported from WordPress or another blog) travel with their post, so a backup keeps the redirects.
		try {
			linkQ = queryExecute("SELECT o.PostRef, o.OldPath FROM PostOldUrl o WHERE o.BlogRef = :blogId", { blogId: intParam(blogId) });
			cfloop(query="linkQ") {
				if (structKeyExists(postKeys, linkQ.PostRef)) {
					arrayAppend(byPost[postKeys[linkQ.PostRef]].oldUrls, linkQ.OldPath);
				}
			}
		} catch (any cfcatch) {
		}
		linkQ = queryExecute("SELECT m.PostRef, m.MediaRef FROM PostMedia m INNER JOIN Post p ON p.PostId = m.PostRef WHERE p.BlogRef = :blogId", { blogId: intParam(blogId) });
		cfloop(query="linkQ") {
			if (structKeyExists(postKeys, linkQ.PostRef) and val(linkQ.MediaRef)) {
				arrayAppend(byPost[postKeys[linkQ.PostRef]].assets, "media:" & linkQ.MediaRef);
				mediaIds[linkQ.MediaRef] = true;
			}
		}
		// One post: only the authors, categories (with their parents) and tags it uses.
		if (arguments.postId) {
			local.usedCats = {};
			local.usedTags = {};
			for (item in pkg.posts) {
				for (local.k in item.categories) {
					local.usedCats[local.k] = true;
				}
				for (local.k in item.tags) {
					local.usedTags[local.k] = true;
				}
			}
			local.catByKey = {};
			for (item in pkg.categories) {
				local.catByKey[item.key] = item;
			}
			for (local.k in duplicate(local.usedCats)) {
				local.walk = local.k;
				while (structKeyExists(local.catByKey, local.walk) and len(local.catByKey[local.walk].parentKey) and not structKeyExists(local.usedCats, local.catByKey[local.walk].parentKey)) {
					local.walk = local.catByKey[local.walk].parentKey;
					local.usedCats[local.walk] = true;
				}
			}
			pkg.categories = arrayFilter(pkg.categories, function (x) { return structKeyExists(usedCats, x.key); });
			pkg.tags = arrayFilter(pkg.tags, function (x) { return structKeyExists(usedTags, x.key); });
		}
		// The pictures the posts point at
		pkg["media"] = [];
		if (structCount(mediaIds)) {
			q = queryExecute("SELECT m.*, t.MediaTypeStrId AS PackageMediaType, mt.MimeType AS PackageMimeType FROM Media m LEFT JOIN MediaType t ON t.MediaTypeId = m.MediaTypeRef LEFT JOIN MimeType mt ON mt.MimeTypeId = m.MimeTypeRef WHERE m.MediaId IN (" & listQualifyIds(structKeyList(mediaIds)) & ") ORDER BY m.MediaId");
			cfloop(query="q") {
				arrayAppend(pkg.media, { "key": "media:" & q.MediaId, "mediaType": toString(q.PackageMediaType), "mimeType": toString(q.PackageMimeType), "fields": rowFields(q, q.currentRow, "Media") });
			}
		}
		// Commenters and comments
		pkg["commenters"] = [];
		pkg["comments"] = [];
		var comments = queryExecute("SELECT c.* FROM #application.sqlComment# c WHERE c.BlogRef = :blogId ORDER BY c.CommentId", { blogId: intParam(blogId) });
		var commentKeys = {};
		var commenterIds = {};
		cfloop(query="comments") {
			commentKeys[comments.CommentId] = keyFor(comments.CommentUuid, "comment:" & comments.CommentId);
			if (val(comments.CommenterRef)) {
				commenterIds[comments.CommenterRef] = true;
			}
		}
		cfloop(query="comments") {
			if (structKeyExists(postKeys, comments.PostRef)) {
				arrayAppend(pkg.comments, { "key": commentKeys[comments.CommentId], "postKey": postKeys[comments.PostRef],
				"parentKey": (val(comments.ParentCommentRef) and structKeyExists(commentKeys, comments.ParentCommentRef)) ? commentKeys[comments.ParentCommentRef] : "",
				"commenterKey": val(comments.CommenterRef) ? "commenter:" & comments.CommenterRef : "",
				"authorKey": val(comments.UserRef) ? "user:" & comments.UserRef : "",
				"fields": rowFields(comments, comments.currentRow, "Comment") });
			}
		}
		if (structCount(commenterIds)) {
			q = queryExecute("SELECT * FROM Commenter WHERE CommenterId IN (" & listQualifyIds(structKeyList(commenterIds)) & ") ORDER BY CommenterId");
			cfloop(query="q") {
				arrayAppend(pkg.commenters, { "key": "commenter:" & q.CommenterId, "fields": rowFields(q, q.currentRow, "Commenter") });
			}
		}
		if (arguments.postId) {
			local.usedAuthors = {};
			cfloop(list="posts,comments", index="local.part") {
				for (item in pkg[local.part]) {
					if (len(item.authorKey ?: "")) {
						local.usedAuthors[item.authorKey] = true;
					}
				}
			}
			pkg.authors = arrayFilter(pkg.authors, function (x) { return structKeyExists(usedAuthors, x.key); });
		}
		pkg["memberGroups"] = groupNames(pkg.posts);
		// The blog's languages and the owner's own wording (5.35), in a whole-blog package only. A post's Language and
		// TranslationGroup are its own columns, so they travel in its fields; the group is a UUID, so translations stay together
		// when the posts get new ids. A package without these imports as before.
		if (not arguments.postId) {
			pkg["languages"] = languagesForPackage();
			pkg["wording"] = wordingForPackage();
		}
		// Every picture under enclosures/ that a post, page, picture row or comment mentions.
		cfloop(list="posts,media,comments", index="local.part") {
			for (item in pkg[local.part]) {
				for (local.col in item.fields) {
					if (isSimpleValue(item.fields[local.col]) and findNoCase("enclosures", item.fields[local.col])) {
						item.fields[local.col] = tokenizeEnclosures(item.fields[local.col], files);
					}
				}
			}
		}
		pkg["files"] = listToArray(listSort(structKeyList(files, chr(10)), "textnocase", "asc", chr(10)), chr(10));
		pkg["extraFiles"] = extraFilesFor(pkg.files, files);
		return { pkg: pkg, files: files };
	}

	private array function extraFilesFor(required array rels, required struct known) output="false" hint="What Galaxie made from the pictures when they were uploaded: the JPG or PNG beside a WebP, the front page card and the share pictures. Posts don't mention them by name, so a restored blog would be without them." {
		var root = enclosureFolder() & "/";
		var out = {};
		var rel = "";
		for (rel in arguments.rels) {
			local.inner = mid(rel, len("enclosures/") + 1, len(rel));
			if (reFindNoCase("\.(jpe?g|png|webp|gif)$", local.inner) and not isMadePicture(local.inner)) {
				local.base = reReplace(local.inner, "\.[^.]+$", "");
				local.places = [local.base, "cards/" & listLast(local.base, "/")];
				cfloop(list="facebook,twitter,pinterest,classic,google/16_9,google/4_3,google/1_1", index="local.folder") {
					arrayAppend(local.places, local.folder & "/" & local.base);
				}
				for (local.place in local.places) {
					// A different picture may have the same name with another ending, so only a WebP's own JPG or PNG comes along.
					if (local.place neq local.base or reFindNoCase("\.webp$", local.inner)) {
						cfloop(list="jpg,jpeg,png,webp,gif", index="local.ending") {
							local.extra = "enclosures/" & local.place & "." & local.ending;
							if (not structKeyExists(arguments.known, local.extra) and not structKeyExists(out, local.extra) and isSafeEnclosurePath(local.extra) and fileExists(root & local.place & "." & local.ending)) {
								out[local.extra] = true;
							}
						}
					}
				}
			}
		}
		return listToArray(structKeyList(out, chr(10)), chr(10));
	}

	private boolean function isMadePicture(required string inner hint="The path inside enclosures/.") output="false" hint="Is this one of the pictures Galaxie made from another one (a thumbnail, card or share picture)?" {
		return reFindNoCase("^(thumbnails|cards|facebook|twitter|pinterest|classic|google|instagram|linkedin|lowres|mediumres|preview|temp)/", arguments.inner) gt 0;
	}

	// Backup progress (2026-12-19, owner): Backup, Import and Export shows a bar while the backup is made. The download is one request,
	// so the export notes how far it is under the download's token, and the window asks for it every second (exportProgress).
	private void function noteExportProgress(required string token, required numeric percent, required string label) output="false" {
		var key = "";
		if (not reFind("^[A-Za-z0-9]{1,32}$", arguments.token)) {
			return;
		}
		lock name="galaxieBackupProgress_#application.applicationName#" type="exclusive" timeout="5" {
			if (not structKeyExists(application, "galaxieBackupProgress") or not isStruct(application.galaxieBackupProgress)) {
				application.galaxieBackupProgress = {};
			}
			// Old entries (a download that stopped, or one nobody asked about) go after an hour.
			for (key in structKeyArray(application.galaxieBackupProgress)) {
				if (dateDiff("n", application.galaxieBackupProgress[key].at, now()) gt 60) {
					structDelete(application.galaxieBackupProgress, key);
				}
			}
			application.galaxieBackupProgress[arguments.token] = { "percent": int(arguments.percent), "label": arguments.label, "at": now() };
		}
	}

	public struct function exportProgress(required string token) output="false" hint="How far the backup with this download token is: { percent, label }; percent 0 and no label when it hasn't started (or isn't known)." {
		var out = { "percent": 0, "label": "" };
		if (not reFind("^[A-Za-z0-9]{1,32}$", arguments.token)) {
			return out;
		}
		lock name="galaxieBackupProgress_#application.applicationName#" type="readonly" timeout="5" {
			if (structKeyExists(application, "galaxieBackupProgress") and isStruct(application.galaxieBackupProgress) and structKeyExists(application.galaxieBackupProgress, arguments.token)) {
				out[ "percent" ] = application.galaxieBackupProgress[arguments.token].percent;
				out[ "label" ] = application.galaxieBackupProgress[arguments.token].label;
			}
		}
		return out;
	}

	public struct function exportPackage(numeric postId="0", string progressToken="" hint="Backup, Import and Export's download token: the export notes its progress under it (2026-12-19).") output="false" hint="Writes this blog's content to a zip in the server's temp folder. Returns { path, fileName, counts }. The caller sends it and the zip is deleted. postId: only that post or page (2026-11-18)." {
		var tracked = len(arguments.progressToken) gt 0;
		if (tracked) {
			noteExportProgress(arguments.progressToken, 2, "Reading your posts, pages and comments");
		}
		var built = buildPackage(arguments.postId);
		var pkg = built.pkg;
		var work = getTempDirectory() & "galaxie-export-" & createUUID();
		var zipPath = "";
		var rel = "";
		var fileName = "galaxie-" & reReplace(lCase(application.BlogDbObj.getBlogTitle()), "[^a-z0-9]+", "-", "all") & "-" & dateFormat(application.blog.blogNow(), "yyyy-mm-dd") & ".zip";
		if (arguments.postId and arrayLen(pkg.posts)) {
			local.isPage = structKeyExists(pkg.posts[1].fields, "IsPage") and isBoolean(pkg.posts[1].fields.IsPage) and pkg.posts[1].fields.IsPage;
			fileName = "galaxie-" & (local.isPage ? "page" : "post") & "-" & left(reReplace(lCase(pkg.posts[1].fields.PostAlias ?: "post"), "[^a-z0-9]+", "-", "all"), 80) & "-" & dateFormat(application.blog.blogNow(), "yyyy-mm-dd") & ".zip";
		}
		// Write it
		cfdirectory(action="create", directory="#work#/files/enclosures", recurse="true");
		cffile(action="write", file="#work#/content.json", output=serializeJSON(pkg), charset="utf-8");
		var enclosureRoot = enclosureFolder();
		var copied = 0;
		var fileList = listForStep(pkg, 'files');
		var fileCount = arrayLen(fileList);
		var fileAt = 0;
		if (tracked) {
			noteExportProgress(arguments.progressToken, 20, "Copying the pictures");
		}
		for (rel in fileList) {
			fileAt++;
			// Pictures are 20 to 80 of the bar; noted every 20 pictures, and at the last.
			if (tracked and (fileAt mod 20 eq 0 or fileAt eq fileCount)) {
				noteExportProgress(arguments.progressToken, 20 + fileAt * 60 / fileCount, "Copying the pictures: " & fileAt & " of " & fileCount);
			}
			local.from = enclosureRoot & "/" & mid(rel, len("enclosures/") + 1, len(rel));
			if (fileExists(local.from)) {
				local.to = work & "/files/" & rel;
				if (not directoryExists(getDirectoryFromPath(local.to))) {
					cfdirectory(action="create", directory=getDirectoryFromPath(local.to), recurse="true");
				}
				cffile(action="copy", source=local.from, destination=local.to);
				if (structKeyExists(built.files, rel)) {
					copied++;
				}
			}
		}
		zipPath = getTempDirectory() & "galaxie-export-" & createUUID() & ".zip";
		if (tracked) {
			noteExportProgress(arguments.progressToken, 82, "Making the .zip file");
		}
		cfzip(action="zip", file=zipPath, source=work, recurse="true", overwrite="true");
		cfdirectory(action="delete", directory=work, recurse="true");
		if (tracked) {
			noteExportProgress(arguments.progressToken, 95, "Sending it to your browser");
		}
		return { path: zipPath, fileName: fileName, counts: countsOf(pkg, copied) };
	}

	public numeric function savePart(required string uploadId, required numeric offset, required string partPath) output="false" hint="Adds one piece to a file that's uploaded in pieces (a server may refuse a big upload, IIS over 30 MB). Returns how much of the file is here now; a piece that doesn't start there isn't added." {
		var path = uploadPath(arguments.uploadId);
		var old = "";
		var size = 0;
		if (arguments.offset eq 0) {
			// Uploads that were never finished: gone after two days.
			try {
				cfdirectory(action="list", directory=getTempDirectory(), filter="galaxie-upload-*", type="file", name="old");
				cfloop(query="old") {
					if (dateDiff("d", old.dateLastModified, now()) ge 2) {
						fileDelete(old.directory & "/" & old.name);
					}
				}
			} catch (any cfcatch) {
			}
			if (fileExists(path)) {
				fileDelete(path);
			}
		} else if (fileExists(path)) {
			size = getFileInfo(path).size;
		}
		if (size neq arguments.offset) {
			return size;
		}
		if (size) {
			fileAppend(path, fileReadBinary(arguments.partPath));
		} else {
			cffile(action="copy", source=arguments.partPath, destination=path);
		}
		return getFileInfo(path).size;
	}

	public string function uploadPath(required string uploadId) output="false" hint="Where a file uploaded in pieces is put together." {
		if (not reFind("^[a-f0-9]{32}$", arguments.uploadId)) {
			throw(type="GalaxiePackage", message="Unknown upload.");
		}
		return replace(getTempDirectory(), "\", "/", "all") & "galaxie-upload-" & arguments.uploadId;
	}

//***********************************************************************************************
//	Import: open a package, preview it, then bring it in a batch at a time
//************************************************************************************************

public struct function openPackage(required string zipPath) output="false" hint="Unpacks an uploaded package into a job folder (only content.json and pictures under files/enclosures; nothing else in the zip is written anywhere) and returns { jobId, preview }." {
	var jobId = lCase(replace(createUUID(), "-", "", "all"));
	var work = jobFolder(jobId);
	var entries = "";
	var pkg = "";
	var name = "";
	var rel = "";
	var old = "";
	// Packages opened more than two days ago and never imported (or finished): their folders go.
	try {
		cfdirectory(action="list", directory=getTempDirectory(), filter="galaxie-import-*", type="dir", name="old");
		cfloop(query="old") {
			if (dateDiff("d", old.dateLastModified, now()) ge 2 and reFind("^galaxie-import-[a-f0-9]{32}$", old.name)) {
				cfdirectory(action="delete", directory="#old.directory#/#old.name#", recurse="true");
			}
		}
	} catch (any cfcatch) {}
	cfdirectory(action="create", directory="#work#/files", recurse="true");
	cfzip(action="list", file=arguments.zipPath, name="entries");
	cfloop(query="entries") {
		name = replace(entries.name, "\", "/", "all");
		if (not len(name) or right(name, 1) eq "/" or listFindNoCase("dir,directory", entries.type)) {continue;}
		if (name eq "content.json") {
			cfzip(action="unzip", file=arguments.zipPath, destination=work, entrypath=entries.name, overwrite="true");
		} else if (left(name, 17) eq "files/enclosures/" and isSafeEnclosurePath(mid(name, 7, len(name)))) {
			rel = mid(name, 7, len(name));
			if (not directoryExists(getDirectoryFromPath(work & "/files/" & rel))) {cfdirectory(action="create", directory=getDirectoryFromPath(work & '/files/' & rel), recurse="true");}
			cfzip(action="unzip", file=arguments.zipPath, destination=work, entrypath=entries.name, overwrite="true");
		}
	}
	if (not fileExists(work & "/content.json")) {
		cfdirectory(action="delete", directory=work, recurse="true");
		throw(type="GalaxiePackage", message="This zip isn't a Galaxie Blog package: it has no content.json.");
	}
	pkg = readPackage(jobId);
	saveState(jobId, { "step": 1, "index": 1, "maps": { "categories": {}, "tags": {}, "media": {}, "posts": {}, "commenters": {}, "comments": {}, "authors": {} },
		"done": {}, "notes": [], "started": dateTimeFormat(now(), "yyyy-mm-dd'T'HH:nn:ss"), "finished": false });
	return { jobId: jobId, preview: previewOf(pkg) };
}

public struct function openContent(required struct pkg, string jobId="") output="false" hint="For the importers of other software: starts a job from a content struct they built (no zip), with files they already copied into the job folder's files/enclosures. Returns { jobId, preview }." {
	var id = len(arguments.jobId) ? arguments.jobId : lCase(replace(createUUID(), "-", "", "all"));
	var work = jobFolder(id);
	if (not directoryExists(work & "/files")) {cfdirectory(action="create", directory="#work#/files", recurse="true");}
	cffile(action="write", file="#work#/content.json", output=serializeJSON(arguments.pkg), charset="utf-8");
	// The importer's own notes (eg. pictures it couldn't find) start the summary.
	saveState(id, { "step": 1, "index": 1, "maps": { "categories": {}, "tags": {}, "media": {}, "posts": {}, "commenters": {}, "comments": {}, "authors": {} },
		"done": {}, "notes": isArray(arguments.pkg.notes ?: "") ? arguments.pkg.notes : [], "started": dateTimeFormat(now(), "yyyy-mm-dd'T'HH:nn:ss"), "finished": false });
	return { jobId: id, preview: previewOf(readPackage(id)) };
}

public string function newJobFolder() output="false" hint="A new job id; its folder (with files/enclosures) is made. For importers that copy pictures in before calling openContent." {
	var id = lCase(replace(createUUID(), "-", "", "all"));
	cfdirectory(action="create", directory="#jobFolder(id)#/files/enclosures", recurse="true");
	return id;
}

public string function jobFilesFolder(required string jobId) output="false" {
	return jobFolder(arguments.jobId) & "/files";
}

	public struct function importStep(required string jobId, boolean makeWebp="false", boolean webpDone="false") output="false" hint="Does the next batch of an import. Call it until finished is true. Returns { finished, step, stepLabel, percent, counts, notes }. With makeWebp it stops once, when the pictures are in and the posts aren't yet, and returns the pictures without a WebP copy (pictures); the window makes them and calls again with webpDone." {
		var pkg = readPackage(arguments.jobId);
		var state = loadState(arguments.jobId);
		var stepName = "";
		var list = [];
		var size = 0;
		var last = 0;
		var i = 0;
		var started = getTickCount();
		// The authors travel with the state while it runs, for authorId(); saveState leaves them out.
		state["authors"] = pkg.authors;
		state["allowedHosts"] = isArray(pkg.source.downloadHosts ?: "") ? pkg.source.downloadHosts : [];
		state["memberGroups"] = isStruct(pkg.memberGroups ?: "") ? pkg.memberGroups : {};
		state["keepGroupIds"] = not isStruct(pkg.memberGroups ?: "") and (pkg.source.url ?: "") eq application.blogHostUrl;
		// Makes the groups' tables before a transaction starts.
		if (structCount(state.memberGroups) and structKeyExists(application, "memberGroups")) {
			application.memberGroups.getGroups();
		}
		if (state.finished) {
			return progressOf(state, pkg);
		}
		cfsetting(requesttimeout="300");
		// Several small batches per request while there's time: fewer round trips, still well inside the timeout.
		while (not state.finished and getTickCount() - started lt 15000) {
			stepName = variables.steps[state.step];
			if (stepName eq "media" and arguments.makeWebp and not structKeyExists(state, "webp")) {
				if (not arguments.webpDone) {
					saveState(arguments.jobId, state);
					local.answer = progressOf(state, pkg);
					local.answer["pictures"] = webpCandidates(pkg, false);
					return local.answer;
				}
				// The addresses to use instead, as the posts and picture records are written.
				state["webp"] = {};
				for (local.picture in webpCandidates(pkg, true)) {
					state.webp[mid(local.picture.rel, len("enclosures/") + 1, len(local.picture.rel))] = true;
				}
			}
			if (stepName eq "finish") {
				finishImport(state, pkg);
				state.finished = true;
				break;
			}
			list = listForStep(pkg, stepName);
			size = variables.batch[stepName];
			last = min(arrayLen(list), state.index + size - 1);
			transaction {
				for (i = state.index; i <= last; i++) {
					importOne(stepName, list[i], state, arguments.jobId);
				}
			}
			state.done[stepName] = max(0, last);
			if (last gte arrayLen(list)) {
				state.step++;
				state.index = 1;
			} else {
				state.index = last + 1;
			}
			saveState(arguments.jobId, state);
		}
		saveState(arguments.jobId, state);
		if (state.finished) {
			try {
				cfdirectory(action="delete", directory="#jobFolder(arguments.jobId)#/files", recurse="true");
			} catch (any cfcatch) {
			}
		}
		return progressOf(state, pkg);
	}

public void function discard(required string jobId) output="false" hint="Deletes a job's folder (a preview that wasn't imported)." {
	if (reFind("^[a-f0-9]{32}$", arguments.jobId) and directoryExists(jobFolder(arguments.jobId))) {
		cfdirectory(action="delete", directory=jobFolder(arguments.jobId), recurse="true");
	}
}

//***********************************************************************************************
//	One row of one step
//************************************************************************************************

	private void function importOne(required string step, required any item, required struct state, required string jobId) output="false" {
		var maps = arguments.state.maps;
		var blogId = application.BlogDbObj.getBlogId();
		var id = 0;
		var refs = {};
		var fields = "";
		var k = "";
		switch (arguments.step) {
			case "categories":
				fields = item.fields ?: {};
				id = findId("Category", "CategoryId", "CategoryUuid", item.key);
				// A category with the same alias is the same category (moving a blog into one that already has "ColdFusion"): the
				// package's posts go in it, and it stays as this blog has it.
				if (not id and len(fields.CategoryAlias ?: "")) {
					id = scalar("SELECT MIN(CategoryId) AS v FROM Category WHERE BlogRef = :blogId AND CategoryAlias = :alias", { blogId: intParam(blogId), alias: textParam(fields.CategoryAlias) });
					if (id) {
						maps.categories[item.key] = id;
						return;
					}
				}
				fields["CategoryUuid"] = len(fields.CategoryUuid ?: "") ? fields.CategoryUuid : uuidFromKey(item.key);
				if (not len(fields.CategoryAlias ?: "")) {
					fields["CategoryAlias"] = "category-" & keyPart(fields.CategoryUuid);
				}
				id = writeRow("Category", "CategoryId", id, fields, { "BlogRef": blogId });
				maps.categories[item.key] = id;
				break;
			case "tags":
				fields = item.fields ?: {};
				id = findId("Tag", "TagId", "TagUuid", item.key);
				if (not id and len(fields.TagAlias ?: "")) {
					id = scalar("SELECT MIN(TagId) AS v FROM Tag WHERE BlogRef = :blogId AND TagAlias = :alias", { blogId: intParam(blogId), alias: textParam(fields.TagAlias) });
					if (id) {
						maps.tags[item.key] = id;
						return;
					}
				}
				fields["TagUuid"] = len(fields.TagUuid ?: "") ? fields.TagUuid : uuidFromKey(item.key);
				if (not len(fields.TagAlias ?: "")) {
					fields["TagAlias"] = "tag-" & keyPart(fields.TagUuid);
				}
				id = writeRow("Tag", "TagId", id, fields, { "BlogRef": blogId });
				maps.tags[item.key] = id;
				break;
			case "media":
				local.oldUrl = "";
				local.mimeType = item.mimeType ?: "";
				fields = untokenizeAll(item.fields ?: {}, arguments.state.failedDownloads ?: {}, arguments.state.webp ?: {});
				if (structCount(arguments.state.webp ?: {}) and reFindNoCase("\.webp$", fields.MediaUrl ?: "") and not reFindNoCase("\.webp$", item.fields.MediaUrl)) {
					local.oldUrl = untokenizeAll({ "u": item.fields.MediaUrl }, {}).u;
					local.mimeType = "image/webp";
					fields["MediaPath"] = urlDecode(fields.MediaUrl);
					try {
						fields["MediaSize"] = getFileInfo(localEnclosurePath(urlDecode(fields.MediaUrl))).size;
						local.size = createObject("component", application.rendererComponentPath).getLocalImageSize(urlDecode(fields.MediaUrl));
						if (isNumeric(local.size.width)) {
							fields["MediaWidth"] = local.size.width;
							fields["MediaHeight"] = local.size.height;
						}
					} catch (any cfcatch) {
					}
				}
				if (len(fields.MediaPath ?: "")) {
					fields["MediaPath"] = localEnclosurePath(fields.MediaPath);
				}
				id = 0;
				if (len(fields.MediaUrl ?: "")) {
					id = scalar("SELECT MIN(MediaId) AS v FROM Media WHERE MediaUrl = :url", { url: textParam(fields.MediaUrl) });
					// Imported before without a WebP copy: the same record.
					if (not id and len(local.oldUrl)) {
						id = scalar("SELECT MIN(MediaId) AS v FROM Media WHERE MediaUrl = :url", { url: textParam(local.oldUrl) });
					}
				}
				refs = {};
				if (len(item.mediaType ?: "")) {
					refs["MediaTypeRef"] = scalar("SELECT MIN(MediaTypeId) AS v FROM MediaType WHERE MediaTypeStrId = :t", { t: textParam(item.mediaType) });
				}
				if (len(local.mimeType)) {
					refs["MimeTypeRef"] = scalar("SELECT MIN(MimeTypeId) AS v FROM MimeType WHERE MimeType = :t", { t: textParam(local.mimeType) });
				}
				for (k in refs) {
					if (not val(refs[k])) {
						structDelete(refs, k);
					}
				}
				id = writeRow("Media", "MediaId", id, fields, refs);
				maps.media[item.key] = id;
				break;
			case "files":
				copyPackageFile(arguments.jobId, item, arguments.state);
				break;
			case "downloads":
				downloadFile(item, arguments.state);
				break;
			case "posts":
				fields = untokenizeAll(item.fields ?: {}, arguments.state.failedDownloads ?: {}, arguments.state.webp ?: {});
				id = findId("Post", "PostId", "PostUuid", item.key);
				fields["PostUuid"] = len(fields.PostUuid ?: "") ? fields.PostUuid : uuidFromKey(item.key);
				if (not len(fields.PostAlias ?: "")) {
					fields["PostAlias"] = application.blog.makeAddress(fields.Title ?: "post");
				}
				// A title without letters or digits of ours (Chinese, Russian): there is no id yet, so part of its key.
				if (not len(fields.PostAlias)) {
					fields["PostAlias"] = (isBoolean(fields.IsPage ?: "") and fields.IsPage ? "page-" : "post-") & keyPart(fields.PostUuid);
				}
				local.wantedAlias = fields.PostAlias;
				fields["PostAlias"] = uniqueAlias(fields.PostAlias, id);
				if (fields.PostAlias neq local.wantedAlias) {
					note(arguments.state, """" & (fields.Title ?: local.wantedAlias) & """ is at " & fields.PostAlias & ": this blog already has something at " & local.wantedAlias & ".");
				}
				cfloop(list="ReadAccess,Body,MoreBody", index="local.col") {
					if (structKeyExists(fields, local.col)) {
						fields[local.col] = mapGroups(fields[local.col], arguments.state);
					}
				}
				// A theme only if this blog has it; otherwise the blog's own.
				if (val(fields.ThemeRef ?: 0) and not themeExists(val(fields.ThemeRef))) {
					fields["ThemeRef"] = 0;
				}
				refs = { "BlogRef": blogId, "UserRef": authorId(item.authorKey ?: "", arguments.state) };
				if (len(item.enclosureKey ?: "") and structKeyExists(maps.media, item.enclosureKey)) {
					refs["EnclosureMediaRef"] = maps.media[item.enclosureKey];
				}
				id = writeRow("Post", "PostId", id, fields, refs);
				maps.posts[item.key] = id;
				break;
			case "links":
				if (not structKeyExists(maps.posts, item.key)) {
					return;
				}
				id = maps.posts[item.key];
				relink("PostCategoryLookup", "CategoryRef", id, item.categories ?: [], maps.categories);
				relink("PostTagLookup", "TagRef", id, item.tags ?: [], maps.tags);
				relink("RelatedPost", "RelatedPostRef", id, item.related ?: [], maps.posts);
				relink("PostMedia", "MediaRef", id, item.assets ?: [], maps.media);
				if (isArray(item.oldUrls ?: "") and arrayLen(item.oldUrls)) {
					saveOldUrls(id, item.oldUrls);
				}
				break;
			case "commenters":
				fields = item.fields ?: {};
				id = 0;
				if (len(trim(fields.Email ?: ""))) {
					id = scalar("SELECT MIN(CommenterId) AS v FROM Commenter WHERE Email = :email", { email: textParam(trim(fields.Email)) });
				}
				// An existing commenter keeps their own bans and settings; only a new one gets the package's.
				if (not id) {
					id = writeRow("Commenter", "CommenterId", 0, fields, {});
				}
				maps.commenters[item.key] = id;
				break;
			case "comments":
				if (not structKeyExists(maps.posts, item.postKey ?: "")) {
					note(arguments.state, "A comment was skipped: its post isn't in the package.");
					return;
				}
				fields = untokenizeAll(item.fields ?: {}, arguments.state.failedDownloads ?: {}, arguments.state.webp ?: {});
				id = findId("Comment", "CommentId", "CommentUuid", item.key);
				fields["CommentUuid"] = len(fields.CommentUuid ?: "") ? fields.CommentUuid : uuidFromKey(item.key);
				refs = { "BlogRef": blogId, "PostRef": maps.posts[item.postKey] };
				if (len(item.commenterKey ?: "") and structKeyExists(maps.commenters, item.commenterKey)) {
					refs["CommenterRef"] = maps.commenters[item.commenterKey];
				}
				if (len(item.authorKey ?: "")) {
					refs["UserRef"] = authorId(item.authorKey, arguments.state, false);
				}
				if (not val(refs.UserRef ?: 0)) {
					structDelete(refs, "UserRef");
				}
				id = writeRow("Comment", "CommentId", id, fields, refs);
				maps.comments[item.key] = id;
				break;
			case "parents":
				// Replies point at their parent comment, and child categories at their parent, once all of them exist.
				if (structKeyExists(item, "postKey")) {
					if (len(item.parentKey ?: "") and structKeyExists(maps.comments, item.key) and structKeyExists(maps.comments, item.parentKey)) {
						queryExecute("UPDATE #application.sqlComment# SET ParentCommentRef = :p WHERE CommentId = :id", { p: intParam(maps.comments[item.parentKey]), id: intParam(maps.comments[item.key]) });
					}
				} else if (len(item.parentKey ?: "") and structKeyExists(maps.categories, item.key) and structKeyExists(maps.categories, item.parentKey)) {
					queryExecute("UPDATE Category SET ParentCategoryRef = :p WHERE CategoryId = :id", { p: intParam(maps.categories[item.parentKey]), id: intParam(maps.categories[item.key]) });
				}
				break;
		}
	}

private void function finishImport(required struct state, struct pkg=structNew()) output="false" hint="After the last row: the package's languages and wording are added, and the cached pages are cleared so the imported posts show." {
	importLanguages(arguments.pkg, arguments.state);
	importWording(arguments.pkg, arguments.state);
	try {cfcache(action="flush");} catch (any cfcatch) {}
	// Galaxie's own saved pages too (2026-12-19): an imported post that already had a saved page showed its old text until the
	// page expired or someone pressed Refresh Site. The same clearing Refresh Site does; a folder that can't be cleared is rebuilt
	// when it expires, so it mustn't fail the import.
	try {application.blog.flushGalaxieCache(type="all");} catch (any cfcatch) {}
	// The old addresses are read again on the next request (Application.cfc moveOldAddress).
	structDelete(application, "galaxieOldUrls");
	structDelete(application, "galaxiePackageHelper");
	arguments.state["ended"] = dateTimeFormat(now(), "yyyy-mm-dd'T'HH:nn:ss");
}

//***********************************************************************************************
//	Languages and the owner's wording (5.35)
//************************************************************************************************

	private array function languagesForPackage() output="false" hint="The blog's languages: [{ code, locale, name, direction, isMain, active }]. Empty when it has only its main language." {
		var result = [];
		var language = "";
		var all = [];
		try {
			all = application.blog.getTranslations().getLanguages(false);
		} catch (any cfcatch) {
			return result;
		}
		if (arrayLen(all) lt 2) {
			return result;
		}
		for (language in all) {
			arrayAppend(result, { "code": language.code, "locale": language.locale, "name": language.name, "direction": language.direction, "isMain": language.isMain ? true : false, "active": language.active ? true : false });
		}
		return result;
	}

	private array function wordingForPackage() output="false" hint="The owner's own wording: [{ language, key, form, value }]." {
		var result = [];
		var kept = {};
		var code = "";
		var key = "";
		var formName = "";
		try {
			kept = application.blog.getWording().load();
		} catch (any cfcatch) {
			return result;
		}
		for (code in kept) {
			for (key in kept[code]) {
				if (isStruct(kept[code][key])) {
					for (formName in kept[code][key]) {
						arrayAppend(result, { "language": code, "key": key, "form": formName, "value": kept[code][key][formName] });
					}
				} else {
					arrayAppend(result, { "language": code, "key": key, "form": "text", "value": kept[code][key] });
				}
			}
		}
		return result;
	}

	private void function importLanguages(required struct pkg, required struct state) output="false" hint="Adds the package's languages this blog doesn't have. This blog keeps its own main language; one the package has as its main is added beside it." {
		var incoming = isArray(arguments.pkg.languages ?: "") ? arguments.pkg.languages : [];
		var current = [];
		var list = [];
		var have = {};
		var language = "";
		var mainCode = "";
		var added = 0;
		if (not arrayLen(incoming)) {
			return;
		}
		try {
			current = application.blog.getTranslations().getLanguages(false);
			for (language in current) {
				arrayAppend(list, { code: language.code, locale: language.locale, name: language.name, direction: language.direction, isMain: language.isMain, active: language.active });
				have[lCase(language.code)] = true;
				if (language.isMain) {
					mainCode = lCase(language.code);
				}
			}
			for (language in incoming) {
				if (not isStruct(language) or not len(language.code ?: "") or structKeyExists(have, lCase(language.code))) {
					continue;
				}
				// The base language of this blog's main one (en for en-US) is the same language: not added twice.
				if (listFirst(lCase(language.code), "-") eq listFirst(mainCode, "-") and (language.isMain ?: false)) {
					continue;
				}
				arrayAppend(list, { code: language.code, locale: language.locale ?: "", name: language.name ?: language.code, direction: language.direction ?: "ltr", isMain: false, active: not structKeyExists(language, "active") or not isBoolean(language.active) or language.active });
				have[lCase(language.code)] = true;
				added++;
			}
			if (added) {
				application.blog.getTranslations().saveLanguages(list);
				note(arguments.state, "#added# language#added eq 1 ? '' : 's'# from the package #added eq 1 ? 'was' : 'were'# added in Languages.");
			}
		} catch (any cfcatch) {
			note(arguments.state, "The package's languages couldn't be added: #cfcatch.message#");
		}
	}

	private void function importWording(required struct pkg, required struct state) output="false" hint="Puts the package's own wording in. A phrase this blog's Galaxie doesn't have, or that no longer fits it (its {names} changed), is left out and counted." {
		var incoming = isArray(arguments.pkg.wording ?: "") ? arguments.pkg.wording : [];
		var byLanguage = {};
		var row = "";
		var code = "";
		var result = {};
		var bad = {};
		var kept = [];
		var change = "";
		var error = "";
		var saved = 0;
		var skipped = 0;
		if (not arrayLen(incoming)) {
			return;
		}
		for (row in incoming) {
			if (not isStruct(row) or not len(row.language ?: "") or not len(row.key ?: "")) {
				continue;
			}
			if (not structKeyExists(byLanguage, row.language)) {
				byLanguage[row.language] = [];
			}
			arrayAppend(byLanguage[row.language], { key: row.key, form: row.form ?: "text", value: corePackagePhrase(row.value ?: "") });
		}
		for (code in byLanguage) {
			try {
				result = application.blog.getWording().save(code, byLanguage[code]);
				if (arrayLen(result.errors)) {
					// All or nothing in save(): leave out the phrases it refused and save the rest.
					bad = {};
					for (error in result.errors) {
						bad[error.key & "|" & error.form] = true;
					}
					kept = [];
					for (change in byLanguage[code]) {
						if (not structKeyExists(bad, change.key & "|" & change.form)) {
							arrayAppend(kept, change);
						}
					}
					skipped += arrayLen(byLanguage[code]) - arrayLen(kept);
					result = arrayLen(kept) ? application.blog.getWording().save(code, kept) : { saved: 0, errors: [] };
				}
				saved += result.saved;
			} catch (any cfcatch) {
				skipped += arrayLen(byLanguage[code]);
			}
		}
		if (saved) {
			note(arguments.state, "#saved# phrase#saved eq 1 ? '' : 's'# of your own wording came with the package.");
		}
		if (skipped) {
			note(arguments.state, "#skipped# phrase#skipped eq 1 ? '' : 's'# of the package's wording didn't fit this blog's Galaxie and #skipped eq 1 ? 'was' : 'were'# left out.");
		}
	}

	private string function corePackagePhrase(required string text) output="false" hint="A packaged phrase as the Wording editor takes it: without the leading space and closing <br/> Galaxie adds back." {
		var out = arguments.text;
		if (right(out, 5) eq "<br/>") {
			out = left(out, len(out) - 5);
		}
		return trim(out);
	}

//***********************************************************************************************
//	Rows
//************************************************************************************************

	private numeric function writeRow(required string table, required string idColumn, required numeric id hint="0 to insert.", required struct fields, required struct refs) output="false" hint="Inserts or updates one row from package fields plus references. Only columns this blog's table has are written, each with its own type." {
		var cols = tableColumns(arguments.table);
		var skip = variables.skipColumns[arguments.table] ?: "";
		var names = [];
		var params = {};
		var name = "";
		var p = 0;
		for (name in arguments.fields) {
			if (structKeyExists(cols, name) and not listFindNoCase(skip, name) and name neq arguments.idColumn) {
				p++;
				arrayAppend(names, cols[name].name);
				params["v" & p] = typedParam(arguments.fields[name], cols[name]);
			}
		}
		for (name in arguments.refs) {
			if (structKeyExists(cols, name)) {
				p++;
				arrayAppend(names, cols[name].name);
				params["v" & p] = intParam(arguments.refs[name]);
			}
		}
		// Galaxie's own default for every column the package leaves out (eg. "" for PostHeader), as a save through the post editor
		// would give it: Galaxie's pages expect those columns to have a value, and Lucee stops on a missing one.
		var defaults = entityDefaults(arguments.table);
		if (arguments.id) {
			var sets = [];
			var n = 0;
			cfloop(from="1", to=arrayLen(names), index="n") {
				arrayAppend(sets, sqlName(names[n]) & " = :v" & n);
			}
			// An existing row keeps what it has; only an empty (NULL) column gets the default.
			n = 0;
			for (name in defaults) {
				if (structKeyExists(cols, name) and not arrayFindNoCase(names, cols[name].name) and not listFindNoCase(skip, name) and name neq arguments.idColumn) {
					n++;
					arrayAppend(sets, sqlName(cols[name].name) & " = COALESCE(" & sqlName(cols[name].name) & ", :d" & n & ")");
					params["d" & n] = typedParam(defaults[name], cols[name]);
				}
			}
			if (arrayLen(sets)) {
				params["rowId"] = intParam(arguments.id);
				queryExecute("UPDATE " & sqlName(arguments.table) & " SET " & arrayToList(sets, ", ") & " WHERE " & arguments.idColumn & " = :rowId", params);
			}
			return arguments.id;
		}
		for (name in defaults) {
			if (structKeyExists(cols, name) and not arrayFindNoCase(names, cols[name].name) and not listFindNoCase(skip, name) and name neq arguments.idColumn) {
				p++;
				arrayAppend(names, cols[name].name);
				params["v" & p] = typedParam(defaults[name], cols[name]);
			}
		}
		cfquery(result="local.added") {
			writeOutput(" INSERT INTO #sqlName(arguments.table)# (#sqlNames(names)#)
				VALUES ( ");
			cfloop(from="1", to=arrayLen(names), index="p") {
				if (p gt 1) {
					writeOutput(" , ");
				}
				cfqueryparam(attributeCollection=params['v' & p]);
			}
			writeOutput(" ) ");
		}
		if (isStruct(local.added ?: "")) {
			if (structKeyExists(local.added, "generatedKey") and val(local.added.generatedKey)) {
				return val(local.added.generatedKey);
			}
			if (structKeyExists(local.added, "identitycol") and val(local.added.identitycol)) {
				return val(local.added.identitycol);
			}
		}
		return scalar("SELECT MAX(" & arguments.idColumn & ") AS v FROM " & sqlName(arguments.table), {});
	}

private void function relink(required string table, required string refColumn, required numeric postId, required array keys, required struct map) output="false" hint="Makes a post's links in one lookup table exactly the package's (the ones this import knows; links to things the package doesn't have are left alone)." {
	var wanted = {};
	var key = "";
	var have = "";
	var hasDate = structKeyExists(tableColumns(arguments.table), "Date");
	for (key in arguments.keys) {
		if (structKeyExists(arguments.map, key)) {wanted[arguments.map[key]] = true;}
	}
	have = queryExecute("SELECT " & arguments.refColumn & " AS v FROM " & sqlName(arguments.table) & " WHERE PostRef = :postId", { postId: intParam(arguments.postId) });
	cfloop(query="have") {
		if (structKeyExists(wanted, have.v)) {structDelete(wanted, have.v);}
	}
	cfloop(collection=wanted, item="key") {
		if (hasDate) {
			queryExecute("INSERT INTO " & sqlName(arguments.table) & " (PostRef, " & arguments.refColumn & ", #application.sqlDate#) VALUES (:postId, :ref, :d)", { postId: intParam(arguments.postId), ref: intParam(key), d: { value: now(), cfsqltype: "cf_sql_timestamp" } });
		} else {
			queryExecute("INSERT INTO " & sqlName(arguments.table) & " (PostRef, " & arguments.refColumn & ") VALUES (:postId, :ref)", { postId: intParam(arguments.postId), ref: intParam(key) });
		}
	}
}

private numeric function findId(required string table, required string idColumn, required string uuidColumn, required string key) output="false" hint="The row with this UUID in this blog, or 0." {
	var uuid = reFindNoCase("^[A-F0-9-]{35,36}$", arguments.key) ? arguments.key : uuidFromKey(arguments.key);
	return scalar("SELECT MIN(" & arguments.idColumn & ") AS v FROM " & sqlName(arguments.table) & " WHERE " & arguments.uuidColumn & " = :uuid AND BlogRef = :blogId",
		{ uuid: textParam(uuid), blogId: intParam(application.BlogDbObj.getBlogId()) });
}

private numeric function authorId(required string authorKey, required struct state, boolean fallBackToImporter="true") output="false" hint="This blog's user for a package author: the same user name, else the same email, else (for posts) the person importing." {
	var maps = arguments.state.maps;
	var author = "";
	var a = "";
	var id = 0;
	if (len(arguments.authorKey) and structKeyExists(maps.authors, arguments.authorKey)) {
		return maps.authors[arguments.authorKey];
	}
	if (len(arguments.authorKey)) {
		for (a in arguments.state.authors ?: []) {
			if (a.key eq arguments.authorKey) {author = a;}
		}
		if (isStruct(author)) {
			if (len(author.userName ?: "")) {
				id = scalar("SELECT MIN(UserId) AS v FROM Users WHERE BlogRef = :blogId AND UserName = :u", { blogId: intParam(application.BlogDbObj.getBlogId()), u: textParam(author.userName) });
			}
			if (not id and len(author.email ?: "")) {
				id = scalar("SELECT MIN(UserId) AS v FROM Users WHERE BlogRef = :blogId AND Email = :e", { blogId: intParam(application.BlogDbObj.getBlogId()), e: textParam(author.email) });
			}
			if (not id and arguments.fallBackToImporter) {
				note(arguments.state, "Posts by " & (len(author.displayName ?: "") ? author.displayName : (author.userName ?: "an author")) & " are under your name: this blog has no user with that user name or email.");
			}
		}
	}
	if (not id and arguments.fallBackToImporter) {
		id = val(session.userId ?: 0);
		if (not id) {id = scalar("SELECT MIN(UserId) AS v FROM Users WHERE BlogRef = :blogId", { blogId: intParam(application.BlogDbObj.getBlogId()) });}
	}
	if (len(arguments.authorKey)) {maps.authors[arguments.authorKey] = id;}
	return id;
}

	private struct function groupNames(required array posts) output="false" hint="The member groups the posts mention: { 'id1': 'Board' }." {
		var names = {};
		var used = {};
		var item = "";
		var found = "";
		var id = "";
		if (not structKeyExists(application, "memberGroups")) {
			return names;
		}
		for (item in arguments.posts) {
			cfloop(list="ReadAccess,Body,MoreBody", index="local.col") {
				for (found in reMatch('groups:,[0-9,]+', item.fields[local.col] ?: '')) {
					cfloop(list=listRest(found, ':'), index="id") {
						used["id" & id] = true;
					}
				}
			}
		}
		if (structCount(used)) {
			for (item in application.memberGroups.getGroups()) {
				if (structKeyExists(used, "id" & item.groupId)) {
					names["id" & item.groupId] = item.name;
				}
			}
		}
		return names;
	}

	private string function mapGroups(required string value, required struct state) output="false" hint="The value with this blog's ids for the package's member groups." {
		var v = arguments.value;
		var out = "";
		var found = "";
		var ids = "";
		var id = "";
		var pos = 1;
		// A package without the names: its ids are right only on the blog it came from (a deleted post brought back).
		if (not find("groups:,", v) or (arguments.state.keepGroupIds ?: false)) {
			return v;
		}
		while (true) {
			found = reFind("groups:,[0-9,]+", v, pos, true);
			if (not found.pos[1]) {
				break;
			}
			ids = "";
			cfloop(list=mid(v, found.pos[1] + 8, found.len[1]), index="id") {
				if (isNumeric(id)) {
					ids = listAppend(ids, groupFor(id, arguments.state));
				}
			}
			// 0 is no group: only admins can read it.
			out &= mid(v, pos, found.pos[1] - pos) & "groups:," & (len(ids) ? ids : "0") & ",";
			pos = found.pos[1] + found.len[1];
		}
		return out & mid(v, pos, len(v));
	}

	private numeric function groupFor(required string packageId, required struct state) output="false" hint="This blog's group with the same name; a new, empty one when there's none. 0 when the package doesn't say which it was." {
		var key = "id" & arguments.packageId;
		var name = arguments.state.memberGroups[key] ?: "";
		var group = "";
		var saved = "";
		if (not len(name) or not structKeyExists(application, "memberGroups")) {
			note(arguments.state, "A post is for a member group this package doesn't name, so only you and the other admins can read it. Pick who can read it in Edit Post.");
			return 0;
		}
		for (group in application.memberGroups.getGroups()) {
			if (compareNoCase(group.name, name) eq 0) {
				return group.groupId;
			}
		}
		saved = application.memberGroups.saveGroup(0, name);
		note(arguments.state, "The member group " & name & " was added, with nobody in it yet. Choose who is in it in Member Groups.");
		return val(saved.groupId);
	}

	private boolean function themeExists(required numeric themeId) output="false" {
		var params = { id: intParam(arguments.themeId) };
		return scalar("SELECT COUNT(*) AS v FROM Theme WHERE ThemeId = :id", params) gt 0;
	}

	public boolean function rememberOldAddress(required numeric postId, required string oldUrl, required string newUrl) output="false" hint="A live post's address changed (a new alias, or a new date for a post; 2026-12-10, SEO audit): its old address is kept in PostOldUrl, so a visit there gets a 301 to the new one (Application.cfc moveOldAddress), the same as an imported post's address. Changing it back takes the kept address away again. True when something was saved." {
		var oldPath = left(publicOldPath(arguments.oldUrl), 500);
		var newPath = left(publicOldPath(arguments.newUrl), 500);
		var params = {};
		if (not len(oldPath) or oldPath eq newPath or arguments.postId lte 0) {
			return false;
		}
		ensureOldUrlTable();
		params = { blogId: intParam(application.BlogDbObj.getBlogId()), postId: intParam(arguments.postId), oldPath: textParam(oldPath), newPath: textParam(newPath) };
		// The new address is a page of its own again, never a redirect (eg. a post renamed and then renamed back).
		queryExecute("DELETE FROM PostOldUrl WHERE BlogRef = :blogId AND OldPath = :newPath", params);
		// Another post used to have this address: it now belongs to this post's old address, the newer meaning.
		queryExecute("DELETE FROM PostOldUrl WHERE BlogRef = :blogId AND OldPath = :oldPath", params);
		queryExecute("INSERT INTO PostOldUrl (BlogRef, PostRef, OldPath, #application.sqlDate#) VALUES (:blogId, :postId, :oldPath, :d)",
			{ blogId: params.blogId, postId: params.postId, oldPath: params.oldPath, d: { value: now(), cfsqltype: "cf_sql_timestamp" } });
		// Read again on the next request.
		structDelete(application, "galaxieOldUrls");
		return true;
	}

	public string function publicOldPath(required string address) output="false" hint="normalizeOldPath, without the /index.cfm part of a blog's own address, so /index.cfm/2019/1/2/a-post and /2019/1/2/a-post are one address." {
		return normalizeOldPath(reReplaceNoCase(arguments.address, "/index\.cfm(/|$)", "/"));
	}

	public array function getOldAddresses(required numeric postId) output="false" hint="The old addresses that send visitors to a post: [{ path, date }], newest first." {
		var q = "";
		var out = [];
		try {
			q = queryExecute("SELECT OldPath, #application.sqlDate# FROM PostOldUrl WHERE BlogRef = :blogId AND PostRef = :postId ORDER BY #application.sqlDate# DESC",
				{ blogId: intParam(application.BlogDbObj.getBlogId()), postId: intParam(arguments.postId) });
			for (var row in q) { arrayAppend(out, { path: row.OldPath, date: row.Date }); }
		} catch (any cfcatch) {
			// No table yet: none.
		}
		return out;
	}

	private boolean function oldUrlExists(required string path) output="false" {
		var params = { blogId: intParam(application.BlogDbObj.getBlogId()), path: textParam(arguments.path) };
		return scalar("SELECT COUNT(*) AS v FROM PostOldUrl WHERE BlogRef = :blogId AND OldPath = :path", params) gt 0;
	}

	private string function keyPart(required string uuid) output="false" hint="Eight letters and digits of an id, for an address: the same ones each time the package is imported." {
		return left(lCase(reReplace(arguments.uuid, "[^A-Za-z0-9]", "", "all")) & "00000000", 8);
	}

	private string function uniqueAlias(required string alias, required numeric ownId) output="false" hint="The alias, with -2, -3... added when another post in this blog already has it." {
		var candidate = left(arguments.alias, 100);
		// PostAlias holds 100
		var n = 1;
		while (aliasTaken(candidate, arguments.ownId)) {
			n++;
			candidate = left(arguments.alias, 95) & "-" & n;
		}
		return candidate;
	}

private boolean function aliasTaken(required string alias, required numeric ownId) output="false" {
	return scalar("SELECT COUNT(*) AS v FROM Post WHERE BlogRef = :blogId AND PostAlias = :alias AND PostId <> :own",
		{ blogId: intParam(application.BlogDbObj.getBlogId()), alias: textParam(arguments.alias), own: intParam(arguments.ownId) }) gt 0;
}

//***********************************************************************************************
//	Pictures
//************************************************************************************************

	private void function copyPackageFile(required string jobId, required string rel hint="enclosures/...", required struct state) output="false" hint="Copies one picture from the job into this blog's enclosures folder. A file that's already there is kept." {
		var from = jobFolder(arguments.jobId) & "/files/" & arguments.rel;
		var to = "";
		if (not isSafeEnclosurePath(arguments.rel) or not fileExists(from)) {
			return;
		}
		to = enclosureFolder() & "/" & mid(arguments.rel, len("enclosures/") + 1, len(arguments.rel));
		if (fileExists(to)) {
			return;
		}
		if (not directoryExists(getDirectoryFromPath(to))) {
			cfdirectory(action="create", directory=getDirectoryFromPath(to), recurse="true", mode="755");
		}
		// Readable by the web server: on Linux the copy was private to ColdFusion.
		cffile(action="copy", source=from, destination=to, mode="644");
	}

	private array function webpCandidates(required struct pkg, required boolean withCopy) output="false" hint="The import's JPG and PNG pictures: [{ rel, url, hero }], the ones with a WebP copy or the ones without. hero: it's a post's main picture." {
		var out = [];
		var rels = duplicate(arguments.pkg.files);
		var heroes = {};
		var rel = "";
		var item = "";
		var root = enclosureFolder() & "/";
		for (item in arguments.pkg.remoteFiles) {
			arrayAppend(rels, item.rel ?: "");
		}
		for (item in arguments.pkg.media) {
			heroes["p:" & replace(urlDecode(item.fields.MediaUrl ?: ""), variables.enclosureToken, "")] = true;
		}
		for (item in arguments.pkg.posts) {
			heroes["p:" & replace(urlDecode(item.fields.HeroCoverImageUrl ?: ""), variables.enclosureToken, "")] = true;
		}
		for (rel in rels) {
			local.inner = mid(rel, len("enclosures/") + 1, len(rel));
			if (reFindNoCase("\.(jpe?g|png)$", rel) and isSafeEnclosurePath(rel) and not isMadePicture(local.inner) and fileExists(root & local.inner)) {
				local.base = reReplace(local.inner, "\.[^.]+$", "");
				// photo.jpg and photo.png would share one WebP, so those two stay as they are.
				local.sameName = 0;
				cfloop(list="jpg,jpeg,png", index="local.ending") {
					if (fileExists(root & local.base & "." & local.ending)) {
						local.sameName++;
					}
				}
				if (local.sameName lte 1 and fileExists(root & local.base & ".webp") eq arguments.withCopy) {
					arrayAppend(out, { "rel": rel, "url": (application.baseUrl ?: "") & "/enclosures/" & replace(replace(encodeForURL(local.inner), "%2F", "/", "all"), "+", "%20", "all"), "hero": structKeyExists(heroes, "p:" & local.inner) });
				}
			}
		}
		return out;
	}

	public boolean function saveWebpCopy(required string jobId, required string rel hint="enclosures/...", required string copyPath hint="The uploaded WebP, or empty.", required boolean hero) output="false" hint="Puts the WebP copy the browser made next to an imported picture. Without one (Safari) the server makes it where it can. A post's main picture also gets its card and the share picture emails use, when it has none." {
		var inner = mid(arguments.rel, len("enclosures/") + 1, len(arguments.rel));
		var picture = enclosureFolder() & "/" & inner;
		var target = reReplace(picture, "\.[^.]+$", "") & ".webp";
		var copy = arguments.copyPath;
		var start = "";
		var ImageObj = createObject("component", application.imageComponentPath);
		if (not directoryExists(jobFolder(arguments.jobId)) or not isSafeEnclosurePath(arguments.rel) or not reFindNoCase("\.(jpe?g|png)$", inner) or not fileExists(picture) or fileExists(target)) {
			return false;
		}
		if (not len(copy) and application.imageEngineSupportsWebP and application.serverSupportsWebP) {
			copy = ImageObj.createWebpCopy(picture);
		}
		if (not len(copy)) {
			return false;
		}
		// A WebP file starts with RIFF, its size and WEBP.
		start = left(binaryEncode(fileReadBinary(copy), "hex"), 24);
		if (left(start, 8) neq "52494646" or right(start, 8) neq "57454250") {
			return false;
		}
		cffile(action="copy", source=copy, destination=target, mode="644");
		if (copy neq arguments.copyPath) {
			fileDelete(copy);
		}
		if (arguments.hero) {
			try {
				if (not find("/", inner) and ImageObj.getCardImageUrl("/enclosures/" & inner) eq "/enclosures/" & inner) {
					ImageObj.createCardImage(picture);
				}
				if (structIsEmpty(application.blog.getHeroes().getShareCrop((application.baseUrl ?: "") & "/enclosures/" & inner, "classic"))) {
					ImageObj.createSocialMediaImages(expandPath((application.baseUrl ?: "") & "/enclosures") & "\" & replace(inner, "/", "\", "all"), "classic");
				}
			} catch (any cfcatch) {
				// The page still has its picture.
			}
		}
		return true;
	}

public boolean function isSafeEnclosurePath(required string rel) output="false" hint="enclosures/ followed by plain folder and file names with an allowed extension: no .., no drive, no code." {
	var r = replace(arguments.rel, "\", "/", "all");
	if (left(r, 11) neq "enclosures/" or find("..", r) or find(":", r) or find("//", r)) {return false;}
	if (not reFind("^enclosures/[A-Za-z0-9 _.()+~-]+(/[A-Za-z0-9 _.()+~-]+)*$", r)) {return false;}
	return listFindNoCase(variables.allowedExtensions, listLast(r, ".")) gt 0;
}

	private string function tokenizeEnclosures(required string value, required struct files) output="false" hint="This blog's picture addresses become {{galaxie-enclosures}}/..., and each file is noted for the zip." {
		var v = arguments.value;
		var prefixes = [];
		var prefix = "";
		var found = "";
		var pos = 1;
		var rel = "";
		// Older posts can have a double slash (/blog//enclosures/).
		v = reReplaceNoCase(v, "([^:/])//+enclosures/", "\1/enclosures/", "all");
		// Longest first: the server's folder (a MediaPath), then the full address, then the address from the site's root.
		arrayAppend(prefixes, enclosureFolder() & "/");
		// The full address, also as old posts may have it: http or https, with or without www.
		if (len(application.blogHostUrl ?: "")) {
			local.host = reReplaceNoCase(application.blogHostUrl, "^https?://(www\.)?", "");
			cfloop(list="https://www.,https://,http://www.,http://", index="local.start") {
				arrayAppend(prefixes, local.start & local.host & "/enclosures/");
			}
		}
		// A Windows path to the enclosures folder: written with forward slashes so the prefix matches.
		if (find("\", v) and findNoCase(enclosureFolder(), replace(v, "\", "/", "all"))) {
			v = replace(v, "\", "/", "all");
		}
		for (prefix in prefixes) {
			v = replaceNoCase(v, prefix, variables.enclosureToken, "all");
		}
		// The address from the site's root (/blog/enclosures/ or /enclosures/), only where an address starts: at the start, or
		// after a quote, a bracket, a tag (the share pictures in a post's header), an equals sign or a space.
		v = reReplaceNoCase(v, "(^|[""'(=>\s])" & reEscape((application.baseUrl ?: "") & "/enclosures/"), "\1" & variables.enclosureToken, "all");
		// Note each file the value points at.
		pos = 1;
		while (true) {
			found = reFind("\{\{galaxie-enclosures\}\}/([^""'<>\s?##)]+)", v, pos, true);
			if (not found.pos[1]) {
				break;
			}
			rel = "enclosures/" & urlDecode(mid(v, found.pos[2], found.len[2]));
			if (isSafeEnclosurePath(rel)) {
				arguments.files[rel] = true;
			}
			pos = found.pos[1] + found.len[1];
		}
		return v;
	}

	private struct function untokenizeAll(required struct fields, struct failed hint="Pictures that couldn't be downloaded: { 'wix/name.jpg': 'https://old/address' }.", struct webp=structNew() hint="Pictures with a WebP copy: { 'name.jpg': true }. The address becomes the copy's.") output="false" {
		var out = duplicate(arguments.fields);
		var failedPictures = arguments.failed ?: {};
		var k = "";
		var rel = "";
		var target = (application.baseUrl ?: "") & "/enclosures/";
		for (k in out) {
			if (isSimpleValue(out[k]) and find(variables.enclosureToken, out[k])) {
				for (rel in failedPictures) {
					out[k] = replace(out[k], variables.enclosureToken & rel, failedPictures[rel], "all");
				}
			}
			// Not in the header, which can hold a share picture, nor for thumbnails and video covers: those stay as they were uploaded.
			if (structCount(arguments.webp) and isSimpleValue(out[k]) and find(variables.enclosureToken, out[k]) and not listFindNoCase("PostHeader,MediaThumbnailUrl,MediaVideoCoverUrl", k)) {
				local.mentioned = reMatchNoCase("\{\{galaxie-enclosures\}\}/[^""'<>?##]+?\.(jpe?g|png)", out[k]);
				for (rel in local.mentioned) {
					if (structKeyExists(arguments.webp, urlDecode(mid(rel, len(variables.enclosureToken) + 1, len(rel))))) {
						out[k] = replace(out[k], rel, reReplace(rel, "\.[^.]+$", ".webp"), "all");
					}
				}
			}
			if (isSimpleValue(out[k]) and find(variables.enclosureToken, out[k])) {
				out[k] = replace(out[k], variables.enclosureToken, target, "all");
			}
		}
		return out;
	}

private string function localEnclosurePath(required string value) output="false" hint="A picture's MediaPath on this server, from its address or the package's path." {
	var v = replace(arguments.value, "\", "/", "all");
	var marker = "/enclosures/";
	var pos = findNoCase(marker, v);
	if (pos) {
		return enclosureFolder() & "/" & mid(v, pos + len(marker), len(v));
	}
	return arguments.value;
}

private string function enclosureFolder() output="false" {
	return reReplace(replace(expandPath((application.baseUrl ?: "") & "/enclosures"), "\", "/", "all"), "/$", "");
}

//***********************************************************************************************
//	Old addresses: an imported post's address on the old blog sends visitors (and search engines) to its new one
//************************************************************************************************

public string function normalizeOldPath(required string address hint="A full address or a path, with or without a query string.") output="false" hint="How an old address is stored and looked up: the path from the site's root, lower case, without the last slash; only a ?p= or ?page_id= number is kept from the query string (WordPress's plain links). Empty when there's nothing to keep." {
	var a = trim(arguments.address);
	var path = "";
	var query = "";
	var keep = [];
	a = reReplaceNoCase(a, "^https?://[^/]+", "");
	path = listFirst(a & " ", "?##");
	path = trim(path);
	if (find("?", a)) {
		query = listFirst(listRest(a, "?") & " ", "##");
		keep = reMatchNoCase("(^|&)(p|page_id)=[0-9]+", trim(query));
	}
	// A server may hand a folder-style address over as .../index.cfm; old addresses never end that way.
	path = reReplaceNoCase(path, "/index\.cfm$", "");
	path = lCase(reReplace(urlDecode(path), "/+$", ""));
	if (arrayLen(keep)) {
		return path & "?" & lCase(reReplace(keep[1], "^&", ""));
	}
	return len(path) ? path : "";
}

	private void function saveOldUrls(required numeric postId, required array addresses) output="false" {
		var a = "";
		var path = "";
		ensureOldUrlTable();
		for (a in arguments.addresses) {
			path = left(normalizeOldPath(a), 500);
			if (len(path) and not oldUrlExists(path)) {
				queryExecute("INSERT INTO PostOldUrl (BlogRef, PostRef, OldPath, #application.sqlDate#) VALUES (:blogId, :postId, :path, :d)",
				{ blogId: intParam(application.BlogDbObj.getBlogId()), postId: intParam(arguments.postId), path: textParam(path), d: { value: now(), cfsqltype: "cf_sql_timestamp" } });
		}
	}
}

private void function ensureOldUrlTable() output="false" hint="Makes the PostOldUrl table the first time it's needed." {
	var updater = "";
	if (structKeyExists(variables, "oldUrlTableReady")) {return;}
	updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("PostOldUrl", {
		sqlServer: "CREATE TABLE PostOldUrl (PostOldUrlId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, OldPath NVARCHAR(500) NOT NULL, Date DATETIME NULL)",
		mySql: "CREATE TABLE PostOldUrl (PostOldUrlId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, OldPath VARCHAR(500) NOT NULL, Date DATETIME NULL, INDEX (OldPath(190))) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE PostOldUrl (PostOldUrlId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, OldPath VARCHAR(500) NOT NULL, Date TIMESTAMP NULL)"
	});
	variables.oldUrlTableReady = true;
}

//***********************************************************************************************
//	Pictures from the old site
//************************************************************************************************

	private void function downloadFile(required struct item hint="{ url, rel }", required struct state) output="false" hint="Downloads one picture the posts use from the old site into enclosures/. Only from the hosts the importer named (the old site), only pictures and documents, at most 25 MB; one that's already here is kept." {
		var target = "";
		var got = "";
		var host = lCase(reReplaceNoCase(arguments.item.url ?: "", "^https?://([^/:]+).*$", "\1"));
		if (not reFindNoCase("^https?://", arguments.item.url ?: "") or not isSafeEnclosurePath(arguments.item.rel ?: "")) {
			return;
		}
		if (not arrayFindNoCase(arguments.state.allowedHosts ?: [], host)) {
			note(arguments.state, "Pictures on other sites (eg. " & host & ") were left where they are.");
			return;
		}
		target = enclosureFolder() & "/" & mid(arguments.item.rel, len("enclosures/") + 1, len(arguments.item.rel));
		if (fileExists(target)) {
			arguments.state["downloaded"] = val(arguments.state.downloaded ?: 0) + 1;
			return;
		}
		try {
			cfhttp(url=arguments.item.url, method="get", getasbinary="yes", timeout="30", redirect="true", result="got", useragent="Galaxie Blog import");
			if (left(got.statusCode, 3) neq "200" or not isBinary(got.fileContent)) {
				downloadFailed(arguments.state, arguments.item, got.statusCode);
				return;
			}
			if (arrayLen(got.fileContent) gt variables.maxDownloadBytes) {
				downloadFailed(arguments.state, arguments.item, "larger than 25 MB");
				return;
			}
			if (not directoryExists(getDirectoryFromPath(target))) {
				cfdirectory(action="create", directory=getDirectoryFromPath(target), recurse="true", mode="755");
			}
			cffile(action="write", file=target, output=got.fileContent, mode="644");
			arguments.state["downloaded"] = val(arguments.state.downloaded ?: 0) + 1;
		} catch (any cfcatch) {
			downloadFailed(arguments.state, arguments.item, cfcatch.message);
		}
	}

private void function downloadFailed(required struct state, required struct item, required string why) output="false" hint="A picture that couldn't be copied: the posts keep its address on the old site (untokenizeAll), and the summary says so once." {
	if (not isStruct(arguments.state.failedDownloads ?: "")) {arguments.state["failedDownloads"] = {};}
	arguments.state.failedDownloads[mid(arguments.item.rel, len("enclosures/") + 1, len(arguments.item.rel))] = arguments.item.url;
	if (structCount(arguments.state.failedDownloads) eq 1) {
		note(arguments.state, "Some pictures couldn't be copied from the old site (eg. " & arguments.item.url & ": " & arguments.why & "). Those posts still show them from the old site, while it's up.");
	}
}

//***********************************************************************************************
//	Package, state, preview
//************************************************************************************************

private string function jobFolder(required string jobId) output="false" {
	if (not reFind("^[a-f0-9]{32}$", arguments.jobId)) {throw(type="GalaxiePackage", message="Unknown import.");}
	return replace(getTempDirectory(), "\", "/", "all") & "galaxie-import-" & arguments.jobId;
}

	private struct function readPackage(required string jobId) output="false" {
		var path = jobFolder(arguments.jobId) & "/content.json";
		var pkg = "";
		if (not fileExists(path)) {
			throw(type="GalaxiePackage", message="This import has expired. Please upload the package again.");
		}
		pkg = deserializeJSON(fileRead(path, "utf-8"));
		if ((pkg.format ?: "") neq "galaxie-blog-package") {
			throw(type="GalaxiePackage", message="This file isn't a Galaxie Blog package.");
		}
		if (val(pkg.formatVersion ?: 0) gt variables.formatVersion) {
			throw(type="GalaxiePackage", message="This package was made by a newer Galaxie Blog (#encodeForHtml(pkg.galaxieVersion ?: '')#). Please update this blog first.");
		}
		cfloop(list="authors,categories,tags,media,posts,commenters,comments,files,extraFiles,remoteFiles", index="local.part") {
			if (not isArray(pkg[local.part] ?: "")) {
				pkg[local.part] = [];
			}
		}
		return pkg;
	}

private struct function loadState(required string jobId) output="false" {
	var path = jobFolder(arguments.jobId) & "/state.json";
	var state = "";
	if (not fileExists(path)) {throw(type="GalaxiePackage", message="This import has expired. Please upload the package again.");}
	return deserializeJSON(fileRead(path, "utf-8"));
}

	private void function saveState(required string jobId, required struct state) output="false" {
		var copy = duplicate(arguments.state);
		structDelete(copy, "authors");
		structDelete(copy, "allowedHosts");
		structDelete(copy, "memberGroups");
		cffile(action="write", file="#jobFolder(arguments.jobId)#/state.json", output=serializeJSON(copy), charset="utf-8");
	}

	private array function listForStep(required struct pkg, required string step) output="false" {
		var parents = [];
		var item = "";
		switch (arguments.step) {
			case "links":
				return arguments.pkg.posts;
				break;
			case "files":
				parents = duplicate(arguments.pkg.files);
				for (item in arguments.pkg.extraFiles) {
					arrayAppend(parents, item);
				}
				return parents;
				break;
			case "downloads":
				return arguments.pkg.remoteFiles;
				break;
			case "parents":
				for (item in arguments.pkg.categories) {
					if (len(item.parentKey ?: "")) {
						arrayAppend(parents, item);
					}
				}
				for (item in arguments.pkg.comments) {
					if (len(item.parentKey ?: "")) {
						arrayAppend(parents, item);
					}
				}
				return parents;
				break;
		}
		return arguments.pkg[arguments.step];
	}

private struct function previewOf(required struct pkg) output="false" hint="What the package holds and how much of it this blog already has." {
	var p = arguments.pkg;
	var existing = 0;
	var item = "";
	var pages = 0;
	for (item in p.posts) {
		if (isBoolean(item.fields.IsPage ?: false) and (item.fields.IsPage ?: false)) {pages++;}
		if (findId("Post", "PostId", "PostUuid", len(item.fields.PostUuid ?: "") ? item.fields.PostUuid : item.key)) {existing++;}
	}
	return {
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
	};
}

private struct function progressOf(required struct state, required struct pkg) output="false" {
	var total = 0;
	var done = 0;
	var s = "";
	var labels = { "categories": "Categories", "tags": "Tags", "media": "Picture records", "files": "Pictures", "downloads": "Pictures from the old site", "posts": "Posts and pages",
		"links": "Categories, tags and related posts", "commenters": "Commenters", "comments": "Comments", "parents": "Replies", "finish": "Finishing" };
	for (s in variables.steps) {
		if (s neq "finish") {
			total += arrayLen(listForStep(arguments.pkg, s));
			done += val(arguments.state.done[s] ?: 0);
		}
	}
	return {
		"finished": arguments.state.finished,
		"stepLabel": arguments.state.finished ? "Done" : labels[variables.steps[min(arguments.state.step, arrayLen(variables.steps))]],
		"percent": arguments.state.finished ? 100 : (total ? min(99, int(done * 100 / total)) : 99),
		"counts": {
			"posts": structCount(arguments.state.maps.posts), "categories": structCount(arguments.state.maps.categories), "tags": structCount(arguments.state.maps.tags),
			"comments": structCount(arguments.state.maps.comments), "pictures": javacast("int", min(val(arguments.state.done.files ?: 0), arrayLen(arguments.pkg.files)) + val(arguments.state.downloaded ?: 0))
		},
		"notes": arguments.state.notes
	};
}

private struct function countsOf(required struct pkg, required numeric filesCopied) output="false" {
	return { "posts": arrayLen(arguments.pkg.posts), "categories": arrayLen(arguments.pkg.categories), "tags": arrayLen(arguments.pkg.tags),
		"comments": arrayLen(arguments.pkg.comments), "pictures": arguments.filesCopied };
}

private void function note(required struct state, required string text) output="false" hint="A message for the summary, once." {
	if (not arrayFind(arguments.state.notes, arguments.text) and arrayLen(arguments.state.notes) lt 50) {
		arrayAppend(arguments.state.notes, arguments.text);
	}
}

//***********************************************************************************************
//	Small helpers
//************************************************************************************************

private string function sqlName(required string name) output="false" hint="A table or column name for plain SQL: Date and Comment are reserved words on Oracle, so there they are quoted (in upper case)." {
	if (listFindNoCase("oracle,apacheDerby", application.databaseType ?: "") and listFindNoCase("Date,Comment", arguments.name)) {
		return '"' & uCase(arguments.name) & '"';
	}
	return arguments.name;
}

private string function sqlNames(required array names) output="false" {
	var out = [];
	for (var n in arguments.names) {arrayAppend(out, sqlName(n));}
	return arrayToList(out, ", ");
}

private struct function tableColumns(required string table) output="false" hint="This blog's columns for a table: { name: { name, type } }, read once per request from an empty select." {
	var q = "";
	var meta = "";
	var col = "";
	var cols = {};
	if (not structKeyExists(request, "galaxiePackageColumns")) {request.galaxiePackageColumns = {};}
	if (structKeyExists(request.galaxiePackageColumns, arguments.table)) {return request.galaxiePackageColumns[arguments.table];}
	q = queryExecute("SELECT * FROM " & sqlName(arguments.table) & " WHERE 1 = 0");
	meta = getMetadata(q);
	// Oracle gives every name in upper case: the package keeps Galaxie's own spelling (from the entity), as the other databases give it.
	var spelled = {};
	if (listFindNoCase("oracle,apacheDerby,db2", application.databaseType ?: "")) {
		try {
			for (var prop in getComponentMetadata((len(application.baseProxyUrl) ? application.baseComponentPath & "." : "") & "models.entities." & arguments.table).properties ?: []) {
				var spelling = reReplace(prop.fkcolumn ?: (prop.column ?: prop.name), "[`""]", "", "all");
				spelled[uCase(spelling)] = spelling;
			}
		} catch (any cfcatch) {}
	}
	for (col in meta) {
		var colName = spelled[uCase(col.name)] ?: col.name;
		cols[colName] = { name: colName, type: lCase(col.typeName ?: "") };
	}
	request.galaxiePackageColumns[arguments.table] = cols;
	return cols;
}

private struct function entityDefaults(required string table) output="false" hint="The default of each column Galaxie's ORM entity for this table gives one (models/entities/<Table>.cfc), once per request." {
	var defaults = {};
	var prop = "";
	var meta = "";
	if (not structKeyExists(request, "galaxiePackageDefaults")) {request.galaxiePackageDefaults = {};}
	if (structKeyExists(request.galaxiePackageDefaults, arguments.table)) {return request.galaxiePackageDefaults[arguments.table];}
	try {
		meta = getComponentMetadata((len(application.baseProxyUrl) ? application.baseComponentPath & "." : "") & "models.entities." & arguments.table);
		for (prop in meta.properties ?: []) {
			if (structKeyExists(prop, "default") and not structKeyExists(prop, "fieldtype")) {
				defaults[reReplace(prop.column ?: prop.name, "[`""]", "", "all")] = prop.default;
			}
		}
	} catch (any cfcatch) {}
	request.galaxiePackageDefaults[arguments.table] = defaults;
	return defaults;
}

private struct function rowFields(required query q, required numeric row, required string table) output="false" hint="One query row's own columns (not ids or references), with dates as text and empty values left out." {
	var out = {};
	var cols = tableColumns(arguments.table);
	var name = "";
	var value = "";
	var skip = variables.skipColumns[arguments.table] ?: "";
	cfloop(collection=cols, item="name") {
		if (listFindNoCase(skip, name) or not listFindNoCase(arguments.q.columnList, name)) {continue;}
		value = arguments.q[name][arguments.row];
		if (isDate(value) and reFindNoCase("date|time", cols[name].type)) {
			out[name] = dateTimeFormat(value, "yyyy-mm-dd'T'HH:nn:ss");
		} else if (isBinary(value)) {
			continue;
		} else if (len(toString(value))) {
			out[name] = toString(value);
		}
	}
	return out;
}

private struct function typedParam(required any value, required struct col) output="false" hint="A query param for a package value, typed by the receiving column." {
	var t = arguments.col.type;
	var v = isSimpleValue(arguments.value) ? toString(arguments.value) : serializeJSON(arguments.value);
	if (reFindNoCase("bit|bool", t)) {
		return { value: (isBoolean(v) and v) ? 1 : 0, cfsqltype: "cf_sql_bit", null: not len(v) };
	} else if (reFindNoCase("date|time", t)) {
		if (len(v) and isDate(replace(v, "T", " "))) {
			return { value: parseDateTime(replace(v, "T", " ")), cfsqltype: "cf_sql_timestamp" };
		}
		return { value: "", cfsqltype: "cf_sql_timestamp", null: true };
	} else if (reFindNoCase("^(int|integer|smallint|tinyint|bigint|mediumint)", t)) {
		return { value: val(v), cfsqltype: "cf_sql_bigint", null: not len(v) };
	} else if (reFindNoCase("decimal|numeric|float|double|real|money", t)) {
		return { value: val(v), cfsqltype: "cf_sql_double", null: not len(v) };
	}
	return { value: v, cfsqltype: (len(v) gt 3900 or reFindNoCase("text|max|clob|ntext", t)) ? "cf_sql_longvarchar" : "cf_sql_varchar" };
}

private string function keyFor(required any uuid, required string fallback) output="false" hint="A row's package key: its UUID when it has one." {
	return len(toString(arguments.uuid)) ? toString(arguments.uuid) : arguments.fallback;
}

public string function uuidFromKey(required string key) output="false" hint="The same 35-character UUID every time for the same key (eg. wordpress:example.com:post:42), so a second import finds what the first one made." {
	var h = uCase(hash(arguments.key, "MD5"));
	return mid(h, 1, 8) & "-" & mid(h, 9, 4) & "-" & mid(h, 13, 4) & "-" & mid(h, 17, 16);
}

private void function resolveIdKeys(required array items, required string field, required string prefix, required query q, required string idColumn, required string uuidColumn) output="false" hint="Turns id:<n> parent references into the parent's key." {
	var keys = {};
	var item = "";
	cfloop(query="arguments.q") {keys[arguments.q[arguments.idColumn][arguments.q.currentRow]] = keyFor(arguments.q[arguments.uuidColumn][arguments.q.currentRow], arguments.prefix & ":" & arguments.q[arguments.idColumn][arguments.q.currentRow]);}
	for (item in arguments.items) {
		if (left(item[arguments.field], 3) eq "id:") {
			item[arguments.field] = keys[mid(item[arguments.field], 4, 20)] ?: "";
		}
	}
}

private numeric function scalar(required string sql, required struct params) output="false" {
	var q = queryExecute(arguments.sql, arguments.params);
	return q.recordCount ? val(q.v) : 0;
}

private string function listQualifyIds(required string ids) output="false" hint="A comma list of whole numbers only, for an IN ()." {
	var out = [];
	var id = "";
	for (id in listToArray(arguments.ids)) {if (isValid("integer", id)) {arrayAppend(out, int(id));}}
	return arrayLen(out) ? arrayToList(out) : "0";
}

private string function reEscape(required string text) output="false" hint="Text made safe to use inside a regular expression." {
	return reReplace(arguments.text, "([.*+?^${}()|\[\]\\/])", "\\\1", "all");
}

private struct function intParam(required any value) output="false" {
	return { value: val(arguments.value), cfsqltype: "cf_sql_integer" };
}

private struct function textParam(required any value) output="false" {
	return { value: toString(arguments.value), cfsqltype: "cf_sql_varchar" };
}

}
