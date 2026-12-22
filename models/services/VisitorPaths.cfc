/*
	Visitor paths (2026-12-20, owner: "I want to be able to track the paths of an individual user by ip" and "we could have a flag to
	turn it off too, right?"). One visitor's visits, or everyone's on one IP address, as sessions: where they came from, each page in
	order with its time and the time before the next, and the page they left from.

	The visitor log already has every page view of a post or the home page (VisitorLog: the time, the post, the referrer, the
	visitor). While paths are on, the address of every other page (a category, a tag, a search, a page) is kept too, in VisitorPage
	(made with raw SQL the first time, like StatDaily, so no database step). Its rows go when their visits do (Visitors.cfc cleanUpLogs).

	Settings (Blog Options, Logging, Visitor paths; kept with application.events setSetting like Live Updates):
		visitorPaths          1 on, 0 off (the default). Off hides the Path view and the IP search and keeps no page addresses.
		visitorPathsMaskDays  0 never; otherwise the stored IP addresses of visitors not seen for that many days lose their last part
		                      (203.0.113.45 becomes 203.0.113.x). Banned addresses are never masked. Paths still work: they follow the
		                      visitor, not the address.
	Only someone who may open the Visitor Log sees paths (api/VisitorPaths.cfc, EditUser); addresses are shown masked until asked for.
*/
component output="false" hint="Visitor paths: one visitor's or one IP address's visits as sessions (2026-12-20)." {

	public any function init() output="false" {
		return this;
	}

	public struct function getSettings() output="false" hint="{ on, maskDays }. Kept until Blog Options saves." {
		var settings = { on: false, maskDays: 0 };
		if (structKeyExists(application, "galaxieVisitorPaths")) {
			return application.galaxieVisitorPaths;
		}
		try {
			settings.on = application.events.getSetting(0, "visitorPaths", "0") eq "1";
			settings.maskDays = max(0, min(3650, val(application.events.getSetting(0, "visitorPathsMaskDays", "0"))));
		} catch (any readError) {}
		application.galaxieVisitorPaths = settings;
		return settings;
	}

	public void function saveSettings(required boolean on, required numeric maskDays) output="false" {
		application.events.setSetting(0, "visitorPaths", arguments.on ? "1" : "0");
		application.events.setSetting(0, "visitorPathsMaskDays", toString(max(0, min(3650, int(arguments.maskDays)))));
		structDelete(application, "galaxieVisitorPaths");
	}

	public boolean function isOn() output="false" {
		return getSettings().on;
	}

	public void function ensureTable() output="false" {
		var updater = "";
		if (structKeyExists(application, "visitorPageTableReady")) {
			return;
		}
		lock name="galaxieVisitorPageTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "visitorPageTableReady")) {
				updater = createObject("component", application.modelsComponentPath & ".DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("VisitorPage", {
					sqlServer: "CREATE TABLE VisitorPage (VisitorPageId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, VisitorLogRef INT NOT NULL, PageUrl NVARCHAR(500) NOT NULL, PageDate DATETIME NOT NULL)",
					mySql: "CREATE TABLE VisitorPage (VisitorPageId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, VisitorLogRef INT NOT NULL, PageUrl VARCHAR(500) NOT NULL, PageDate DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE VisitorPage (VisitorPageId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, VisitorLogRef INT NOT NULL, PageUrl VARCHAR(500) NOT NULL, PageDate TIMESTAMP NOT NULL)"
				});
				try {
					updater.ensureIndexes([
						{ name: "IX_VisitorPage_Log", table: "VisitorPage", columns: [ { name: "VisitorLogRef" } ] },
						{ name: "IX_VisitorPage_Date", table: "VisitorPage", columns: [ { name: "PageDate" } ] }
					]);
				} catch (any indexError) {
					cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "VisitorPage indexes not made: #indexError.message#");
				}
				application.visitorPageTableReady = true;
			}
		}
	}

	public void function recordPage(required numeric visitorLogId, required string pageUrl) output="false" hint="Keeps the address of the page a visit was to, while paths are on. Never throws: a visit is logged whatever happens here." {
		var page = left(trim(arguments.pageUrl), 500);
		if (arguments.visitorLogId lte 0 or not len(page) or not isOn()) {
			return;
		}
		try {
			ensureTable();
			queryExecute("INSERT INTO VisitorPage (BlogRef, VisitorLogRef, PageUrl, PageDate) VALUES (:blogId, :logId, :page, :pageDate)", {
				blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, logId = { value = int(arguments.visitorLogId), cfsqltype = "cf_sql_integer" },
				page = { value = page, cfsqltype = "cf_sql_varchar" }, pageDate = { value = application.blog.blogNow(), cfsqltype = "cf_sql_timestamp" }
			}, { datasource = application.dsn });
		} catch (any e) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Visitor paths: a page address was not kept: #e.message#");
		}
	}

	public numeric function tidy(required date before, numeric batchSize = 500, date deadline = dateAdd("s", 20, now())) output="false" hint="The log tidy (Visitors.cfc cleanUpLogs): page addresses of visits that are gone, a batch at a time until the deadline (the rest goes on the next run), and the masking of old addresses. Returns the rows changed." {
		var changed = 0;
		var days = getSettings().maskDays;
		try {
			if (structKeyExists(application, "visitorPageTableReady") or tableThere()) {
				changed += deletePages(arguments.before, arguments.batchSize, arguments.deadline);
			}
		} catch (any e) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Visitor paths: old page addresses were not tidied: #e.message#");
		}
		if (days gt 0) {
			changed += maskOld(dateAdd("d", -days, application.blog.blogNow()));
		}
		return changed;
	}

	private numeric function deletePages(required date before, required numeric batchSize, required date deadline) output="false"
			hint="Deletes the page addresses up to before in small batches, as Visitors.cfc deleteLogBatches does for the other logs (2026-12-21): one statement for them all could hold the table, and every page being logged, for long. Returns the rows deleted." {
		// At most 500 ids a statement: Oracle allows 1,000 in a list, SQL Server 2,100 parameters.
		var size = max(1, min(500, int(arguments.batchSize)));
		var total = 0;
		var q = "";
		while (dateCompare(now(), arguments.deadline) lt 0) {
			q = queryExecute("SELECT VisitorPageId FROM VisitorPage WHERE PageDate <= :before", { before = { value = arguments.before, cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn, maxrows = size });
			if (not q.recordCount) {
				break;
			}
			queryExecute("DELETE FROM VisitorPage WHERE VisitorPageId IN (:ids)", { ids = { value = valueList(q.VisitorPageId), cfsqltype = "cf_sql_integer", list = true } }, { datasource = application.dsn });
			total += q.recordCount;
			if (q.recordCount lt size) {
				break;
			}
		}
		return total;
	}

	private boolean function tableThere() output="false" {
		try {
			queryExecute("SELECT COUNT(*) AS N FROM VisitorPage WHERE 1 = 0", {}, { datasource = application.dsn });
			return true;
		} catch (any e) {
			return false;
		}
	}

	public numeric function maskOld(required date before) output="false" hint="Masks the stored addresses whose visitors haven't been seen since before (at most 2,000 at a time). Banned addresses keep theirs." {
		var q = queryExecute("SELECT i.IpAddressId, i.IpAddress FROM IpAddress i WHERE (i.Ban = #application.sqlFalse# OR i.Ban IS NULL) AND i.IpAddress NOT LIKE '%x'
			AND NOT EXISTS (SELECT 1 FROM AnonymousUser a JOIN VisitorLog v ON v.AnonymousUserRef = a.AnonymousUserId WHERE a.IpAddressRef = i.IpAddressId AND v.#application.sqlDate# > :before)
			AND (i.#application.sqlDate# IS NULL OR i.#application.sqlDate# <= :before)", { before = { value = arguments.before, cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn, maxrows = 2000 });
		var n = 0;
		cfloop(query="q") {
			if (maskIp(q.IpAddress) neq q.IpAddress) {
				queryExecute("UPDATE IpAddress SET IpAddress = :masked WHERE IpAddressId = :id", {
					masked = { value = maskIp(q.IpAddress), cfsqltype = "cf_sql_varchar" }, id = { value = q.IpAddressId, cfsqltype = "cf_sql_integer" }
				}, { datasource = application.dsn });
				n++;
			}
		}
		return n;
	}

	public string function maskIp(required string ip) output="false" hint="203.0.113.45 is 203.0.113.x; 2001:db8:85a3:0:0:8a2e:370:7334 is 2001:db8:85a3:x." {
		var s = trim(arguments.ip);
		if (reFind("^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$", s)) {
			return listDeleteAt(s, 4, ".") & ".x";
		}
		if (find(":", s)) {
			return listFirst(s, ":") & (listLen(s, ":") gt 1 ? ":" & listGetAt(s, 2, ":") : "") & (listLen(s, ":") gt 2 ? ":" & listGetAt(s, 3, ":") : "") & ":x";
		}
		return s;
	}

	public struct function getPaths(numeric anonymousUserId = 0, string ipAddress = "", boolean wholeIp = false, boolean showIp = false, numeric days = 90) output="false"
			hint="{ visitors: [{ id, ip, browser, screen, place, firstSeen, lastSeen, isBot }], sessions: [{ visitorId, start, end, minutes, from, pages: [{ time, title, url, kind, secondsToNext }], leftFrom }], note }. A visitor's visits, or (wholeIp, or an ipAddress) every visitor's on its address, newest session first, the last days days (at most 3,000 visits)." {
		var result = { "visitors": [], "sessions": [], "note": "", "ip": "" };
		var ids = [];
		var ipId = 0;
		var q = "";
		var since = dateAdd("d", -max(1, min(3660, int(arguments.days))), application.blog.blogNow());
		var adminHome = application.blog.getAdminHome();
		var sessions = [];
		var current = {};
		var lastTime = "";
		var lastVisitor = 0;
		var page = {};
		var i = 0;
		var s = {};
		var pagesTable = structKeyExists(application, "visitorPageTableReady") or tableThere();
		var pageAddress = "";
		var isHome = false;
		var host = "";
		// Whose visits.
		if (arguments.anonymousUserId gt 0) {
			q = queryExecute("SELECT a.AnonymousUserId, a.IpAddressRef, i.IpAddress FROM AnonymousUser a LEFT JOIN IpAddress i ON i.IpAddressId = a.IpAddressRef WHERE a.AnonymousUserId = :id",
				{ id = { value = int(arguments.anonymousUserId), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
			if (not q.recordCount) {
				result.note = "There's no such visitor.";
				return result;
			}
			ipId = val(q.IpAddressRef);
			result.ip = arguments.showIp ? toString(q.IpAddress ?: "") : maskIp(toString(q.IpAddress ?: ""));
			if (not arguments.wholeIp) {
				arrayAppend(ids, int(arguments.anonymousUserId));
			}
		} else if (len(trim(arguments.ipAddress))) {
			q = queryExecute("SELECT IpAddressId, IpAddress FROM IpAddress WHERE IpAddress = :ip", { ip = { value = left(trim(arguments.ipAddress), 45), cfsqltype = "cf_sql_varchar" } }, { datasource = application.dsn });
			if (not q.recordCount) {
				result.note = "No visitor has that address in the log." & (getSettings().maskDays gt 0 ? " Addresses of visitors not seen for #getSettings().maskDays# days are masked, so they can't be found by their full address." : "");
				return result;
			}
			ipId = val(q.IpAddressId);
			result.ip = arguments.showIp ? toString(q.IpAddress) : maskIp(toString(q.IpAddress));
		} else {
			result.note = "Give a visitor or an IP address.";
			return result;
		}
		if (not arrayLen(ids) and ipId gt 0) {
			q = queryExecute("SELECT AnonymousUserId FROM AnonymousUser WHERE IpAddressRef = :ipId", { ipId = { value = ipId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn, maxrows = 200 });
			cfloop(query="q") {
				arrayAppend(ids, int(q.AnonymousUserId));
			}
		}
		if (not arrayLen(ids)) {
			result.note = "No visits.";
			return result;
		}
		// The visitors.
		q = queryExecute("SELECT a.AnonymousUserId, a.IsBot, a.ScreenWidth, a.ScreenHeight, a.#application.sqlDate#, u.HttpUserAgent, i.IpAddress, i.Country, i.Region, i.City
			FROM AnonymousUser a LEFT JOIN HttpUserAgent u ON u.HttpUserAgentId = a.HttpUserAgentRef LEFT JOIN IpAddress i ON i.IpAddressId = a.IpAddressRef
			WHERE a.AnonymousUserId IN (:ids)", { ids = { value = arrayToList(ids), cfsqltype = "cf_sql_integer", list = true } }, { datasource = application.dsn });
		cfloop(query="q") {
			arrayAppend(result.visitors, { "id": int(q.AnonymousUserId), "ip": arguments.showIp ? toString(q.IpAddress ?: "") : maskIp(toString(q.IpAddress ?: "")),
				"browser": left(toString(q.HttpUserAgent ?: ""), 200), "screen": val(q.ScreenWidth) and val(q.ScreenWidth) neq 9999 ? q.ScreenWidth & " x " & q.ScreenHeight : "",
				"place": arrayToList(arrayFilterText([ toString(q.City ?: ""), toString(q.Region ?: ""), toString(q.Country ?: "") ]), ", "),
				"firstSeen": isDate(q.Date) ? textTime(q.Date) : "", "isBot": isBoolean(q.IsBot) and q.IsBot });
		}
		// The visits, oldest first, with the page address where it was kept.
		q = queryExecute("SELECT v.VisitorLogId, v.AnonymousUserRef, v.#application.sqlDate#, v.PostRef, v.VisitingHomePage, p.Title, h.HttpReferrer" & (pagesTable ? ", vp.PageUrl" : ", '' AS PageUrl") & "
			FROM VisitorLog v LEFT JOIN Post p ON p.PostId = v.PostRef LEFT JOIN HttpReferrer h ON h.HttpReferrerId = v.HttpReferrerRef" & (pagesTable ? " LEFT JOIN VisitorPage vp ON vp.VisitorLogRef = v.VisitorLogId" : "") & "
			WHERE v.AnonymousUserRef IN (:ids) AND v.#application.sqlDate# >= :since ORDER BY v.AnonymousUserRef, v.#application.sqlDate#", {
			ids = { value = arrayToList(ids), cfsqltype = "cf_sql_integer", list = true }, since = { value = since, cfsqltype = "cf_sql_timestamp" }
		}, { datasource = application.dsn, maxrows = 3000 });
		if (q.recordCount eq 3000) {
			result.note = "Only the first 3,000 visits are shown: choose fewer days.";
		}
		cfloop(query="q") {
			// A new session: another visitor, or 30 minutes since the last page.
			if (int(q.AnonymousUserRef) neq lastVisitor or not isDate(lastTime) or dateDiff("n", lastTime, q.Date) ge 30) {
				if (structCount(current)) { arrayAppend(sessions, current); }
				host = adminHome.sourceHost(q.HttpReferrer ?: "");
				current = { "visitorId": int(q.AnonymousUserRef), "start": textTime(q.Date), "end": textTime(q.Date), "minutes": 0, "from": len(host) ? host : "Straight in", "fromUrl": len(host) ? left(toString(q.HttpReferrer), 300) : "", "pages": [], "leftFrom": "" };
			} else if (arrayLen(current.pages)) {
				current.pages[arrayLen(current.pages)].secondsToNext = dateDiff("s", lastTime, q.Date);
			}
			pageAddress = toString(q.PageUrl ?: "");
			// The log calls index.cfm?mode=category&categoryId=5 the home page too: the address that was kept says otherwise.
			isHome = isBoolean(q.VisitingHomePage) and q.VisitingHomePage and not reFindNoCase("[?&]mode=", pageAddress);
			page = { "time": textTime(q.Date), "secondsToNext": "", "url": pageAddress, "postId": val(q.PostRef ?: 0),
				"title": len(trim(q.PostRef ?: "")) ? (len(toString(q.Title ?: "")) ? toString(q.Title) : "(a post that was deleted)") : (isHome ? "Home page" : (len(pageAddress) ? pageName(pageAddress) : "Another page (its address is kept while Visitor paths are on)")),
				"kind": len(trim(q.PostRef ?: "")) ? "post" : (isHome ? "home" : "page") };
			arrayAppend(current.pages, page);
			current.end = textTime(q.Date);
			current.minutes = dateDiff("n", parseTextTime(current.start), q.Date);
			current.leftFrom = page.title;
			lastTime = q.Date;
			lastVisitor = int(q.AnonymousUserRef);
		}
		if (structCount(current)) { arrayAppend(sessions, current); }
		// Newest first.
		result.sessions = sessions;
		arraySort(result.sessions, function (a, b) { return compare(b.start, a.start); });
		return result;
	}

	private string function pageName(required string pageUrl) output="false" hint="A readable name for a page address: /blog/index.cfm/category/coldfusion is Category: coldfusion." {
		var path = reReplace(listFirst(arguments.pageUrl, "?"), "^.*?index\.cfm/?", "");
		var query = listLen(arguments.pageUrl, "?") gt 1 ? listRest(arguments.pageUrl, "?") : "";
		if (reFindNoCase("^(category|tag)/", path)) {
			return uCase(left(path, 1)) & lCase(mid(listFirst(path, "/"), 2, 50)) & ": " & listRest(path, "/");
		}
		if (reFindNoCase("(^|&)(search|q)=", query)) {
			return "Search: " & reReplace(reReplaceNoCase(query, "^.*?(?:search|q)=([^&]*).*$", "\1"), "\+", " ", "all");
		}
		return len(path) ? path : arguments.pageUrl;
	}

	private array function arrayFilterText(required array list) output="false" {
		var out = [];
		var item = "";
		for (item in arguments.list) {
			if (len(trim(item))) { arrayAppend(out, trim(item)); }
		}
		return out;
	}

	private string function textTime(required date d) output="false" hint="yyyy-mm-dd hh:mm:ss, built by hand so every engine gives the same text." {
		return year(arguments.d) & "-" & right("0" & month(arguments.d), 2) & "-" & right("0" & day(arguments.d), 2) & " " & right("0" & hour(arguments.d), 2) & ":" & right("0" & minute(arguments.d), 2) & ":" & right("0" & second(arguments.d), 2);
	}

	private date function parseTextTime(required string s) output="false" {
		return createDateTime(val(mid(arguments.s, 1, 4)), val(mid(arguments.s, 6, 2)), val(mid(arguments.s, 9, 2)), val(mid(arguments.s, 12, 2)), val(mid(arguments.s, 15, 2)), val(mid(arguments.s, 18, 2)));
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}
}
