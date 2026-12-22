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
		// 2026-12-21: nvarchar(max), Unicode (DatabaseUpdater.cfc ensureSqlServerUnicode makes the other text columns Unicode too).
		"sqlServer": { ormtype: "string", sqltype: "nvarchar(max)" },
		"mySql": { ormtype: "text", sqltype: "longtext" },
		"postgre": { ormtype: "text", sqltype: "" },
		// 2026-12-21: sqltype clob, or Hibernate makes the column LONG, and Oracle allows only one LONG column in a table.
		"oracle": { ormtype: "clob", sqltype: "clob" },
		// 2026-12-21: SQLite keeps text of any length in a TEXT column.
		"sqlite": { ormtype: "text", sqltype: "" },
		// 2026-12-21: a CLOB on Db2, as on Derby (its VARCHAR holds up to 32,672 bytes, and a row of many long ones is refused).
		"db2": { ormtype: "clob", sqltype: "" },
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

	/* 2026-12-20, PostgreSQL. Two things the entities say that only work on SQL Server and MySQL/MariaDB:
	- generator="native": there it is the table's own counter (IDENTITY, AUTO_INCREMENT), but on PostgreSQL Hibernate makes one
	  hibernate_sequence that every table shares, so the first rows of a new blog weren't 1, 2, 3 in each table (the installer
	  needs them to be), and an INSERT written in plain SQL got no id at all. "identity" gives every table its own counter there.
	- Names that are SQL keywords (Date, Comment, Map, Role, Alias...): Hibernate puts them in double quotes, and PostgreSQL then
	  keeps their capitals, so a query written in plain SQL (Date, Comment) didn't find them; PostgreSQL makes every other name
	  lower case. Those names are made lower case here, so plain SQL finds every table and column. (Oracle, later, makes them
	  upper case: foldCase "upper".) */
	variables.identifierRules = {
		"postgre": { generator: "identity", foldCase: "lower" },
		// 2026-12-21: Oracle 12c and later have identity columns too, and fold names to upper case. Date and Comment stay reserved
		// words there, so plain SQL names them "DATE" and "COMMENT" in quotes (application.sqlDate, application.sqlComment).
		// Oracle's ids come from a sequence for each table, <TABLE>_SEQ, which is also the id column's default for plain SQL inserts
		// (DatabaseUpdater.cfc ensureOracleIds): Adobe ColdFusion's connection can't hand back an Oracle identity column's new value to
		// Hibernate. One table's ids start at 1, as on the other databases (the starter data points at rows by their ids). The ids are
		// numbers (ormtype int): without it, ColdFusion makes a sequence id a VARCHAR2.
		"oracle": { generator: "sequence", intIds: true, foldCase: "upper", longText: 4000 },
		"oracleLucee": { generator: "identity", foldCase: "upper", longText: 4000 },
		// 2026-12-21: SQLite numbers each table's rows itself (INTEGER PRIMARY KEY), and finds a name in any case, quoted or not.
		"sqlite": { generator: "identity", foldCase: "none" },
		// 2026-12-21: Apache Derby has identity columns and folds names to upper case, as Oracle does (DATE is a reserved word there
		// too, so plain SQL writes it "DATE"). Its VARCHAR holds up to 32,672 characters; a longer text column is a CLOB.
		"apacheDerby": { generator: "identity", foldCase: "upper", longText: 32672 },
		// 2026-12-21: IBM Db2 (11.5 and later) the same way: identity columns, names in upper case, CLOB past 32,672. Date and
		// Comment are not reserved there, so plain SQL names them as they are.
		"db2": { generator: "identity", foldCase: "upper", longText: 32672 }
	};

	// SQL keywords that Hibernate quotes (the SQL standard's reserved words and PostgreSQL's own), as table or column names.
	// More here than the entities use today, so a new column named like one is still found.
	variables.keywords = "ABSOLUTE,ACTION,ADD,ADMIN,AFTER,AGGREGATE,ALIAS,ALL,ALLOCATE,ALTER,ANALYSE,ANALYZE,AND,ANY,ARE,ARRAY,AS,ASC,ASSERTION,ASYMMETRIC,AT,ATOMIC,AUTHORIZATION,BEFORE,BEGIN,BETWEEN,BIGINT,BINARY,BIT,BLOB,BOOLEAN,BOTH,BREADTH,BY,CACHE,CALL,CALLED,CASCADE,CASCADED,CASE,CAST,CATALOG,CHAR,CHARACTER,CHECK,CLASS,CLOB,CLOSE,COLLATE,COLLATION,COLLECT,COLUMN,COMMENT,COMMIT,COMPLETION,CONDITION,CONNECT,CONNECTION,CONSTRAINT,CONSTRAINTS,CONSTRUCTOR,CONTINUE,CORRESPONDING,CREATE,CROSS,CUBE,CURRENT,CURSOR,CYCLE,DATA,DATE,DAY,DEALLOCATE,DEC,DECIMAL,DECLARE,DEFAULT,DEFERRABLE,DEFERRED,DELETE,DEPTH,DEREF,DESC,DESCRIBE,DESCRIPTOR,DESTROY,DESTRUCTOR,DETERMINISTIC,DIAGNOSTICS,DICTIONARY,DISCONNECT,DISTINCT,DO,DOMAIN,DOUBLE,DROP,DYNAMIC,EACH,ELEMENT,ELSE,END,EQUALS,ESCAPE,EVERY,EXCEPT,EXCEPTION,EXEC,EXECUTE,EXISTS,EXTERNAL,FALSE,FETCH,FILTER,FIRST,FLOAT,FOR,FOREIGN,FOUND,FREE,FREEZE,FROM,FULL,FUNCTION,FUSION,GENERAL,GET,GLOBAL,GO,GOTO,GRANT,GROUP,GROUPING,HAVING,HOLD,HOST,HOUR,IDENTITY,IGNORE,ILIKE,IMMEDIATE,IN,INDICATOR,INITIALIZE,INITIALLY,INNER,INOUT,INPUT,INSENSITIVE,INSERT,INT,INTEGER,INTERSECT,INTERSECTION,INTERVAL,INTO,IS,ISNULL,ISOLATION,ITERATE,JOIN,KEY,LANGUAGE,LARGE,LAST,LATERAL,LEADING,LEFT,LESS,LEVEL,LIKE,LIMIT,LOCAL,LOCALTIME,LOCALTIMESTAMP,LOCATOR,MAP,MATCH,MEMBER,MERGE,METHOD,MINUTE,MODIFIES,MODIFY,MODULE,MONTH,MULTISET,NAMES,NATIONAL,NATURAL,NCHAR,NCLOB,NEW,NEXT,NO,NONE,NORMALIZE,NOT,NOTNULL,NULL,NUMERIC,OBJECT,OF,OFF,OFFSET,OLD,ON,ONLY,OPEN,OPERATION,OPTION,OR,ORDER,ORDINALITY,OUT,OUTER,OUTPUT,OVER,OVERLAPS,PAD,PARAMETER,PARAMETERS,PARTIAL,PARTITION,PATH,PLACING,POSTFIX,PRECISION,PREFIX,PREORDER,PREPARE,PRESERVE,PRIMARY,PRIOR,PRIVILEGES,PROCEDURE,PUBLIC,RANGE,READ,READS,REAL,RECURSIVE,REF,REFERENCES,REFERENCING,RELATIVE,RELEASE,RESTRICT,RESULT,RETURN,RETURNING,RETURNS,REVOKE,RIGHT,ROLE,ROLLBACK,ROLLUP,ROUTINE,ROW,ROWS,SAVEPOINT,SCHEMA,SCOPE,SCROLL,SEARCH,SECOND,SECTION,SELECT,SENSITIVE,SEQUENCE,SESSION,SET,SETS,SIMILAR,SIZE,SMALLINT,SOME,SPACE,SPECIFIC,SPECIFICTYPE,SQL,SQLEXCEPTION,SQLSTATE,SQLWARNING,START,STATE,STATEMENT,STATIC,STRUCTURE,SUBMULTISET,SYMMETRIC,SYSTEM,TABLE,TABLESAMPLE,TEMPORARY,TERMINATE,THAN,THEN,TIME,TIMESTAMP,TIMEZONE_HOUR,TIMEZONE_MINUTE,TO,TRAILING,TRANSACTION,TRANSLATION,TREAT,TRIGGER,TRUE,UNDER,UNION,UNIQUE,UNKNOWN,UNNEST,UPDATE,USAGE,USER,USING,VALUE,VALUES,VARCHAR,VARIABLE,VARYING,VERBOSE,VIEW,WHEN,WHENEVER,WHERE,WINDOW,WITH,WITHIN,WITHOUT,WORK,WRITE,YEAR,ZONE";

	// Every value that the installer (or an older installer) may have saved as the databaseType, in lower case, and the flavor that it maps to.
	variables.aliases = {
		"sqlserver": "sqlServer",
		"mysql": "mySql",
		"mariadb": "mySql",
		"postgre": "postgre",
		"postgres": "postgre",
		"postgresql": "postgre",
		"oracle": "oracle",
		"sqlite": "sqlite",
		"db2": "db2",
		"sybase": "sybase",
		"apachederby": "apacheDerby",
		"derby": "apacheDerby"
	};

	public string function getFlavorName(required string databaseType) output="false"
			hint="Returns the name of the flavor (sqlServer, mySql, postgre, oracle, sqlite, db2, apacheDerby or sybase) for the databaseType that the installer saved, or an empty string if the database type is not one that we know." {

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
		var entityNames = "";

		// Leave the entities alone if we don't know the database.
		if (not len(flavorName)) {
			return changedFiles;
		}

		// The long text columns are in a few entities; the ids and the keyword names (PostgreSQL) are in all of them.
		entityNames = structKeyList(variables.longTextProperties);
		if (structKeyExists(variables.identifierRules, flavorName)) {
			entityNames = "";
			for (filePath in directoryList(arguments.entityDirectory, false, "name", "*.cfc")) {
				entityNames = listAppend(entityNames, reReplaceNoCase(filePath, "\.cfc$", ""));
			}
		}

		for (entityName in entityNames) {

			filePath = arguments.entityDirectory & entityName & ".cfc";
			cffile(action = "read", file = filePath, variable = "original", charset = "utf-8");
			updated = original;

			for (propertyName in variables.longTextProperties[entityName] ?: []) {

				// The property starts with the name, followed by the ormtype and an optional sqltype. It is a script
				// property (2026-12-09: the entities are in cfscript) or, in a copy changed by hand, a cfproperty tag.
				// (The pattern is split after "<" because Lucee reads "<cf" inside a script string as the start of a tag.)
				propertyPattern = '((?:<' & 'cf)?property\s+name="#propertyName#"\s+)ormtype="[^"]*"(\s+sqltype="[^"]*")?';

				if (not reFind(propertyPattern, updated)) {
					throw(type = "GalaxieBlog.DatabaseOrmTypes", message = "The #entityName#.#propertyName# property could not be found in #filePath#. The property must start with the name, ormtype and (optionally) sqltype attributes, in that order.");
				}

				updated = reReplace(updated, propertyPattern, "\1" & getTypeAttributes(flavorName, entityName, propertyName), "one");

			}

			if (structKeyExists(variables.identifierRules, flavorName)) {
				// Oracle on Lucee keeps identity ids (its Hibernate reads them back); Adobe ColdFusion's connection can't, so there a sequence.
				updated = applyIdentifierRules(updated, variables.identifierRules[flavorName eq "oracle" and structKeyExists(server, "lucee") ? "oracleLucee" : flavorName]);
			}

			if (compare(original, updated) neq 0) {
				try {
					cffile(action = "write", file = filePath, output = updated, charset = "utf-8", addNewLine = false);
				} catch (any cfcatch) {
					throw(type = "GalaxieBlog.DatabaseOrmTypes", message = "Galaxie Blog needs to change the entities in #filePath# to work with your #flavorName# database, but the file could not be updated (#cfcatch.message#). Give the account that runs ColdFusion or Lucee permission to write to the #arguments.entityDirectory# folder.");
				}
				arrayAppend(changedFiles, entityName & ".cfc");
			}

		}

		return changedFiles;

	}

	public string function applyIdentifierRules(required string source, required struct rules) output="false"
			hint="One entity's source with its ids and its keyword names written for the database (see variables.identifierRules). Changes nothing that is already right, so it can run on every start." {

		var result = arguments.source;
		var statements = [];
		var statement = "";
		var changed = "";
		var attributeName = "";
		var value = "";
		var name = "";
		var fieldType = "";

		// The table, on the component line.
		value = reMatchNoCase('\btable="(?:[^"]|"")*"', result);
		var tableName = arrayLen(value) ? uCase(reReplace(reReplaceNoCase(value[1], '^table="(.*)"$', "\1"), '[`"]', "", "all")) : "";
		if (arrayLen(value)) {
			changed = foldName(value[1], "table", arguments.rules.foldCase);
			result = replace(result, value[1], changed, "one");
		}

		// Each property statement (the entities are in cfscript): its attributes, up to the semicolon after the last one.
		statements = reMatchNoCase('\bproperty\s+name="[^"]*"(?:\s+[A-Za-z]+="(?:[^"]|"")*")*\s*;', result);
		for (statement in statements) {
			changed = statement;
			if (reFindNoCase('\bfieldtype="id"', changed) and len(arguments.rules.generator)) {
				changed = reReplaceNoCase(changed, '\bgenerator="native"', 'generator="#arguments.rules.generator#"');
				if (structKeyExists(arguments.rules, "intIds")) {
					// (an entity written for identity before, on a test blog, gets the sequence too)
					changed = reReplaceNoCase(changed, '\bgenerator="identity"', 'generator="#arguments.rules.generator#"');
					if (not reFindNoCase('\bormtype="', changed)) {
						changed = reReplace(changed, '\s*;$', ' ormtype="int";');
					}
					// The table's own sequence: ColdFusion asks for it as sequence, and Hibernate 5 reads it from params (sequence_name).
					if (not reFindNoCase('\bsequence="', changed) and len(tableName)) {
						changed = reReplace(changed, '\s*;$', ' sequence="#tableName#_SEQ" params="{sequence_name=''#tableName#_SEQ''}";');
					}
				}
			}
			for (attributeName in ["column", "fkcolumn", "inversejoincolumn", "linktable"]) {
				value = reMatchNoCase('\b#attributeName#="(?:[^"]|"")*"', changed);
				if (arrayLen(value)) {
					changed = replace(changed, value[1], foldName(value[1], attributeName, arguments.rules.foldCase), "one");
				}
			}
			// A plain column without a column attribute is named after the property.
			name = reReplaceNoCase(statement, '^.*?\bname="([^"]*)".*$', "\1");
			fieldType = reFindNoCase('\bfieldtype="', changed) ? lCase(reReplaceNoCase(changed, '^.*?\bfieldtype="([^"]*)".*$', "\1")) : "column";
			if (not reFindNoCase('\bcolumn="', changed) and listFindNoCase("id,column", fieldType) and isKeyword(name) and arguments.rules.foldCase neq "none") {
				changed = reReplace(changed, '\s*;$', ' column="#foldIdentifier(name, arguments.rules.foldCase)#";');
			}
			// Oracle: a text column longer than 4000 characters is a CLOB (Hibernate would make it LONG, see variables.flavors).
			if (structKeyExists(arguments.rules, "longText") and not reFindNoCase('\bsqltype="', changed) and reFindNoCase('\bormtype="string"', changed)
				and reFindNoCase('\blength="[0-9]+"', changed) and val(reReplaceNoCase(changed, '^.*?\blength="([0-9]+)".*$', "\1")) gt arguments.rules.longText) {
				changed = reReplaceNoCase(changed, '\s+length="[0-9]+"', "");
				changed = reReplaceNoCase(changed, '\bormtype="string"', 'ormtype="clob"');
				changed = reReplace(changed, '\s*;$', ' sqltype="clob";');
			}
			if (compare(changed, statement) neq 0) {
				result = replace(result, statement, changed, "one");
			}
		}

		return result;

	}

	private string function foldName(required string attribute, required string attributeName, required string foldCase) output="false" {
		var value = reReplaceNoCase(arguments.attribute, '^[^"]*"(.*)"$', "\1");
		if (left(value, 1) eq '"' or not isKeyword(value) or arguments.foldCase eq "none") {
			return arguments.attribute;
		}
		return arguments.attributeName & '="' & foldIdentifier(value, arguments.foldCase) & '"';
	}

	private string function foldIdentifier(required string value, required string foldCase) output="false" {
		// Oracle: in quotes too (written doubled in the entity file, so "COMMENT" to Hibernate), which Hibernate keeps in its SQL:
		// Adobe ColdFusion's Hibernate does not quote the keyword COMMENT by itself (Lucee's does), and CREATE TABLE COMMENT fails.
		return arguments.foldCase eq "upper" ? '""' & uCase(arguments.value) & '""' : lCase(arguments.value);
	}

	public boolean function isKeyword(required string name) output="false" hint="Whether Hibernate puts this table or column name in quotes." {
		return listFindNoCase(variables.keywords, arguments.name) gt 0;
	}

	public boolean function hasIdentifierRules(required string flavorName) output="false" hint="Whether the entities are changed for this database beyond their long text columns (PostgreSQL)." {
		return structKeyExists(variables.identifierRules, arguments.flavorName);
	}

}
