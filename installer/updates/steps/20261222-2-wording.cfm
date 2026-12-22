<!--- description: The owner's own wording for the reader text and emails (the Languages window's Wording): the BlogText table, empty until an owner changes a phrase. --->
<!--- 2026-12-22, 5.35 (models/Wording.cfc). Safe to run again. --->
<cfscript>
	// Raw SQL, not an entity. Wording.cfc makes it on first use too.
	createTableIfMissing("BlogText", createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "Wording")).getTableSql());
	ensureIndexes([
		{ name: "IX_BlogText_BlogRef", table: "BlogText", columns: [ { name: "BlogRef" } ] }
	]);
</cfscript>
