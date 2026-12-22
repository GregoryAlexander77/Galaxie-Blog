/*
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayName="CommentReactions" output="false" hint="Comment reactions (2026-11-16, owner; planned 10-22): a thumbs up or down on each comment and reply, with counts. One per visitor (the visitor-tracking gauid cookie, as for post reactions - ProxyController getReactionVisitorId); the same choice again takes it back, the other one switches it. Kept in CommentRating, made the first time it's needed. The comment html is cached and shared by every visitor, so the counts and the visitor's own choice are fetched after the page loads, one request per post (assets/js/galaxieCommentReactions.js)." {

	public any function init() output="false" {
		return this;
	}

	public struct function getForPost(required numeric postId, string visitorId="") output="false" hint="Every reacted-to comment of a post: { commentId: { up, down, mine, names, namedUp } }, mine = 1, -1 or 0. names are the people whose names show (at most 25, oldest like first), namedUp the likes they account for: the rest of up are 'others'. Comments nobody reacted to are left out (they show 0)." {
		var result = {};
		var rows = "";
		var key = "";
		var name = "";
		var who = "";
		var seen = {};
		ensureTable();
		rows = queryExecute("SELECT r.CommentRef, SUM(CASE WHEN r.Vote > 0 THEN 1 ELSE 0 END) AS Up, SUM(CASE WHEN r.Vote < 0 THEN 1 ELSE 0 END) AS Down
			FROM CommentRating r JOIN #application.sqlComment# c ON c.CommentId = r.CommentRef
			WHERE r.BlogRef = :blogId AND c.PostRef = :postId
			GROUP BY r.CommentRef",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } });
		cfloop(query="rows") {
			result[toString(rows.CommentRef)] = { "up": val(rows.Up), "down": val(rows.Down), "mine": 0, "names": [], "namedUp": 0 };
		}
		if (isNumeric(arguments.visitorId)) {
			rows = queryExecute("SELECT r.CommentRef, r.Vote FROM CommentRating r JOIN #application.sqlComment# c ON c.CommentId = r.CommentRef
				WHERE r.BlogRef = :blogId AND c.PostRef = :postId AND r.AnonymousUserRef = :visitor",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
				  visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" } });
			cfloop(query="rows") {
				key = toString(rows.CommentRef);
				if (structKeyExists(result, key)) { result[key].mine = rows.Vote gt 0 ? 1 : -1; }
			}
		}
		// Liked by: the names, when the owner has them on. A member who turned their name off, or was blocked or deleted, has none.
		if (namesOn() and not structIsEmpty(result)) {
			rows = queryExecute("SELECT r.CommentRef, r.MemberRef, r.UserRef, m.Name AS MemberName, u.DisplayName, u.FullName, n.ShowName
				FROM CommentRating r JOIN #application.sqlComment# c ON c.CommentId = r.CommentRef
				LEFT JOIN BlogMember m ON m.MemberId = r.MemberRef AND m.BlogRef = r.BlogRef AND m.Status = 'active'
				LEFT JOIN Users u ON u.UserId = r.UserRef
				LEFT JOIN MemberLikeName n ON n.MemberRef = r.MemberRef AND n.BlogRef = r.BlogRef
				WHERE r.BlogRef = :blogId AND c.PostRef = :postId AND r.Vote > 0 AND (r.MemberRef IS NOT NULL OR r.UserRef IS NOT NULL)
				ORDER BY r.CommentRatingId",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } });
			cfloop(query="rows") {
				key = toString(rows.CommentRef);
				name = "";
				who = "";
				if (val(rows.MemberRef) and len(trim(rows.MemberName & "")) and (not len(trim(rows.ShowName & "")) or val(rows.ShowName & "") neq 0)) {
					name = trim(rows.MemberName);
					who = "m" & rows.MemberRef;
				} else if (not val(rows.MemberRef) and val(rows.UserRef)) {
					name = len(trim(rows.DisplayName & "")) ? trim(rows.DisplayName) : trim(rows.FullName & "");
					who = "u" & rows.UserRef;
				}
				if (len(name) and structKeyExists(result, key)) {
					result[key].namedUp = result[key].namedUp + 1;
					if (not structKeyExists(seen, key & who) and arrayLen(result[key].names) lt 25) {
						seen[key & who] = true;
						arrayAppend(result[key].names, left(name, 60));
					}
				}
			}
		}
		return result;
	}

	public struct function vote(required numeric commentId, required numeric visitorId, required numeric vote, numeric memberId="0", numeric userId="0") output="false" hint="This visitor's thumbs up (1) or down (-1) on a comment: the same again takes it back, the other one switches it. Only on an approved comment of this blog. memberId and userId (2026-12-07): who is signed in, kept with the vote for Liked by (0 when nobody is). A vote changed while signed out (or through the old ProxyController call) keeps the name it had. Returns { success, up, down, mine }." {
		var result = { "success": false, "up": 0, "down": 0, "mine": 0 };
		var comment = "";
		var mine = "";
		var choice = arguments.vote gt 0 ? 1 : -1;
		var counts = "";
		var memberRef = { value = arguments.memberId, cfsqltype = "cf_sql_integer", null = arguments.memberId lte 0 };
		var userRef = { value = arguments.userId, cfsqltype = "cf_sql_integer", null = arguments.userId lte 0 };
		ensureTable();
		comment = queryExecute("SELECT CommentId FROM #application.sqlComment# WHERE CommentId = :id AND BlogRef = :blogId AND Approved = #application.sqlTrue#
			AND (Remove = #application.sqlFalse# OR Remove IS NULL) AND (Spam = #application.sqlFalse# OR Spam IS NULL)",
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
				queryExecute("UPDATE CommentRating SET Vote = :vote, #application.sqlDate# = :now, MemberRef = COALESCE(:memberRef, MemberRef), UserRef = COALESCE(:userRef, UserRef) WHERE CommentRatingId = :rid",
					{ vote = { value = choice, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" }, rid = { value = mine.CommentRatingId, cfsqltype = "cf_sql_integer" },
					  memberRef = memberRef, userRef = userRef });
				result.mine = choice;
			} else {
				queryExecute("INSERT INTO CommentRating (BlogRef, CommentRef, AnonymousUserRef, Vote, #application.sqlDate#, MemberRef, UserRef) VALUES (:blogId, :id, :visitor, :vote, :now, :memberRef, :userRef)",
					{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, id = { value = arguments.commentId, cfsqltype = "cf_sql_integer" },
					  visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" }, vote = { value = choice, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" },
					  memberRef = memberRef, userRef = userRef });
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

	public struct function getForMember(required numeric memberId, string visitorId="") output="false" hint="{ comments: [{ commentId, postTitle, url, commenter, excerpt, date }], posts: [{ postId, title, url, date }], showName, namesOn }, newest first, at most 100 of each." {
		var result = { "comments": [], "posts": [], "showName": getShowName(arguments.memberId), "namesOn": namesOn() };
		var rows = "";
		var seen = {};
		var postUrl = "";
		var urls = {};
		var text = "";
		ensureTable();
		rows = queryExecute("SELECT r.CommentRef, r.#application.sqlDate#, c.PostRef, c.#application.sqlComment#, p.Title, cm.FullName AS CommenterName
			FROM CommentRating r JOIN #application.sqlComment# c ON c.CommentId = r.CommentRef JOIN Post p ON p.PostId = c.PostRef
			LEFT JOIN Commenter cm ON cm.CommenterId = c.CommenterRef
			WHERE r.BlogRef = :blogId AND r.MemberRef = :memberId AND r.Vote > 0 AND c.Approved = #application.sqlTrue#
				AND (c.Remove = #application.sqlFalse# OR c.Remove IS NULL) AND (c.Spam = #application.sqlFalse# OR c.Spam IS NULL) AND (p.Remove = #application.sqlFalse# OR p.Remove IS NULL)
			ORDER BY r.#application.sqlDate# DESC",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } });
		cfloop(query="rows") {
			if (structKeyExists(seen, rows.CommentRef) or arrayLen(result.comments) gte 100) {
				continue;
			}
			seen[rows.CommentRef] = true;
			postUrl = postLink(rows.PostRef, urls);
			text = trim(reReplace(reReplace(rows.Comment & "", "<[^>]*>", " ", "all"), "\s+", " ", "all"));
			arrayAppend(result.comments, {
				"commentId": rows.CommentRef,
				"postTitle": rows.Title & "",
				"url": len(postUrl) ? postUrl & "##c" & rows.CommentRef : "",
				"commenter": rows.CommenterName & "",
				"excerpt": len(text) gt 140 ? left(text, 137) & "..." : text,
				"date": isDate(rows.Date) ? application.blog.formatPageDate(rows.Date, "long") : ""
			});
		}
		if (isNumeric(arguments.visitorId)) {
			rows = queryExecute("SELECT r.PostRef, r.#application.sqlDate#, p.Title FROM PostRating r JOIN Post p ON p.PostId = r.PostRef
				WHERE r.AnonymousUserRef = :visitor AND r.Helpful = #application.sqlTrue# AND p.BlogRef = :blogId AND (p.Remove = #application.sqlFalse# OR p.Remove IS NULL)
				ORDER BY r.#application.sqlDate# DESC",
				{ visitor = { value = arguments.visitorId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
			seen = {};
			cfloop(query="rows") {
				if (structKeyExists(seen, rows.PostRef) or arrayLen(result.posts) gte 100) {
					continue;
				}
				seen[rows.PostRef] = true;
				arrayAppend(result.posts, {
					"postId": rows.PostRef,
					"title": rows.Title & "",
					"url": postLink(rows.PostRef, urls),
					"date": isDate(rows.Date) ? application.blog.formatPageDate(rows.Date, "long") : ""
				});
			}
		}
		return result;
	}

	public boolean function removeForMember(required numeric memberId, required string visitorId, required string kind, required numeric id) output="false" hint="Takes back one of a member's likes: kind 'comment' (theirs from any device, and this device's) or 'post' (this device's)." {
		var visitor = { value = val(arguments.visitorId), cfsqltype = "cf_sql_integer" };
		ensureTable();
		if (arguments.kind eq "comment") {
			queryExecute("DELETE FROM CommentRating WHERE BlogRef = :blogId AND CommentRef = :id AND Vote > 0 AND (MemberRef = :memberId OR AnonymousUserRef = :visitor)",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, id = { value = arguments.id, cfsqltype = "cf_sql_integer" },
				  memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" }, visitor = visitor });
			return true;
		} else if (arguments.kind eq "post" and isNumeric(arguments.visitorId)) {
			queryExecute("DELETE FROM PostRating WHERE PostRef = :id AND AnonymousUserRef = :visitor AND Helpful = #application.sqlTrue#",
				{ id = { value = arguments.id, cfsqltype = "cf_sql_integer" }, visitor = visitor });
			return true;
		}
		return false;
	}

	public boolean function getShowName(required numeric memberId) output="false" hint="Whether a member's name shows on the comments they like. Yes unless they turned it off." {
		var rows = "";
		ensureTable();
		rows = queryExecute("SELECT ShowName FROM MemberLikeName WHERE BlogRef = :blogId AND MemberRef = :memberId",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } });
		return not rows.recordCount or val(rows.ShowName) neq 0;
	}

	public void function setShowName(required numeric memberId, required boolean show) output="false" {
		var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" }, show = { value = arguments.show ? 1 : 0, cfsqltype = "cf_sql_integer" } };
		ensureTable();
		lock name="galaxieMemberLikeName_#arguments.memberId#" type="exclusive" timeout="5" {
			if (queryExecute("SELECT MemberRef FROM MemberLikeName WHERE BlogRef = :blogId AND MemberRef = :memberId", params).recordCount) {
				queryExecute("UPDATE MemberLikeName SET ShowName = :show WHERE BlogRef = :blogId AND MemberRef = :memberId", params);
			} else {
				queryExecute("INSERT INTO MemberLikeName (BlogRef, MemberRef, ShowName) VALUES (:blogId, :memberId, :show)", params);
			}
		}
	}

	public boolean function namesOn() output="false" hint="Blog Options > Member Accounts: show names on comment likes. On unless the owner turned it off. Kept in application.galaxieCommentLikeNames until saved." {
		if (not structKeyExists(application, "galaxieCommentLikeNames")) {
			try {
				application.galaxieCommentLikeNames = application.events.getSetting(0, "commentLikeNames", "1") neq "0";
			} catch (any cfcatch) {
				return true;
			}
		}
		return application.galaxieCommentLikeNames;
	}

	public void function setNamesOn(required boolean on) output="false" {
		application.events.setSetting(0, "commentLikeNames", arguments.on ? "1" : "0");
		application.galaxieCommentLikeNames = arguments.on;
	}

	private string function postLink(required numeric postId, required struct urls) output="false" hint="A post's address, once per post." {
		if (not structKeyExists(arguments.urls, arguments.postId)) {
			try {
				arguments.urls[arguments.postId] = application.blog.posts.getPostUrlByPostId(arguments.postId);
			} catch (any cfcatch) {
				arguments.urls[arguments.postId] = "";
			}
		}
		return arguments.urls[arguments.postId];
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	private void function ensureTable() output="false" hint="Creates CommentRating the first time it's needed, once per application start. 2026-12-07: adds MemberRef and UserRef to it (Liked by), and the MemberLikeName table." {
		var updater = "";
		var column = "";
		if (structKeyExists(application, "commentRatingNamesReady")) {
			return;
		}
		lock name="galaxieCommentRatingTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "commentRatingNamesReady")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("CommentRating", {
					sqlServer: "CREATE TABLE CommentRating (CommentRatingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date DATETIME NOT NULL, MemberRef INT NULL, UserRef INT NULL)",
					mySql: "CREATE TABLE CommentRating (CommentRatingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date DATETIME NOT NULL, MemberRef INT NULL, UserRef INT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE CommentRating (CommentRatingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Vote SMALLINT NOT NULL, Date TIMESTAMP NOT NULL, MemberRef INT NULL, UserRef INT NULL)"
				});
				// A table made before 2026-12-07 has no MemberRef and UserRef: add them (empty for the likes made before).
				cfloop(list="MemberRef,UserRef", index="column") {
					try {
						queryExecute("SELECT #column# FROM CommentRating WHERE 1 = 0");
					} catch (any cfcatch) {
						queryExecute("ALTER TABLE CommentRating ADD #column# INT NULL");
					}
				}
				updater.createTableIfMissing("MemberLikeName", {
					sqlServer: "CREATE TABLE MemberLikeName (BlogRef INT NOT NULL, MemberRef INT NOT NULL, ShowName SMALLINT NOT NULL, PRIMARY KEY (BlogRef, MemberRef))",
					mySql: "CREATE TABLE MemberLikeName (BlogRef INT NOT NULL, MemberRef INT NOT NULL, ShowName SMALLINT NOT NULL, PRIMARY KEY (BlogRef, MemberRef)) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE MemberLikeName (BlogRef INT NOT NULL, MemberRef INT NOT NULL, ShowName SMALLINT NOT NULL, PRIMARY KEY (BlogRef, MemberRef))"
				});
				// The scripts' ?v= versions are kept until the server restarts; clear them so pages load the new galaxieCommentReactions.js and members.js (2026-12-07).
				structDelete(application, "commentReactionsJsVersion");
				structDelete(application, "membersJsVersion");
				application.commentRatingTableReady = true;
				application.commentRatingNamesReady = true;
			}
		}
	}

}
