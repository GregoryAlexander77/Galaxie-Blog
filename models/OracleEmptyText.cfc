component displayName="OracleEmptyText" output="false" hint="Oracle only (2026-12-21): Oracle keeps empty text as NULL, and Galaxie expects the empty text back, as SQL Server, MySQL, MariaDB and PostgreSQL give it. This puts it back: in what HQL queries return (fix) and in the entities the ORM loads (postLoad, as the ORM's event handler). Text values only; a number or a date that is NULL stays NULL. Not used on the other databases." {

	variables.textNames = {};

	public any function init(required string entityDirectory) output="false" hint="Reads which property and column names hold text, from the entity files." {
		var filePath = "";
		var source = "";
		var statement = "";
		var attributes = "";
		var name = "";
		var column = "";
		var ormType = "";
		var fieldType = "";
		var nonText = {};
		for (filePath in directoryList(arguments.entityDirectory, false, "path", "*.cfc")) {
			source = fileRead(filePath, "utf-8");
			for (statement in reMatchNoCase('\bproperty\s+name="[^"]*"(?:\s+[A-Za-z]+="(?:[^"]|"")*")*\s*;', source)) {
				name = reReplaceNoCase(statement, '^.*?\bname="([^"]*)".*$', "\1");
				ormType = reFindNoCase('\bormtype="', statement) ? lCase(reReplaceNoCase(statement, '^.*?\bormtype="([^"]*)".*$', "\1")) : "string";
				fieldType = reFindNoCase('\bfieldtype="', statement) ? lCase(reReplaceNoCase(statement, '^.*?\bfieldtype="([^"]*)".*$', "\1")) : "column";
				column = replace(reFindNoCase('\bcolumn="', statement) ? reReplaceNoCase(statement, '^.*?\bcolumn="((?:[^"]|"")*)".*$', "\1") : name, '"', "", "all");
				if (fieldType eq "column" and listFindNoCase("string,clob,text", ormType)) {
					variables.textNames[name] = true;
					variables.textNames[column] = true;
				} else {
					nonText[name] = true;
					nonText[column] = true;
				}
			}
		}
		// A name that is text in one entity and a number or a date in another is left alone.
		for (name in nonText) {
			structDelete(variables.textNames, name);
		}
		// The names HQL gives text values in "select new Map(...)" ("Commenter.Website as CommenterWebsite"), read from Galaxie's code.
		var aliases = {};
		var aliasNonText = {};
		var match = "";
		var root = reReplace(replace(arguments.entityDirectory, "\", "/", "all"), "/models/entities/?$", "/");
		for (filePath in directoryList(root, true, "path", "*.cf*")) {
			if (reFindNoCase("[\\/](tools|node_modules|common[\\/]libs)[\\/]", filePath)) {
				continue;
			}
			source = fileRead(filePath, "utf-8");
			if (not findNoCase(" as ", source)) {
				continue;
			}
			for (match in reMatchNoCase("\b\w+\.\w+\s+as\s+\w+", source)) {
				name = reReplaceNoCase(match, "^\w+\.(\w+)\s+as\s+(\w+)$", "\1");
				column = reReplaceNoCase(match, "^\w+\.(\w+)\s+as\s+(\w+)$", "\2");
				if (structKeyExists(variables.textNames, name)) {
					aliases[column] = true;
				} else if (structKeyExists(nonText, name)) {
					aliasNonText[column] = true;
				}
			}
		}
		for (name in aliases) {
			if (not structKeyExists(aliasNonText, name) and not structKeyExists(nonText, name)) {
				variables.textNames[name] = true;
			}
		}
		return this;
	}

	public any function fix(any data) output="false" hint="What an HQL query returned, with its NULL text values made empty: an array of maps (select new Map), of arrays (several values) or of values. Entities in it were already fixed by postLoad." {
		var i = 0;
		var row = "";
		var key = "";
		if (isNull(arguments.data) or not isArray(arguments.data)) {
			return arguments.data ?: javaCast("null", "");
		}
		for (i = 1; i lte arrayLen(arguments.data); i++) {
			if (not arrayIsDefined(arguments.data, i)) {
				continue;
			}
			row = arguments.data[i];
			if (isInstanceOf(row, "java.util.Map")) {
				for (key in row.keySet().toArray()) {
					if (isNull(row.get(key)) and structKeyExists(variables.textNames, key)) {
						row.put(key, "");
					}
				}
			}
		}
		return arguments.data;
	}

	public void function fixEntity(required any entity) output="false" hint="Makes an entity's NULL text properties empty." {
		var metadata = getMetadata(arguments.entity);
		var property = "";
		var value = "";
		while (isStruct(metadata)) {
			for (property in metadata.properties ?: []) {
				if ((property.fieldtype ?: "column") eq "column" and listFindNoCase("string,clob,text", property.ormtype ?: "string") and structKeyExists(arguments.entity, "set" & property.name)) {
					value = invoke(arguments.entity, "get" & property.name);
					if (isNull(value)) {
						invoke(arguments.entity, "set" & property.name, [ "" ]);
					}
				}
			}
			metadata = metadata.extends ?: "";
			if (isStruct(metadata) and (metadata.fullname ?: "") contains "WEB-INF") {
				break;
			}
		}
	}

	// The ORM's event handler (this.ormSettings.eventHandler, Oracle only).
	public void function postLoad(any entity) output="false" {
		fixEntity(arguments.entity);
	}
	public void function preLoad(any entity) output="false" {}
	public void function preInsert(any entity) output="false" {}
	public void function postInsert(any entity) output="false" {}
	public void function preUpdate(any entity, struct oldData) output="false" {}
	public void function postUpdate(any entity) output="false" {}
	public void function preDelete(any entity) output="false" {}
	public void function postDelete(any entity) output="false" {}
	public void function onFlush(any entity) output="false" {}
	public void function preFlush(any entities) output="false" {}
	public void function postFlush(any entities) output="false" {}
	public void function onEvict(any entity) output="false" {}
	public void function onClear(any entity) output="false" {}
	public void function onDirtyCheck(any entity) output="false" {}
	public void function onDelete(any entity) output="false" {}
	public void function onAutoFlush(any entity) output="false" {}

}
