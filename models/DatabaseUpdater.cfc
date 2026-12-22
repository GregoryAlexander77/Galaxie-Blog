component displayname="DatabaseUpdater" output="false" hint="Brings an existing blog's database (and files) up to the version of the code that was uploaded over it." {

	/*
	2026-11-21: converted from tags to script (no change in what it does).

	How updating works
	- The version of the code is in blog.cfc (application.blog.getVersion()). The version of the database is in the Blog.BlogVersion column (application.blog.getDbBlogVersion()).
	- ORM already adds new tables and columns by itself when the application restarts, so schema changes need nothing here. This component handles everything else: adding new reference data (fonts, themes, etc.), filling in values on new columns, and removing files that a release no longer ships.
	- Each release that needs something beyond that gets a script named after the version in /installer/updates/, for example 4.66.cfm. When the database version is lower than the code version, every script whose version is greater than the database version and no greater than the code version is run, oldest first, and the database version is saved after each one succeeds. A script that fails stops the update, and running the update again picks up at that script.
	- Scripts must be safe to run more than once, and must never overwrite the user's own settings or data. See the helper functions at the bottom of this component, which the scripts call.
	- Versions are compared as decimal numbers (4.65 is lower than 4.66, and 4.66 is lower than 4.7). Do not release a 4.10 after a 4.9.
	- This is run from the administrative site by a logged in administrator (see the runDatabaseUpdate function in ProxyController.cfc). It never runs by itself.
	*/

	variables.rootDirectory = "";
	variables.iniPath = "";
	variables.updatesDirectory = "";
	variables.runLog = [];

	public any function init(
		required string rootDirectory hint="The full path of the blog's root directory.",
		required string iniPath hint="The full path of the settings file, config/galaxie.ini.cfm."
	) output="false" {

		variables.rootDirectory = arguments.rootDirectory;
		if (not listFind("/,\", right(variables.rootDirectory, 1))) {
			variables.rootDirectory = variables.rootDirectory & "/";
		}
		variables.iniPath = arguments.iniPath;
		variables.updatesDirectory = variables.rootDirectory & "installer/updates/";

		return this;

	}

	//****************************************************************************************
	//	Status
	//*****************************************************************************************

	public array function getPendingMigrations(
		required string databaseVersion,
		required string codeVersion
	) output="false" hint="Returns the update scripts that have not been run yet, oldest first. Each item has the version, the file name and a description that comes from the script's header comment." {

		var pending = [];
		var scripts = "";
		var version = "";
		var source = "";
		var description = "";
		var descriptionMatch = "";

		if (not directoryExists(variables.updatesDirectory)) {
			return pending;
		}

		cfdirectory(action="list", directory=variables.updatesDirectory, name="scripts", filter="*.cfm");

		cfloop(query="scripts") {
			// The file name is the version, ie 4.66.cfm. Ignore anything else.
			version = reReplaceNoCase(scripts.name, "\.cfm$", "");
			if (reFind("^[0-9]+(\.[0-9]+)*$", version)
					and val(version) gt val(arguments.databaseVersion)
					and val(version) lte val(arguments.codeVersion)) {

				cffile(action="read", file="#variables.updatesDirectory##scripts.name#", variable="source", charset="utf-8");
				description = "";
				descriptionMatch = reFindNoCase("<" & "!---\s*description:\s*(.*?)\s*--->", source, 1, true);
				if (descriptionMatch.pos[1] gt 0) {
					description = mid(source, descriptionMatch.pos[2], descriptionMatch.len[2]);
				}

				arrayAppend(pending, { version: version, file: scripts.name, description: description });
			}
		}

		arraySort(pending, function(a, b) {
			if (val(a.version) lt val(b.version)) { return -1; }
			if (val(a.version) gt val(b.version)) { return 1; }
			return 0;
		});

		return pending;

	}

	public struct function getStatus() output="false" hint="Returns the version of the code, the version of the database, whether the database needs to be updated and the scripts that will be run." {

		var status = {};

		status.codeVersion = application.blog.getVersion();
		status.databaseVersion = application.blog.getDbBlogVersion();
		status.updateNeeded = val(status.databaseVersion) lt val(status.codeVersion);
		status.pending = getPendingMigrations(status.databaseVersion, status.codeVersion);

		return status;

	}

	//****************************************************************************************
	//	Running the update
	//*****************************************************************************************

	public struct function run() output="false" hint="Runs every pending update script in order and saves the new version. Returns a struct with a success flag, a message and a log of what was done." {

		// The keys are in quotes so that Adobe ColdFusion keeps their case when this is sent to the browser as json. Without quotes it sends SUCCESS and MESSAGE.
		var result = { "success": true, "message": "", "log": [], "fromVersion": "", "toVersion": "", "failedVersion": "" };
		var status = "";
		var migration = "";
		var ranUpdate = false;
		var migrationAt = 0;
		var migrationCount = 0;

		lock name="galaxieBlog.databaseUpdate" type="exclusive" timeout="5" throwOnTimeout="false" {

			ranUpdate = true;
			variables.runLog = [];
			noteProgress(1, 2, "Reading what needs to be updated");

			try {
			status = getStatus();
			migrationCount = max(arrayLen(status.pending), 1);
			result.fromVersion = status.databaseVersion;
			result.toVersion = status.databaseVersion;

			if (not status.updateNeeded) {
				result.message = "The database is already up to date.";
			} else {

				for (migration in status.pending) {

					migrationAt++;
					noteProgress(2 + (migrationAt - 1) * 96 / migrationCount, 2 + migrationAt * 96 / migrationCount, "Running the #migration.version# update (#migrationAt# of #migrationCount#): #migration.description#");
					addToLog("Running the #migration.version# update. #migration.description#");

					try {
						// The scripts run here, so they can call the helper functions below. Note: the path is relative to this component.
						include "../installer/updates/#migration.file#";
						/* 2026-10-13: write any entity changes the script made. The application sets
						ormsettings.flushAtRequestEnd = false, so an entitySave() that updates an existing row (eg. 4.8's ShowInMenu on
						the docs collections) is otherwise only kept in memory and lost at the end of the request; new rows are
						inserted at once, which is why most scripts never noticed. */
						ormFlush();
						stampVersion(migration.version, "Galaxie Blog " & migration.version);
						result.toVersion = migration.version;
						addToLog("Finished the #migration.version# update.");
					} catch (any cfcatch) {
						result.success = false;
						result.failedVersion = migration.version;
						result.message = "The #migration.version# update failed and nothing after it was run: #cfcatch.message#";
						if (len(cfcatch.detail)) {
							result.message = result.message & " " & cfcatch.detail;
						}
						addToLog("FAILED: " & result.message);
					}

					if (not result.success) {
						break;
					}

				}

				// There may not have been a script for this version (ORM handles the schema by itself). If everything went well, the database is now at the version of the code.
				if (result.success) {
					if (val(result.toVersion) lt val(status.codeVersion)) {
						stampVersion(status.codeVersion, application.blog.getVersionName());
						result.toVersion = status.codeVersion;
					}
					result.message = "The database was updated to version #result.toVersion#.";
					addToLog(result.message);
				}

			}
			} finally {
				// The bar stops here, whatever happened: the page shows the result.
				noteProgress(100, 100, result.success ? "Finished" : "Stopped", false);
			}

		}

		if (not ranUpdate) {
			result.success = false;
			result.message = "Another update is already running. Please try again in a minute.";
		}

		result.log = variables.runLog;

		return result;

	}

	private void function stampVersion(
		required string version,
		required string versionName
	) output="false" hint="Saves the version of the database." {

		application.blog.updateBlogVersion(arguments.version, arguments.versionName);
		application.dbBlogVersion = arguments.version;

		// The cached Blog object no longer has the new version.
		try {
			entityReload(application.BlogDbObj);
		} catch (any cfcatch) {}
		// And an update can change saved settings with a query that doesn't go through the entities (eg. 5.25's addresses):
		// read the Blog and BlogOption rows again on the next request (2026-12-09).
		structDelete(application, "blogRowsLoaded");

	}

	//****************************************************************************************
	//	Database steps (2026-12-18)
	//*****************************************************************************************
	/*
	A database step is a change to the database that one build needs, between versions. Before, these were .sql files that had to be
	pasted into each blog's database by hand, before its files were uploaded. Now each one is a file in /installer/updates/steps/,
	and the blog runs it by itself.
	- The name is the date, a number and a few words: 20261216-1-visitor-locations.cfm. Steps run in that order (date, then number).
	- Each step runs once for each blog, the next time the blog starts or is reinitialized (?reinit=1), before that request's page.
	  It is then written in the DatabaseStep table, so it isn't run again. A step that fails is not written down and stops the steps
	  after it: the next start or reinit runs it again. Blog Updates shows what ran and what failed.
	- A step only adds: tables, columns, longer columns, rows, values for new columns. It never renames, drops or shortens anything,
	  so the build before it still works on the database, and going back a release (galaxie-release rollback) stays safe.
	- A step must be safe to run again, and must never change what the owner set. The helpers in this component check before they
	  change anything; for anything else use runSql() with a statement for each database.
	- Steps run on every blog, whatever its database, and a new install runs them too.
	- The version scripts (/installer/updates/<version>.cfm, run from Blog Updates) are unchanged. A step already ran on every blog
	  that has the build, so a version script doesn't need to do it again.
	*/

	public void function ensureStepsTable() output="false" hint="The DatabaseStep table: the steps that ran on this blog." {
		createTableIfMissing("DatabaseStep", {
			"sqlServer": "CREATE TABLE DatabaseStep (DatabaseStepId INT NOT NULL IDENTITY(1,1) PRIMARY KEY, StepName NVARCHAR(100) NOT NULL UNIQUE, Ran DATETIME2 NULL, Seconds INT NULL, CodeVersion NVARCHAR(20) NULL)",
			"mySql": "CREATE TABLE DatabaseStep (DatabaseStepId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, StepName VARCHAR(100) NOT NULL UNIQUE, Ran DATETIME NULL, Seconds INT NULL, CodeVersion VARCHAR(20) NULL)",
			"postgre": "CREATE TABLE DatabaseStep (DatabaseStepId SERIAL PRIMARY KEY, StepName VARCHAR(100) NOT NULL UNIQUE, Ran TIMESTAMP NULL, Seconds INT NULL, CodeVersion VARCHAR(20) NULL)"
		});
	}

	public array function getSteps() output="false" hint="Every step in /installer/updates/steps/, in the order they run, each with its name, file, description, and whether and when it ran on this blog (done, ran)." {

		var steps = [];
		var files = "";
		var source = "";
		var found = "";
		var ranRows = "";
		var ranByName = {};
		var name = "";
		var step = "";
		var stepsDirectory = variables.updatesDirectory & "steps/";

		if (not directoryExists(stepsDirectory)) {
			return steps;
		}
		try {
			ranRows = queryExecute("SELECT StepName, Ran FROM DatabaseStep", {}, { datasource: application.dsn });
			cfloop(query="ranRows") {
				ranByName[lCase(ranRows.StepName)] = ranRows.Ran;
			}
		} catch (database cfcatch) {
			// No DatabaseStep table yet: nothing has run.
		}

		cfdirectory(action="list", directory=stepsDirectory, name="files", filter="*.cfm");
		cfloop(query="files") {
			name = reReplaceNoCase(files.name, "\.cfm$", "");
			// 20261216-1-visitor-locations. Anything else in the folder is left alone.
			if (not reFindNoCase("^[0-9]{8}-[0-9]{1,3}-[a-z0-9-]+$", name)) {
				continue;
			}
			cffile(action="read", file="#stepsDirectory##files.name#", variable="source", charset="utf-8");
			found = reFindNoCase("<" & "!---\s*description:\s*(.*?)\s*--->", source, 1, true);
			step = {
				name: name,
				file: files.name,
				date: listGetAt(name, 1, "-"),
				number: val(listGetAt(name, 2, "-")),
				description: found.pos[1] gt 0 ? mid(source, found.pos[2], found.len[2]) : "",
				done: structKeyExists(ranByName, lCase(name)),
				ran: structKeyExists(ranByName, lCase(name)) ? ranByName[lCase(name)] : ""
			};
			arrayAppend(steps, step);
		}

		arraySort(steps, function(a, b) {
			if (a.date neq b.date) { return compare(a.date, b.date); }
			if (a.number neq b.number) { return a.number lt b.number ? -1 : 1; }
			return compare(a.name, b.name);
		});

		return steps;

	}

	public struct function runSteps() output="false" hint="Runs the steps that haven't run on this blog yet, in order, and writes each one down. Stops at the first that fails. Application.cfc calls this once per start or reinit." {

		var result = { "success": true, "message": "", "ran": [], "failed": "", "log": [], "time": now() };
		var step = "";
		var started = 0;
		var gotLock = false;

		lock name="galaxieBlog.databaseUpdate" type="exclusive" timeout="10" throwOnTimeout="false" {

			gotLock = true;
			variables.runLog = [];
			ensureStepsTable();

			for (step in getSteps()) {
				if (step.done) {
					continue;
				}
				addToLog("Running the database step #step.name#. #step.description#");
				started = getTickCount();
				try {
					// The steps run here, so they can call the helpers of this component (as the version scripts do).
					include "../installer/updates/steps/#step.file#";
					// Write any entity changes the step made (see run()).
					ormFlush();
					recordStep(step.name, int((getTickCount() - started) / 1000));
					arrayAppend(result.ran, step.name);
					addToLog("Finished the database step #step.name#.");
				} catch (any cfcatch) {
					result.success = false;
					result.failed = step.name;
					result.message = "The database step #step.name# failed, and the steps after it were not run: #cfcatch.message#";
					if (len(cfcatch.detail ?: "")) {
						result.message = result.message & " " & cfcatch.detail;
					}
					addToLog("FAILED: " & result.message);
					break;
				}
			}

			if (result.success) {
				result.message = arrayLen(result.ran) ? "Ran #arrayLen(result.ran)# database step(s): #arrayToList(result.ran, ', ')#." : "No database steps to run.";
			}

		}

		if (not gotLock) {
			result.success = false;
			result.message = "A database update was already running; the steps run on the next start or reinit.";
		}

		result.log = variables.runLog;
		try {
			if (arrayLen(result.ran) or not result.success) {
				cflog(file="galaxieBlog", type=result.success ? "information" : "error", text=(request.galaxieLogSite ?: "") & "Database steps: #result.message#");
			}
		} catch (any cfcatch) {}

		return result;

	}

	private void function recordStep(required string name, required numeric seconds) output="false" {
		try {
			queryExecute("INSERT INTO DatabaseStep (StepName, Ran, Seconds, CodeVersion) VALUES (:n, :r, :s, :v)", {
				n: { value: arguments.name, cfsqltype: "cf_sql_varchar" },
				r: { value: now(), cfsqltype: "cf_sql_timestamp" },
				s: { value: arguments.seconds, cfsqltype: "cf_sql_integer" },
				v: { value: application.blog.getVersion(), cfsqltype: "cf_sql_varchar" }
			}, { datasource: application.dsn });
		} catch (database cfcatch) {
			// Another request or server wrote it down first (StepName is unique): that is fine.
			var again = queryExecute("SELECT StepName FROM DatabaseStep WHERE StepName = :n", { n: { value: arguments.name, cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
			if (not again.recordCount) {
				rethrow;
			}
		}
	}

	public void function runSql(
		required struct sqlByFlavor hint="Keys are the flavor names (sqlServer, mySql, postgre), as in createTableIfMissing; each value is one statement, or an array of statements run in order."
	) output="false" hint="Runs hand-written SQL for this blog's database, for a step the helpers don't cover. A database with no entry fails the step, so it is run again once the step has one. Write each statement so that it does nothing when its change is already there." {

		var flavorName = "";
		var statements = "";
		var statement = "";

		if (not len(application.databaseType ?: "")) {
			application.databaseType = getProfileString(variables.iniPath, "default", "databaseType");
		}
		flavorName = createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "DatabaseOrmTypes")).getFlavorName(application.databaseType);
		if (not len(flavorName) or not (structKeyExists(arguments.sqlByFlavor, flavorName) or (flavorName eq "sqlite" and structKeyExists(arguments.sqlByFlavor, "postgre")))) {
			throw(message="This step has no SQL for this database (#application.databaseType#).");
		}
		statements = arguments.sqlByFlavor[flavorName];
		// SQLite takes a step's PostgreSQL statements, put into its words, when the step has none of its own (2026-12-21).
		if (flavorName eq "sqlite" and not structKeyExists(arguments.sqlByFlavor, "sqlite")) {
			statements = arguments.sqlByFlavor["postgre"];
		}
		if (not isArray(statements)) {
			statements = [ statements ];
		}
		for (statement in statements) {
			queryExecute(statement, {}, { datasource: application.dsn });
		}
		addToLog("Ran #arrayLen(statements)# SQL statement(s) for #flavorName#.");

	}

	//****************************************************************************************
	//	Helpers for the update scripts in /installer/updates/
	//*****************************************************************************************

	public array function getRunLog() output="false" hint="The lines addToLog collected (the picture move check page shows them)." {
		return variables.runLog;
	}

	public void function clearRunLog() output="false" {
		variables.runLog = [];
	}

	public void function addToLog(
		required string message
	) output="false" hint="Adds a line to the log that is shown to the administrator when the update finishes." {

		arrayAppend(variables.runLog, arguments.message);
		// The line under the progress bar (2026-12-20): what the running update is doing now.
		try {
			if (structKeyExists(application, "databaseUpdateProgress") and application.databaseUpdateProgress.running) {
				application.databaseUpdateProgress.detail = left(arguments.message, 300);
			}
		} catch (any progressError) {}

	}

	//****************************************************************************************
	//	Progress (2026-12-20, owner: "can you add a progress bar here too")
	//*****************************************************************************************
	/*
	The database update is one request that can take minutes on an old blog. run() notes how far it is in the application scope:
	the update that is running (n of total), its share of the bar, and the last line it logged. update.cfm and Blog Updates ask
	every second (Settings.cfc databaseUpdateProgress) and move a bar. A note older than an hour is ignored.
	*/
	private void function noteProgress(
		required numeric percent,
		required numeric nextPercent,
		required string label,
		boolean running = true
	) output="false" {
		application.databaseUpdateProgress = {
			"running": arguments.running,
			"percent": min(round(arguments.percent), 100),
			"next": min(round(arguments.nextPercent), 100),
			"label": arguments.label,
			"detail": "",
			"at": now()
		};
	}

	public struct function progress() output="false" hint="How far the database update is: { running, percent, next (where the running update ends), label, detail (its last log line) }." {
		var p = application.databaseUpdateProgress ?: {};
		if (not structKeyExists(p, "at") or dateDiff("n", p.at, now()) gt 60) {
			return { "running": false, "percent": 0, "next": 0, "label": "", "detail": "" };
		}
		return { "running": p.running, "percent": p.percent, "next": p.next, "label": p.label, "detail": p.detail };
	}

	public void function createTableIfMissing(
		required string tableName,
		required struct createSqlByFlavor hint="Keys are DatabaseOrmTypes.cfc flavor names (sqlServer, mySql, etc. - see its own aliases struct, which already folds mariaDB into mySql) - each value is the full CREATE TABLE statement for that flavor. A flavor with no entry here is skipped (logged, not thrown), same as DatabaseOrmTypes.cfc's own leave-alone behavior for a database it doesn't recognize."
	) output="false" hint="Creates a table with raw SQL if it does not already exist. For a table that is managed directly with hand-written cfquery SQL rather than an ORM entity (see PageCollectionMemberLookup/PageCollectionDissolveNotice for the two that exist so far) - ORM's own dbcreate='update' only ever creates tables it knows about from a cfproperty-declared entity, so a raw-SQL table like this is otherwise never created for a fresh install or an existing install missing it. Safe to run more than once - does nothing if the table is already there." {

		var alreadyExists = "";
		var databaseOrmTypesObj = "";
		var flavorName = "";
		var createSql = "";

		// The table names come from the update scripts, never from a user, but only plain names are allowed here as they go into the SQL below.
		if (not reFind("^[A-Za-z][A-Za-z0-9_]*$", arguments.tableName)) {
			addToLog("Skipped the table '#arguments.tableName#': not a valid table name.");
			return;
		}

		// Does the table exist in the blog's own database? Selecting nothing from it succeeds if it does and errors if it does not. This used to look the name up in INFORMATION_SCHEMA.TABLES, but on MySQL and MariaDB that lists the tables of every database on the server, so when another Galaxie Blog database on the same server already had the table, it was never created for this blog (found in the 4.8 install test on Lucee and MariaDB, 2026-10-11).
		alreadyExists = true;
		try {
			queryExecute("SELECT 1 FROM #arguments.tableName# WHERE 1 = 0", {}, { datasource: application.dsn });
		} catch (database cfcatch) {
			alreadyExists = false;
		}
		if (alreadyExists) {
			addToLog("The #arguments.tableName# table already exists.");
			return;
		}

		// Same root-vs-subfolder instantiation pattern Application.cfc's own applyDatabaseOrmTypes() uses.
		if (len(application.baseProxyUrl) gt 0) {
			databaseOrmTypesObj = createObject("component", application.baseComponentPath & ".models.DatabaseOrmTypes");
		} else {
			databaseOrmTypesObj = createObject("component", "models.DatabaseOrmTypes");
		}
		flavorName = databaseOrmTypesObj.getFlavorName(application.databaseType);

		// 2026-12-21: Oracle takes the PostgreSQL statement, put into its words (oracleFromPostgre), unless it has its own.
		if (flavorName eq "oracle" and not structKeyExists(arguments.createSqlByFlavor, "oracle") and structKeyExists(arguments.createSqlByFlavor, "postgre")) {
			arguments.createSqlByFlavor["oracle"] = oracleFromPostgre(arguments.createSqlByFlavor["postgre"]);
			ensureOracleSequence(arguments.tableName);
		}
		// 2026-12-21: Apache Derby too (derbyFromPostgre).
		if (flavorName eq "db2" and not structKeyExists(arguments.createSqlByFlavor, "db2") and structKeyExists(arguments.createSqlByFlavor, "postgre")) {
			arguments.createSqlByFlavor["db2"] = db2FromPostgre(arguments.createSqlByFlavor["postgre"]);
		}
		if (flavorName eq "apacheDerby" and not structKeyExists(arguments.createSqlByFlavor, "apacheDerby") and structKeyExists(arguments.createSqlByFlavor, "postgre")) {
			arguments.createSqlByFlavor["apacheDerby"] = derbyFromPostgre(arguments.createSqlByFlavor["postgre"]);
		}
		// 2026-12-21: SQLite takes it too (sqliteFromPostgre).
		if (flavorName eq "sqlite" and not structKeyExists(arguments.createSqlByFlavor, "sqlite") and structKeyExists(arguments.createSqlByFlavor, "postgre")) {
			arguments.createSqlByFlavor["sqlite"] = sqliteFromPostgre(arguments.createSqlByFlavor["postgre"]);
		}
		// 2026-12-21: SQL Server's text columns are Unicode (ensureSqlServerUnicode).
		if (flavorName eq "sqlServer" and structKeyExists(arguments.createSqlByFlavor, "sqlServer")) {
			arguments.createSqlByFlavor["sqlServer"] = sqlServerUnicodeTypes(arguments.createSqlByFlavor["sqlServer"]);
		}
		if (not len(flavorName) or not structKeyExists(arguments.createSqlByFlavor, flavorName)) {
			addToLog("Could not create the #arguments.tableName# table - no CREATE TABLE statement is defined for this database (#application.databaseType#). Create it by hand; see the pagecollectionmemberlookup-missing-table-lucee memory for the SQL Server/MySQL versions.");
			return;
		}

		/* No preserveSingleQuotes() needed - these CREATE TABLE statements have no single-quoted literals in
		them (no DEFAULT values, no string columns with quoted defaults), so a plain variable reference is
		correct. preserveSingleQuotes() was tried here first and rejected by ACF with "Complex constructs are not
		supported with function preserveSingleQuotes" the moment its argument was a struct-key lookup rather than
		a bare variable - moot now since it isn't needed at all, but worth remembering if this function ever needs
		to accept a CREATE TABLE with a quoted default value in the future (assign the struct lookup to its own
		local variable first, then pass that variable - not the lookup expression itself). */
		createSql = arguments.createSqlByFlavor[flavorName];
		try {
			queryExecute(createSql, {}, { datasource: application.dsn });
		} catch (database cfcatch) {
			// Another request may have created the table between the check above and this statement (two requests finishing a new install at the same time, 2026-10-12). That is fine; anything else is a real error.
			var createError = cfcatch;
			try {
				queryExecute("SELECT 1 FROM #arguments.tableName# WHERE 1 = 0", {}, { datasource: application.dsn });
				addToLog("The #arguments.tableName# table was created by another request.");
				return;
			} catch (database cfcatch) {
				throw(object=createError);
			}
		}
		addToLog("Created the #arguments.tableName# table.");

	}

	public void function ensureRawSqlTables() output="false" hint="Creates the tables that are managed with raw SQL rather than an ORM entity (ORM's automatic table creation never sees them) if they are missing. Called by the 4.7 update script for existing blogs, and by Application.cfc when a brand new blog is installed - a new install starts at the current version, so it never runs the 4.7 script (found in the 4.8 install test, 2026-10-11: 'Invalid object name PageCollectionMemberLookup' when opening the first post). Safe to run more than once." {

		createTableIfMissing("PageCollectionMemberLookup", {
			"sqlServer": "CREATE TABLE PageCollectionMemberLookup (PageCollectionMemberLookupId INT NOT NULL IDENTITY(1,1) PRIMARY KEY, [Date] DATETIME2 NULL, PostRef INT NULL, PageCollectionRef INT NULL, SortOrder INT NULL)",
			"mySql": "CREATE TABLE PageCollectionMemberLookup (PageCollectionMemberLookupId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, Date DATETIME NULL, PostRef INT NULL, PageCollectionRef INT NULL, SortOrder INT NULL)",
			"postgre": "CREATE TABLE PageCollectionMemberLookup (PageCollectionMemberLookupId SERIAL PRIMARY KEY, Date TIMESTAMP NULL, PostRef INT NULL, PageCollectionRef INT NULL, SortOrder INT NULL)"
		});
		createTableIfMissing("PageCollectionDissolveNotice", {
			"sqlServer": "CREATE TABLE PageCollectionDissolveNotice (PageCollectionDissolveNoticeId INT NOT NULL IDENTITY(1,1) PRIMARY KEY, BlogRef INT NULL, Message NVARCHAR(500) NULL, Created DATETIME2 NULL, Dismissed BIT NOT NULL DEFAULT 0)",
			"mySql": "CREATE TABLE PageCollectionDissolveNotice (PageCollectionDissolveNoticeId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NULL, Message VARCHAR(500) NULL, Created DATETIME NULL, Dismissed TINYINT(1) NOT NULL DEFAULT 0)",
			// SMALLINT, not BOOLEAN, as the code compares Dismissed with 0 and 1 (2026-12-20).
			"postgre": "CREATE TABLE PageCollectionDissolveNotice (PageCollectionDissolveNoticeId SERIAL PRIMARY KEY, BlogRef INT NULL, Message VARCHAR(500) NULL, Created TIMESTAMP NULL, Dismissed SMALLINT NOT NULL DEFAULT 0)"
		});

	}

	public void function ensureOrmTables(
		required string tableNames hint="A list of the entities' table names, eg. 'WebForm,WebFormField,WebFormSubmission'."
	) output="false" hint="Makes sure the tables of new ORM entities exist (added for Forms, 2026-10-13). ORM creates them by itself when the application restarts (dbcreate='update'), but only if the entity's long text columns were already set for this database (DatabaseOrmTypes.cfc) - otherwise, on MySQL and MariaDB, the table is silently not created. If any table is missing, this sets the column types, reloads ORM and checks again. A table that is still missing stops the update with a message, so running the update again retries it. Safe to run more than once." {

		var tableName = "";
		var missing = "";
		var databaseType = "";

		for (tableName in listToArray(arguments.tableNames)) {
			if (not tableExists(tableName)) {
				missing = listAppend(missing, tableName);
			}
		}
		if (not len(missing)) {
			addToLog("The #replace(arguments.tableNames, ',', ', ', 'all')# tables already exist.");
			return;
		}

		addToLog("Missing: #replace(missing, ',', ', ', 'all')#. Setting the column types for this database and reloading ORM to create them.");
		databaseType = getProfileString(variables.iniPath, "default", "databaseType");
		if (len(databaseType)) {
			createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "DatabaseOrmTypes")).apply(databaseType, variables.rootDirectory & "models/entities/");
			// Application.cfc then knows the types are set for this database and does not apply them again.
			application.ormTypesAppliedFor = databaseType & "|" & variables.rootDirectory;
			// The flag Application.cfc reads (2026-12-09: kept in the server scope, by folder).
			if (not structKeyExists(server, "galaxieOrmTypesAppliedFor") or not isStruct(server.galaxieOrmTypesAppliedFor)) {
				server.galaxieOrmTypesAppliedFor = {};
			}
			server.galaxieOrmTypesAppliedFor[variables.rootDirectory] = databaseType;
		}
		ORMReload();

		for (tableName in listToArray(missing)) {
			if (not tableExists(tableName)) {
				throw(message="The #tableName# table could not be created. Make sure every file of this version was uploaded (including the models/entities folder), restart the blog and run the update again.");
			}
			addToLog("Created the #tableName# table.");
		}

	}

	public void function ensureColumns(
		required string tableName,
		required array columns hint="An array of { name, length } structs, eg. [ { name: 'HeroStyle', length: 20 } ], or { name, type: 'int' } for a whole number (2026-12-09)."
	) output="false" hint="Adds text columns that a release added to an entity, if they are missing (5.0, 2026-10-19). ORM adds them by itself when the application starts with the new entity files, but until it does every page that reads them fails; this makes the update itself certain. Each column is added as a nullable VARCHAR of its length, as ORM makes them. Safe to run more than once." {

		var column = "";
		var flavorName = "";
		var databaseOrmTypesObj = "";
		var quote = "";
		var alterSql = "";
		var columnType = "";

		if (not reFind("^[A-Za-z][A-Za-z0-9_]*$", arguments.tableName) or not tableExists(arguments.tableName)) {
			addToLog("Skipped the columns of '#arguments.tableName#': there is no such table.");
			return;
		}
		if (not len(application.databaseType ?: "")) {
			application.databaseType = getProfileString(variables.iniPath, "default", "databaseType");
		}
		if (len(application.baseProxyUrl) gt 0) {
			databaseOrmTypesObj = createObject("component", application.baseComponentPath & ".models.DatabaseOrmTypes");
		} else {
			databaseOrmTypesObj = createObject("component", "models.DatabaseOrmTypes");
		}
		flavorName = databaseOrmTypesObj.getFlavorName(application.databaseType);
		// 2026-12-20: no quotes on PostgreSQL either. The names there are all lower case (DatabaseOrmTypes.cfc makes the ORM's
		// keyword names lower case too), and a name without quotes is read in lower case, so ALTER TABLE Post finds post.
		quote = "";

		for (column in arguments.columns) {
			if (not reFind("^[A-Za-z][A-Za-z0-9_]*$", column.name) or not ((column.type ?: "") eq "int" or isNumeric(column.length ?: ""))) {
				addToLog("Skipped the column '#column.name#': not a valid column.");
				continue;
			}
			if (columnExists(arguments.tableName, column.name, quote)) {
				continue;
			}
			columnType = (column.type ?: "") eq "int" ? "INT" : "VARCHAR(#int(column.length)#)";
			switch (flavorName) {
				case "sqlServer": alterSql = "ALTER TABLE #arguments.tableName# ADD #column.name# #sqlServerUnicodeTypes(columnType)# NULL"; break;
				case "mySql": alterSql = "ALTER TABLE #arguments.tableName# ADD COLUMN #column.name# #columnType# NULL"; break;
				case "postgre": alterSql = "ALTER TABLE #arguments.tableName# ADD COLUMN #column.name# #columnType# NULL"; break;
				case "oracle": alterSql = "ALTER TABLE #sqlName(arguments.tableName)# ADD (#sqlName(column.name)# #replace(columnType, 'VARCHAR(', 'VARCHAR2(')# NULL)"; break;
				case "sqlite": alterSql = "ALTER TABLE #arguments.tableName# ADD COLUMN #column.name# #columnType# NULL"; break;
				// Derby has no NULL constraint word: a column may be NULL unless it says NOT NULL.
				case "apacheDerby": alterSql = "ALTER TABLE #sqlName(arguments.tableName)# ADD COLUMN #sqlName(column.name)# #columnType#"; break;
				case "db2": alterSql = "ALTER TABLE #arguments.tableName# ADD COLUMN #column.name# #db2FromPostgre(columnType)#"; break;
				default:
					addToLog("Could not add #arguments.tableName#.#column.name# on this database (#application.databaseType#); restarting the blog lets ORM add it.");
					continue;
			}
			try {
				queryExecute(alterSql, {}, { datasource: application.dsn });
				addToLog("Added the column #arguments.tableName#.#column.name#.");
			} catch (database cfcatch) {
				// Another request (or ORM, on an application start) may have added it in the meantime.
				if (not columnExists(arguments.tableName, column.name, quote)) {
					rethrow;
				}
			}
		}

	}

	public boolean function unlimitColumn(
		required string tableName,
		required string columnName
	) output="false" hint="Makes a text column hold text of any length (2026-12-17: MemberDetail.DetailValue, since a long list of Microsoft groups was cut off at 2,000 characters). True when the column is that now. Never fails the caller." {

		var flavorName = "";
		var current = "";
		var schemaWhere = { sqlServer: "", mySql: " AND TABLE_SCHEMA = DATABASE()", postgre: " AND table_schema = current_schema()" };
		try {
			if (not reFind("^[A-Za-z][A-Za-z0-9_]*$", arguments.tableName) or not reFind("^[A-Za-z][A-Za-z0-9_]*$", arguments.columnName)) {
				return false;
			}
			if (not len(application.databaseType ?: "")) {
				application.databaseType = getProfileString(variables.iniPath, "default", "databaseType");
			}
			flavorName = createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "DatabaseOrmTypes")).getFlavorName(application.databaseType);
			// SQLite holds text of any length in any text column (2026-12-21).
			if (flavorName eq "sqlite") {
				return true;
			}
			if (not structKeyExists(schemaWhere, flavorName)) {
				return false;
			}
			// LOWER: PostgreSQL keeps the plain names these tables were made with in lower case.
			current = queryExecute("SELECT DATA_TYPE AS ColumnKind, CHARACTER_MAXIMUM_LENGTH AS ColumnLength FROM INFORMATION_SCHEMA.COLUMNS WHERE LOWER(TABLE_NAME) = :t AND LOWER(COLUMN_NAME) = :c" & schemaWhere[flavorName],
				{ t: lCase(arguments.tableName), c: lCase(arguments.columnName) }, { datasource: application.dsn });
			if (not current.recordCount) {
				return false;
			}
			if (not listFindNoCase("varchar,nvarchar,character varying", current.ColumnKind) or not isNumeric(current.ColumnLength) or current.ColumnLength lt 0) {
				return true;
			}
			switch (flavorName) {
				case "sqlServer": queryExecute("ALTER TABLE #arguments.tableName# ALTER COLUMN #arguments.columnName# NVARCHAR(MAX) NULL", {}, { datasource: application.dsn }); break;
				case "mySql": queryExecute("ALTER TABLE #arguments.tableName# MODIFY COLUMN #arguments.columnName# MEDIUMTEXT NULL", {}, { datasource: application.dsn }); break;
				case "postgre": queryExecute("ALTER TABLE #arguments.tableName# ALTER COLUMN #arguments.columnName# TYPE TEXT", {}, { datasource: application.dsn }); break;
			}
			addToLog("#arguments.tableName#.#arguments.columnName# holds text of any length now.");
			return true;
		} catch (any unlimitError) {
			addToLog("Couldn't make #arguments.tableName#.#arguments.columnName# longer: #unlimitError.message#");
			return false;
		}

	}

	public void function widenColumn(
		required string tableName,
		required string columnName,
		required numeric length,
		string indexName = "" hint="An index on the column that SQL Server must drop before it can change it; ensureLogIndexes() makes it again."
	) output="false" hint="Makes a text column longer, when it is shorter (2026-12-16: IpAddress.IpAddress from 25 to 45, for IPv6). ORM never widens a column it already made. Never makes one shorter, never fails the caller: a column it can't change is written to the update log." {

		var flavorName = "";
		var current = "";
		var dataType = "";
		try {
			if (not reFind("^[A-Za-z][A-Za-z0-9_]*$", arguments.tableName) or not reFind("^[A-Za-z][A-Za-z0-9_]*$", arguments.columnName) or not tableExists(arguments.tableName)) {
				return;
			}
			if (not len(application.databaseType ?: "")) {
				application.databaseType = getProfileString(variables.iniPath, "default", "databaseType");
			}
			flavorName = createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "DatabaseOrmTypes")).getFlavorName(application.databaseType);
			switch (flavorName) {
				case "sqlServer":
					current = queryExecute("SELECT DATA_TYPE, CHARACTER_MAXIMUM_LENGTH AS Len FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = :t AND COLUMN_NAME = :c",
						{ t: arguments.tableName, c: arguments.columnName }, { datasource: application.dsn });
					break;
				case "mySql":
					current = queryExecute("SELECT DATA_TYPE, CHARACTER_MAXIMUM_LENGTH AS Len FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = :t AND COLUMN_NAME = :c",
						{ t: arguments.tableName, c: arguments.columnName }, { datasource: application.dsn });
					break;
				case "postgre":
					current = queryExecute("SELECT data_type AS DATA_TYPE, character_maximum_length AS Len FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = :t AND column_name = :c",
						{ t: lCase(arguments.tableName), c: lCase(arguments.columnName) }, { datasource: application.dsn });
					break;
				case "oracle":
					current = queryExecute("SELECT DATA_TYPE, CHAR_LENGTH AS Len FROM USER_TAB_COLUMNS WHERE TABLE_NAME = :t AND COLUMN_NAME = :c",
						{ t: uCase(arguments.tableName), c: uCase(arguments.columnName) }, { datasource: application.dsn });
					break;
				// SQLite doesn't hold a text column to its length (2026-12-21): nothing to do.
				case "sqlite":
					return;
				case "apacheDerby":
				case "db2":
					current = queryExecute("SELECT 'VARCHAR' AS DATA_TYPE, 0 AS Len FROM SYSIBM.SYSDUMMY1 WHERE 1 = 0", {}, { datasource: application.dsn });
					break;
				default:
					addToLog("Left #arguments.tableName#.#arguments.columnName# as it is on this database (#application.databaseType#).");
					return;
			}
			if (not current.recordCount or not isNumeric(current.Len) or current.Len lt 0 or current.Len ge arguments.length) {
				return;
			}
			dataType = lCase(current.DATA_TYPE) eq "nvarchar" ? "NVARCHAR" : "VARCHAR";
			switch (flavorName) {
				case "sqlServer":
					if (len(arguments.indexName) and reFind("^[A-Za-z][A-Za-z0-9_]*$", arguments.indexName)) {
						queryExecute("IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = :i AND object_id = OBJECT_ID(:t)) DROP INDEX #arguments.indexName# ON #arguments.tableName#",
							{ i: arguments.indexName, t: arguments.tableName }, { datasource: application.dsn });
					}
					queryExecute("ALTER TABLE #arguments.tableName# ALTER COLUMN #arguments.columnName# #dataType#(#int(arguments.length)#) NULL", {}, { datasource: application.dsn });
					break;
				case "mySql":
					queryExecute("ALTER TABLE #arguments.tableName# MODIFY COLUMN #arguments.columnName# VARCHAR(#int(arguments.length)#) NULL", {}, { datasource: application.dsn });
					break;
				case "postgre":
					queryExecute("ALTER TABLE #arguments.tableName# ALTER COLUMN #arguments.columnName# TYPE VARCHAR(#int(arguments.length)#)", {}, { datasource: application.dsn });
					break;
				case "oracle":
					queryExecute("ALTER TABLE #sqlName(arguments.tableName)# MODIFY (#sqlName(arguments.columnName)# VARCHAR2(#int(arguments.length)# CHAR))", {}, { datasource: application.dsn });
					break;
			}
			addToLog("Made #arguments.tableName#.#arguments.columnName# #int(arguments.length)# characters long (it was #current.Len#).");
		} catch (any widenError) {
			addToLog("Couldn't make #arguments.tableName#.#arguments.columnName# longer: #widenError.message#");
		}

	}

	public void function ensureLogIndexes() output="false" hint="The indexes the visitor log and its lookups need (2026-10-27). ORM creates these tables with primary keys only, so a blog's visitor tracking, ban checks, traffic cards and log clean-up read through whole tables, and got slower as the logs grew (gregoryalexander.com and galaxieblog.org, 10-23 to 10-27). Run by a new install and by the 5.0 update; adds only what is missing, never fails the caller." {
		ensureIndexes([
			{ name: "IX_IpAddress_IpAddress", table: "IpAddress", columns: [ { name: "IpAddress", prefix: 64 } ] },
			{ name: "IX_HttpUserAgent_HttpUserAgent", table: "HttpUserAgent", columns: [ { name: "HttpUserAgent", prefix: 191 } ] },
			{ name: "IX_HttpReferrer_HttpReferrer", table: "HttpReferrer", columns: [ { name: "HttpReferrer", prefix: 191 } ] },
			{ name: "IX_AnonymousUser_IpAddressRef_HttpUserAgentRef", table: "AnonymousUser", columns: [ { name: "IpAddressRef" }, { name: "HttpUserAgentRef" } ] },
			{ name: "IX_AnonymousUser_Date", table: "AnonymousUser", columns: [ { name: "Date" } ] },
			{ name: "IX_VisitorLog_AnonymousUserRef", table: "VisitorLog", columns: [ { name: "AnonymousUserRef" } ] },
			{ name: "IX_VisitorLog_Date", table: "VisitorLog", columns: [ { name: "Date" } ] },
			{ name: "IX_VisitorLog_HttpReferrerRef", table: "VisitorLog", columns: [ { name: "HttpReferrerRef" } ] },
			{ name: "IX_VisitorLog_PostRef_Date", table: "VisitorLog", columns: [ { name: "PostRef" }, { name: "Date" } ] },
			{ name: "IX_PostRead_AnonymousUserRef", table: "PostRead", columns: [ { name: "AnonymousUserRef" } ] },
			{ name: "IX_PostRead_Date_PostRef", table: "PostRead", columns: [ { name: "Date" }, { name: "PostRef" } ] },
			{ name: "IX_AdminLog_AnonymousUserRef", table: "AdminLog", columns: [ { name: "AnonymousUserRef" } ] },
			{ name: "IX_ErrorLog_AnonymousUserRef", table: "ErrorLog", columns: [ { name: "AnonymousUserRef" } ] },
			{ name: "IX_PostRating_AnonymousUserRef", table: "PostRating", columns: [ { name: "AnonymousUserRef" } ] },
			{ name: "IX_Subscriber_AnonymousUserRef", table: "Subscriber", columns: [ { name: "AnonymousUserRef" } ] },
			{ name: "IX_SearchQuery_AnonymousUserRef", table: "SearchQuery", columns: [ { name: "AnonymousUserRef" } ] }
		]);
	}

	public numeric function ensureContentIndexes() output="false" hint="The indexes the posts, comments, scenes, forms, bookings, shop and members tables need (2026-11-04, owner). SQL Server and PostgreSQL don't index the columns that point to another table (the ...Ref columns), and the ORM doesn't either, so every post list joined its categories, tags and pictures by reading whole tables; the tables Galaxie makes itself had no indexes on any database. MySQL and MariaDB already index the ORM's links, so there only the missing ones are added. Run by a new install and, once, on an application start (Application.cfc); returns how many were left for tables that don't exist yet, so it runs again until they are done. Adds only what is missing, never fails the caller." {
		return ensureIndexes([
			// Translations (5.35): a post's versions are found by their group, and lists filter by language.
			{ name: "IX_Post_TranslationGroup", table: "Post", columns: [ { name: "TranslationGroup", prefix: 40 } ] },
			{ name: "IX_Post_Language", table: "Post", columns: [ { name: "Language", prefix: 20 }, { name: "BlogRef" } ] },
			{ name: "IX_PostCategoryLookup_PostRef", table: "PostCategoryLookup", columns: [ { name: "PostRef" } ] },
			{ name: "IX_PostCategoryLookup_CategoryRef", table: "PostCategoryLookup", columns: [ { name: "CategoryRef" } ] },
			{ name: "IX_PostTagLookup_PostRef", table: "PostTagLookup", columns: [ { name: "PostRef" } ] },
			{ name: "IX_PostTagLookup_TagRef", table: "PostTagLookup", columns: [ { name: "TagRef" } ] },
			{ name: "IX_PostMedia_PostRef", table: "PostMedia", columns: [ { name: "PostRef" } ] },
			{ name: "IX_PostMedia_MediaRef", table: "PostMedia", columns: [ { name: "MediaRef" } ] },
			{ name: "IX_RelatedPost_PostRef", table: "RelatedPost", columns: [ { name: "PostRef" } ] },
			{ name: "IX_RelatedPost_RelatedPostRef", table: "RelatedPost", columns: [ { name: "RelatedPostRef" } ] },
			{ name: "IX_PostRssFeed_PostRef", table: "PostRssFeed", columns: [ { name: "PostRef" } ] },
			{ name: "IX_PostSubscriber_PostRef", table: "PostSubscriber", columns: [ { name: "PostRef" } ] },
			{ name: "IX_PostSubscriber_SubscriberRef", table: "PostSubscriber", columns: [ { name: "SubscriberRef" } ] },
			{ name: "IX_Comment_PostRef", table: "Comment", columns: [ { name: "PostRef" } ] },
			{ name: "IX_CommentMedia_CommentRef", table: "CommentMedia", columns: [ { name: "CommentRef" } ] },
			{ name: "IX_CommentRead_CommentRef", table: "CommentRead", columns: [ { name: "CommentRef" } ] },
			{ name: "IX_CommentRead_UserRef", table: "CommentRead", columns: [ { name: "UserRef" } ] },
			{ name: "IX_Notification_PostRef", table: "Notification", columns: [ { name: "PostRef" } ] },
			{ name: "IX_BlogEventSetting_PostRef_SettingName", table: "BlogEventSetting", columns: [ { name: "PostRef" }, { name: "SettingName" } ] },
			{ name: "IX_SceneSection_SceneRef", table: "SceneSection", columns: [ { name: "SceneRef" } ] },
			{ name: "IX_SceneLayer_SceneSectionRef", table: "SceneLayer", columns: [ { name: "SceneSectionRef" } ] },
			{ name: "IX_PageCollectionMemberLookup_PageCollectionRef", table: "PageCollectionMemberLookup", columns: [ { name: "PageCollectionRef" } ] },
			{ name: "IX_PageCollectionMemberLookup_PostRef", table: "PageCollectionMemberLookup", columns: [ { name: "PostRef" } ] },
			{ name: "IX_LocationOptionLookup_PostRef", table: "LocationOptionLookup", columns: [ { name: "PostRef" } ] },
			{ name: "IX_AdminNote_Kind_ItemId", table: "AdminNote", columns: [ { name: "Kind" }, { name: "ItemId" } ] },
			{ name: "IX_WebFormField_WebFormRef", table: "WebFormField", columns: [ { name: "WebFormRef" } ] },
			{ name: "IX_WebFormSubmission_WebFormRef", table: "WebFormSubmission", columns: [ { name: "WebFormRef" } ] },
			{ name: "IX_WebFormSubmission_ManageToken", table: "WebFormSubmission", columns: [ { name: "ManageToken" } ] },
			{ name: "IX_Booking_BookingTypeRef", table: "Booking", columns: [ { name: "BookingTypeRef" } ] },
			{ name: "IX_Booking_ManageToken", table: "Booking", columns: [ { name: "ManageToken" } ] },
			{ name: "IX_AvailabilityRule_BookingTypeRef", table: "AvailabilityRule", columns: [ { name: "BookingTypeRef" } ] },
			{ name: "IX_AvailabilityException_BookingTypeRef", table: "AvailabilityException", columns: [ { name: "BookingTypeRef" } ] },
			{ name: "IX_ShopOrder_OrderToken", table: "ShopOrder", columns: [ { name: "OrderToken" } ] },
			{ name: "IX_ShopOrderItem_ShopOrderRef", table: "ShopOrderItem", columns: [ { name: "ShopOrderRef" } ] },
			{ name: "IX_ShopOrderItem_DownloadToken", table: "ShopOrderItem", columns: [ { name: "DownloadToken" } ] },
			{ name: "IX_Payment_ProviderSessionId", table: "Payment", columns: [ { name: "ProviderSessionId", prefix: 191 } ] },
			{ name: "IX_MemberLoginToken_TokenHash", table: "MemberLoginToken", columns: [ { name: "TokenHash" } ] },
			{ name: "IX_MemberRememberToken_TokenHash", table: "MemberRememberToken", columns: [ { name: "TokenHash" } ] }
		]);
	}

	public numeric function ensureIndexes(
		required array indexes
	) output="false" hint="Returns how many of the indexes were left for later because their table doesn't exist yet (2026-11-04). Adds indexes that are missing (2026-10-27). Each is an { name, table, columns: [ { name, prefix (optional: how many characters of a text column MySQL/MariaDB index) } ] }. Skipped when the table or a column is missing, or when the table already has an index that starts with the same column (whatever its name: one made by hand, or the one MySQL makes for a foreign key). Errors are logged, never thrown." {
		var ix = "";
		var col = "";
		var flavorName = "";
		var databaseOrmTypesObj = "";
		var found = "";
		var colList = "";
		var createSql = "";
		var valid = true;
		var tablesMissing = 0;
		try {
			if (not len(application.databaseType ?: "")) {
				application.databaseType = getProfileString(variables.iniPath, "default", "databaseType");
			}
			if (len(application.baseProxyUrl ?: "") gt 0) {
				databaseOrmTypesObj = createObject("component", application.baseComponentPath & ".models.DatabaseOrmTypes");
			} else {
				databaseOrmTypesObj = createObject("component", "models.DatabaseOrmTypes");
			}
			flavorName = databaseOrmTypesObj.getFlavorName(application.databaseType);
		} catch (any cfcatch) {
			addToLog("Indexes skipped: the database type could not be read (#cfcatch.message#).");
			return 0;
		}
		for (ix in arguments.indexes) {
			try {
				valid = reFind("^[A-Za-z][A-Za-z0-9_]*$", ix.name) and tableExists(ix.table);
				// Some tables are only made the first time their feature is used (Admin notes, the shop...): count them, so the caller can try again later.
				if (not valid and reFind("^[A-Za-z][A-Za-z0-9_]*$", ix.name)) { tablesMissing++; }
				if (valid) {
					for (col in ix.columns) {
						if (not reFind("^[A-Za-z][A-Za-z0-9_]*$", col.name) or not columnExists(ix.table, col.name)) { valid = false; }
					}
				}
				if (not valid) {
					continue;
				}
				// Already indexed on this column?
				switch (flavorName) {
					case "sqlServer":
						found = queryExecute("
							SELECT COUNT(*) AS n FROM sys.index_columns ic JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
							WHERE ic.object_id = OBJECT_ID(:tableName) AND ic.key_ordinal = 1
							AND c.name = :columnName
						", { tableName: { value: ix.table, cfsqltype: "cf_sql_varchar" }, columnName: { value: ix.columns[1].name, cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
						break;
					case "mySql":
						found = queryExecute("
							SELECT COUNT(*) AS n FROM information_schema.STATISTICS
							WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = :tableName
							AND COLUMN_NAME = :columnName AND SEQ_IN_INDEX = 1
						", { tableName: { value: ix.table, cfsqltype: "cf_sql_varchar" }, columnName: { value: ix.columns[1].name, cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
						break;
					case "postgre":
						found = queryExecute("
							SELECT COUNT(*) AS n FROM pg_indexes WHERE indexname IN (:lowerName, :indexName)
						", { lowerName: { value: lCase(ix.name), cfsqltype: "cf_sql_varchar" }, indexName: { value: ix.name, cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
						break;
					// 2026-12-21: Oracle keeps its names in upper case, and refuses a second index on the same columns.
					case "oracle":
						found = queryExecute("
							SELECT COUNT(*) AS n FROM USER_IND_COLUMNS WHERE TABLE_NAME = :tableName AND COLUMN_NAME = :columnName AND COLUMN_POSITION = 1
						", { tableName: { value: uCase(ix.table), cfsqltype: "cf_sql_varchar" }, columnName: { value: uCase(ix.columns[1].name), cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
						break;
					// 2026-12-21: SQLite, by the index's name (CREATE INDEX IF NOT EXISTS below makes it safe either way).
					case "sqlite":
						found = queryExecute("
							SELECT COUNT(*) AS n FROM sqlite_master WHERE type = 'index' AND LOWER(name) = :indexName
						", { indexName: { value: lCase(ix.name), cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
						break;
					// 2026-12-21: Apache Derby, by the index's name (in upper case, as Derby keeps it).
					case "apacheDerby":
						found = queryExecute("
							SELECT COUNT(*) AS n FROM SYS.SYSCONGLOMERATES WHERE ISINDEX = TRUE AND CONGLOMERATENAME = :indexName
						", { indexName: { value: uCase(ix.name), cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
						break;
					// 2026-12-21: IBM Db2, by the index's name in this schema (upper case).
					case "db2":
						found = queryExecute("
							SELECT COUNT(*) AS n FROM SYSCAT.INDEXES WHERE INDSCHEMA = CURRENT SCHEMA AND INDNAME = :indexName
						", { indexName: { value: uCase(ix.name), cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
						break;
					default:
						addToLog("Index #ix.name# not added: no index statement for this database (#application.databaseType#).");
						continue;
				}
				if (val(found.n) gt 0) {
					continue;
				}
				colList = "";
				for (col in ix.columns) {
					switch (flavorName) {
						case "sqlServer": colList = listAppend(colList, "[#col.name#]"); break;
						case "mySql":
							// A prefix only on a text column longer than it (MySQL refuses a prefix as long as the column, eg. IpAddress).
							if (structKeyExists(col, "prefix")) {
								found = queryExecute("
									SELECT CHARACTER_MAXIMUM_LENGTH AS len FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE()
									AND TABLE_NAME = :tableName AND COLUMN_NAME = :columnName
								", { tableName: { value: ix.table, cfsqltype: "cf_sql_varchar" }, columnName: { value: col.name, cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
							}
							colList = listAppend(colList, "`#col.name#`" & (structKeyExists(col, "prefix") and (not isNumeric(found.len) or found.len gt col.prefix) ? "(#int(col.prefix)#)" : ""));
							break;
						// 2026-12-20: without quotes, so PostgreSQL reads the names in lower case, as they are there.
						case "postgre": colList = listAppend(colList, col.name); break;
						case "oracle": colList = listAppend(colList, sqlName(col.name)); break;
						case "sqlite": colList = listAppend(colList, col.name); break;
						case "apacheDerby": colList = listAppend(colList, sqlName(col.name)); break;
						case "db2": colList = listAppend(colList, col.name); break;
					}
				}
				switch (flavorName) {
					case "sqlServer": createSql = "CREATE NONCLUSTERED INDEX [#ix.name#] ON [#ix.table#] (#colList#)"; break;
					case "mySql": createSql = "CREATE INDEX `#ix.name#` ON `#ix.table#` (#colList#)"; break;
					case "postgre": createSql = "CREATE INDEX IF NOT EXISTS #ix.name# ON #ix.table# (#colList#)"; break;
					case "oracle": createSql = "CREATE INDEX #ix.name# ON #sqlName(ix.table)# (#colList#)"; break;
					case "sqlite": createSql = "CREATE INDEX IF NOT EXISTS #ix.name# ON #ix.table# (#colList#)"; break;
					case "apacheDerby": createSql = "CREATE INDEX #ix.name# ON #sqlName(ix.table)# (#colList#)"; break;
					case "db2": createSql = "CREATE INDEX #ix.name# ON #ix.table# (#colList#)"; break;
				}
				queryExecute(createSql, {}, { datasource: application.dsn });
				addToLog("Added the index #ix.name#.");
			} catch (any cfcatch) {
				addToLog("Index #ix.name# not added: #cfcatch.message#");
			}
		}
		return tablesMissing;
	}

	//****************************************************************************************
	//	SQL Server: Unicode text columns (2026-12-21, owner)
	//*****************************************************************************************
	/*
	On SQL Server Galaxie's text columns were varchar, char, text and varchar(max). With the usual Latin collation they keep
	Western European letters only: Arabic, Chinese or Russian text turns into question marks. ensureSqlServerUnicode makes them
	nvarchar, nchar and nvarchar(max), table by table, each table in one transaction, keeping each column's length (a varchar
	longer than 4,000 becomes nvarchar(max)), its NULL or NOT NULL, its collation, and the indexes, defaults and statistics on it.
	It runs on every start (Application.cfc), and only does something when a column is still varchar, so a table or column made
	later (by ORM, or by Galaxie's own CREATE TABLE) is changed on the next start. A start spends at most secondsBudget on it;
	what's left is done on the next start.

	The datasource: Adobe ColdFusion sends text as Unicode only when its SQL Server datasource has "Enable High ASCII characters
	and Unicode for data sources configured for non-Latin characters" checked. The Microsoft driver Lucee and BoxLang use sends
	Unicode by default (sendStringParametersAsUnicode=true). Unicode columns are right either way: a varchar value compared with
	an nvarchar column still uses the column's index (the slow case is the other way round, a Unicode value against a varchar
	column, which is what Lucee did before this). Without the setting, Adobe ColdFusion still can't save non-Latin text, so
	datasourceSendsUnicode() says how it is set, for Blog Updates and the log.
	*/
	public boolean function datasourceSendsUnicode() output="false" hint="Whether the SQL Server datasource sends cf_sql_varchar values as Unicode (nvarchar), as SQL Server sees the parameter." {
		var q = queryExecute("SELECT CAST(SQL_VARIANT_PROPERTY(:p, 'BaseType') AS VARCHAR(30)) AS BaseType", { p: { value: "x", cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
		return listFindNoCase("nvarchar,nchar,ntext", trim(q.BaseType)) gt 0;
	}

	public query function getNonUnicodeColumns() output="false" hint="SQL Server: the varchar, char and text columns left in the blog's own tables." {
		return queryExecute("
			SELECT t.name AS TableName, s.name AS SchemaName, c.name AS ColumnName, ty.name AS TypeName, c.max_length AS MaxLength,
				c.is_nullable AS IsNullable, c.collation_name AS CollationName, c.column_id AS ColumnId
			FROM sys.columns c
			JOIN sys.tables t ON t.object_id = c.object_id
			JOIN sys.schemas s ON s.schema_id = t.schema_id
			JOIN sys.types ty ON ty.user_type_id = c.user_type_id
			WHERE t.is_ms_shipped = 0 AND ty.name IN ('varchar', 'char', 'text') AND c.is_computed = 0
			ORDER BY t.name, c.column_id", {}, { datasource: application.dsn });
	}

	public struct function ensureSqlServerUnicode(numeric secondsBudget = 120) output="false" hint="SQL Server: makes the text columns Unicode (see above). Returns { tables, columns, left, seconds, unicodeDatasource, message }." {
		var result = { "tables": 0, "columns": 0, "left": 0, "seconds": 0, "unicodeDatasource": "", "message": "", "failed": [] };
		var started = getTickCount();
		var cols = "";
		var byTable = {};
		var order = [];
		var key = "";
		var lockName = "galaxieBlog.sqlServerUnicode." & (application.dsn ?: "");
		var gotLock = false;
		if (getFlavorNameForUpdater() neq "sqlServer") {
			return result;
		}
		// One at a time (2026-12-22): two first requests after a start, or two blogs on one datasource, could both start it. The
		// second waits for the first and then reads the columns again, so it finds nothing left and does nothing.
		lock name="#lockName#" type="exclusive" timeout="#arguments.secondsBudget + 60#" throwOnTimeout="false" {
			gotLock = true;
			cols = getNonUnicodeColumns();
			if (not cols.recordCount) {
				return result;
			}
			try { result.unicodeDatasource = datasourceSendsUnicode(); } catch (any cfcatch) {}
			cfloop(query = "cols") {
				key = cols.SchemaName & "." & cols.TableName;
				if (not structKeyExists(byTable, key)) {
					byTable[key] = { schema: cols.SchemaName, table: cols.TableName, columns: [] };
					arrayAppend(order, key);
				}
				arrayAppend(byTable[key].columns, { name: cols.ColumnName, type: cols.TypeName, maxLength: cols.MaxLength, nullable: cols.IsNullable, collation: cols.CollationName });
			}
			for (key in order) {
				if ((getTickCount() - started) / 1000 gt arguments.secondsBudget) {
					break;
				}
				try {
					queryExecute(unicodeTableSql(byTable[key].schema, byTable[key].table, byTable[key].columns), {}, { datasource: application.dsn });
					result.tables++;
					result.columns += arrayLen(byTable[key].columns);
				} catch (any cfcatch) {
					arrayAppend(result.failed, byTable[key].table & ": " & cfcatch.message & " " & (cfcatch.detail ?: ""));
				}
			}
		}
		if (not gotLock) {
			// Another request kept it longer than the budget: it goes on there, or on the next start.
			return result;
		}
		result.left = getNonUnicodeColumns().recordCount;
		result.seconds = round((getTickCount() - started) / 100) / 10;
		result.message = "Unicode text columns: #result.columns# column(s) in #result.tables# table(s) changed in #result.seconds# s" &
			(result.left ? ", #result.left# left for the next start" : "") &
			(arrayLen(result.failed) ? ". Not changed: " & arrayToList(result.failed, "; ") : "") &
			(isBoolean(result.unicodeDatasource) and not result.unicodeDatasource ? ". The datasource doesn't send Unicode yet: on Adobe ColdFusion, check 'Enable High ASCII characters and Unicode' on its SQL Server datasource" : "") & ".";
		try {
			cflog(file = "galaxieBlog", type = arrayLen(result.failed) ? "error" : "information", text = (request.galaxieLogSite ?: "") & result.message);
		} catch (any cfcatch) {}
		return result;
	}

	public string function sqlServerUnicodeTypes(required string sql) output="false" hint="VARCHAR and CHAR as NVARCHAR and NCHAR, and TEXT or a length over 4,000 as NVARCHAR(MAX)." {
		var out = reReplaceNoCase(arguments.sql, "\bVARCHAR\(", "NVARCHAR(", "all");
		out = reReplaceNoCase(out, "\bCHAR\(", "NCHAR(", "all");
		out = reReplaceNoCase(out, "\bTEXT\b", "NVARCHAR(MAX)", "all");
		out = reReplaceNoCase(out, "\bNVARCHAR\((4[0-9]{3}[1-9]|4[0-9]{2}[1-9][0-9]|4[0-9][1-9][0-9]{2}|4[1-9][0-9]{3}|[5-9][0-9]{3}|[0-9]{5,})\)", "NVARCHAR(MAX)", "all");
		return out;
	}

	private string function getFlavorNameForUpdater() output="false" {
		var path = len(application.baseProxyUrl ?: "") gt 0 ? application.baseComponentPath & ".models.DatabaseOrmTypes" : "models.DatabaseOrmTypes";
		return createObject("component", path).getFlavorName(application.databaseType ?: "");
	}

	private string function unicodeTableSql(required string schema, required string table, required array columns) output="false" hint="One batch, in one transaction: drop what's on the columns, change them, make it again." {
		var full = "[#arguments.schema#].[#arguments.table#]";
		var names = [];
		var col = "";
		var sql = [];
		var drops = [];
		var makes = [];
		var q = "";
		var ix = "";
		var keyCols = "";
		var incCols = "";
		var newType = "";
		for (col in arguments.columns) {
			arrayAppend(names, "'" & replace(col.name, "'", "''", "all") & "'");
		}
		// Indexes and key constraints on any of these columns (as a key or included column).
		q = queryExecute("
			SELECT DISTINCT i.index_id AS IndexId, i.name AS IndexName, i.type_desc AS TypeDesc, i.is_unique AS IsUnique, i.is_primary_key AS IsPk,
				i.is_unique_constraint AS IsUq, i.has_filter AS HasFilter, i.filter_definition AS FilterDef
			FROM sys.indexes i JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
			JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
			WHERE i.object_id = OBJECT_ID(:t) AND c.name IN (#arrayToList(names)#)", { t: arguments.schema & "." & arguments.table }, { datasource: application.dsn });
		cfloop(query = "q") {
			ix = queryExecute("
				SELECT c.name AS ColumnName, ic.is_descending_key AS IsDesc, ic.is_included_column AS IsIncluded
				FROM sys.index_columns ic JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
				WHERE ic.object_id = OBJECT_ID(:t) AND ic.index_id = :i ORDER BY ic.is_included_column, ic.key_ordinal, ic.index_column_id",
				{ t: arguments.schema & "." & arguments.table, i: { value: q.IndexId, cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
			keyCols = ""; incCols = "";
			cfloop(query = "ix") {
				if (ix.IsIncluded) { incCols = listAppend(incCols, "[#ix.ColumnName#]"); }
				else { keyCols = listAppend(keyCols, "[#ix.ColumnName#]" & (ix.IsDesc ? " DESC" : "")); }
			}
			if (q.IsPk or q.IsUq) {
				arrayAppend(drops, "ALTER TABLE #full# DROP CONSTRAINT [#q.IndexName#];");
				arrayAppend(makes, "ALTER TABLE #full# ADD CONSTRAINT [#q.IndexName#] #q.IsPk ? 'PRIMARY KEY' : 'UNIQUE'# #q.TypeDesc# (#keyCols#);");
			} else {
				arrayAppend(drops, "DROP INDEX [#q.IndexName#] ON #full#;");
				arrayAppend(makes, "CREATE #q.IsUnique ? 'UNIQUE ' : ''##q.TypeDesc# INDEX [#q.IndexName#] ON #full# (#keyCols#)" &
					(len(incCols) ? " INCLUDE (#incCols#)" : "") & (q.HasFilter ? " WHERE #q.FilterDef#" : "") & ";");
			}
		}
		// Statistics made by hand (not the automatic ones) on these columns.
		q = queryExecute("
			SELECT DISTINCT st.name AS StatName FROM sys.stats st JOIN sys.stats_columns sc ON sc.object_id = st.object_id AND sc.stats_id = st.stats_id
			JOIN sys.columns c ON c.object_id = sc.object_id AND c.column_id = sc.column_id
			WHERE st.object_id = OBJECT_ID(:t) AND st.user_created = 1 AND c.name IN (#arrayToList(names)#)", { t: arguments.schema & "." & arguments.table }, { datasource: application.dsn });
		cfloop(query = "q") {
			arrayAppend(drops, "DROP STATISTICS #full#.[#q.StatName#];");
		}
		// Defaults on these columns.
		q = queryExecute("
			SELECT dc.name AS DefaultName, dc.definition AS Definition, c.name AS ColumnName FROM sys.default_constraints dc
			JOIN sys.columns c ON c.object_id = dc.parent_object_id AND c.column_id = dc.parent_column_id
			WHERE dc.parent_object_id = OBJECT_ID(:t) AND c.name IN (#arrayToList(names)#)", { t: arguments.schema & "." & arguments.table }, { datasource: application.dsn });
		cfloop(query = "q") {
			arrayAppend(drops, "ALTER TABLE #full# DROP CONSTRAINT [#q.DefaultName#];");
			arrayAppend(makes, "ALTER TABLE #full# ADD CONSTRAINT [#q.DefaultName#] DEFAULT #reReplace(q.Definition, "\('([^']*)'\)", "(N'\1')", "all")# FOR [#q.ColumnName#];");
		}
		arrayAppend(sql, "SET XACT_ABORT ON; BEGIN TRANSACTION;");
		arrayAppend(sql, arrayToList(drops, chr(10)));
		for (col in arguments.columns) {
			if (col.type eq "text" or col.maxLength eq -1 or col.maxLength gt 4000) {
				newType = "NVARCHAR(MAX)";
			} else {
				newType = (col.type eq "char" ? "NCHAR" : "NVARCHAR") & "(#col.maxLength#)";
			}
			arrayAppend(sql, "ALTER TABLE #full# ALTER COLUMN [#col.name#] #newType#" & (len(col.collation ?: "") ? " COLLATE #col.collation#" : "") & (col.nullable ? " NULL" : " NOT NULL") & ";");
		}
		arrayAppend(sql, arrayToList(makes, chr(10)));
		arrayAppend(sql, "COMMIT TRANSACTION;");
		return arrayToList(sql, chr(10));
	}

	public string function sqlName(required string name) output="false" hint="A table or column name as plain SQL writes it: Date and Comment are reserved words on Oracle, so there they are in quotes and upper case, as the ORM made them (2026-12-21). Elsewhere the name as it is." {
		if (listFindNoCase("oracle,apacheDerby", application.databaseType ?: "") and listFindNoCase("Date,Comment", arguments.name)) {
			return '"' & uCase(arguments.name) & '"';
		}
		return arguments.name;
	}

	public void function ensureOracleSequence(required string tableName, numeric startWith="1") output="false" hint="Oracle (2026-12-21): a table's own id sequence, <TABLE>_SEQ, made if it is missing (the ORM makes those of its tables too)." {
		var sequenceName = uCase(arguments.tableName) & "_SEQ";
		if ((application.databaseType ?: "") neq "oracle" or not reFind("^[A-Za-z][A-Za-z0-9_$]*$", sequenceName)) {
			return;
		}
		if (queryExecute("SELECT COUNT(*) AS Found FROM USER_SEQUENCES WHERE SEQUENCE_NAME = :name", { name: { value: sequenceName, cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn }).Found eq 0) {
			try {
				queryExecute("CREATE SEQUENCE #sequenceName# START WITH #int(max(1, arguments.startWith))# INCREMENT BY 1 NOCACHE", {}, { datasource: application.dsn });
			} catch (database cfcatch) {
				// Made at the same moment by the ORM or another request.
			}
		}
	}

	public numeric function ensureOracleIds() output="false" hint="Oracle (2026-12-21): each table's id column numbers itself from its own sequence, <TABLE>_SEQ (its default), so plain SQL inserts without an id work as on the other databases; a sequence made here starts past the ids already in its table. Returns how many columns were changed. Run before the starter data and once per start; never fails the caller." {
		var changed = 0;
		var q = "";
		var top = 0;
		var sequenceName = "";
		if ((application.databaseType ?: "") neq "oracle") {
			return 0;
		}
		try {
			// The single-column, numeric primary keys that have no default yet.
			q = queryExecute("
				SELECT c.TABLE_NAME, c.COLUMN_NAME
				FROM USER_CONSTRAINTS k
				JOIN USER_CONS_COLUMNS c ON c.CONSTRAINT_NAME = k.CONSTRAINT_NAME
				JOIN USER_TAB_COLUMNS t ON t.TABLE_NAME = c.TABLE_NAME AND t.COLUMN_NAME = c.COLUMN_NAME
				WHERE k.CONSTRAINT_TYPE = 'P' AND t.DATA_TYPE = 'NUMBER' AND t.DATA_DEFAULT IS NULL AND t.IDENTITY_COLUMN = 'NO'
					AND (SELECT COUNT(*) FROM USER_CONS_COLUMNS c2 WHERE c2.CONSTRAINT_NAME = k.CONSTRAINT_NAME) = 1", {}, { datasource: application.dsn });
			cfloop(query="q") {
				try {
					sequenceName = uCase(q.TABLE_NAME) & "_SEQ";
					if (not reFind("^[A-Z][A-Z0-9_$]*$", sequenceName)) {
						continue;
					}
					top = val(queryExecute('SELECT MAX("#q.COLUMN_NAME#") AS Top FROM "#q.TABLE_NAME#"', {}, { datasource: application.dsn }).Top);
					ensureOracleSequence(q.TABLE_NAME, top + 1);
					queryExecute('ALTER TABLE "#q.TABLE_NAME#" MODIFY ("#q.COLUMN_NAME#" DEFAULT #sequenceName#.NEXTVAL)', {}, { datasource: application.dsn });
					// The sequence starts just past the table's ids (at 1 for an empty table: the starter data points at rows by their ids), and
					// keeps no cache, whose unused numbers Oracle drops (the ORM's sequences had jumped to 21 by the time the starter data went in).
					queryExecute("ALTER SEQUENCE #sequenceName# RESTART START WITH #int(top) + 1#", {}, { datasource: application.dsn });
					queryExecute("ALTER SEQUENCE #sequenceName# NOCACHE", {}, { datasource: application.dsn });
					changed++;
				} catch (database cfcatch) {
					addToLog("Oracle: the id of #q.TABLE_NAME# could not number itself: #cfcatch.message#");
				}
			}
		} catch (any cfcatch) {
			addToLog("Oracle: the ids could not be checked: #cfcatch.message#");
		}
		return changed;
	}

	public string function oracleFromPostgre(required string createSql) output="false" hint="A CREATE TABLE written for PostgreSQL, in Oracle's words (2026-12-21): its own counter for SERIAL, VARCHAR2, CLOB for TEXT, NUMBER(1) for BOOLEAN, DEFAULT before NOT NULL, and Date and Comment in quotes." {
		var out = arguments.createSql;
		// Ids from the table's own sequence, as the ORM's tables have them (ensureOracleIds).
		var seq = uCase(reReplaceNoCase(out, "^\s*CREATE\s+TABLE\s+([A-Za-z0-9_]+).*$", "\1")) & "_SEQ";
		out = reReplace(out, "\bSERIAL PRIMARY KEY\b", "NUMBER(10) DEFAULT #seq#.NEXTVAL PRIMARY KEY", "all");
		out = reReplace(out, "\bBIGSERIAL PRIMARY KEY\b", "NUMBER(19) DEFAULT #seq#.NEXTVAL PRIMARY KEY", "all");
		out = reReplace(out, "\bVARCHAR\(([0-9]+)\)", "VARCHAR2(\1 CHAR)", "all");
		out = reReplace(out, "\bTEXT\b", "CLOB", "all");
		out = reReplace(out, "\bBOOLEAN\b", "NUMBER(1)", "all");
		out = reReplace(out, "\bBIGINT\b", "NUMBER(19)", "all");
		out = reReplace(out, "\bDOUBLE PRECISION\b", "BINARY_DOUBLE", "all");
		out = reReplace(out, "\bBYTEA\b", "BLOB", "all");
		out = reReplace(out, "\bNOT NULL DEFAULT ([^,)]+)", "DEFAULT \1 NOT NULL", "all");
		out = reReplace(out, "\bNULL DEFAULT ([^,)]+)", "DEFAULT \1 NULL", "all");
		// Oracle keeps empty text as NULL, so a text column can't be NOT NULL: Galaxie writes '' to many of them (StatDaily's StatKey for the totals).
		out = reReplace(out, "(VARCHAR2\([0-9]+ CHAR\)|CLOB)((?: DEFAULT (?:'[^']*'|[^,)\s]+))?) NOT NULL", "\1\2 NULL", "all");
		// Names: case-sensitive, so the DATE type stays as it is.
		out = reReplace(out, "([(,]\s*)Date(\s)", '\1"DATE"\2', "all");
		out = reReplace(out, "([(,]\s*)Comment(\s)", '\1"COMMENT"\2', "all");
		return out;
	}

	public string function derbyFromPostgre(required string createSql) output="false" hint="A CREATE TABLE written for PostgreSQL, in Apache Derby's words (2026-12-21): identity columns for SERIAL, CLOB for TEXT, BLOB for BYTEA, DOUBLE for DOUBLE PRECISION, no NULL word (a column is NULL unless it says NOT NULL), and Date and Comment in quotes." {
		var out = arguments.createSql;
		out = reReplace(out, "\bBIGSERIAL PRIMARY KEY\b", "BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY", "all");
		out = reReplace(out, "\bSERIAL PRIMARY KEY\b", "INTEGER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY", "all");
		out = reReplace(out, "\bTEXT\b", "CLOB", "all");
		out = reReplace(out, "\bBYTEA\b", "BLOB", "all");
		out = reReplace(out, "\bDOUBLE PRECISION\b", "DOUBLE", "all");
		out = reReplace(out, "\bNOT NULL\b", "NOT_NULL_KEEP", "all");
		out = reReplace(out, "\bDEFAULT NULL\b", "DEFAULT_NULL_KEEP", "all");
		out = reReplace(out, "\s+NULL\b", "", "all");
		out = replace(out, "NOT_NULL_KEEP", "NOT NULL", "all");
		out = replace(out, "DEFAULT_NULL_KEEP", "DEFAULT NULL", "all");
		out = reReplace(out, "([(,]\s*)Date(\s)", '\1"DATE"\2', "all");
		out = reReplace(out, "([(,]\s*)Comment(\s)", '\1"COMMENT"\2', "all");
		return out;
	}

	public string function db2FromPostgre(required string createSql) output="false" hint="A CREATE TABLE (or a column's type) written for PostgreSQL, in IBM Db2's words (2026-12-21): identity columns for SERIAL, CLOB for TEXT, BLOB for BYTEA, SMALLINT for BOOLEAN (as the ORM's true/false columns are there)." {
		var out = arguments.createSql;
		out = reReplace(out, "\bBIGSERIAL PRIMARY KEY\b", "BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY", "all");
		out = reReplace(out, "\bSERIAL PRIMARY KEY\b", "INTEGER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY", "all");
		out = reReplace(out, "\bTEXT\b", "CLOB", "all");
		out = reReplace(out, "\bBYTEA\b", "BLOB", "all");
		out = reReplace(out, "\bBOOLEAN\b", "SMALLINT", "all");
		out = reReplace(out, "\bDEFAULT TRUE\b", "DEFAULT 1", "all");
		out = reReplace(out, "\bDEFAULT FALSE\b", "DEFAULT 0", "all");
		return out;
	}

	public string function sqliteFromPostgre(required string createSql) output="false" hint="A CREATE TABLE written for PostgreSQL, in SQLite's words (2026-12-21): INTEGER PRIMARY KEY AUTOINCREMENT for SERIAL (the row's own number, as the ORM's tables have it) and BLOB for BYTEA. The other types SQLite takes as they are." {
		var out = arguments.createSql;
		out = reReplace(out, "\b(BIG)?SERIAL PRIMARY KEY\b", "INTEGER PRIMARY KEY AUTOINCREMENT", "all");
		out = reReplace(out, "\bBYTEA\b", "BLOB", "all");
		return out;
	}

	private boolean function columnExists(
		required string tableName,
		required string columnName,
		string quote=""
	) output="false" hint="Whether a column exists: selecting it from no rows succeeds if it does." {
		try {
			queryExecute("SELECT #arguments.quote##sqlName(arguments.columnName)##arguments.quote# FROM #arguments.quote##sqlName(arguments.tableName)##arguments.quote# WHERE 1 = 0", {}, { datasource: application.dsn });
			return true;
		} catch (database cfcatch) {
			return false;
		}
	}

	private boolean function tableExists(
		required string tableName
	) output="false" hint="Whether a table exists in the blog's own database: selecting nothing from it succeeds if it does. (INFORMATION_SCHEMA is not used, as on MySQL and MariaDB it lists the tables of every database on the server - see createTableIfMissing.)" {

		if (not reFind("^[A-Za-z][A-Za-z0-9_]*$", arguments.tableName)) {
			return false;
		}
		try {
			queryExecute("SELECT 1 FROM #sqlName(arguments.tableName)# WHERE 1 = 0", {}, { datasource: application.dsn });
			return true;
		} catch (database cfcatch) {
			return false;
		}

	}

	public void function seedTables(
		required string tables hint="A list of tables. Any table that application.blog.updateDb() handles, ie Font, Theme, MapProvider or MapType.",
		boolean updateRecords="false"
	) output="false" hint="Adds the reference data that is in the /installer/dataFiles/ folder to the database. By default this only adds the records that are missing and leaves existing records (and any changes that the user made to them) alone. Only pass updateRecords as true for tables that the user can't change." {

		var table = "";

		for (table in listToArray(arguments.tables)) {
			application.blog.updateDb(tablesToPopulate=table, updateRecords=arguments.updateRecords);
			addToLog("Checked the #table# table for missing records.");
		}

	}

	public void function moveLeftoverFiles(
		required string fromFolder hint="Relative to the blog's root directory, eg. common/libs.",
		required string toFolder hint="Relative to the blog's root directory, eg. assets/libs."
	) output="false" hint="Moves the files a blog added to a folder that a release moved (2026-11-22, /common/ to /assets/): a licensed Kendo in common/libs/kendo, fonts uploaded in the admin site, anything else that the download doesn't have. A file the new folder already has is left where it is; the old folder is removed afterwards with removeFiles. Nothing outside of the blog's directory is touched." {

		var canonicalRoot = createObject("java", "java.io.File").init(variables.rootDirectory).getCanonicalPath();
		var fromPath = variables.rootDirectory & reReplace(replace(trim(arguments.fromFolder), "\", "/", "all"), "/$", "");
		var toPath = variables.rootDirectory & reReplace(replace(trim(arguments.toFolder), "\", "/", "all"), "/$", "");
		var files = "";
		var relativePath = "";
		var target = "";
		var moved = 0;
		var folderPath = "";

		for (folderPath in [fromPath, toPath]) {
			if (find("..", folderPath) or compareNoCase(left(createObject("java", "java.io.File").init(folderPath).getCanonicalPath(), len(canonicalRoot)), canonicalRoot) neq 0) {
				addToLog("Skipped moving #arguments.fromFolder#, it is not a folder of this blog.");
				return;
			}
		}
		if (not directoryExists(fromPath)) {
			return;
		}

		cfdirectory(action="list", directory=fromPath, recurse=true, type="file", name="files");
		for (var i = 1; i lte files.recordCount; i++) {
			relativePath = mid(replace(files.directory[i], "\", "/", "all") & "/" & files.name[i], len(replace(fromPath, "\", "/", "all")) + 2, 2000);
			target = toPath & "/" & relativePath;
			if (fileExists(target)) {
				continue;
			}
			try {
				if (not directoryExists(getDirectoryFromPath(target))) {
					cfdirectory(action="create", directory=getDirectoryFromPath(target), recurse=true);
				}
				fileMove(files.directory[i] & "/" & files.name[i], target);
				moved++;
			} catch (any cfcatch) {
				addToLog("Could not move #arguments.fromFolder#/#relativePath# to #arguments.toFolder# (#cfcatch.message#). Move it yourself.");
			}
		}
		if (moved) {
			addToLog("Moved #moved# file#moved eq 1 ? '' : 's'# of your own from #arguments.fromFolder# to #arguments.toFolder#.");
		}

	}

	public void function replaceSavedText(
		required array fields hint="Entity.Property names, eg. Post.Body. A field whose entity or property doesn't exist is skipped.",
		required array replacements hint="An array of structs with from and to, applied in order."
	) output="false" hint="Replaces text saved in the database, such as an old folder address in the post text (2026-11-22, the static files moved from /common/ to /assets/). Uses ORM, so it works on every database type. Only rows that hold one of the 'from' values are changed. Safe to run more than once." {

		var field = "";
		var entityName = "";
		var propertyName = "";
		var replacement = "";
		var rows = [];
		var row = "";
		var value = "";
		var newValue = "";
		var changed = 0;
		var whereClause = "";
		var params = {};
		var i = 0;

		for (field in arguments.fields) {
			entityName = listFirst(field, ".");
			propertyName = listLast(field, ".");
			whereClause = "";
			params = {};
			for (i = 1; i lte arrayLen(arguments.replacements); i++) {
				whereClause = listAppend(whereClause, "#propertyName# like :p#i#", chr(1));
				params["p#i#"] = "%" & arguments.replacements[i].from & "%";
			}
			whereClause = replace(whereClause, chr(1), " or ", "all");
			try {
				rows = ormExecuteQuery("from #entityName# where #whereClause#", params);
			} catch (any cfcatch) {
				addToLog("Skipped #field# (#cfcatch.message#).");
				continue;
			}
			changed = 0;
			for (row in rows) {
				value = invoke(row, "get#propertyName#");
				if (isNull(value) or not isSimpleValue(value)) { continue; }
				newValue = replaceOutsideCodeSamples(value, arguments.replacements);
				if (compare(newValue, value) neq 0) {
					invoke(row, "set#propertyName#", [newValue]);
					entitySave(row);
					changed++;
				}
			}
			if (changed) {
				addToLog("Updated the addresses in #changed# #field# value#changed eq 1 ? '' : 's'#.");
			}
		}

	}

	private string function replaceOutsideCodeSamples(
		required string text,
		required array replacements
	) output="false" hint="Replaces text, but leaves what is shown in a code sample (a pre block) as the author wrote it (2026-12-02)." {

		var result = "";
		var position = 1;
		var sampleStart = 0;
		var sampleEnd = 0;
		var part = "";
		var replacement = "";

		while (position lte len(arguments.text)) {
			sampleStart = reFindNoCase("<pre[\s>]", arguments.text, position);
			sampleEnd = sampleStart ? findNoCase("</pre>", arguments.text, sampleStart) : 0;
			// The text up to the next sample, or all that is left.
			part = sampleEnd ? mid(arguments.text, position, sampleStart - position + 1) : mid(arguments.text, position, len(arguments.text));
			for (replacement in arguments.replacements) {
				part = replace(part, replacement.from, replacement.to, "all");
			}
			result &= part;
			if (not sampleEnd) { break; }
			// The sample itself. Its first character was added with the part above.
			result &= mid(arguments.text, sampleStart + 1, sampleEnd - sampleStart - 1);
			position = sampleEnd;
		}
		return result;

	}

	//****************************************************************************************
	//	Moving a folder of pictures (2026-12-09: images/ and enclosures/ moved into assets/)
	//*****************************************************************************************

	public struct function moveFolderContents(
		required string fromFolder hint="Relative to the blog's root directory, eg. enclosures.",
		required string toFolder hint="Relative to the blog's root directory, eg. assets/enclosures.",
		boolean dryRun=false hint="Only count what would be moved; nothing is changed.",
		numeric timeLimitSeconds=1500 hint="Stops after this long; running it again goes on where it stopped."
	) output="false" hint="Moves every file of a folder to another folder, one file at a time: copy, check that the copy is the same (size, and the bytes for files up to 50 MB), and only then remove the original. A file the new folder already has the same is removed from the old folder; one it has but different is left where it is and reported. Safe to stop and run again. Returns { files, bytes, moved, same, conflicts, failed, remaining }." {

		var canonicalRoot = createObject("java", "java.io.File").init(variables.rootDirectory).getCanonicalPath();
		var fromPath = variables.rootDirectory & reReplace(replace(trim(arguments.fromFolder), "\", "/", "all"), "/$", "");
		var toPath = variables.rootDirectory & reReplace(replace(trim(arguments.toFolder), "\", "/", "all"), "/$", "");
		var result = { "files": 0, "bytes": 0, "moved": 0, "same": 0, "conflicts": [], "failed": [], "remaining": 0 };
		var files = "";
		var source = "";
		var target = "";
		var relativePath = "";
		var started = getTickCount();
		var i = 0;
		var folderPath = "";

		for (folderPath in [fromPath, toPath]) {
			if (find("..", folderPath) or compareNoCase(left(createObject("java", "java.io.File").init(folderPath).getCanonicalPath(), len(canonicalRoot)), canonicalRoot) neq 0) {
				addToLog("Skipped moving #arguments.fromFolder#, it is not a folder of this blog.");
				return result;
			}
		}
		if (not directoryExists(fromPath)) {
			return result;
		}

		cfdirectory(action="list", directory=fromPath, recurse=true, type="file", name="files");
		result.files = files.recordCount;
		for (i = 1; i lte files.recordCount; i++) {
			result.bytes += files.size[i];
		}
		if (arguments.dryRun) {
			for (i = 1; i lte files.recordCount; i++) {
				relativePath = mid(replace(files.directory[i], "\", "/", "all") & "/" & files.name[i], len(replace(fromPath, "\", "/", "all")) + 2, 2000);
				target = toPath & "/" & relativePath;
				if (fileExists(target)) {
					if (sameFile(files.directory[i] & "/" & files.name[i], target)) {
						result.same++;
					} else {
						arrayAppend(result.conflicts, relativePath);
					}
				} else {
					result.moved++;
				}
			}
			return result;
		}

		for (i = 1; i lte files.recordCount; i++) {
			if ((getTickCount() - started) / 1000 gt arguments.timeLimitSeconds) {
				result.remaining = files.recordCount - i + 1;
				break;
			}
			source = files.directory[i] & "/" & files.name[i];
			relativePath = mid(replace(files.directory[i], "\", "/", "all") & "/" & files.name[i], len(replace(fromPath, "\", "/", "all")) + 2, 2000);
			target = toPath & "/" & relativePath;
			try {
				if (fileExists(target)) {
					if (sameFile(source, target)) {
						fileDelete(source);
						result.same++;
					} else {
						arrayAppend(result.conflicts, relativePath);
					}
					continue;
				}
				if (not directoryExists(getDirectoryFromPath(target))) {
					cfdirectory(action="create", directory=getDirectoryFromPath(target), recurse=true);
				}
				fileCopy(source, target);
				if (sameFile(source, target)) {
					fileDelete(source);
					result.moved++;
				} else {
					// The copy isn't right: take it away again and keep the original.
					try { fileDelete(target); } catch (any cfcatch) {}
					arrayAppend(result.failed, relativePath & " (the copy was different)");
				}
			} catch (any cfcatch) {
				arrayAppend(result.failed, relativePath & " (" & cfcatch.message & ")");
			}
		}

		// The folders the files were in, once they are empty. The old folder itself goes too when nothing is left in it.
		if (result.remaining eq 0 and not arrayLen(result.conflicts) and not arrayLen(result.failed)) {
			removeEmptyFolders(fromPath);
		}
		addToLog("#arguments.fromFolder# to #arguments.toFolder#: moved #result.moved# file#result.moved eq 1 ? '' : 's'#" & (result.same ? ", #result.same# already there" : "") & (arrayLen(result.conflicts) ? ", #arrayLen(result.conflicts)# left in #arguments.fromFolder# because #arguments.toFolder# has a different file with the same name (#arrayToList(arraySlice(result.conflicts, 1, min(10, arrayLen(result.conflicts))), ', ')#)" : "") & (arrayLen(result.failed) ? ", #arrayLen(result.failed)# could not be moved (#arrayToList(arraySlice(result.failed, 1, min(10, arrayLen(result.failed))), ', ')#)" : "") & (result.remaining ? ", #result.remaining# still to move" : "") & ".");
		return result;

	}

	private boolean function sameFile(required string a, required string b) output="false" hint="The same size, and for files up to 50 MB the same bytes." {
		var aInfo = getFileInfo(arguments.a);
		var bInfo = getFileInfo(arguments.b);
		if (aInfo.size neq bInfo.size) {
			return false;
		}
		if (aInfo.size gt 52428800) {
			return true;
		}
		return hash(fileReadBinary(arguments.a), "SHA-256") eq hash(fileReadBinary(arguments.b), "SHA-256");
	}

	private void function removeEmptyFolders(required string path) output="false" hint="Removes the folder and the folders in it that hold no files." {
		var folders = "";
		var i = 0;
		if (not directoryExists(arguments.path)) {
			return;
		}
		cfdirectory(action="list", directory=arguments.path, recurse=true, type="dir", name="folders");
		// Deepest first.
		cfquery(name="folders", dbtype="query") {
			writeOutput("SELECT directory, name FROM folders ORDER BY directory DESC, name DESC");
		}
		for (i = 1; i lte folders.recordCount; i++) {
			try {
				if (arrayLen(directoryList(folders.directory[i] & "/" & folders.name[i])) eq 0) {
					directoryDelete(folders.directory[i] & "/" & folders.name[i]);
				}
			} catch (any cfcatch) {}
		}
		try {
			if (arrayLen(directoryList(arguments.path)) eq 0) {
				directoryDelete(arguments.path);
			}
		} catch (any cfcatch) {}
	}

	public numeric function rewriteMediaAddresses(
		string folders="images,enclosures" hint="The folders that moved into assets/.",
		boolean dryRun=false hint="Only count the values that would change."
	) output="false" hint="Changes the saved addresses of the pictures and files in images/ and enclosures/ to assets/images/ and assets/enclosures/ in every text column of every table (2026-12-09). Only this blog's own addresses change: the site address with this blog's folder (eg. https://www.example.com/blog/images/...), the folder address (/blog/images/...), {baseUrl}/images/..., the path on the server, and /images/... when this blog has that file. Other sites' addresses and code samples (pre blocks) are left alone. Safe to run more than once. Returns how many values changed." {

		var folderList = arguments.folders;
		var found = replaceInTextColumns(
			containing = listToArray(folderList),
			transform = function (value) {
				return rewriteMediaText(arguments.value, folderList);
			},
			dryRun = arguments.dryRun
		);
		var place = "";
		for (place in found.places) {
			addToLog((arguments.dryRun ? "Would update" : "Updated") & " the picture addresses in #place.count# #place.table#.#place.column# value#place.count eq 1 ? '' : 's'#.");
		}
		return found.total;

	}

	public array function getTextColumns() output="false" hint="Every text column that can hold an address (2026-12-09): the string columns of the ORM entities, as { kind: 'orm', table: the entity, column }, and the text columns of the tables the blog makes with SQL (revisions, autosaves, scenes, member pictures, person cards), as { kind: 'sql', table, key: the key column, column }." {

		var entityFiles = directoryList(variables.rootDirectory & "models/entities", false, "name", "*.cfc");
		var entityFile = "";
		var entityName = "";
		var meta = "";
		var prop = "";
		var table = "";
		var column = "";
		var columns = [];
		var rawTables = [
			"PostRevision": "PostRevisionId,Snapshot",
			"PostAutosave": "PostAutosaveId,Body,Description",
			"MemberPicture": "MemberPictureId,Picture",
			"PersonCard": "PersonCardId,ProfilePicture,Biography",
			"Scene": "SceneId,SettingsJson",
			"SceneSection": "SceneSectionId,Html,DataJson",
			"SceneLayer": "SceneLayerId,Src,SrcPhone"
		];

		for (entityFile in entityFiles) {
			entityName = reReplaceNoCase(entityFile, "\.cfc$", "");
			try {
				meta = getComponentMetadata(application.modelsComponentPath & ".entities." & entityName);
			} catch (any cfcatch) {
				continue;
			}
			if (not isBoolean(meta.persistent ?: "") or not meta.persistent) {
				continue;
			}
			for (prop in (meta.properties ?: [])) {
				if (len(prop.fieldtype ?: "") and prop.fieldtype neq "column") { continue; }
				if (isBoolean(prop.persistent ?: "") and not prop.persistent) { continue; }
				if (listFindNoCase("string,text,clob,varchar,char", prop.ormtype ?: "string")) {
					arrayAppend(columns, { "kind": "orm", "table": entityName, "key": "", "column": prop.name });
				}
			}
		}
		for (table in rawTables) {
			if (not tableExists(table)) { continue; }
			for (column in listToArray(listRest(rawTables[table]))) {
				arrayAppend(columns, { "kind": "sql", "table": table, "key": listFirst(rawTables[table]), "column": column });
			}
		}
		return columns;

	}

	public struct function replaceInTextColumns(
		required array containing hint="Only values that contain one of these texts are read (LIKE, so it is quick).",
		required any transform hint="A function that takes a value and returns it changed, or the same.",
		boolean dryRun=false hint="Only find the values that would change."
	) output="false" hint="Changes values in every text column (getTextColumns). Returns { total, places: [{ table, column, count, keys: the ids of the rows (up to 20) }] } for the columns where something changed (or would)." {

		var result = { "total": 0, "places": [] };
		var place = "";
		var rows = [];
		var row = "";
		var value = "";
		var newValue = "";
		var changed = 0;
		var keys = [];
		var whereClause = "";
		var params = {};
		var text = "";
		var i = 0;

		for (place in getTextColumns()) {
			whereClause = "";
			params = {};
			i = 0;
			for (text in arguments.containing) {
				i++;
				whereClause = listAppend(whereClause, "#place.column# LIKE :p#i#", chr(1));
				params["p#i#"] = place.kind eq "orm" ? "%" & text & "%" : { value: "%" & text & "%", cfsqltype: "cf_sql_varchar" };
			}
			whereClause = replace(whereClause, chr(1), " OR ", "all");
			try {
				if (place.kind eq "orm") {
					rows = ormExecuteQuery("from #place.table# where #whereClause#", params);
				} else {
					rows = queryExecute("SELECT #place.key# AS RowKey, #place.column# AS RowValue FROM #place.table# WHERE #whereClause#", params, { datasource: application.dsn });
				}
			} catch (any cfcatch) {
				continue;
			}
			changed = 0;
			keys = [];
			for (row in rows) {
				if (place.kind eq "orm") {
					value = invoke(row, "get#place.column#");
				} else {
					value = row.RowValue;
				}
				if (isNull(value) or not isSimpleValue(value) or not len(value)) { continue; }
				newValue = arguments.transform(value);
				if (compare(newValue, value) eq 0) { continue; }
				if (not arguments.dryRun) {
					if (place.kind eq "orm") {
						invoke(row, "set#place.column#", [newValue]);
						entitySave(row);
					} else {
						queryExecute("UPDATE #place.table# SET #place.column# = :newValue WHERE #place.key# = :rowKey",
							{ newValue: { value: newValue, cfsqltype: "cf_sql_longvarchar" }, rowKey: { value: row.RowKey, cfsqltype: "cf_sql_integer" } },
							{ datasource: application.dsn });
					}
				}
				changed++;
				if (arrayLen(keys) lt 20) {
					arrayAppend(keys, place.kind eq "orm" ? rowId(row) : row.RowKey);
				}
			}
			if (changed) {
				arrayAppend(result.places, { "table": place.table, "column": place.column, "count": changed, "keys": keys });
				result.total += changed;
			}
		}
		return result;

	}

	private any function rowId(required any entity) output="false" hint="The id of an ORM entity, or empty." {
		try {
			return invoke(arguments.entity, "get" & listLast(getMetadata(arguments.entity).name, ".") & "Id");
		} catch (any cfcatch) {
			return "";
		}
	}

	public string function rewriteMediaText(
		required string text,
		string folders="images,enclosures"
	) output="false" hint="One value of rewriteMediaAddresses: this blog's addresses of the moved folders, outside of code samples." {

		var result = "";
		var position = 1;
		var sampleStart = 0;
		var sampleEnd = 0;
		var part = "";

		while (position lte len(arguments.text)) {
			sampleStart = reFindNoCase("<pre[\s>]", arguments.text, position);
			sampleEnd = sampleStart ? findNoCase("</pre>", arguments.text, sampleStart) : 0;
			part = sampleEnd ? mid(arguments.text, position, sampleStart - position + 1) : mid(arguments.text, position, len(arguments.text));
			result &= rewriteMediaPart(part, arguments.folders);
			if (not sampleEnd) { break; }
			result &= mid(arguments.text, sampleStart + 1, sampleEnd - sampleStart - 1);
			position = sampleEnd;
		}
		return result;

	}

	private string function rewriteMediaPart(required string text, required string folders) output="false" {

		var baseUrl = application.baseUrl ?: "";
		var domain = reReplaceNoCase(application.blogDomain ?: "", "^www\.", "");
		var folderAlternatives = replace(arguments.folders, ",", "|", "all");
		var patternText = "";
		var pattern = "";
		var matcher = "";
		var out = createObject("java", "java.lang.StringBuffer").init();
		var site = "";
		var base = "";
		var placeholder = "";
		var folder = "";
		var rest = "";
		var ours = false;
		var root = "";
		var rootForward = "";
		var v = arguments.text;
		var pathFolder = "";

		// The path on the server (a MediaPath), with either kind of slash.
		root = reReplace(variables.rootDirectory, "[/\\]$", "");
		rootForward = replace(root, "\", "/", "all");
		for (pathFolder in listToArray(arguments.folders)) {
			v = reReplaceNoCase(v, "(" & reEscape(root) & "|" & reEscape(rootForward) & ")([/\\])" & pathFolder & "([/\\])", "\1\2assets\2" & pathFolder & "\3", "all");
		}

		// An address: the site (optional), this blog's folder (optional) or {baseUrl}, then /images/ or /enclosures/ (a doubled
		// slash after the blog's folder, eg. /blog//enclosures/, is made single). Not inside
		// another address (no letter, dot, dash or slash just before it).
		patternText = "(?i)(?<![\w.\-/])((?:https?:)?//(?:www\.)?" & javaEscape(domain) & "(?::\d+)?)?" & "(?:(\{baseUrl\}|" & javaEscape(baseUrl) & ")/+|/)" & "(" & folderAlternatives & ")/([^""'\s<>()?##\\]+)";
		if (not len(domain)) {
			patternText = "(?i)(?<![\w.\-/])()" & "(?:(\{baseUrl\}|" & javaEscape(baseUrl) & ")/+|/)" & "(" & folderAlternatives & ")/([^""'\s<>()?##\\]+)";
		}
		pattern = createObject("java", "java.util.regex.Pattern").compile(patternText);
		matcher = pattern.matcher(javaCast("string", v));
		while (matcher.find()) {
			site = matcher.group(1) ?: "";
			base = matcher.group(2) ?: "";
			folder = matcher.group(3);
			rest = matcher.group(4);
			if (base eq "{baseUrl}" or (len(baseUrl) and base eq baseUrl)) {
				ours = true;
			} else if (len(baseUrl)) {
				// The blog is in a folder (eg. /blog) and the address isn't: /images/ may be the main site's folder. Only when this
				// blog has the file.
				ours = blogHasFile(folder, rest);
			} else {
				// The blog is the site: /images/ is this blog's folder.
				ours = true;
			}
			if (ours) {
				matcher.appendReplacement(out, matcher.quoteReplacement(site & base & "/assets/" & folder & "/" & rest));
			} else {
				matcher.appendReplacement(out, matcher.quoteReplacement(matcher.group(0)));
			}
		}
		matcher.appendTail(out);
		return out.toString();

	}

	private boolean function blogHasFile(required string folder, required string rest) output="false" {
		var relativePath = arguments.folder & "/" & urlDecode(arguments.rest);
		return fileExists(variables.rootDirectory & "assets/" & relativePath) or fileExists(variables.rootDirectory & relativePath);
	}

	private string function reEscape(required string text) output="false" {
		return reReplace(arguments.text, "([.\\+*?\[\^\]$(){}=!<>|:\-##/])", "\\\1", "all");
	}

	private string function javaEscape(required string text) output="false" {
		return createObject("java", "java.util.regex.Pattern").quote(javaCast("string", arguments.text));
	}

	public void function removeFiles(
		required array paths
	) output="false" hint="Removes files and folders that a release no longer uses. The paths are relative to the blog's root directory. Nothing outside of the blog's directory can be removed. A file that can't be removed (ie no permission) is reported in the log, it does not stop the update." {

		var relativePath = "";
		var fullPath = "";
		var canonicalRoot = createObject("java", "java.io.File").init(variables.rootDirectory).getCanonicalPath();
		var canonicalPath = "";
		var isSafePath = false;
		var protectedPath = "";
		// Files that must never be removed, not even with the folder they are in (2026-11-22: the old org/camden/blog
		// folder still holds an older blog's settings file, and its Application.cfm keeps that file from being opened on the web).
		var protectedPaths = "Application.cfc,index.cfm,config/galaxie.ini.cfm,org/camden/blog/blog.ini.cfm,org/camden/blog/Application.cfm";

		for (relativePath in arguments.paths) {

			relativePath = replace(trim(relativePath), "\", "/", "all");
			fullPath = variables.rootDirectory & relativePath;

			// Only look at the path on disk after the simple checks pass, and treat a path that the operating system rejects as unsafe.
			isSafePath = len(relativePath)
					and left(relativePath, 1) neq "/"
					and not find("..", relativePath)
					and not find(":", relativePath)
					and not listFindNoCase(protectedPaths, relativePath);
			// A folder that holds a protected file can't be removed either.
			for (protectedPath in listToArray(protectedPaths)) {
				if (left(protectedPath, len(reReplace(relativePath, "/$", "")) + 1) eq reReplace(relativePath, "/$", "") & "/") {
					isSafePath = false;
				}
			}
			if (isSafePath) {
				try {
					canonicalPath = createObject("java", "java.io.File").init(fullPath).getCanonicalPath();
					isSafePath = compareNoCase(left(canonicalPath, len(canonicalRoot)), canonicalRoot) eq 0;
				} catch (any cfcatch) {
					isSafePath = false;
				}
			}

			if (not isSafePath) {
				addToLog("Skipped '#relativePath#', it is not a path that can be removed.");
			} else if (fileExists(fullPath)) {
				try {
					cffile(action="delete", file=fullPath);
					addToLog("Removed the file #relativePath#.");
				} catch (any cfcatch) {
					addToLog("Could not remove the file #relativePath# (#cfcatch.message#). It is no longer used, you can delete it yourself.");
				}
			} else if (directoryExists(fullPath)) {
				try {
					cfdirectory(action="delete", directory=fullPath, recurse=true);
					addToLog("Removed the folder #relativePath#.");
				} catch (any cfcatch) {
					addToLog("Could not remove the folder #relativePath# (#cfcatch.message#). It is no longer used, you can delete it yourself.");
				}
			} else {
				addToLog("#relativePath# was already removed.");
			}

		}

	}

	public void function addMissingIniKeys(
		required struct keys hint="The key names and the default values."
	) output="false" hint="Adds keys to the settings file (config/galaxie.ini.cfm) if they are not in it yet. Existing values are never changed." {

		var iniText = "";
		var keyName = "";

		cffile(action="read", file=variables.iniPath, variable="iniText", charset="utf-8");

		for (keyName in arguments.keys) {
			if (not reFindNoCase("(^|[\r\n])\s*#keyName#\s*=", iniText)) {
				setProfileString(variables.iniPath, "default", keyName, arguments.keys[keyName]);
				addToLog("Added #keyName# to the ini file.");
			}
		}

	}

}
