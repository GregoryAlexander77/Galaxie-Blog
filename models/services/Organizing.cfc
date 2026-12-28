/*
	Organizing (2026-12-10, the AI management design's step 4): categories, tags, page collections and the order of the home page,
	changed by a program with an API token (models/services/PublicApi.cfc routes) or approved by a person (Approvals.cfc).

	What a token does at once, each kept in the log (AiAction) with what it was before so a person can undo it with one click:
	- create a category, tag or collection, rename one or change its description (the alias, and so the address, never changes);
	- set a post's categories and tags;
	- add pages to a collection, take them out, put them in another order;
	- put the newest blog posts on the home page in another order (their sort date, BlogSortDate, as Sort Date does in the admin
	  site; the date shown on a post never changes).

	What waits for a person's yes (Approvals.cfc calls runApproved): deleting or merging categories and tags, deleting a
	collection, showing or hiding one in the top menu, and putting a page on the home page or taking it off.

	Every function takes the acting user (actor) and answers { status, code, message, data, target, summary, undo }: status is an
	HTTP status, code is empty when it worked, undo is what undoChange needs to put it back. Nothing here reads the session.
	Reached as application.blog.organizing.
*/
component displayName="Organizing" output="false" hint="Categories, tags, page collections and the home page order, for the API and approved requests (2026-12-10). Reached as application.blog.organizing." {
	include "galaxieServiceShared.cfm";

	variables.maxItems = 50;
	variables.termCapability = "EditCategory,EditPost,EditPage,ReleasePost";
	variables.collectionCapability = "EditPost,ReleasePost";

	// ********************************************************************************************
	//	Categories and tags
	// ********************************************************************************************

	public struct function createTerm(required struct actor, required string kind hint="category or tag", required string name, string description = "") output="false" {
		var out = answer();
		var cleanName = plainText(arguments.name);
		var cleanDescription = plainText(arguments.description);
		var row = "";
		if (not actorMay(arguments.actor, variables.termCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change " & plural(arguments.kind) & ".");
		}
		if (not len(cleanName) or len(cleanName) gt 50) {
			return refuse(out, 400, "bad_request", "Send name: up to 50 characters of plain text.");
		}
		if (len(cleanDescription) gt 1250) {
			return refuse(out, 400, "bad_request", "A description has up to 1250 characters.");
		}
		if (termByName(arguments.kind, cleanName) neq 0) {
			return refuse(out, 409, "name_used", "There's already a " & arguments.kind & " called '" & cleanName & "'.");
		}
		if (dryRun()) {
			return wouldDo(out, "new " & arguments.kind, "Create the " & arguments.kind & " '" & cleanName & "'");
		}
		transaction {
			row = entityNew(entityName(arguments.kind));
			// The blog's row loaded in this request (2026-12-28): BoxLang can't save with the one that the application keeps.
			row.setBlogRef(entityLoadByPK("Blog", application.BlogDbObj.getBlogId()));
			if (arguments.kind eq "category") {
				row.setCategoryUuid(createUUID());
				row.setParentCategoryRef(0);
				row.setCategoryName(cleanName);
				row.setCategoryAlias(uniqueTermAlias("category", cleanName));
				row.setCategoryDesc(cleanDescription);
			} else {
				row.setTagUuid(createUUID());
				row.setTagName(cleanName);
				row.setTagAlias(uniqueTermAlias("tag", cleanName));
				row.setTagDesc(cleanDescription);
			}
			row.setDate(variables.blog.blogNow());
			entitySave(row);
		}
		variables.blog.flushGalaxieCache("all");
		out.status = 201;
		out.data = termStruct(arguments.kind, row);
		out.target = arguments.kind & " " & out.data.id;
		out.summary = "Created the " & arguments.kind & " '" & cleanName & "'";
		out.undo = { "kind": "termCreated", "termKind": arguments.kind, "id": out.data.id };
		return out;
	}

	public struct function updateTerm(required struct actor, required string kind, required numeric id, struct changes = {}) output="false" hint="changes: name and/or description. The alias stays." {
		var out = answer();
		var row = loadTerm(arguments.kind, arguments.id);
		var before = {};
		var name = "";
		var description = "";
		if (not actorMay(arguments.actor, variables.termCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change " & plural(arguments.kind) & ".");
		}
		if (isNull(row)) {
			return refuse(out, 404, "not_found", "There's no such " & arguments.kind & ".");
		}
		before = termStruct(arguments.kind, row);
		name = structKeyExists(arguments.changes, "name") ? plainText(arguments.changes.name) : before.name;
		description = structKeyExists(arguments.changes, "description") ? plainText(arguments.changes.description) : before.description;
		if (not structKeyExists(arguments.changes, "name") and not structKeyExists(arguments.changes, "description")) {
			return refuse(out, 400, "bad_request", "Send name, description or both.");
		}
		if (not len(name) or len(name) gt 50) {
			return refuse(out, 400, "bad_request", "A name has up to 50 characters of plain text, and can't be empty.");
		}
		if (len(description) gt 1250) {
			return refuse(out, 400, "bad_request", "A description has up to 1250 characters.");
		}
		if (compare(name, before.name) neq 0 and termByName(arguments.kind, name) neq 0 and termByName(arguments.kind, name) neq arguments.id) {
			return refuse(out, 409, "name_used", "There's already a " & arguments.kind & " called '" & name & "'.");
		}
		if (dryRun()) {
			return wouldDo(out, arguments.kind & " " & arguments.id, compare(name, before.name) neq 0 ? "Rename the " & arguments.kind & " '" & before.name & "' to '" & name & "'" : "Change the description of the " & arguments.kind & " '" & name & "'");
		}
		saveTermText(arguments.kind, arguments.id, name, description);
		out.data = termStruct(arguments.kind, loadTerm(arguments.kind, arguments.id));
		out.target = arguments.kind & " " & arguments.id;
		out.summary = compare(name, before.name) neq 0 ? "Renamed the " & arguments.kind & " '" & before.name & "' to '" & name & "'" : "Changed the description of the " & arguments.kind & " '" & name & "'";
		out.undo = { "kind": "termChanged", "termKind": arguments.kind, "id": arguments.id, "name": before.name, "description": before.description };
		return out;
	}

	public struct function setPostTerms(required struct actor, required numeric postId, boolean setCategories = false, string categoryIds = "", boolean setTags = false, string tagIds = "") output="false" hint="Replaces a post's categories, its tags or both (the ones whose set... is true) with these lists of ids." {
		var out = answer();
		var post = entityLoadByPK("Post", javaCast("int", arguments.postId));
		var before = {};
		if (not actorMay(arguments.actor, variables.termCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change a post's categories and tags.");
		}
		if (isNull(post) or post.getBlogRef().getBlogId() neq blogId() or (isBoolean(post.getRemove() ?: "") and post.getRemove())) {
			return refuse(out, 404, "not_found", "There's no such post.");
		}
		before = { "categoryIds": postTermIds(arguments.postId, "category"), "tagIds": postTermIds(arguments.postId, "tag") };
		if (not arguments.setCategories and not arguments.setTags) {
			return refuse(out, 400, "bad_request", "Send categories, tags or both.");
		}
		if (dryRun()) {
			return wouldDo(out, "post " & arguments.postId, "Set the " & (arguments.setCategories and arguments.setTags ? "categories and tags" : (arguments.setCategories ? "categories" : "tags")) & " of '" & post.getTitle() & "'"
				& (arguments.setCategories ? " (categories: " & (len(arguments.categoryIds) ? arguments.categoryIds : "none") & ")" : "") & (arguments.setTags ? " (tags: " & (len(arguments.tagIds) ? arguments.tagIds : "none") & ")" : ""));
		}
		if (arguments.setCategories) {
			replacePostTerms(arguments.postId, "category", arguments.categoryIds);
		}
		if (arguments.setTags) {
			replacePostTerms(arguments.postId, "tag", arguments.tagIds);
		}
		variables.blog.flushGalaxieCache(type = "post", postId = arguments.postId);
		variables.blog.flushGalaxieCache("category");
		announce("post.updated", { "postId": val(arguments.postId), "isPage": isBoolean(post.getIsPage() ?: "") and post.getIsPage(), "live": isBoolean(post.getReleased() ?: "") and post.getReleased() });
		out.data = { "id": javaCast("int", arguments.postId), "categories": termList("category", postTermIds(arguments.postId, "category")), "tags": termList("tag", postTermIds(arguments.postId, "tag")) };
		out.target = "post " & arguments.postId;
		out.summary = "Set the categories and tags of '" & post.getTitle() & "'";
		out.undo = { "kind": "postTerms", "postId": javaCast("int", arguments.postId), "categoryIds": before.categoryIds, "tagIds": before.tagIds };
		return out;
	}

	// ********************************************************************************************
	//	Page collections
	// ********************************************************************************************

	public array function listCollections(boolean all = false) output="false" hint="The collections, by title: every one with all, else the ones that have enough pages to be shown." {
		var out = [];
		var row = "";
		for (row in ormExecuteQuery("FROM PageCollection as PageCollection WHERE PageCollection.BlogRef.BlogId = :blogId ORDER BY PageCollection.Title", { blogId: javaCast("int", blogId()) })) {
			if (arguments.all or variables.blog.pageCollections.isPageCollectionVisible(row.getPageCollectionId())) {
				arrayAppend(out, collectionStruct(row));
			}
		}
		return out;
	}

	public struct function getCollection(required numeric id) output="false" hint="One collection, or an empty struct." {
		var row = loadCollection(arguments.id);
		return isNull(row) ? {} : collectionStruct(row);
	}

	public struct function createCollection(required struct actor, required string title, string description = "") output="false" {
		var out = answer();
		var cleanTitle = plainText(arguments.title);
		var cleanDescription = plainText(arguments.description);
		var id = 0;
		if (not actorMay(arguments.actor, variables.collectionCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change page collections.");
		}
		if (not len(cleanTitle) or len(cleanTitle) gt 125) {
			return refuse(out, 400, "bad_request", "Send title: up to 125 characters of plain text.");
		}
		if (len(cleanDescription) gt 1250) {
			return refuse(out, 400, "bad_request", "A description has up to 1250 characters.");
		}
		if (arrayLen(ormExecuteQuery("FROM PageCollection as PageCollection WHERE PageCollection.BlogRef.BlogId = :blogId AND lower(PageCollection.Title) = :title", { blogId: javaCast("int", blogId()), title: lCase(cleanTitle) }))) {
			return refuse(out, 409, "name_used", "There's already a collection called '" & cleanTitle & "'.");
		}
		// Not in the top menu: showing it there waits for a person (collectionMenu).
		if (dryRun()) {
			return wouldDo(out, "new collection", "Create the collection '" & cleanTitle & "' (not in the top menu)");
		}
		id = variables.blog.pageCollections.savePageCollection(pageCollectionId = 0, title = cleanTitle, description = cleanDescription, showInMenu = "false");
		out.status = 201;
		out.data = getCollection(id);
		out.target = "collection " & id;
		out.summary = "Created the collection '" & cleanTitle & "'";
		out.undo = { "kind": "collectionCreated", "id": javaCast("int", id) };
		return out;
	}

	public struct function updateCollection(required struct actor, required numeric id, struct changes = {}) output="false" hint="changes: title and/or description. The address stays." {
		var out = answer();
		var row = loadCollection(arguments.id);
		var before = {};
		var title = "";
		var description = "";
		if (not actorMay(arguments.actor, variables.collectionCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change page collections.");
		}
		if (isNull(row)) {
			return refuse(out, 404, "not_found", "There's no such collection.");
		}
		if (not structKeyExists(arguments.changes, "title") and not structKeyExists(arguments.changes, "description")) {
			return refuse(out, 400, "bad_request", "Send title, description or both.");
		}
		before = { "title": toString(row.getTitle() ?: ""), "description": toString(row.getDescription() ?: "") };
		title = structKeyExists(arguments.changes, "title") ? plainText(arguments.changes.title) : before.title;
		description = structKeyExists(arguments.changes, "description") ? plainText(arguments.changes.description) : before.description;
		if (not len(title) or len(title) gt 125) {
			return refuse(out, 400, "bad_request", "A title has up to 125 characters of plain text, and can't be empty.");
		}
		if (len(description) gt 1250) {
			return refuse(out, 400, "bad_request", "A description has up to 1250 characters.");
		}
		if (dryRun()) {
			return wouldDo(out, "collection " & arguments.id, compare(title, before.title) neq 0 ? "Rename the collection '" & before.title & "' to '" & title & "'" : "Change the description of the collection '" & title & "'");
		}
		saveCollectionText(arguments.id, title, description);
		out.data = getCollection(arguments.id);
		out.target = "collection " & arguments.id;
		out.summary = compare(title, before.title) neq 0 ? "Renamed the collection '" & before.title & "' to '" & title & "'" : "Changed the description of the collection '" & title & "'";
		out.undo = { "kind": "collectionChanged", "id": javaCast("int", arguments.id), "title": before.title, "description": before.description };
		return out;
	}

	public struct function addCollectionPages(required struct actor, required numeric id, required array pageIds) output="false" {
		var out = answer();
		var row = loadCollection(arguments.id);
		var before = [];
		var check = {};
		var added = [];
		var pageId = 0;
		if (not actorMay(arguments.actor, variables.collectionCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change page collections.");
		}
		if (isNull(row)) {
			return refuse(out, 404, "not_found", "There's no such collection.");
		}
		check = checkPageIds(arguments.pageIds);
		if (len(check.message)) {
			return refuse(out, check.status, check.code, check.message);
		}
		before = memberIds(arguments.id);
		for (pageId in arguments.pageIds) {
			if (not arrayFind(before, int(pageId))) {
				arrayAppend(added, int(pageId));
			}
		}
		if (dryRun()) {
			return wouldDo(out, "collection " & arguments.id, arrayLen(added) ? "Add " & countWords(arrayLen(added), "page") & " (" & arrayToList(added, ", ") & ") to the collection '" & row.getTitle() & "'" : "Add nothing to the collection '" & row.getTitle() & "': the pages are in it already");
		}
		if (arrayLen(added)) {
			variables.blog.pageCollections.addPagesToPageCollection(arguments.id, arrayToList(added));
		}
		out.data = getCollection(arguments.id);
		out.target = "collection " & arguments.id;
		out.summary = arrayLen(added) ? "Added " & countWords(arrayLen(added), "page") & " to the collection '" & row.getTitle() & "'" : "Added nothing to the collection '" & row.getTitle() & "': the pages were in it already";
		if (arrayLen(added)) {
			out.undo = { "kind": "collectionPages", "id": javaCast("int", arguments.id), "pageIds": before };
		}
		return out;
	}

	public struct function removeCollectionPages(required struct actor, required numeric id, required array pageIds) output="false" {
		var out = answer();
		var row = loadCollection(arguments.id);
		var before = [];
		var after = [];
		var pageId = 0;
		var minimum = 0;
		if (not actorMay(arguments.actor, variables.collectionCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change page collections.");
		}
		if (isNull(row)) {
			return refuse(out, 404, "not_found", "There's no such collection.");
		}
		if (not arrayLen(arguments.pageIds) or arrayLen(arguments.pageIds) gt variables.maxItems) {
			return refuse(out, 400, "bad_request", "Send pages: from 1 to #variables.maxItems# page ids.");
		}
		before = memberIds(arguments.id);
		for (pageId in arguments.pageIds) {
			if (not isValid("integer", pageId) or not arrayFind(before, int(pageId))) {
				return refuse(out, 409, "not_a_member", "Page " & left(toString(pageId), 20) & " isn't in this collection.");
			}
		}
		for (pageId in before) {
			if (not arrayFind(arguments.pageIds, pageId) and not arrayFind(arguments.pageIds, toString(pageId))) {
				arrayAppend(after, pageId);
			}
		}
		// A collection that is shown needs its pages: one that would drop under them would be deleted, and deleting waits for a person.
		minimum = variables.blog.pageCollections.getPageCollectionRequiredMinimum(arguments.id);
		if (arrayLen(before) gte minimum and arrayLen(after) lt minimum) {
			return refuse(out, 409, "too_few_pages", "A collection needs at least #minimum# page#minimum eq 1 ? '' : 's'#, so this would delete it. Ask to delete the collection instead (POST /requests, action deleteCollection).");
		}
		if (dryRun()) {
			return wouldDo(out, "collection " & arguments.id, "Take " & countWords(arrayLen(before) - arrayLen(after), "page") & " out of the collection '" & row.getTitle() & "', leaving " & countWords(arrayLen(after), "page"));
		}
		setMembers(arguments.id, after);
		out.data = getCollection(arguments.id);
		out.target = "collection " & arguments.id;
		out.summary = "Took " & countWords(arrayLen(before) - arrayLen(after), "page") & " out of the collection '" & row.getTitle() & "'";
		out.undo = { "kind": "collectionPages", "id": javaCast("int", arguments.id), "pageIds": before };
		return out;
	}

	public struct function orderCollection(required struct actor, required numeric id, required array pageIds) output="false" hint="pageIds: every page of the collection, in the new order." {
		var out = answer();
		var row = loadCollection(arguments.id);
		var before = [];
		if (not actorMay(arguments.actor, variables.collectionCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change page collections.");
		}
		if (isNull(row)) {
			return refuse(out, 404, "not_found", "There's no such collection.");
		}
		before = memberIds(arguments.id);
		if (not sameIds(arguments.pageIds, before)) {
			return refuse(out, 409, "wrong_list", "Send pages: every page of the collection once, in the new order (#arrayToList(before, ', ')#). A list with pages missing or added is refused.");
		}
		if (dryRun()) {
			return wouldDo(out, "collection " & arguments.id, "Put the pages of the collection '" & row.getTitle() & "' in this order: " & arrayToList(intArray(arguments.pageIds), ", "));
		}
		setMembers(arguments.id, intArray(arguments.pageIds));
		out.data = getCollection(arguments.id);
		out.target = "collection " & arguments.id;
		out.summary = "Put the pages of the collection '" & row.getTitle() & "' in a new order";
		out.undo = { "kind": "collectionPages", "id": javaCast("int", arguments.id), "pageIds": before };
		return out;
	}

	// ********************************************************************************************
	//	The home page
	// ********************************************************************************************

	public struct function getHome(numeric most = 50) output="false" hint="What the home page shows: { pages (put there by a person), posts (the newest blog posts, in order) }." {
		var settings = variables.blog.pageCollections.getHomepageSettings();
		var pages = [];
		var postId = "";
		var post = "";
		var posts = [];
		var row = "";
		for (postId in listToArray(settings.pageIdList ?: "")) {
			post = entityLoadByPK("Post", javaCast("int", val(postId)));
			if (not isNull(post)) {
				arrayAppend(pages, { "id": javaCast("int", post.getPostId()), "title": toString(post.getTitle() ?: "") });
			}
		}
		for (row in newestPosts(arguments.most)) {
			arrayAppend(posts, { "id": javaCast("int", row.id), "title": row.title, "sortDate": application.blog.publicApi.isoDate(row.sortDate, true) });
		}
		return { "pages": pages, "posts": posts, "showsPosts": javaCast("boolean", isBoolean(settings.showBlogPosts ?: true) ? settings.showBlogPosts : true) };
	}

	public struct function orderHome(required struct actor, required array postIds) output="false" hint="postIds: the newest blog posts (as many as are sent, 2 to 50), in the new order. They swap sort dates among themselves." {
		var out = answer();
		var newest = [];
		var currentIds = [];
		var dates = [];
		var before = {};
		var row = "";
		var i = 0;
		var when = "";
		if (not actorMay(arguments.actor, variables.collectionCapability)) {
			return refuse(out, 403, "not_allowed", "The user this token works as may not change the order of the home page.");
		}
		if (arrayLen(arguments.postIds) lt 2 or arrayLen(arguments.postIds) gt variables.maxItems) {
			return refuse(out, 400, "bad_request", "Send posts: the ids of the newest 2 to #variables.maxItems# posts, in the new order.");
		}
		newest = newestPosts(arrayLen(arguments.postIds));
		for (row in newest) {
			arrayAppend(currentIds, row.id);
			arrayAppend(dates, row.sortDate);
			before[row.id] = dateTimeFormat(row.sortDate, "yyyy-mm-dd HH:nn:ss");
		}
		if (not sameIds(arguments.postIds, currentIds)) {
			return refuse(out, 409, "wrong_list", "Send posts: the newest #arrayLen(arguments.postIds)# posts on the home page, each once (#arrayToList(currentIds, ', ')#), in the new order. A list with others in it is refused.");
		}
		// The same dates, newest first, given out in the new order. Two posts with the same date would stay as they were, so each
		// date is kept a second under the one before it.
		for (i = 2; i lte arrayLen(dates); i++) {
			if (dateCompare(dates[i], dates[i - 1]) neq -1) {
				dates[i] = dateAdd("s", -1, dates[i - 1]);
			}
		}
		if (dryRun()) {
			return wouldDo(out, "home page", "Put the newest #arrayLen(arguments.postIds)# posts on the home page in this order: " & arrayToList(intArray(arguments.postIds), ", "));
		}
		transaction {
			for (i = 1; i lte arrayLen(arguments.postIds); i++) {
				ormExecuteQuery("UPDATE Post SET BlogSortDate = :sortDate WHERE PostId = :postId", { sortDate: dates[i], postId: javaCast("int", int(arguments.postIds[i])) });
			}
		}
		variables.blog.flushGalaxieCache("all");
		out.data = getHome(arrayLen(arguments.postIds));
		out.target = "home page";
		out.summary = "Put the newest #arrayLen(arguments.postIds)# posts on the home page in a new order";
		out.undo = { "kind": "homeOrder", "dates": before };
		return out;
	}

	// ********************************************************************************************
	//	Approved changes (Approvals.cfc) and Undo
	// ********************************************************************************************

	public struct function runApproved(required struct actor, required string action, required numeric targetId, struct details = {}) output="false" hint="Does an organizing change a person approved, as that person. { success, message }." {
		var kind = "";
		var row = "";
		var settings = {};
		var pageIds = "";
		try {
			switch (arguments.action) {
				case "deleteCategory":
				case "deleteTag":
					kind = arguments.action eq "deleteCategory" ? "category" : "tag";
					requireCapability(arguments.actor, "EditCategory");
					if (isNull(loadTerm(kind, arguments.targetId))) {
						return { "success": false, "message": "The " & kind & " doesn't exist any more." };
					}
					deleteTerm(kind, arguments.targetId);
					return { "success": true, "message": "Deleted." };
				case "mergeCategories":
				case "mergeTags":
					kind = arguments.action eq "mergeCategories" ? "category" : "tag";
					requireCapability(arguments.actor, "EditCategory");
					if (isNull(loadTerm(kind, arguments.targetId)) or isNull(loadTerm(kind, val(arguments.details.into ?: 0)))) {
						return { "success": false, "message": "One of the two doesn't exist any more." };
					}
					mergeTerm(kind, arguments.targetId, val(arguments.details.into));
					return { "success": true, "message": "Merged." };
				case "deleteCollection":
					requireCapability(arguments.actor, variables.collectionCapability);
					if (isNull(loadCollection(arguments.targetId))) {
						return { "success": false, "message": "The collection doesn't exist any more." };
					}
					removeFromHomeLists("collection", arguments.targetId);
					variables.blog.pageCollections.deletePageCollection(arguments.targetId);
					return { "success": true, "message": "Deleted. Its pages are still there." };
				case "collectionMenu":
					requireCapability(arguments.actor, variables.collectionCapability);
					row = loadCollection(arguments.targetId);
					if (isNull(row)) {
						return { "success": false, "message": "The collection doesn't exist any more." };
					}
					transaction {
						row.setShowInMenu(javaCast("boolean", arguments.details.show ?: false));
						entitySave(row);
					}
					variables.blog.flushGalaxieCache("all");
					return { "success": true, "message": (arguments.details.show ?: false) ? "It's in the top menu (once it has enough pages)." : "It's out of the top menu." };
				case "pinPost":
					requireCapability(arguments.actor, variables.collectionCapability);
					settings = variables.blog.pageCollections.getHomepageSettings();
					pageIds = settings.pageIdList ?: "";
					if (arguments.details.pin ?: false) {
						if (not listFind(pageIds, arguments.targetId)) {
							pageIds = listAppend(pageIds, arguments.targetId);
						}
					} else {
						if (not listFind(pageIds, arguments.targetId)) {
							return { "success": true, "message": "It wasn't on the home page." };
						}
						pageIds = listDeleteAt(pageIds, listFind(pageIds, arguments.targetId));
					}
					if (not variables.blog.pageCollections.saveHomepageSettings(showPages = len(pageIds) gt 0, pageIdList = pageIds,
							showCollections = settings.showCollections ?: false, collectionIdList = settings.collectionIdList ?: "", showBlogPosts = settings.showBlogPosts ?: true)) {
						return { "success": false, "message": "The home page settings couldn't be saved. Open Configure Homepage to check them." };
					}
					return { "success": true, "message": (arguments.details.pin ?: false) ? "It's on the home page." : "It's off the home page." };
			}
		} catch (Galaxie.NotAllowed notAllowed) {
			return { "success": false, "message": "You may not make this change." };
		}
		return { "success": false, "message": "This kind of change isn't supported." };
	}

	public struct function undoChange(required struct actor, required struct undo) output="false" hint="Puts back what a change made with a token changed (the undo it was logged with). { success, message }." {
		var data = arguments.undo;
		var kind = data.kind ?: "";
		var row = "";
		var postId = "";
		var uses = 0;
		var existing = [];
		var pageId = 0;
		switch (kind) {
			case "termCreated":
				if (not actorMay(arguments.actor, "EditCategory")) {
					return { "success": false, "message": "You may not delete " & plural(data.termKind) & "." };
				}
				if (isNull(loadTerm(data.termKind, data.id))) {
					return { "success": true, "message": "It was deleted already." };
				}
				uses = arrayLen(postTermPosts(data.termKind, data.id));
				if (uses) {
					return { "success": false, "message": "It's on " & countWords(uses, "post") & " now. Take it off them first, or delete it in the admin site." };
				}
				deleteTerm(data.termKind, data.id);
				return { "success": true, "message": "The " & data.termKind & " is deleted again." };
			case "termChanged":
				if (not actorMay(arguments.actor, variables.termCapability)) {
					return { "success": false, "message": "You may not change " & plural(data.termKind) & "." };
				}
				if (isNull(loadTerm(data.termKind, data.id))) {
					return { "success": false, "message": "The " & data.termKind & " doesn't exist any more." };
				}
				saveTermText(data.termKind, data.id, data.name, data.description);
				return { "success": true, "message": "Its name and description are back." };
			case "postTerms":
				if (not actorMay(arguments.actor, variables.termCapability)) {
					return { "success": false, "message": "You may not change a post's categories and tags." };
				}
				row = entityLoadByPK("Post", javaCast("int", data.postId));
				if (isNull(row)) {
					return { "success": false, "message": "The post doesn't exist any more." };
				}
				replacePostTerms(data.postId, "category", existingTermIds("category", data.categoryIds));
				replacePostTerms(data.postId, "tag", existingTermIds("tag", data.tagIds));
				variables.blog.flushGalaxieCache(type = "post", postId = data.postId);
				variables.blog.flushGalaxieCache("category");
				return { "success": true, "message": "Its categories and tags are back." };
			case "collectionCreated":
				if (not actorMay(arguments.actor, variables.collectionCapability)) {
					return { "success": false, "message": "You may not delete page collections." };
				}
				if (isNull(loadCollection(data.id))) {
					return { "success": true, "message": "It was deleted already." };
				}
				removeFromHomeLists("collection", data.id);
				variables.blog.pageCollections.deletePageCollection(data.id);
				return { "success": true, "message": "The collection is deleted again. Its pages are still there." };
			case "collectionChanged":
				if (not actorMay(arguments.actor, variables.collectionCapability)) {
					return { "success": false, "message": "You may not change page collections." };
				}
				if (isNull(loadCollection(data.id))) {
					return { "success": false, "message": "The collection doesn't exist any more." };
				}
				saveCollectionText(data.id, data.title, data.description);
				return { "success": true, "message": "Its title and description are back." };
			case "collectionPages":
				if (not actorMay(arguments.actor, variables.collectionCapability)) {
					return { "success": false, "message": "You may not change page collections." };
				}
				if (isNull(loadCollection(data.id))) {
					return { "success": false, "message": "The collection doesn't exist any more." };
				}
				// Pages deleted since are left out.
				for (pageId in data.pageIds) {
					row = entityLoadByPK("Post", javaCast("int", pageId));
					if (not isNull(row) and not (isBoolean(row.getRemove() ?: "") and row.getRemove())) {
						arrayAppend(existing, int(pageId));
					}
				}
				setMembers(data.id, existing);
				return { "success": true, "message": "Its pages are back as they were." };
			case "homeOrder":
				if (not actorMay(arguments.actor, variables.collectionCapability)) {
					return { "success": false, "message": "You may not change the order of the home page." };
				}
				transaction {
					for (postId in data.dates) {
						ormExecuteQuery("UPDATE Post SET BlogSortDate = :sortDate WHERE PostId = :postId",
							{ sortDate: parseDateTime(data.dates[postId]), postId: javaCast("int", val(postId)) });
					}
				}
				variables.blog.flushGalaxieCache("all");
				return { "success": true, "message": "The home page is in its old order." };
		}
		return { "success": false, "message": "This change can't be undone." };
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	private boolean function dryRun() output="false" hint="Whether this request is a dry run (the API's ?dryRun=1): everything is checked, nothing is changed." {
		return structKeyExists(request, "galaxieApiDryRun") and request.galaxieApiDryRun is true;
	}

	private struct function wouldDo(required struct out, required string target, required string summary) output="false" hint="The answer of a dry run that passed every check." {
		arguments.out.status = 200;
		arguments.out.data = { "dryRun": true, "wouldDo": arguments.summary };
		arguments.out.target = arguments.target;
		arguments.out.summary = "Dry run: " & arguments.summary;
		return arguments.out;
	}

	private struct function answer() output="false" {
		return { status: 200, code: "", message: "", data: {}, target: "", summary: "", undo: {} };
	}

	private struct function refuse(required struct out, required numeric status, required string code, required string message) output="false" {
		arguments.out.status = arguments.status;
		arguments.out.code = arguments.code;
		arguments.out.message = arguments.message;
		return arguments.out;
	}

	private string function plainText(any value = "") output="false" hint="Text with no HTML, on one line, trimmed." {
		var text = isSimpleValue(arguments.value) ? toString(arguments.value) : "";
		text = reReplace(text, "<[^>]*>", "", "all");
		text = reReplace(text, "[\r\n\t]+", " ", "all");
		text = reReplace(text, " {2,}", " ", "all");
		return trim(text);
	}

	private string function plural(required string kind) output="false" {
		return arguments.kind eq "category" ? "categories" : arguments.kind & "s";
	}

	private string function countWords(required numeric n, required string noun) output="false" {
		return arguments.n & " " & arguments.noun & (arguments.n eq 1 ? "" : "s");
	}

	private string function entityName(required string kind) output="false" {
		return arguments.kind eq "category" ? "Category" : "Tag";
	}

	private any function loadTerm(required string kind, required numeric id) output="false" {
		var row = entityLoadByPK(entityName(arguments.kind), javaCast("int", arguments.id));
		if (isNull(row) or isNull(row.getBlogRef()) or row.getBlogRef().getBlogId() neq blogId()) {
			return;
		}
		return row;
	}

	private struct function termStruct(required string kind, required any row) output="false" {
		if (arguments.kind eq "category") {
			return { "id": javaCast("int", arguments.row.getCategoryId()), "name": toString(arguments.row.getCategoryName() ?: ""), "alias": toString(arguments.row.getCategoryAlias() ?: ""), "description": toString(arguments.row.getCategoryDesc() ?: "") };
		}
		return { "id": javaCast("int", arguments.row.getTagId()), "name": toString(arguments.row.getTagName() ?: ""), "alias": toString(arguments.row.getTagAlias() ?: ""), "description": toString(arguments.row.getTagDesc() ?: "") };
	}

	private numeric function termByName(required string kind, required string name) output="false" hint="The id of the category or tag with this name (any case), or 0." {
		var field = arguments.kind eq "category" ? "Category" : "Tag";
		var rows = ormExecuteQuery("SELECT t.#field#Id FROM #field# t WHERE t.BlogRef.BlogId = :blogId AND lower(t.#field#Name) = :name", { blogId: javaCast("int", blogId()), name: lCase(arguments.name) });
		return arrayLen(rows) ? val(rows[1]) : 0;
	}

	private string function uniqueTermAlias(required string kind, required string name) output="false" {
		var field = arguments.kind eq "category" ? "Category" : "Tag";
		var base = left(variables.blog.makeAddress(arguments.name), 60);
		var candidate = "";
		var n = 1;
		if (not len(base)) {
			base = arguments.kind;
		}
		candidate = base;
		while (arrayLen(ormExecuteQuery("SELECT t.#field#Id FROM #field# t WHERE t.BlogRef.BlogId = :blogId AND lower(t.#field#Alias) = :alias", { blogId: javaCast("int", blogId()), alias: lCase(candidate) }))) {
			n++;
			candidate = base & "-" & n;
		}
		return candidate;
	}

	private void function saveTermText(required string kind, required numeric id, required string name, required string description) output="false" {
		var row = "";
		transaction {
			row = entityLoadByPK(entityName(arguments.kind), javaCast("int", arguments.id));
			if (arguments.kind eq "category") {
				row.setCategoryName(arguments.name);
				row.setCategoryDesc(arguments.description);
			} else {
				row.setTagName(arguments.name);
				row.setTagDesc(arguments.description);
			}
			entitySave(row);
		}
		variables.blog.flushGalaxieCache("all");
	}

	private string function lookupTable(required string kind) output="false" {
		return arguments.kind eq "category" ? "PostCategoryLookup" : "PostTagLookup";
	}

	private string function lookupColumn(required string kind) output="false" {
		return arguments.kind eq "category" ? "CategoryRef" : "TagRef";
	}

	private string function postTermIds(required numeric postId, required string kind) output="false" hint="The ids of a post's categories or tags, as a list, in the order they were added." {
		var data = queryExecute("SELECT #lookupColumn(arguments.kind)# AS TermId FROM #lookupTable(arguments.kind)# WHERE PostRef = :postId ORDER BY #lookupTable(arguments.kind)#Id",
			{ postId: { value: arguments.postId, cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
		var out = "";
		cfloop(query = "data") {
			if (val(data.TermId) and not listFind(out, data.TermId)) {
				out = listAppend(out, data.TermId);
			}
		}
		return out;
	}

	private array function postTermPosts(required string kind, required numeric termId) output="false" hint="The ids of the posts that have this category or tag." {
		var data = queryExecute("SELECT DISTINCT PostRef FROM #lookupTable(arguments.kind)# WHERE #lookupColumn(arguments.kind)# = :termId",
			{ termId: { value: arguments.termId, cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
		var out = [];
		cfloop(query = "data") {
			arrayAppend(out, val(data.PostRef));
		}
		return out;
	}

	private string function existingTermIds(required string kind, required string ids) output="false" hint="The ids that still exist." {
		var out = "";
		var id = "";
		for (id in listToArray(arguments.ids)) {
			if (not isNull(loadTerm(arguments.kind, val(id)))) {
				out = listAppend(out, val(id));
			}
		}
		return out;
	}

	private void function replacePostTerms(required numeric postId, required string kind, required string ids) output="false" hint="The post's categories (or tags) become exactly these ids." {
		var current = postTermIds(arguments.postId, arguments.kind);
		var id = "";
		transaction {
			for (id in listToArray(current)) {
				if (not listFind(arguments.ids, id)) {
					queryExecute("DELETE FROM #lookupTable(arguments.kind)# WHERE PostRef = :postId AND #lookupColumn(arguments.kind)# = :termId",
						{ postId: { value: arguments.postId, cfsqltype: "cf_sql_integer" }, termId: { value: id, cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
				}
			}
			for (id in listToArray(arguments.ids)) {
				if (not listFind(current, id)) {
					queryExecute("INSERT INTO #lookupTable(arguments.kind)# (PostRef, #lookupColumn(arguments.kind)#, #application.sqlDate#) VALUES (:postId, :termId, :now)",
						{ postId: { value: arguments.postId, cfsqltype: "cf_sql_integer" }, termId: { value: id, cfsqltype: "cf_sql_integer" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } }, { datasource: application.dsn });
				}
			}
		}
	}

	private array function termList(required string kind, required string ids) output="false" {
		var out = [];
		var id = "";
		var row = "";
		for (id in listToArray(arguments.ids)) {
			row = loadTerm(arguments.kind, val(id));
			if (not isNull(row)) {
				arrayAppend(out, termStruct(arguments.kind, row));
			}
		}
		return out;
	}

	private void function deleteTerm(required string kind, required numeric id) output="false" {
		var postIds = postTermPosts(arguments.kind, arguments.id);
		var postId = 0;
		var row = loadTerm(arguments.kind, arguments.id);
		// Deleted with SQL: the entity's BlogRef cascades, so deleting the entity itself would reach the blog. The loaded copy
		// leaves the ORM session first, so nothing writes it back.
		if (not isNull(row)) {
			ormGetSession().evict(row);
		}
		transaction {
			queryExecute("DELETE FROM #lookupTable(arguments.kind)# WHERE #lookupColumn(arguments.kind)# = :termId", { termId: { value: arguments.id, cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
			queryExecute("DELETE FROM #entityName(arguments.kind)# WHERE #entityName(arguments.kind)#Id = :termId", { termId: { value: arguments.id, cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
		}
		for (postId in postIds) {
			variables.blog.flushGalaxieCache(type = "post", postId = postId);
		}
		variables.blog.flushGalaxieCache("all");
	}

	private void function mergeTerm(required string kind, required numeric fromId, required numeric intoId) output="false" hint="Every post of fromId gets intoId (unless it has it), then fromId is deleted." {
		var postId = 0;
		for (postId in postTermPosts(arguments.kind, arguments.fromId)) {
			if (not listFind(postTermIds(postId, arguments.kind), arguments.intoId)) {
				queryExecute("INSERT INTO #lookupTable(arguments.kind)# (PostRef, #lookupColumn(arguments.kind)#, #application.sqlDate#) VALUES (:postId, :termId, :now)",
					{ postId: { value: postId, cfsqltype: "cf_sql_integer" }, termId: { value: arguments.intoId, cfsqltype: "cf_sql_integer" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } }, { datasource: application.dsn });
			}
		}
		deleteTerm(arguments.kind, arguments.fromId);
	}

	private any function loadCollection(required numeric id) output="false" {
		var row = entityLoadByPK("PageCollection", javaCast("int", arguments.id));
		if (isNull(row) or isNull(row.getBlogRef()) or row.getBlogRef().getBlogId() neq blogId()) {
			return;
		}
		return row;
	}

	private struct function collectionStruct(required any row) output="false" {
		var id = arguments.row.getPageCollectionId();
		var pages = [];
		var member = "";
		for (member in variables.blog.pageCollections.getPageCollectionMembers(id)) {
			arrayAppend(pages, { "id": javaCast("int", member.postId), "title": toString(member.title ?: "") });
		}
		return {
			"id": javaCast("int", id),
			"title": toString(arguments.row.getTitle() ?: ""),
			"alias": toString(arguments.row.getCollectionAlias() ?: ""),
			"description": toString(arguments.row.getDescription() ?: ""),
			"inMenu": javaCast("boolean", isBoolean(arguments.row.getShowInMenu() ?: "") and arguments.row.getShowInMenu()),
			"shown": javaCast("boolean", variables.blog.pageCollections.isPageCollectionVisible(id)),
			"pages": pages
		};
	}

	private void function saveCollectionText(required numeric id, required string title, required string description) output="false" {
		var row = "";
		transaction {
			row = entityLoadByPK("PageCollection", javaCast("int", arguments.id));
			row.setTitle(arguments.title);
			row.setDescription(arguments.description);
			entitySave(row);
		}
		variables.blog.flushGalaxieCache("pageCollection");
	}

	private array function memberIds(required numeric id) output="false" {
		var out = [];
		var member = "";
		for (member in variables.blog.pageCollections.getPageCollectionMembers(arguments.id)) {
			arrayAppend(out, int(member.postId));
		}
		return out;
	}

	private void function setMembers(required numeric id, required array pageIds) output="false" hint="The collection's pages become exactly these, in this order. Never dissolves it." {
		var current = memberIds(arguments.id);
		var pageId = 0;
		var toAdd = [];
		transaction {
			for (pageId in current) {
				if (not arrayFind(arguments.pageIds, pageId)) {
					queryExecute("DELETE FROM PageCollectionMemberLookup WHERE PageCollectionRef = :id AND PostRef = :postId",
						{ id: { value: arguments.id, cfsqltype: "cf_sql_integer" }, postId: { value: pageId, cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
				}
			}
		}
		for (pageId in arguments.pageIds) {
			if (not arrayFind(current, pageId)) {
				arrayAppend(toAdd, pageId);
			}
		}
		if (arrayLen(toAdd)) {
			variables.blog.pageCollections.addPagesToPageCollection(arguments.id, arrayToList(toAdd));
		}
		variables.blog.pageCollections.savePageCollectionMemberOrder(arguments.id, arrayToList(arguments.pageIds));
	}

	private struct function checkPageIds(required array pageIds) output="false" hint="{ status, code, message }: every id is a page of this blog that isn't deleted, at most 50." {
		var out = { status: 400, code: "bad_request", message: "" };
		var pageId = "";
		var post = "";
		if (not arrayLen(arguments.pageIds) or arrayLen(arguments.pageIds) gt variables.maxItems) {
			out.message = "Send pages: from 1 to #variables.maxItems# page ids.";
			return out;
		}
		for (pageId in arguments.pageIds) {
			if (not isSimpleValue(pageId) or not reFind("^[0-9]{1,9}$", pageId)) {
				out.message = "Send pages: page ids (numbers).";
				return out;
			}
			post = entityLoadByPK("Post", javaCast("int", pageId));
			if (isNull(post) or post.getBlogRef().getBlogId() neq blogId() or (isBoolean(post.getRemove() ?: "") and post.getRemove())) {
				out.status = 404;
				out.code = "not_found";
				out.message = "There's no page " & pageId & ".";
				return out;
			}
			if (not (isBoolean(post.getIsPage() ?: "") and post.getIsPage())) {
				out.status = 409;
				out.code = "not_a_page";
				out.message = "'" & post.getTitle() & "' is a blog post. Collections hold pages.";
				return out;
			}
		}
		return out;
	}

	private boolean function sameIds(required array sent, required array current) output="false" hint="Each of current once, and nothing else." {
		var seen = {};
		var id = "";
		if (arrayLen(arguments.sent) neq arrayLen(arguments.current)) {
			return false;
		}
		for (id in arguments.sent) {
			if (not isSimpleValue(id) or not reFind("^[0-9]{1,9}$", id) or structKeyExists(seen, int(id)) or not arrayFind(arguments.current, int(id))) {
				return false;
			}
			seen[int(id)] = true;
		}
		return true;
	}

	private array function intArray(required array values) output="false" {
		var out = [];
		var value = "";
		for (value in arguments.values) {
			arrayAppend(out, int(value));
		}
		return out;
	}

	private array function newestPosts(required numeric most) output="false" hint="The newest live blog posts in the home page's order: [{ id, title, sortDate }]." {
		var out = [];
		var row = "";
		var rows = ormExecuteQuery("SELECT p.PostId, p.Title, p.BlogSortDate FROM Post p WHERE p.BlogRef.BlogId = :blogId AND p.Released = :yes AND p.Remove = :no AND p.IsPage = :no ORDER BY p.BlogSortDate DESC, p.DatePosted DESC, p.Title ASC",
			{ blogId: javaCast("int", blogId()), yes: true, no: false }, false, { maxresults: max(1, min(variables.maxItems, int(arguments.most))) });
		for (row in rows) {
			arrayAppend(out, { id: int(row[1]), title: toString(row[2] ?: ""), sortDate: isNull(row[3]) ? now() : row[3] });
		}
		return out;
	}

	private void function removeFromHomeLists(required string kind, required numeric id) output="false" hint="A collection that is deleted comes off Configure Homepage's list too." {
		var settings = variables.blog.pageCollections.getHomepageSettings();
		var ids = settings.collectionIdList ?: "";
		if (arguments.kind neq "collection" or not listFind(ids, arguments.id)) {
			return;
		}
		ids = listDeleteAt(ids, listFind(ids, arguments.id));
		variables.blog.pageCollections.saveHomepageSettings(showPages = settings.showPages ?: false, pageIdList = settings.pageIdList ?: "",
			showCollections = len(ids) gt 0 and (settings.showCollections ?: false), collectionIdList = ids, showBlogPosts = settings.showBlogPosts ?: true);
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}
}
