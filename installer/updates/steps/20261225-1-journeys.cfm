<!--- description: Journeys, road trips that play in a post's hero: the Journey table, empty until the first one is saved. The maps themselves are not changed. --->
<!--- 2026-12-25 (models/services/Journeys.cfc). Safe to run again. --->
<cfscript>
	// Raw SQL, not an entity. Journeys.cfc makes it on first use too.
	createTableIfMissing("Journey", createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "services.Journeys")).getTableSql());
	ensureIndexes([
		{ name: "IX_Journey_MapRef", table: "Journey", columns: [ { name: "MapRef" } ] }
	]);
</cfscript>
