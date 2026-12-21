component displayName="PostAutosave" output="false" hint="Autosave for Edit Post (2026-11-18, owner): a copy of what someone is typing, kept in case the browser or computer crashes. Never a revision, never the live post." {

	/*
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
		2026-11-21: converted from tags to script (no change in what it does).
	*/

	private void function ensureTable() output="false" {
		var updater = "";
		if (structKeyExists(variables, "tableReady")) {
			return;
		}
		updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
		if (not len(application.databaseType ?: "")) {
			application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
		}
		updater.createTableIfMissing("PostAutosave", {
			sqlServer: "CREATE TABLE PostAutosave (PostAutosaveId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NOT NULL, Title NVARCHAR(250) NULL, Description NVARCHAR(1250) NULL, Body NVARCHAR(MAX) NULL, ClientStamp BIGINT NULL, Date DATETIME NULL)",
			mySql: "CREATE TABLE PostAutosave (PostAutosaveId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NOT NULL, Title VARCHAR(250) NULL, Description VARCHAR(1250) NULL, Body LONGTEXT NULL, ClientStamp BIGINT NULL, Date DATETIME NULL, INDEX (PostRef)) DEFAULT CHARSET=utf8mb4",
			postgre: "CREATE TABLE PostAutosave (PostAutosaveId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, UserRef INT NOT NULL, Title VARCHAR(250) NULL, Description VARCHAR(1250) NULL, Body TEXT NULL, ClientStamp BIGINT NULL, Date TIMESTAMP NULL)"
		});
		variables.tableReady = true;
	}

	private struct function keys(required numeric postId, required numeric userId) output="false" {
		return {
			blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
			postId: { value: arguments.postId, cfsqltype: "cf_sql_integer" },
			userId: { value: arguments.userId, cfsqltype: "cf_sql_integer" }
		};
	}

	public void function save(
		required numeric postId,
		required numeric userId,
		required string title,
		required string description,
		required string body,
		required numeric clientStamp hint="When the browser took the copy (milliseconds), so the browser's own copy and this one can be told apart."
	) output="false" hint="Keeps this person's autosave of a post, replacing the one before." {
		var p = keys(arguments.postId, arguments.userId);
		ensureTable();
		p.title = { value: left(arguments.title, 250), cfsqltype: "cf_sql_varchar" };
		p.description = { value: left(arguments.description, 1250), cfsqltype: "cf_sql_varchar" };
		p.body = { value: arguments.body, cfsqltype: "cf_sql_longvarchar" };
		p.stamp = { value: arguments.clientStamp, cfsqltype: "cf_sql_bigint" };
		p.d = { value: now(), cfsqltype: "cf_sql_timestamp" };
		lock name="galaxiePostAutosave_#application.applicationName#_#arguments.postId#_#arguments.userId#" type="exclusive" timeout="10" {
			if (queryExecute("SELECT COUNT(*) AS N FROM PostAutosave WHERE BlogRef = :blogId AND PostRef = :postId AND UserRef = :userId", p, { datasource: application.dsn }).N) {
				queryExecute("UPDATE PostAutosave SET Title = :title, Description = :description, Body = :body, ClientStamp = :stamp, #application.sqlDate# = :d
					WHERE BlogRef = :blogId AND PostRef = :postId AND UserRef = :userId", p, { datasource: application.dsn });
			} else {
				queryExecute("INSERT INTO PostAutosave (BlogRef, PostRef, UserRef, Title, Description, Body, ClientStamp, #application.sqlDate#)
					VALUES (:blogId, :postId, :userId, :title, :description, :body, :stamp, :d)", p, { datasource: application.dsn });
			}
		}
	}

	public struct function get(required numeric postId, required numeric userId) output="false" hint="This person's autosave of a post: { title, description, body, clientStamp, date }, or an empty struct." {
		var q = "";
		var out = {};
		ensureTable();
		q = queryExecute("SELECT Title, Description, Body, ClientStamp, #application.sqlDate# FROM PostAutosave WHERE BlogRef = :blogId AND PostRef = :postId AND UserRef = :userId",
			keys(arguments.postId, arguments.userId), { datasource: application.dsn });
		if (not q.recordCount) {
			return out;
		}
		// Every key, always, with text for a NULL (2026-11-19: Edit Post on GA failed with "Element TITLE is undefined in POSTAUTOSAVE").
		out["title"] = isNull(q["Title"][1]) ? "" : toString(q["Title"][1]);
		out["description"] = isNull(q["Description"][1]) ? "" : toString(q["Description"][1]);
		out["body"] = isNull(q["Body"][1]) ? "" : toString(q["Body"][1]);
		out["clientStamp"] = isNull(q["ClientStamp"][1]) ? 0 : val(q["ClientStamp"][1]);
		out["date"] = isNull(q["Date"][1]) ? "" : q["Date"][1];
		return out;
	}

	public void function discard(required numeric postId, required numeric userId) output="false" hint="Deletes this person's autosave of a post (Save or Discard in Edit Post)." {
		ensureTable();
		queryExecute("DELETE FROM PostAutosave WHERE BlogRef = :blogId AND PostRef = :postId AND UserRef = :userId",
			keys(arguments.postId, arguments.userId), { datasource: application.dsn });
	}

	public void function discardPost(required numeric postId) output="false" hint="Deletes everyone's autosave of a post (the post was deleted)." {
		ensureTable();
		queryExecute("DELETE FROM PostAutosave WHERE BlogRef = :blogId AND PostRef = :postId",
			{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }, postId: { value: arguments.postId, cfsqltype: "cf_sql_integer" } },
			{ datasource: application.dsn });
	}

}
