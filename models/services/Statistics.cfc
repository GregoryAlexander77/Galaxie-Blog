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
					cflog(file="galaxieBlogErrors", type="warning", text="StatDaily index not made: #indexError.message#");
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
		}
		status = rollUpStatus();
		return status;
	}

	public struct function rollUpStatus() output="false" hint="{ doneThrough: the last day added up (yyyy-mm-dd, or empty), pending: how many days up to yesterday are still to do, firstDay: the first day added up }." {
		var theDay = "";
		var q = "";
		var result = { "doneThrough": "", "pending": 0, "firstDay": "" };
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
				cflog(file="galaxieBlogErrors", type="warning", text="Statistics: the daily summary could not be added up: #cfcatch.message#");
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
		var first = queryExecute("SELECT MIN(Date) AS FirstVisit FROM VisitorLog", {}, { datasource = application.dsn });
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
		var people = "(a.IsBot = 0 OR a.IsBot IS NULL)";
		var params = { since = { value = arguments.fromTime, cfsqltype = "cf_sql_timestamp" }, until = { value = arguments.toTime, cfsqltype = "cf_sql_timestamp" } };
		var where = "v.Date >= :since AND v.Date < :until";
		var result = { "total": { "people": 0, "visits": 0, "reads": 0, "bots": 0 }, "posts": {}, "sources": {}, "countries": {}, "hours": [] };
		var q = "";
		var row = {};
		var h = 0;
		for (h = 1; h lte 24; h++) {
			arrayAppend(result.hours, 0);
		}

		q = queryExecute("
			SELECT
				COUNT(DISTINCT CASE WHEN #people# THEN v.AnonymousUserRef END) AS People,
				SUM(CASE WHEN #people# THEN 1 ELSE 0 END) AS Visits,
				SUM(CASE WHEN #people# AND v.PostRef IS NOT NULL THEN 1 ELSE 0 END) AS ReadCount,
				COUNT(DISTINCT CASE WHEN a.IsBot = 1 THEN v.AnonymousUserRef END) AS Bots
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE #where#", params, { datasource = application.dsn });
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
				WHERE #where# AND #people# AND i.CountryCode IS NOT NULL AND i.CountryCode <> ''
				GROUP BY i.CountryCode", params, { datasource = application.dsn });
			cfloop(query="q") {
				result.countries[left(uCase(q.CountryCode) & "|" & toString(q.Country ?: ""), 255)] = { "people": val(q.People), "visits": val(q.Visits) };
			}
		} catch (database countryError) {}

		// Visits by hour (the blog's time, as VisitorLog.Date is). Only the times come back, so this works on every database.
		q = queryExecute("
			SELECT v.Date AS VisitTime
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
		transaction {
			queryExecute("DELETE FROM StatDaily WHERE BlogRef = :blogId AND StatDay = :statDay", {
				blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, statDay = { value = arguments.statDay, cfsqltype = "cf_sql_date" }
			}, { datasource = application.dsn });
			// 150 rows a statement: 1,200 parameters, under SQL Server's 2,100.
			for (i = 1; i lte arrayLen(rows); i += 150) {
				batch = arraySlice(rows, i, min(150, arrayLen(rows) - i + 1));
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

		if (status.pending gt 0) {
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
			"ecosia": "Ecosia", "startpage": "Startpage", "brave": "Brave", "qwant": "Qwant" };
		var found = reMatchNoCase("(^|\.)(google|bing|duckduckgo|yahoo|baidu|yandex|ecosia|startpage|brave|qwant)\.", arguments.site);
		var word = "";
		if (arrayLen(found)) {
			word = lCase(reReplace(found[1], "[^a-zA-Z]", "", "all"));
			if (structKeyExists(names, word)) {
				return names[word];
			}
		}
		return arguments.site;
	}

	private void function addEngagement(required array buckets, required struct index, required struct range) output="false" hint="Comments (approved), likes on posts, new subscribers (confirmed) and new fediverse followers (still following), in each bucket." {
		var since = arguments.range.from;
		var until = dateAdd("d", 1, arguments.range.to);
		var yes = javaCast("boolean", true);
		var d = "";
		var q = "";
		try {
			countInto(arguments.buckets, arguments.index, arguments.range.grain, ormExecuteQuery("SELECT c.DatePosted FROM Comment c WHERE c.DatePosted >= :since AND c.DatePosted < :until AND c.Approved = :yes", { since = since, until = until, yes = yes }), "comments");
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
			WHERE v.Date >= :since AND v.Date < :until AND (a.IsBot = 0 OR a.IsBot IS NULL)", {
				since = { value = arguments.range.from, cfsqltype = "cf_sql_timestamp" }, until = { value = dateAdd("d", 1, arguments.range.to), cfsqltype = "cf_sql_timestamp" }
			}, { datasource = application.dsn });
		application[cacheKey] = { made = now(), value = val(q.People) };
		return application[cacheKey].value;
	}

	private string function logFrom() output="false" hint="The day of the oldest visit still in the visitor log, yyyy-mm-dd; empty when the log is empty." {
		var q = queryExecute("SELECT MIN(Date) AS FirstVisit FROM VisitorLog", {}, { datasource = application.dsn });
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
