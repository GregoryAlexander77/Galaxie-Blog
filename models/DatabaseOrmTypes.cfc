component displayname="DatabaseOrmTypes" output="false" hint="Sets the long text column types in the ORM entities to the type that the chosen database uses." {

	/*
	Every database vendor names its 'long text' column type differently (varchar(max), longtext, clob, long...), and seven of the ORM entities have long text columns (the post body, comments, etc.). Instead of having the person installing the blog copy a different set of files over the entities for their database, Application.cfc calls the apply function below, which rewrites the type on those columns to match the databaseType that the installer saved in the ini file. The entities are shipped set up for SQL Server, so nothing is changed on a SQL Server installation.

	Note: the entities must stay in the same folder, ColdFusion resolves the relationships between entities (cfc="Post") using the folder of the entity that has the relationship.

	2026-11-21: converted from tags to script (no change in what it does).
	*/

	// The long text properties in each entity.
	variables.longTextProperties = {
		"Comment": ["CommentString"],
		"Container": ["ContainerContent"],
		"ContentOutput": ["ContentOutputHtml", "ContentOutputMobile"],
		"CustomWindowContent": ["Content"],
		"ErrorLog": ["Stacktrace"],
		"Post": ["JsonLd", "PostHeader", "CSS", "JavaScript", "Body", "MoreBody"],
		"Product": ["Description"],
		"Users": ["Biography"],
		"WebFormSubmission": ["ValuesJson"]
	};

	// How each database declares a long text column.
	variables.flavors = {
		"sqlServer": { ormtype: "string", sqltype: "varchar(max)" },
		"mySql": { ormtype: "text", sqltype: "longtext" },
		"postgre": { ormtype: "text", sqltype: "" },
		"oracle": { ormtype: "clob", sqltype: "" },
		"db2": { ormtype: "string", sqltype: "varchar(32764)" },
		"apacheDerby": { ormtype: "clob", sqltype: "" },
		"sybase": { ormtype: "long", sqltype: "" }
	};

	// Individual columns that do not follow their database's usual type.
	variables.overrides = {
		"mySql": {
			"ContentOutput.ContentOutputHtml": { ormtype: "string", sqltype: "longtext" },
			"ContentOutput.ContentOutputMobile": { ormtype: "string", sqltype: "longtext" },
			"ErrorLog.Stacktrace": { ormtype: "text", sqltype: "" }
		},
		"sybase": {
			"ErrorLog.Stacktrace": { ormtype: "text", sqltype: "" }
		}
	};

	// Every value that the installer (or an older installer) may have saved as the databaseType, in lower case, and the flavor that it maps to.
	variables.aliases = {
		"sqlserver": "sqlServer",
		"mysql": "mySql",
		"mariadb": "mySql",
		"postgre": "postgre",
		"postgres": "postgre",
		"postgresql": "postgre",
		"oracle": "oracle",
		"db2": "db2",
		"sybase": "sybase",
		"apachederby": "apacheDerby",
		"derby": "apacheDerby"
	};

	public string function getFlavorName(required string databaseType) output="false"
			hint="Returns the name of the flavor (sqlServer, mySql, postgre, oracle, db2, apacheDerby or sybase) for the databaseType that the installer saved, or an empty string if the database type is not one that we know." {

		var key = lcase(trim(arguments.databaseType));

		if (structKeyExists(variables.aliases, key)) {
			return variables.aliases[key];
		}

		return "";

	}

	public string function getTypeAttributes(required string flavorName, required string entityName, required string propertyName) output="false"
			hint="Returns the ormtype and sqltype attributes, as they should be written in the cfproperty tag, of a long text property for a database." {

		var flavor = variables.flavors[arguments.flavorName];
		var overrideKey = arguments.entityName & "." & arguments.propertyName;
		var typeAttributes = "";

		// Use the database's usual type unless this specific column has an override.
		if (structKeyExists(variables.overrides, arguments.flavorName) and structKeyExists(variables.overrides[arguments.flavorName], overrideKey)) {
			flavor = variables.overrides[arguments.flavorName][overrideKey];
		}

		typeAttributes = 'ormtype="' & flavor.ormtype & '"';
		if (len(flavor.sqltype)) {
			typeAttributes = typeAttributes & ' sqltype="' & flavor.sqltype & '"';
		}

		return typeAttributes;

	}

	public array function apply(required string databaseType hint="The databaseType that the installer saved in the ini file.", required string entityDirectory hint="The full path of the directory that holds the ORM entities. It must end with a slash.") output="false"
			hint="Changes the long text properties in the entities that are in the entityDirectory to the types that the database uses. Files are only written when something needs to change. Returns an array of the names of the files that were changed." {

		var changedFiles = [];
		var flavorName = getFlavorName(arguments.databaseType);
		var entityName = "";
		var propertyName = "";
		var filePath = "";
		var original = "";
		var updated = "";
		var propertyPattern = "";

		// Leave the entities alone if we don't know the database.
		if (not len(flavorName)) {
			return changedFiles;
		}

		for (entityName in variables.longTextProperties) {

			filePath = arguments.entityDirectory & entityName & ".cfc";
			cffile(action = "read", file = filePath, variable = "original", charset = "utf-8");
			updated = original;

			for (propertyName in variables.longTextProperties[entityName]) {

				// The property starts with the name, followed by the ormtype and an optional sqltype. It is a script
				// property (2026-12-09: the entities are in cfscript) or, in a copy changed by hand, a cfproperty tag.
				// (The pattern is split after "<" because Lucee reads "<cf" inside a script string as the start of a tag.)
				propertyPattern = '((?:<' & 'cf)?property\s+name="#propertyName#"\s+)ormtype="[^"]*"(\s+sqltype="[^"]*")?';

				if (not reFind(propertyPattern, updated)) {
					throw(type = "GalaxieBlog.DatabaseOrmTypes", message = "The #entityName#.#propertyName# property could not be found in #filePath#. The property must start with the name, ormtype and (optionally) sqltype attributes, in that order.");
				}

				updated = reReplace(updated, propertyPattern, "\1" & getTypeAttributes(flavorName, entityName, propertyName), "one");

			}

			if (compare(original, updated) neq 0) {
				try {
					cffile(action = "write", file = filePath, output = updated, charset = "utf-8", addNewLine = false);
				} catch (any cfcatch) {
					throw(type = "GalaxieBlog.DatabaseOrmTypes", message = "Galaxie Blog needs to change the long text columns in #filePath# to work with your #flavorName# database, but the file could not be updated (#cfcatch.message#). Give the account that runs ColdFusion or Lucee permission to write to the #arguments.entityDirectory# folder.");
				}
				arrayAppend(changedFiles, entityName & ".cfc");
			}

		}

		return changedFiles;

	}

}
