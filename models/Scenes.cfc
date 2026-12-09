component displayName="Scenes" output="false" hint="Galaxie 5 scenes in the database (2026-10-19, phase 3): the scrolling heroes built by assets/js/galaxieScene.js. Tables Scene, SceneSection and SceneLayer, created on first use (DatabaseUpdater.createTableIfMissing). Created on first use by blog.cfc getScenes(). A post shows a scene with <galaxieScene>alias</galaxieScene> in its header (Renderer.renderScene). Design: doc/aiDraftArticles/parallaxScenesDesign.cfm." {

/*
	2026-11-21: converted from tags to script (no change in what it does).

	The scene JSON handed to the engine is put together as a string from the stored JSON, rather than with serializeJSON on a
	struct: Adobe ColdFusion can upper-case struct keys when it serializes, and the engine needs "kind", "sections" and so on
	exactly as written. Strings and numbers going in are still passed through serializeJSON, so they are always escaped.

	Tables:
	  Scene         SceneId, BlogRef, Name, Alias, PageColour, SettingsJson, Active, Created, Updated
	  SceneSection  SceneSectionId, SceneRef, SortOrder, Kind, Heading, Html, DataJson (everything else about the section:
	                colours, gradient, fonts, shadow, overlay, pictures, Vanta options... - new look options need no new column)
	  SceneLayer    SceneLayerId, SceneSectionRef, SortOrder, Src, SrcPhone, Depth
*/

// product (2026-10-21): a product from the shop, with a heading and text.
variables.kinds = "text,imageSlide,layeredHero,photoHero,vantaHero,gradientHero,videoHero,slideshow,form,map,product";

/* *****************************************************************************************************
		Reading
****************************************************************************************************** */

public string function getSceneJson(required string alias, boolean activeOnly="true" hint="False for the editor, which also opens inactive scenes.") output="false"
		hint="The scene with this alias as the JSON the engine reads, or an empty string when there is no such active scene." {
	var scene = "";
	var sections = "";
	var layers = "";
	var parts = [];
	var layerParts = [];
	var sectionJson = "";
	var extra = "";
	if (not reFind("^[A-Za-z0-9_-]{1,80}$", arguments.alias)) {
		return "";
	}
	ensureTables();
	scene = queryExecute("SELECT SceneId, Name, PageColour, SettingsJson FROM Scene WHERE BlogRef = :blogId AND Alias = :alias" & (arguments.activeOnly ? " AND Active = 1" : ""),
		{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, alias = { value = arguments.alias, cfsqltype = "cf_sql_varchar" } });
	if (not scene.recordCount) {
		return "";
	}
	sections = queryExecute("SELECT SceneSectionId, Kind, Heading, Html, DataJson FROM SceneSection WHERE SceneRef = :sceneId ORDER BY SortOrder, SceneSectionId",
		{ sceneId = { value = scene.SceneId, cfsqltype = "cf_sql_integer" } });
	cfloop(query="sections") {
		layerParts = [];
		if (sections.Kind eq "layeredHero") {
			layers = queryExecute("SELECT Src, SrcPhone, Depth FROM SceneLayer WHERE SceneSectionRef = :sectionId ORDER BY SortOrder, SceneLayerId",
				{ sectionId = { value = sections.SceneSectionId, cfsqltype = "cf_sql_integer" } });
			cfloop(query="layers") {
				arrayAppend(layerParts, '{"src":' & serializeJSON(toString(layers.Src))
					& (len(layers.SrcPhone) ? ',"srcPhone":' & serializeJSON(toString(layers.SrcPhone)) : '')
					& ',"depth":' & val(layers.Depth) & '}');
			}
		}
		// The stored DataJson object, with kind, heading, html (and layers) put in front of its own keys.
		extra = trim(sections.DataJson ?: "");
		extra = (len(extra) gt 2 and isJSON(extra) and left(extra, 1) eq "{") ? mid(extra, 2, len(extra) - 2) : "";
		sectionJson = '{"kind":' & serializeJSON(toString(sections.Kind))
			& ',"heading":' & serializeJSON(toString(sections.Heading ?: ""))
			& ',"html":' & serializeJSON(toString(sections.Html ?: ""))
			& (sections.Kind eq "layeredHero" ? ',"layers":[' & arrayToList(layerParts, ",") & ']' : '')
			& (len(trim(extra)) ? ',' & extra : '') & '}';
		arrayAppend(parts, sectionJson);
	}
	return '{"name":' & serializeJSON(toString(scene.Name))
		& ',"pageColour":' & serializeJSON(toString(scene.PageColour ?: ""))
		& ',"settings":' & (isJSON(scene.SettingsJson ?: "") ? scene.SettingsJson : '{}')
		& ',"sections":[' & arrayToList(parts, ",") & ']}';
}

/* *****************************************************************************************************
		Settings, and where the animation library comes from
****************************************************************************************************** */

/**
 * @default.type string
 */
public string function getSetting(required string name, default="") output="false" hint="A blog-wide scene setting, or the default when it isn't set." {
	var row = "";
	if (not structKeyExists(variables, "settings")) {
		ensureTables();
		variables.settings = {};
		row = queryExecute("SELECT SettingName, SettingValue FROM SceneSetting WHERE BlogRef = :blogId", { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
		cfloop(query="row") {
			variables.settings[row.SettingName] = row.SettingValue ?: "";
		}
	}
	return structKeyExists(variables.settings, arguments.name) ? variables.settings[arguments.name] : arguments.default;
}

public void function setSetting(required string name, required string value) output="false" {
	var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, name = { value = arguments.name, cfsqltype = "cf_sql_varchar" }, value = { value = arguments.value, cfsqltype = "cf_sql_varchar" } };
	ensureTables();
	if (queryExecute("SELECT SceneSettingId FROM SceneSetting WHERE BlogRef = :blogId AND SettingName = :name", params).recordCount) {
		queryExecute("UPDATE SceneSetting SET SettingValue = :value WHERE BlogRef = :blogId AND SettingName = :name", params);
	} else {
		queryExecute("INSERT INTO SceneSetting (BlogRef, SettingName, SettingValue) VALUES (:blogId, :name, :value)", params);
	}
	structDelete(variables, "settings");
}

public array function getLocalLibraryFiles() output="false"
		hint="The GSAP files this server has in assets/libs/gsap3/ (the fallback when cdnjs can't be reached, or the only source when the owner chose this server only)." {
	var folder = expandPath(application.baseUrl & "/assets/libs/gsap3/");
	var found = [];
	var name = "";
	for (name in listToArray("gsap.min.js,ScrollTrigger.min.js,SplitText.min.js")) {
		if (fileExists(folder & name)) { arrayAppend(found, name); }
	}
	return found;
}

public string function getEngineConfigScript() output="false"
		hint="The script that tells the scene engine where to load GSAP from: window.GalaxieSceneConfig = { source, localBase, local }. 'cdn' (cdnjs, then this server if cdnjs fails) is the default; 'local' is this server only, and only when this server has the core files." {
	var libFiles = getLocalLibraryFiles();
	var source = getSetting("librarySource", "cdn") eq "local" and arrayFind(libFiles, "gsap.min.js") and arrayFind(libFiles, "ScrollTrigger.min.js") ? "local" : "cdn";
	var parts = [];
	var name = "";
	for (name in libFiles) { arrayAppend(parts, serializeJSON(name)); }
	// still (2026-10-20): GreenSock switched off in Blog Options - the engine loads nothing and shows the scene without movement.
	var still = structKeyExists(application, "includeGsap") and isBoolean(application.includeGsap) and not application.includeGsap;
	return '<script>window.GalaxieSceneConfig = { "source": "' & source & '", "still": ' & (still ? 'true' : 'false') & ', "localBase": ' & serializeJSON(application.baseUrl & "/assets/libs/gsap3/") & ', "local": [' & arrayToList(parts, ",") & '] };</script>';
}

public string function getEngineUrl() output="false"
		hint="The address of the scene engine (assets/js/galaxieScene.js) with the file's last-changed time on it, so browsers fetch a changed engine instead of an old cached copy. Worked out once per application start." {
	var filePath = "";
	if (not structKeyExists(variables, "engineUrl")) {
		filePath = expandPath(application.baseUrl & "/assets/js/galaxieScene.js");
		variables.engineUrl = application.baseUrl & "/assets/js/galaxieScene.js" & (fileExists(filePath) ? "?v=" & dateTimeFormat(getFileInfo(filePath).lastModified, "yyyymmddHHnnss") : "");
	}
	return variables.engineUrl;
}

public query function listScenes() output="false" hint="Every scene of this blog, for the Scenes window." {
	ensureTables();
	addStarterScenes();
	return queryExecute("SELECT SceneId, Name, Alias, Active, Updated FROM Scene WHERE BlogRef = :blogId ORDER BY Name",
		{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
}

/* The starter scenes (5.0, owner 2026-10-23): six ready-made scenes every blog starts with, so the Scenes window and the
post editor's scene picker aren't empty. Never the private Delicate Arch scene (arch.json), which is the owner's own art. */
variables.starterScenes = "space,dusk,lookout,wilderness,tallulah,waves";

public void function addStarterScenes() output="false"
		hint="Adds the starter scenes to this blog once (new blogs and blogs updated to 5.0 alike, the first time a scene list is read). A scene with the same alias is left as it is, and one the owner deletes later doesn't come back: the SceneSetting startersAdded records that this has run." {
	var name = "";
	if (len(getSetting("startersAdded"))) {
		return;
	}
	lock name="galaxieStarterScenes_#application.applicationName#" type="exclusive" timeout="30" {
		structDelete(variables, "settings");
		if (not len(getSetting("startersAdded"))) {
			for (name in listToArray(variables.starterScenes)) {
				try {
					if (not aliasExists(name)) { importJson(name); }
				} catch (any cfcatch) {
					cflog(file="galaxieBlogErrors", type="warning", text="Starter scene #name# wasn't added: #cfcatch.message#");
				}
			}
			setSetting("startersAdded", dateTimeFormat(now(), "yyyy-mm-dd HH:nn"));
		}
	}
}

public struct function getScene(required numeric sceneId) output="false"
		hint="One scene for the Scene editor (window 107): sceneId, name, alias, active and json (the engine's JSON, with {baseUrl} left in). An empty struct when there is no such scene." {
	var scene = "";
	ensureTables();
	scene = queryExecute("SELECT SceneId, Name, Alias, Active FROM Scene WHERE SceneId = :sceneId AND BlogRef = :blogId",
		{ sceneId = { value = arguments.sceneId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
	if (not scene.recordCount) {
		return {};
	}
	// getSceneJson only reads active scenes; the editor needs the scene either way.
	return { sceneId: scene.SceneId, name: scene.Name, alias: scene.Alias, active: (scene.Active eq 1), json: getSceneJson(scene.Alias, false) };
}

public numeric function getSceneIdByAlias(required string alias) output="false" hint="A scene's SceneId (for the Scene editor, window 107), or 0 when there is no scene with that alias." {
	var found = "";
	ensureTables();
	found = queryExecute("SELECT SceneId FROM Scene WHERE BlogRef = :blogId AND Alias = :alias",
		{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, alias = { value = arguments.alias, cfsqltype = "cf_sql_varchar" } });
	return found.recordCount ? val(found.SceneId) : 0;
}

public boolean function aliasExists(required string alias) output="false" {
	ensureTables();
	return queryExecute("SELECT SceneId FROM Scene WHERE BlogRef = :blogId AND Alias = :alias",
		{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, alias = { value = arguments.alias, cfsqltype = "cf_sql_varchar" } }).recordCount gt 0;
}

public array function getStarters() output="false"
		hint="The ready-made scenes a new scene can start from: every includes/postContent/scenes/*.json file, as [{ key, name, order, json }], in each file's own order value, then by name. The gallery in the Scene editor." {
	var folder = expandPath(application.baseUrl & "/includes/postContent/scenes/");
	var files = "";
	var starters = [];
	var text = "";
	var data = "";
	if (not directoryExists(folder)) {
		return starters;
	}
	cfdirectory(action="list", directory=folder, filter="*.json", name="files", sort="name asc");
	cfloop(query="files") {
		text = fileRead(folder & files.name, "utf-8");
		if (isJSON(text) and reFind("^[A-Za-z0-9_-]{1,80}\.json$", files.name)) {
			data = deserializeJSON(text);
			arrayAppend(starters, { "key": listFirst(files.name, "."), "name": isStruct(data) and structKeyExists(data, "name") ? data.name : listFirst(files.name, "."),
				"order": isStruct(data) and isNumeric(data.order ?: "") ? data.order : 999, "json": text });
		}
	}
	// The owner's own ready-made scenes follow the built-in ones, newest first.
	arrayAppend(starters, getTemplateStarters(), true);
	// In the order the files give ("order"), then by name.
	arraySort(starters, function (a, b) { return a.order neq b.order ? (a.order lt b.order ? -1 : 1) : compareNoCase(a.name, b.name); });
	return starters;
}

/* *****************************************************************************************************
		The owner's own ready-made scenes
****************************************************************************************************** */

public array function getTemplateStarters() output="false"
		hint="The owner's own ready-made scenes, shaped like getStarters' entries ({ key, name, order, json }). The stored scene JSON gets its name, description and templateId set at the end, so they win over any copy inside it." {
	var rows = "";
	var found = [];
	var text = "";
	var position = 0;
	ensureTables();
	rows = queryExecute("SELECT SceneTemplateId, Name, Description, SceneJson FROM SceneTemplate WHERE BlogRef = :blogId ORDER BY Created DESC, SceneTemplateId DESC",
		{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		position = position + 1;
		text = trim(rows.SceneJson ?: "");
		if (isJSON(text) and right(text, 1) eq "}" and len(text) gt 2) {
			text = left(text, len(text) - 1) & ',"name":' & serializeJSON(toString(rows.Name)) & ',"description":' & serializeJSON(toString(rows.Description ?: "")) & ',"templateId":' & rows.SceneTemplateId & '}';
			arrayAppend(found, { "key": "template-" & rows.SceneTemplateId, "name": rows.Name, "order": 10000 + position, "json": text });
		}
	}
	return found;
}

public numeric function saveTemplate(required string name, string description="", required string sceneJson, numeric templateId="0" hint="11-07: an existing one to change (a reusable moving hero picture being edited); 0 adds a new one.") output="false"
		hint="Keeps a scene as one of the owner's own ready-made scenes, shown in the New scene gallery. Takes the scene as JSON text, as the editor has it." {
	var nowStamp = now();
	if (not len(trim(arguments.name))) {
		throw(type="GalaxieBlog.Scenes", message="The ready-made scene needs a name.");
	}
	if (not isJSON(arguments.sceneJson) or not isStruct(deserializeJSON(arguments.sceneJson)) or len(arguments.sceneJson) gt 500000) {
		throw(type="GalaxieBlog.Scenes", message="The scene could not be read.");
	}
	ensureTables();
	if (arguments.templateId gt 0) {
		queryExecute("UPDATE SceneTemplate SET Name = :name, Description = :description, SceneJson = :json WHERE SceneTemplateId = :id AND BlogRef = :blogId", {
			id = { value = arguments.templateId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" },
			name = { value = left(trim(arguments.name), 125), cfsqltype = "cf_sql_varchar" }, description = { value = left(trim(arguments.description), 500), cfsqltype = "cf_sql_varchar" },
			json = { value = trim(arguments.sceneJson), cfsqltype = "cf_sql_longvarchar" } });
		return arguments.templateId;
	}
	queryExecute("INSERT INTO SceneTemplate (BlogRef, Name, Description, SceneJson, Created) VALUES (:blogId, :name, :description, :json, :created)", {
		blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, name = { value = left(trim(arguments.name), 125), cfsqltype = "cf_sql_varchar" },
		description = { value = left(trim(arguments.description), 500), cfsqltype = "cf_sql_varchar" }, json = { value = trim(arguments.sceneJson), cfsqltype = "cf_sql_longvarchar" },
		created = { value = nowStamp, cfsqltype = "cf_sql_timestamp" } });
	return queryExecute("SELECT MAX(SceneTemplateId) AS NewId FROM SceneTemplate WHERE BlogRef = :blogId", { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } }).NewId;
}

public struct function getTemplate(required numeric templateId) output="false"
		hint="One of the owner's own ready-made scenes as stored: { templateId, name, json }, or an empty struct (11-07, for editing a reusable moving hero picture)." {
	var row = "";
	ensureTables();
	row = queryExecute("SELECT SceneTemplateId, Name, SceneJson FROM SceneTemplate WHERE SceneTemplateId = :id AND BlogRef = :blogId",
		{ id = { value = arguments.templateId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
	if (not row.recordCount or not isJSON(row.SceneJson)) { return {}; }
	return { "templateId": row.SceneTemplateId, "name": row.Name, "json": row.SceneJson };
}

public array function getHeroPictures() output="false"
		hint="The owner's reusable moving hero pictures (11-07): their own ready-made scenes marked settings.movingHeroPicture, as [{ templateId, name, json }], newest first." {
	var result = [];
	var starter = "";
	var data = "";
	for (starter in getTemplateStarters()) {
		try {
			data = deserializeJSON(starter.json);
			if (isStruct(data) and isStruct(data.settings ?: "") and (data.settings.movingHeroPicture ?: false) eq true) {
				arrayAppend(result, { "templateId": val(listLast(starter.key, "-")), "name": starter.name, "json": starter.json });
			}
		} catch (any cfcatch) {}
	}
	return result;
}

public void function deleteTemplate(required numeric templateId) output="false" hint="Removes one of the owner's own ready-made scenes from the gallery. Scenes already made from it are not touched." {
	ensureTables();
	queryExecute("DELETE FROM SceneTemplate WHERE SceneTemplateId = :id AND BlogRef = :blogId",
		{ id = { value = arguments.templateId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
}

public array function getPostIdsUsing(required string alias) output="false" hint="The posts and pages that show this scene (their header has <galaxieScene>alias</galaxieScene>), so their cached pages can be cleared after a save." {
	var ids = [];
	var rows = queryExecute("SELECT PostId FROM Post WHERE BlogRef = :blogId AND PostHeader LIKE :pattern",
		{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, pattern = { value = "%<galaxieScene>" & arguments.alias & "</galaxieScene>%", cfsqltype = "cf_sql_varchar" } });
	cfloop(query="rows") {
		arrayAppend(ids, rows.PostId);
	}
	return ids;
}

/* *****************************************************************************************************
		Writing
****************************************************************************************************** */

public numeric function saveScene(required string alias, required string sceneJson, boolean active="true" hint="An inactive scene isn't shown in posts (they show nothing, or the scene file of the same name).") output="false"
		hint="Saves a scene given in the engine's own shape (the JSON text of { name, pageColour, settings, sections: [...] }) under an alias, replacing its sections and layers. Returns the SceneId. Used by importJson now and by the Scene editor later. Takes the JSON text rather than a struct so that key case is kept exactly as written on every engine." {
	var data = "";
	var sceneId = 0;
	var existing = "";
	var section = "";
	var sectionId = 0;
	var sortOrder = 0;
	var layerOrder = 0;
	var layer = "";
	var nowStamp = now();
	if (not reFind("^[A-Za-z0-9_-]{1,80}$", arguments.alias)) {
		throw(type="GalaxieBlog.Scenes", message="A scene alias can only have letters, numbers, dashes and underscores.");
	}
	if (not isJSON(arguments.sceneJson)) {
		throw(type="GalaxieBlog.Scenes", message="The scene is not valid JSON.");
	}
	if (len(arguments.sceneJson) gt 500000) {
		throw(type="GalaxieBlog.Scenes", message="The scene is too large to save. Pictures are stored as addresses, so this usually means very long text in a section.");
	}
	data = deserializeJSON(arguments.sceneJson);
	ensureTables();
	transaction {
		existing = queryExecute("SELECT SceneId FROM Scene WHERE BlogRef = :blogId AND Alias = :alias",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, alias = { value = arguments.alias, cfsqltype = "cf_sql_varchar" } });
		if (existing.recordCount) {
			sceneId = existing.SceneId;
			queryExecute("UPDATE Scene SET Name = :name, PageColour = :colour, SettingsJson = :settings, Active = :active, Updated = :now WHERE SceneId = :sceneId",
				{ name = { value = left(data.name ?: arguments.alias, 125), cfsqltype = "cf_sql_varchar" },
				  colour = { value = left(data.pageColour ?: "", 50), cfsqltype = "cf_sql_varchar" },
				  settings = { value = jsonOf(data, "settings", "{}"), cfsqltype = "cf_sql_longvarchar" },
				  active = { value = arguments.active ? 1 : 0, cfsqltype = "cf_sql_integer" },
				  now = { value = nowStamp, cfsqltype = "cf_sql_timestamp" }, sceneId = { value = sceneId, cfsqltype = "cf_sql_integer" } });
			// The sections and layers are replaced as a whole: the editor always saves the complete scene.
			queryExecute("DELETE FROM SceneLayer WHERE SceneSectionRef IN (SELECT SceneSectionId FROM SceneSection WHERE SceneRef = :sceneId)", { sceneId = { value = sceneId, cfsqltype = "cf_sql_integer" } });
			queryExecute("DELETE FROM SceneSection WHERE SceneRef = :sceneId", { sceneId = { value = sceneId, cfsqltype = "cf_sql_integer" } });
		} else {
			queryExecute("INSERT INTO Scene (BlogRef, Name, Alias, PageColour, SettingsJson, Active, Created, Updated) VALUES (:blogId, :name, :alias, :colour, :settings, :active, :now, :now)",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, name = { value = left(data.name ?: arguments.alias, 125), cfsqltype = "cf_sql_varchar" },
				  alias = { value = arguments.alias, cfsqltype = "cf_sql_varchar" }, colour = { value = left(data.pageColour ?: "", 50), cfsqltype = "cf_sql_varchar" },
				  settings = { value = jsonOf(data, "settings", "{}"), cfsqltype = "cf_sql_longvarchar" }, active = { value = arguments.active ? 1 : 0, cfsqltype = "cf_sql_integer" },
				  now = { value = nowStamp, cfsqltype = "cf_sql_timestamp" } });
			sceneId = queryExecute("SELECT SceneId FROM Scene WHERE BlogRef = :blogId AND Alias = :alias",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, alias = { value = arguments.alias, cfsqltype = "cf_sql_varchar" } }).SceneId;
		}

		for (section in (data.sections ?: [])) {
			if (not structKeyExists(section, "kind") or not listFind(variables.kinds, section.kind)) {
				continue;
			}
			sortOrder = sortOrder + 1;
			queryExecute("INSERT INTO SceneSection (SceneRef, SortOrder, Kind, Heading, Html, DataJson) VALUES (:sceneId, :sortOrder, :kind, :heading, :html, :dataJson)",
				{ sceneId = { value = sceneId, cfsqltype = "cf_sql_integer" }, sortOrder = { value = sortOrder, cfsqltype = "cf_sql_integer" },
				  kind = { value = section.kind, cfsqltype = "cf_sql_varchar" }, heading = { value = left(section.heading ?: "", 500), cfsqltype = "cf_sql_varchar" },
				  html = { value = section.html ?: "", cfsqltype = "cf_sql_longvarchar" },
				  dataJson = { value = sectionDataJson(arguments.sceneJson, sortOrder), cfsqltype = "cf_sql_longvarchar" } });
			if (section.kind eq "layeredHero") {
				sectionId = queryExecute("SELECT SceneSectionId FROM SceneSection WHERE SceneRef = :sceneId AND SortOrder = :sortOrder",
					{ sceneId = { value = sceneId, cfsqltype = "cf_sql_integer" }, sortOrder = { value = sortOrder, cfsqltype = "cf_sql_integer" } }).SceneSectionId;
				layerOrder = 0;
				for (layer in (section.layers ?: [])) {
					layerOrder = layerOrder + 1;
					queryExecute("INSERT INTO SceneLayer (SceneSectionRef, SortOrder, Src, SrcPhone, Depth) VALUES (:sectionId, :sortOrder, :src, :srcPhone, :depth)",
						{ sectionId = { value = sectionId, cfsqltype = "cf_sql_integer" }, sortOrder = { value = layerOrder, cfsqltype = "cf_sql_integer" },
						  src = { value = left(layer.src ?: "", 500), cfsqltype = "cf_sql_varchar" }, srcPhone = { value = left(layer.srcPhone ?: "", 500), cfsqltype = "cf_sql_varchar" },
						  depth = { value = val(layer.depth ?: layerOrder * 100), cfsqltype = "cf_sql_integer" } });
				}
			}
		}
	}
	return sceneId;
}

public numeric function importJson(required string name) output="false"
		hint="Imports includes/postContent/scenes/{name}.json into the database under the same alias (how the ready-made scenes get into a blog). Returns the SceneId, or 0 when there is no such file." {
	var filePath = "";
	if (not reFind("^[A-Za-z0-9_-]{1,80}$", arguments.name)) {
		return 0;
	}
	filePath = expandPath(application.baseUrl & "/includes/postContent/scenes/" & arguments.name & ".json");
	if (not fileExists(filePath)) {
		return 0;
	}
	return saveScene(arguments.name, fileRead(filePath, "utf-8"));
}

public void function deleteScene(required numeric sceneId) output="false" {
	ensureTables();
	transaction {
		queryExecute("DELETE FROM SceneLayer WHERE SceneSectionRef IN (SELECT SceneSectionId FROM SceneSection WHERE SceneRef = :sceneId)", { sceneId = { value = arguments.sceneId, cfsqltype = "cf_sql_integer" } });
		queryExecute("DELETE FROM SceneSection WHERE SceneRef = :sceneId", { sceneId = { value = arguments.sceneId, cfsqltype = "cf_sql_integer" } });
		queryExecute("DELETE FROM Scene WHERE SceneId = :sceneId AND BlogRef = :blogId", { sceneId = { value = arguments.sceneId, cfsqltype = "cf_sql_integer" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
	}
}

public string function getPostScene(required numeric postId) output="false" hint="The alias of the scene a post shows (the <galaxieScene> directive in its header), or an empty string." {
	var header = queryExecute("SELECT PostHeader FROM Post WHERE PostId = :postId", { postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } });
	var found = header.recordCount ? reMatchNoCase("<galaxieScene>\s*[A-Za-z0-9_-]{1,80}\s*</galaxieScene>", header.PostHeader ?: "") : [];
	return arrayLen(found) ? trim(reReplaceNoCase(found[1], "</?galaxieScene>", "", "all")) : "";
}

public struct function getPostSceneStill(required numeric postId) output="false"
		hint="The scene a post shows (a moving hero or a full scene), for previews (11-04): sceneId (0 for none), name, isMovingHero, and art: its first section drawn as a still, as img tags (its layers stacked, or its photo), or an empty string for other kinds." {
	return getSceneStill(getPostScene(arguments.postId), "post-hero-" & arguments.postId);
}

public struct function getSceneStill(required string alias hint="The scene's alias, or empty for none.", string movingHeroAlias="" hint="The alias of the owner's own moving hero (post-hero-{id}, collection-hero-{id}).") output="false"
		hint="A scene for previews, by its alias (2026-12-09, from getPostSceneStill, for a Page Collection's hero too): sceneId (0 for none), name, isMovingHero, and art, as getPostSceneStill." {
	var still = { sceneId: 0, name: "", isMovingHero: false, art: "" };
	var alias = arguments.alias;
	var scene = "";
	var first = "";
	var layer = "";
	if (not len(alias)) {
		return still;
	}
	still.sceneId = getSceneIdByAlias(alias);
	if (still.sceneId eq 0) {
		return still;
	}
	scene = getScene(still.sceneId);
	still.name = scene.name ?: alias;
	still.isMovingHero = (alias eq arguments.movingHeroAlias);
	try {
		first = deserializeJSON(scene.json).sections[1];
		if ((first.kind ?: "") eq "layeredHero" and isArray(first.layers ?: "")) {
			for (layer in first.layers) {
				if (len(layer.src ?: "")) {
					still.art = still.art & '<img src="' & encodeForHtmlAttribute(replace(layer.src, "{baseUrl}", application.baseUrl, "all")) & '" alt="">';
				}
			}
		} else if ((first.kind ?: "") eq "photoHero" and len(first.image ?: "")) {
			still.art = '<img src="' & encodeForHtmlAttribute(replace(first.image, "{baseUrl}", application.baseUrl, "all")) & '" alt="">';
		}
	} catch (any cfcatch) {}
	return still;
}

public void function setPostScene(required numeric postId, required string alias) output="false"
		hint="Shows a scene on a post (or none, with an empty alias): adds, replaces or removes the <galaxieScene> directive in the post's header and leaves the rest of the header as it is. Updates the post's last-changed stamp (Post.Date, sent to search engines as dateModified), as saving the post's CSS or JavaScript does; the date visitors see (DatePosted) stays as it is. The Scene window (108) in the post editor." {
	var post = "";
	var header = "";
	var sceneAlias = trim(arguments.alias);
	if (len(sceneAlias) and not (reFind("^[A-Za-z0-9_-]{1,80}$", sceneAlias) and aliasExists(sceneAlias))) {
		throw(type="GalaxieBlog.Scenes", message="There is no scene called '#sceneAlias#'.");
	}
	transaction {
		post = entityLoad("Post", { postId = arguments.postId }, true);
		if (isNull(post)) {
			throw(type="GalaxieBlog.Scenes", message="This post no longer exists.");
		}
		header = post.getPostHeader() ?: "";
		header = trim(reReplaceNoCase(header, "\s*<galaxieScene>[^<]*</galaxieScene>", "", "all"));
		if (len(sceneAlias)) {
			header = (len(header) ? header & chr(10) : "") & "<galaxieScene>" & sceneAlias & "</galaxieScene>";
		}
		post.setPostHeader(header);
		post.setDate(application.blog.blogNow());
		entitySave(post);
	}
}

/* *****************************************************************************************************
		A post's parallax hero, from the Hero editor (2026-10-25)
****************************************************************************************************** */

/* Owner 10-25: "a shortcut for the users who just want a parallax hero image without having to go to the scene UI". The Hero
editor's Parallax hero panel picks a ready-made layered picture (or the post's own photo, with a slow zoom), a heading and where it
sits; that makes the post its own hero parallax scene, alias post-hero-{postId}, so changing it later updates the same copy and each
post keeps its own heading. The picture it came from is kept in the scene's settings (heroStarter). */

public array function getHeroParallaxStarters() output="false"
		hint="The ready-made pictures the Hero editor offers: every starter scene whose first section is a layered hero, as [{ key, name, layers: [{ src, depth }] }] with {baseUrl} left in the addresses." {
	var result = [];
	var starter = "";
	var data = "";
	var layer = "";
	var layers = [];
	for (starter in getStarters()) {
		try {
			data = deserializeJSON(starter.json);
			if (isStruct(data) and isArray(data.sections ?: "") and arrayLen(data.sections) and (data.sections[1].kind ?: "") eq "layeredHero" and isArray(data.sections[1].layers ?: "")) {
				layers = [];
				for (layer in data.sections[1].layers) {
					if (isStruct(layer) and len(layer.src ?: "")) { arrayAppend(layers, { "src": layer.src, "depth": val(layer.depth ?: 0) }); }
				}
				if (arrayLen(layers)) { arrayAppend(result, { "key": starter.key, "name": data.name ?: starter.key, "layers": layers, "shadow": data.sections[1].shadow ?: "" }); }
			}
		} catch (any cfcatch) {}
	}
	return result;
}

public struct function getPostHeroParallax(required numeric postId) output="false"
		hint="The post's parallax hero for the Hero editor: { active, starter, heading, line, align, textPosition, ending, otherScene, sceneId }. sceneId is the scene the post shows (its own or another), for the Scene editor shortcut, or 0. ending is empty for one that scrolls away, or how a held one gives way (edge, sharp, fade). otherScene is the alias of a scene the post shows that the panel didn't make (set in the Scene window), or empty." {
	return getHeroParallax(getPostScene(arguments.postId), "post-hero-" & arguments.postId);
}

public struct function getHeroParallax(required string alias hint="The scene the owner shows, or empty.", required string movingHeroAlias hint="The owner's own moving hero's alias: post-hero-{id} or collection-hero-{id}.") output="false"
		hint="getPostHeroParallax by alias (2026-12-09), for a Page Collection's moving hero too: the same struct." {
	var result = { "active": false, "starter": "", "heading": "", "line": "", "align": "center", "textPosition": "", "ending": "", "otherScene": "", "sceneId": 0,
		"color": "", "font": "", "fontSize": 0, "fontSizePhone": 0, "shadow": "", "shadowColor": "", "glowColor": "", "glowOpacity": 80, "glowSoftness": 24, "textMotion": "" };
	var alias = arguments.alias;
	var data = "";
	var section = "";
	if (not len(alias)) { return result; }
	result.sceneId = getSceneIdByAlias(alias);
	if (alias neq arguments.movingHeroAlias) {
		result.otherScene = alias;
		return result;
	}
	try {
		data = deserializeJSON(getSceneJson(alias, false));
		section = data.sections[1];
		result.active = true;
		result.starter = data.settings.heroStarter ?: "";
		result.heading = section.heading ?: "";
		result.line = trim(reReplace(section.html ?: "", "<[^>]*>", "", "all"));
		result.align = section.align ?: "center";
		result.textPosition = section.textPosition ?: "";
		// How the heading moves (11-05): slideIn, still, or words / letters (stored as headingEffect); empty rises as it scrolls.
		result.textMotion = len(section.headingEffect ?: "") ? section.headingEffect : (section.textMotion ?: "");
		result.ending = (data.settings.type ?: "") eq "heroParallax" ? "" : (data.settings.ending ?: "edge");
		// The heading's look (11-04, the Moving hero wizard): the font by name, as the Hero text window has it.
		result.font = reReplace(section.headingFont ?: "", '^"([^"]+)".*$', "\1");
		result.fontSize = val(section.headingSize ?: "");
		result.fontSizePhone = val(section.headingSizePhone ?: "");
		result.color = section.textColour ?: "";
		result.shadow = section.shadow ?: "";
		result.shadowColor = section.shadowColour ?: "";
		if (isStruct(section.glow ?: "")) {
			result.glowColor = section.glow.colour ?: "";
			result.glowOpacity = round(val(section.glow.opacity ?: 0.8) * 100);
			result.glowSoftness = val(section.glow.softness ?: 24);
		}
		// A picture made with a "glow" shadow opens as a glow in the shadow's color, as in the Hero text window.
		if (result.shadow eq "glow") {
			if (not len(result.glowColor)) { result.glowColor = len(result.shadowColor) ? result.shadowColor : "##ffffff"; }
			result.shadow = "none";
		}
	} catch (any cfcatch) {}
	return result;
}

/*
	ending: how it gives way to the post (2026-11-01, owner): empty scrolls away (a hero parallax scene); edge, sharp or fade hold it
	in place first, then it gives way as galaxieScene.js settings.ending.
	font ... glowSoftness: the heading's look (11-04, owner: the Moving hero wizard, the same choices as the Hero text window). Left out, the picture's
	own: an empty shadow keeps the ready-made picture's shadow, "none" takes it off.
*/
public string function usePostHeroParallax(
	required numeric postId,
	required string starter,
	string heading="",
	string line="",
	string align="center",
	string textPosition="",
	string ending="",
	string font="" hint="A blog font's name (the Font table), or empty for the scene's own.",
	string color="" hint="The text color, ##rrggbb; empty for the scene's own (white).",
	string fontSize="" hint="The heading's size in pixels on a computer.",
	string fontSizePhone="" hint="Its size on phones; empty for about half the computer size.",
	string shadow="" hint="none, soft or strong; empty keeps the picture's own.",
	string shadowColor="",
	string glowColor="" hint="Empty for no glow.",
	string glowOpacity="" hint="10 to 100 (percent).",
	string glowSoftness="" hint="4 to 60 (pixels).",
	string textMotion="" hint="How the heading moves (11-05, owner): empty rises and fades as the page scrolls; slideIn slides up into place first; words or letters come in one at a time (SplitText); still stays put.",
	string ownerType="post" hint="post, or pageCollection (2026-12-09): postId is then the collection's id, the alias collection-hero-{id}, and the scene goes on the collection's HeroScene."
) output="false"
		hint="Makes (or changes) the post's own parallax hero and shows it on the post: starter is a ready-made picture's key, or 'photo' for the post's own picture with a slow zoom. Returns the scene's alias." {
	var heroOwner = application.blog.heroes.getOwner(arguments.ownerType, arguments.postId);
	var alias = heroOwner.movingHeroPrefix & arguments.postId;
	var fontRows = "";
	var fontRow = "";
	var size = 0;
	var held = listFind("edge,sharp,fade", arguments.ending) gt 0;
	// The title and picture as the post page has them (the picture is in the media table, not on Post).
	var posts = application.blog.heroes.getHeroRows(heroOwner);
	var post = arrayLen(posts) ? posts[1] : {};
	var ownerTitle = "";
	var section = {};
	var source = "";
	var sourceName = "";
	var filePath = "";
	var scene = {};
	if (structIsEmpty(post)) {
		throw(type="GalaxieBlog.Scenes", message="This #heroOwner.noun# no longer exists.");
	}
	// A collection's row has no Title; its entity has.
	ownerTitle = heroOwner.type eq "pageCollection" ? application.blog.heroes.loadEntity(heroOwner).getTitle() : (post["Title"] ?: "");
	if (arguments.starter eq "photo") {
		// The post's picture (Hero.cfc, 2026-11-06; a video passed the old test and became the "photo").
		section = { "kind": "photoHero", "image": application.blog.getHeroes().getHero(post).heroPictureUrl, "zoom": 1.15 };
		if (not len(section.image)) {
			throw(type="GalaxieBlog.Scenes", message="This #heroOwner.noun# has no picture yet. Add one above, or choose one of the ready-made pictures.");
		}
		sourceName = "Photo hero";
	} else {
		if (not reFind("^[A-Za-z0-9_-]{1,80}$", arguments.starter)) {
			throw(type="GalaxieBlog.Scenes", message="Please choose a picture.");
		}
		/* Any picture the Moving hero window offers (getHeroParallaxStarters): the ready-made files and the owner's own ready-made
		scenes and moving hero pictures ("template-{id}"). It read only the files, so the owner's own failed (11-07). */
		source = "";
		for (local.thisStarter in getStarters()) {
			if (local.thisStarter.key eq arguments.starter) { source = deserializeJSON(local.thisStarter.json); break; }
		}
		if (not isStruct(source)) {
			throw(type="GalaxieBlog.Scenes", message="That picture isn't on this blog.");
		}
		if (not (isArray(source.sections ?: "") and arrayLen(source.sections) and (source.sections[1].kind ?: "") eq "layeredHero")) {
			throw(type="GalaxieBlog.Scenes", message="That picture can't be used as a moving hero.");
		}
		section = { "kind": "layeredHero", "layers": source.sections[1].layers };
		if (len(source.sections[1].shadow ?: "")) { section["shadow"] = source.sections[1].shadow; }
		// Held, the layers rise off and show the color the picture was made to fade into.
		if (held and len(source.sections[1].fadeColour ?: "")) { section["fadeColour"] = source.sections[1].fadeColour; }
		sourceName = source.name ?: arguments.starter;
	}
	section["heading"] = left(trim(arguments.heading), 300);
	if (len(trim(arguments.line))) { section["html"] = "<p>" & encodeForHtml(left(trim(arguments.line), 300)) & "</p>"; }
	section["align"] = listFind("left,center,right", arguments.align) ? arguments.align : "center";
	if (arguments.textPosition eq "bottom") { section["textPosition"] = "bottom"; }
	if (listFind("slideIn,slideInStay,slideInOut,still", arguments.textMotion)) {
		section["textMotion"] = arguments.textMotion;
	} else if (listFind("words,letters", arguments.textMotion)) {
		section["headingEffect"] = arguments.textMotion;
	}
	/* The heading's look. getFont matches a name with LIKE, so only an exact match counts; headingFontId makes the scene load the
	font's file wherever it shows (getFontFaceCss). */
	if (len(trim(arguments.font))) {
		fontRows = application.blog.themes.getFont(font = trim(arguments.font));
		for (fontRow in fontRows) {
			if (fontRow["Font"] eq trim(arguments.font)) {
				section["headingFont"] = '"' & replace(fontRow["Font"], '"', '', 'all') & '", sans-serif';
				section["headingFontId"] = fontRow["FontId"];
				break;
			}
		}
	}
	size = val(arguments.fontSize);
	if (size gte 16 and size lte 120) {
		section["headingSize"] = size & "px";
		section["headingSizePhone"] = (val(arguments.fontSizePhone) gte 14 and val(arguments.fontSizePhone) lte 80 ? val(arguments.fontSizePhone) : max(18, round(size * 0.55))) & "px";
	}
	if (reFind("^##[0-9A-Fa-f]{6}$", arguments.color)) { section["textColour"] = arguments.color; }
	if (arguments.shadow eq "none") {
		structDelete(section, "shadow");
	} else if (listFind("soft,strong", arguments.shadow)) {
		section["shadow"] = arguments.shadow;
	}
	if (structKeyExists(section, "shadow") and reFind("^##[0-9A-Fa-f]{6}$", arguments.shadowColor)) {
		section["shadowColour"] = arguments.shadowColor;
	}
	if (reFind("^##[0-9A-Fa-f]{6}$", arguments.glowColor)) {
		section["glow"] = {
			"colour": arguments.glowColor,
			"opacity": val(arguments.glowOpacity) ? min(100, max(10, val(arguments.glowOpacity))) / 100 : 0.8,
			"softness": val(arguments.glowSoftness) ? min(60, max(4, val(arguments.glowSoftness))) : 24
		};
	}
	scene = {
		"name": left(sourceName & " (" & ownerTitle & ")", 120),
		"pageColour": "auto",
		"settings": { "type": "heroParallax", "scrub": true, "heroStarter": arguments.starter },
		"sections": [ section ]
	};
	if (held) {
		scene.settings = { "scrub": true, "heroStarter": arguments.starter, "pinLength": "150%", "ending": arguments.ending };
		if (isStruct(source) and len(source.pageColour ?: "") and source.pageColour neq "auto") { scene.pageColour = source.pageColour; }
	}
	saveScene(alias, serializeJSON(scene));
	application.blog.heroes.setOwnerScene(heroOwner, alias);
	return alias;
}

public string function getFontFaceCss(required string sceneJson) output="false"
		hint="The @font-face rules for the blog fonts a scene uses (its sections' headingFontId and textFontId), so a scene's fonts load wherever it is shown. Web-safe fonts need none." {
	var ids = {};
	var m = "";
	var font = "";
	var css = "";
	var ext = application.serverSupportsWoff2 ? "woff2" : "woff";
	var found = reMatch('"(heading|text)FontId"\s*:\s*"?[0-9]+', arguments.sceneJson);
	// Fonts named without an id (the ready-made scenes name their fonts, as ids differ from blog to blog): "headingFont": "\"Eagle Lake\", serif".
	var named = reMatch('"(heading|text)Font"\s*:\s*"\\"[^"\\]+\\"', arguments.sceneJson);
	var fontName = "";
	var candidate = "";
	for (m in found) {
		ids[reReplace(m, "[^0-9]", "", "all")] = true;
	}
	for (m in named) {
		fontName = reReplace(m, '^.*:\s*"\\"([^"\\]+)\\"$', "\1");
		// getFont matches a name with LIKE, so only an exact match counts.
		for (candidate in application.blog.themes.getFont(font = fontName)) {
			if (candidate["Font"] eq fontName) { ids[candidate["FontId"]] = true; }
		}
	}
	cfloop(collection=ids, item="m") {
		font = application.blog.themes.getFont(fontId = m);
		// getFont's rows are case-sensitive maps on Adobe ColdFusion (HQL "new Map"), so the keys are written exactly.
		if (arrayLen(font) and len(font[1]["FileName"] ?: "") and not (isBoolean(font[1]["WebSafeFont"] ?: "") and font[1]["WebSafeFont"])) {
			// The same family name as the public pages' own @font-face rules (includes/templates/font.cfm).
			css = css & '@font-face{font-family:"' & replace(font[1]["Font"], '"', '', 'all') & '";src:url(' & application.baseUrl & '/assets/fonts/' & font[1]["FileName"] & '.' & ext & ') format("' & ext & '");font-display:swap;}';
		}
	}
	return css;
}

public struct function saveUploadedImage(required string fileField) output="false"
		hint="Saves a picture uploaded from the Scene editor to enclosures/scenes/ under a new name, plus a smaller copy for phones when it is wide. Returns { location, phoneLocation } with {baseUrl} in front, as scenes store them." {
	var folder = expandPath(application.baseUrl & "/assets/enclosures/scenes/");
	var tempFolder = getTempDirectory();
	var uploaded = "";
	var ext = "";
	var baseName = "";
	var img = "";
	var result = { location: "", phoneLocation: "" };
	if (not directoryExists(folder)) {
		cfdirectory(action="create", directory=folder);
	}
	cffile(action="upload", fileField=arguments.fileField, destination=tempFolder, accept="image/jpeg,image/pjpeg,image/png,image/webp,image/gif", nameConflict="makeUnique", result="uploaded");
	ext = lCase(uploaded.serverFileExt);
	// The saved name keeps the picture's own name (made safe), so the layer builder can show "sky", "mountains"...
	baseName = left(reReplace(reReplace(lCase(uploaded.clientFileName), "[^a-z0-9]+", "-", "all"), "^-+|-+$", "", "all"), 40);
	baseName = (len(baseName) ? baseName : "scene") & "-" & lCase(left(hash(createUUID() & rand("SHA1PRNG")), 8));
	try {
		// Only pictures, checked by extension and by reading the file as an image.
		if (not listFind("jpg,jpeg,png,webp,gif", ext) or uploaded.fileSize gt 15 * 1024 * 1024 or not isImageFile(uploaded.serverDirectory & "/" & uploaded.serverFile)) {
			throw(type="GalaxieBlog.Scenes", message="Pick a JPG, PNG, WebP or GIF picture under 15 MB.");
		}
		cffile(action="move", source="#uploaded.serverDirectory#/#uploaded.serverFile#", destination="#folder##baseName#.#ext#");
		result.location = "{baseUrl}/assets/enclosures/scenes/" & baseName & "." & ext;
		// A copy 800 pixels wide for phones, when the picture is wider than that (not for GIFs, which may be animated).
		if (ext neq "gif" and (ext neq "webp" or application.imageEngineSupportsWebP)) {
			try {
				img = imageRead(folder & baseName & "." & ext);
				if (img.width gt 1000) {
					imageResize(img, 800, "", "highestQuality");
					imageWrite(img, folder & baseName & "-phone." & ext, 0.85, true);
					result.phoneLocation = "{baseUrl}/assets/enclosures/scenes/" & baseName & "-phone." & ext;
				}
			} catch (any cfcatch) {
				// No phone copy; the full picture is used on phones too.
			}
		}
	} catch (any cfcatch) {
		if (fileExists(uploaded.serverDirectory & "/" & uploaded.serverFile)) {
			cffile(action="delete", file="#uploaded.serverDirectory#/#uploaded.serverFile#");
		}
		rethrow;
	}
	return result;
}

/* *****************************************************************************************************
		Helpers
****************************************************************************************************** */

/* The JSON text of everything in section number {position} except kind, heading, html and layers, cut straight out of the
original text with Java's JSON-free approach below would be fragile, so it is rebuilt key by key from the parsed struct - but the
key NAMES are taken from the original text, so their case survives on Adobe ColdFusion. */
private string function sectionDataJson(required string sceneJson, required numeric position) output="false" {
	var data = deserializeJSON(arguments.sceneJson);
	var section = "";
	var parts = [];
	var key = "";
	var originalKeys = keysAsWritten(arguments.sceneJson);
	var count = 0;
	var s = "";
	for (s in data.sections) {
		if (structKeyExists(s, "kind") and listFind(variables.kinds, s.kind)) {
			count = count + 1;
			if (count eq arguments.position) { section = s; break; }
		}
	}
	if (not isStruct(section)) { return "{}"; }
	cfloop(collection=section, item="key") {
		if (not listFindNoCase("kind,heading,html,layers", key)) {
			arrayAppend(parts, serializeJSON(structKeyExists(originalKeys, lCase(key)) ? originalKeys[lCase(key)] : key) & ":" & jsonValue(section[key], originalKeys));
		}
	}
	return "{" & arrayToList(parts, ",") & "}";
}

// A value as JSON, keeping nested key names as they were written.
private string function jsonValue(required any value, required struct originalKeys) output="false" {
	var parts = [];
	var key = "";
	var item = "";
	if (isStruct(arguments.value)) {
		cfloop(collection=arguments.value, item="key") {
			arrayAppend(parts, serializeJSON(structKeyExists(arguments.originalKeys, lCase(key)) ? arguments.originalKeys[lCase(key)] : key) & ":" & jsonValue(arguments.value[key], arguments.originalKeys));
		}
		return "{" & arrayToList(parts, ",") & "}";
	} else if (isArray(arguments.value)) {
		for (item in arguments.value) {
			arrayAppend(parts, jsonValue(item, arguments.originalKeys));
		}
		return "[" & arrayToList(parts, ",") & "]";
	} else if (isBoolean(arguments.value) and not isNumeric(arguments.value)) {
		return arguments.value ? "true" : "false";
	} else if (isNumeric(arguments.value) and reFind("^-?[0-9]+(\.[0-9]+)?$", arguments.value)) {
		return arguments.value;
	} else {
		return serializeJSON(toString(arguments.value));
	}
}

// Every key name in a JSON text, as written, keyed by its lower case: { "pagecolour": "pageColour", ... }.
private struct function keysAsWritten(required string json) output="false" {
	var found = {};
	var matches = reMatch('"([A-Za-z_][A-Za-z0-9_]*)"\s*:', arguments.json);
	var m = "";
	var name = "";
	for (m in matches) {
		name = reReplace(m, '^"([^"]+)".*$', "\1");
		found[lCase(name)] = name;
	}
	return found;
}

/**
 * @default.type string
 */
private string function jsonOf(required struct data, required string key, required default) output="false" {
	return structKeyExists(arguments.data, arguments.key) ? jsonValue(arguments.data[arguments.key], {}) : arguments.default;
}

private numeric function blogId() output="false" {
	return application.BlogDbObj.getBlogId();
}

private void function ensureTables() output="false" hint="Creates the three tables the first time they are needed, once per application start." {
	var updater = "";
	if (structKeyExists(variables, "tablesReady")) {
		return;
	}
	lock name="galaxieSceneTables_#application.applicationName#" type="exclusive" timeout="30" {
		if (not structKeyExists(variables, "tablesReady")) {
			updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
			// createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see People.cfc ensureTable).
			if (not len(application.databaseType ?: "")) {
				application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
			}
			updater.createTableIfMissing("Scene", {
				sqlServer: "CREATE TABLE Scene (SceneId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Name NVARCHAR(125) NOT NULL, Alias NVARCHAR(80) NOT NULL, PageColour NVARCHAR(50) NULL, SettingsJson NVARCHAR(MAX) NULL, Active BIT NOT NULL DEFAULT 1, Created DATETIME NOT NULL, Updated DATETIME NOT NULL)",
				mySql: "CREATE TABLE Scene (SceneId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Name VARCHAR(125) NOT NULL, Alias VARCHAR(80) NOT NULL, PageColour VARCHAR(50) NULL, SettingsJson LONGTEXT NULL, Active TINYINT(1) NOT NULL DEFAULT 1, Created DATETIME NOT NULL, Updated DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE Scene (SceneId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Name VARCHAR(125) NOT NULL, Alias VARCHAR(80) NOT NULL, PageColour VARCHAR(50) NULL, SettingsJson TEXT NULL, Active SMALLINT NOT NULL DEFAULT 1, Created TIMESTAMP NOT NULL, Updated TIMESTAMP NOT NULL)"
			});
			updater.createTableIfMissing("SceneSection", {
				sqlServer: "CREATE TABLE SceneSection (SceneSectionId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, SceneRef INT NOT NULL, SortOrder INT NOT NULL, Kind NVARCHAR(30) NOT NULL, Heading NVARCHAR(500) NULL, Html NVARCHAR(MAX) NULL, DataJson NVARCHAR(MAX) NULL)",
				mySql: "CREATE TABLE SceneSection (SceneSectionId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, SceneRef INT NOT NULL, SortOrder INT NOT NULL, Kind VARCHAR(30) NOT NULL, Heading VARCHAR(500) NULL, Html LONGTEXT NULL, DataJson LONGTEXT NULL) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE SceneSection (SceneSectionId SERIAL PRIMARY KEY, SceneRef INT NOT NULL, SortOrder INT NOT NULL, Kind VARCHAR(30) NOT NULL, Heading VARCHAR(500) NULL, Html TEXT NULL, DataJson TEXT NULL)"
			});
			updater.createTableIfMissing("SceneLayer", {
				sqlServer: "CREATE TABLE SceneLayer (SceneLayerId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, SceneSectionRef INT NOT NULL, SortOrder INT NOT NULL, Src NVARCHAR(500) NOT NULL, SrcPhone NVARCHAR(500) NULL, Depth INT NOT NULL)",
				mySql: "CREATE TABLE SceneLayer (SceneLayerId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, SceneSectionRef INT NOT NULL, SortOrder INT NOT NULL, Src VARCHAR(500) NOT NULL, SrcPhone VARCHAR(500) NULL, Depth INT NOT NULL) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE SceneLayer (SceneLayerId SERIAL PRIMARY KEY, SceneSectionRef INT NOT NULL, SortOrder INT NOT NULL, Src VARCHAR(500) NOT NULL, SrcPhone VARCHAR(500) NULL, Depth INT NOT NULL)"
			});
			// Scene settings (2026-10-19): blog-wide choices, such as where the animation library is loaded from.
			updater.createTableIfMissing("SceneSetting", {
				sqlServer: "CREATE TABLE SceneSetting (SceneSettingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, SettingName NVARCHAR(80) NOT NULL, SettingValue NVARCHAR(500) NULL)",
				mySql: "CREATE TABLE SceneSetting (SceneSettingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, SettingName VARCHAR(80) NOT NULL, SettingValue VARCHAR(500) NULL) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE SceneSetting (SceneSettingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, SettingName VARCHAR(80) NOT NULL, SettingValue VARCHAR(500) NULL)"
			});
			// The owner's own ready-made scenes (2026-10-19): kept in the database, so a blog update never touches them.
			updater.createTableIfMissing("SceneTemplate", {
				sqlServer: "CREATE TABLE SceneTemplate (SceneTemplateId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Name NVARCHAR(125) NOT NULL, Description NVARCHAR(500) NULL, SceneJson NVARCHAR(MAX) NOT NULL, Created DATETIME NOT NULL)",
				mySql: "CREATE TABLE SceneTemplate (SceneTemplateId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Name VARCHAR(125) NOT NULL, Description VARCHAR(500) NULL, SceneJson LONGTEXT NOT NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE SceneTemplate (SceneTemplateId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Name VARCHAR(125) NOT NULL, Description VARCHAR(500) NULL, SceneJson TEXT NOT NULL, Created TIMESTAMP NOT NULL)"
			});
			variables.tablesReady = true;
		}
	}
}

/* *****************************************************************************************************
		A scene's fonts from a theme (2026-10-21, owner): its large headings in that theme's Text font and its text in the
		theme's Menu font, wherever the scene is shown. The theme is the one picked in Scene settings (settings.fontTheme), or else the theme
		with the scene's name (the Delicate Arch scene and the Delicate Arch theme). With neither, the scene keeps the page's
		own theme fonts (blogContentCss.cfm). A font picked for a section still wins (galaxieScene.js applyLook).
****************************************************************************************************** */

public struct function getFontTheme(required string sceneJson) output="false" hint="The theme a scene takes its fonts from: { alias, name, headerFont, headerType, bodyFont, bodyType }, or an empty struct." {
	var parsed = isJSON(arguments.sceneJson) ? deserializeJSON(arguments.sceneJson) : {};
	var wanted = isStruct(parsed) and isStruct(parsed.settings ?: "") ? toString(parsed.settings.fontTheme ?: "") : "";
	var sceneName = isStruct(parsed) ? lCase(reReplace(toString(parsed.name ?: ""), "[^A-Za-z0-9]", "", "all")) : "";
	var theme = "";
	for (theme in getThemeFonts()) {
		if (len(wanted) and theme.alias eq wanted) { return theme; }
	}
	if (len(sceneName)) {
		for (theme in getThemeFonts()) {
			if (lCase(reReplace(theme.name, "[^A-Za-z0-9]", "", "all")) eq sceneName or lCase(reReplace(theme.alias, "[^A-Za-z0-9]", "", "all")) eq sceneName) { return theme; }
		}
	}
	return {};
}

public array function getThemeFonts() output="false" hint="Every theme's name and the fonts a scene takes from it, kept for five minutes: headerFont (for headings) is the theme's Text font, bodyFont (for text) its Menu font." {
	var list = [];
	var cards = "";
	var t = "";
	if (structKeyExists(variables, "themeFontsCache") and dateDiff("s", variables.themeFontsCache.made, now()) lt 300) {
		return variables.themeFontsCache.list;
	}
	try {
		cards = application.blog.getThemeEditor().getThemeCards(false);
		for (t in cards.themes) {
			arrayAppend(list, { "alias": toString(t.ThemeAlias ?: ""), "name": toString(t.ThemeName ?: ""),
				"headerFont": toString(t.Font ?: ""), "headerType": toString(t.FontType ?: ""),
				"bodyFont": toString(t.MenuFont ?: ""), "bodyType": toString(t.MenuFontType ?: "") });
		}
	} catch (any cfcatch) {}
	variables.themeFontsCache = { made: now(), list: list };
	return list;
}

public string function getFontThemeStyle(required string sceneJson, required string selector hint="The scene's container, eg. ##galaxieScene12.") output="false" hint="The style for one scene on the page: its theme's two fonts as the variables galaxieScene.js reads, on the scene's own container, with their @font-face rules. Empty when the scene has no font theme." {
	var theme = getFontTheme(arguments.sceneJson);
	var renderer = "";
	var vars = "";
	var faces = "";
	if (structIsEmpty(theme)) { return ""; }
	renderer = createObject("component", application.rendererComponentPath);
	if (len(theme.bodyFont)) {
		vars = vars & "--galaxieSceneTextFont:'" & theme.bodyFont & "'" & (len(theme.bodyType) ? ", " & theme.bodyType : "") & ";";
		faces = faces & renderer.getOverlayFontFaceStyle(theme.bodyFont);
	}
	if (len(theme.headerFont)) {
		vars = vars & "--galaxieSceneHeadingFont:'" & theme.headerFont & "'" & (len(theme.headerType) ? ", " & theme.headerType : "") & ";";
		if (theme.headerFont neq theme.bodyFont) { faces = faces & renderer.getOverlayFontFaceStyle(theme.headerFont); }
	}
	return faces & (len(vars) ? "<style>" & arguments.selector & "{" & vars & "}</style>" : "");
}

}
