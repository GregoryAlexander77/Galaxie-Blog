component displayName="BlogCfcImporter" output="false" hint="Reads a BlogCFC blog straight from its database (a datasource added in the ColdFusion or Lucee Administrator) and writes a Galaxie Blog package's content.json for BlogPackage.cfc to import (2026-11-17, owner). Replaces the older two-step import (generateBlogCfcDataFiles.cfm + WDDX files + importBlogCfc.cfm). BlogCFC's own ids are UUIDs, so they become Galaxie's PostUuid, CategoryUuid and CommentUuid: running it again, or after the older import, updates instead of copying. Works on SQL Server and MySQL (plain SELECT *; only the columns a BlogCFC version has are read)." {

	// 2026-11-21: converted from tags to script (no change in what it does).

	public any function init() output="false" {
		return this;
	}

	public array function blogsIn(
		required string dsn
	) output="false"
			hint="The blog names in a BlogCFC database (one BlogCFC install can hold several). Throws a GalaxiePackage error when it isn't one." {
		var q = "";
		var names = [];
		try {
			q = queryExecute("SELECT DISTINCT blog FROM tblblogentries", {}, { datasource: arguments.dsn });
		} catch (any cfcatch) {
			throw(type="GalaxiePackage", message="That datasource doesn't have BlogCFC's tables (tblblogentries): #cfcatch.message#");
		}
		cfloop(query="q") {
			if (len(trim(q.blog))) {
				arrayAppend(names, trim(q.blog));
			}
		}
		return names;
	}

	public struct function build(
		required string dsn,
		string blogName="" hint="Which blog, when the database holds several.",
		string enclosureFolder="" hint="Optional: the old blog's enclosures folder on this server, for the pictures attached to entries."
	) output="false"
			hint="Makes the package content and starts an import job. Returns BlogPackage.openContent's { jobId, preview }." {
		var packager = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.BlogPackage" : "models.BlogPackage").init();
		var jobId = packager.newJobFolder();
		var filesFolder = packager.jobFilesFolder(jobId);
		var opts = { datasource: arguments.dsn };
		var blogs = blogsIn(arguments.dsn);
		var chosenBlog = arguments.blogName;
		var where = "";
		var params = {};
		var q = "";
		var pkg = "";
		var item = "";
		var byKey = {};
		var commenters = {};
		var files = {};
		var media = [];
		var notes = [];
		var name = "";
		var entryIds = {};

		if (arrayLen(blogs) gt 1 and not len(chosenBlog)) {
			throw(type="GalaxiePackage", message="This BlogCFC database holds #arrayLen(blogs)# blogs (#arrayToList(blogs, ', ')#). Type the name of the one to import.");
		}
		if (not len(chosenBlog) and arrayLen(blogs) eq 1) {
			chosenBlog = blogs[1];
		}
		if (len(chosenBlog)) {
			if (not arrayFindNoCase(blogs, chosenBlog)) {
				throw(type="GalaxiePackage", message="There's no blog called #encodeForHtml(chosenBlog)# in that database. It has: #encodeForHtml(arrayToList(blogs, ', '))#.");
			}
			where = " WHERE blog = :blog";
			params = { blog: { value: chosenBlog, cfsqltype: "cf_sql_varchar" } };
		}

		pkg = { "format": "galaxie-blog-package", "formatVersion": 1, "galaxieVersion": application.blog.getVersion(),
			"created": dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss"),
			"source": { "type": "blogcfc", "title": len(chosenBlog) ? chosenBlog : "BlogCFC", "url": "" },
			"authors": [], "categories": [], "tags": [], "media": [], "posts": [], "commenters": [], "comments": [], "files": [] };

		// Authors: BlogCFC's users. Matched to this blog's users by user name.
		try {
			q = queryExecute("SELECT * FROM tblusers" & where, params, opts);
			cfloop(query="q") {
				arrayAppend(pkg.authors, { "key": "user:" & lCase(q.username), "userName": toString(q.username),
					"displayName": columnOr(q, "name", q.currentRow), "fullName": columnOr(q, "name", q.currentRow), "email": columnOr(q, "email", q.currentRow) });
			}
		} catch (any cfcatch) {
			arrayAppend(notes, "BlogCFC's users table couldn't be read, so every entry is under your name.");
		}

		// Categories
		q = queryExecute("SELECT * FROM tblblogcategories" & where, params, opts);
		cfloop(query="q") {
			arrayAppend(pkg.categories, { "key": toString(q.categoryid), "parentKey": "", "fields": {
				"Category": toString(q.categoryname),
				"CategoryAlias": len(columnOr(q, "categoryalias", q.currentRow)) ? columnOr(q, "categoryalias", q.currentRow) : application.blog.makeAlias(q.categoryname),
				"CategoryUuid": toString(q.categoryid), "Date": isoNow() } });
		}

		// Entries
		q = queryExecute("SELECT * FROM tblblogentries" & where, params, opts);
		cfloop(query="q") {
			item = { "key": toString(q.id), "authorKey": len(columnOr(q, "username", q.currentRow)) ? "user:" & lCase(q.username) : "",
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
				} };
			entryIds[q.id] = true;
			// The picture attached to the entry, when its file is in the folder given.
			name = getFileFromPath(replace(columnOr(q, "enclosure", q.currentRow), "\", "/", "all"));
			if (len(name)) {
				if (len(arguments.enclosureFolder) and fileExists(arguments.enclosureFolder & "/" & name) and packager.isSafeEnclosurePath("enclosures/" & name)) {
					if (not structKeyExists(files, "enclosures/" & name)) {
						cffile(action="copy", source="#arguments.enclosureFolder#/#name#", destination="#filesFolder#/assets/enclosures/#name#");
						files["enclosures/" & name] = true;
					}
					arrayAppend(pkg.media, { "key": "media:" & q.id, "mediaType": "image", "mimeType": columnOr(q, "mimetype", q.currentRow),
						"fields": { "MediaUrl": "{{galaxie-enclosures}}/" & name, "MediaPath": "{{galaxie-enclosures}}/" & name, "MediaTitle": toString(q.title),
							"MediaSize": val(columnOr(q, "filesize", q.currentRow, "0")), "Date": isoDate(q.posted) } });
					item.enclosureKey = "media:" & q.id;
				} else {
					arrayAppend(notes, "Pictures attached to entries weren't found" & (len(arguments.enclosureFolder) ? " in " & arguments.enclosureFolder : ": give the old blog's enclosures folder to bring them") & ".");
				}
			}
			arrayAppend(pkg.posts, item);
			byKey[item.key] = item;
		}

		// Pages (BlogCFC 5.9 and later)
		try {
			q = queryExecute("SELECT * FROM tblblogpages" & where, params, opts);
			cfloop(query="q") {
				arrayAppend(pkg.posts, { "key": toString(q.id), "authorKey": "", "enclosureKey": "", "categories": [], "tags": [], "related": [], "assets": [], "oldUrls": [],
					"fields": { "PostUuid": toString(q.id), "Title": toString(q.title),
						"PostAlias": len(columnOr(q, "alias", q.currentRow)) ? columnOr(q, "alias", q.currentRow) : application.blog.makeAlias(q.title),
						"Description": describe("", q.body), "Body": cleanBody(toString(q.body)),
						"DatePosted": isoNow(), "BlogSortDate": isoNow(), "Date": isoNow(),
						"Released": "1", "AllowComment": "0", "IsBlogPost": "0", "IsPage": "1", "Promote": "0", "Remove": "0", "DisplayOnRss": "0" } });
			}
		} catch (any cfcatch) {
		}

		// Each entry's categories and related entries
		q = queryExecute("SELECT categoryidfk, entryidfk FROM tblblogentriescategories", {}, opts);
		cfloop(query="q") {
			if (structKeyExists(byKey, q.entryidfk)) {
				arrayAppend(byKey[q.entryidfk].categories, toString(q.categoryidfk));
			}
		}
		try {
			q = queryExecute("SELECT entryid, relatedid FROM tblblogentriesrelated", {}, opts);
			cfloop(query="q") {
				if (structKeyExists(byKey, q.entryid) and structKeyExists(byKey, q.relatedid)) {
					arrayAppend(byKey[q.entryid].related, toString(q.relatedid));
				}
			}
		} catch (any cfcatch) {
		}

		// Comments. A row that only subscribed someone to an entry (subscribeonly) isn't a comment.
		q = queryExecute("SELECT * FROM tblblogcomments", {}, opts);
		cfloop(query="q") {
			if (not structKeyExists(entryIds, q.entryidfk) or bitOf(columnOr(q, "subscribeonly", q.currentRow, "0")) eq "1") {
				continue;
			}
			name = lCase(trim(len(columnOr(q, "email", q.currentRow)) ? q.email : columnOr(q, "name", q.currentRow)));
			if (len(name) and not structKeyExists(commenters, name)) {
				commenters[name] = "commenter:" & name;
				arrayAppend(pkg.commenters, { "key": "commenter:" & name, "fields": { "FullName": columnOr(q, "name", q.currentRow), "Email": columnOr(q, "email", q.currentRow),
					"Website": columnOr(q, "website", q.currentRow), "Date": isoDate(q.posted) } });
			}
			// BlogCFC shows a comment once it's moderated (approved).
			local.approved = bitOf(columnOr(q, "moderated", q.currentRow, "1"));
			arrayAppend(pkg.comments, { "key": toString(q.id), "postKey": toString(q.entryidfk), "parentKey": "", "commenterKey": len(name) ? commenters[name] : "", "authorKey": "",
				"fields": { "CommentUuid": toString(q.id), "Comment": toString(q.comment), "DatePosted": isoDate(q.posted), "Date": isoDate(q.posted),
					"Approved": local.approved, "Moderated": local.approved, "Subscribe": bitOf(columnOr(q, "subscribe", q.currentRow, "0")),
					"Promote": "0", "Hide": "0", "Spam": "0", "Remove": "0" } });
		}

		pkg.files = structKeyArray(files);
		pkg["notes"] = [];
		for (name in notes) {
			if (not arrayFind(pkg.notes, name)) {
				arrayAppend(pkg.notes, name);
			}
		}
		return packager.openContent(pkg, jobId);
	}

	/* //***********************************************************************************************
		Helpers
	//************************************************************************************************ */

	private string function cleanBody(
		required string body
	) output="false"
			hint="BlogCFC's text as Galaxie shows it: each <code> block becomes a Prism code block with the code shown as text, and an entry written as plain text gets its paragraphs from its blank lines, as BlogCFC's own pages did. HTML around the code is left as it is." {
		var out = arguments.body;
		var blocks = [];
		var found = "";
		var code = "";
		var i = 0;
		// Set the code blocks aside, so the paragraph step below doesn't touch them.
		while (true) {
			// [\s\S] rather than . so a block that spans lines is found on Adobe ColdFusion and Lucee alike.
			found = reFindNoCase("<code>([\s\S]*?)</code>", out, 1, true);
			if (not found.pos[1]) {
				break;
			}
			code = mid(out, found.pos[2], found.len[2]);
			// Raw tags in the code (a cfset tag, written with its angle brackets) are shown as text; code already written with &lt; stays as it is.
			if (find("<", code)) {
				code = replace(replace(replace(code, "&", "&amp;", "all"), "<", "&lt;", "all"), ">", "&gt;", "all");
			}
			arrayAppend(blocks, '<pre class="language-markup"><code>' & code & '</code></pre>');
			out = (found.pos[1] gt 1 ? left(out, found.pos[1] - 1) : "") & "%%galaxieCode" & arrayLen(blocks) & "%%" & mid(out, found.pos[1] + found.len[1], len(out));
		}
		// Plain text (no paragraphs, breaks, lists, headings or divs of its own): blank lines make paragraphs, single line breaks stay.
		if (len(trim(out)) and not reFindNoCase("<(p|br|div|ul|ol|h[1-6]|table|blockquote)[\s>/]", out)) {
			out = replace(out, chr(13), "", "all");
			local.parts = [];
			for (local.part in listToArray(reReplace(out, "\n\s*\n", chr(30), "all"), chr(30))) {
				if (len(trim(local.part))) {
					arrayAppend(local.parts, reFind("^\s*%%galaxieCode\d+%%\s*$", local.part) ? trim(local.part) : "<p>" & replace(trim(local.part), chr(10), "<br>", "all") & "</p>");
				}
			}
			out = arrayToList(local.parts, chr(10));
		}
		for (i = arrayLen(blocks); i >= 1; i--) {
			out = replace(out, "%%galaxieCode" & i & "%%", blocks[i], "all");
		}
		return out;
	}

	private string function describe(
		required string summary,
		required string body
	) output="false"
			hint="The entry's summary, else the start of its text." {
		var text = len(trim(arguments.summary)) ? arguments.summary : arguments.body;
		text = trim(reReplace(reReplace(text, "<[^>]*>", " ", "all"), "\s+", " ", "all"));
		if (len(text) gt 160) {
			text = left(text, 157);
			text = reReplace(text, "\s+\S*$", "") & "...";
		}
		return text;
	}

	/**
	 * @default.type string
	 */
	private string function columnOr(
		required query q,
		required string column,
		required numeric row,
		default=""
	) output="false"
			hint="A column's value, or the default when this BlogCFC version doesn't have the column." {
		if (listFindNoCase(arguments.q.columnList, arguments.column)) {
			return toString(arguments.q[arguments.column][arguments.row]);
		}
		return arguments.default;
	}

	private string function bitOf(
		required string value
	) output="false" {
		return (isBoolean(arguments.value) and arguments.value) ? "1" : "0";
	}

	private string function isoDate(
		required any value
	) output="false" {
		return isDate(arguments.value) ? dateTimeFormat(arguments.value, "yyyy-mm-dd'T'HH:nn:ss") : isoNow();
	}

	private string function isoNow() output="false" {
		return dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd'T'HH:nn:ss");
	}

}
