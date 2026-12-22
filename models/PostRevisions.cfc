component displayName="PostRevisions" output="false" hint="Revision history for posts and pages (2026-11-18, owner): a copy of the post each time someone saves it. Autosaves are never revisions (PostAutosave.cfc)." {

	/*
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
		2026-11-21: converted from tags to script (no change in what it does).
	*/

	// Columns that change without anyone editing the post, so they're left out of the copy and its fingerprint.
	variables.skipColumns = "PostId,BlogRef,NumViews,Mailed,Date";

	private void function ensureTable() output="false" {
		var updater = "";
		if (structKeyExists(variables, "tableReady")) { return; }
		updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
		if (not len(application.databaseType ?: "")) {
			application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
		}
		updater.createTableIfMissing("PostRevision", {
			sqlServer: "CREATE TABLE PostRevision (PostRevisionId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NULL, Kind NVARCHAR(20) NULL, Title NVARCHAR(250) NULL, Snapshot NVARCHAR(MAX) NULL, ContentHash VARCHAR(32) NULL, Date DATETIME NULL)",
			mySql: "CREATE TABLE PostRevision (PostRevisionId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NULL, Kind VARCHAR(20) NULL, Title VARCHAR(250) NULL, Snapshot LONGTEXT NULL, ContentHash VARCHAR(32) NULL, Date DATETIME NULL, INDEX (PostRef)) DEFAULT CHARSET=utf8mb4",
			postgre: "CREATE TABLE PostRevision (PostRevisionId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NULL, Kind VARCHAR(20) NULL, Title VARCHAR(250) NULL, Snapshot TEXT NULL, ContentHash VARCHAR(32) NULL, Date TIMESTAMP NULL)"
		});
		variables.tableReady = true;
	}

	private struct function intParam(required v) output="false" {
		return { value: val(arguments.v), cfsqltype: "cf_sql_integer" };
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	public numeric function keepCount() output="false" hint="How many revisions are kept per post (setting revisionsToKeep, 50)." {
		var n = val(application.events.getSetting(0, "revisionsToKeep", "50"));
		return n gte 5 ? n : 50;
	}

	private struct function snapshot(required numeric postId) output="false" hint="The post as it is now: { columns, categories, tags }, or an empty struct when there's no such post." {
		var q = queryExecute("SELECT * FROM Post WHERE PostId = :postId AND BlogRef = :blogId", { postId: intParam(arguments.postId), blogId: intParam(blogId()) }, { datasource: application.dsn });
		var cols = {};
		var col = "";
		var v = "";
		var cats = [];
		var tags = [];
		var r = "";
		if (not q.recordCount) { return {}; }
		for (col in getMetadata(q)) {
			if (not listFindNoCase(variables.skipColumns, col.name)) {
				v = q[col.name][1];
				if (isDate(v) and not isNumeric(v) and reFindNoCase("date|time", col.typeName ?: "")) {
					v = dateTimeFormat(v, "yyyy-mm-dd HH:nn:ss");
				}
				cols[col.name] = isNull(v) ? "" : v & "";
			}
		}
		r = queryExecute("SELECT c.Category FROM PostCategoryLookup l INNER JOIN Category c ON c.CategoryId = l.CategoryRef WHERE l.PostRef = :postId ORDER BY c.Category",
			{ postId: intParam(arguments.postId) }, { datasource: application.dsn });
		cfloop(query="r") { arrayAppend(cats, r.Category & ""); }
		r = queryExecute("SELECT t.Tag FROM PostTagLookup l INNER JOIN Tag t ON t.TagId = l.TagRef WHERE l.PostRef = :postId ORDER BY t.Tag",
			{ postId: intParam(arguments.postId) }, { datasource: application.dsn });
		cfloop(query="r") { arrayAppend(tags, r.Tag & ""); }
		return { columns: cols, categories: cats, tags: tags };
	}

	private string function fingerprint(required struct snap) output="false" hint="The same for two copies with the same content, whatever order the columns come back in." {
		var keys = structKeyArray(arguments.snap.columns);
		var s = "";
		var k = "";
		arraySort(keys, "textnocase");
		for (k in keys) { s &= lCase(k) & "=" & arguments.snap.columns[k] & chr(1); }
		return hash(s & "|" & arrayToList(arguments.snap.categories, chr(2)) & "|" & arrayToList(arguments.snap.tags, chr(2)), "MD5");
	}

	private query function newest(required numeric postId) output="false" {
		return queryExecute("SELECT PostRevisionId, Snapshot, ContentHash FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId ORDER BY PostRevisionId DESC",
			{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn, maxrows: 1 });
	}

	public numeric function newestId(required numeric postId) output="false" hint="The id of a post's newest revision, or 0 (2026-12-09: the API's log keeps the revisions before and after a change)." {
		try {
			ensureTable();
			return val(newest(arguments.postId).PostRevisionId);
		} catch (any cfcatch) {
			return 0;
		}
	}

	public void function keepOriginal(required numeric postId) output="false" hint="Before a save: when a post has no revisions yet, keeps it as it is now, as Original." {
		try {
			ensureTable();
			if (val(arguments.postId) and not newest(arguments.postId).recordCount) {
				record(arguments.postId, 0, "Original");
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Post #arguments.postId#: the original revision was not kept: #cfcatch.message#");
		}
	}

	public void function record(
		required numeric postId,
		required numeric userId,
		string kind="" hint="Original, Restored, Deleted, Brought back, or empty: Saved, or Released when this save released it.",
		boolean force=false hint="Keep it even when nothing changed (Deleted, Brought back).",
		struct extra="#structNew()#" hint="Added to the copy (Deleted: the package)."
	) output="false" hint="After a save: keeps the post as it is now, unless nothing changed since the newest revision. Never stops a save." {
		var snap = "";
		var h = "";
		var last = "";
		var lastSnap = {};
		var kindNow = arguments.kind;
		var ids = "";
		try {
			ensureTable();
			lock name="galaxiePostRevision_#application.applicationName#_#arguments.postId#" type="exclusive" timeout="10" {
				snap = snapshot(arguments.postId);
				if (structIsEmpty(snap)) { return; }
				h = fingerprint(snap);
				last = newest(arguments.postId);
				if (last.recordCount and last.ContentHash eq h and not arguments.force) { return; }
				structAppend(snap, arguments.extra, true);
				if (not len(kindNow)) {
					kindNow = "Saved";
					if (last.recordCount) {
						try { lastSnap = deserializeJSON(last.Snapshot); } catch (any cfcatch) { lastSnap = {}; }
						if (isBoolean(snap.columns.Released ?: "") and snap.columns.Released and not (isBoolean(lastSnap.columns.Released ?: "") and lastSnap.columns.Released)) {
							kindNow = "Released";
						}
					}
				}
				queryExecute("INSERT INTO PostRevision (BlogRef, PostRef, UserRef, Kind, Title, Snapshot, ContentHash, #application.sqlDate#)
					VALUES (:blogId, :postId, :userId, :kind, :title, :snap, :h, :d)", {
						blogId: intParam(blogId()), postId: intParam(arguments.postId), userId: intParam(arguments.userId),
						kind: { value: kindNow, cfsqltype: "cf_sql_varchar" },
						title: { value: left(snap.columns.Title ?: "", 250), cfsqltype: "cf_sql_varchar" },
						snap: { value: serializeJSON(snap), cfsqltype: "cf_sql_longvarchar" },
						h: { value: h, cfsqltype: "cf_sql_varchar" },
						d: { value: now(), cfsqltype: "cf_sql_timestamp" } }, { datasource: application.dsn });
				// Only the newest ones are kept (a Deleted copy is always the newest, so it stays).
				ids = queryExecute("SELECT PostRevisionId FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId ORDER BY PostRevisionId DESC",
					{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn });
				if (ids.recordCount gt keepCount()) {
					queryExecute("DELETE FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId AND PostRevisionId <= :oldest",
						{ blogId: intParam(blogId()), postId: intParam(arguments.postId), oldest: intParam(ids.PostRevisionId[keepCount() + 1]) }, { datasource: application.dsn });
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Post #arguments.postId#: the revision was not kept: #cfcatch.message#");
		}
	}

	public numeric function count(required numeric postId) output="false" {
		try {
			ensureTable();
			return val(queryExecute("SELECT COUNT(*) AS N FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId",
				{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn }).N);
		} catch (any cfcatch) {
			return 0;
		}
	}

	public array function list(required numeric postId) output="false" hint="A post's revisions, newest first: [{ id, kind, title, who, date, words }]." {
		var q = "";
		var out = [];
		var snap = {};
		var text = "";
		ensureTable();
		q = queryExecute("SELECT r.PostRevisionId, r.Kind, r.Title, r.Snapshot, r.#application.sqlDate#, u.FullName, u.DisplayName, u.UserName
			FROM PostRevision r LEFT OUTER JOIN Users u ON u.UserId = r.UserRef
			WHERE r.BlogRef = :blogId AND r.PostRef = :postId ORDER BY r.PostRevisionId DESC",
			{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn });
		cfloop(query="q") {
			try { snap = deserializeJSON(q.Snapshot); } catch (any cfcatch) { snap = { columns: {} }; }
			text = trim(reReplace(reReplace((snap.columns.Body ?: "") & " " & (snap.columns.MoreBody ?: ""), "<[^>]*>", " ", "all"), "&[a-zA-Z0-9##]+;", " ", "all"));
			arrayAppend(out, {
				id: q.PostRevisionId, kind: q.Kind & "", title: q.Title & "",
				who: len(trim(q.DisplayName & "")) ? trim(q.DisplayName) : (len(trim(q.FullName & "")) ? trim(q.FullName) : trim(q.UserName & "")),
				date: q.Date, words: len(text) ? listLen(text, " #chr(9)##chr(10)##chr(13)#") : 0 });
		}
		return out;
	}

	public struct function get(required numeric postId, required numeric revisionId) output="false" hint="One revision of a post: { id, kind, date, columns, categories, tags }, or an empty struct." {
		var q = "";
		var snap = {};
		ensureTable();
		q = queryExecute("SELECT PostRevisionId, Kind, Snapshot, #application.sqlDate# FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId AND PostRevisionId = :id",
			{ blogId: intParam(blogId()), postId: intParam(arguments.postId), id: intParam(arguments.revisionId) }, { datasource: application.dsn });
		if (not q.recordCount) { return {}; }
		try { snap = deserializeJSON(q.Snapshot); } catch (any cfcatch) { return {}; }
		return { id: q.PostRevisionId, kind: q.Kind & "", date: q.Date, columns: snap.columns ?: {}, categories: snap.categories ?: [], tags: snap.tags ?: [] };
	}

	//***********************************************************************************************
	//	Deleted posts and pages (step 4)
	//************************************************************************************************

	public numeric function keepDays() output="false" hint="How long a deleted post can be brought back (30 days)." {
		return 30;
	}

	public void function keepDeleted(required numeric postId, required numeric userId) output="false" hint="Before a post is deleted (blog.cfc deletePost): its last copy, with a one-post package to bring it back from. Never stops a delete." {
		var built = "";
		try {
			ensureTable();
			built = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.BlogPackage" : "models.BlogPackage").init().buildPackage(arguments.postId);
			if (arrayLen(built.pkg.posts)) {
				record(arguments.postId, arguments.userId, "Deleted", true, { "package": built.pkg });
			}
			purgeDeleted();
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Post #arguments.postId#: the copy kept before deleting it was not made: #cfcatch.message#");
		}
	}

	private query function deletedIds() output="false" hint="Deleted posts: the PostRef and newest Deleted copy of each post that's no longer there." {
		return queryExecute("SELECT r.PostRef, MAX(r.PostRevisionId) AS RevisionId, MAX(r.#application.sqlDate#) AS DeletedOn FROM PostRevision r
			WHERE r.BlogRef = :blogId AND r.Kind = 'Deleted' AND NOT EXISTS (SELECT 1 FROM Post p WHERE p.PostId = r.PostRef)
			GROUP BY r.PostRef", { blogId: intParam(blogId()) }, { datasource: application.dsn });
	}

	public void function purgeDeleted() output="false" hint="Removes every copy of posts deleted more than keepDays() ago." {
		var q = "";
		var old = [];
		try {
			ensureTable();
			q = deletedIds();
			cfloop(query="q") {
				if (isDate(q.DeletedOn) and dateDiff("d", q.DeletedOn, now()) gt keepDays()) { arrayAppend(old, val(q.PostRef)); }
			}
			if (arrayLen(old)) {
				queryExecute("DELETE FROM PostRevision WHERE BlogRef = :blogId AND PostRef IN (" & arrayToList(old) & ")", { blogId: intParam(blogId()) }, { datasource: application.dsn });
			}
		} catch (any cfcatch) {
		}
	}

	public array function deletedList() output="false" hint="Posts and pages deleted in the last keepDays() days, newest first: [{ postId, title, isPage, deletedOn, who, daysLeft }]." {
		var q = "";
		var r = "";
		var out = [];
		var snap = {};
		ensureTable();
		purgeDeleted();
		q = deletedIds();
		cfloop(query="q") {
			r = queryExecute("SELECT r.Title, r.Snapshot, r.#application.sqlDate#, u.FullName, u.DisplayName, u.UserName FROM PostRevision r LEFT OUTER JOIN Users u ON u.UserId = r.UserRef WHERE r.PostRevisionId = :id",
				{ id: intParam(q.RevisionId) }, { datasource: application.dsn });
			if (r.recordCount) {
				try { snap = deserializeJSON(r.Snapshot); } catch (any cfcatch) { snap = { columns: {} }; }
				arrayAppend(out, { postId: val(q.PostRef), title: r.Title & "", deletedOn: r.Date,
					isPage: isBoolean(snap.columns.IsPage ?: "") and snap.columns.IsPage,
					who: len(trim(r.DisplayName & "")) ? trim(r.DisplayName) : (len(trim(r.FullName & "")) ? trim(r.FullName) : trim(r.UserName & "")),
					daysLeft: max(0, keepDays() - dateDiff("d", r.Date, now())) });
			}
		}
		arraySort(out, function (a, b) { return dateCompare(b.deletedOn, a.deletedOn); });
		return out;
	}

	public boolean function isDeleted(required numeric postId) output="false" hint="The post is gone and its Deleted copy is still kept." {
		ensureTable();
		return queryExecute("SELECT COUNT(*) AS N FROM PostRevision r WHERE r.BlogRef = :blogId AND r.PostRef = :postId AND r.Kind = 'Deleted' AND NOT EXISTS (SELECT 1 FROM Post p WHERE p.PostId = r.PostRef)",
			{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn }).N gt 0;
	}

	public struct function bringBack(
		required numeric postId hint="The deleted post's old id.",
		required numeric userId
	) output="false" hint="Brings a deleted post back from its Deleted copy: { success, postId, message }." {
		var q = "";
		var snap = {};
		var bp = "";
		var job = "";
		var progress = {};
		var i = 0;
		var newId = 0;
		ensureTable();
		if (not isDeleted(arguments.postId)) {
			return { success: false, postId: 0, message: "That post isn't in the deleted list any more." };
		}
		q = queryExecute("SELECT Snapshot FROM PostRevision WHERE BlogRef = :blogId AND PostRef = :postId AND Kind = 'Deleted' ORDER BY PostRevisionId DESC",
			{ blogId: intParam(blogId()), postId: intParam(arguments.postId) }, { datasource: application.dsn, maxrows: 1 });
		try { snap = deserializeJSON(q.Snapshot); } catch (any cfcatch) { snap = {}; }
		if (not isStruct(snap.package ?: "") or not arrayLen(snap.package.posts ?: [])) {
			return { success: false, postId: 0, message: "The copy kept when it was deleted can't be read." };
		}
		lock name="galaxiePostBringBack_#application.applicationName#_#arguments.postId#" type="exclusive" timeout="120" {
			// The same import as Import and Export uses, for this one post: it comes back with its address, comments, categories and tags.
			bp = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.BlogPackage" : "models.BlogPackage").init();
			job = bp.openContent(snap.package);
			for (i = 1; i lte 100; i++) {
				progress = bp.importStep(job.jobId);
				if (progress.finished ?: false) { break; }
			}
			try { bp.discard(job.jobId); } catch (any cfcatch) {}
			newId = val(queryExecute("SELECT PostId FROM Post WHERE BlogRef = :blogId AND PostUuid = :uuid",
				{ blogId: intParam(blogId()), uuid: { value: snap.columns.PostUuid ?: "", cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn, maxrows: 1 }).PostId);
			if (not newId) {
				return { success: false, postId: 0, message: "It couldn't be brought back." };
			}
			// Its history comes with it.
			queryExecute("UPDATE PostRevision SET PostRef = :newId WHERE BlogRef = :blogId AND PostRef = :oldId",
				{ newId: intParam(newId), blogId: intParam(blogId()), oldId: intParam(arguments.postId) }, { datasource: application.dsn });
			record(newId, arguments.userId, "Brought back", true);
		}
		return { success: true, postId: newId, message: "" };
	}

}
