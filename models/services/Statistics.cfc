/*
	Statistics (2026-12-17, owner: "enhanced statistics and charting", from the 5.x roadmap: "A Traffic page with real charts: visits
	and reads over time, popular posts and where visitors come from, with zoom and date ranges, read from a small daily summary so a
	year of history stays fast").

	The visitor log keeps whole months only (Blog Options, months to keep the visitor log), so a year of history isn't in it. Each day
	is added up once, after it ends, into StatDaily, and the log can then lose it without the charts losing it:

		StatKind  StatKey               People                Visits              ReadCount            Bots
		total     (empty)               people that day       pages they opened   posts they read      bot visitors that day
		post      the post's id         people who read it    -                   reads                -
		source    the site (google.com; people from it      their visits        -                    -
		          empty is straight in)
		country   US|United States      people from there     their visits        -                    -
		hour      0 to 23               -                     visits that hour    -                    -

	People are each visitor once a day, bots left out, as the admin home and Traffic Sources count them. Added up over a week or a
	month, someone who comes back on another day counts again: the window says so. A total row is written for every day added up,
	even a day with no visits, so it is also the mark that the day is done.

	rollUp() adds up the days not done yet, oldest first, for a few seconds at a time. It runs before the daily log tidy deletes old
	visits (Visitors.cfc cleanUpLogs, which then deletes no day that isn't added up yet) and, in the background, when the Statistics
	window (138, admin/adminInterface/statistics.cfm) asks for the numbers. Today isn't over, so it is worked out from the log each
	time (kept for five minutes) and never saved.

	Engagement (comments, likes, subscribers, fediverse followers) comes straight from their own tables, which are never tidied away.

	The table is made with raw SQL the first time it's needed (DatabaseUpdater.cfc createTableIfMissing), like FileLog and
	PluginRecord, so no ORM reload and no database step are needed.
*/
component output="false" hint="The Statistics window's numbers: the daily summary of the visitor log (StatDaily), and engagement." {

	public any function init() output="false" {
		return this;
	}

	/* ****************************************************************************************************************
		The daily summary
	***************************************************************************************************************** */

	public void function ensureTable() output="false" hint="Creates StatDaily and its index the first time they're needed, once per application start." {
		var updater = "";
		if (structKeyExists(application, "statDailyTableReady")) {
			return;
		}
		lock name="galaxieStatDailyTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "statDailyTableReady")) {
				updater = createObject("component", application.modelsComponentPath & ".DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				// ReadCount, not Reads: READS is a reserved word on MySQL and MariaDB.
				updater.createTableIfMissing("StatDaily", {
					sqlServer: "CREATE TABLE StatDaily (StatDailyId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, StatDay DATE NOT NULL, StatKind VARCHAR(16) NOT NULL, StatKey NVARCHAR(255) NOT NULL, People INT NOT NULL, Visits INT NOT NULL, ReadCount INT NOT NULL, Bots INT NOT NULL)",
					mySql: "CREATE TABLE StatDaily (StatDailyId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, StatDay DATE NOT NULL, StatKind VARCHAR(16) NOT NULL, StatKey VARCHAR(255) NOT NULL, People INT NOT NULL, Visits INT NOT NULL, ReadCount INT NOT NULL, Bots INT NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE StatDaily (StatDailyId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, StatDay DATE NOT NULL, StatKind VARCHAR(16) NOT NULL, StatKey VARCHAR(255) NOT NULL, People INT NOT NULL, Visits INT NOT NULL, ReadCount INT NOT NULL, Bots INT NOT NULL)"
				});
				try {
					updater.ensureIndexes([ { name: "IX_StatDaily_Day", table: "StatDaily", columns: [ { name: "BlogRef" }, { name: "StatDay" }, { name: "StatKind" } ] } ]);
				} catch (any indexError) {
					cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "StatDaily index not made: #indexError.message#");
				}
				application.statDailyTableReady = true;
			}
		}
	}

	public struct function rollUp(numeric secondsBudget = 20) output="false"
			hint="Adds up the days not added up yet, oldest first, until yesterday or until the time is up. One at a time for the whole blog. Returns { doneThrough (the last day added up, or empty), pending (days still to do) }." {
		var deadline = dateAdd("s", arguments.secondsBudget, now());
		var theDay = "";
		var lastDay = yesterday();
		var status = {};
		ensureTable();
		lock name="galaxieStatRollUp_#application.applicationName#" type="exclusive" timeout="1" throwontimeout="false" {
			theDay = firstDayToDo();
			while (isDate(theDay) and dateCompare(theDay, lastDay, "d") lte 0 and dateCompare(now(), deadline) lt 0) {
				saveDay(theDay, computeDay(theDay, dateAdd("d", 1, theDay)));
				theDay = dateAdd("d", 1, theDay);
			}
			if (dateCompare(now(), deadline) lt 0) {
				backfillGeo(deadline);
			}
		}
		status = rollUpStatus();
		return status;
	}

	public struct function rollUpStatus() output="false" hint="{ doneThrough: the last day added up (yyyy-mm-dd, or empty), pending: how many days up to yesterday are still to do, firstDay: the first day added up }." {
		var theDay = "";
		var q = "";
		var result = { "doneThrough": "", "pending": 0, "firstDay": "", "geoPending": 0 };
		ensureTable();
		q = queryExecute("SELECT MIN(StatDay) AS FirstDay, MAX(StatDay) AS LastDay FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'total'",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		if (isDate(q.LastDay)) {
			result.doneThrough = ymd(q.LastDay);
			result.firstDay = ymd(q.FirstDay);
		}
		theDay = firstDayToDo();
		if (isDate(theDay) and dateCompare(theDay, yesterday(), "d") lte 0) {
			result.pending = dateDiff("d", theDay, yesterday()) + 1;
		}
		result.geoPending = geoPending();
		return result;
	}

	public void function rollUpInBackground() output="false" hint="Starts rollUp in a thread when days are waiting and none is running (the Statistics window asks for the numbers)." {
		if (structKeyExists(application, "statRollUpStarted") and dateDiff("s", application.statRollUpStarted, now()) lt 60) {
			return;
		}
		application.statRollUpStarted = now();
		thread action="run" name="galaxieStatRollUp_#createUUID()#" {
			try {
				application.blog.getStatistics().rollUp(45);
			} catch (any cfcatch) {
				cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Statistics: the daily summary could not be added up: #cfcatch.message#");
			}
		}
	}

	public any function summarizedBefore() output="false" hint="The start of the first day that isn't added up yet: the log tidy keeps every visit from then on. Empty when nothing is in the log." {
		var theDay = firstDayToDo();
		return isDate(theDay) ? theDay : "";
	}

	private any function firstDayToDo() output="false" hint="The first day to add up: the day after the last one done, or the first day in the visitor log. Never before the log's first day (days the log no longer has are not made up as zeros). Empty when the log is empty." {
		var q = queryExecute("SELECT MAX(StatDay) AS LastDay FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'total'",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		var first = queryExecute("SELECT MIN(#application.sqlDate#) AS FirstVisit FROM VisitorLog", {}, { datasource = application.dsn });
		var theDay = "";
		if (not isDate(first.FirstVisit)) {
			return isDate(q.LastDay) ? dateAdd("d", 1, dayOf(q.LastDay)) : "";
		}
		theDay = dayOf(first.FirstVisit);
		if (isDate(q.LastDay) and dateCompare(dateAdd("d", 1, dayOf(q.LastDay)), theDay, "d") gt 0) {
			theDay = dateAdd("d", 1, dayOf(q.LastDay));
		}
		return theDay;
	}

	public struct function computeDay(required date fromTime, required date toTime) output="false"
			hint="Adds up the visitor log from fromTime up to (not including) toTime: { total: { people, visits, reads, bots }, posts: { id: { people, reads } }, sources: { site: { people, visits } }, countries: { 'CC|Name': { people, visits } }, hours: [24 visits] }." {
		var people = "(a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)";
		var params = { since = { value = arguments.fromTime, cfsqltype = "cf_sql_timestamp" }, until = { value = arguments.toTime, cfsqltype = "cf_sql_timestamp" } };
		var where = "v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until";
		var result = { "total": { "people": 0, "visits": 0, "reads": 0, "bots": 0 }, "posts": {}, "sources": {}, "countries": {}, "hours": [], "regions": {}, "cities": {} };
		var q = "";
		var row = {};
		var h = 0;
		for (h = 1; h lte 24; h++) {
			arrayAppend(result.hours, 0);
		}

		var fromWhere = "FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef WHERE #where#";
		if ((application.databaseType ?: "") eq "apacheDerby") {
			// Apache Derby allows one COUNT(DISTINCT) in a query (2026-12-21): the bots are counted in a second one-row query, joined in.
			q = queryExecute("
				SELECT t.People, t.Visits, t.ReadCount, b.Bots FROM (
					SELECT COUNT(DISTINCT CASE WHEN #people# THEN v.AnonymousUserRef END) AS People,
					SUM(CASE WHEN #people# THEN 1 ELSE 0 END) AS Visits,
					SUM(CASE WHEN #people# AND v.PostRef IS NOT NULL THEN 1 ELSE 0 END) AS ReadCount #fromWhere#) t,
					(SELECT COUNT(DISTINCT CASE WHEN a.IsBot = #application.sqlTrue# THEN v.AnonymousUserRef END) AS Bots #fromWhere#) b", params, { datasource = application.dsn });
		} else {
		q = queryExecute("
			SELECT
				COUNT(DISTINCT CASE WHEN #people# THEN v.AnonymousUserRef END) AS People,
				SUM(CASE WHEN #people# THEN 1 ELSE 0 END) AS Visits,
				SUM(CASE WHEN #people# AND v.PostRef IS NOT NULL THEN 1 ELSE 0 END) AS ReadCount,
				COUNT(DISTINCT CASE WHEN a.IsBot = #application.sqlTrue# THEN v.AnonymousUserRef END) AS Bots
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE #where#", params, { datasource = application.dsn });
		}
		result.total = { "people": val(q.People), "visits": val(q.Visits), "reads": val(q.ReadCount), "bots": val(q.Bots) };
		if (result.total.visits eq 0) {
			return result;
		}

		q = queryExecute("
			SELECT v.PostRef, COUNT(DISTINCT v.AnonymousUserRef) AS People, COUNT(*) AS ReadCount
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE #where# AND v.PostRef IS NOT NULL AND #people#
			GROUP BY v.PostRef", params, { datasource = application.dsn });
		cfloop(query="q") {
			result.posts[toString(int(q.PostRef))] = { "people": val(q.People), "reads": val(q.ReadCount) };
		}

		// Where people came from, counted as Traffic Sources counts them (AdminHome.cfc getTrafficSources), for this one day.
		for (row in application.blog.getAdminHome().getTrafficSources(fromDate = arguments.fromTime, toDate = arguments.toTime, withTopPost = false).rows) {
			result.sources[left(row.site, 255)] = { "people": val(row.people), "visits": val(row.visits) };
		}

		// Countries, from the Visitor locations plugin's columns. Before the 2026-12-16 update the columns aren't there: no countries.
		try {
			q = queryExecute("
				SELECT i.CountryCode, MAX(i.Country) AS Country, COUNT(DISTINCT v.AnonymousUserRef) AS People, COUNT(*) AS Visits
				FROM VisitorLog v JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef JOIN IpAddress i ON i.IpAddressId = a.IpAddressRef
				WHERE #where# AND #people# AND i.CountryCode IS NOT NULL AND i.CountryCode #application.sqlNotBlank#
				GROUP BY i.CountryCode", params, { datasource = application.dsn });
			cfloop(query="q") {
				result.countries[left(uCase(q.CountryCode) & "|" & toString(q.Country ?: ""), 255)] = { "people": val(q.People), "visits": val(q.Visits) };
			}
		} catch (database countryError) {}

		// Regions and cities (2026-12-20, owner: "add states and cities to the charts"), for the Countries drill-down.
		structAppend(result, computeGeo(arguments.fromTime, arguments.toTime), true);

		// Visits by hour (the blog's time, as VisitorLog.Date is). Only the times come back, so this works on every database.
		q = queryExecute("
			SELECT v.#application.sqlDate# AS VisitTime
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE #where# AND #people#", params, { datasource = application.dsn });
		cfloop(query="q") {
			if (isDate(q.VisitTime)) {
				h = hour(q.VisitTime) + 1;
				result.hours[h] = result.hours[h] + 1;
			}
		}
		return result;
	}

	private void function saveDay(required date statDay, required struct data) output="false" hint="Replaces the day's rows with these (so adding a day up twice is harmless)." {
		var rows = [];
		var key = "";
		var h = 0;
		var batch = [];
		var sql = "";
		var params = [];
		var row = [];
		var i = 0;
		arrayAppend(rows, [ "total", "", arguments.data.total.people, arguments.data.total.visits, arguments.data.total.reads, arguments.data.total.bots ]);
		for (key in arguments.data.posts) {
			arrayAppend(rows, [ "post", key, arguments.data.posts[key].people, 0, arguments.data.posts[key].reads, 0 ]);
		}
		for (key in arguments.data.sources) {
			arrayAppend(rows, [ "source", key, arguments.data.sources[key].people, arguments.data.sources[key].visits, 0, 0 ]);
		}
		for (key in arguments.data.countries) {
			arrayAppend(rows, [ "country", key, arguments.data.countries[key].people, arguments.data.countries[key].visits, 0, 0 ]);
		}
		for (h = 1; h lte 24; h++) {
			if (arguments.data.hours[h] gt 0) {
				arrayAppend(rows, [ "hour", toString(h - 1), 0, arguments.data.hours[h], 0, 0 ]);
			}
		}
		arrayAppend(rows, geoRows(arguments.data), true);
		transaction {
			queryExecute("DELETE FROM StatDaily WHERE BlogRef = :blogId AND StatDay = :statDay", {
				blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, statDay = { value = arguments.statDay, cfsqltype = "cf_sql_date" }
			}, { datasource = application.dsn });
			insertRows(arguments.statDay, rows);
		}
	}

	private void function insertRows(required date statDay, required array rows) output="false" {
		var batch = [];
		var sql = "";
		var params = [];
		var row = [];
		var i = 0;
			// 150 rows a statement: 1,200 parameters, under SQL Server's 2,100.
			for (i = 1; i lte arrayLen(arguments.rows); i += 150) {
				batch = arraySlice(arguments.rows, i, min(150, arrayLen(arguments.rows) - i + 1));
				sql = "INSERT INTO StatDaily (BlogRef, StatDay, StatKind, StatKey, People, Visits, ReadCount, Bots) VALUES ";
				params = [];
				for (row in batch) {
					sql &= (arrayLen(params) ? ", " : "") & "(?, ?, ?, ?, ?, ?, ?, ?)";
					arrayAppend(params, { value = blogId(), cfsqltype = "cf_sql_integer" });
					arrayAppend(params, { value = arguments.statDay, cfsqltype = "cf_sql_date" });
					arrayAppend(params, { value = row[1], cfsqltype = "cf_sql_varchar" });
					arrayAppend(params, { value = row[2], cfsqltype = "cf_sql_varchar" });
					arrayAppend(params, { value = int(row[3]), cfsqltype = "cf_sql_integer" });
					arrayAppend(params, { value = int(row[4]), cfsqltype = "cf_sql_integer" });
					arrayAppend(params, { value = int(row[5]), cfsqltype = "cf_sql_integer" });
					arrayAppend(params, { value = int(row[6]), cfsqltype = "cf_sql_integer" });
				}
				queryExecute(sql, params, { datasource = application.dsn });
			}
	}

	public struct function computeGeo(required date fromTime, required date toTime) output="false"
			hint="Regions ('CC|Region') and cities ('CC|Region|City', the 200 with the most people) from fromTime up to toTime: { regions: { key: { people, visits } }, cities: {...} }. Empty before the Visitor locations columns are there." {
		var people = "(a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)";
		var params = { since = { value = arguments.fromTime, cfsqltype = "cf_sql_timestamp" }, until = { value = arguments.toTime, cfsqltype = "cf_sql_timestamp" } };
		var fromSql = "FROM VisitorLog v JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef JOIN IpAddress i ON i.IpAddressId = a.IpAddressRef
				WHERE v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until AND #people# AND i.CountryCode IS NOT NULL AND i.CountryCode #application.sqlNotBlank#";
		var result = { "regions": {}, "cities": {} };
		var q = "";
		var n = 0;
		try {
			q = queryExecute("SELECT i.CountryCode, i.Region, COUNT(DISTINCT v.AnonymousUserRef) AS People, COUNT(*) AS Visits #fromSql# GROUP BY i.CountryCode, i.Region", params, { datasource = application.dsn });
			cfloop(query="q") {
				result.regions[left(uCase(q.CountryCode) & "|" & trim(toString(q.Region ?: "")), 255)] = { "people": val(q.People), "visits": val(q.Visits) };
			}
			q = queryExecute("SELECT i.CountryCode, i.Region, i.City, COUNT(DISTINCT v.AnonymousUserRef) AS People, COUNT(*) AS Visits #fromSql# GROUP BY i.CountryCode, i.Region, i.City ORDER BY People DESC, Visits DESC", params, { datasource = application.dsn });
			cfloop(query="q") {
				n++;
				if (n gt 200) {
					break;
				}
				result.cities[left(uCase(q.CountryCode) & "|" & trim(toString(q.Region ?: "")) & "|" & trim(toString(q.City ?: "")), 255)] = { "people": val(q.People), "visits": val(q.Visits) };
			}
		} catch (database geoError) {}
		return result;
	}

	private numeric function backfillGeo(required date deadline) output="false"
			hint="Adds regions and cities to the days added up before they were kept (2026-12-20), while the visitor log still has the day. Returns how many such days are left." {
		var logStart = logFrom();
		var q = "";
		var data = {};
		var rows = [];
		var key = "";
		var remaining = 0;
		if (not len(logStart)) {
			return 0;
		}
		q = queryExecute("SELECT t.StatDay FROM StatDaily t WHERE t.BlogRef = :blogId AND t.StatKind = 'total' AND t.StatDay >= :logStart
			AND NOT EXISTS (SELECT 1 FROM StatDaily g WHERE g.BlogRef = t.BlogRef AND g.StatDay = t.StatDay AND g.StatKind = 'geodone') ORDER BY t.StatDay", {
			blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, logStart = { value = parseYmd(logStart), cfsqltype = "cf_sql_date" }
		}, { datasource = application.dsn });
		remaining = q.recordCount;
		cfloop(query="q") {
			if (dateCompare(now(), arguments.deadline) gte 0) {
				break;
			}
			data = computeGeo(dayOf(q.StatDay), dateAdd("d", 1, dayOf(q.StatDay)));
			rows = geoRows(data);
			transaction {
				queryExecute("DELETE FROM StatDaily WHERE BlogRef = :blogId AND StatDay = :statDay AND StatKind IN ('region', 'city', 'geodone')", {
					blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, statDay = { value = dayOf(q.StatDay), cfsqltype = "cf_sql_date" }
				}, { datasource = application.dsn });
				insertRows(dayOf(q.StatDay), rows);
			}
			remaining--;
		}
		return remaining;
	}

	private numeric function geoPending() output="false" hint="Days added up without regions and cities that the visitor log still has (backfillGeo does them)." {
		var logStart = logFrom();
		var q = "";
		if (not len(logStart)) {
			return 0;
		}
		q = queryExecute("SELECT COUNT(*) AS Days FROM StatDaily t WHERE t.BlogRef = :blogId AND t.StatKind = 'total' AND t.StatDay >= :logStart
			AND NOT EXISTS (SELECT 1 FROM StatDaily g WHERE g.BlogRef = t.BlogRef AND g.StatDay = t.StatDay AND g.StatKind = 'geodone')", {
			blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, logStart = { value = parseYmd(logStart), cfsqltype = "cf_sql_date" }
		}, { datasource = application.dsn });
		return val(q.Days);
	}

	private array function geoRows(required struct data) output="false" hint="The region and city rows of a day, and its geodone mark (written even when there are none, so the day isn't done again)." {
		var rows = [];
		var key = "";
		for (key in arguments.data.regions ?: {}) {
			arrayAppend(rows, [ "region", key, arguments.data.regions[key].people, arguments.data.regions[key].visits, 0, 0 ]);
		}
		for (key in arguments.data.cities ?: {}) {
			arrayAppend(rows, [ "city", key, arguments.data.cities[key].people, arguments.data.cities[key].visits, 0, 0 ]);
		}
		arrayAppend(rows, [ "geodone", "", 0, 0, 0, 0 ]);
		return rows;
	}

	private struct function todaySoFar() output="false" hint="Today so far, from the log (kept for five minutes). Not named today(): the toDay arguments would hide it (names ignore case)." {
		var cacheKey = "galaxieStatToday" & blogId();
		var start = dayOf(application.blog.blogNow());
		if (structKeyExists(application, cacheKey) and dateDiff("n", application[cacheKey].made, now()) lt 5 and application[cacheKey].day eq ymd(start)) {
			return application[cacheKey].data;
		}
		application[cacheKey] = { made = now(), day = ymd(start), data = computeDay(start, dateAdd("d", 1, start)) };
		return application[cacheKey].data;
	}

	/* ****************************************************************************************************************
		What the Statistics window shows
	***************************************************************************************************************** */

	public struct function getStatistics(required string fromDay, required string toDay, string grain = "") output="false"
			hint="Everything the Statistics window draws for fromDay to toDay (yyyy-mm-dd, both included). grain is day, week or month; empty picks one for the length." {
		var range = makeRange(arguments.fromDay, arguments.toDay, arguments.grain);
		var prev = makeRange(ymd(dateAdd("d", -range.days, range.from)), ymd(dateAdd("d", -1, range.from)), range.grain);
		var status = rollUpStatus();
		var withToday = dateCompare(range.to, dayOf(application.blog.blogNow()), "d") gte 0;
		var live = withToday ? todaySoFar() : {};
		var result = {};
		var firstDay = "";
		var buckets = bucketList(range);
		var index = bucketIndex(buckets);
		var prevBuckets = bucketList(prev);
		var prevIndex = bucketIndex(prevBuckets);
		var q = "";
		var b = 0;
		var key = "";
		var site = "";
		var type = "";
		var sites = {};
		var siteRows = [];
		var engines = {};
		var engineRows = [];
		var posts = {};
		var postRows = [];
		var countries = {};
		var countryRows = [];
		var hours = [];
		var w = 0;
		var h = 0;
		var ids = [];
		var titles = {};
		var p = "";
		var adminHome = application.blog.getAdminHome();
		var types = [ "Search", "Social", "Other site", "Straight in" ];
		var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, since = { value = range.from, cfsqltype = "cf_sql_date" }, until = { value = range.to, cfsqltype = "cf_sql_date" } };

		if (status.pending gt 0 or status.geoPending gt 0) {
			rollUpInBackground();
		}
		for (b in buckets) {
			b.people = 0; b.visits = 0; b.reads = 0; b.bots = 0;
			b.sources = { "Search": 0, "Social": 0, "Other site": 0, "Straight in": 0 };
			b.engines = {};
			b.comments = 0; b.likes = 0; b.subscribers = 0; b.followers = 0;
		}
		for (b in prevBuckets) {
			b.people = 0; b.visits = 0; b.reads = 0;
		}
		// Weekday (1 Monday ... 7 Sunday) by hour.
		for (w = 1; w lte 7; w++) {
			arrayAppend(hours, []);
			for (h = 1; h lte 24; h++) {
				arrayAppend(hours[w], 0);
			}
		}

		// People, visits, reads and bots by day, this period and the one before.
		q = queryExecute("SELECT StatDay, People, Visits, ReadCount, Bots FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'total' AND StatDay >= :since AND StatDay <= :until",
			params, { datasource = application.dsn });
		cfloop(query="q") {
			b = buckets[index[bucketKey(q.StatDay, range.grain)]];
			b.people += val(q.People); b.visits += val(q.Visits); b.reads += val(q.ReadCount); b.bots += val(q.Bots);
		}
		q = queryExecute("SELECT StatDay, People, Visits, ReadCount FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'total' AND StatDay >= :since AND StatDay <= :until",
			{ blogId = params.blogId, since = { value = prev.from, cfsqltype = "cf_sql_date" }, until = { value = prev.to, cfsqltype = "cf_sql_date" } }, { datasource = application.dsn });
		cfloop(query="q") {
			b = prevBuckets[prevIndex[bucketKey(q.StatDay, prev.grain)]];
			b.people += val(q.People); b.visits += val(q.Visits); b.reads += val(q.ReadCount);
		}

		// Sources: each site's people and visits, and the people from each type of site in each bucket.
		q = queryExecute("SELECT StatDay, StatKey, People, Visits FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'source' AND StatDay >= :since AND StatDay <= :until",
			params, { datasource = application.dsn });
		cfloop(query="q") {
			addSource(sites, buckets[index[bucketKey(q.StatDay, range.grain)]], toString(q.StatKey), val(q.People), val(q.Visits), adminHome);
		}

		// Posts and countries over the whole period.
		q = queryExecute("SELECT StatKey, SUM(People) AS People, SUM(ReadCount) AS ReadCount FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'post' AND StatDay >= :since AND StatDay <= :until GROUP BY StatKey",
			params, { datasource = application.dsn });
		cfloop(query="q") {
			posts[toString(q.StatKey)] = { "people": val(q.People), "reads": val(q.ReadCount) };
		}
		q = queryExecute("SELECT StatKey, SUM(People) AS People, SUM(Visits) AS Visits FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'country' AND StatDay >= :since AND StatDay <= :until GROUP BY StatKey",
			params, { datasource = application.dsn });
		cfloop(query="q") {
			countries[toString(q.StatKey)] = { "people": val(q.People), "visits": val(q.Visits) };
		}
		q = queryExecute("SELECT StatDay, StatKey, Visits FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'hour' AND StatDay >= :since AND StatDay <= :until",
			params, { datasource = application.dsn });
		cfloop(query="q") {
			w = weekdayOf(q.StatDay);
			h = val(q.StatKey) + 1;
			if (h ge 1 and h le 24) {
				hours[w][h] += val(q.Visits);
			}
		}

		// Today, from the log.
		if (withToday) {
			b = buckets[index[bucketKey(dayOf(application.blog.blogNow()), range.grain)]];
			b.people += live.total.people; b.visits += live.total.visits; b.reads += live.total.reads; b.bots += live.total.bots;
			for (key in live.sources) {
				addSource(sites, b, key, live.sources[key].people, live.sources[key].visits, adminHome);
			}
			for (key in live.posts) {
				if (not structKeyExists(posts, key)) { posts[key] = { "people": 0, "reads": 0 }; }
				posts[key].people += live.posts[key].people;
				posts[key].reads += live.posts[key].reads;
			}
			for (key in live.countries) {
				if (not structKeyExists(countries, key)) { countries[key] = { "people": 0, "visits": 0 }; }
				countries[key].people += live.countries[key].people;
				countries[key].visits += live.countries[key].visits;
			}
			w = weekdayOf(application.blog.blogNow());
			for (h = 1; h lte 24; h++) {
				hours[w][h] += live.hours[h];
			}
		}

		// The top sites, posts and countries.
		for (site in sites) {
			arrayAppend(siteRows, sites[site]);
		}
		arraySort(siteRows, function (a, b) { return b.people neq a.people ? b.people - a.people : b.visits - a.visits; });
		siteRows = firstOf(siteRows, 15);
		// Each search engine, its country sites together (google.com and google.co.uk are Google), for the Search engines chart (2026-12-19).
		for (site in sites) {
			if (sites[site].type eq "Search") {
				key = engineName(site);
				if (not structKeyExists(engines, key)) { engines[key] = { "name": key, "people": 0, "visits": 0 }; }
				engines[key].people += sites[site].people;
				engines[key].visits += sites[site].visits;
			}
		}
		for (key in engines) {
			arrayAppend(engineRows, engines[key]);
		}
		arraySort(engineRows, function (a, b) { return b.people neq a.people ? b.people - a.people : b.visits - a.visits; });
		for (key in posts) {
			arrayAppend(postRows, { "postId": val(key), "title": "", "isPage": false, "people": posts[key].people, "reads": posts[key].reads });
		}
		arraySort(postRows, function (a, b) { return b.reads neq a.reads ? b.reads - a.reads : b.people - a.people; });
		postRows = firstOf(postRows, 10);
		for (p in postRows) {
			arrayAppend(ids, javaCast("int", p.postId));
		}
		if (arrayLen(ids)) {
			for (p in ormExecuteQuery("SELECT Post.PostId, Post.Title, Post.IsPage FROM Post as Post WHERE Post.PostId IN (:ids)", { ids = ids })) {
				titles[toString(p[1])] = { "title": toString(p[2] ?: ""), "isPage": isBoolean(p[3] ?: "") and p[3] };
			}
		}
		for (p in postRows) {
			if (structKeyExists(titles, toString(p.postId))) {
				p.title = titles[toString(p.postId)].title;
				p.isPage = titles[toString(p.postId)].isPage;
			} else {
				p.title = "(a post that was deleted)";
			}
		}
		for (key in countries) {
			arrayAppend(countryRows, { "countryCode": listFirst(key, "|"), "country": listLen(key, "|") gt 1 ? listRest(key, "|") : listFirst(key, "|"), "people": countries[key].people, "visits": countries[key].visits });
		}
		arraySort(countryRows, function (a, b) { return b.people neq a.people ? b.people - a.people : b.visits - a.visits; });
		countryRows = firstOf(countryRows, 15);

		addEngagement(buckets, index, range);

		result = {
			"from": ymd(range.from),
			"to": ymd(range.to),
			"grain": range.grain,
			"days": range.days,
			"previousFrom": ymd(prev.from),
			"previousTo": ymd(prev.to),
			"previousPartial": false,
			"summary": status,
			"logFrom": logFrom(),
			"buckets": [],
			"previous": [],
			"sites": siteRows,
			"engines": engineRows,
			"posts": postRows,
			"countries": countryRows,
			"hours": hours,
			"totals": { "people": 0, "visits": 0, "reads": 0, "bots": 0, "comments": 0, "likes": 0, "subscribers": 0, "followers": 0, "uniquePeople": uniquePeople(range) },
			"previousTotals": { "people": 0, "visits": 0, "reads": 0 },
			"sourceTotals": { "Search": 0, "Social": 0, "Other site": 0, "Straight in": 0 },
			"hasGeo": structCount(countries) gt 0,
			"hasFediverse": false
		};
		for (b in buckets) {
			arrayAppend(result.buckets, { "key": b.key, "label": b.label, "from": ymd(b.from), "people": b.people, "visits": b.visits, "reads": b.reads, "bots": b.bots,
				"sources": b.sources, "engines": b.engines, "comments": b.comments, "likes": b.likes, "subscribers": b.subscribers, "followers": b.followers });
			for (key in [ "people", "visits", "reads", "bots", "comments", "likes", "subscribers", "followers" ]) {
				result.totals[key] += b[key];
			}
			for (type in types) {
				result.sourceTotals[type] += b.sources[type];
			}
		}
		for (b in prevBuckets) {
			arrayAppend(result.previous, { "label": b.label, "people": b.people, "visits": b.visits, "reads": b.reads });
			result.previousTotals.people += b.people;
			result.previousTotals.visits += b.visits;
			result.previousTotals.reads += b.reads;
		}
		result.hasFediverse = fediverseOn();
		// The period before starts before the first day with any numbers (yyyy-mm-dd, so the text compares as dates): no fair comparison.
		firstDay = result.logFrom;
		if (len(status.firstDay) and (not len(firstDay) or compare(status.firstDay, firstDay) lt 0)) {
			firstDay = status.firstDay;
		}
		result.previousPartial = (not len(firstDay) or compare(result.previousFrom, firstDay) lt 0);
		return result;
	}

	public struct function getPostSeries(required numeric postId, required string fromDay, required string toDay, string grain = "") output="false"
			hint="One post's people and reads in each bucket of the period: { title, buckets: [{ label, people, reads }] }." {
		var range = makeRange(arguments.fromDay, arguments.toDay, arguments.grain);
		var buckets = bucketList(range);
		var index = bucketIndex(buckets);
		var b = {};
		var q = "";
		var live = {};
		var key = toString(int(arguments.postId));
		var post = ormExecuteQuery("SELECT Post.Title FROM Post as Post WHERE Post.PostId = :id", { id = javaCast("int", int(arguments.postId)) });
		var result = { "postId": int(arguments.postId), "title": arrayLen(post) ? toString(post[1] ?: "") : "", "grain": range.grain, "buckets": [] };
		for (b in buckets) {
			b.people = 0; b.reads = 0;
		}
		q = queryExecute("SELECT StatDay, People, ReadCount FROM StatDaily WHERE BlogRef = :blogId AND StatKind = 'post' AND StatKey = :postKey AND StatDay >= :since AND StatDay <= :until", {
			blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, postKey = { value = key, cfsqltype = "cf_sql_varchar" },
			since = { value = range.from, cfsqltype = "cf_sql_date" }, until = { value = range.to, cfsqltype = "cf_sql_date" }
		}, { datasource = application.dsn });
		cfloop(query="q") {
			b = buckets[index[bucketKey(q.StatDay, range.grain)]];
			b.people += val(q.People);
			b.reads += val(q.ReadCount);
		}
		if (dateCompare(range.to, dayOf(application.blog.blogNow()), "d") gte 0) {
			live = todaySoFar();
			if (structKeyExists(live.posts, key)) {
				b = buckets[index[bucketKey(dayOf(application.blog.blogNow()), range.grain)]];
				b.people += live.posts[key].people;
				b.reads += live.posts[key].reads;
			}
		}
		for (b in buckets) {
			arrayAppend(result.buckets, { "label": b.label, "from": ymd(b.from), "people": b.people, "reads": b.reads });
		}
		return result;
	}

	/* ****************************************************************************************************************
		Drill-downs (2026-12-20, owner: "a drill down from the countries chart to the details ... drill down charts on the other
		charts as well"). getDrill answers the Statistics window when something on a chart is clicked.
	***************************************************************************************************************** */

	public struct function getDrill(required string kind, required string key, required string fromDay, required string toDay, string grain = "") output="false"
			hint="kind: country (key CC), region (CC|Region), city (CC|Region|City), site (a sourceHost; empty is straight in), engine (Google), type (Search, Social, Other site, Straight in), engagement (comments, likes, subscribers, followers), hour (weekday 1-7|hour 0-23), post (its id). Returns { kind, key, title, grain, buckets: [{ label, from, people, visits }], items: [{ key, name, people, visits, next }], list: [...], note }." {
		var range = makeRange(arguments.fromDay, arguments.toDay, arguments.grain);
		var result = { "kind": lCase(arguments.kind), "key": arguments.key, "title": "", "grain": range.grain, "from": ymd(range.from), "to": ymd(range.to), "buckets": [], "items": [], "list": [], "note": "" };
		var a = {};
		var b = {};
		var k = "";
		var cc = "";
		var parts = [];
		var titles = {};
		switch (result.kind) {
			case "country":
				cc = uCase(left(trim(arguments.key), 2));
				result.key = cc;
				a = aggregate(range, "country", "prefix", cc & "|");
				result.buckets = a.buckets;
				for (k in a.keys) {
					result.title = listLen(k, "|") gt 1 ? listRest(k, "|") : cc;
				}
				if (not len(result.title)) {
					result.title = cc;
				}
				a = aggregate(range, "region", "prefix", cc & "|");
				result.items = itemRows(a.keys, "region", 2);
				result.note = "Regions come from the Visitor locations plugin, from the day they were kept: " & (arrayLen(result.items) ? "click one to see its cities." : "none in this period.");
				break;
			case "region":
				a = aggregate(range, "region", "exact", arguments.key);
				result.buckets = a.buckets;
				parts = listToArray(arguments.key, "|", true);
				result.title = (arrayLen(parts) gt 1 and len(parts[2]) ? parts[2] : "Region not known") & ", " & (arrayLen(parts) ? parts[1] : "");
				a = aggregate(range, "city", "prefix", arguments.key & "|");
				result.items = itemRows(a.keys, "city", 3);
				result.note = "The 200 cities with the most people are kept each day.";
				break;
			case "city":
				a = aggregate(range, "city", "exact", arguments.key);
				result.buckets = a.buckets;
				parts = listToArray(arguments.key, "|", true);
				result.title = (arrayLen(parts) gt 2 and len(parts[3]) ? parts[3] : "City not known") & (arrayLen(parts) gt 1 and len(parts[2]) ? ", " & parts[2] : "") & ", " & parts[1];
				break;
			case "site":
				a = aggregate(range, "source", "exact", arguments.key);
				result.buckets = a.buckets;
				result.title = len(arguments.key) ? arguments.key : "Straight in";
				break;
			case "engine":
				a = aggregate(range, "source", "engine", arguments.key);
				result.buckets = a.buckets;
				result.title = arguments.key;
				result.items = itemRows(a.keys, "site", 0);
				structAppend(result, landingDetail(range, arguments.key), true);
				break;
			case "type":
				a = aggregate(range, "source", "type", arguments.key);
				result.buckets = a.buckets;
				result.title = arguments.key;
				result.items = itemRows(a.keys, "site", 0);
				// Every kind of site, not only Search (2026-12-26, owner: "can you show what pages were visitited instead? ... that would make it
				// consistant with the other charts"): the pages people from it landed on.
				structAppend(result, landingDetail(range, "", arguments.key), true);
				break;
			case "engagement":
				result.list = engagementList(range, lCase(arguments.key));
				titles = { "comments": "Comments", "likes": "Likes", "subscribers": "New subscribers", "followers": "New followers" };
				result.title = structKeyExists(titles, lCase(arguments.key)) ? titles[lCase(arguments.key)] : "";
				break;
			case "hour":
				structAppend(result, slotDetail(range, arguments.key), true);
				break;
			case "post":
				structAppend(result, postDetail(range, isNumeric(arguments.key) ? int(arguments.key) : 0), true);
				break;
			case "visits":
				// A point of People and post reads (2026-12-24, owner: "can you show the pages and posts, and people details when a point is clicked?").
				structAppend(result, logDetail(range, "", {}), true);
				result.title = "People and post reads";
				if (len(logFrom()) and compare(ymd(range.to), logFrom()) lt 0) {
					result.note = "These days have left the visitor log, which starts on " & logFrom() & ": only the totals in the chart are kept.";
				}
				break;
			default:
				result.note = "Nothing to show for this.";
		}
		// The visitors behind it, addresses masked (2026-12-26): every drill-down that comes from the visitor log.
		if (listFindNoCase("country,region,city,site,engine,type,post,hour,visits", result.kind)) {
			structAppend(result, visitorList(range, result.kind, result.kind eq "country" ? result.key : arguments.key, false), true);
		}
		return result;
	}

	private struct function aggregate(required struct range, required string statKind, required string how, required string value) output="false"
			hint="The People and Visits of the StatDaily rows of one kind whose key matches (how: exact, prefix, engine or type), in each bucket and for each key, today from the log. { buckets, keys: { key: { people, visits } } }." {
		var buckets = bucketList(arguments.range);
		var index = bucketIndex(buckets);
		var keys = {};
		var b = {};
		var q = "";
		var key = "";
		var live = {};
		// Two steps: ColdFusion can't see the arguments inside the brackets after a struct literal.
		var liveNames = { "country": "countries", "region": "regions", "city": "cities", "source": "sources" };
		var liveName = liveNames[arguments.statKind];
		var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, statKind = { value = arguments.statKind, cfsqltype = "cf_sql_varchar" },
			since = { value = arguments.range.from, cfsqltype = "cf_sql_date" }, until = { value = arguments.range.to, cfsqltype = "cf_sql_date" } };
		var narrow = "";
		var adminHome = application.blog.getAdminHome();
		var out = [];
		for (b in buckets) {
			b.people = 0; b.visits = 0;
		}
		// Only the country code narrows the query (it has no LIKE wildcards); the rest is matched here.
		if (arguments.how eq "exact" or arguments.how eq "prefix") {
			if (arguments.statKind eq "source") {
				if (application.databaseType eq "oracle" and not len(arguments.value)) {
					// Straight in (no site): Oracle keeps the empty key as NULL.
					narrow = " AND StatKey IS NULL";
				} else {
					narrow = " AND StatKey = :exactKey";
					params.exactKey = { value = arguments.value, cfsqltype = "cf_sql_varchar" };
				}
			} else if (reFind("^[A-Za-z0-9]{2}\|", arguments.value)) {
				narrow = " AND StatKey LIKE :likeKey";
				params.likeKey = { value = left(arguments.value, 3) & "%", cfsqltype = "cf_sql_varchar" };
			}
		}
		q = queryExecute("SELECT StatDay, StatKey, People, Visits FROM StatDaily WHERE BlogRef = :blogId AND StatKind = :statKind AND StatDay >= :since AND StatDay <= :until" & narrow,
			params, { datasource = application.dsn });
		cfloop(query="q") {
			key = toString(q.StatKey);
			if (keyMatches(key, arguments.how, arguments.value, adminHome)) {
				b = buckets[index[bucketKey(q.StatDay, arguments.range.grain)]];
				b.people += val(q.People);
				b.visits += val(q.Visits);
				if (not structKeyExists(keys, key)) { keys[key] = { "people": 0, "visits": 0 }; }
				keys[key].people += val(q.People);
				keys[key].visits += val(q.Visits);
			}
		}
		if (dateCompare(arguments.range.to, dayOf(application.blog.blogNow()), "d") gte 0) {
			live = todaySoFar();
			b = buckets[index[bucketKey(dayOf(application.blog.blogNow()), arguments.range.grain)]];
			for (key in live[liveName] ?: {}) {
				if (keyMatches(key, arguments.how, arguments.value, adminHome)) {
					b.people += live[liveName][key].people;
					b.visits += live[liveName][key].visits;
					if (not structKeyExists(keys, key)) { keys[key] = { "people": 0, "visits": 0 }; }
					keys[key].people += live[liveName][key].people;
					keys[key].visits += live[liveName][key].visits;
				}
			}
		}
		for (b in buckets) {
			arrayAppend(out, { "label": b.label, "from": ymd(b.from), "people": b.people, "visits": b.visits });
		}
		return { buckets = out, keys = keys };
	}

	private boolean function keyMatches(required string key, required string how, required string value, required any adminHome) output="false" {
		switch (arguments.how) {
			case "exact": return arguments.key eq arguments.value;
			case "prefix": return len(arguments.key) gt len(arguments.value) and left(arguments.key, len(arguments.value)) eq arguments.value;
			case "engine": return arguments.adminHome.sourceType(arguments.key) eq "Search" and engineName(arguments.key) eq arguments.value;
			case "type": return arguments.adminHome.sourceType(arguments.key) eq arguments.value;
		}
		return false;
	}

	private array function itemRows(required struct keys, required string next, required numeric namePart) output="false"
			hint="The keys as rows, most people first: { key, name (that part of the key, or the key), people, visits, next (the drill-down a click opens) }." {
		var rows = [];
		var key = "";
		var parts = [];
		var name = "";
		for (key in arguments.keys) {
			parts = listToArray(key, "|", true);
			name = arguments.namePart gt 0 ? (arrayLen(parts) ge arguments.namePart ? parts[arguments.namePart] : "") : key;
			if (not len(name)) {
				name = arguments.namePart eq 2 ? "(region not known)" : (arguments.namePart eq 3 ? "(city not known)" : "Straight in");
			}
			arrayAppend(rows, { "key": key, "name": name, "people": arguments.keys[key].people, "visits": arguments.keys[key].visits, "next": arguments.next });
		}
		arraySort(rows, function (a, b) { return b.people neq a.people ? b.people - a.people : b.visits - a.visits; });
		return firstOf(rows, 100);
	}

	private array function engagementList(required struct range, required string field) output="false" hint="What's behind an engagement column: [{ date, text, post, postId }], newest first, at most 200." {
		var since = arguments.range.from;
		var until = dateAdd("d", 1, arguments.range.to);
		var yes = javaCast("boolean", true);
		var list = [];
		var rows = [];
		var r = [];
		var q = "";
		try {
			switch (arguments.field) {
				case "comments":
					rows = ormExecuteQuery("SELECT c.DatePosted, c.CommentString, p.Title, p.PostId, cm.FullName FROM Comment c JOIN c.PostRef p LEFT JOIN c.CommenterRef cm WHERE c.DatePosted >= :since AND c.DatePosted < :until AND c.Approved = :yes AND (c.Spam = :no OR c.Spam IS NULL) AND (c.Remove = :no OR c.Remove IS NULL) ORDER BY c.DatePosted DESC", { since = since, until = until, yes = yes, no = javaCast("boolean", false) }, false, { maxresults = 200 });
					for (r in rows) {
						arrayAppend(list, { "date": isDate(r[1]) ? dateTimeText(r[1]) : "", "text": left(trim(reReplace(toString(r[2] ?: ""), "<[^>]*>", " ", "all")), 160), "post": toString(r[3] ?: ""), "postId": val(r[4] ?: 0), "who": toString(r[5] ?: "") });
					}
					break;
				case "likes":
					rows = ormExecuteQuery("SELECT r.Date, p.Title, p.PostId FROM PostRating r JOIN r.PostRef p WHERE r.Date >= :since AND r.Date < :until AND r.Helpful = :yes ORDER BY r.Date DESC", { since = since, until = until, yes = yes }, false, { maxresults = 200 });
					for (r in rows) {
						arrayAppend(list, { "date": isDate(r[1]) ? dateTimeText(r[1]) : "", "text": "", "post": toString(r[2] ?: ""), "postId": val(r[3] ?: 0), "who": "" });
					}
					break;
				case "subscribers":
					rows = ormExecuteQuery("SELECT s.Date, s.SubscriberEmail FROM Subscriber s WHERE s.Date >= :since AND s.Date < :until AND s.SubscriberVerified = :yes ORDER BY s.Date DESC", { since = since, until = until, yes = yes }, false, { maxresults = 200 });
					for (r in rows) {
						arrayAppend(list, { "date": isDate(r[1]) ? dateTimeText(r[1]) : "", "text": "", "post": "", "postId": 0, "who": toString(r[2] ?: "") });
					}
					break;
				case "followers":
					q = queryExecute("SELECT Created, RecordKey FROM PluginRecord WHERE BlogRef = :blogId AND PluginName = 'fediverse' AND Kind = 'follower' AND Created >= :since AND Created < :until ORDER BY Created DESC", {
						blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, since = { value = since, cfsqltype = "cf_sql_timestamp" }, until = { value = until, cfsqltype = "cf_sql_timestamp" }
					}, { datasource = application.dsn, maxrows = 200 });
					cfloop(query="q") {
						arrayAppend(list, { "date": isDate(q.Created) ? dateTimeText(q.Created) : "", "text": "", "post": "", "postId": 0, "who": toString(q.RecordKey ?: "") });
					}
					break;
			}
		} catch (any e) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Statistics: the #arguments.field# list could not be read: #e.message#");
		}
		return list;
	}

	private struct function slotDetail(required struct range, required string key) output="false"
			hint="The visits in one weekday and hour of the period (key 1-7|0-23, Monday is 1), from the visitor log: the posts read, the sites people came from and their countries." {
		var w = val(listFirst(arguments.key, "|"));
		var h = listLen(arguments.key, "|") gt 1 ? val(listLast(arguments.key, "|")) : -1;
		var slot = slotWhere(arguments.key);
		var days = [ "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" ];
		var result = { "title": "", "note": "" };
		if (not len(slot.sql)) {
			result.note = "Nothing to show for this.";
			return result;
		}
		result.title = days[w] & "s, " & (h eq 0 ? "12" : (h gt 12 ? h - 12 : h)) & (h lt 12 ? " am" : " pm") & " to " & ((h + 1) mod 24 eq 0 ? "12" : ((h + 1) gt 12 ? h + 1 - 12 : h + 1)) & ((h + 1) lt 12 or (h + 1) eq 24 ? " am" : " pm");
		structAppend(result, logDetail(arguments.range, slot.sql, slot.params), true);
		return result;
	}

	private struct function postDetail(required struct range, required numeric postId) output="false" hint="Where one post's readers came from and their countries, from the visitor log." {
		var result = logDetail(arguments.range, " AND v.PostRef = :postId", { postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } });
		var post = ormExecuteQuery("SELECT Post.Title FROM Post as Post WHERE Post.PostId = :id", { id = javaCast("int", arguments.postId) });
		result["title"] = arrayLen(post) ? toString(post[1] ?: "") : "";
		return result;
	}

	private struct function logDetail(required struct range, required string andSql, required struct extraParams) output="false"
			hint="The visits of the period that match andSql, from the visitor log (bots left out): { visits, posts, sites, countries: [{ key, name, people, visits, next }], note }. Each visitor counts once a day, as the charts count." {
		var params = { since = { value = arguments.range.from, cfsqltype = "cf_sql_timestamp" }, until = { value = dateAdd("d", 1, arguments.range.to), cfsqltype = "cf_sql_timestamp" } };
		var adminHome = application.blog.getAdminHome();
		var logStart = logFrom();
		var q = "";
		var seen = {};
		var posts = {};
		var sites = {};
		var countries = {};
		var titles = {};
		var pages = {};
		var people = {};
		var visits = 0;
		var theDay = "";
		var host = "";
		var key = "";
		var geo = true;
		structAppend(params, arguments.extraParams, true);
		try {
			q = queryExecute("SELECT v.#application.sqlDate#, v.AnonymousUserRef, v.PostRef, v.VisitingHomePage, h.HttpReferrer, i.CountryCode, i.Country, i.City, p.Title
				FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef LEFT JOIN HttpReferrer h ON h.HttpReferrerId = v.HttpReferrerRef
				LEFT JOIN IpAddress i ON i.IpAddressId = a.IpAddressRef LEFT JOIN Post p ON p.PostId = v.PostRef
				WHERE v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)#arguments.andSql#", params, { datasource = application.dsn });
		} catch (database noGeo) {
			geo = false;
			q = queryExecute("SELECT v.#application.sqlDate#, v.AnonymousUserRef, v.PostRef, v.VisitingHomePage, h.HttpReferrer, '' AS CountryCode, '' AS Country, '' AS City, p.Title
				FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef LEFT JOIN HttpReferrer h ON h.HttpReferrerId = v.HttpReferrerRef
				LEFT JOIN Post p ON p.PostId = v.PostRef
				WHERE v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)#arguments.andSql#", params, { datasource = application.dsn });
		}
		cfloop(query="q") {
			visits++;
			theDay = isDate(q.Date) ? ymd(q.Date) : "";
			host = adminHome.sourceHost(q.HttpReferrer ?: "");
			if (len(trim(q.PostRef ?: ""))) {
				countPerson(posts, toString(q.PostRef), q.AnonymousUserRef & "|" & theDay, seen, "p");
				titles[toString(q.PostRef)] = toString(q.Title ?: "");
			} else {
				// Pages that aren't posts (2026-12-24): the home page, and the rest (categories, tags, archives, searches).
				countPerson(pages, isBoolean(q.VisitingHomePage ?: "") and q.VisitingHomePage ? "Home page" : "Another page (a category, tag, archive or search)", q.AnonymousUserRef & "|" & theDay, seen, "g");
			}
			// Each visitor (2026-12-24): their visits and where they were; the visitor's own window has the rest.
			key = toString(q.AnonymousUserRef ?: "");
			if (len(key)) {
				if (not structKeyExists(people, key)) {
					people[key] = { "key": key, "visits": 0, "days": {}, "place": listToArray(trim(toString(q.City ?: "")) & "|" & trim(toString(q.Country ?: "")), "|") };
				}
				people[key].visits++;
				people[key].days[theDay] = true;
			}
			// A page of this blog isn't where they came from (as Traffic Sources counts).
			if (len(host) or not len(trim(q.HttpReferrer ?: ""))) {
				countPerson(sites, host, q.AnonymousUserRef & "|" & theDay, seen, "s");
			}
			if (len(trim(q.CountryCode ?: ""))) {
				countPerson(countries, uCase(q.CountryCode) & "|" & toString(q.Country ?: ""), q.AnonymousUserRef & "|" & theDay, seen, "c");
			}
		}
		var result = { "visits": visits, "posts": [], "pages": [], "people": [], "sites": itemRows(sites, "site", 0), "countries": itemRows(countries, "country", 2), "note": "" };
		for (key in pages) {
			arrayAppend(result.pages, { "key": key, "name": key, "people": pages[key].people, "visits": pages[key].visits });
		}
		arraySort(result.pages, function (a, b) { return b.people - a.people; });
		for (key in people) {
			arrayAppend(result.people, { "key": key, "name": arrayToList(people[key].place, ", "), "people": structCount(people[key].days), "visits": people[key].visits });
		}
		arraySort(result.people, function (a, b) { return b.visits neq a.visits ? b.visits - a.visits : val(a.key) - val(b.key); });
		result["peopleCount"] = arrayLen(result.people);
		result.people = firstOf(result.people, 25);
		for (key in posts) {
			arrayAppend(result.posts, { "key": key, "name": len(titles[key]) ? titles[key] : "(a post that was deleted)", "people": posts[key].people, "visits": posts[key].visits, "next": "post" });
		}
		arraySort(result.posts, function (a, b) { return b.people neq a.people ? b.people - a.people : b.visits - a.visits; });
		result.posts = firstOf(result.posts, 15);
		result.sites = firstOf(result.sites, 15);
		result.countries = firstOf(result.countries, 15);
		for (key in result.countries) {
			key.key = listFirst(key.key, "|");
		}
		if (len(logStart) and compare(ymd(arguments.range.from), logStart) lt 0) {
			result.note = "From the visitor log, which starts on " & logStart & ": earlier days of the period aren't in it.";
		}
		return result;
	}

	private struct function landingDetail(required struct range, required string engine, string type = "Search") output="false"
			hint="Where people from a search engine (empty: any) landed, from the visitor log (2026-12-24, owner: 'when I click on the search engines point, I would like to see the pages and potentially search query if possible'): { landing: [{ name, url, people, visits }], words: [{ name, people, visits }], landingNote }. Search words only where the referring address itself has them: most engines, Google among them, no longer send them." {
		var params = { since = { value = arguments.range.from, cfsqltype = "cf_sql_timestamp" }, until = { value = dateAdd("d", 1, arguments.range.to), cfsqltype = "cf_sql_timestamp" } };
		var adminHome = application.blog.getAdminHome();
		var logStart = logFrom();
		var q = "";
		var seen = {};
		var pages = {};
		var names = {};
		var links = {};
		var words = {};
		var visits = 0;
		var withWords = 0;
		var theDay = "";
		var host = "";
		var key = "";
		var said = "";
		var result = { "landing": [], "words": [], "landingNote": "" };
		q = queryExecute("SELECT v.#application.sqlDate#, v.AnonymousUserRef, v.PostRef, v.VisitingHomePage, h.HttpReferrer, p.Title
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef LEFT JOIN HttpReferrer h ON h.HttpReferrerId = v.HttpReferrerRef
			LEFT JOIN Post p ON p.PostId = v.PostRef
			WHERE v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)", params, { datasource = application.dsn });
		// Straight in counts as the chart does (2026-12-26, AdminHome getTrafficSources): people none of whose visits came from another site. A visit with no visitor recorded is left out: there is no telling where else they came from.
		var cameFrom = {};
		if (arguments.type eq "Straight in") {
			cfloop(query="q") {
				if (len(adminHome.sourceHost(q.HttpReferrer ?: ""))) { cameFrom[toString(q.AnonymousUserRef ?: "")] = true; }
			}
		}
		cfloop(query="q") {
			host = adminHome.sourceHost(q.HttpReferrer ?: "");
			// Straight in: no referrer at all (a page of this blog as referrer is a step inside the site, not where they came from).
			if (arguments.type eq "Straight in" ? (not len(trim(q.HttpReferrer ?: "")) and len(toString(q.AnonymousUserRef ?: "")) and not structKeyExists(cameFrom, toString(q.AnonymousUserRef ?: ""))) : (len(host) and adminHome.sourceType(host) eq arguments.type and (not len(arguments.engine) or engineName(host) eq arguments.engine))) {
				visits++;
				theDay = isDate(q.Date) ? ymd(q.Date) : "";
				if (len(trim(q.PostRef ?: ""))) {
					key = "p" & q.PostRef;
					if (not structKeyExists(names, key)) {
						names[key] = len(toString(q.Title ?: "")) ? toString(q.Title) : "(a post that was deleted)";
						links[key] = "";
						try { links[key] = application.blog.makeLink(postId = q.PostRef); } catch (any noLink) { }
					}
				} else if (isBoolean(q.VisitingHomePage ?: "") and q.VisitingHomePage) {
					key = "home"; names[key] = "Home page"; links[key] = application.baseUrl & "/";
				} else {
					key = "other"; names[key] = "Another page (a category, tag, archive or search)"; links[key] = "";
				}
				countPerson(pages, key, q.AnonymousUserRef & "|" & theDay, seen, "l");
				said = searchWords(q.HttpReferrer ?: "");
				if (len(said)) {
					withWords++;
					countPerson(words, said, q.AnonymousUserRef & "|" & theDay, seen, "w");
				}
			}
		}
		for (key in pages) {
			arrayAppend(result.landing, { "name": names[key], "url": links[key], "people": pages[key].people, "visits": pages[key].visits });
		}
		arraySort(result.landing, function (a, b) { return b.people neq a.people ? b.people - a.people : b.visits - a.visits; });
		result.landing = firstOf(result.landing, 25);
		for (key in words) {
			arrayAppend(result.words, { "name": key, "people": words[key].people, "visits": words[key].visits });
		}
		arraySort(result.words, function (a, b) { return b.visits - a.visits; });
		result.words = firstOf(result.words, 25);
		if (len(logStart) and compare(ymd(arguments.range.to), logStart) lt 0) {
			result.landingNote = "The pages people landed on come from the visitor log, which starts on " & logStart & ": these days have left it, so only the totals above are kept.";
		} else if (not visits) {
			result.landingNote = "Nothing in the visitor log for this.";
		} else {
			result.landingNote = (arguments.type neq "Search" ? "From " & visits & (visits eq 1 ? " visit" : " visits") & " in the visitor log." : (withWords ? "The search words came with " & withWords & " of these " & visits & " visits." : "No search words came with these " & visits & " visits.")
				& " Most search engines, Google among them, no longer pass them along.") & (len(logStart) and compare(ymd(arguments.range.from), logStart) lt 0 ? " The visitor log starts on " & logStart & ": earlier days aren't in the pages." : "");
		}
		return result;
	}

	public struct function getVisitors(required string kind, required string key, required string fromDay, required string toDay, boolean showIp = false) output="false"
			hint="The visitors behind a drill-down (2026-12-26): see visitorList. showIp: the whole addresses (the API logs who asked)." {
		return visitorList(makeRange(arguments.fromDay, arguments.toDay, ""), lCase(arguments.kind), arguments.key, arguments.showIp);
	}

	private struct function visitorList(required struct range, required string kind, required string key, boolean showIp = false) output="false"
			hint="The visitors behind a drill-down, from the visitor log (2026-12-26, owner: 'In the city drill downs, can you show the ip addresses when i click on a point here?', then 'yes' to every chart that can): kind country, region, city, site, engine, type, post, hour or visits. Bots left out. { visitors: [{ id, ip, place, visits, days, last }] (the 100 with the most visits), visitorCount, visitorNote, ipShown }. Addresses are masked (203.0.113.x) unless showIp. Nothing more is stored for this: it reads the log as it is." {
		var params = { since = { value = arguments.range.from, cfsqltype = "cf_sql_timestamp" }, until = { value = dateAdd("d", 1, arguments.range.to), cfsqltype = "cf_sql_timestamp" } };
		var result = { "visitors": [], "visitorCount": 0, "visitorNote": "", "ipShown": arguments.showIp };
		var adminHome = application.blog.getAdminHome();
		var paths = application.blog.getVisitorPaths();
		var logStart = logFrom();
		var andSql = "";
		var parts = listToArray(arguments.key, "|", true);
		var bySite = listFindNoCase("site,engine,type", arguments.kind) gt 0;
		var straightIn = (arguments.kind eq "site" and not len(arguments.key)) or (arguments.kind eq "type" and arguments.key eq "Straight in");
		var slot = {};
		var hosts = {};
		var cameFrom = {};
		var people = {};
		var q = "";
		var host = "";
		var ref = "";
		var id = "";
		var ip = "";
		var shortened = 0;
		var row = {};
		var keep = false;
		switch (arguments.kind) {
			case "country":
				andSql = " AND i.CountryCode = :cc";
				params.cc = { value = uCase(left(trim(arguments.key), 2)), cfsqltype = "cf_sql_varchar" };
				break;
			case "region": case "city":
				andSql = " AND i.CountryCode = :cc AND COALESCE(i.Region, '') = :rg" & (arguments.kind eq "city" ? " AND COALESCE(i.City, '') = :ct" : "");
				params.cc = { value = arrayLen(parts) ? uCase(parts[1]) : "", cfsqltype = "cf_sql_varchar" };
				params.rg = { value = arrayLen(parts) gt 1 ? parts[2] : "", cfsqltype = "cf_sql_varchar" };
				params.ct = { value = arrayLen(parts) gt 2 ? parts[3] : "", cfsqltype = "cf_sql_varchar" };
				if (arguments.kind eq "region") { structDelete(params, "ct"); }
				break;
			case "post":
				andSql = " AND v.PostRef = :postId";
				params.postId = { value = isNumeric(arguments.key) ? int(arguments.key) : 0, cfsqltype = "cf_sql_integer" };
				break;
			case "hour":
				slot = slotWhere(arguments.key);
				if (not len(slot.sql)) { return result; }
				andSql = slot.sql;
				structAppend(params, slot.params, true);
				break;
			case "site": case "engine": case "type": case "visits":
				break;
			default:
				return result;
		}
		if (len(logStart) and compare(ymd(arguments.range.to), logStart) lt 0) {
			result.visitorNote = "These days have left the visitor log, which starts on " & logStart & ", so their visitors can't be listed: only the totals are kept.";
			return result;
		}
		try {
			q = queryExecute("SELECT v.#application.sqlDate#, v.AnonymousUserRef, h.HttpReferrer, i.IpAddress, i.City, i.Region, i.Country
				FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef LEFT JOIN HttpReferrer h ON h.HttpReferrerId = v.HttpReferrerRef
				LEFT JOIN IpAddress i ON i.IpAddressId = a.IpAddressRef
				WHERE v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)#andSql#", params, { datasource = application.dsn });
		} catch (database noGeo) {
			// Before the Visitor locations columns: no place, and nothing to list for a region or city.
			if (listFindNoCase("country,region,city", arguments.kind)) { return result; }
			q = queryExecute("SELECT v.#application.sqlDate#, v.AnonymousUserRef, h.HttpReferrer, i.IpAddress, '' AS City, '' AS Region, '' AS Country
				FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef LEFT JOIN HttpReferrer h ON h.HttpReferrerId = v.HttpReferrerRef
				LEFT JOIN IpAddress i ON i.IpAddressId = a.IpAddressRef
				WHERE v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)#andSql#", params, { datasource = application.dsn });
		}
		if (bySite) {
			cfloop(query="q") {
				ref = toString(q.HttpReferrer ?: "");
				if (not structKeyExists(hosts, ref)) { hosts[ref] = adminHome.sourceHost(ref); }
				if (len(hosts[ref])) { cameFrom[toString(q.AnonymousUserRef ?: "")] = true; }
			}
		}
		cfloop(query="q") {
			id = toString(q.AnonymousUserRef ?: "");
			keep = len(id) gt 0;
			if (keep and bySite) {
				ref = toString(q.HttpReferrer ?: "");
				host = hosts[ref];
				if (straightIn) {
					// As the chart counts straight in (AdminHome getTrafficSources): no referrer, and none of their visits came from another site.
					keep = not len(trim(ref)) and not structKeyExists(cameFrom, id);
				} else if (arguments.kind eq "site") {
					keep = host eq arguments.key;
				} else if (arguments.kind eq "engine") {
					keep = len(host) and adminHome.sourceType(host) eq "Search" and engineName(host) eq arguments.key;
				} else {
					keep = len(host) and adminHome.sourceType(host) eq arguments.key;
				}
			}
			if (keep) {
				if (not structKeyExists(people, id)) {
					ip = trim(toString(q.IpAddress ?: ""));
					if (reFind("[.:]x$", ip)) { shortened++; }
					people[id] = { "id": id, "ip": arguments.showIp or reFind("[.:]x$", ip) ? ip : paths.maskIp(ip), "place": arrayToList(listToArray(trim(toString(q.City ?: "")) & "|" & trim(toString(q.Region ?: "")) & "|" & trim(toString(q.Country ?: "")), "|"), ", "), "visits": 0, "dayList": {}, "lastAt": q.Date };
				}
				people[id].visits++;
				if (isDate(q.Date)) {
					people[id].dayList[ymd(q.Date)] = true;
					if (not isDate(people[id].lastAt) or dateCompare(q.Date, people[id].lastAt) gt 0) { people[id].lastAt = q.Date; }
				}
			}
		}
		for (id in people) {
			row = people[id];
			arrayAppend(result.visitors, { "id": row.id, "ip": row.ip, "place": row.place, "visits": row.visits, "days": structCount(row.dayList), "last": isDate(row.lastAt) ? dateTimeText(row.lastAt) : "" });
		}
		arraySort(result.visitors, function (a, b) { return b.visits neq a.visits ? b.visits - a.visits : val(b.id) - val(a.id); });
		result["visitorCount"] = arrayLen(result.visitors);
		result["visitors"] = firstOf(result.visitors, 100);
		if (not result.visitorCount) {
			result.visitorNote = "No visitors in the visitor log for this.";
		} else {
			result.visitorNote = (arguments.showIp ? "Whole addresses, as asked for (noted in the admin log)." : "Addresses are shortened until you ask for them; showing them is noted in the admin log.") & " Click a visitor to open their details.";
		}
		if (shortened) {
			result.visitorNote &= " " & shortened & (shortened eq 1 ? " address was" : " addresses were") & " shortened by Visitor Paths (visitors not seen for a while), so only the first part is kept.";
		}
		if (len(logStart) and compare(ymd(arguments.range.from), logStart) lt 0) {
			result.visitorNote &= " The visitor log starts on " & logStart & ": earlier days aren't in this list.";
		}
		return result;
	}

	private struct function slotWhere(required string key) output="false" hint="The SQL (and its params) for the visits in one weekday and hour (key 1-7|0-23, Monday is 1); sql empty when the key or the database can't be used." {
		var w = val(listFirst(arguments.key, "|"));
		var h = listLen(arguments.key, "|") gt 1 ? val(listLast(arguments.key, "|")) : -1;
		var flavor = flavorName();
		var weekday = { "sqlServer": "((DATEDIFF(day, '19000101', v.Date) % 7) + 1)", "mySql": "(WEEKDAY(v.Date) + 1)", "postgre": "CAST(EXTRACT(ISODOW FROM v.Date) AS INT)", "oracle": "(TRUNC(v.#application.sqlDate#) - TRUNC(v.#application.sqlDate#, 'IW') + 1)", "sqlite": "(((CAST(STRFTIME('%w', v.Date) AS INTEGER) + 6) % 7) + 1)", "apacheDerby": "(MOD({fn TIMESTAMPDIFF(SQL_TSI_DAY, TIMESTAMP('1900-01-01 00:00:00'), v.#application.sqlDate#)}, 7) + 1)", "db2": "DAYOFWEEK_ISO(v.Date)" };
		var hourSql = { "sqlServer": "DATEPART(hour, v.Date)", "mySql": "HOUR(v.Date)", "postgre": "CAST(EXTRACT(HOUR FROM v.Date) AS INT)", "oracle": "EXTRACT(HOUR FROM v.#application.sqlDate#)", "sqlite": "CAST(STRFTIME('%H', v.Date) AS INTEGER)", "apacheDerby": "HOUR(v.#application.sqlDate#)", "db2": "HOUR(v.Date)" };
		if (w lt 1 or w gt 7 or h lt 0 or h gt 23 or not structKeyExists(weekday, flavor)) {
			return { sql = "", params = {} };
		}
		return { sql = " AND #weekday[flavor]# = :w AND #hourSql[flavor]# = :h", params = { w = { value = w, cfsqltype = "cf_sql_integer" }, h = { value = h, cfsqltype = "cf_sql_integer" } } };
	}

	private string function searchWords(required string referrer) output="false" hint="The search words in a search engine's referring address (q, p, text, query, wd, word, k, searchfor), when it has them; empty otherwise." {
		var qs = listRest(arguments.referrer, "?");
		var pair = "";
		var name = "";
		var value = "";
		if (not find("?", arguments.referrer) or not len(qs)) {
			return "";
		}
		qs = listFirst(qs, "##");
		for (pair in listToArray(qs, "&")) {
			name = lCase(listFirst(pair, "="));
			if (listFindNoCase("q,p,text,query,wd,word,k,searchfor", name) and listLen(pair, "=") gt 1) {
				try { value = urlDecode(listRest(pair, "=")); } catch (any badEncoding) { value = replace(listRest(pair, "="), "+", " ", "all"); }
				value = trim(reReplace(value, "\s+", " ", "all"));
				if (len(value)) {
					return left(value, 120);
				}
			}
		}
		return "";
	}

	private void function countPerson(required struct into, required string key, required string person, required struct seen, required string tag) output="false" hint="Adds a visit, and the person once a day." {
		var seenKey = arguments.tag & "|" & arguments.key & "|" & arguments.person;
		if (not structKeyExists(arguments.into, arguments.key)) { arguments.into[arguments.key] = { "people": 0, "visits": 0 }; }
		arguments.into[arguments.key].visits++;
		if (not structKeyExists(arguments.seen, seenKey)) {
			arguments.seen[seenKey] = true;
			arguments.into[arguments.key].people++;
		}
	}

	private string function flavorName() output="false" {
		if (not len(application.databaseType ?: "")) {
			application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
		}
		return createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "DatabaseOrmTypes")).getFlavorName(application.databaseType);
	}

	private string function dateTimeText(required date d) output="false" {
		return ymd(arguments.d) & " " & right("0" & hour(arguments.d), 2) & ":" & right("0" & minute(arguments.d), 2);
	}

	private void function addSource(required struct sites, required struct bucket, required string site, required numeric people, required numeric visits, required any adminHome) output="false" {
		var type = arguments.adminHome.sourceType(arguments.site);
		if (not structKeyExists(arguments.sites, arguments.site)) {
			arguments.sites[arguments.site] = { "site": arguments.site, "type": type, "people": 0, "visits": 0 };
		}
		arguments.sites[arguments.site].people += arguments.people;
		arguments.sites[arguments.site].visits += arguments.visits;
		arguments.bucket.sources[type] += arguments.people;
		if (type eq "Search") {
			var engine = engineName(arguments.site);
			arguments.bucket.engines[engine] = (structKeyExists(arguments.bucket.engines, engine) ? arguments.bucket.engines[engine] : 0) + arguments.people;
		}
	}

	public string function engineName(required string site) output="false"
			hint="The search engine's name for a Search site (AdminHome.cfc sourceType): google.co.uk and news.google.com are Google, cn.bing.com is Bing." {
		var names = { "google": "Google", "bing": "Bing", "duckduckgo": "DuckDuckGo", "yahoo": "Yahoo", "baidu": "Baidu", "yandex": "Yandex",
			"ecosia": "Ecosia", "startpage": "Startpage", "brave": "Brave", "qwant": "Qwant", "kagi": "Kagi" };
		var found = reMatchNoCase("(^|\.)(google|bing|duckduckgo|yahoo|baidu|yandex|ecosia|startpage|brave|qwant|kagi)\.", arguments.site);
		var word = "";
		if (arrayLen(found)) {
			word = lCase(reReplace(found[1], "[^a-zA-Z]", "", "all"));
			if (structKeyExists(names, word)) {
				return names[word];
			}
		}
		return arguments.site;
	}

	private void function addEngagement(required array buckets, required struct index, required struct range) output="false" hint="Comments (approved, and not spam or removed), likes on posts, new subscribers (confirmed) and new fediverse followers (still following), in each bucket." {
		var since = arguments.range.from;
		var until = dateAdd("d", 1, arguments.range.to);
		var yes = javaCast("boolean", true);
		var d = "";
		var q = "";
		try {
			countInto(arguments.buckets, arguments.index, arguments.range.grain, ormExecuteQuery("SELECT c.DatePosted FROM Comment c WHERE c.DatePosted >= :since AND c.DatePosted < :until AND c.Approved = :yes AND (c.Spam = :no OR c.Spam IS NULL) AND (c.Remove = :no OR c.Remove IS NULL)", { since = since, until = until, yes = yes, no = javaCast("boolean", false) }), "comments");
		} catch (any e) {}
		try {
			countInto(arguments.buckets, arguments.index, arguments.range.grain, ormExecuteQuery("SELECT r.Date FROM PostRating r WHERE r.Date >= :since AND r.Date < :until AND r.Helpful = :yes", { since = since, until = until, yes = yes }), "likes");
		} catch (any e) {}
		try {
			countInto(arguments.buckets, arguments.index, arguments.range.grain, ormExecuteQuery("SELECT s.Date FROM Subscriber s WHERE s.Date >= :since AND s.Date < :until AND s.SubscriberVerified = :yes", { since = since, until = until, yes = yes }), "subscribers");
		} catch (any e) {}
		// The fediverse plugin keeps its followers in PluginRecord (made when the plugin is first used).
		try {
			q = queryExecute("SELECT Created FROM PluginRecord WHERE BlogRef = :blogId AND PluginName = 'fediverse' AND Kind = 'follower' AND Created >= :since AND Created < :until", {
				blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, since = { value = since, cfsqltype = "cf_sql_timestamp" }, until = { value = until, cfsqltype = "cf_sql_timestamp" }
			}, { datasource = application.dsn });
			d = [];
			cfloop(query="q") {
				arrayAppend(d, q.Created);
			}
			countInto(arguments.buckets, arguments.index, arguments.range.grain, d, "followers");
		} catch (any e) {}
	}

	private void function countInto(required array buckets, required struct index, required string grain, required array dates, required string field) output="false" hint="Adds one to the field of the bucket each date falls in." {
		var d = "";
		var k = "";
		for (d in arguments.dates) {
			if (isDate(d)) {
				k = bucketKey(d, arguments.grain);
				if (structKeyExists(arguments.index, k)) {
					arguments.buckets[arguments.index[k]][arguments.field] += 1;
				}
			}
		}
	}

	private boolean function fediverseOn() output="false" {
		try {
			return application.blog.plugins.isEnabled("fediverse");
		} catch (any e) {
			return false;
		}
	}

	private any function uniquePeople(required struct range) output="false" hint="Each visitor once over the whole period, while the visitor log still has all of it (kept for 15 minutes); empty when it doesn't." {
		var cacheKey = "galaxieStatUnique" & blogId() & "_" & ymd(arguments.range.from) & "_" & ymd(arguments.range.to);
		var first = logFrom();
		var q = "";
		if (not len(first) or dateCompare(arguments.range.from, parseYmd(first), "d") lt 0) {
			return "";
		}
		if (structKeyExists(application, cacheKey) and dateDiff("n", application[cacheKey].made, now()) lt 15) {
			return application[cacheKey].value;
		}
		q = queryExecute("
			SELECT COUNT(DISTINCT v.AnonymousUserRef) AS People
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE v.#application.sqlDate# >= :since AND v.#application.sqlDate# < :until AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)", {
				since = { value = arguments.range.from, cfsqltype = "cf_sql_timestamp" }, until = { value = dateAdd("d", 1, arguments.range.to), cfsqltype = "cf_sql_timestamp" }
			}, { datasource = application.dsn });
		application[cacheKey] = { made = now(), value = val(q.People) };
		return application[cacheKey].value;
	}

	private string function logFrom() output="false" hint="The day of the oldest visit still in the visitor log, yyyy-mm-dd; empty when the log is empty." {
		var q = queryExecute("SELECT MIN(#application.sqlDate#) AS FirstVisit FROM VisitorLog", {}, { datasource = application.dsn });
		if (not isDate(q.FirstVisit)) {
			return "";
		}
		return ymd(dayOf(q.FirstVisit));
	}

	/* ****************************************************************************************************************
		Periods and buckets
	***************************************************************************************************************** */

	private struct function makeRange(required string fromDay, required string toDay, string grain = "") output="false" {
		var todayDay = dayOf(application.blog.blogNow());
		var fromDate = isYmd(arguments.fromDay) ? parseYmd(arguments.fromDay) : dateAdd("d", -29, todayDay);
		var toDate = isYmd(arguments.toDay) ? parseYmd(arguments.toDay) : todayDay;
		var days = 0;
		var grainName = lCase(arguments.grain);
		if (dateCompare(toDate, todayDay, "d") gt 0) {
			toDate = todayDay;
		}
		if (dateCompare(fromDate, toDate, "d") gt 0) {
			fromDate = toDate;
		}
		// At most ten years.
		if (dateDiff("d", fromDate, toDate) gt 3660) {
			fromDate = dateAdd("d", -3660, toDate);
		}
		days = dateDiff("d", fromDate, toDate) + 1;
		if (not listFind("day,week,month", grainName)) {
			grainName = days lte 92 ? "day" : (days lte 731 ? "week" : "month");
		}
		// A daily chart of years is thousands of points: weeks at most past two years.
		if (grainName eq "day" and days gt 731) {
			grainName = "week";
		}
		return { from = fromDate, to = toDate, days = days, grain = grainName };
	}

	private array function bucketList(required struct range) output="false" hint="The buckets from range.from to range.to: [{ key, label, from }]. Weeks start on Monday; the first and last may be cut by the period." {
		var list = [];
		var d = bucketStart(arguments.range.from, arguments.range.grain);
		var label = "";
		while (dateCompare(d, arguments.range.to, "d") lte 0) {
			if (arguments.range.grain eq "month") {
				label = left(monthAsString(month(d)), 3) & " " & year(d);
			} else {
				label = left(monthAsString(month(d)), 3) & " " & day(d) & (year(d) neq year(arguments.range.to) ? ", " & year(d) : "");
			}
			arrayAppend(list, { key = ymd(d), label = label, from = dateCompare(d, arguments.range.from, "d") lt 0 ? arguments.range.from : d });
			d = arguments.range.grain eq "month" ? dateAdd("m", 1, d) : dateAdd("d", arguments.range.grain eq "week" ? 7 : 1, d);
		}
		return list;
	}

	private struct function bucketIndex(required array buckets) output="false" {
		var index = {};
		var i = 0;
		for (i = 1; i lte arrayLen(arguments.buckets); i++) {
			index[arguments.buckets[i].key] = i;
		}
		return index;
	}

	private string function bucketKey(required date d, required string grain) output="false" {
		return ymd(bucketStart(arguments.d, arguments.grain));
	}

	private date function bucketStart(required date d, required string grain) output="false" {
		var start = dayOf(arguments.d);
		if (arguments.grain eq "month") {
			return createDate(year(start), month(start), 1);
		}
		if (arguments.grain eq "week") {
			return dateAdd("d", -(weekdayOf(start) - 1), start);
		}
		return start;
	}

	private numeric function weekdayOf(required date d) output="false" hint="1 Monday ... 7 Sunday." {
		var w = dayOfWeek(arguments.d);
		return w eq 1 ? 7 : w - 1;
	}

	private date function dayOf(required date d) output="false" {
		return createDate(year(arguments.d), month(arguments.d), day(arguments.d));
	}

	private date function yesterday() output="false" {
		return dateAdd("d", -1, dayOf(application.blog.blogNow()));
	}

	private boolean function isYmd(required string s) output="false" hint="A yyyy-mm-dd day that exists (2026-13-99 and 2026-02-31 don't)." {
		var m = 0;
		var d = 0;
		if (not reFind("^\d{4}-\d{2}-\d{2}$", arguments.s)) {
			return false;
		}
		m = val(listGetAt(arguments.s, 2, "-"));
		d = val(listGetAt(arguments.s, 3, "-"));
		return val(left(arguments.s, 4)) gte 1900 and m gte 1 and m lte 12 and d gte 1 and d lte daysInMonth(createDate(val(left(arguments.s, 4)), m, 1));
	}

	private date function parseYmd(required string s) output="false" {
		return createDate(val(listGetAt(arguments.s, 1, "-")), val(listGetAt(arguments.s, 2, "-")), val(listGetAt(arguments.s, 3, "-")));
	}

	private string function ymd(required date d) output="false" hint="yyyy-mm-dd, built by hand so every engine gives the same text (BoxLang reads date masks differently)." {
		return year(arguments.d) & "-" & right("0" & month(arguments.d), 2) & "-" & right("0" & day(arguments.d), 2);
	}

	private array function firstOf(required array list, required numeric n) output="false" {
		return arrayLen(arguments.list) gt arguments.n ? arraySlice(arguments.list, 1, arguments.n) : arguments.list;
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}
}
