component displayName="AdminSearch" output="false" hint="The admin home's search box (owner, 2026-12-11): finds posts, pages, page collections, comments, categories, tags, pictures, admin users, members, IP addresses, products, orders, bookings, form entries and single settings. Called by api/Search.cfc adminSearch(). The screens themselves are found in the browser, from the icons on the admin home." {

/*
	Each kind is only searched when the person may open its screen: the same capabilities the admin home checks before it shows
	that screen's icon (includes/templates/admin/index.cfm). A result says which group it belongs to, what to show, and which
	admin window opens it (createAdminInterfaceWindow(win, a1, a2)), or an address to open in a new tab.

	group is "NN|Name": NN keeps the groups in this order in the list (the browser sorts groups by this value), Name is the label.
*/

variables.perGroup = 5;

public array function search(required string term, string capabilities = "", string roles = "") output="false" {
	var results = [];
	var text = left(trim(reReplace(arguments.term, "[[:cntrl:]]", " ", "all")), 100);
	if (len(text) lt 2) {
		return results;
	}
	var caps = arguments.capabilities;
	var can = function(required string list) {
		for (var c in listToArray(list)) {
			if (listFindNoCase(caps, c)) { return true; }
		}
		return false;
	};
	var like = { value = "%" & likeEscape(text) & "%", cfsqltype = "cf_sql_varchar" };
	var blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" };
	var number = reFind("^[0-9]{1,9}$", text) ? val(text) : 0;
	// A kind is searched when the window its results open does, by the same rules (Users.cfc adminWindowCapabilities, 2026-12-16).
	var users = application.blog.users;
	var ownOnly = users.sessionPostRights().ownOnly;
	var kept = [];
	var item = {};

	if (users.windowOpens(38)) {
		results = tryAdd(results, function() { return findSettings(text); });
		results = tryAdd(results, function() { return findIntegrations(text); });
	}
	if (users.windowOpens(6)) {
		results = tryAdd(results, function() { return findPosts(like, blogId, false, ownOnly); });
		results = tryAdd(results, function() { return findPosts(like, blogId, true, ownOnly); });
	}
	if (users.windowOpens(72)) {
		results = tryAdd(results, function() { return findPageCollections(like, blogId); });
	}
	if (not application.includeDisqus and users.windowOpens(2)) {
		results = tryAdd(results, function() { return findComments(like, blogId); });
	}
	if (users.windowOpens(25)) {
		results = tryAdd(results, function() { return findCategories(like, blogId); });
		results = tryAdd(results, function() { return findTags(like, blogId); });
	}
	if (users.windowOpens(6)) {
		results = tryAdd(results, function() { return findMedia(like); });
	}
	if (users.windowOpens(28)) {
		results = tryAdd(results, function() { return findUsers(like, blogId); });
		results = tryAdd(results, function() { return findMembers(like, blogId, can("EditSubscriber")); });
	} else if (users.windowOpens(26)) {
		results = tryAdd(results, function() { return findMembers(like, blogId, true, true); });
	}
	// IP addresses: they open the Visitor Log. Only when the words could be part of an address.
	if (users.windowOpens(48) and reFind("^[0-9a-fA-F.:]+$", text) and reFind("[.:]|^[0-9]+$", text)) {
		results = tryAdd(results, function() { return findIpAddresses(like, blogId); });
	}
	if (users.windowOpens(112)) {
		results = tryAdd(results, function() { return findProducts(like, blogId); });
		results = tryAdd(results, function() { return findOrders(like, blogId, number); });
		results = tryAdd(results, function() { return findBookings(like, blogId, number); });
		results = tryAdd(results, function() { return findFormEntries(like, blogId); });
	}
	// One thing can still be refused where its kind isn't: someone else's post, or an Administrator's user window.
	for (item in results) {
		if (not item.win or users.windowOpens(item.win, item.a1)) {
			arrayAppend(kept, item);
		}
	}
	results = kept;
	return results;
}

// One kind that fails (a table that isn't there on an older database, say) never stops the others. Gives back the results with
// the new ones added (Adobe ColdFusion passes arrays by value).
private array function tryAdd(required array results, required any finder) output="false" {
	var out = arguments.results;
	try {
		arrayAppend(out, arguments.finder(), true);
	} catch (any cfcatch) {
		try { cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Admin search: #cfcatch.message# #cfcatch.detail#"); } catch (any e) {}
	}
	return out;
}

// LIKE with ! as the escape character (the queries say ESCAPE '!'), so % _ [ in the words are matched as they are.
private string function likeEscape(required string value) output="false" {
	var s = replace(arguments.value, "!", "!!", "all");
	s = replace(s, "%", "!%", "all");
	s = replace(s, "_", "!_", "all");
	s = replace(s, "[", "![", "all");
	return s;
}

private string function shorten(any value, numeric max = 90) output="false" {
	var s = isNull(arguments.value) ? "" : trim(reReplace(toString(arguments.value), "<[^>]*>", " ", "all"));
	s = reReplace(s, "\s+", " ", "all");
	return len(s) gt arguments.max ? left(s, arguments.max - 1) & "…" : s;
}

private string function shortDate(any value) output="false" {
	if (isNull(arguments.value) or not isDate(arguments.value)) { return ""; }
	return dateFormat(arguments.value, "mmm d, yyyy");
}

private struct function makeItem(required string group, required string name, string detail = "", string icon = "", numeric win = 0, any a1 = "", any a2 = "", string url = "", string img = "") output="false" {
	return { "group": arguments.group, "name": arguments.name, "detail": arguments.detail, "icon": arguments.icon, "win": arguments.win, "a1": arguments.a1, "a2": arguments.a2, "url": arguments.url, "img": arguments.img };
}

private query function runQuery(required string sql, struct params = {}) output="false" {
	return queryExecute(arguments.sql, arguments.params, { datasource = application.dsn, maxrows = variables.perGroup });
}

private array function findPosts(required struct like, required struct blogId, required boolean pages, boolean ownOnly = false hint="Only the signed-in user's own (an Author).") output="false" {
	var out = [];
	var params = { blogId = arguments.blogId, term = arguments.like };
	if (arguments.ownOnly) { params.userId = { value = val(session.userId ?: 0), cfsqltype = "cf_sql_integer" }; }
	var q = runQuery("
		SELECT PostId, Title, PostAlias, Released, DatePosted
		FROM Post
		WHERE BlogRef = :blogId AND (Remove = #application.sqlFalse# OR Remove IS NULL)
			AND " & (arguments.pages ? "IsPage = #application.sqlTrue#" : "(IsPage = #application.sqlFalse# OR IsPage IS NULL)") & (arguments.ownOnly ? " AND UserRef = :userId" : "") & "
			AND (Title LIKE :term ESCAPE '!' OR PostAlias LIKE :term ESCAPE '!' OR Description LIKE :term ESCAPE '!')
		ORDER BY DatePosted DESC", params);
	for (var r = 1; r lte q.recordCount; r++) {
		var detail = (q.Released[r] eq 1 ? "Released" : "Draft");
		if (len(shortDate(q.DatePosted[r]))) { detail &= ", " & shortDate(q.DatePosted[r]); }
		arrayAppend(out, makeItem(arguments.pages ? "04|Pages" : "03|Posts", shorten(q.Title[r]), detail, arguments.pages ? "fa-file" : "fa-file-alt", 6, q.PostId[r]));
	}
	return out;
}

private array function findPageCollections(required struct like, required struct blogId) output="false" {
	var out = [];
	var q = runQuery("
		SELECT PageCollectionId, Title, CollectionAlias
		FROM PageCollection
		WHERE BlogRef = :blogId AND (Title LIKE :term ESCAPE '!' OR CollectionAlias LIKE :term ESCAPE '!')
		ORDER BY Title", { blogId = arguments.blogId, term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		arrayAppend(out, makeItem("05|Page Collections", shorten(q.Title[r]), shorten(q.CollectionAlias[r], 60), "fa-layer-group", 72, q.PageCollectionId[r]));
	}
	return out;
}

private array function findComments(required struct like, required struct blogId) output="false" {
	var out = [];
	var q = runQuery("
		SELECT c.CommentId, c.#application.sqlComment#, c.DatePosted, c.Approved, cm.FullName, cm.Email, p.Title
		FROM #application.sqlComment# c
		LEFT JOIN Commenter cm ON cm.CommenterId = c.CommenterRef
		LEFT JOIN Post p ON p.PostId = c.PostRef
		WHERE c.BlogRef = :blogId AND (c.Remove = #application.sqlFalse# OR c.Remove IS NULL)
			AND (c.#application.sqlComment# LIKE :term ESCAPE '!' OR cm.FullName LIKE :term ESCAPE '!' OR cm.Email LIKE :term ESCAPE '!')
		ORDER BY c.CommentId DESC", { blogId = arguments.blogId, term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		var who = len(trim(q.FullName[r])) ? trim(q.FullName[r]) : trim(q.Email[r]);
		var detail = (len(who) ? who & " on " : "On ") & shorten(q.Title[r], 50);
		if (q.Approved[r] neq 1) { detail &= " (waiting)"; }
		arrayAppend(out, makeItem("06|Comments", shorten(q.Comment[r], 70), detail, "fa-comment", 2, q.CommentId[r]));
	}
	return out;
}

private array function findCategories(required struct like, required struct blogId) output="false" {
	var out = [];
	var q = runQuery("
		SELECT CategoryId, Category, CategoryAlias
		FROM Category
		WHERE BlogRef = :blogId AND (Category LIKE :term ESCAPE '!' OR CategoryAlias LIKE :term ESCAPE '!')
		ORDER BY Category", { blogId = arguments.blogId, term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		arrayAppend(out, makeItem("07|Categories", shorten(q.Category[r]), "Opens Categories", "fa-folder", 25));
	}
	return out;
}

private array function findTags(required struct like, required struct blogId) output="false" {
	var out = [];
	var q = runQuery("
		SELECT TagId, Tag
		FROM Tag
		WHERE BlogRef = :blogId AND (Tag LIKE :term ESCAPE '!' OR TagAlias LIKE :term ESCAPE '!')
		ORDER BY Tag", { blogId = arguments.blogId, term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		arrayAppend(out, makeItem("08|Tags", shorten(q.Tag[r]), "Opens Tags", "fa-tag", 50));
	}
	return out;
}

// Pictures and videos, by file name, title (the alt text) or caption. Opens the post that uses it (its cover, or in its text);
// one that no post uses opens in a new tab.
private array function findMedia(required struct like) output="false" {
	var out = [];
	var q = runQuery("
		SELECT m.MediaId, m.MediaFileName, m.MediaTitle, m.MediaUrl, m.MediaThumbnailUrl,
			(SELECT MAX(p.PostId) FROM Post p WHERE p.EnclosureMediaRef = m.MediaId AND (p.Remove = #application.sqlFalse# OR p.Remove IS NULL)) AS CoverPostId,
			(SELECT MAX(pm.PostRef) FROM PostMedia pm WHERE pm.MediaRef = m.MediaId) AS UsedPostId
		FROM Media m
		WHERE m.MediaFileName LIKE :term ESCAPE '!' OR m.MediaTitle LIKE :term ESCAPE '!' OR m.MediaCaption LIKE :term ESCAPE '!'
		ORDER BY m.MediaId DESC", { term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		var postId = int(val(q.CoverPostId[r]) ? val(q.CoverPostId[r]) : val(q.UsedPostId[r]));
		var name = len(trim(q.MediaTitle[r])) ? shorten(q.MediaTitle[r]) : shorten(q.MediaFileName[r]);
		var thumb = len(trim(q.MediaThumbnailUrl[r])) ? trim(q.MediaThumbnailUrl[r]) : trim(q.MediaUrl[r]);
		if (not reFindNoCase("\.(jpe?g|png|gif|webp|avif|svg)(\?|$)", thumb)) { thumb = ""; }
		var detail = shorten(q.MediaFileName[r], 50);
		if (not postId) { detail = trim(listAppend(detail, " not in a post")); }
		if (postId) {
			arrayAppend(out, makeItem("09|Pictures and Media", name, detail, "fa-image", 6, postId, "", "", thumb));
		} else if (len(trim(q.MediaUrl[r]))) {
			arrayAppend(out, makeItem("09|Pictures and Media", name, detail, "fa-image", 0, "", "", trim(q.MediaUrl[r]), thumb));
		}
	}
	return out;
}

private array function findUsers(required struct like, required struct blogId) output="false" {
	var out = [];
	var q = runQuery("
		SELECT UserId, FullName, DisplayName, UserName, Email, Active
		FROM Users
		WHERE BlogRef = :blogId AND (FullName LIKE :term ESCAPE '!' OR DisplayName LIKE :term ESCAPE '!' OR UserName LIKE :term ESCAPE '!' OR Email LIKE :term ESCAPE '!')
		ORDER BY FullName", { blogId = arguments.blogId, term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		var name = len(trim(q.FullName[r])) ? trim(q.FullName[r]) : trim(q.UserName[r]);
		var detail = trim(q.UserName[r]) & (len(trim(q.Email[r])) ? ", " & trim(q.Email[r]) : "") & (q.Active[r] eq 1 ? "" : " (not active)");
		arrayAppend(out, makeItem("10|Admin Users", shorten(name), shorten(detail, 70), "fa-user-shield", 7, q.UserId[r]));
	}
	return out;
}

// Members: accounts on the site, then subscribers who have no account (by email). Both open the member's card (window 98).
private array function findMembers(required struct like, required struct blogId, boolean subscribers = true, boolean subscribersOnly = false) output="false" {
	var out = [];
	var emails = {};
	if (not arguments.subscribersOnly) {
		var q = runQuery("
			SELECT MemberId, Name, Email, Status
			FROM BlogMember
			WHERE BlogRef = :blogId AND (Name LIKE :term ESCAPE '!' OR Email LIKE :term ESCAPE '!')
			ORDER BY Name", { blogId = arguments.blogId, term = arguments.like });
		for (var r = 1; r lte q.recordCount; r++) {
			emails[lCase(trim(q.Email[r]))] = true;
			var name = len(trim(q.Name[r])) ? trim(q.Name[r]) : trim(q.Email[r]);
			var detail = trim(q.Email[r]) & (len(trim(q.Status[r])) and trim(q.Status[r]) neq "active" ? " (" & trim(q.Status[r]) & ")" : "");
			arrayAppend(out, makeItem("11|Members", shorten(name), shorten(detail, 70), "fa-user", 98, q.MemberId[r]));
		}
	}
	if (arguments.subscribers and arrayLen(out) lt variables.perGroup) {
		var s = runQuery("
			SELECT SubscriberEmail, Verified
			FROM (SELECT SubscriberEmail, MAX(CASE WHEN SubscriberVerified = #application.sqlTrue# THEN 1 ELSE 0 END) AS Verified FROM Subscriber WHERE BlogRef = :blogId AND SubscriberEmail LIKE :term ESCAPE '!' GROUP BY SubscriberEmail) x
			ORDER BY SubscriberEmail", { blogId = arguments.blogId, term = arguments.like });
		for (var r = 1; r lte s.recordCount and arrayLen(out) lt variables.perGroup; r++) {
			var email = trim(s.SubscriberEmail[r]);
			if (not len(email) or structKeyExists(emails, lCase(email))) { continue; }
			arrayAppend(out, makeItem("11|Members", shorten(email), "Subscriber" & (s.Verified[r] eq 1 ? "" : ", not confirmed"), "fa-envelope", arguments.subscribersOnly ? 26 : 98, arguments.subscribersOnly ? "" : email));
		}
	}
	return out;
}

private array function findIpAddresses(required struct like, required struct blogId) output="false" {
	var out = [];
	var q = runQuery("
		SELECT IpAddressId, IpAddress, Ban, #application.sqlDate#
		FROM IpAddress
		WHERE BlogRef = :blogId AND IpAddress LIKE :term ESCAPE '!'
		ORDER BY IpAddressId DESC", { blogId = arguments.blogId, term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		var detail = (q.Ban[r] eq 1 ? "Banned, " : "") & "first seen " & shortDate(q.Date[r]);
		arrayAppend(out, makeItem("12|IP Addresses", trim(q.IpAddress[r]), detail, "fa-network-wired", 48, 0, q.IpAddressId[r]));
	}
	return out;
}

private array function findProducts(required struct like, required struct blogId) output="false" {
	var out = [];
	var q = runQuery("
		SELECT ProductId, Name, Price, Active
		FROM Product
		WHERE BlogRef = :blogId AND (Name LIKE :term ESCAPE '!' OR Alias LIKE :term ESCAPE '!')
		ORDER BY Name", { blogId = arguments.blogId, term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		var detail = (isNumeric(q.Price[r]) ? numberFormat(q.Price[r], "9.99") : "") & (q.Active[r] eq 1 ? "" : " (not for sale)");
		arrayAppend(out, makeItem("13|Products", shorten(q.Name[r]), trim(detail), "fa-box", 112, q.ProductId[r]));
	}
	return out;
}

private array function findOrders(required struct like, required struct blogId, numeric number = 0) output="false" {
	var out = [];
	var q = runQuery("
		SELECT ShopOrderId, Name, Email, Total, Currency, Status, Created
		FROM ShopOrder
		WHERE BlogRef = :blogId AND (Name LIKE :term ESCAPE '!' OR Email LIKE :term ESCAPE '!' OR ShopOrderId = :number)
		ORDER BY ShopOrderId DESC", { blogId = arguments.blogId, term = arguments.like, number = { value = arguments.number, cfsqltype = "cf_sql_integer" } });
	for (var r = 1; r lte q.recordCount; r++) {
		var name = "Order " & q.ShopOrderId[r] & (len(trim(q.Name[r])) ? ", " & trim(q.Name[r]) : "");
		var detail = trim(q.Status[r]) & (isNumeric(q.Total[r]) ? ", " & numberFormat(q.Total[r], "9.99") & " " & uCase(trim(q.Currency[r])) : "") & (len(shortDate(q.Created[r])) ? ", " & shortDate(q.Created[r]) : "");
		arrayAppend(out, makeItem("14|Orders", shorten(name), shorten(detail, 70), "fa-receipt", 114, q.ShopOrderId[r]));
	}
	return out;
}

private array function findBookings(required struct like, required struct blogId, numeric number = 0) output="false" {
	var out = [];
	var q = runQuery("
		SELECT BookingId, Name, Email, Phone, Status, StartLocal
		FROM Booking
		WHERE BlogRef = :blogId AND (Name LIKE :term ESCAPE '!' OR Email LIKE :term ESCAPE '!' OR Phone LIKE :term ESCAPE '!' OR BookingId = :number)
		ORDER BY StartLocal DESC", { blogId = arguments.blogId, term = arguments.like, number = { value = arguments.number, cfsqltype = "cf_sql_integer" } });
	for (var r = 1; r lte q.recordCount; r++) {
		var when = isDate(q.StartLocal[r]) ? dateFormat(q.StartLocal[r], "mmm d, yyyy") & " " & timeFormat(q.StartLocal[r], "h:mm tt") : "";
		var detail = when & (len(trim(q.Status[r])) ? ", " & trim(q.Status[r]) : "");
		arrayAppend(out, makeItem("15|Bookings", shorten(len(trim(q.Name[r])) ? q.Name[r] : q.Email[r]), shorten(detail, 70), "fa-calendar-check", 95, q.BookingId[r]));
	}
	return out;
}

private array function findFormEntries(required struct like, required struct blogId) output="false" {
	var out = [];
	var q = runQuery("
		SELECT s.WebFormSubmissionId, s.Name, s.Email, s.Created, f.WebFormId, f.Title
		FROM WebFormSubmission s
		INNER JOIN WebForm f ON f.WebFormId = s.WebFormRef
		WHERE f.BlogRef = :blogId AND (s.Name LIKE :term ESCAPE '!' OR s.Email LIKE :term ESCAPE '!')
		ORDER BY s.WebFormSubmissionId DESC", { blogId = arguments.blogId, term = arguments.like });
	for (var r = 1; r lte q.recordCount; r++) {
		var name = len(trim(q.Name[r])) ? trim(q.Name[r]) : trim(q.Email[r]);
		var detail = shorten(q.Title[r], 50) & (len(shortDate(q.Created[r])) ? ", " & shortDate(q.Created[r]) : "");
		arrayAppend(out, makeItem("16|Form Entries", shorten(name), detail, "fa-inbox", 85, q.WebFormId[r]));
	}
	return out;
}

/* Settings (owner, 2026-12-11): each field of Blog Options (window 38) and Blog Settings (window 39), found by its label, its
heading, its section or a few other words. Read from the two screens' own files, so a setting added there is found without
a change here; kept in memory until either file changes. Opens the window at the section, at the field (a2 is the field's id,
or "h-" and a heading's letters). */
variables.settingWords = {
	"mailserversettings": "smtp email mail server outgoing",
	"databaseconnectivity": "dsn database datasource sql",
	"servertimezone": "time zone clock timezone",
	"parentsitenameandlink": "parent site link",
	"searchandanalytics": "seo google search engines indexnow analytics gtag sitemap",
	"sharing": "share buttons social facebook x twitter",
	"jquerylocationandkendoui": "jquery kendo cdn",
	"mediauploads": "images pictures video upload quality",
	"subscriberemail": "subscribers newsletter email",
	"payments": "stripe money currency shop checkout",
	"memberaccounts": "members accounts sign up register",
	"liveupdates": "live comments refresh",
	"logging": "logs visitor log errors retention",
	"azuremapslibrary": "maps azure map requests a day limit key",
	"disquslibrary": "disqus comments",
	"greensockanimationlibrary": "gsap greensock animation",
	"bingmapslibrary": "bing maps",
	"adminhome": "admin home up next cards",
	"sayhelloandcfblogsorg": "hello cfblogs aggregator"
};

private array function getSettingsIndex() output="false" {
	var folder = getDirectoryFromPath(getCurrentTemplatePath()) & "../admin/adminInterface/";
	var files = [ { win: 38, screen: "Blog Options", path: folder & "blogOptions.cfm" }, { win: 39, screen: "Blog Settings", path: folder & "blogSettings.cfm" } ];
	var stamp = "";
	for (var f in files) {
		if (fileExists(f.path)) { stamp &= getFileInfo(f.path).lastModified & ";"; }
	}
	if (structKeyExists(application, "galaxieAdminSearchSettings") and application.galaxieAdminSearchSettings.stamp eq stamp) {
		return application.galaxieAdminSearchSettings.items;
	}
	var items = [];
	for (var f in files) {
		if (fileExists(f.path)) {
			arrayAppend(items, readSettings(fileRead(f.path, "utf-8"), f.win, f.screen), true);
		}
	}
	application.galaxieAdminSearchSettings = { stamp: stamp, items: items };
	return items;
}

private string function plain(required string html) output="false" {
	var s = reReplace(arguments.html, "<[^>]*>", " ", "all");
	s = replace(s, "&nbsp;", " ", "all");
	s = replace(s, "&amp;", "&", "all");
	s = trim(reReplace(s, "\s+", " ", "all"));
	return reReplace(s, "[:?]+$", "");
}

private array function readSettings(required string source, required numeric win, required string screen) output="false" {
	var items = [];
	var seen = {};
	var Pattern = createObject("java", "java.util.regex.Pattern");
	var sectionPattern = Pattern.compile("(?m)^\t<li>[ \t]*\r?\n\s*([^<\r\n##]+?)\s*\r?\n");
	var labelFor = Pattern.compile("(?is)<label for=""([A-Za-z0-9_]+)""[^>]*>(.*?)</label>");
	var labelWrap = Pattern.compile("(?is)<label>\s*<input[^>]*\sid=""([A-Za-z0-9_]+)""[^>]*>(.*?)</label>");
	var heading = Pattern.compile("(?is)<h4 class=""adminBlockHeading"">(.*?)</h4>");
	var starts = [];
	var m = sectionPattern.matcher(arguments.source);
	while (m.find()) {
		arrayAppend(starts, { at: m.start(), body: m.end(), title: trim(m.group(1)) });
	}
	for (var i = 1; i lte arrayLen(starts); i++) {
		var section = starts[i].title;
		var key = lCase(reReplace(section, "[^A-Za-z]", "", "all"));
		var chunk = mid(arguments.source, starts[i].body + 1, (i lt arrayLen(starts) ? starts[i + 1].at : len(arguments.source)) - starts[i].body);
		var extra = structKeyExists(variables.settingWords, key) ? variables.settingWords[key] : "";
		arrayAppend(items, { name: section, section: section, screen: arguments.screen, win: arguments.win, key: key, target: "", words: lCase(section & " " & arguments.screen & " " & extra) });
		for (var p in [labelFor, labelWrap]) {
			var lm = p.matcher(chunk);
			while (lm.find()) {
				var id = lm.group(1);
				var inner = lm.group(2);
				// A wrapped label: its bold words are the name, when it has some.
				var bold = reMatchNoCase("<b>[^<]+</b>", inner);
				var label = plain(arrayLen(bold) ? bold[1] : inner);
				if (find("##", label) or find("##", id) or len(label) lt 2 or structKeyExists(seen, arguments.win & ":" & id)) { continue; }
				seen[arguments.win & ":" & id] = true;
				seen[arguments.win & ":" & key & ":" & lCase(label)] = true;
				if (len(label) gt 60) { label = left(label, 59) & "…"; }
				arrayAppend(items, { name: label, section: section, screen: arguments.screen, win: arguments.win, key: key, target: id, words: lCase(label & " " & section & " " & extra) });
			}
		}
		var hm = heading.matcher(chunk);
		while (hm.find()) {
			var title = plain(hm.group(1));
			var target = "h-" & lCase(reReplace(title, "[^A-Za-z]", "", "all"));
			// A heading with the same name as a field in its section (IndexNow) is left out: the field is the better place to land.
			if (find("##", title) or len(target) lt 4 or structKeyExists(seen, arguments.win & ":" & target) or structKeyExists(seen, arguments.win & ":" & key & ":" & lCase(title))) { continue; }
			seen[arguments.win & ":" & target] = true;
			arrayAppend(items, { name: title, section: section, screen: arguments.screen, win: arguments.win, key: key, target: target, words: lCase(title & " " & section & " " & extra) });
		}
	}
	return items;
}

private array function findSettings(required string text) output="false" {
	var words = listToArray(lCase(reReplace(arguments.text, "[^A-Za-z0-9 -]", " ", "all")), " ");
	var hits = [];
	if (not arrayLen(words)) { return []; }
	for (var s in getSettingsIndex()) {
		var score = 0;
		var name = lCase(s.name);
		var ok = true;
		for (var w in words) {
			if (not find(w, s.words)) { ok = false; break; }
			score += (left(name, len(w)) eq w ? 3 : (find(w, name) ? 2 : 1));
		}
		if (ok) {
			// A field ranks above its section when its own name matched; when only the section's other words did (smtp), the section first.
			var strong = score gt arrayLen(words);
			arrayAppend(hits, { s: s, score: score * 10 + (len(s.target) ? (strong ? 1 : 0) : (strong ? 0 : 1)) });
		}
	}
	arraySort(hits, function(a, b) { return b.score - a.score; });
	var out = [];
	for (var h in hits) {
		if (arrayLen(out) gte variables.perGroup + 1) { break; }
		var detail = h.s.screen & (len(h.s.target) ? " > " & h.s.section : "");
		arrayAppend(out, makeItem("02|Settings", h.s.name, detail, "fa-sliders-h", h.s.win, h.s.key, h.s.target));
	}
	return out;
}

/* Integrations (owner, 2026-12-14: "Fediverse" found nothing). Each section of the Integrations window (Your profiles, Custom feeds,
Webhooks, API and tokens, and a card for each plugin that has one, eg. Post to social media and Fediverse), and the headings and
fields inside a plugin's card, read from its settings.cfm, so a part added there is found without a change here. A result opens
Integrations (window 133) at that section. A plugin that is installed but off says so: it is turned on in Plugins. */
variables.integrationWords = {
	"profiles": "your profiles site's social accounts follow us on social links icons in the header menu submenu rel me sameas mastodon bluesky facebook x twitter linkedin github youtube instagram threads nextdoor",
	"feeds": "custom feeds rss feed atom subscribe reader category tag photography",
	"webhooks": "webhooks webhook zapier make slack discord notify outgoing",
	"api": "api tokens token keys ai claude assistant mcp programs approvals",
	"autopost": "post to social media social auto-post autopost auto post share facebook bluesky mastodon linkedin x twitter threads instagram send now which posts go where rules",
	"fediverse": "fediverse activitypub mastodon follow followers following federation federated handle pixelfed misskey boosts likes replies blocked servers trusted accounts"
};

variables.autopostNetworks = [
	{ name: "Bluesky", words: "bsky app password handle" },
	{ name: "Mastodon (your account)", words: "fediverse server access token" },
	{ name: "LinkedIn", words: "linked in access token connect reconnect client id client secret redirect url oauth company page" },
	{ name: "X", words: "twitter api keys" },
	{ name: "Facebook", words: "page id page access token meta" },
	{ name: "Threads", words: "meta access token" },
	{ name: "Instagram", words: "meta facebook login unified login account id business creator" }
];

private array function getIntegrationsIndex() output="false" {
	var folder = getDirectoryFromPath(getCurrentTemplatePath()) & "../";
	var cards = [];
	try {
		for (var c in application.blog.plugins.getIntegrations()) {
			if (c.state neq "notAllowed") { arrayAppend(cards, c); }
		}
	} catch (any cfcatch) {}
	// "v2": the network cards (2026-12-15), so a list kept from before them is made again.
	var stamp = "v2;";
	for (var c in cards) {
		var f = folder & "plugins/" & c.name & "/settings.cfm";
		stamp &= c.name & "=" & c.state & ":" & (fileExists(f) ? getFileInfo(f).lastModified : "") & ";";
	}
	if (structKeyExists(application, "galaxieAdminSearchIntegrations") and application.galaxieAdminSearchIntegrations.stamp eq stamp) {
		return application.galaxieAdminSearchIntegrations.items;
	}
	var items = [];
	// Site's social accounts (Your profiles until 2026-12-17) moved to Blog Options (2026-12-14, owner); it's still found here, by the same words, and opens there.
	arrayAppend(items, { name: "Site's social accounts", detail: "Blog Options", section: "sitessocialaccounts", win: 38, words: lCase("Site's social accounts blog options " & variables.integrationWords.profiles) });
	for (var core in [ { key: "feeds", title: "Custom feeds" }, { key: "webhooks", title: "Webhooks" }, { key: "api", title: "API and tokens" } ]) {
		arrayAppend(items, { name: core.title, detail: "Integrations", section: core.key, words: lCase(core.title & " integrations " & variables.integrationWords[core.key]) });
	}
	var Pattern = createObject("java", "java.util.regex.Pattern");
	var heading = Pattern.compile("(?is)<h4 class=""adminBlockHeading""[^>]*>(.*?)</h4>");
	var labelFor = Pattern.compile("(?is)<label for=""([A-Za-z0-9_]+)""[^>]*>(.*?)</label>");
	for (var c in cards) {
		var key = lCase(c.name);
		var off = c.state eq "off";
		var extra = structKeyExists(variables.integrationWords, key) ? variables.integrationWords[key] : "";
		var where = "Integrations" & (off ? " (off: turn it on in Plugins)" : "");
		arrayAppend(items, { name: c.title, detail: where, section: key, words: lCase(c.title & " " & key & " integrations plugin " & extra) });
		var f = folder & "plugins/" & c.name & "/settings.cfm";
		if (not fileExists(f)) { continue; }
		var source = fileRead(f, "utf-8");
		var seen = {};
		seen[lCase(c.title)] = true;
		for (var p in [heading, labelFor]) {
			var m = p.matcher(source);
			while (m.find()) {
				var label = plain(m.group(m.groupCount()));
				if (find("##", label) or len(label) lt 3 or len(label) gt 60 or structKeyExists(seen, lCase(label))) { continue; }
				seen[lCase(label)] = true;
				arrayAppend(items, { name: label, detail: where & " > " & c.title, section: key, words: lCase(label & " " & c.title & " " & key & " " & extra) });
			}
		}
		// Post to social media's network cards (Instagram, Bluesky...) are drawn in a loop, so their names aren't in the file as
		// headings: one result each (2026-12-15, owner: the new parts weren't all found).
		if (key eq "autopost") {
			for (var net in variables.autopostNetworks) {
				arrayAppend(items, { name: net.name, detail: where & " > " & c.title, section: key, words: lCase(net.name & " " & net.words & " " & c.title & " card token account") });
			}
		}
	}
	application.galaxieAdminSearchIntegrations = { stamp: stamp, items: items };
	return items;
}

private array function findIntegrations(required string text) output="false" {
	var words = listToArray(lCase(reReplace(arguments.text, "[^A-Za-z0-9 -]", " ", "all")), " ");
	var hits = [];
	if (not arrayLen(words)) { return []; }
	for (var s in getIntegrationsIndex()) {
		var score = 0;
		var name = lCase(s.name);
		var ok = true;
		for (var w in words) {
			if (not find(w, s.words)) { ok = false; break; }
			score += (left(name, len(w)) eq w ? 3 : (find(w, name) ? 2 : 1));
		}
		if (ok) {
			// A section above the parts in it when only its other words matched (fediverse: the Fediverse card first).
			arrayAppend(hits, { s: s, score: score * 10 + (find(">", s.detail) ? 0 : 1) });
		}
	}
	arraySort(hits, function(a, b) { return b.score - a.score; });
	var out = [];
	for (var h in hits) {
		if (arrayLen(out) gte variables.perGroup + 1) { break; }
		arrayAppend(out, makeItem("02|Settings", h.s.name, h.s.detail, structKeyExists(h.s, "win") ? "fa-sliders-h" : "fa-plug", structKeyExists(h.s, "win") ? h.s.win : 133, h.s.section));
	}
	return out;
}

}
