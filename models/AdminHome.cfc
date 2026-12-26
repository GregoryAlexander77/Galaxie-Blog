component displayName="AdminHome" output="false" hint="The admin home's Up next row (5.0, 2026-10-20): what needs the owner now, most important first. Used by includes/templates/admin/index.cfm; blog.cfc getAdminHome()." {

/*
	2026-11-21: converted from tags to script (no change in what it does).

	Order (owner, 2026-10-20): finish setting up the site, bookings waiting for an OK, comments waiting, the update, new sign-ups
	and form answers, new errors, a recent draft, a post going out soon. New errors jump to the top when the site looks broken
	(one error 20 or more times in the last hour).

	Errors count only new KINDS since the person last opened the Error Log (owner): a message not seen before then. Opening the
	Error Log (window 59) records the time (markErrorsSeen).

	Each suggestion can be hidden with its x until something new happens: hide() keeps the suggestion's signature (its count and
	newest id), and it shows again once the signature changes. Per user, kept as settings in BlogEventSetting (Events.cfc
	getSetting / setSetting, post 0), like the ready-made forms were.
*/

private string function settingKey(required string name) output="false" {
	return arguments.name & ":" & val(session.userId ?: 0);
}

private struct function getHidden() output="false" {
	var raw = "";
	try {
		raw = application.events.getSetting(0, settingKey("upNextHidden"), "{}");
	} catch (any cfcatch) {
		return {};
	}
	if (isJSON(raw)) {
		raw = deserializeJSON(raw);
		if (isStruct(raw)) {
			return raw;
		}
	}
	return {};
}

/*
	Up next refreshes itself (5.0, owner 2026-10-28). The admin home asks once a minute, and when its tab comes back into view, for
	upNextSignature(): a short fingerprint of the Up next cards this person would see now. It is worked out with the same
	getSuggestions() that draws them (with the lists the page last used for them, kept in the session), and kept for a minute per
	person, so open admin tabs cost at most one round of those queries a minute. changed() - called when a comment is added and
	when a new kind of error is logged - forgets every kept fingerprint, so those show at the next check. When the fingerprint
	differs from the page's, the page redraws its Up next row (admin/index.cfm). Ready for more events in later versions.
	2026-11-04 (owner: "when I update the blog, the finish updating card should go away"): whether the database needs updating is
	worked out now, not taken from when the page was drawn; and the page also asks, with fresh, as soon as its last admin window
	closes, so what was just done there (an update, a post, a setting) shows at once instead of within a minute or two.
*/
public string function signatureOf(required array suggestions) output="false" hint="The fingerprint of a list of Up next suggestions." {
	var parts = [];
	var s = {};
	for (s in arguments.suggestions) {
		arrayAppend(parts, (s.kind ?: "") & "|" & (s.label ?: "") & "|" & (s.detail ?: "") & "|" & (s.signature ?: ""));
	}
	return left(hash(arrayToList(parts, chr(10)), "MD5"), 12);
}

private string function goingOutDay(required date postDate, required date blogTime) output="false" hint="today, tomorrow or the weekday a scheduled post goes out, by calendar date in the blog's time zone (dateDiff counted 24 hours, so an evening before a morning post said today, owner 2026-11-18)." {
	var days = dateDiff("d", createDate(year(arguments.blogTime), month(arguments.blogTime), day(arguments.blogTime)), createDate(year(arguments.postDate), month(arguments.postDate), day(arguments.postDate)));
	if (days lte 0) {
		return "today";
	}
	if (days eq 1) {
		return "tomorrow";
	}
	return dateFormat(arguments.postDate, "dddd");
}

private string function shortText(required string text, required numeric maxLength) output="false" hint="Text cut to at most maxLength characters at the end of a word, with an ellipsis when it was cut (an Up next card cut a title mid-word, owner 2026-11-18)." {
	var cut = trim(arguments.text);
	if (len(cut) lte arguments.maxLength) {
		return cut;
	}
	cut = left(cut, arguments.maxLength);
	if (reFind(" [^ ]*$", cut) gt arguments.maxLength / 2) {
		cut = left(cut, reFind(" [^ ]*$", cut) - 1);
	}
	return reReplace(cut, "[ ,.:;!?-]+$", "") & chr(8230);
}

public string function rememberSignature(required array suggestions, required string iconList, required string linkList, required boolean canSetUp, required boolean updateNeeded) output="false" hint="Called by the admin home as it draws Up next: keeps the lists it used and the fingerprint of what it drew, and returns the fingerprint." {
	var sig = signatureOf(arguments.suggestions);
	session.galaxieUpNextArgs = { iconList = arguments.iconList, linkList = arguments.linkList, canSetUp = arguments.canSetUp, updateNeeded = arguments.updateNeeded };
	keepSignature(sig);
	return sig;
}

private void function keepSignature(required string sig) output="false" {
	if (not structKeyExists(application, "galaxieUpNextSignatures")) {
		application.galaxieUpNextSignatures = {};
	}
	application.galaxieUpNextSignatures[settingKey("upNext")] = { sig = arguments.sig, made = now() };
}

public string function upNextSignature(boolean fresh="false" hint="Work it out again now, not the one kept for a minute (an admin window was just closed).") output="false" hint="This person's Up next fingerprint now (kept for a minute), or empty before the admin home has been drawn in this session." {
	var kept = "";
	var args = "";
	var sig = "";
	if (not structKeyExists(session, "galaxieUpNextArgs")) {
		return "";
	}
	if (structKeyExists(application, "galaxieUpNextSignatures") and structKeyExists(application.galaxieUpNextSignatures, settingKey("upNext"))) {
		kept = application.galaxieUpNextSignatures[settingKey("upNext")];
		if (not arguments.fresh and dateDiff("s", kept.made, now()) lt 60) {
			return kept.sig;
		}
	}
	args = session.galaxieUpNextArgs;
	// Update needed: as now (the same test as the admin home's Blog Updates icon), not as when the page was drawn.
	sig = signatureOf(getSuggestions(args.iconList, args.linkList, args.canSetUp,
		args.canSetUp and isDefined("application.dbBlogVersion") and val(application.dbBlogVersion) lt val(application.blog.getVersion())));
	keepSignature(sig);
	return sig;
}

public void function changed() output="false" hint="Something that Up next shows has happened (a comment, a new error): every kept fingerprint is worked out again at the next check." {
	application.galaxieUpNextSignatures = {};
}

public void function hide(required string kind, required string signature) output="false" hint="Hides one suggestion until its signature changes." {
	var hidden = getHidden();
	hidden[left(reReplace(arguments.kind, "[^A-Za-z]", "", "all"), 30)] = left(arguments.signature, 100);
	application.events.setSetting(0, settingKey("upNextHidden"), serializeJSON(hidden));
}

public void function markErrorsSeen() output="false" hint="The Error Log was opened: errors before now are no longer new." {
	try {
		application.events.setSetting(0, settingKey("errorsSeen"), dateTimeFormat(now(), "yyyy-mm-dd HH:nn:ss"));
	} catch (any cfcatch) {
	}
}

/* New and changed bookings (owner, 2026-10-21): a booking that doesn't need the owner's OK never showed on the home, so Up next
also has "See 2 new bookings" and "1 booking changed" (cancelled or moved by the client from their manage link), until the
bookings list or calendar is opened. The owner's own changes aren't counted. */
public void function markBookingsSeen() output="false" hint="The bookings list or calendar was opened: the bookings so far are no longer new." {
	try {
		application.events.setSetting(0, settingKey("bookingsSeen"), dateTimeFormat(now(), "yyyy-mm-dd HH:nn:ss"));
	} catch (any cfcatch) {
	}
}

public void function noteBookingChange(required numeric bookingId, required string kind hint="cancelled or moved") output="false" hint="A client cancelled or moved a booking (ProxyController cancelManagedBooking / rescheduleManagedBooking). The last 15 are kept for the whole blog, as id:kind:time." {
	var changes = [];
	try {
		lock name="galaxieBookingChanges_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="10" {
			changes = listToArray(application.events.getSetting(0, "bookingChanges", ""));
			arrayAppend(changes, int(arguments.bookingId) & ":" & (arguments.kind eq "moved" ? "moved" : "cancelled") & ":" & dateTimeFormat(now(), "yyyymmddHHnnss"));
			while (arrayLen(changes) gt 15) {
				arrayDeleteAt(changes, 1);
			}
			application.events.setSetting(0, "bookingChanges", arrayToList(changes));
		}
	} catch (any cfcatch) {
	}
}

