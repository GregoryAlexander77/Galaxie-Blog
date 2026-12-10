/*
	Plugins (2026-11-23, public API design step 4; docs/api-public-design-2026-11-22.md, plugins/README.md for plugin writers).

	A plugin is a folder plugins/<name>/ with:
		plugin.json   { "name", "title", "version", "author", "description", "homepage", "requires": "5.1" }, and optionally (2026-12-10,
		              for the Plugins window's details): "summary" (one line for the list), and "does", "doesNot" and "sends"
		              (lists of short lines: what it does, what it doesn't do, and what it sends to other sites). A plugin.json
		              without them still works: the list shows the description's first sentence.
		Plugin.cfc    the plugin itself (see plugins/README.md and the example in plugins/example/)
		admin.cfm     optional: its settings page, opened from the Plugins window (window 134) in window 135
		assets/       optional: its pictures, scripts and styles, which the web may read (nothing else in plugins/ is: see
		              Application.cfc stopPluginCode)

	A plugin is off until the blog's owner turns it on in the Plugins window (or an administrator, when the owner allows it).
	Turned on, it is made once per start of the blog (ensureLoaded, called on every request but cheap after the first) and its
	onLoad(plugin) is called with a PluginContext: the plugin listens to the blog's events, keeps its settings and writes its log
	through it. A plugin that fails to load is turned off and the administrators get a notice; the blog goes on.

	Trust: a plugin runs with all the blog's rights (CFML has no sandbox for one folder). That is said plainly before one is turned
	on, and only someone who can put files on the server can add one.

	Turning one on or off clears the blog's listeners (Hooks.cfc clear), and the next request adds them all again: the webhooks,
	the API's change log and every plugin that is on. Reached as application.blog.plugins.
*/
component displayName="Plugins" output="false" hint="Plugins (2026-11-23): finds them in plugins/, turns them on and off, loads the ones that are on. Reached as application.blog.plugins." {

	variables.namePattern = "^[A-Za-z][A-Za-z0-9_-]{0,49}$";
	// Settings of Galaxie's own about plugins are kept under this name (a plugin's folder name can't start with an underscore).
	variables.ownSettings = "_galaxie";

	public any function init() output="false" {
		return this;
	}

	// ********************************************************************************************
	//	Loading
	// ********************************************************************************************

	/**
	 * @hint Loads every plugin that is on, once per start of the blog (or after one is turned on or off). Never throws.
	 */
	public void function ensureLoaded(required any hooks) output="false" {
		var row = "";
		if (structKeyExists(application, "galaxiePluginsLoaded")) {
			return;
		}
		lock name="galaxiePluginsLoad_#application.applicationName#" type="exclusive" timeout="20" {
			if (structKeyExists(application, "galaxiePluginsLoaded")) {
				return;
			}
			application.galaxiePlugins = {};
			try {
				for (row in ormExecuteQuery("FROM Plugin WHERE BlogRef = :blogId AND Enabled = :yes ORDER BY Name", { blogId: javaCast("int", blogId()), yes: true })) {
					loadOne(row.getName(), arguments.hooks);
				}
			} catch (any loadError) {
				// No Plugin table yet (the update hasn't run): no plugins.
			}
			application.galaxiePluginsLoaded = now();
		}
	}

	private void function loadOne(required string name, required any hooks) output="false" {
		var instance = "";
		var context = "";
		var problem = checkFolder(arguments.name);
		try {
			if (len(problem)) {
				throw(message=problem);
			}
			instance = createObject("component", componentPath(arguments.name));
			context = newContext(arguments.name, arguments.hooks);
			if (structKeyExists(instance, "onLoad")) {
				instance.onLoad(context);
			}
			application.galaxiePlugins[arguments.name] = { instance: instance, context: context, loaded: now() };
		} catch (any pluginError) {
			structDelete(application.galaxiePlugins, arguments.name);
			turnOffAfterError(arguments.name, pluginError.message & (len(pluginError.detail ?: "") ? " " & pluginError.detail : ""));
		}
	}

	/**
	 * @hint The loaded plugin (its Plugin.cfc instance), or an empty string when it isn't on or didn't load.
	 */
	public any function getLoaded(required string name) output="false" {
		if (structKeyExists(application, "galaxiePlugins") and structKeyExists(application.galaxiePlugins, arguments.name)) {
			return application.galaxiePlugins[arguments.name].instance;
		}
		return "";
	}

	public any function getContext(required string name) output="false" hint="The PluginContext of a loaded plugin, or an empty string." {
		if (structKeyExists(application, "galaxiePlugins") and structKeyExists(application.galaxiePlugins, arguments.name)) {
			return application.galaxiePlugins[arguments.name].context;
		}
		return "";
	}

	// ********************************************************************************************
	//	The Plugins window (through api/Plugins.cfc)
	// ********************************************************************************************

	/**
	 * @hint Every plugin in the plugins folder, with what its plugin.json says and whether it is on.
	 */
	public array function getPlugins() output="false" {
		var out = [];
		var folder = "";
		var info = {};
		var rows = {};
		var row = "";
		try {
			for (row in ormExecuteQuery("FROM Plugin WHERE BlogRef = :blogId", { blogId: javaCast("int", blogId()) })) {
				rows[lCase(row.getName())] = row;
			}
		} catch (any tableError) {}
		for (folder in folderNames()) {
			info = readManifest(folder);
			row = rows[lCase(folder)] ?: "";
			info["enabled"] = javaCast("boolean", isObject(row) and row.getEnabled());
			info["loaded"] = javaCast("boolean", isObject(getLoaded(folder)));
			info["lastError"] = isObject(row) ? toString(row.getLastError() ?: "") : "";
			info["lastErrorAt"] = isObject(row) and not isNull(row.getLastErrorAt()) ? dateTimeFormat(row.getLastErrorAt(), "yyyy-mm-dd HH:nn") : "";
			info["enabledAt"] = isObject(row) and not isNull(row.getEnabledAt()) ? dateTimeFormat(row.getEnabledAt(), "yyyy-mm-dd HH:nn") : "";
			info["enabledBy"] = isObject(row) ? toString(row.getEnabledBy() ?: "") : "";
			arrayAppend(out, info);
		}
		return out;
	}

	/**
	 * @hint Turns a plugin on: loads it now to be sure it works, calls its onEnable, and saves it as on. Returns { success, message }.
	 */
	public struct function enable(required string name, string byUser = "") output="false" {
		var result = { "success": false, "message": "" };
		var problem = checkFolder(arguments.name);
		var instance = "";
		var context = "";
		var row = "";
		// The same checks the list shows (a plugin.json that can't be read, a newer Galaxie needed).
		if (not len(problem)) {
			problem = readManifest(arguments.name).problem;
		}
		if (len(problem)) {
			result.message = problem;
			return result;
		}
		try {
			instance = createObject("component", componentPath(arguments.name));
			context = newContext(arguments.name, application.blog.hooks);
			if (structKeyExists(instance, "onEnable")) {
				instance.onEnable(context);
			}
		} catch (any pluginError) {
			result.message = "The plugin couldn't start: " & pluginError.message;
			saveRow(arguments.name, false, arguments.byUser, result.message);
			return result;
		}
		saveRow(arguments.name, true, arguments.byUser, "");
		reloadAll();
		result.success = true;
		return result;
	}

	/**
	 * @hint Turns a plugin off: calls its onDisable, and saves it as off. Its settings are kept.
	 */
	public struct function disable(required string name, string byUser = "") output="false" {
		var instance = getLoaded(arguments.name);
		if (isObject(instance) and structKeyExists(instance, "onDisable")) {
			try {
				instance.onDisable(getContext(arguments.name));
			} catch (any pluginError) {}
		}
		saveRow(arguments.name, false, arguments.byUser, "");
		reloadAll();
		return { "success": true, "message": "" };
	}

	/**
	 * @hint Whether the signed-in user may turn plugins on and off: the blog's owner, or someone whose role has the Manage plugins
	 * capability (2026-12-10: it was an owner's checkbox, "Let administrators turn plugins on and off too"). The role is read
	 * again here, so a change in Roles counts at once.
	 */
	public boolean function canManage() output="false" {
		var owner = [];
		if (not structKeyExists(session, "userName") or not application.Udf.isLoggedIn()) {
			return false;
		}
		ensureManageCapability();
		try {
			owner = application.blog.users.getBlogOwner();
			if (arrayLen(owner) and compareNoCase(owner[1]["UserName"] ?: "", session.userName) eq 0) {
				return true;
			}
		} catch (any ownerError) {}
		try {
			return len(session.roles ?: "") and listFindNoCase(application.blog.users.getCapabilitiesByRole(session.roles, "capabilityList"), "ManagePlugins") gt 0;
		} catch (any roleError) {
			return false;
		}
	}

	public boolean function isOwner() output="false" hint="Whether the signed-in user is the blog's owner." {
		var owner = [];
		try {
			owner = application.blog.users.getBlogOwner();
			return structKeyExists(session, "userName") and arrayLen(owner) and compareNoCase(owner[1]["UserName"] ?: "", session.userName) eq 0;
		} catch (any ownerError) {
			return false;
		}
	}

	/**
	 * @hint Makes the Manage plugins capability (ManagePlugins) when the blog doesn't have it yet (2026-12-10). It takes the place of
	 * the owner's old checkbox: when the owner had let administrators turn plugins on and off, the Administrator role gets the
	 * capability. canManage() and the Roles window call it. It is called when the windows need it, not as the blog starts: on Lucee
	 * the first request after a restart lost what it saved. It stops checking once it finds the capability there and the old
	 * setting carried over. Never throws.
	 */
	public void function ensureManageCapability() output="false" {
		var capability = "";
		var admins = [];
		var oldSetting = "";
		if (structKeyExists(application, "galaxiePluginsCapabilityChecked")) {
			return;
		}
		try {
			capability = ormExecuteQuery("FROM Capability WHERE CapabilityName = :name", { name: "ManagePlugins" });
			oldSetting = getSetting(variables.ownSettings, "administratorsMayManage", "0");
			if (arrayLen(capability) and oldSetting neq "1") {
				application.galaxiePluginsCapabilityChecked = now();
				return;
			}
			if (not arrayLen(capability)) {
				transaction {
					capability = entityNew("Capability");
					capability.setCapabilityUuid(createUUID());
					capability.setCapabilityName("ManagePlugins");
					capability.setCapabilityUiLabel("Manage Plugins");
					capability.setCapabilityDescription("May turn plugins on and off and change their settings. Plugins can do anything the blog can.");
					capability.setDate(now());
					entitySave(capability);
				}
			} else {
				capability = capability[1];
			}
			if (oldSetting eq "1") {
				admins = ormExecuteQuery("FROM Role WHERE BlogRef.BlogId = :blogId AND RoleName = :name", { blogId: javaCast("int", blogId()), name: "Administrator" });
				if (arrayLen(admins) and not arrayLen(ormExecuteQuery("FROM RoleCapability WHERE RoleRef = :role AND CapabilityRef = :capability", { role: admins[1], capability: capability }))) {
					queryExecute("INSERT INTO RoleCapability (BlogRef, RoleRef, CapabilityRef, Date) VALUES (:blogId, :roleId, :capId, :now)", {
						blogId: { value: blogId(), cfsqltype: "cf_sql_integer" }, roleId: { value: admins[1].getRoleId(), cfsqltype: "cf_sql_integer" },
						capId: { value: capability.getCapabilityId(), cfsqltype: "cf_sql_integer" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } });
				}
				// Carried over: the old setting isn't read again.
				setSetting(variables.ownSettings, "administratorsMayManage", "moved");
			}
		} catch (any capabilityError) {
			cflog(file="galaxiePlugins", type="error", text="The Manage plugins capability couldn't be made: #capabilityError.message#");
		}
	}

	// ********************************************************************************************
	//	Settings (a plugin reaches these through its PluginContext)
	// ********************************************************************************************

	public string function getSetting(required string pluginName, required string name, string defaultValue = "") output="false" {
		var rows = [];
		try {
			rows = ormExecuteQuery("SELECT SettingValue FROM PluginSetting WHERE BlogRef = :blogId AND PluginName = :plugin AND SettingName = :name",
				{ blogId: javaCast("int", blogId()), plugin: arguments.pluginName, name: arguments.name });
		} catch (any readError) {
			return arguments.defaultValue;
		}
		return arrayLen(rows) and arrayIsDefined(rows, 1) ? toString(rows[1]) : arguments.defaultValue; // 2026-12-07: isNull(rows[1]) throws on Adobe CF for a null element
	}

	public void function setSetting(required string pluginName, required string name, required string value) output="false" {
		var rows = ormExecuteQuery("FROM PluginSetting WHERE BlogRef = :blogId AND PluginName = :plugin AND SettingName = :name",
			{ blogId: javaCast("int", blogId()), plugin: arguments.pluginName, name: left(arguments.name, 100) });
		var row = arrayLen(rows) ? rows[1] : entityNew("PluginSetting");
		if (not arrayLen(rows)) {
			row.setBlogRef(javaCast("int", blogId()));
			row.setPluginName(left(arguments.pluginName, 100));
			row.setSettingName(left(arguments.name, 100));
		}
		row.setSettingValue(left(arguments.value, 4000));
		transaction {
			entitySave(row);
		}
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	public string function folderPath() output="false" hint="The plugins folder on disk, with a slash at the end." {
		var root = replace(application.rootDirectoryPath ?: expandPath("/"), "\", "/", "all");
		return (right(root, 1) eq "/" ? root : root & "/") & "plugins/";
	}

	public boolean function isPluginName(required string name) output="false" {
		return reFind(variables.namePattern, arguments.name) gt 0;
	}

	public boolean function hasAdminPage(required string name) output="false" {
		return isPluginName(arguments.name) and fileExists(folderPath() & arguments.name & "/admin.cfm");
	}

	public boolean function isEnabled(required string name) output="false" {
		var rows = [];
		try {
			rows = ormExecuteQuery("SELECT Enabled FROM Plugin WHERE BlogRef = :blogId AND Name = :name", { blogId: javaCast("int", blogId()), name: arguments.name });
		} catch (any readError) {}
		return arrayLen(rows) and isBoolean(rows[1]) and rows[1];
	}

	private array function folderNames() output="false" {
		var out = [];
		var found = "";
		var item = "";
		if (not directoryExists(folderPath())) {
			return out;
		}
		found = directoryList(folderPath(), false, "query", "", "name asc", "dir");
		for (item in found) {
			if (isPluginName(item.name) and fileExists(folderPath() & item.name & "/plugin.json")) {
				arrayAppend(out, item.name);
			}
		}
		return out;
	}

	private struct function readManifest(required string name) output="false" {
		var info = { "name": arguments.name, "title": arguments.name, "version": "", "author": "", "description": "", "summary": "", "homepage": "", "requires": "", "does": [], "doesNot": [], "sends": [], "problem": "", "hasAdminPage": javaCast("boolean", hasAdminPage(arguments.name)) };
		var json = {};
		var key = "";
		var line = "";
		try {
			json = deserializeJSON(fileRead(folderPath() & arguments.name & "/plugin.json", "utf-8"));
			for (key in ["title", "version", "author", "description", "summary", "homepage", "requires"]) {
				if (structKeyExists(json, key) and isSimpleValue(json[key])) {
					info[key] = left(trim(json[key]), key eq "description" ? 1000 : 200);
				}
			}
			// The details lists (2026-12-10): plain text, at most 12 short lines each; anything else in them is left out.
			for (key in ["does", "doesNot", "sends"]) {
				if (structKeyExists(json, key) and isArray(json[key])) {
					for (line in json[key]) {
						if (isSimpleValue(line) and len(trim(line)) and arrayLen(info[key]) lt 12) {
							arrayAppend(info[key], left(trim(line), 300));
						}
					}
				}
			}
		} catch (any readError) {
			info.problem = "Its plugin.json can't be read: " & readError.message;
		}
		// No summary: the description's first sentence.
		if (not len(info.summary) and len(info.description)) {
			info.summary = reFind("^.+?[.!?](\s|$)", info.description) ? trim(reReplace(info.description, "^(.+?[.!?])(\s.*)?$", "\1")) : info.description;
		}
		if (not len(info.problem)) {
			info.problem = checkFolder(arguments.name);
		}
		if (not len(info.problem) and len(info.requires) and not versionIsAtLeast(info.requires)) {
			info.problem = "It needs Galaxie Blog " & info.requires & " or later.";
		}
		return info;
	}

	private string function checkFolder(required string name) output="false" hint="Why a plugin can't be loaded, or an empty string." {
		if (not isPluginName(arguments.name)) {
			return "A plugin's folder name has to start with a letter and have only letters, digits, dashes and underscores.";
		}
		if (not fileExists(folderPath() & arguments.name & "/plugin.json")) {
			return "Its folder has no plugin.json.";
		}
		if (not fileExists(folderPath() & arguments.name & "/Plugin.cfc")) {
			return "Its folder has no Plugin.cfc.";
		}
		return "";
	}

	private boolean function versionIsAtLeast(required string needed) output="false" hint="Galaxie's versions are decimals: 5.07 comes before 5.1." {
		return val(application.blog.getVersion()) ge val(arguments.needed);
	}

	private string function componentPath(required string name) output="false" {
		return (len(application.baseProxyUrl ?: "") gt 0 ? application.baseComponentPath & "." : "") & "plugins." & arguments.name & ".Plugin";
	}

	private any function newContext(required string name, required any hooks) output="false" {
		return createObject("component", application.modelsComponentPath & ".services.PluginContext").init(arguments.name, arguments.hooks, this);
	}

	private void function saveRow(required string name, required boolean enabled, required string byUser, required string lastError) output="false" {
		var rows = ormExecuteQuery("FROM Plugin WHERE BlogRef = :blogId AND Name = :name", { blogId: javaCast("int", blogId()), name: arguments.name });
		var row = arrayLen(rows) ? rows[1] : entityNew("Plugin");
		if (not arrayLen(rows)) {
			row.setBlogRef(javaCast("int", blogId()));
			row.setName(arguments.name);
		}
		row.setEnabled(arguments.enabled);
		if (arguments.enabled) {
			row.setEnabledAt(now());
			row.setEnabledBy(left(arguments.byUser, 100));
		}
		if (len(arguments.lastError)) {
			row.setLastError(left(arguments.lastError, 1000));
			row.setLastErrorAt(now());
		} else if (arguments.enabled) {
			row.setLastError("");
		}
		transaction {
			entitySave(row);
		}
	}

	private void function turnOffAfterError(required string name, required string message) output="false" {
		try {
			saveRow(arguments.name, false, "", "It was turned off because it failed to load: " & arguments.message);
			cflog(file="galaxiePlugins", type="error", text="#arguments.name# was turned off: #left(arguments.message, 500)#");
			application.blog.visitors.adminActivity({ "kind": "pluginOff", "name": arguments.name }, true);
		} catch (any noteError) {}
	}

	private void function reloadAll() output="false" hint="Clears every listener; the next request adds back the webhooks, the API's change log and the plugins that are on." {
		application.blog.hooks.clear();
		structDelete(application, "galaxiePluginsLoaded");
		application.galaxiePlugins = {};
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

}
