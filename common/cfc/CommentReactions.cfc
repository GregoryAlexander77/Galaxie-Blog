/*
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayName="CommentReactions" output="false" hint="Comment reactions (2026-11-16, owner; planned 10-22): a thumbs up or down on each comment and reply, with counts. One per visitor (the visitor-tracking gauid cookie, as for post reactions - ProxyController getReactionVisitorId); the same choice again takes it back, the other one switches it. Kept in CommentRating, made the first time it's needed. The comment html is cached and shared by every visitor, so the counts and the visitor's own choice are fetched after the page loads, one request per post (common/js/galaxieCommentReactions.js)." {

	public any function init() output="false" {
		return this;
	}

	public struct function getForPost(required numeric postId, string visitorId="") output="false"
			hint="Every reacted-to comment of a post: { commentId: { up, down, mine } }, mine = 1, -1 or 0. Comments nobody reacted to are left out (they show 0)." {
		var result = {};
		var rows = "";
		var key = "";
		ensureTable();
		rows = queryExecute("SELECT r.CommentRef, SUM(CASE WHEN r.Vote > 0 THEN 1 ELSE 0 END) AS Up, SUM(CASE WHEN r.Vote < 0 THEN 1 ELSE 0 END) AS Down
			FROM CommentRating r JOIN Comment c ON c.CommentId = r.CommentRef
			WHERE r.BlogRef = :blogId AND c.PostRef = :postId
			GROUP BY r.CommentRef",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } });
		cfloop(query="rows") {
			result[toString(rows.CommentRef)] = { "up": val(rows.Up), "down": val(rows.Down), "mine": 0 };
		}
		if (isNumeric(arguments.visitorId)) {
			rows = queryExecute("SELECT r.CommentRef, r.Vote FROM CommentRating r JOIN Comment c ON c.CommentId = r.CommentRef
				WHERE r.BlogRef = :blogId AND c.PostRef = :postId AND r.AnonymousUserRef = :visitor",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
				  visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" } });
			cfloop(query="rows") {
				key = toString(rows.CommentRef);
				if (structKeyExists(result, key)) { result[key].mine = rows.Vote gt 0 ? 1 : -1; }
			}
		}
		return result;
	}

	public struct function vote(required numeric commentId, required numeric visitorId, required numeric vote) output="false"
			hint="This visitor's thumbs up (1) or down (-1) on a comment: the same again takes it back, the other one switches it. Only on an approved comment of this blog. Returns { success, up, down, mine }." {
		var result = { "success": false, "up": 0, "down": 0, "mine": 0 };
		var comment = "";
		var mine = "";
		var choice = arguments.vote gt 0 ? 1 : -1;
		var counts = "";
		ensureTable();
		comment = queryExecute("SELECT CommentId FROM Comment WHERE CommentId = :id AND BlogRef = :blogId AND Approved = 1
			AND (Remove = 0 OR Remove IS NULL) AND (Spam = 0 OR Spam IS NULL)",
			{ id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
		if (not comment.recordCount) { return result; }
		lock name="galaxieCommentReaction_#arguments.commentId#_#arguments.visitorId#" type="exclusive" timeout="5" {
			mine = queryExecute("SELECT CommentRatingId, Vote FROM CommentRating WHERE CommentRef = :id AND AnonymousUserRef = :visitor",
				{ id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" }, visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" } });
			if (mine.recordCount and (mine.Vote gt 0 ? 1 : -1) eq choice) {
				// The same choice again: take it back.
				queryExecute("DELETE FROM CommentRating WHERE CommentRatingId = :rid", { rid = { value = mine.CommentRatingId, cfsqltype = "cf_sql_integer" } });
				result.mine = 0;
			} else if (mine.recordCount) {
				queryExecute("UPDATE CommentRating SET Vote = :vote, Date = :now WHERE CommentRatingId = :rid",
					{ vote = { value = choice, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" }, rid = { value = mine.CommentRatingId, cfsqltype = "cf_sql_integer" } });
				result.mine = choice;
			} else {
				queryExecute("INSERT INTO CommentRating (BlogRef, CommentRef, AnonymousUserRef, Vote, Date) VALUES (:blogId, :id, :visitor, :vote, :now)",
					{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" },
					  visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" }, vote = { value = choice, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
				result.mine = choice;
			}
		}
		counts = queryExecute("SELECT SUM(CASE WHEN Vote > 0 THEN 1 ELSE 0 END) AS Up, SUM(CASE WHEN Vote < 0 THEN 1 ELSE 0 END) AS Down FROM CommentRating WHERE CommentRef = :id",
			{ id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" } });
		result.up = val(counts.Up);
		result.down = val(counts.Down);
		result.success = true;
		return result;
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	private void function ensureTable() output="false" hint="Creates CommentRating the first time it's needed, once per application start." {
		var updater = "";
		if (structKeyExists(application, "commentRatingTableReady")) {
			return;
		}
		lock name="galaxieCommentRatingTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "commentRatingTableReady")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("CommentRating", {
					sqlServer: "CREATE TABLE CommentRating (CommentRatingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date DATETIME NOT NULL)",
					mySql: "CREATE TABLE CommentRating (CommentRatingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE CommentRating (CommentRatingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date TIMESTAMP NOT NULL)"
				});
				application.commentRatingTableReady = true;
			}
		}
	}

}
