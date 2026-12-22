/*
	Visitors' place names saved with a "?" (2026-12-22, owner: "Is this question mark an issue with the varchar column type?").
	A town such as Spancevac with a c-caron was saved as "Span?evac" when the database or the datasource couldn't keep the letter. The
	letter is gone, but the IP address is there, so the place is looked up again in the Visitor locations plugin's database (on the
	blog's own server: no visitor's address is sent anywhere).

	The plugin calls repair() from its minute timer. It only starts to change anything when the blog keeps such letters: each name is
	read back after it's saved, and at the first one that comes back different the old name is put back and repair() waits an hour.
	(On SQL Server that needs the Unicode columns, DatabaseUpdater.cfc ensureSqlServerUnicode, and on Adobe ColdFusion also the
	datasource's "Enable High ASCII characters and Unicode".) No list of databases and engines has to be right for this.

	Which name is right: a looked-up name fits when it's the same as the saved one but for the "?" (fits()). So a place is given its own
	name back, also when the address has moved since. In order:
		1. the place the address has now, when it fits;
		2. the one place in the same country, already in the log, that fits (an address that has moved);
		3. for a whole address, the place it has now, when that's in the same country.
	Addresses masked by Visitor paths (203.0.113.x) only get 1 and 2, looked up by the first address of the same block. Anything else
	keeps its "?".

	The Statistics window's daily summary (StatDaily) has copies of the names in its keys: they're renamed by 2.

	Where it has got to is kept in application.galaxiePlaceRepair, so a restart looks through everything once more. After that, once a day.
*/
component output="false" {

	variables.mark = "?";

	public any function init() output="false" {
		return this;
	}

	public struct function getState() output="false" hint="{ next: when to look again, below: the IpAddressId the next batch is under (0: from the newest), fixed: names given back since the pass began, waiting: true while the blog can't keep the letters }." {
		if (not structKeyExists(application, "galaxiePlaceRepair")) {
			application.galaxiePlaceRepair = { "next": now(), "below": 0, "fixed": 0, "waiting": false };
		}
		return application.galaxiePlaceRepair;
	}

	public boolean function isDue() output="false" {
		return dateCompare(getState().next, now()) lte 0;
	}

	/**
	 * @hint One batch. Returns what to write in the log, or an empty string when there's nothing to say.
	 */
	public string function repair(numeric max = 500, numeric secondsBudget = 20) output="false" {
		var state = getState();
		var deadline = dateAdd("s", arguments.secondsBudget, now());
		var known = {};
		var wasWaiting = state.waiting;
		var result = "";
		// If something fails below, it isn't tried again every minute.
		state.next = dateAdd("h", 1, now());
		result = repairAddresses(state, arguments.max, deadline, known);
		if (result eq "done") {
			result = repairStatistics(deadline);
		}
		state.waiting = result eq "waiting";
		if (state.waiting) {
			state.below = 0;
			return wasWaiting ? "" : "Some place names were saved with a question mark, and the blog's database can't keep their letters yet. They're looked up again when it can.";
		}
		if (result eq "more") {
			state.next = now();
			return "";
		}
		state.next = dateAdd("d", 1, now());
		state.below = 0;
		if (state.fixed gt 0) {
			result = "Looked up place names saved with a question mark: #state.fixed# corrected.";
			state.fixed = 0;
			return result;
		}
		return "";
	}

	// Both return "done", "more" (the next minute goes on) or "waiting" (the letters can't be kept yet).

	private string function repairAddresses(required struct state, required numeric max, required date deadline, required struct known) output="false" {
		var q = "";
		var old = {};
		var place = {};
		if (arguments.state.below lte 0) {
			arguments.state.below = 2147483647;
		}
		q = queryExecute("SELECT i.IpAddressId, i.IpAddress, i.CountryCode, i.Country, i.Region, i.City FROM IpAddress i
			WHERE i.IpAddressId < :below AND (i.Country LIKE :mark OR i.Region LIKE :mark OR i.City LIKE :mark) ORDER BY i.IpAddressId DESC", {
			below = { value = arguments.state.below, cfsqltype = "cf_sql_integer" }, mark = text("%" & variables.mark & "%")
		}, { datasource = application.dsn, maxrows = int(arguments.max) });
		// The location database can't be read just now: every address would be passed over.
		if (q.recordCount and structIsEmpty(application.blog.plugins.geo("8.8.8.8"))) {
			throw(message="The location database can't be read right now.");
		}
		cfloop(query="q") {
			if (dateCompare(now(), arguments.deadline) gte 0) {
				return "more";
			}
			old = { "code": uCase(toString(q.CountryCode ?: "")), "country": toString(q.Country ?: ""), "region": toString(q.Region ?: ""), "city": toString(q.City ?: "") };
			place = findPlace(toString(q.IpAddress ?: ""), old, arguments.known);
			if (not structIsEmpty(place)) {
				if (not savePlace(q.IpAddressId, old, place)) {
					return "waiting";
				}
				arguments.state.fixed++;
				// So the next addresses can be given it too.
				if (structKeyExists(arguments.known, old.code)) {
					arrayAppend(arguments.known[old.code], { "country": place.country, "region": place.region, "city": place.city });
				}
			}
			arguments.state.below = q.IpAddressId;
		}
		return q.recordCount lt arguments.max ? "done" : "more";
	}

	private struct function findPlace(required string ip, required struct old, required struct known) output="false" hint="The place to save instead of old: { country, region, city }, with latitude, longitude and source when it's another place. {} when there's none." {
		var whole = right(arguments.ip, 1) neq "x";
		var address = arguments.ip;
		var current = {};
		var found = [];
		// Visitor paths masks 203.0.113.45 as 203.0.113.x, and an IPv6 address as its first three groups and :x (VisitorPaths.cfc maskIp).
		if (not whole) {
			address = find(":", address) ? reReplace(address, ":x$", "::1") : reReplace(address, "\.x$", ".1");
		}
		current = application.blog.plugins.geo(address);
		current = { "code": uCase(toString(current.countryCode ?: "")), "country": left(toString(current.country ?: ""), 80), "region": left(toString(current.region ?: ""), 100),
			"city": left(toString(current.city ?: ""), 100), "latitude": left(toString(current.latitude ?: ""), 20), "longitude": left(toString(current.longitude ?: ""), 20), "source": left(toString(current.source ?: ""), 40) };
		if (current.code neq arguments.old.code) {
			current = {};
		} else if (placeFits(arguments.old, current, "country,region,city")) {
			return { "country": current.country, "region": current.region, "city": current.city };
		}
		found = fitting(arguments.old, "country,region,city", arguments.known);
		if (arrayLen(found) eq 1) {
			return found[1];
		}
		// Every name with a "?" has to get one without: not when the plugin now keeps countries only, or doesn't know the town.
		if (whole and not structIsEmpty(current) and isBetter(arguments.old.country, current.country) and isBetter(arguments.old.region, current.region) and isBetter(arguments.old.city, current.city)) {
			return current;
		}
		return {};
	}

	private boolean function isBetter(required string old, required string new) output="false" {
		return not find(variables.mark, arguments.new) and (len(arguments.new) or not find(variables.mark, arguments.old));
	}

	private boolean function savePlace(required numeric id, required struct old, required struct place) output="false" hint="Saves the names and reads them back. False, with the old names put back, when they didn't come back the same." {
		var q = "";
		writeNames(arguments.id, arguments.place);
		q = queryExecute("SELECT i.Country, i.Region, i.City FROM IpAddress i WHERE i.IpAddressId = :id", { id = { value = arguments.id, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		if (compare(toString(q.Country ?: ""), arguments.place.country) neq 0 or compare(toString(q.Region ?: ""), arguments.place.region) neq 0 or compare(toString(q.City ?: ""), arguments.place.city) neq 0) {
			writeNames(arguments.id, arguments.old);
			return false;
		}
		if (structKeyExists(arguments.place, "source")) {
			queryExecute("UPDATE IpAddress SET Latitude = :latitude, Longitude = :longitude, GeoSource = :source WHERE IpAddressId = :id", {
				latitude = text(arguments.place.latitude), longitude = text(arguments.place.longitude), source = text(arguments.place.source), id = { value = arguments.id, cfsqltype = "cf_sql_integer" }
			}, { datasource = application.dsn });
		}
		return true;
	}

	private void function writeNames(required numeric id, required struct place) output="false" {
		queryExecute("UPDATE IpAddress SET Country = :country, Region = :region, City = :city WHERE IpAddressId = :id", {
			country = text(arguments.place.country), region = text(arguments.place.region), city = text(arguments.place.city), id = { value = arguments.id, cfsqltype = "cf_sql_integer" }
		}, { datasource = application.dsn });
	}

	/**
	 * @hint The daily summary's keys: country is "CC|Country", region "CC|Region", city "CC|Region|City" (Statistics.cfc computeDay and
	 * computeGeo). Under the summary's own lock, so a day isn't being added up meanwhile.
	 */
	private string function repairStatistics(required date deadline) output="false" {
		var fields = { "country": "country", "region": "region", "city": "region,city" };
		var result = "more";
		var q = "";
		var parts = [];
		var old = {};
		var found = [];
		var name = "";
		var key = "";
		var i = 0;
		// Read again: with the names just given back.
		var known = {};
		application.blog.getStatistics().ensureTable();
		lock name="galaxieStatRollUp_#application.applicationName#" type="exclusive" timeout="1" throwontimeout="false" {
			result = "done";
			q = queryExecute("SELECT DISTINCT s.StatKind, s.StatKey FROM StatDaily s WHERE s.StatKind IN ('country', 'region', 'city') AND s.StatKey LIKE :mark",
				{ mark = text("%" & variables.mark & "%") }, { datasource = application.dsn });
			cfloop(query="q") {
				parts = listToArray(q.StatKey, "|", true);
				old = { "code": parts[1] };
				i = 1;
				for (name in listToArray(fields[q.StatKind])) {
					i++;
					old[name] = arrayLen(parts) gte i ? parts[i] : "";
				}
				found = fitting(old, fields[q.StatKind], known);
				if (arrayLen(found) eq 1) {
					key = old.code;
					for (name in listToArray(fields[q.StatKind])) {
						key &= "|" & found[1][name];
					}
					result = renameKey(q.StatKind, q.StatKey, left(key, 255), arguments.deadline);
					if (result neq "done") {
						break;
					}
				}
			}
			structDelete(application, "galaxieStatToday" & application.BlogDbObj.getBlogId());
		}
		return result;
	}

	private string function renameKey(required string kind, required string old, required string new, required date deadline) output="false" hint="Renames a key on every day that has it. A day that has the right name too (the day the letters began to be kept) gets one row with both added up." {
		var params = { kind = { value = arguments.kind, cfsqltype = "cf_sql_varchar" }, statKey = text(arguments.new) };
		var there = {};
		var q = queryExecute("SELECT s.StatDailyId, s.BlogRef, s.StatDay FROM StatDaily s WHERE s.StatKind = :kind AND s.StatKey = :statKey", params, { datasource = application.dsn });
		var back = "";
		var id = {};
		cfloop(query="q") {
			there[dayKey(q.BlogRef, q.StatDay)] = q.StatDailyId;
		}
		params.statKey = text(arguments.old);
		q = queryExecute("SELECT s.StatDailyId, s.BlogRef, s.StatDay, s.People, s.Visits FROM StatDaily s WHERE s.StatKind = :kind AND s.StatKey = :statKey", params, { datasource = application.dsn });
		cfloop(query="q") {
			if (dateCompare(now(), arguments.deadline) gte 0) {
				return "more";
			}
			id = { value = q.StatDailyId, cfsqltype = "cf_sql_integer" };
			// Saved and read back first, as in savePlace.
			queryExecute("UPDATE StatDaily SET StatKey = :statKey WHERE StatDailyId = :id", { statKey = text(arguments.new), id = id }, { datasource = application.dsn });
			back = queryExecute("SELECT s.StatKey FROM StatDaily s WHERE s.StatDailyId = :id", { id = id }, { datasource = application.dsn });
			if (compare(back.StatKey, arguments.new) neq 0) {
				queryExecute("UPDATE StatDaily SET StatKey = :statKey WHERE StatDailyId = :id", { statKey = text(arguments.old), id = id }, { datasource = application.dsn });
				return "waiting";
			}
			if (structKeyExists(there, dayKey(q.BlogRef, q.StatDay)) and there[dayKey(q.BlogRef, q.StatDay)] neq q.StatDailyId) {
				transaction {
					queryExecute("UPDATE StatDaily SET People = People + :people, Visits = Visits + :visits WHERE StatDailyId = :id", {
						people = { value = val(q.People), cfsqltype = "cf_sql_integer" }, visits = { value = val(q.Visits), cfsqltype = "cf_sql_integer" },
						id = { value = there[dayKey(q.BlogRef, q.StatDay)], cfsqltype = "cf_sql_integer" }
					}, { datasource = application.dsn });
					queryExecute("DELETE FROM StatDaily WHERE StatDailyId = :id", { id = id }, { datasource = application.dsn });
				}
			}
		}
		return "done";
	}

	private string function dayKey(required any blogRef, required date statDay) output="false" {
		return int(arguments.blogRef) & "_" & year(arguments.statDay) & "_" & month(arguments.statDay) & "_" & day(arguments.statDay);
	}

	private array function fitting(required struct old, required string fields, required struct known) output="false" hint="The different places in the visitor log, in old's country, that fit old in these fields. known keeps each country's places for the batch." {
		var found = [];
		var seen = {};
		var place = {};
		var name = "";
		var key = "";
		var q = "";
		if (not len(arguments.old.code)) {
			return found;
		}
		if (not structKeyExists(arguments.known, arguments.old.code)) {
			arguments.known[arguments.old.code] = [];
			q = queryExecute("SELECT DISTINCT i.Country, i.Region, i.City FROM IpAddress i WHERE i.CountryCode = :code", { code = { value = arguments.old.code, cfsqltype = "cf_sql_varchar" } }, { datasource = application.dsn });
			cfloop(query="q") {
				arrayAppend(arguments.known[arguments.old.code], { "country": toString(q.Country ?: ""), "region": toString(q.Region ?: ""), "city": toString(q.City ?: "") });
			}
		}
		for (place in arguments.known[arguments.old.code]) {
			if (placeFits(arguments.old, place, arguments.fields)) {
				key = "";
				for (name in listToArray(arguments.fields)) {
					key &= "|" & place[name];
				}
				if (not structKeyExists(seen, key)) {
					seen[key] = true;
					arrayAppend(found, place);
				}
			}
		}
		return found;
	}

	private boolean function placeFits(required struct old, required struct place, required string fields) output="false" {
		var name = "";
		for (name in listToArray(arguments.fields)) {
			if (not fits(arguments.old[name], arguments.place[name])) {
				return false;
			}
		}
		return true;
	}

	public boolean function fits(required string saved, required string name) output="false" hint="Whether saved can be what was left of name: the same, but for a ? where name has a letter that isn't in Western European text. Such a letter can also have been saved as its plain one (SQL Server does that with some)." {
		var i = 0;
		var was = "";
		var letter = "";
		if (len(arguments.saved) neq len(arguments.name) or find(variables.mark, arguments.name)) {
			return false;
		}
		for (i = 1; i lte len(arguments.saved); i++) {
			was = mid(arguments.saved, i, 1);
			letter = mid(arguments.name, i, 1);
			if (compare(was, letter) neq 0 and asc(letter) lt 128) {
				return false;
			}
			if (compare(was, letter) neq 0 and was neq variables.mark and asc(letter) lt 256) {
				return false;
			}
		}
		return true;
	}

	private struct function text(required string value) output="false" {
		return { value = arguments.value, cfsqltype = "cf_sql_varchar" };
	}

}