private string function bookingWhen(required string startLocal) output="false" hint="A booking's start (StartLocal, yyyy-mm-dd HH:mm in the blog's time) as Today 1:30 PM, Tomorrow 9:00 AM or Tue Oct 27, 10:00 AM." {
	var start = "";
	var today = dateFormat(application.blog.blogNow(), "yyyy-mm-dd");
	if (not reFind("^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$", arguments.startLocal)) {
		return arguments.startLocal;
	}
	start = createDateTime(left(arguments.startLocal, 4), mid(arguments.startLocal, 6, 2), mid(arguments.startLocal, 9, 2), mid(arguments.startLocal, 12, 2), right(arguments.startLocal, 2), 0);
	if (left(arguments.startLocal, 10) eq today) {
		return "Today " & timeFormat(start, "h:mm tt");
	} else if (left(arguments.startLocal, 10) eq dateFormat(dateAdd("d", 1, today), "yyyy-mm-dd")) {
		return "Tomorrow " & timeFormat(start, "h:mm tt");
	}
	return dateFormat(start, "ddd mmm d") & ", " & timeFormat(start, "h:mm tt");
}

public struct function getComingUp() output="false"
		hint="The admin home's Coming up card (owner, 2026-10-21): the next bookings in the two weeks ahead, soonest first. { show: the blog has booking types, total, items: [{ bookingId, when, name, typeName, location, pending }] } - up to five." {
	var result = { show: false, total: 0, items: [] };
	var blogId = application.BlogDbObj.getBlogId();
	var nowTime = application.blog.blogNow();
	var q = "";
	try {
		q = queryExecute("SELECT COUNT(*) AS N FROM BookingType WHERE BlogRef = :blogId", { blogId = { value = blogId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		if (not val(q.N)) {
			return result;
		}
		result.show = true;
		// StartLocal is text in the blog's time (yyyy-mm-dd HH:mm), so it compares as text.
		q = queryExecute("
			SELECT b.BookingId, b.Name, b.StartLocal, b.Status, t.Name AS TypeName, l.Label AS LocationLabel
			FROM Booking b LEFT JOIN BookingType t ON t.BookingTypeId = b.BookingTypeRef LEFT JOIN LocationOption l ON l.LocationOptionId = b.LocationOptionRef
			WHERE b.BlogRef = :blogId AND b.Status IN ('confirmed', 'pending') AND b.StartLocal >= :fromLocal AND b.StartLocal <= :toLocal
			ORDER BY b.StartLocal",
			{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" },
			  fromLocal = { value = dateTimeFormat(nowTime, "yyyy-mm-dd HH:nn"), cfsqltype = "cf_sql_varchar" },
			  toLocal = { value = dateFormat(dateAdd("d", 14, nowTime), "yyyy-mm-dd") & " 23:59", cfsqltype = "cf_sql_varchar" } }, { datasource = application.dsn });
		result.total = q.recordCount;
		cfloop(query="q", endrow="5") {
			arrayAppend(result.items, { bookingId: q.BookingId, when: bookingWhen(q.StartLocal), name: toString(q.Name), typeName: toString(q.TypeName),
				location: toString(q.LocationLabel), pending: q.Status eq "pending" });
		}
	} catch (any cfcatch) {
	}
	return result;
}

/* Up next order (owner 11-08, built 2026-11-11). The admin home's Up next row has three spots; Blog Options (Admin Home) picks what
goes in each: Create Post, Create Page, Edit Posts (the Posts grid) or a suggestion (getSuggestions, the next one not shown yet).
The owner's order is the default, so most people never need the setting. */
public array function upNextChoices() output="false" hint="What a spot can show: [{ key, label }], in the order the dropdowns list them." {
	return [
		{ key: "addPost", label: "Create Post" },
		{ key: "Posts", label: "Edit Posts" },
		{ key: "CreatePage", label: "Create Page" },
		{ key: "suggestion", label: "Suggestion" }
	];
}

public array function getUpNextOrder() output="false" hint="The three spots, as keys from upNextChoices(). Anything unexpected in the setting gives the default." {
	var defaultOrder = ["addPost", "Posts", "suggestion"];
	var saved = application.events.getSetting(0, "upNextOrder", "");
	var allowed = "addPost,Posts,CreatePage,suggestion";
	var item = "";
	if (listLen(saved) neq 3) {
		return defaultOrder;
	}
	for (item in listToArray(saved)) {
		if (not listFind(allowed, item)) {
			return defaultOrder;
		}
	}
	return listToArray(saved);
}

public void function saveUpNextOrder(required string first, required string second, required string third) output="false" hint="Saves the three spots; anything not a choice is saved as the default for that spot." {
	var allowed = "addPost,Posts,CreatePage,suggestion";
	var order = [
		listFind(allowed, arguments.first) ? arguments.first : "addPost",
		listFind(allowed, arguments.second) ? arguments.second : "Posts",
		listFind(allowed, arguments.third) ? arguments.third : "suggestion"
	];
	application.events.setSetting(0, "upNextOrder", arrayToList(order));
}

public array function getUpNextTiles(required array suggestions hint="getSuggestions(), most important first.", required string iconList hint="The admin home's icons this person may open.") output="false"
		hint="The Up next row for this person: three tiles in the chosen order, each { suggestion } or { key } (an icon on the admin home). A spot that can't be filled as chosen (no suggestion left, a card this person can't use, or a card already showing) gets the first standard card not showing yet, so the row stays full." {
	var tiles = [];
	var shown = "";
	var next = 0;
	var slot = "";
	var i = 0;
	var key = "";
	var suggestedComments = false;
	for (slot in getUpNextOrder()) {
		if (slot eq "suggestion") {
			next = next + 1;
			if (arrayLen(arguments.suggestions) gte next) {
				arrayAppend(tiles, { suggestion: arguments.suggestions[next] });
				if (arguments.suggestions[next].kind eq "comments") {
					suggestedComments = true;
				}
			} else {
				arrayAppend(tiles, { fill: true });
			}
		} else if (listFindNoCase(arguments.iconList, slot) and not listFindNoCase(shown, slot)) {
			arrayAppend(tiles, { key: slot });
			shown = listAppend(shown, slot);
		} else {
			arrayAppend(tiles, { fill: true });
		}
	}
	// The empty spots, in place: the standard cards not showing yet, then Comments (unless a suggestion is already about comments).
	for (i = 1; i <= arrayLen(tiles); i++) {
		if (structKeyExists(tiles[i], "fill")) {
			tiles[i] = {};
			for (key in listToArray("addPost,Posts,CreatePage,Comments")) {
				if (listFindNoCase(arguments.iconList, key) and not listFindNoCase(shown, key) and not (key eq "Comments" and suggestedComments)) {
					tiles[i] = { key: key };
					shown = listAppend(shown, key);
					break;
				}
			}
		}
	}
	return arrayFilter(tiles, function (tile) { return not structIsEmpty(tile); });
}

public array function getSuggestions(required string iconList, required string linkList, required boolean canSetUp, required boolean updateNeeded) output="false"
		hint="What needs this person now, most important first: [{ kind, label, detail, count, link, signature }]. iconList and linkList are the admin home's own lists of what they may open (and how), so nothing is suggested that they can't do." {
	var list = [];
	var hidden = getHidden();
	var blogId = application.BlogDbObj.getBlogId();
	var q = "";
	var setup = "";
	var seen = "";
	var item = {};
	var result = [];
	var broken = false;
	// The admin home's own link for one of its icons (these lists are per request, so they're passed in, not kept).
	var iconNames = arguments.iconList;
	var iconLinks = arguments.linkList;
	var linkOf = function (icon) { var i = listFindNoCase(iconNames, icon); return i ? listGetAt(iconLinks, i) : "##"; };

	// 1. Finish setting up the site
	if (arguments.canSetUp) {
		try {
			setup = application.blog.getSetup();
			/* Not on a blog updated from an older version (2026-10-24, owner): it is already set up, so the card only shows
			there once the owner has started the wizard themselves. */
			if (not setup.isFinished() and (not setup.isUpgradedBlog() or setup.stepsDoneCount())) {
				arrayAppend(list, { kind: "setup", label: "Finish setting up your site",
					detail: setup.stepsDoneCount() ? setup.stepsDoneCount() & " of 6 steps done" : "Your name, look, logo and a few pages",
					count: 0, link: application.baseUrl & "/admin/setup.cfm", signature: "setup" & setup.stepsDoneCount() });
			}
		} catch (any cfcatch) {
		}
	}

	/* 1b. A development site (Blog Settings, Is Production unchecked; 2026-11-18): easy to forget at launch, and the blog stays
	out of the search engines until it's checked. The x hides it on a site that really is for testing. */
	if (listFindNoCase(arguments.iconList, "BlogSettings") and not application.blog.isProductionSite()) {
		arrayAppend(list, { kind: "devSite", label: "This is a development site", detail: "Search engines won't list it. Check Is Production when it goes live",
			count: 0, link: linkOf("BlogSettings"), signature: "devSite" });
	}

	// 2. Bookings waiting for the owner's OK
	if (listFindNoCase(arguments.iconList, "Bookings")) {
		try {
			q = queryExecute("SELECT COUNT(*) AS N, MAX(BookingId) AS Newest FROM Booking WHERE BlogRef = :blogId AND Status = 'pending'",
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
			if (val(q.N)) {
				arrayAppend(list, { kind: "bookings", label: "Confirm " & q.N & (q.N eq 1 ? " booking" : " bookings"), detail: "Waiting for your OK",
					count: val(q.N), link: linkOf("Bookings"), signature: q.N & "-" & q.Newest });
			}
		} catch (any cfcatch) {
		}
	}

	/* 2b. New bookings, and bookings the client cancelled or moved, since the bookings were last opened (owner, 2026-10-21).
	A first look counts the last week. */
	if (listFindNoCase(arguments.iconList, "Bookings")) {
		try {
			seen = application.events.getSetting(0, settingKey("bookingsSeen"), "");
			seen = isDate(seen) ? parseDateTime(seen) : dateAdd("d", -7, now());
			q = queryExecute("SELECT BookingId, Name, StartLocal FROM Booking WHERE BlogRef = :blogId AND Status = 'confirmed' AND Created >= :after ORDER BY BookingId DESC",
				// seen is kept to the second and Created has milliseconds, so new means from the next whole second.
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" }, after = { value = dateAdd("s", 1, seen), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn });
			item = { changed: {}, newest: "" };
			for (local.change in listToArray(application.events.getSetting(0, 'bookingChanges', ''))) {
				if (listLen(local.change, ":") eq 3 and reFind("^\d{14}$", listLast(local.change, ":"))) {
					local.at = listLast(local.change, ":");
					local.at = createDateTime(left(local.at, 4), mid(local.at, 5, 2), mid(local.at, 7, 2), mid(local.at, 9, 2), mid(local.at, 11, 2), right(local.at, 2));
					if (local.at gt seen) {
						item.changed[listFirst(local.change, ":")] = listGetAt(local.change, 2, ":");
						item.newest = local.change;
					}
				}
			}
			local.changedCount = structCount(item.changed);
			if (q.recordCount or local.changedCount) {
				if (q.recordCount) {
					local.label = "See " & q.recordCount & (q.recordCount eq 1 ? " new booking" : " new bookings");
					if (local.changedCount) {
						local.detail = "And " & local.changedCount & " changed by the client";
					} else if (q.recordCount eq 1) {
						local.detail = shortText(q.Name, 30) & ", " & bookingWhen(q.StartLocal);
					} else {
						local.detail = "Since you last looked";
					}
				} else {
					local.label = local.changedCount & (local.changedCount eq 1 ? " booking changed" : " bookings changed");
					local.detail = "Cancelled or moved by the client";
				}
				// Cancelled ones only show in the list's All view.
				arrayAppend(list, { kind: "newBookings", label: local.label, detail: local.detail, count: q.recordCount + local.changedCount,
					link: "javascript:createAdminInterfaceWindow(94, '" & (local.changedCount ? "all" : "upcoming") & "');",
					signature: val(q.BookingId) & "-" & local.changedCount & "-" & hash(item.newest, "MD5") });
			}
		} catch (any cfcatch) {
		}
	}

	// 2c. Paid shop orders waiting to be shipped (2026-10-21).
	if (listFindNoCase(arguments.iconList, "Orders")) {
		try {
			local.toShip = application.shop.getAdminCounts().toShip;
			if (local.toShip) {
				arrayAppend(list, { kind: "shipOrders", label: "Ship " & local.toShip & (local.toShip eq 1 ? " order" : " orders"), detail: "Paid and waiting to be shipped",
					count: local.toShip, link: "javascript:createAdminInterfaceWindow(113, 'toShip');", signature: "ship" & local.toShip });
			}
		} catch (any cfcatch) {
		}
	}

	// 3. Comments waiting
	if (listFindNoCase(arguments.iconList, "Comments")) {
		try {
			q = queryExecute("SELECT COUNT(*) AS N, MAX(CommentId) AS Newest FROM #application.sqlComment# WHERE BlogRef = :blogId AND Approved = #application.sqlFalse# AND (Remove = #application.sqlFalse# OR Remove IS NULL) AND (Spam = #application.sqlFalse# OR Spam IS NULL)",
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
			if (val(q.N)) {
				arrayAppend(list, { kind: "comments", label: "Approve " & q.N & (q.N eq 1 ? " comment" : " comments"), detail: "Readers are waiting",
					count: val(q.N), link: linkOf("Comments"), signature: q.N & "-" & q.Newest });
			}
		} catch (any cfcatch) {
		}
	}

	// 4. The update
	if (arguments.updateNeeded and listFindNoCase(arguments.iconList, "BlogUpdate")) {
		arrayAppend(list, { kind: "update", label: "Update to " & application.blog.getVersion(), detail: "Finish installing the new version",
			count: 0, link: linkOf("BlogUpdate"), signature: "update" & application.blog.getVersion() });
	}

	/* 5. New sign-ups and form answers (this week). From one form, the tile opens that form's answers (window 85, owner
	10-20); from several, the Forms list, which shows each form's count. */
	if (listFindNoCase(arguments.iconList, "Forms")) {
		try {
			q = queryExecute("
				SELECT f.WebFormId, f.Title, COUNT(*) AS N, MAX(s.WebFormSubmissionId) AS Newest
				FROM WebFormSubmission s JOIN WebForm f ON f.WebFormId = s.WebFormRef
				WHERE f.BlogRef = :blogId AND s.Created >= :weekAgo
				GROUP BY f.WebFormId, f.Title
				ORDER BY COUNT(*) DESC",
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" }, weekAgo = { value = dateAdd("d", -7, now()), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn });
			if (q.recordCount) {
				item = { total: 0, newest: 0 };
				cfloop(query="q") {
					item.total = item.total + val(q.N);
					item.newest = max(item.newest, val(q.Newest));
				}
				arrayAppend(list, { kind: "signups", label: item.total eq 1 ? "One new contact" : item.total & " new contacts",
					detail: q.recordCount eq 1 ? shortText(q.Title, 50) & ", this week" : "In " & q.recordCount & " forms, this week",
					count: item.total, link: q.recordCount eq 1 ? "javascript:createAdminInterfaceWindow(85, " & q.WebFormId & ");" : linkOf("Forms"),
					signature: item.total & "-" & item.newest });
			}
		} catch (any cfcatch) {
		}
	}

	// 6. New kinds of errors since the Error Log was last opened; at the top when one error keeps happening.
	if (listFindNoCase(arguments.iconList, "ErrorLog")) {
		try {
			seen = application.events.getSetting(0, settingKey("errorsSeen"), "");
			seen = isDate(seen) ? parseDateTime(seen) : dateAdd("d", -1, now());
			q = queryExecute("
				SELECT COUNT(DISTINCT e.ErrorMessage) AS N, MAX(e.ErrorLogId) AS Newest FROM ErrorLog e
				WHERE e.#application.sqlDate# > :seen AND (e.Resolved = #application.sqlFalse# OR e.Resolved IS NULL)
				AND NOT EXISTS (SELECT 1 FROM ErrorLog o WHERE o.ErrorMessage = e.ErrorMessage AND o.#application.sqlDate# <= :seen AND o.#application.sqlDate# > :since)",
				{ seen = { value = seen, cfsqltype = "cf_sql_timestamp" }, since = { value = dateAdd("d", -90, seen), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn });
			broken = queryExecute("SELECT COUNT(*) AS N FROM ErrorLog WHERE #application.sqlDate# > :hourAgo GROUP BY ErrorMessage HAVING COUNT(*) >= 20",
				{ hourAgo = { value = dateAdd("h", -1, now()), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn }).recordCount gt 0;
			if (val(q.N) or broken) {
				item = { kind: "errors", label: broken ? "Your site may have a problem" : "Check " & q.N & (q.N eq 1 ? " new error" : " new kinds of errors"),
					detail: broken ? "The same error many times in the last hour" : "Since you last looked", count: val(q.N), link: linkOf("ErrorLog"), signature: q.N & "-" & q.Newest & (broken ? "-broken" : "") };
				arrayAppend(list, item);
			}
		} catch (any cfcatch) {
		}
	}

	// 7. A recent draft, and 8. a post going out soon
	/* Post dates are in the blog's time zone, so they are compared with the blog's clock, not the server's (a server on UTC
	made a scheduled post look overdue, so it showed as "Finish your draft"). */
	var blogTime = application.blog.blogNow();
	if (listFindNoCase(arguments.iconList, "Posts")) {
		try {
			// An Author's own drafts only (2026-12-16).
			var ownOnly = application.blog.users.sessionPostRights().ownOnly;
			q = queryExecute("
				SELECT PostId, Title, DatePosted, #application.sqlDate# FROM Post
				WHERE " & (ownOnly ? "UserRef = " & val(session.userId ?: 0) & " AND " : "") & "BlogRef = :blogId AND (Released = #application.sqlFalse# OR Released IS NULL) AND (Remove = #application.sqlFalse# OR Remove IS NULL) AND #application.sqlDate# >= :monthAgo
				ORDER BY #application.sqlDate# DESC",
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" }, monthAgo = { value = dateAdd("d", -30, blogTime), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn });
			cfloop(query="q") {
				if (isDate(q.DatePosted) and q.DatePosted gt blogTime) {
					if (dateDiff("h", blogTime, q.DatePosted) lte 72 and not arrayLen(arrayFilter(list, function (x) { return x.kind eq "scheduled"; }))) {
						arrayAppend(list, { kind: "scheduled", label: "Going out " & goingOutDay(q.DatePosted, blogTime), detail: shortText(q.Title, 60),
							count: 0, link: "javascript:createAdminInterfaceWindow(6," & q.PostId & ");", signature: q.PostId & "-" & dateTimeFormat(q.DatePosted, "yyyymmddHHnn") });
					}
				} else if (not arrayLen(arrayFilter(list, function (x) { return x.kind eq "draft"; }))) {
					arrayAppend(list, { kind: "draft", label: "Finish your draft", detail: shortText(q.Title, 60),
						count: 0, link: "javascript:createAdminInterfaceWindow(6," & q.PostId & ");", signature: "draft" & q.PostId });
				}
			}
		} catch (any cfcatch) {
		}
	}

	// In the owner's order; an error that keeps happening first.
	arraySort(list, function (a, b) {
		var order = "setup,devSite,bookings,newBookings,shipOrders,comments,update,signups,errors,draft,scheduled";
		var rankA = (a.kind eq "errors" and a.signature contains "broken") ? 0 : listFind(order, a.kind);
		var rankB = (b.kind eq "errors" and b.signature contains "broken") ? 0 : listFind(order, b.kind);
		return rankA lt rankB ? -1 : (rankA gt rankB ? 1 : 0);
	});

	// Without the ones hidden until something new happens.
	for (item in list) {
		if (not (structKeyExists(hidden, item.kind) and hidden[item.kind] eq item.signature)) {
			arrayAppend(result, item);
		}
	}
	return result;
}


/*//*****************************************************************************************************
		Traffic (owner, 2026-10-20): the four cards on the admin home
//******************************************************************************************************/

public struct function getTraffic() output="false"
		hint="The admin home's traffic cards, from the visitor log: people (not bots) this week and last week, a 30-day line, the bots this week, the five most-read posts this week, where people came from this week, and who is reading now (the last 15 minutes). Times are the blog's (VisitorLog.Date is blogNow()).
		2026-10-30 (GA stalls): the counts are kept for 15 minutes and worked out again in the background, one at a time, while the last ones are shown, so reloading the admin home never waits on them or starts the same big queries twice (they asked SQL Server for query memory that the public pages then waited on). Reading now is kept for a minute on its own." {
	var cacheKey = "galaxieAdminTraffic" & application.BlogDbObj.getBlogId();
	var result = {};
	var reading = {};
	if (not structKeyExists(application, cacheKey)) {
		// Nothing kept yet (after a restart): the first request works it out, and anyone else waits for it rather than starting their own.
		lock name="#cacheKey#_build" type="exclusive" timeout="60" throwontimeout="false" {
			if (not structKeyExists(application, cacheKey)) {
				application[cacheKey] = { made = now(), data = buildTraffic() };
			}
		}
	} else if (dateDiff("n", application[cacheKey].made, now()) gte 15 and dateDiff("n", application[cacheKey].refreshStarted ?: createDate(2000, 1, 1), now()) gte 5) {
		application[cacheKey].refreshStarted = now();
		thread action="run" name="galaxieAdminTraffic_#createUUID()#" cacheKey="#cacheKey#" {
			lock name="#attributes.cacheKey#_build" type="exclusive" timeout="1" throwontimeout="false" {
				try {
					application[attributes.cacheKey] = { made = now(), data = buildTraffic() };
				} catch (any cfcatch) {
					cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Admin traffic cards could not be worked out: #cfcatch.message#");
				}
			}
		}
	}
	if (structKeyExists(application, cacheKey)) {
		result = structCopy(application[cacheKey].data);
		// How old the counts are, for the admin home's "updated" line.
		result[ "countsAgeMinutes" ] = max(0, dateDiff("n", application[cacheKey].made, now()));
	} else {
		result = { "peopleThisWeek": 0, "peopleLastWeek": 0, "botsThisWeek": 0, "days": [], "topPosts": [], "sources": { "search": 0, "social": 0, "sites": 0, "direct": 0 } };
	}
	reading = getReadingNow();
	result[ "nowCount" ] = reading.nowCount;
	result[ "now" ] = reading.now;
	return result;
}

public struct function getReadingNow() output="false"
		hint="Reading now on the admin home: people in the last 15 minutes, each with the newest page they opened (at most 8 listed). Kept for a minute." {
	var cacheKey = "galaxieAdminReadingNow" & application.BlogDbObj.getBlogId();
	var nowTime = application.blog.blogNow();
	var result = { "nowCount": 0, "now": [] };
	var seen = {};
	var q = "";
	if (structKeyExists(application, cacheKey) and dateDiff("s", application[cacheKey].made, now()) lt 60) {
		return application[cacheKey].data;
	}
	q = queryExecute("
		SELECT v.AnonymousUserRef, v.#application.sqlDate#, p.Title, v.VisitingHomePage
		FROM VisitorLog v LEFT JOIN Post p ON p.PostId = v.PostRef LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
		WHERE v.#application.sqlDate# >= :since AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)
		ORDER BY v.#application.sqlDate# DESC",
		{ since = { value = dateAdd("n", -15, nowTime), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn, maxrows = 200 });
	cfloop(query="q") {
		if (not structKeyExists(seen, q.AnonymousUserRef)) {
			seen[q.AnonymousUserRef] = true;
			if (arrayLen(result.now) lt 8) {
				arrayAppend(result.now, { "page": len(toString(q.Title)) ? toString(q.Title) : "The home page", "minutesAgo": max(0, dateDiff("n", q.Date, nowTime)) });
			}
		}
	}
	result.nowCount = structCount(seen);
	application[cacheKey] = { made = now(), data = result };
	return result;
}

private struct function buildTraffic() output="false"
		hint="Works out getTraffic's counts (all but Reading now) from the visitor log. Not kept here: getTraffic keeps them." {
	var nowTime = application.blog.blogNow();
	var result = {};
	var q = "";
	var days = {};
	var day = "";
	var i = 0;
	var sources = { "search": 0, "social": 0, "sites": 0, "direct": 0 };
	var weekAgo = dateAdd("d", -7, nowTime);
	var people = "(a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)";
	result = { "peopleThisWeek": 0, "peopleLastWeek": 0, "botsThisWeek": 0, "days": [], "topPosts": [], "sources": sources };

	// This week and last week: each visitor counted once.
	var weekSql = "
		SELECT
			COUNT(DISTINCT CASE WHEN v.#application.sqlDate# >= :weekAgo AND #people# THEN v.AnonymousUserRef END) AS PeopleThisWeek,
			COUNT(DISTINCT CASE WHEN v.#application.sqlDate# < :weekAgo AND #people# THEN v.AnonymousUserRef END) AS PeopleLastWeek,
			COUNT(DISTINCT CASE WHEN v.#application.sqlDate# >= :weekAgo AND a.IsBot = #application.sqlTrue# THEN v.AnonymousUserRef END) AS BotsThisWeek
		FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
		WHERE v.#application.sqlDate# >= :twoWeeksAgo";
	if ((application.databaseType ?: "") eq "apacheDerby") {
		// Apache Derby allows one COUNT(DISTINCT) in a query (2026-12-21): three one-row queries, joined.
		var weekFrom = "FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef WHERE v.#application.sqlDate# >= :twoWeeksAgo";
		weekSql = "SELECT x.PeopleThisWeek, y.PeopleLastWeek, z.BotsThisWeek FROM
			(SELECT COUNT(DISTINCT CASE WHEN v.#application.sqlDate# >= :weekAgo AND #people# THEN v.AnonymousUserRef END) AS PeopleThisWeek #weekFrom#) x,
			(SELECT COUNT(DISTINCT CASE WHEN v.#application.sqlDate# < :weekAgo AND #people# THEN v.AnonymousUserRef END) AS PeopleLastWeek #weekFrom#) y,
			(SELECT COUNT(DISTINCT CASE WHEN v.#application.sqlDate# >= :weekAgo AND a.IsBot = #application.sqlTrue# THEN v.AnonymousUserRef END) AS BotsThisWeek #weekFrom#) z";
	}
	q = queryExecute(weekSql,
		{ weekAgo = { value = weekAgo, cfsqltype = "cf_sql_timestamp" }, twoWeeksAgo = { value = dateAdd("d", -14, nowTime), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn });
	result.peopleThisWeek = val(q.PeopleThisWeek);
	result.peopleLastWeek = val(q.PeopleLastWeek);
	result.botsThisWeek = val(q.BotsThisWeek);

	// The last 30 days, a point a day (days with no visits are 0).
	q = queryExecute("
		SELECT #application.sqlDayStart#v.#application.sqlDate##application.sqlDayEnd# AS VisitDay, COUNT(DISTINCT v.AnonymousUserRef) AS People
		FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
		WHERE v.#application.sqlDate# >= :since AND #people#
		GROUP BY #application.sqlDayStart#v.#application.sqlDate##application.sqlDayEnd#",
		{ since = { value = dateAdd("d", -29, dateFormat(nowTime, "yyyy-mm-dd")), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn });
	cfloop(query="q") {
		days[dateFormat(q.VisitDay, "yyyy-mm-dd")] = val(q.People);
	}
	for (i = 29; i >= 0; i--) {
		day = dateFormat(dateAdd("d", -i, nowTime), "yyyy-mm-dd");
		arrayAppend(result.days, { "day": day, "people": days[day] ?: 0 });
	}

	// (The Most read window, getMostRead below, lists them all.) The five most-read posts this week (people only). Counted by post id, and the titles joined after (2026-10-30): grouping on the title asked SQL Server for far more query memory.
	q = queryExecute("
		SELECT p.PostId, p.Title, g.ReadCount
		FROM (SELECT v.PostRef, COUNT(*) AS ReadCount
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE v.#application.sqlDate# >= :weekAgo AND v.PostRef IS NOT NULL AND #people#
			GROUP BY v.PostRef) g
		JOIN Post p ON p.PostId = g.PostRef
		ORDER BY g.ReadCount DESC",
		{ weekAgo = { value = weekAgo, cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn, maxrows = 5 });
	cfloop(query="q") {
		arrayAppend(result.topPosts, { "postId": q.PostId, "title": toString(q.Title), "reads": val(q.ReadCount) });
	}

	/* Where people came from this week: search engines, social media, other sites, or straight in (no referrer, and never from another
	site that week; going from page to page on this blog doesn't count, 2026-11-11).
	The same count as the Traffic Sources window's last 7 days (2026-10-25: each person once per type; it was once per referrer address). */
	q = getTrafficSources(days = 7).types;
	sources = { "search": q["Search"], "social": q["Social"], "sites": q["Other site"], "direct": q["Straight in"] };
	result.sources = sources;
	// The top countries this week (2026-12-16), while the Visitor locations plugin is on.
	result[ "countries" ] = [];
	try {
		if (application.blog.plugins.hasGeo()) {
			result[ "countries" ] = application.blog.visitors.getTopCountries(sinceDays = 7, max = 3);
			result[ "geoCredit" ] = application.blog.plugins.geoCredit();
		}
	} catch (any countryError) {}
	return result;
}

/*//*****************************************************************************************************
		Traffic Sources (owner, 2026-10-25): the sites people came from, for the Traffic Sources window (117) and the visitor detail window
//******************************************************************************************************/

public string function sourceHost(required referrer) output="false"
		hint="The referring site's name from a referrer address (https://www.google.com/search?q=x is google.com). Empty for a direct visit or a page on this blog." {
	var ownHost = reReplace(lCase(cgi.server_name), "^www\.", "");
	var host = lCase(reReplace(reReplace(toString(arguments.referrer ?: ""), "^[a-z]+://", ""), "[/:?##].*$", ""));
	host = reReplace(host, "^www\.", "");
	if (not len(host) or host eq ownHost or right(host, len(ownHost) + 1) eq "." & ownHost or host eq "localhost" or host eq "127.0.0.1") {
		return "";
	}
	return host;
}

public boolean function isOwnReferrer(required referrer) output="false"
		hint="True when the referrer is a page on this blog: the reader went from one page to another, which isn't where they came from (2026-11-11)." {
	return len(trim(toString(arguments.referrer ?: ""))) gt 0 and not len(sourceHost(arguments.referrer));
}

public string function sourceType(required string host) output="false"
		hint="Search, Social, Other site, or Straight in (no site) for a sourceHost name. The admin home's Where they came from card counts the same way." {
	if (not len(arguments.host)) {
		return "Straight in";
	} else if (reFind("(^|\.)(google|bing|duckduckgo|yahoo|baidu|yandex|ecosia|startpage|brave|qwant|kagi)\.", arguments.host)) {
		return "Search";
	} else if (reFind("(^|\.)(facebook|fb|t\.co|twitter|x\.com|linkedin|lnkd|reddit|instagram|pinterest|youtube|mastodon|threads|bsky)", arguments.host)) {
		return "Social";
	}
	return "Other site";
}

public struct function getTrafficSources(numeric days="30", numeric anonymousUserId="0", any fromDate="" hint="With toDate: from this time up to (not including) toDate, not kept (the Statistics daily summary, 2026-12-17).", any toDate="", boolean withTopPost="true" hint="false leaves out the post each site sent people to most (a second query).") output="false"
		hint="The sites people came from, one row per site: its type, people (each visitor once), visits, first and last seen, the post it sent people to most, and its newest full address. Bots are left out. With an anonymousUserId it is that one visitor (bot or not, every day kept in the log). days 0 is everything still in the log. Returns { rows, types, days }, types being the people per type. Kept for five minutes (not the one-visitor version)." {
	var nowTime = application.blog.blogNow();
	// One visitor, or one day for the Statistics summary: worked out each time, never kept.
	var oneVisitor = arguments.anonymousUserId gt 0 or (isDate(arguments.fromDate) and isDate(arguments.toDate));
	var cacheKey = "galaxieTrafficSources" & application.BlogDbObj.getBlogId() & "_" & int(arguments.days);
	var where = "v.#application.sqlDate# >= :since AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)";
	var params = { since = { value = arguments.days gt 0 ? dateAdd("d", -int(arguments.days), nowTime) : createDate(1990, 1, 1), cfsqltype = "cf_sql_timestamp" } };
	var sites = {};
	var typePeople = { "Search": {}, "Social": {}, "Other site": {}, "Straight in": {} };
	var types = {};
	var rows = [];
	var site = {};
	var result = {};
	var host = "";
	var key = "";
	var post = "";
	var q = "";
	/* Straight in (2026-11-11, owner 11-10): a person counts as straight in only when none of their visits in the period came from
	another site. A reader who came from Google and then opened a second post was counted under Search and Straight in, because
	the second visit's referrer was this blog. Visits from this blog's own pages are now left out altogether. */
	var outsidePeople = {};
	var directPeople = {};
	var person = "";
	var direct = {};
	if (not oneVisitor and structKeyExists(application, cacheKey) and dateDiff("n", application[cacheKey].made, now()) lt 5) {
		return application[cacheKey].data;
	}
	if (isDate(arguments.fromDate) and isDate(arguments.toDate)) {
		where = "v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)";
		params = { since = { value = arguments.fromDate, cfsqltype = "cf_sql_timestamp" }, until = { value = arguments.toDate, cfsqltype = "cf_sql_timestamp" } };
	} else if (oneVisitor) {
		where = "v.AnonymousUserRef = :visitor";
		params = { visitor = { value = int(arguments.anonymousUserId), cfsqltype = "cf_sql_integer" } };
	}

	// Each address and visitor once, with their visits. The address becomes its site here, since the database keeps whole addresses.
	// 2026-10-30: grouped by the referrer's id and the address joined after; grouping on the 500-character address asked SQL Server for far more query memory.
	q = queryExecute("
		SELECT h.HttpReferrer AS Referrer, g.Visitor, g.Visits, g.FirstVisit, g.LastVisit
		FROM (SELECT v.HttpReferrerRef, v.AnonymousUserRef AS Visitor, COUNT(*) AS Visits, MIN(v.#application.sqlDate#) AS FirstVisit, MAX(v.#application.sqlDate#) AS LastVisit
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE #where#
			GROUP BY v.HttpReferrerRef, v.AnonymousUserRef) g
		LEFT JOIN HttpReferrer h ON h.HttpReferrerId = g.HttpReferrerRef", params, { datasource = application.dsn });
	cfloop(query="q") {
		if (isOwnReferrer(q.Referrer)) {
			continue;
		}
		host = sourceHost(q.Referrer);
		key = len(host) ? host : "(straight in)";
		if (len(host)) {
			outsidePeople[toString(q.Visitor)] = true;
		} else {
			// Kept per person, so the straight in row can drop the people who also came from another site.
			person = toString(q.Visitor);
			if (not structKeyExists(directPeople, person)) {
				directPeople[person] = { visits: 0, first: q.FirstVisit, last: q.LastVisit };
			}
			directPeople[person].visits = directPeople[person].visits + val(q.Visits);
			if (dateCompare(q.FirstVisit, directPeople[person].first) lt 0) {
				directPeople[person].first = q.FirstVisit;
			}
			if (dateCompare(q.LastVisit, directPeople[person].last) gt 0) {
				directPeople[person].last = q.LastVisit;
			}
			continue;
		}
		if (not structKeyExists(sites, key)) {
			sites[key] = { "site": host, "type": sourceType(host), "people": {}, "visits": 0, "first": q.FirstVisit, "last": q.LastVisit, "address": "", "posts": {} };
		}
		site = sites[key];
		site.visits = site.visits + val(q.Visits);
		site.people[toString(q.Visitor)] = true;
		typePeople[site.type][toString(q.Visitor)] = true;
		if (dateCompare(q.FirstVisit, site.first) lt 0) {
			site.first = q.FirstVisit;
		}
		if (dateCompare(q.LastVisit, site.last) gte 0) {
			site.last = q.LastVisit;
			if (len(host)) {
				site.address = toString(q.Referrer);
			}
		}
	}
	// The straight in row: only the people who never came from another site in the period.
	for (person in directPeople) {
		if (not structKeyExists(outsidePeople, person)) {
			direct = directPeople[person];
			if (not structKeyExists(sites, "(straight in)")) {
				sites["(straight in)"] = { "site": "", "type": "Straight in", "people": {}, "visits": 0, "first": direct.first, "last": direct.last, "address": "", "posts": {} };
			}
			site = sites["(straight in)"];
			site.visits = site.visits + direct.visits;
			site.people[person] = true;
			typePeople["Straight in"][person] = true;
			if (dateCompare(direct.first, site.first) lt 0) {
				site.first = direct.first;
			}
			if (dateCompare(direct.last, site.last) gt 0) {
				site.last = direct.last;
			}
		}
	}

	// Where each site sent people: the post (or the home page) it sent them to most.
	q = not arguments.withTopPost ? queryNew("Referrer,Title,Visits") : queryExecute("
		SELECT h.HttpReferrer AS Referrer, p.Title, g.Visits
		FROM (SELECT v.HttpReferrerRef, v.PostRef, COUNT(*) AS Visits
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE #where#
			GROUP BY v.HttpReferrerRef, v.PostRef) g
		LEFT JOIN HttpReferrer h ON h.HttpReferrerId = g.HttpReferrerRef LEFT JOIN Post p ON p.PostId = g.PostRef", params, { datasource = application.dsn });
	cfloop(query="q") {
		if (isOwnReferrer(q.Referrer)) {
			continue;
		}
		host = sourceHost(q.Referrer);
		key = len(host) ? host : "(straight in)";
		if (structKeyExists(sites, key)) {
			post = len(toString(q.Title)) ? toString(q.Title) : "The home page";
			sites[key].posts[post] = (sites[key].posts[post] ?: 0) + val(q.Visits);
		}
	}

	for (key in sites) {
		site = sites[key];
		post = "";
		for (host in site.posts) {
			if (not len(post) or site.posts[host] gt site.posts[post]) {
				post = host;
			}
		}
		// Quoted keys keep their case on Adobe ColdFusion; dates as yyyy-mm-dd so they sort.
		arrayAppend(rows, {
			"site": site.site,
			"type": site.type,
			"people": structCount(site.people),
			"visits": site.visits,
			"first": dateFormat(site.first, "yyyy-mm-dd"),
			"last": dateFormat(site.last, "yyyy-mm-dd"),
			"topPost": post,
			"address": site.address
		});
	}
	arraySort(rows, function (a, b) { return b.people neq a.people ? b.people - a.people : b.visits - a.visits; });
	for (key in typePeople) {
		types[key] = structCount(typePeople[key]);
	}

	result = { "rows": rows, "types": types, "days": int(arguments.days) };
	if (not oneVisitor) {
		application[cacheKey] = { made = now(), data = result };
	}
	return result;
}

public array function getMostRead() output="false"
		hint="The Most read window (11-07, owner: the admin home's Most read card opens it): every post read in the last 7 days, most read first, with its reads in the last 7 and 30 days. People only, counted as the card counts them. [{ postId, title, isPage, week, month }]." {
	var nowTime = application.blog.blogNow();
	var result = [];
	var q = queryExecute("
		SELECT p.PostId, p.Title, p.IsPage, g.WeekCount, g.MonthCount
		FROM (SELECT v.PostRef,
				SUM(CASE WHEN v.#application.sqlDate# >= :weekAgo THEN 1 ELSE 0 END) AS WeekCount,
				COUNT(*) AS MonthCount
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE v.#application.sqlDate# >= :monthAgo AND v.PostRef IS NOT NULL AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)
			GROUP BY v.PostRef) g
		JOIN Post p ON p.PostId = g.PostRef
		WHERE g.WeekCount > 0
		ORDER BY g.WeekCount DESC, g.MonthCount DESC",
		{ weekAgo = { value = dateAdd("d", -7, nowTime), cfsqltype = "cf_sql_timestamp" }, monthAgo = { value = dateAdd("d", -30, nowTime), cfsqltype = "cf_sql_timestamp" } },
		{ datasource = application.dsn, maxrows = 500 });
	cfloop(query="q") {
		arrayAppend(result, { "postId": q.PostId, "title": toString(q.Title), "isPage": q.IsPage eq 1, "week": val(q.WeekCount), "month": val(q.MonthCount) });
	}
	return result;
}

}
