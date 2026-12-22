/*
	Approval requests (2026-12-10, the AI management design's step 6).

	A program with an API token can't publish, take down, delete or re-address anything by itself. It asks instead
	(POST /api/v1/requests), and a person says yes or no from "Waiting for you" on the admin home page, after an email. Saying yes
	does the change as that person, with their own rights. The program sees how it went at GET /api/v1/requests/{id}.

	Who may say yes:
	- Someone who may do the change in the admin site (the action's capability: ReleasePost for posts...).
	- Publishing or scheduling a post that carries someone's byline needs that author's own yes, when the author may release
	  posts: nobody else can put a post out under their name. When the author can't release posts, anyone who can decides.
	- Never the token itself: requests are decided only in the admin site.

	Trusted tokens (off by default): a token the owner marked "Trusted to publish" gets its publish or schedule done at once, as the
	person who made the token, but only for posts with that person's own byline and only while the blog's switch "Trusted tokens
	may publish" is on. Deletes and the other actions always wait.

	Reached as application.blog.approvals. Keeps nothing between requests.
*/
component displayName="Approvals" output="false" hint="Approval requests (2026-12-10): changes asked for with an API token that wait for a person's yes on the admin home page. Reached as application.blog.approvals." {
	include "galaxieServiceShared.cfm";

	// A request that nobody answers is closed after this many days (it says so in the log; the program can ask again).
	variables.keepWaitingDays = 30;
	// How many waiting requests one token may have at a time.
	variables.maxWaitingPerToken = 50;

	/**
	 * @hint What can be asked for: name, the token part it needs, what it is about, the capability whoever says yes needs, whether a trusted token gets it done at once, and the words for it.
	 */
	public array function getActions() output="false" {
		return [
			{ "name": "publish", "scope": "publish:request", "kind": "post", "capability": "ReleasePost", "trustable": true, "about": "Publish a draft now. Nobody is emailed." },
			{ "name": "schedule", "scope": "publish:request", "kind": "post", "capability": "ReleasePost", "trustable": true, "about": "Publish a draft at a time: send at, ISO 8601 (2026-12-12T09:00:00Z)." },
			{ "name": "unpublish", "scope": "publish:request", "kind": "post", "capability": "ReleasePost", "trustable": false, "about": "Take a published post or page down. It becomes a draft again." },
			{ "name": "alias", "scope": "publish:request", "kind": "post", "capability": "EditPost,ReleasePost", "trustable": false, "about": "Change a post's address: send alias (letters, digits and dashes)." },
			{ "name": "delete", "scope": "delete:request", "kind": "post", "capability": "EditPost,ReleasePost", "trustable": false, "about": "Delete a post or page. It's kept 30 days in Deleted posts and pages, and can be brought back." },
			{ "name": "deleteCategory", "scope": "categories:write", "kind": "category", "capability": "EditCategory", "trustable": false, "about": "Delete a category. Its posts keep their other categories." },
			{ "name": "mergeCategories", "scope": "categories:write", "kind": "category", "capability": "EditCategory", "trustable": false, "about": "Merge a category into another (into: its id): the posts move over, and the first one is deleted." },
			{ "name": "deleteTag", "scope": "tags:write", "kind": "tag", "capability": "EditCategory", "trustable": false, "about": "Delete a tag." },
			{ "name": "mergeTags", "scope": "tags:write", "kind": "tag", "capability": "EditCategory", "trustable": false, "about": "Merge a tag into another (into: its id): the posts move over, and the first one is deleted." },
			{ "name": "deleteCollection", "scope": "collections:write", "kind": "collection", "capability": "EditPost,ReleasePost", "trustable": false, "about": "Delete a page collection. Its pages stay." },
			{ "name": "collectionMenu", "scope": "collections:write", "kind": "collection", "capability": "EditPost,ReleasePost", "trustable": false, "about": "Show a page collection in the top menu, or hide it: send show, true or false." },
			{ "name": "pinPost", "scope": "order:write", "kind": "post", "capability": "EditPost,ReleasePost", "trustable": false, "about": "Put a page on the home page, or take it off: send pin, true or false." }
		];
	}

	public struct function getAction(required string name) output="false" {
		var action = "";
		for (action in getActions()) {
			if (compare(action.name, arguments.name) eq 0) {
				return action;
			}
		}
		return {};
	}

	// ********************************************************************************************
	//	The trusted-publishing switch (the blog's own, separate from "Tokens may change things")
	// ********************************************************************************************

	public boolean function trustedPublishingOn() output="false" {
		try {
			return application.blog.plugins.getSetting("_galaxie", "apiTrustedPublishOff", "0") neq "1";
		} catch (any settingError) {
			return false;
		}
	}

	public void function setTrustedPublishing(required boolean on) output="false" {
		application.blog.plugins.setSetting("_galaxie", "apiTrustedPublishOff", arguments.on ? "0" : "1");
	}

	// ********************************************************************************************
	//	Asking (the API: POST /requests)
	// ********************************************************************************************

	/**
	 * @hint A token asks for a change. token: PublicApi's token struct (tokenId, name, scopes, userRef, authorIds, trusted, createdByRef). body: { action, id, at, alias, into, show, pin, note }. Answers { status, code, message, request }: 202 waiting, 200 done at once (a trusted token) or an earlier request for the same thing, or a problem.
	 */
	public struct function ask(required struct token, required struct body) output="false" {
		var out = { status: 400, code: "bad_request", message: "", request: {} };
		var actionName = trim(simple(arguments.body, "action"));
		var action = getAction(actionName);
		var targetId = trim(simple(arguments.body, "id"));
		var target = {};
		var details = {};
		var row = "";
		var earlier = [];
		var trusted = {};
		if (structIsEmpty(action)) {
			out.message = "Send action: one of " & listOfActionNames() & ".";
			return out;
		}
		if (not listFindNoCase(arguments.token.scopes, action.scope)) {
			out.status = 403;
			out.code = "not_allowed";
			out.message = "This token may not ask for " & action.name & " (it needs " & action.scope & "). The blog's owner can change that in the Integrations window.";
			return out;
		}
		if (not reFind("^[0-9]{1,9}$", targetId)) {
			out.message = "Send id: the id of the " & action.kind & ".";
			return out;
		}
		target = loadTarget(action.kind, int(targetId));
		if (structIsEmpty(target)) {
			out.status = 404;
			out.code = "not_found";
			out.message = "There's no such " & action.kind & ".";
			return out;
		}
		// A post: only one of the authors the token writes for.
		if (action.kind eq "post" and not listFind(tokenAuthors(arguments.token), target.authorId)) {
			out.status = 403;
			out.code = "author_not_allowed";
			out.message = "This post's author isn't one this token writes for.";
			return out;
		}
		details = detailsFor(action, target, arguments.body);
		if (len(details.problem)) {
			out.status = details.status;
			out.code = details.code;
			out.message = details.problem;
			return out;
		}
		structDelete(details, "problem");
		structDelete(details, "status");
		structDelete(details, "code");
		// The same thing asked again while it waits: the request already there.
		earlier = ormExecuteQuery("FROM ApprovalRequest WHERE BlogRef = :blogId AND ApiTokenRef = :tokenId AND Action = :action AND TargetRef = :targetId AND Status = :waiting ORDER BY ApprovalRequestId DESC",
			{ blogId: javaCast("int", blogId()), tokenId: javaCast("int", arguments.token.tokenId), action: action.name, targetId: javaCast("int", target.id), waiting: "waiting" });
		if (arrayLen(earlier) and compare(earlier[1].getDetails() ?: "", serializeJSON(details)) eq 0) {
			out.status = 200;
			out.code = "";
			out.request = toStruct(earlier[1]);
			return out;
		}
		if (val(ormExecuteQuery("SELECT COUNT(r.ApprovalRequestId) FROM ApprovalRequest r WHERE r.BlogRef = :blogId AND r.ApiTokenRef = :tokenId AND r.Status = :waiting",
				{ blogId: javaCast("int", blogId()), tokenId: javaCast("int", arguments.token.tokenId), waiting: "waiting" }, true)) gte variables.maxWaitingPerToken) {
			out.status = 429;
			out.code = "too_many_requests";
			out.message = "This token already has #variables.maxWaitingPerToken# requests waiting. Wait for answers, or withdraw some.";
			return out;
		}
		// A dry run (the API's ?dryRun=1): every check above passed; nothing is saved, nobody is emailed.
		if (structKeyExists(request, "galaxieApiDryRun") and request.galaxieApiDryRun is true) {
			out.status = 200;
			out.code = "";
			out.dryRun = { "dryRun": true, "action": action.name, "target": { "kind": action.kind, "id": javaCast("int", target.id), "title": target.title },
				"wouldDo": structIsEmpty(trustedActor(arguments.token, action, target)) ? "Ask for approval: it would wait on the admin home page, and the owner would get an email" : "Do it at once (the token is trusted to publish its maker's own posts)" };
			return out;
		}
		row = entityNew("ApprovalRequest");
		row.setBlogRef(javaCast("int", blogId()));
		row.setApiTokenRef(javaCast("int", arguments.token.tokenId));
		row.setTokenName(left(arguments.token.name ?: "", 100));
		row.setUserRef(javaCast("int", val(arguments.token.userRef ?: 0)));
		row.setAuthorRef(javaCast("int", val(target.authorId ?: 0)));
		row.setAction(action.name);
		row.setTargetKind(action.kind);
		row.setTargetRef(javaCast("int", target.id));
		row.setTargetTitle(left(target.title, 255));
		row.setDetails(serializeJSON(details));
		row.setNote(left(trim(reReplace(simple(arguments.body, "note"), "<[^>]*>", "", "all")), 500));
		row.setStatus("waiting");
		row.setCreated(now());
		row.setDecidedByRef(javaCast("int", 0));
		row.setResultMessage("");
		transaction {
			entitySave(row);
		}
		// A trusted token: a publish or schedule of its maker's own post is done at once, as its maker.
		trusted = trustedActor(arguments.token, action, target);
		if (not structIsEmpty(trusted)) {
			finish(row, trusted, true, "", "done");
			out.status = row.getStatus() eq "done" ? 200 : 409;
			out.code = row.getStatus() eq "done" ? "" : "failed";
			out.message = row.getStatus() eq "done" ? "" : row.getResultMessage();
			out.request = toStruct(row);
			return out;
		}
		emailRequest(row);
		announce("approval.requested", { "requestId": javaCast("int", row.getApprovalRequestId()), "action": action.name, "targetId": javaCast("int", target.id) });
		out.status = 202;
		out.code = "";
		out.request = toStruct(row);
		return out;
	}

	/**
	 * @hint The token's own requests, newest first: { items, total }.
	 */
	public struct function listForToken(required numeric tokenId, string status = "", numeric page = 1, numeric perPage = 10) output="false" {
		var where = "BlogRef = :blogId AND ApiTokenRef = :tokenId";
		var params = { blogId: javaCast("int", blogId()), tokenId: javaCast("int", arguments.tokenId) };
		var items = [];
		var row = "";
		closeOldRequests();
		if (len(arguments.status)) {
			where &= " AND Status = :status";
			params.status = arguments.status;
		}
		for (row in ormExecuteQuery("FROM ApprovalRequest WHERE " & where & " ORDER BY ApprovalRequestId DESC", params, false, { offset: (arguments.page - 1) * arguments.perPage, maxresults: arguments.perPage })) {
			arrayAppend(items, toStruct(row));
		}
		return { items: items, total: val(ormExecuteQuery("SELECT COUNT(ApprovalRequestId) FROM ApprovalRequest WHERE " & where, params, true)) };
	}

	/**
	 * @hint One request of this token, or an empty struct.
	 */
	public struct function getForToken(required numeric tokenId, required numeric requestId) output="false" {
		var row = entityLoadByPK("ApprovalRequest", javaCast("int", arguments.requestId));
		closeOldRequests();
		if (isNull(row) or row.getBlogRef() neq blogId() or row.getApiTokenRef() neq arguments.tokenId) {
			return {};
		}
		return toStruct(row);
	}

	/**
	 * @hint The token takes back a request that is still waiting. { status, code, message, request }.
	 */
	public struct function withdraw(required numeric tokenId, required numeric requestId) output="false" {
		var row = entityLoadByPK("ApprovalRequest", javaCast("int", arguments.requestId));
		if (isNull(row) or row.getBlogRef() neq blogId() or row.getApiTokenRef() neq arguments.tokenId) {
			return { status: 404, code: "not_found", message: "There's no such request.", request: {} };
		}
		if (row.getStatus() neq "waiting") {
			return { status: 409, code: "decided", message: "It isn't waiting any more: it was " & row.getStatus() & ".", request: toStruct(row) };
		}
		row.setStatus("withdrawn");
		row.setDecidedAt(now());
		row.setResultMessage("Withdrawn by the program that asked.");
		transaction {
			entitySave(row);
		}
		return { status: 200, code: "", message: "", request: toStruct(row) };
	}

	// ********************************************************************************************
	//	Deciding (the admin home's "Waiting for you", api/Approvals.cfc)
	// ********************************************************************************************

	/**
	 * @hint The waiting requests this person may see: the ones they may decide (canDecide true) and, for someone who may release posts, the ones that wait for another author (canDecide false, waitingFor their name). Oldest first.
	 */
	public array function waitingFor(required struct actor) output="false" {
		var out = [];
		var row = "";
		var item = {};
		var rule = {};
		closeOldRequests();
		for (row in ormExecuteQuery("FROM ApprovalRequest WHERE BlogRef = :blogId AND Status = :waiting ORDER BY ApprovalRequestId ASC", { blogId: javaCast("int", blogId()), waiting: "waiting" })) {
			rule = whoDecides(row, arguments.actor);
			if (rule.may or (len(rule.waitingFor) and actorMay(arguments.actor, "ReleasePost"))) {
				item = toStruct(row);
				item["canDecide"] = javaCast("boolean", rule.may);
				item["waitingFor"] = rule.waitingFor;
				item["link"] = linkFor(row);
				arrayAppend(out, item);
			}
		}
		return out;
	}

	public numeric function waitingCountFor(required struct actor) output="false" {
		var count = 0;
		var item = "";
		for (item in waitingFor(arguments.actor)) {
			if (item.canDecide) {
				count++;
			}
		}
		return count;
	}

	/**
	 * @hint Yes or no to a waiting request, from the admin site. Yes does the change as this person. { success, message, request }.
	 */
	public struct function decide(required struct actor, required numeric requestId, required boolean approve, string reason = "") output="false" {
		var row = entityLoadByPK("ApprovalRequest", javaCast("int", arguments.requestId));
		var rule = {};
		if (isNull(row) or row.getBlogRef() neq blogId()) {
			return { "success": false, "message": "That request doesn't exist any more.", "request": {} };
		}
		if (row.getStatus() neq "waiting") {
			return { "success": false, "message": "It was already " & row.getStatus() & ".", "request": toStruct(row) };
		}
		rule = whoDecides(row, arguments.actor);
		if (not rule.may) {
			return { "success": false, "message": len(rule.waitingFor) ? "Only " & rule.waitingFor & " can approve this, since it goes out under their name." : "You may not make this change.", "request": toStruct(row) };
		}
		if (not arguments.approve) {
			row.setStatus("declined");
			row.setDecidedAt(now());
			row.setDecidedByRef(javaCast("int", val(arguments.actor.userId)));
			row.setResultMessage(left(trim(reReplace(arguments.reason, "<[^>]*>", "", "all")), 500));
			transaction {
				entitySave(row);
			}
			announce("approval.decided", { "requestId": javaCast("int", row.getApprovalRequestId()), "status": "declined" });
			return { "success": true, "message": "Declined.", "request": toStruct(row) };
		}
		finish(row, arguments.actor, false, arguments.reason, "approved");
		announce("approval.decided", { "requestId": javaCast("int", row.getApprovalRequestId()), "status": row.getStatus() });
		return { "success": row.getStatus() eq "approved", "message": row.getResultMessage(), "request": toStruct(row) };
	}

	// ********************************************************************************************
	//	Doing it
	// ********************************************************************************************

	private void function finish(required any row, required struct actor, required boolean trusted, string reason = "", string doneStatus = "approved") output="false" {
		var result = { success: false, message: "" };
		try {
			result = run(arguments.row, arguments.actor);
		} catch (Galaxie.NotAllowed notAllowed) {
			result = { success: false, message: "Not allowed: " & notAllowed.message };
		} catch (any runError) {
			result = { success: false, message: "It couldn't be done: " & runError.message };
			try {
				cflog(file="galaxieApi", type="error", text=(request.galaxieLogSite ?: "") & "Approval request #arguments.row.getApprovalRequestId()# (#arguments.row.getAction()#): #runError.message# #left(runError.detail ?: '', 300)#");
			} catch (any logError) {}
		}
		arguments.row.setStatus(result.success ? arguments.doneStatus : "failed");
		arguments.row.setDecidedAt(now());
		arguments.row.setDecidedByRef(javaCast("int", val(arguments.actor.userId)));
		arguments.row.setResultMessage(left(result.success ? (arguments.trusted ? "Done at once: the token is trusted to publish. " : "") & result.message : result.message, 500));
		transaction {
			entitySave(arguments.row);
		}
	}

	private struct function run(required any row, required struct actor) output="false" hint="Does what was asked, as this person. { success, message }." {
		var details = deserializeJSON(len(arguments.row.getDetails() ?: "") ? arguments.row.getDetails() : "{}");
		var id = val(arguments.row.getTargetRef());
		var done = {};
		var when = "";
		var blog = variables.blog;
		switch (arguments.row.getAction()) {
			case "publish":
				done = blog.posts.setReleasedAs(actor = arguments.actor, postId = id, released = true);
				return { success: done.success, message: done.success ? "Published." : done.errorMessage };
			case "unpublish":
				done = blog.posts.setReleasedAs(actor = arguments.actor, postId = id, released = false);
				return { success: done.success, message: done.success ? "Taken down; it's a draft again." : done.errorMessage };
			case "schedule":
				when = blog.getBlogDateTime(application.blog.publicApi.parseSince(details.at));
				if (dateCompare(when, blog.blogNow()) neq 1) {
					return { success: false, message: "The time it was to be published has passed. Ask again with a new time." };
				}
				done = blog.posts.scheduleReleaseAs(actor = arguments.actor, postId = id, releaseDate = dateFormat(when, "yyyy-mm-dd"), releaseTime = timeFormat(when, "HH:mm"));
				return { success: done.success, message: done.success ? "Set to be published " & dateTimeFormat(when, "mmmm d, yyyy 'at' h:nn tt") & "." : plain(done.errorMessage) };
			case "alias":
				done = blog.posts.savePostAliasAs(actor = arguments.actor, postId = id, postAlias = details.alias);
				return { success: done.success, message: done.success ? "The address is now " & details.alias & "." : plain(done.errorMessage) };
			case "delete":
				done = blog.posts.deletePostAs(actor = arguments.actor, postId = id);
				return { success: done.success, message: done.success ? "Deleted. It's kept 30 days in Deleted posts and pages." : plain(done.errorMessage) };
			default:
				// The organizing actions (categories, tags, collections, the home page) are done by PublicApi's organizing helpers.
				return application.blog.publicApi.runApprovedOrganizing(actor = arguments.actor, action = arguments.row.getAction(), targetId = id, details = details);
		}
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	private struct function whoDecides(required any row, required struct actor) output="false" hint="{ may, waitingFor }: whether this person may decide it, and when it waits for one author, their name." {
		var action = getAction(arguments.row.getAction());
		var author = {};
		if (structIsEmpty(action) or not actorMay(arguments.actor, action.capability)) {
			return { may: false, waitingFor: "" };
		}
		if (listFind("publish,schedule", action.name) and val(arguments.row.getAuthorRef()) and val(arguments.row.getAuthorRef()) neq val(arguments.actor.userId)) {
			author = userInfo(val(arguments.row.getAuthorRef()));
			if (not structIsEmpty(author) and author.active and actorMay(actorForUser(author.userName), "ReleasePost")) {
				return { may: false, waitingFor: author.name };
			}
		}
		return { may: true, waitingFor: "" };
	}

	private struct function trustedActor(required struct token, required struct action, required struct target) output="false" hint="The person a trusted token publishes as, or an empty struct when this one waits." {
		var maker = {};
		if (not arguments.action.trustable or val(arguments.token.trusted ?: 0) neq 1 or not trustedPublishingOn() or arguments.target.kind neq "post") {
			return {};
		}
		if (not val(arguments.token.createdByRef ?: 0) or val(arguments.target.authorId) neq val(arguments.token.createdByRef)) {
			return {};
		}
		maker = userInfo(val(arguments.token.createdByRef));
		if (structIsEmpty(maker) or not maker.active) {
			return {};
		}
		maker = actorForUser(maker.userName, "api", arguments.token.tokenId);
		return (not structIsEmpty(maker) and actorMay(maker, arguments.action.capability)) ? maker : {};
	}

	private struct function loadTarget(required string kind, required numeric id) output="false" hint="{ kind, id, title, authorId, released } of the post, category, tag or collection, or an empty struct." {
		var row = "";
		switch (arguments.kind) {
			case "post":
				row = entityLoadByPK("Post", javaCast("int", arguments.id));
				if (isNull(row) or row.getBlogRef().getBlogId() neq blogId() or (isBoolean(row.getRemove() ?: "") and row.getRemove())) {
					return {};
				}
				return { kind: "post", id: arguments.id, title: toString(row.getTitle() ?: ""), authorId: isNull(row.getUserRef()) ? 0 : val(row.getUserRef().getUserId()),
					released: isBoolean(row.getReleased() ?: "") and row.getReleased(), isPage: isBoolean(row.getIsPage() ?: "") and row.getIsPage(), alias: toString(row.getPostAlias() ?: "") };
			case "category":
				row = entityLoadByPK("Category", javaCast("int", arguments.id));
				return isNull(row) ? {} : { kind: "category", id: arguments.id, title: toString(row.getCategoryName() ?: ""), authorId: 0 };
			case "tag":
				row = entityLoadByPK("Tag", javaCast("int", arguments.id));
				return isNull(row) ? {} : { kind: "tag", id: arguments.id, title: toString(row.getTagName() ?: ""), authorId: 0 };
			case "collection":
				row = entityLoadByPK("PageCollection", javaCast("int", arguments.id));
				return isNull(row) ? {} : { kind: "collection", id: arguments.id, title: toString(row.getTitle() ?: ""), authorId: 0 };
		}
		return {};
	}

	private struct function detailsFor(required struct action, required struct target, required struct body) output="false" hint="What else the action needs, checked now: { problem, status, code, ...details }." {
		var out = { problem: "", status: 400, code: "bad_request" };
		var value = "";
		var when = "";
		switch (arguments.action.name) {
			case "publish":
			case "schedule":
				if (arguments.target.released) {
					out.problem = "It's already published.";
					out.status = 409;
					out.code = "live";
					return out;
				}
				if (arguments.action.name eq "schedule") {
					value = trim(simple(arguments.body, "at"));
					when = application.blog.publicApi.parseSince(value);
					if (not isDate(when) or not reFind("T", value)) {
						out.problem = "Send at: when to publish it, as ISO 8601 with a time, eg. 2026-12-12T09:00:00Z.";
						return out;
					}
					if (dateCompare(when, now()) neq 1) {
						out.problem = "at has to be in the future.";
						return out;
					}
					out["at"] = application.blog.publicApi.isoDate(when, true);
				}
				return out;
			case "unpublish":
				if (not arguments.target.released) {
					out.problem = "It isn't published.";
					out.status = 409;
					out.code = "not_live";
				}
				return out;
			case "alias":
				value = lCase(trim(simple(arguments.body, "alias")));
				if (not reFind("^[a-z0-9]+(-[a-z0-9]+)*$", value) or len(value) gt 100) {
					out.problem = "Send alias: the new address, made of letters, digits and single dashes, up to 100 characters.";
					return out;
				}
				if (compare(value, arguments.target.alias) eq 0) {
					out.problem = "That's already its address.";
					out.status = 409;
					out.code = "unchanged";
					return out;
				}
				if (len(variables.blog.posts.getPostAlias(value)) or (arguments.target.isPage and variables.blog.isAliasUsedByPageCollection(value))) {
					out.problem = "Another post, page or collection already has that address.";
					out.status = 409;
					out.code = "alias_used";
					return out;
				}
				out["alias"] = value;
				out["was"] = arguments.target.alias;
				return out;
			case "mergeCategories":
			case "mergeTags":
				value = trim(simple(arguments.body, "into"));
				if (not reFind("^[0-9]{1,9}$", value) or int(value) eq arguments.target.id or structIsEmpty(loadTarget(arguments.action.kind, int(value)))) {
					out.problem = "Send into: the id of the " & arguments.action.kind & " to merge it into (not the same one).";
					return out;
				}
				out["into"] = int(value);
				out["intoTitle"] = loadTarget(arguments.action.kind, int(value)).title;
				return out;
			case "collectionMenu":
			case "pinPost":
				value = trim(simple(arguments.body, arguments.action.name eq "pinPost" ? "pin" : "show"));
				if (not isBoolean(value)) {
					out.problem = "Send " & (arguments.action.name eq "pinPost" ? "pin" : "show") & ": true or false.";
					return out;
				}
				if (arguments.action.name eq "pinPost" and not (arguments.target.isPage ?: false)) {
					out.problem = "Only pages are put on the home page this way. Blog posts are ordered with PUT /home/order.";
					return out;
				}
				out[arguments.action.name eq "pinPost" ? "pin" : "show"] = javaCast("boolean", value);
				return out;
		}
		return out;
	}

	private string function tokenAuthors(required struct token) output="false" {
		return len(arguments.token.authorIds ?: "") ? arguments.token.authorIds : toString(val(arguments.token.userRef ?: 0));
	}

	public string function summaryOf(required any row) output="false" hint="One sentence about what was asked: Publish the post 'My trip' now." {
		var details = deserializeJSON(len(arguments.row.getDetails() ?: "") ? arguments.row.getDetails() : "{}");
		var title = "'" & arguments.row.getTargetTitle() & "'";
		var at = "";
		switch (arguments.row.getAction()) {
			case "publish": return "Publish " & title & " now";
			case "schedule":
				try {
					at = dateTimeFormat(variables.blog.getBlogDateTime(application.blog.publicApi.parseSince(details.at)), "mmmm d, yyyy 'at' h:nn tt");
				} catch (any cfcatch) {
					at = details.at ?: "";
				}
				return "Publish " & title & " on " & at;
			case "unpublish": return "Take " & title & " down (it becomes a draft)";
			case "alias": return "Change the address of " & title & " from " & (details.was ?: "") & " to " & (details.alias ?: "");
			case "delete": return "Delete " & title;
			case "deleteCategory": return "Delete the category " & title;
			case "mergeCategories": return "Merge the category " & title & " into '" & (details.intoTitle ?: "") & "'";
			case "deleteTag": return "Delete the tag " & title;
			case "mergeTags": return "Merge the tag " & title & " into '" & (details.intoTitle ?: "") & "'";
			case "deleteCollection": return "Delete the page collection " & title;
			case "collectionMenu": return ((details.show ?: false) ? "Show " : "Hide ") & "the page collection " & title & ((details.show ?: false) ? " in the top menu" : " from the top menu");
			case "pinPost": return ((details.pin ?: false) ? "Put " & title & " on the home page" : "Take " & title & " off the home page");
		}
		return arguments.row.getAction() & " " & title;
	}

	public struct function toStruct(required any row) output="false" {
		var author = val(arguments.row.getAuthorRef()) ? userInfo(val(arguments.row.getAuthorRef())) : {};
		var decider = val(arguments.row.getDecidedByRef()) ? userInfo(val(arguments.row.getDecidedByRef())) : {};
		var details = deserializeJSON(len(arguments.row.getDetails() ?: "") ? arguments.row.getDetails() : "{}");
		return {
			"id": javaCast("int", arguments.row.getApprovalRequestId()),
			"action": toString(arguments.row.getAction()),
			"target": { "kind": toString(arguments.row.getTargetKind()), "id": javaCast("int", val(arguments.row.getTargetRef())), "title": toString(arguments.row.getTargetTitle()) },
			"details": details,
			"summary": summaryOf(arguments.row),
			"note": toString(arguments.row.getNote() ?: ""),
			"token": toString(arguments.row.getTokenName() ?: ""),
			"author": structIsEmpty(author) ? {} : { "id": javaCast("int", author.userId), "name": author.name },
			"status": toString(arguments.row.getStatus()),
			"asked": application.blog.publicApi.isoDate(arguments.row.getCreated(), true),
			"decided": isNull(arguments.row.getDecidedAt()) ? "" : application.blog.publicApi.isoDate(arguments.row.getDecidedAt(), true),
			"decidedBy": structIsEmpty(decider) ? "" : decider.name,
			"result": toString(arguments.row.getResultMessage() ?: "")
		};
	}

	private string function linkFor(required any row) output="false" hint="Where the admin can look at it first: the post's address (a draft shows to a signed-in admin)." {
		try {
			if (arguments.row.getTargetKind() eq "post") {
				return variables.blog.makeLink(postId = val(arguments.row.getTargetRef()));
			}
		} catch (any cfcatch) {
		}
		return "";
	}

	private struct function userInfo(required numeric userId) output="false" {
		var rows = ormExecuteQuery("FROM Users WHERE UserId = :userId", { userId: javaCast("int", arguments.userId) });
		var name = "";
		if (not arrayLen(rows)) {
			return {};
		}
		name = trim((rows[1].getFirstName() ?: "") & " " & (rows[1].getLastName() ?: ""));
		return { userId: rows[1].getUserId(), userName: rows[1].getUserName(), name: len(name) ? name : rows[1].getUserName(), email: trim(rows[1].getEmail() ?: ""),
			active: isBoolean(rows[1].getActive() ?: "") and rows[1].getActive() };
	}

	private void function emailRequest(required any row) output="false" hint="Emails whoever decides: the author for a publish under their name, otherwise the blog's own address. Never stops the request." {
		var to = "";
		var author = {};
		var link = (application.blogHostUrl ?: "") & "/admin/index.cfm";
		var body = "";
		var summary = summaryOf(arguments.row);
		try {
			if (listFind("publish,schedule", arguments.row.getAction()) and val(arguments.row.getAuthorRef())) {
				author = userInfo(val(arguments.row.getAuthorRef()));
				if (not structIsEmpty(author) and author.active and isValid("email", author.email) and actorMay(actorForUser(author.userName), "ReleasePost")) {
					to = author.email;
				}
			}
			if (not len(to)) {
				to = application.BlogDbObj.getBlogEmail();
			}
			// No blog email address yet: Utils.mail would write a message and stop the whole request.
			if (not isValid("email", to) or not len(application.BlogDbObj.getBlogEmail())) {
				return;
			}
			savecontent variable="body" {
				writeOutput("<p>#encodeForHtml(arguments.row.getTokenName())# asks to make a change on #encodeForHtml(application.BlogDbObj.getBlogTitle())#:</p>
<p><strong>#encodeForHtml(summary)#</strong></p>");
				if (len(arguments.row.getNote() ?: "")) {
					writeOutput("<p>Its note: #encodeForHtml(arguments.row.getNote())#</p>");
				}
				writeOutput("<p>Nothing changes until you say yes. Open the administration site to approve or decline it: it's under Waiting for you.</p>");
			}
			body = createObject("component", application.rendererComponentPath).renderEmail(email = to, emailTitle = "A change waits for your approval", emailTitleLink = link, emailDesc = summary, emailBody = body, callToActionText = "Approve or decline", callToActionLink = link);
			variables.utils.mail(to = to, subject = "Waiting for you: " & left(summary, 120), body = body, cc = "", kind = "Approval request");
		} catch (any mailError) {
			try {
				cflog(file="galaxieApi", type="warning", text=(request.galaxieLogSite ?: "") & "The email about approval request #arguments.row.getApprovalRequestId()# wasn't sent: #mailError.message#");
			} catch (any cfcatch) {}
		}
	}

	private void function closeOldRequests() output="false" hint="Once a day: requests nobody answered in 30 days are closed (declined, with a note)." {
		var today = dateFormat(now(), "yyyy-mm-dd");
		if ((application.galaxieApprovalsClosed ?: "") eq today) {
			return;
		}
		application.galaxieApprovalsClosed = today;
		try {
			transaction {
				ormExecuteQuery("UPDATE ApprovalRequest SET Status = :declined, DecidedAt = :now, ResultMessage = :why WHERE BlogRef = :blogId AND Status = :waiting AND Created < :oldest",
					{ declined: "declined", now: now(), why: "Nobody answered in #variables.keepWaitingDays# days.", blogId: javaCast("int", blogId()), waiting: "waiting", oldest: dateAdd("d", -variables.keepWaitingDays, now()) });
			}
		} catch (any cfcatch) {}
	}

	private string function listOfActionNames() output="false" {
		var names = [];
		var action = "";
		for (action in getActions()) {
			arrayAppend(names, action.name);
		}
		return arrayToList(names, ", ");
	}

	private string function simple(required struct body, required string name) output="false" {
		var value = structKeyExists(arguments.body, arguments.name) and not isNull(arguments.body[arguments.name]) ? arguments.body[arguments.name] : ""; // Not ?: : Adobe CF gives the default for a JSON false too.
		return isSimpleValue(value) ? toString(value) : "";
	}

	private string function plain(required string html) output="false" {
		return trim(reReplace(reReplace(arguments.html, "</li>", ". ", "all"), "<[^>]*>", "", "all"));
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}
}
