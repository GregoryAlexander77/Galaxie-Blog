/*
	Plugin records (2026-12-13, ActivityPub plan, Stage 0): a small store a plugin keeps its own rows in, when its settings (4,000
	characters each) aren't enough: a list of followers, a queue of deliveries, a log. One table for every plugin, PluginRecord,
	made the first time a plugin uses it, and read and written with queryExecute rather than the ORM, so a plugin never needs an
	entity of its own (and nothing is left behind in the ORM when a plugin is deleted).

	A record belongs to one plugin and has a kind ("follower", "delivery"...) and a key that is unique within that kind (an address,
	an id). Ref1 and Ref2 are two short values a plugin can look records up by (a status, a post id, a server name), DueAt is for
	queues, and Body is the record itself, kept as JSON. A plugin reaches all of this through its PluginContext:

		plugin.saveRecord("follower", actorId, { inbox: "..." }, { ref1: sharedInbox, ref2: host })
		plugin.getRecord("follower", actorId)                     the body as a struct, with _key, _ref1, _ref2, _dueAt, _attempts,
		                                                          _created and _updated added; {} when there is none
		plugin.findRecords("delivery", { ref1: "pending", dueBefore: now(), max: 50, order: "due" })
		plugin.countRecords("reaction", { ref1: "12", ref2: "like" })
		plugin.deleteRecord("follower", actorId)
		plugin.deleteRecords("activity", { olderThanDays: 30 })

	Not tied to one request: it keeps nothing between calls but a flag that the table is there. Reached as application.blog.pluginRecords.
*/
component displayName="PluginRecords" output="false" hint="The plugin record store (2026-12-13): rows a plugin keeps for itself in the PluginRecord table. Reached as application.blog.pluginRecords; plugins use it through their PluginContext." {

	variables.maxBody = 1000000;

	public any function init() output="false" {
		return this;
	}

	/**
	 * @hint Saves a record (adds it, or replaces the one with the same kind and key). options: ref1, ref2, dueAt (a date, or "" for
	 * none), attempts. Returns the body as saved.
	 */
	public struct function save(required string pluginName, required string kind, required string key, required struct body, struct options = {}) output="false" {
		var json = serializeJSON(arguments.body);
		var hashed = keyHash(arguments.key);
		var stamp = wholeSecond(now());
		var params = {};
		var keyParams = {};
		ensureTable();
		if (len(json) gt variables.maxBody) {
			throw(message="A plugin record can hold up to #variables.maxBody# characters.");
		}
		keyParams = {
			blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
			plugin: { value: left(arguments.pluginName, 64), cfsqltype: "cf_sql_varchar" },
			kind: { value: left(arguments.kind, 32), cfsqltype: "cf_sql_varchar" },
			keyHash: { value: hashed, cfsqltype: "cf_sql_varchar" }
		};
		params = duplicate(keyParams);
		structAppend(params, {
			recordKey: { value: left(arguments.key, 1000), cfsqltype: "cf_sql_varchar" },
			ref1: { value: left(toString(arguments.options.ref1 ?: ""), 255), cfsqltype: "cf_sql_varchar" },
			ref2: { value: left(toString(arguments.options.ref2 ?: ""), 255), cfsqltype: "cf_sql_varchar" },
			dueAt: { value: isDate(arguments.options.dueAt ?: "") ? wholeSecond(arguments.options.dueAt) : "", cfsqltype: "cf_sql_timestamp", null: not isDate(arguments.options.dueAt ?: "") },
			attempts: { value: int(val(arguments.options.attempts ?: 0)), cfsqltype: "cf_sql_integer" },
			body: { value: json, cfsqltype: "cf_sql_longvarchar" },
			now: { value: stamp, cfsqltype: "cf_sql_timestamp" }
		});
		lock name="galaxiePluginRecord_#application.applicationName#_#hashed#" type="exclusive" timeout="10" {
			local.found = queryExecute("SELECT COUNT(*) AS n FROM PluginRecord WHERE BlogRef = :blogId AND PluginName = :plugin AND Kind = :kind AND KeyHash = :keyHash", keyParams, { datasource: application.dsn });
			if (val(local.found.n)) {
				queryExecute("UPDATE PluginRecord SET RecordKey = :recordKey, Ref1 = :ref1, Ref2 = :ref2, DueAt = :dueAt, Attempts = :attempts, Body = :body, Updated = :now
					WHERE BlogRef = :blogId AND PluginName = :plugin AND Kind = :kind AND KeyHash = :keyHash", params, { datasource: application.dsn });
			} else {
				queryExecute("INSERT INTO PluginRecord (BlogRef, PluginName, Kind, KeyHash, RecordKey, Ref1, Ref2, DueAt, Attempts, Body, Created, Updated)
					VALUES (:blogId, :plugin, :kind, :keyHash, :recordKey, :ref1, :ref2, :dueAt, :attempts, :body, :now, :now)", params, { datasource: application.dsn });
			}
		}
		return arguments.body;
	}

	/**
	 * @hint One record's body, with _key, _ref1, _ref2, _dueAt, _attempts, _created and _updated added, or {} when there is none.
	 */
	public struct function get(required string pluginName, required string kind, required string key) output="false" {
		var rows = "";
		ensureTable();
		rows = queryExecute("SELECT RecordKey, Ref1, Ref2, DueAt, Attempts, Body, Created, Updated FROM PluginRecord
			WHERE BlogRef = :blogId AND PluginName = :plugin AND Kind = :kind AND KeyHash = :keyHash", {
			blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
			plugin: { value: left(arguments.pluginName, 64), cfsqltype: "cf_sql_varchar" },
			kind: { value: left(arguments.kind, 32), cfsqltype: "cf_sql_varchar" },
			keyHash: { value: keyHash(arguments.key), cfsqltype: "cf_sql_varchar" }
		}, { datasource: application.dsn });
		return rows.recordCount ? rowToRecord(rows, 1) : {};
	}

	/**
	 * @hint Records of one kind. filter: key (exact), ref1, ref2, dueBefore (a date: only records due by then), olderThanDays (by
	 * Updated), max (default 100, at most 1000), order ("due", "newest" (default), "oldest").
	 */
	public array function find(required string pluginName, required string kind, struct filter = {}) output="false" {
		var where = whereFor(arguments.pluginName, arguments.kind, arguments.filter);
		var max = min(1000, max(1, int(val(arguments.filter.max ?: 100))));
		var order = "Updated DESC, PluginRecordId DESC";
		var rows = "";
		var out = [];
		var i = 0;
		ensureTable();
		switch (arguments.filter.order ?: "newest") {
			case "due":
				order = "DueAt ASC, PluginRecordId ASC";
				break;
			case "oldest":
				order = "Created ASC, PluginRecordId ASC";
				break;
			case "created":
				order = "Created DESC, PluginRecordId DESC";
				break;
		}
		rows = queryExecute("SELECT RecordKey, Ref1, Ref2, DueAt, Attempts, Body, Created, Updated FROM PluginRecord WHERE #where.sql# ORDER BY #order#",
			where.params, { datasource: application.dsn, maxrows: max });
		for (i = 1; i lte rows.recordCount; i++) {
			arrayAppend(out, rowToRecord(rows, i));
		}
		return out;
	}

	public numeric function count(required string pluginName, required string kind, struct filter = {}) output="false" {
		var where = whereFor(arguments.pluginName, arguments.kind, arguments.filter);
		ensureTable();
		return val(queryExecute("SELECT COUNT(*) AS n FROM PluginRecord WHERE #where.sql#", where.params, { datasource: application.dsn }).n);
	}

	public void function delete(required string pluginName, required string kind, required string key) output="false" {
		ensureTable();
		queryExecute("DELETE FROM PluginRecord WHERE BlogRef = :blogId AND PluginName = :plugin AND Kind = :kind AND KeyHash = :keyHash", {
			blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
			plugin: { value: left(arguments.pluginName, 64), cfsqltype: "cf_sql_varchar" },
			kind: { value: left(arguments.kind, 32), cfsqltype: "cf_sql_varchar" },
			keyHash: { value: keyHash(arguments.key), cfsqltype: "cf_sql_varchar" }
		}, { datasource: application.dsn });
	}

	/**
	 * @hint Deletes the records of one kind that match the filter (ref1, ref2, olderThanDays, dueBefore). An empty filter deletes
	 * every record of the kind. Returns how many were deleted.
	 */
	public numeric function deleteMany(required string pluginName, required string kind, struct filter = {}) output="false" {
		var where = whereFor(arguments.pluginName, arguments.kind, arguments.filter);
		var howMany = 0;
		ensureTable();
		howMany = val(queryExecute("SELECT COUNT(*) AS n FROM PluginRecord WHERE #where.sql#", where.params, { datasource: application.dsn }).n);
		if (howMany) {
			queryExecute("DELETE FROM PluginRecord WHERE #where.sql#", where.params, { datasource: application.dsn });
		}
		return howMany;
	}

	/**
	 * @hint Keeps the newest records of a kind (by Updated) and deletes the rest. For logs, such as the last 500 deliveries.
	 */
	public void function keepNewest(required string pluginName, required string kind, required numeric keep, struct filter = {}) output="false" {
		var rows = find(arguments.pluginName, arguments.kind, { ref1: arguments.filter.ref1 ?: "", ref2: arguments.filter.ref2 ?: "", max: 1000, order: "newest" });
		var i = 0;
		for (i = int(arguments.keep) + 1; i lte arrayLen(rows); i++) {
			delete(arguments.pluginName, arguments.kind, rows[i]._key);
		}
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	private struct function whereFor(required string pluginName, required string kind, required struct filter) output="false" {
		var sql = "BlogRef = :blogId AND PluginName = :plugin AND Kind = :kind";
		var params = {
			blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
			plugin: { value: left(arguments.pluginName, 64), cfsqltype: "cf_sql_varchar" },
			kind: { value: left(arguments.kind, 32), cfsqltype: "cf_sql_varchar" }
		};
		if (len(arguments.filter.key ?: "")) {
			sql &= " AND KeyHash = :keyHash";
			params.keyHash = { value: keyHash(arguments.filter.key), cfsqltype: "cf_sql_varchar" };
		}
		if (len(arguments.filter.ref1 ?: "")) {
			sql &= " AND Ref1 = :ref1";
			params.ref1 = { value: left(toString(arguments.filter.ref1), 255), cfsqltype: "cf_sql_varchar" };
		}
		if (len(arguments.filter.ref2 ?: "")) {
			sql &= " AND Ref2 = :ref2";
			params.ref2 = { value: left(toString(arguments.filter.ref2), 255), cfsqltype: "cf_sql_varchar" };
		}
		if (isDate(arguments.filter.dueBefore ?: "")) {
			sql &= " AND DueAt IS NOT NULL AND DueAt <= :dueBefore";
			params.dueBefore = { value: wholeSecond(arguments.filter.dueBefore), cfsqltype: "cf_sql_timestamp" };
		}
		if (val(arguments.filter.olderThanDays ?: 0) gt 0) {
			sql &= " AND Updated < :olderThan";
			params.olderThan = { value: dateAdd("d", -val(arguments.filter.olderThanDays), now()), cfsqltype: "cf_sql_timestamp" };
		}
		return { sql: sql, params: params };
	}

	private struct function rowToRecord(required query rows, required numeric i) output="false" {
		var out = {};
		try {
			out = deserializeJSON(arguments.rows.Body[arguments.i]);
			if (not isStruct(out)) {
				out = { "value": out };
			}
		} catch (any readError) {
			out = {};
		}
		out["_key"] = toString(arguments.rows.RecordKey[arguments.i]);
		out["_ref1"] = toString(arguments.rows.Ref1[arguments.i] ?: "");
		out["_ref2"] = toString(arguments.rows.Ref2[arguments.i] ?: "");
		out["_dueAt"] = isDate(arguments.rows.DueAt[arguments.i] ?: "") ? arguments.rows.DueAt[arguments.i] : "";
		out["_attempts"] = val(arguments.rows.Attempts[arguments.i] ?: 0);
		out["_created"] = arguments.rows.Created[arguments.i];
		out["_updated"] = arguments.rows.Updated[arguments.i];
		return out;
	}

	private string function keyHash(required string key) output="false" {
		return lCase(hash(arguments.key, "SHA-256", "utf-8"));
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	public void function ensureTable() output="false" hint="Creates the PluginRecord table the first time it's needed, once per application start." {
		var updater = "";
		if (structKeyExists(application, "pluginRecordTableReady")) {
			return;
		}
		lock name="galaxiePluginRecordTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "pluginRecordTableReady")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("PluginRecord", {
					sqlServer: "CREATE TABLE PluginRecord (PluginRecordId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PluginName VARCHAR(64) NOT NULL, Kind VARCHAR(32) NOT NULL, KeyHash CHAR(64) NOT NULL, RecordKey NVARCHAR(1000) NOT NULL, Ref1 NVARCHAR(255) NULL, Ref2 NVARCHAR(255) NULL, DueAt DATETIME NULL, Attempts INT NOT NULL, Body NVARCHAR(MAX) NULL, Created DATETIME NOT NULL, Updated DATETIME NOT NULL)",
					mySql: "CREATE TABLE PluginRecord (PluginRecordId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PluginName VARCHAR(64) NOT NULL, Kind VARCHAR(32) NOT NULL, KeyHash CHAR(64) NOT NULL, RecordKey VARCHAR(1000) NOT NULL, Ref1 VARCHAR(255) NULL, Ref2 VARCHAR(255) NULL, DueAt DATETIME NULL, Attempts INT NOT NULL, Body LONGTEXT NULL, Created DATETIME NOT NULL, Updated DATETIME NOT NULL, INDEX (BlogRef, PluginName, Kind, KeyHash), INDEX (BlogRef, PluginName, Kind, Ref1), INDEX (BlogRef, PluginName, Kind, DueAt)) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE PluginRecord (PluginRecordId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PluginName VARCHAR(64) NOT NULL, Kind VARCHAR(32) NOT NULL, KeyHash CHAR(64) NOT NULL, RecordKey VARCHAR(1000) NOT NULL, Ref1 VARCHAR(255) NULL, Ref2 VARCHAR(255) NULL, DueAt TIMESTAMP NULL, Attempts INT NOT NULL, Body TEXT NULL, Created TIMESTAMP NOT NULL, Updated TIMESTAMP NOT NULL)"
				});
				// The lookups (SQL Server and PostgreSQL take their indexes separately; MySQL's are in the CREATE TABLE above). An index that
				// is already there, or a database that refuses, is no reason to stop: the table works without them, only slower.
				for (local.indexSql in [
					"CREATE INDEX IX_PluginRecord_Key ON PluginRecord (BlogRef, PluginName, Kind, KeyHash)",
					"CREATE INDEX IX_PluginRecord_Ref1 ON PluginRecord (BlogRef, PluginName, Kind, Ref1)",
					"CREATE INDEX IX_PluginRecord_Due ON PluginRecord (BlogRef, PluginName, Kind, DueAt)"
				]) {
					if (not findNoCase("mysql", application.databaseType) and not findNoCase("maria", application.databaseType)) {
						try {
							// PostgreSQL logs every failed statement and spoils the transaction it is in, so it is only asked once (2026-12-20).
							if (listFindNoCase("postgre,sqlite", application.databaseType)) {
								local.indexSql = replace(local.indexSql, "CREATE INDEX ", "CREATE INDEX IF NOT EXISTS ");
							}
							queryExecute(local.indexSql, {}, { datasource: application.dsn });
						} catch (any indexError) {}
					}
				}
				application.pluginRecordTableReady = true;
			}
		}
	}

	/**
	 * @hint The time without its milliseconds. MySQL rounds them to the nearest second, so a record due now could look
	 * due a second from now and be skipped.
	 */
	private date function wholeSecond(required date when) {
		return createDateTime(year(arguments.when), month(arguments.when), day(arguments.when), hour(arguments.when), minute(arguments.when), second(arguments.when));
	}
}
