/*
	Comment editing (2026-12-12, owner: "We need to add a way to edit the comments ... both, I suggest an hour window ... better yet,
	have it a setting").

	Members: a signed-in member can change their own comment for a while after posting it: Blog Options > Member Accounts > Edit comments,
	one hour unless the owner changes it (0 turns it off). Only the comments linked to their account (CommentMember: posted while signed in,
	with their own email) count, never a comment that just has their email typed in. A comment the owner has since edited in the admin
	(it has HTML in it) can't be changed by its writer any more.

	After a member's edit the comment says "edited". With comment moderation on, an edit by a member who isn't on the Trusted Commenters
	list goes back into moderation: the comment leaves the page until it's approved again, and the owner gets an email. Approving it
	again doesn't send the new-comment emails a second time (wasShownBefore).

	Admins: the comment window (window 2, admin/adminInterface/commentDetail.cfm) already edits every comment; the post page now has an
	Edit button for them too. Their edits don't add the "edited" mark.

	Every member edit keeps the text from before it (CommentEdit table, made the first time it's needed), for the owner's records.
	The comment html is cached and shared, so who may edit what is asked for after the page loads (assets/js/galaxieCommentEdit.js).
*/
component displayName="CommentEdits" output="false" hint="Comment editing by members (a time limit set in Blog Options) and admins, the 'edited' mark, and the CommentEdit table." {

	public any function init() output="false" {
		return this;
	}

	// ********************************************************************************************************************
	// 	The setting
	// ********************************************************************************************************************

	public numeric function getWindowMinutes() output="false" hint="Blog Options > Member Accounts > Edit comments: how many minutes a member can change their comment after posting it. 0 = they can't. One hour unless the owner changed it. Kept in application.galaxieCommentEditMinutes until saved." {
		var saved = "";
		if (not structKeyExists(application, "galaxieCommentEditMinutes")) {
			try {
				saved = application.events.getSetting(0, "commentEditMinutes", "60");
				application.galaxieCommentEditMinutes = (isNumeric(saved) and saved gte 0) ? min(int(saved), maxMinutes()) : 60;
			} catch (any cfcatch) {
				return 60;
			}
		}
		return application.galaxieCommentEditMinutes;
	}

	public void function setWindowMinutes(required numeric minutes) output="false" {
		var value = max(0, min(int(arguments.minutes), maxMinutes()));
		application.events.setSetting(0, "commentEditMinutes", toString(value));
		application.galaxieCommentEditMinutes = value;
	}

	public numeric function maxMinutes() output="false" hint="The longest the setting can be: 30 days." {
		return 43200;
	}

	// ********************************************************************************************************************
	// 	Who may edit what
	// ********************************************************************************************************************

	public boolean function isAdmin() output="false" hint="Signed in to the admin site with a role that can edit comments (the same ones the comment window needs)." {
		try {
			return application.Udf.isLoggedIn() and structKeyExists(session, "capabilityList")
				and (listFindNoCase(session.capabilityList, "EditComment") or listFindNoCase(session.capabilityList, "EditPost"));
		} catch (any cfcatch) {
			return false;
		}
	}

	public struct function getStateForPost(required numeric postId) output="false" hint="For the post page, after it loads: { admin, minutes, comments: { commentId: seconds left } }. admin = every comment has Edit. comments = the signed-in member's own comments they can still change." {
		var state = { "admin": isAdmin(), "minutes": getWindowMinutes(), "comments": {} };
		var member = {};
		var rows = "";
		var remaining = 0;
		if (state.admin or state.minutes lte 0 or not structKeyExists(application, "members")) {
			return state;
		}
		member = application.members.getCurrentMember();
		if (structIsEmpty(member)) {
			return state;
		}
		rows = memberComments(member.memberId, arguments.postId, 0);
		cfloop(query="rows") {
			remaining = secondsLeft(rows.DatePosted, state.minutes);
			if (remaining gt 0 and not find("<", rows.Comment)) {
				state.comments[toString(rows.CommentId)] = remaining;
			}
		}
		return state;
	}

	public struct function getMemberComment(required numeric commentId) output="false" hint="The signed-in member's own comment, when they can still change it: { ok, message, commentId, postId, comment (as stored), secondsLeft, member }. ok false with the reason otherwise." {
		var answer = { "ok": false, "message": "" };
		var member = {};
		var rows = "";
		var minutes = getWindowMinutes();
		if (minutes lte 0 or not structKeyExists(application, "members")) {
			answer.message = application.blog.t("editComment.error.off");
			return answer;
		}
		member = application.members.getCurrentMember();
		if (structIsEmpty(member)) {
			answer.message = application.blog.t("editComment.error.signIn");
			return answer;
		}
		rows = memberComments(member.memberId, 0, arguments.commentId);
		if (not rows.recordCount) {
			answer.message = application.blog.t("editComment.error.notYours");
			return answer;
		}
		if (find("<", rows.Comment)) {
			answer.message = application.blog.t("editComment.error.ownerEdited");
			return answer;
		}
		answer.secondsLeft = secondsLeft(rows.DatePosted, minutes);
		if (answer.secondsLeft lte 0) {
			answer.message = application.blog.t("editComment.error.timeUp", {time: minutesText(minutes)});
			return answer;
		}
		answer.ok = true;
		answer.commentId = rows.CommentId;
		answer.postId = rows.PostRef;
		answer.comment = rows.Comment;
		answer.member = member;
		return answer;
	}

	public boolean function editGoesToModeration(required numeric memberId) output="false" hint="Whether a member's edit has to be approved again: comment moderation is on and they aren't on the Trusted Commenters list." {
		if (not (isBoolean(application.commentModeration ?: false) and application.commentModeration)) {
			return false;
		}
		try {
			return not application.members.isTrustedCommenter(arguments.memberId);
		} catch (any cfcatch) {
			return true;
		}
	}

	// ********************************************************************************************************************
	// 	Saving a member's edit
	// ********************************************************************************************************************

	public struct function saveMemberEdit(required numeric commentId, required string text hint="What they typed (Markdown, as the comment form sends it), not encoded yet.") output="false" hint="Changes the signed-in member's own comment. { success, message, moderated, html, postId, name, email, postTitle }." {
		var answer = { "success": false, "message": "", "moderated": false, "html": "" };
		var found = getMemberComment(arguments.commentId);
		var newText = trim(replace(arguments.text, chr(13) & chr(10), chr(10), "all"));
		var encoded = "";
		var entity = "";
		var moderated = false;
		var wasApproved = false;
		var noApprovedValue = false;
		var editedAt = "";
		if (not found.ok) {
			answer.message = found.message;
			return answer;
		}
		if (not len(newText)) {
			answer.message = application.blog.t("editComment.error.empty");
			return answer;
		}
		if (len(newText) gt 20000) {
			answer.message = application.blog.t("editComment.error.tooLong");
			return answer;
		}
		// Stored the same way as a new comment (Comments.cfc addComment): encoded for HTML, and formatted when it's shown.
		encoded = encodeForHTML(newText);
		if (encoded eq found.comment) {
			answer.success = true;
			answer.message = application.blog.t("editComment.error.nothingChanged");
			// The page tests this, not the message, which is in the page's language.
			answer.unchanged = true;
			answer.html = application.Udf.formatComment(found.comment);
			answer.postId = found.postId;
			return answer;
		}
		moderated = editGoesToModeration(found.member.memberId);
		ensureTable();
		// An old comment with no Approved value is on the page. Saving it would write the property's default, false, and take it off (2026-12-21).
		noApprovedValue = application.blog.comments.hasNoApprovedValue(found.commentId);
		transaction {
			entity = entityLoadByPK("Comment", javacast("int", found.commentId));
			wasApproved = noApprovedValue or (not isNull(entity.getApproved()) and isBoolean(entity.getApproved()) and entity.getApproved());
			queryExecute("INSERT INTO CommentEdit (BlogRef, CommentRef, MemberRef, EditedBy, Edited, WasApproved, PreviousComment) VALUES (:blogId, :commentId, :memberId, :editedBy, :edited, :wasApproved, :previous)", {
				blogId = { value = blogId(), cfsqltype = "cf_sql_integer" },
				commentId = { value = found.commentId, cfsqltype = "cf_sql_integer" },
				memberId = { value = found.member.memberId, cfsqltype = "cf_sql_integer" },
				editedBy = { value = left(found.member.email, 125), cfsqltype = "cf_sql_varchar" },
				edited = { value = application.blog.blogNow(), cfsqltype = "cf_sql_timestamp" },
				wasApproved = { value = wasApproved ? 1 : 0, cfsqltype = "cf_sql_integer" },
				previous = { value = found.comment, cfsqltype = "cf_sql_longvarchar" }
			});
			entity.setCommentString(encoded);
			if (moderated) {
				entity.setApproved(false);
			} else if (noApprovedValue) {
				entity.setApproved(true);
			}
			entitySave(entity);
		}
		ormFlush();
		try {
			application.blog.flushGalaxieCache(type = "comment", postId = found.postId);
		} catch (any cfcatch) {
		}
		// The admin home's Up next notices a comment waiting for approval at its next check.
		try {
			application.blog.getAdminHome().changed();
		} catch (any cfcatch) {
		}
		cflog(file="galaxieMembers", type="information", text=(request.galaxieLogSite ?: "") & "Member #found.member.memberId# edited comment #found.commentId#" & (moderated ? " (waiting for approval again)." : "."));
		answer.success = true;
		answer.moderated = moderated;
		answer.html = application.Udf.formatComment(encoded);
		answer.postId = found.postId;
		answer.name = found.member.name;
		answer.email = found.member.email;
		editedAt = application.blog.blogNow();
		// In the page's language: the "edited" mark's tooltip (comments.editedOn, from editedDate and editedTime).
		answer.editedDate = application.blog.formatPageDate(editedAt, "long");
		answer.editedTime = application.blog.formatPageTime(editedAt);
		answer.edited = application.blog.t("format.dateAtTime", {date: answer.editedDate, time: answer.editedTime});
		return answer;
	}

	// ********************************************************************************************************************
	// 	An admin's edit (the post page's Edit button, and Edit in the Comments grid)
	// ********************************************************************************************************************

	public struct function getAdminComment(required numeric commentId) output="false" hint="Any comment, for an admin: { ok, message, commentId, postId, comment (as stored), waiting (for approval) }. ok false for a comment with HTML in it (from before 5.03, or saved in the comment window), which only the comment window can change." {
		var answer = { "ok": false, "message": "" };
		var entity = "";
		if (not isAdmin()) {
			answer.message = "Sign in to the admin site to edit comments.";
			return answer;
		}
		entity = entityLoadByPK("Comment", javacast("int", arguments.commentId));
		if (isNull(entity)) {
			answer.message = "That comment wasn't found.";
			return answer;
		}
		if (find("<", entity.getCommentString() ?: "")) {
			answer.message = "This comment has HTML in it, so it opens in the comment window.";
			answer.htmlComment = true;
			return answer;
		}
		answer.ok = true;
		answer.commentId = entity.getCommentId();
		answer.postId = entity.getPostRef().getPostId();
		answer.comment = entity.getCommentString() ?: "";
		answer.waiting = isWaiting(answer.commentId);
		return answer;
	}

	public boolean function isWaiting(required numeric commentId) output="false" hint="Whether the comment is waiting for approval (2026-12-21). An old comment with no Approved value is on the page; a spam or removed one is for the comment window. Asked of the database, like getRecentCommentCount: on Adobe ColdFusion the entity's getApproved() says false for a comment with no value." {
		return val(ormExecuteQuery("SELECT count(c.CommentId) FROM Comment c WHERE c.CommentId = :commentId AND c.Approved = :no AND (c.Remove = :no OR c.Remove IS NULL) AND (c.Spam = :no OR c.Spam IS NULL)",
			{ commentId: javacast("int", arguments.commentId), no: javacast("boolean", false) }, true)) gt 0;
	}

	public struct function saveAdminEdit(required numeric commentId, required string text hint="What they typed (Markdown), not encoded yet.") output="false" hint="An admin changes a comment's text. It stays approved or waiting as it was, and doesn't say 'edited'. { success, message, html, postId }." {
		var answer = { "success": false, "message": "", "moderated": false, "html": "" };
		var found = getAdminComment(arguments.commentId);
		var newText = trim(replace(arguments.text, chr(13) & chr(10), chr(10), "all"));
		var encoded = "";
		var entity = "";
		var noApprovedValue = false;
		if (not found.ok) {
			answer.message = found.message;
			return answer;
		}
		if (not len(newText)) {
			answer.message = "The comment can't be empty. To take it down, delete it or clear Approved.";
			return answer;
		}
		encoded = encodeForHTML(newText);
		answer.postId = found.postId;
		if (encoded eq found.comment) {
			answer.success = true;
			answer.message = "Nothing changed.";
			answer.html = application.Udf.formatComment(found.comment);
			return answer;
		}
		ensureTable();
		noApprovedValue = val(ormExecuteQuery("SELECT count(c.CommentId) FROM Comment c WHERE c.CommentId = :commentId AND c.Approved IS NULL", { commentId: javacast("int", found.commentId) }, true)) gt 0;
		transaction {
			entity = entityLoadByPK("Comment", javacast("int", found.commentId));
			// An old comment with no Approved value is on the page. Saving it would write the property's default, false, and take it off (2026-12-21).
			if (noApprovedValue) {
				entity.setApproved(true);
			}
			queryExecute("INSERT INTO CommentEdit (BlogRef, CommentRef, MemberRef, EditedBy, Edited, WasApproved, PreviousComment) VALUES (:blogId, :commentId, 0, :editedBy, :edited, :wasApproved, :previous)", {
				blogId = { value = blogId(), cfsqltype = "cf_sql_integer" },
				commentId = { value = found.commentId, cfsqltype = "cf_sql_integer" },
				editedBy = { value = left(session.userName ?: "admin", 125), cfsqltype = "cf_sql_varchar" },
				edited = { value = application.blog.blogNow(), cfsqltype = "cf_sql_timestamp" },
				wasApproved = { value = (not isNull(entity.getApproved()) and isBoolean(entity.getApproved()) and entity.getApproved()) ? 1 : 0, cfsqltype = "cf_sql_integer" },
				previous = { value = found.comment, cfsqltype = "cf_sql_longvarchar" }
			});
			entity.setCommentString(encoded);
			entitySave(entity);
		}
		ormFlush();
		try {
			application.blog.flushGalaxieCache(type = "comment", postId = found.postId);
		} catch (any cfcatch) {
		}
		answer.success = true;
		answer.html = application.Udf.formatComment(encoded);
		return answer;
	}

	// ********************************************************************************************************************
	// 	The "edited" mark and the emails
	// ********************************************************************************************************************

	public struct function getEdited(required array commentIds) output="false" hint="{ commentId: when it was last edited by its writer } for the comments of a post (one query). Empty when none were, or anything goes wrong: the mark must never break a page." {
		var edited = {};
		var rows = "";
		if (not arrayLen(arguments.commentIds)) {
			return edited;
		}
		try {
			ensureTable();
			rows = queryExecute("SELECT CommentRef, MAX(Edited) AS LastEdited FROM CommentEdit WHERE BlogRef = :blogId AND CommentRef IN (:ids) AND MemberRef > 0 GROUP BY CommentRef",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, ids = { value = arrayToList(arguments.commentIds), cfsqltype = "cf_sql_integer", list = true } });
			cfloop(query="rows") {
				edited[rows.CommentRef] = rows.LastEdited;
			}
		} catch (any cfcatch) {
			edited = {};
		}
		return edited;
	}

	public boolean function wasShownBefore(required numeric commentId) output="false" hint="Whether the comment was on the page before one of its writer's edits took it back into moderation. Approving it again then doesn't email the post's subscribers or tell the members about a 'new' comment a second time." {
		var rows = "";
		try {
			ensureTable();
			rows = queryExecute("SELECT COUNT(*) AS Shown FROM CommentEdit WHERE BlogRef = :blogId AND CommentRef = :commentId AND WasApproved = 1",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, commentId = { value = arguments.commentId, cfsqltype = "cf_sql_integer" } });
			return val(rows.Shown) gt 0;
		} catch (any cfcatch) {
			return false;
		}
	}

	// ********************************************************************************************************************
	// 	Helpers
	// ********************************************************************************************************************

	public string function minutesText(required numeric minutes) output="false" hint="60 -> 1 hour, 90 -> 90 minutes, 1440 -> 1 day, in the page's language (js.durationDays: German needs 2 Tage here but vor 2 Tagen in js.days; js.hours, js.minutes)." {
		var m = int(arguments.minutes);
		if (m gte 1440 and m mod 1440 eq 0) {
			return application.blog.t("js.durationDays", {count: int(m / 1440)});
		}
		if (m gte 60 and m mod 60 eq 0) {
			return application.blog.t("js.hours", {count: int(m / 60)});
		}
		return application.blog.t("js.minutes", {count: m});
	}

	private any function memberComments(required numeric memberId, numeric postId="0", numeric commentId="0") output="false" hint="The member's own comments (linked to their account) on a post, or one of them, that aren't removed." {
		var params = {
			blogId = { value = blogId(), cfsqltype = "cf_sql_integer" },
			memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" }
		};
		if (arguments.postId gt 0) {
			params.postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" };
		}
		if (arguments.commentId gt 0) {
			params.commentId = { value = arguments.commentId, cfsqltype = "cf_sql_integer" };
		}
		return queryExecute("
			SELECT c.CommentId, c.PostRef, c.#application.sqlComment#, c.DatePosted
			FROM CommentMember cm INNER JOIN #application.sqlComment# c ON c.CommentId = cm.CommentRef
			WHERE cm.BlogRef = :blogId AND cm.MemberRef = :memberId
				AND (c.Remove IS NULL OR c.Remove = #application.sqlFalse#)" &
				(arguments.postId gt 0 ? " AND c.PostRef = :postId" : "") &
				(arguments.commentId gt 0 ? " AND c.CommentId = :commentId" : ""), params);
	}

	private numeric function secondsLeft(required any datePosted, required numeric minutes) output="false" hint="Seconds left to change a comment posted then. Comments are dated in the blog's time zone (blogNow)." {
		if (not isDate(arguments.datePosted)) {
			return 0;
		}
		return max(0, arguments.minutes * 60 - dateDiff("s", arguments.datePosted, application.blog.blogNow()));
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	private void function ensureTable() output="false" hint="Creates the CommentEdit table the first time it's needed, once per application start." {
		var updater = "";
		if (structKeyExists(application, "commentEditTableReady")) {
			return;
		}
		lock name="galaxieCommentEditTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "commentEditTableReady")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("CommentEdit", {
					sqlServer: "CREATE TABLE CommentEdit (CommentEditId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, EditedBy NVARCHAR(125) NULL, Edited DATETIME NOT NULL, WasApproved SMALLINT NOT NULL, PreviousComment NVARCHAR(MAX) NULL)",
					mySql: "CREATE TABLE CommentEdit (CommentEditId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, EditedBy VARCHAR(125) NULL, Edited DATETIME NOT NULL, WasApproved SMALLINT NOT NULL, PreviousComment LONGTEXT NULL, INDEX (CommentRef)) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE CommentEdit (CommentEditId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, EditedBy VARCHAR(125) NULL, Edited TIMESTAMP NOT NULL, WasApproved SMALLINT NOT NULL, PreviousComment TEXT NULL)"
				});
				application.commentEditTableReady = true;
			}
		}
	}

}
