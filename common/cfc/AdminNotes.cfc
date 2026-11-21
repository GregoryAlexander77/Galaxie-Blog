/*
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayName="AdminNotes" output="false" hint="Private notes on the things an admin manages (2026-10-22, owner: like the notes fields in the ColdFusion Administrator): a post, a product, an order, a booking type, an event, a form, a scene, a theme, Blog Options and Blog Settings. One table for all of them; shown only in the admin, never on the site. Used through blog.cfc getAdminNotes() and admin/adminInterface/adminNotes.cfm." {

// What a note can be on. Blog Options and Blog Settings have one note each (item 1).
variables.kinds = "post,product,order,bookingType,event,form,scene,theme,blogOptions,blogSettings";

public boolean function isKind(required string kind) output="false" {
	return listFind(variables.kinds, arguments.kind) gt 0;
}

public struct function getNote(required string kind, required numeric itemId) output="false" hint="{ note, updatedBy, updated } - empty when there is no note." {
	var result = { note: "", updatedBy: "", updated: "" };
	var row = "";
	if (not isKind(arguments.kind) or arguments.itemId lte 0) {
		return result;
	}
	ensureTable();
	row = queryExecute("SELECT Note, UpdatedBy, Updated FROM AdminNote WHERE BlogRef = :blogId AND Kind = :kind AND ItemId = :itemId",
		{ blogId: { value: blogId(), cfsqltype: "cf_sql_integer" }, kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" },
		  itemId: { value: arguments.itemId, cfsqltype: "cf_sql_integer" } });
	if (row.recordCount) {
		result.note = toString(row.Note);
		result.updatedBy = toString(row.UpdatedBy);
		result.updated = isDate(row.Updated) ? dateFormat(row.Updated, "mmm d, yyyy") & " " & timeFormat(row.Updated, "h:mm tt") : "";
	}
	return result;
}

public struct function saveNote(required string kind, required numeric itemId, required string note, string updatedBy="") output="false" hint="Saves (or, when empty, removes) a note. Returns getNote's shape." {
	var params = "";
	var found = "";
	if (not isKind(arguments.kind) or arguments.itemId lte 0) {
		throw(message="Notes can't be saved on that.");
	}
	ensureTable();
	params = { blogId: { value: blogId(), cfsqltype: "cf_sql_integer" }, kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" },
		itemId: { value: arguments.itemId, cfsqltype: "cf_sql_integer" } };
	if (not len(trim(arguments.note))) {
		queryExecute("DELETE FROM AdminNote WHERE BlogRef = :blogId AND Kind = :kind AND ItemId = :itemId", params);
		return { note: "", updatedBy: "", updated: "" };
	}
	params.note = { value: left(arguments.note, 20000), cfsqltype: "cf_sql_longvarchar" };
	params.updatedBy = { value: left(arguments.updatedBy, 125), cfsqltype: "cf_sql_varchar" };
	params.updated = { value: now(), cfsqltype: "cf_sql_timestamp" };
	found = queryExecute("SELECT AdminNoteId FROM AdminNote WHERE BlogRef = :blogId AND Kind = :kind AND ItemId = :itemId", params);
	if (found.recordCount) {
		queryExecute("UPDATE AdminNote SET Note = :note, UpdatedBy = :updatedBy, Updated = :updated WHERE AdminNoteId = :id",
			{ note: params.note, updatedBy: params.updatedBy, updated: params.updated, id: { value: found.AdminNoteId, cfsqltype: "cf_sql_integer" } });
	} else {
		queryExecute("INSERT INTO AdminNote (BlogRef, Kind, ItemId, Note, UpdatedBy, Updated) VALUES (:blogId, :kind, :itemId, :note, :updatedBy, :updated)", params);
	}
	return getNote(arguments.kind, arguments.itemId);
}

private numeric function blogId() output="false" {
	return application.BlogDbObj.getBlogId();
}

private void function ensureTable() output="false" hint="Creates the AdminNote table the first time it's needed, once per application start." {
	var updater = "";
	if (structKeyExists(variables, "tableReady")) {
		return;
	}
	lock name="galaxieAdminNotes_#application.applicationName#" type="exclusive" timeout="30" {
		if (not structKeyExists(variables, "tableReady")) {
			updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
			// createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see Scenes.cfc ensureTables).
			if (not len(application.databaseType ?: "")) {
				application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
			}
			updater.createTableIfMissing("AdminNote", {
				sqlServer: "CREATE TABLE AdminNote (AdminNoteId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Kind NVARCHAR(30) NOT NULL, ItemId INT NOT NULL, Note NVARCHAR(MAX) NULL, UpdatedBy NVARCHAR(125) NULL, Updated DATETIME NOT NULL)",
				mySql: "CREATE TABLE AdminNote (AdminNoteId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Kind VARCHAR(30) NOT NULL, ItemId INT NOT NULL, Note LONGTEXT NULL, UpdatedBy VARCHAR(125) NULL, Updated DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE AdminNote (AdminNoteId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Kind VARCHAR(30) NOT NULL, ItemId INT NOT NULL, Note TEXT NULL, UpdatedBy VARCHAR(125) NULL, Updated TIMESTAMP NOT NULL)"
			});
			variables.tableReady = true;
		}
	}
}

}
