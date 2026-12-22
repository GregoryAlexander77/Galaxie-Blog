<!---
	Datasource check for the installer (2026-10-12). Included by save.cfm (the installer wizard, 5.0) for its Database and Your account steps.

	getInstallDsnProblem(dsn) returns an empty string when the datasource can be used to install a new blog, otherwise a
	message saying why not. A datasource can only be used when:
	  - a name was entered;
	  - a datasource with that name exists and connects;
	  - its database does not already contain a Galaxie Blog.

	The last check is the important one. The first version of step 4 suggested the name "GalaxieDb", which is the name a
	Galaxie Blog that is already running on the same server is likely to use. On 2026-10-12 a test install kept that
	suggestion, the datasource existed and connected, and the installer wrote its starter data into the live blog's
	database, overwriting its settings. The installer only ever installs into an empty database, so it now refuses any
	database that already has a blog or users in it.
--->
<cfscript>
	public string function getInstallDsnProblem(required string dsn) output="false" {
		var thisDsn = trim(arguments.dsn);
		var existingRows = 0;
		var tableName = "";
		var countQuery = "";
		if (not len(thisDsn)) {
			return "Please enter the name of the datasource that you created for the new, empty database.";
		}
		// Does the datasource exist and connect?
		try {
			try {
				countQuery = queryExecute("SELECT 1 AS DsnCheck", {}, { datasource = thisDsn });
			} catch (any noFromError) {
				// Apache Derby and IBM Db2 have no SELECT without a FROM (2026-12-21): they have this one-row table.
				countQuery = queryExecute("SELECT 1 AS DsnCheck FROM SYSIBM.SYSDUMMY1", {}, { datasource = thisDsn });
			}
		} catch (any cfcatch) {
			return "The datasource '#thisDsn#' could not be used: #cfcatch.message# #cfcatch.detail# Check that a datasource with exactly this name exists in the ColdFusion or Lucee administrator, and that it verifies.";
		}
		// Is there already a blog in this database? A table that does not exist yet is fine - a new database has none.
		cfloop(list="Blog,Users,Post", index="tableName") {
			try {
				countQuery = queryExecute("SELECT COUNT(*) AS RowsFound FROM #tableName#", {}, { datasource = thisDsn });
				existingRows = existingRows + val(countQuery.RowsFound);
			} catch (database cfcatch) {
				// The table does not exist.
			}
		}
		if (existingRows gt 0) {
			return "The datasource '#thisDsn#' points to a database that already contains a Galaxie Blog. The installer only installs into a new, empty database, so that it can never overwrite an existing blog. Create a new, empty database and a datasource for it, and enter that datasource's name here.";
		}
		return "";
	}

</cfscript>
