/*
	Plugins (2026-11-23, public API design step 4; docs/api-public-design-2026-11-22.md, plugins/README.md for plugin writers).

	A plugin is a folder plugins/<name>/ with:
		plugin.json   { "name", "title", "version", "author", "description", "homepage", "requires": "5.1" }, and optionally (2026-12-10,
		              for the Plugins window's details): "summary" (one line for the list), and "does", "doesNot" and "sends"
		              (lists of short lines: what it does, what it doesn't do, and what it sends to other sites). A plugin.json
		              without them still works: the list shows the description's first sentence.
		Plugin.cfc    the plugin itself (see plugins/README.md and the example in plugins/example/)
		admin.cfm     optional: its settings page, opened from the Plugins window (window 134) in window 135
		settings.cfm  optional (2026-12-13): its card in Integrations, when plugin.json has "integration" (see getIntegrations)
		assets/       optional: its pictures, scripts and styles, which the web may read (nothing else in plugins/ is: see
		              Application.cfc stopPluginCode)

	2026-12-13 (ActivityPub plan, Stage 0): plugin.json may also name "routes", public addresses the plugin answers through
	route.cfm (findRoute, and the plugin's onRequest), and "integration", a card in Integrations. A plugin may add tags to the
	page head (headTags), run something every few minutes (every / runTicks, through the recurring task galaxiePlugins<blogId>)
	and call other sites with http(), which refuses this server's own network.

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
			application.galaxiePluginTicks = {};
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
			application.galaxiePlugins[arguments.name] = { instance: instance, context: context, loaded: now(), manifest: readManifest(arguments.name) };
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

	/**
	 * @hint For a plugin's settings page while the plugin is off (2026-12-13, owner: its settings show, locked, until it is turned
	 * on): the loaded plugin when it is on, otherwise a new instance of its Plugin.cfc that isn't started (no onLoad, so it listens
	 * to nothing). An empty string when the folder has a problem.
	 */
	public any function getSettingsInstance(required string name) output="false" {
		var instance = getLoaded(arguments.name);
		if (isObject(instance)) {
			return instance;
		}
		if (not isPluginName(arguments.name) or len(checkFolder(arguments.name))) {
			return "";
		}
		return createObject("component", componentPath(arguments.name));
	}

	/**
	 * @hint The PluginContext for a plugin's settings page: the loaded plugin's, or, while it is off, a new one (it reads the saved
	 * settings; nothing listens through it). An empty string when the folder has a problem.
	 */
	public any function getSettingsContext(required string name) output="false" {
		var context = getContext(arguments.name);
		if (isObject(context)) {
			return context;
		}
		if (not isPluginName(arguments.name) or len(checkFolder(arguments.name))) {
			return "";
		}
		return newContext(arguments.name, application.blog.hooks);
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
		forgetJava(arguments.name);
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
	 * @hint Makes the Manage plugins capability (ManagePlugins) when the blog doesn't have it yet (2026-12-10), and gives it to the
	 * Administrator role, once (2026-12-16, owner: administrators didn't have it unless the old checkbox was on). The setting
	 * administratorsGivenManage says it was given, so when the owner takes it away in Roles it stays away. canManage() and the
	 * Roles window call it. It is called when the windows need it, not as the blog starts: on Lucee the first request after a
	 * restart lost what it saved. It stops checking once it finds both saved. (A reinit doesn't clear application variables, so
	 * the flag has its own name: the earlier code's was already set on a running blog.) Never throws.
	 */
	public void function ensureManageCapability() output="false" {
		var capability = "";
		var admins = [];
		var given = false;
		if (structKeyExists(application, "galaxieManagePluginsChecked")) {
			return;
		}
		try {
			capability = ormExecuteQuery("FROM Capability WHERE CapabilityName = :name", { name: "ManagePlugins" });
			given = getSetting(variables.ownSettings, "administratorsGivenManage", "0") eq "1";
			if (arrayLen(capability) and given) {
				application.galaxieManagePluginsChecked = now();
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
			if (not given) {
				admins = ormExecuteQuery("FROM Role as Role WHERE Role.BlogRef.BlogId = :blogId AND Role.RoleName = :name", { blogId: javaCast("int", blogId()), name: "Administrator" });
				if (arrayLen(admins) and not arrayLen(ormExecuteQuery("FROM RoleCapability WHERE RoleRef = :role AND CapabilityRef = :capability", { role: admins[1], capability: capability }))) {
					queryExecute("INSERT INTO RoleCapability (BlogRef, RoleRef, CapabilityRef, #application.sqlDate#) VALUES (:blogId, :roleId, :capId, :now)", {
						blogId: { value: blogId(), cfsqltype: "cf_sql_integer" }, roleId: { value: admins[1].getRoleId(), cfsqltype: "cf_sql_integer" },
						capId: { value: capability.getCapabilityId(), cfsqltype: "cf_sql_integer" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } });
				}
				if (arrayLen(admins)) {
					setSetting(variables.ownSettings, "administratorsGivenManage", "1");
				}
			}
		} catch (any capabilityError) {
			cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "The Manage plugins capability couldn't be made: #capabilityError.message#");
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
	//	Public addresses (2026-12-13, ActivityPub plan Stage 0): route.cfm hands a request to the plugin that claims its path
	// ********************************************************************************************

	/**
	 * @hint The loaded plugin that answers this path, from the "routes" in its plugin.json: { name, instance, context }, or {} when
	 * none does. An exact route wins over a prefix ("/fediverse/*"), and a longer prefix over a shorter one.
	 */
	public struct function findRoute(required string path) output="false" {
		var name = "";
		var route = "";
		var best = {};
		var bestLength = -1;
		var thisLength = 0;
		local.path = "/" & reReplace(trim(arguments.path), "^/+", "");
		if (not structKeyExists(application, "galaxiePlugins")) {
			return best;
		}
		for (name in application.galaxiePlugins) {
			for (route in application.galaxiePlugins[name].manifest.routes ?: []) {
				thisLength = -1;
				if (right(route, 2) eq "/*") {
					if (compareNoCase(path, left(route, len(route) - 2)) eq 0 or compareNoCase(left(path, len(route) - 1), left(route, len(route) - 1)) eq 0) {
						thisLength = len(route) - 2;
					}
				} else if (compareNoCase(path, route) eq 0) {
					thisLength = 100000;
				}
				if (thisLength gt bestLength) {
					bestLength = thisLength;
					best = { "name": name, "instance": application.galaxiePlugins[name].instance, "context": application.galaxiePlugins[name].context };
				}
			}
		}
		return best;
	}

	/**
	 * @hint The address a plugin's route is reached at from outside: the blog's address and the path, as the rewrite rules give it
	 * (eg. https://example.com/blog/fediverse/actor). A test copy without the rules can set the _galaxie setting pluginRoutesPlain
	 * to 1, and gets <blog>/route.cfm?p=<path> instead.
	 */
	public string function routeUrl(required string path) output="false" {
		local.path = "/" & reReplace(trim(arguments.path), "^/+", "");
		if (getSetting(variables.ownSettings, "pluginRoutesPlain", "0") eq "1") {
			return (application.blogHostUrl ?: "") & "/route.cfm?p=" & path;
		}
		return (application.blogHostUrl ?: "") & path;
	}

	// ********************************************************************************************
	//	The page head (2026-12-13): what plugins add to it
	// ********************************************************************************************

	/**
	 * @hint The tags every loaded plugin with a headTags(page) function wants in the page head. page: { mode ("post" or "blog"),
	 * postId (0 on the home and list pages), isPage, url }. A plugin that throws is left out and logged. Never throws.
	 */
	public string function headTags(required struct page) output="false" {
		var out = "";
		var name = "";
		var item = "";
		var tags = "";
		if (not structKeyExists(application, "galaxiePlugins")) {
			return out;
		}
		for (name in application.galaxiePlugins) {
			item = application.galaxiePlugins[name];
			if (structKeyExists(item.instance, "headTags")) {
				try {
					tags = item.instance.headTags(duplicate(arguments.page), item.context);
					if (isSimpleValue(tags ?: "") and len(trim(tags ?: ""))) {
						out &= trim(tags) & chr(10);
					}
				} catch (any tagError) {
					cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#name# headTags: #tagError.message#");
				}
			}
		}
		return out;
	}

	/**
	 * @hint The plugins with a section in the post editor (2026-12-13): each loaded plugin with a postEditor.cfm in its folder, as
	 * [{ name, context }]. admin/adminInterface/postDetail.cfm includes each one above its Submit button.
	 */
	public array function getPostEditorSections() output="false" {
		var out = [];
		var name = "";
		if (not structKeyExists(application, "galaxiePlugins")) {
			return out;
		}
		for (name in application.galaxiePlugins) {
			if (isPluginName(name) and fileExists(folderPath() & name & "/postEditor.cfm")) {
				arrayAppend(out, { "name": name, "context": application.galaxiePlugins[name].context });
			}
		}
		arraySort(out, function (a, b) { return compareNoCase(a.name, b.name); });
		return out;
	}

	// ********************************************************************************************
	//	Work every few minutes (2026-12-13): plugin.every(minutes, functionName)
	// ********************************************************************************************

	/**
	 * @hint Asks for the plugin's function to be called every few minutes (at least 1), by the recurring task galaxiePlugins<blogId>
	 * (api/pluginsRun.cfm, every minute). Called from a plugin's onLoad, so it is asked again each time the blog starts.
	 */
	public void function every(required string pluginName, required numeric minutes, required string functionName) output="false" {
		var key = arguments.pluginName & "|" & arguments.functionName;
		if (not structKeyExists(application, "galaxiePluginTicks")) {
			application.galaxiePluginTicks = {};
		}
		application.galaxiePluginTicks[key] = {
			"plugin": arguments.pluginName,
			"method": arguments.functionName,
			"minutes": max(1, int(val(arguments.minutes))),
			"last": structKeyExists(application.galaxiePluginTicks, key) ? application.galaxiePluginTicks[key].last : ""
		};
		ensureTickTask();
	}

	/**
	 * @hint Calls each plugin function that is due (see every). Each runs at most once at a time; one that throws is logged and the
	 * others still run. Returns how many ran.
	 */
	public numeric function runTicks(boolean force = false) output="false" {
		var key = "";
		var tick = {};
		var ran = 0;
		var item = "";
		if (not structKeyExists(application, "galaxiePluginTicks")) {
			return 0;
		}
		application.galaxiePluginTicksRan = now();
		for (key in structKeyArray(application.galaxiePluginTicks)) {
			tick = application.galaxiePluginTicks[key] ?: {};
			if (structIsEmpty(tick) or not structKeyExists(application.galaxiePlugins ?: {}, tick.plugin)) {
				continue;
			}
			// A few seconds' leeway, so a task that runs every 60 seconds isn't skipped for being a second early.
			if (not arguments.force and isDate(tick.last) and dateDiff("s", tick.last, now()) lt tick.minutes * 60 - 5) {
				continue;
			}
			item = application.galaxiePlugins[tick.plugin];
			try {
				lock name="galaxiePluginTick_#application.applicationName#_#key#" type="exclusive" timeout="1" throwOnTimeout="true" {
					tick.last = now();
					invoke(item.instance, tick.method, { plugin: item.context });
					ran++;
				}
			} catch (lock lockError) {
				// Still running from the last time.
			} catch (any tickError) {
				cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#tick.plugin# #tick.method#: #tickError.message# #tickError.detail ?: ''#");
			}
		}
		return ran;
	}

	/**
	 * @hint When the minute task hasn't run for 3 minutes (no scheduler, or it was removed), any request runs the timers in the
	 * background instead, at most once a minute (Galaxie.cfc ensureListeners, on every request).
	 */
	public void function runTicksIfLate() output="false" {
		var threadName = "";
		if (structIsEmpty(application.galaxiePluginTicks ?: {})) {
			return;
		}
		if (isDate(application.galaxiePluginTicksRan ?: "") and dateDiff("s", application.galaxiePluginTicksRan, now()) lt 180) {
			return;
		}
		if (isDate(application.galaxiePluginTicksNudged ?: "") and dateDiff("s", application.galaxiePluginTicksNudged, now()) lt 60) {
			return;
		}
		application.galaxiePluginTicksNudged = now();
		threadName = "galaxiePluginTicks_" & replace(createUUID(), "-", "", "all");
		try {
			thread name=threadName action="run" {
				try {
					runTicks();
				} catch (any tickError) {
					cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "Timers from a page view: #tickError.message#");
				}
			}
		} catch (any threadError) {
		}
	}

	/**
	 * @hint Whether the minute task has run in the last 3 minutes (for a setup check).
	 */
	public boolean function ticksRunning() output="false" {
		return isDate(application.galaxiePluginTicksRan ?: "") and dateDiff("s", application.galaxiePluginTicksRan, now()) lt 180;
	}

	private void function ensureTickTask() output="false" hint="The recurring task that calls api/pluginsRun.cfm every minute, made once per start of the blog." {
		var tasks = "";
		var name = "galaxiePlugins" & blogId();
		if (structKeyExists(application, "galaxiePluginTaskChecked")) {
			return;
		}
		application.galaxiePluginTaskChecked = now();
		local.found = false;
		try {
			// Adobe ColdFusion can throw here when it has no tasks yet; then the task is made below anyway (update replaces one).
			cfschedule(action="list", result="tasks");
			local.found = queryExecute("SELECT Task FROM tasks WHERE Task = :name", { name: { value: name, cfsqltype: "cf_sql_varchar" } }, { dbtype: "query" }).recordCount gt 0;
		} catch (any listError) {
		}
		if (not local.found) {
			try {
				cfschedule(action="update", task=name, operation="HTTPRequest", startDate=dateFormat(now()), startTime=timeFormat(now()), url="#application.blogHostUrl#/api/pluginsRun.cfm", interval="60");
			} catch (any taskError) {
				cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "The plugins' recurring task could not be made (page views run the timers instead): #taskError.message#");
			}
		}
	}

	// ********************************************************************************************
	//	Integrations (2026-12-13): plugins with a card there
	// ********************************************************************************************

	/**
	 * @hint The plugins in the plugins folder whose plugin.json has "integration" and that have a settings.cfm, in their order:
	 * { name, title, order, offText, state } where state is "on", "off" (installed, not turned on) or "notAllowed" (the signed-in
	 * user may not manage plugins).
	 */
	public array function getIntegrations() output="false" {
		var out = [];
		var folder = "";
		var info = {};
		var allowed = canManage();
		for (folder in folderNames()) {
			info = readManifest(folder);
			if (structIsEmpty(info.integration) or len(info.problem) or not fileExists(folderPath() & folder & "/settings.cfm")) {
				continue;
			}
			arrayAppend(out, {
				"name": folder,
				"title": info.integration.title,
				"order": info.integration.order,
				"offText": info.integration.offText,
				"state": not allowed ? "notAllowed" : (isObject(getLoaded(folder)) ? "on" : "off")
			});
		}
		arraySort(out, function (a, b) {
			return a.order eq b.order ? compareNoCase(a.title, b.title) : (a.order lt b.order ? -1 : 1);
		});
		return out;
	}

	public string function getPluginTitle(required string name) output="false" hint="The title in a plugin's plugin.json." {
		return isPluginName(arguments.name) ? readManifest(arguments.name).title : "";
	}

	// ********************************************************************************************
	//	Calling other sites (2026-12-13): plugin.http()
	// ********************************************************************************************

	/**
	 * @hint Calls another site. args: url, method (GET), headers (struct), body (a string), timeout (seconds, 10, at most 60),
	 * maxBytes (1,000,000). Never follows redirects; refuses addresses on this server's own network (unless the blog itself is on
	 * one: a test copy). Returns { status (0 when there was no answer), headers (lower-case names), body, error }. Never throws.
	 */
	public struct function http(required struct args) output="false" {
		var out = { "status": 0, "headers": {}, "body": "", "error": "" };
		var address = trim(toString(arguments.args.url ?: ""));
		var method = uCase(trim(toString(arguments.args.method ?: "GET")));
		var headers = isStruct(arguments.args.headers ?: "") ? arguments.args.headers : {};
		var timeout = min(60, max(1, int(val(arguments.args.timeout ?: 10))));
		var maxBytes = max(1000, int(val(arguments.args.maxBytes ?: 1000000)));
		var answer = {};
		var name = "";
		var problem = addressProblem(address);
		if (len(problem)) {
			out.error = problem;
			return out;
		}
		if (not listFindNoCase("GET,POST,PUT,DELETE,HEAD,PATCH", method)) {
			out.error = "Unknown method " & method & ".";
			return out;
		}
		try {
			cfhttp(method=method, url=address, timeout=timeout, redirect=false, throwOnError=false, charset="utf-8", result="answer", getAsBinary="never") {
				for (name in headers) {
					cfhttpparam(type="header", name=name, value=toString(headers[name]));
				}
				if (not structKeyExists(headers, "User-Agent")) {
					cfhttpparam(type="header", name="User-Agent", value="Galaxie-Blog/" & application.blog.getVersion() & " (+" & (application.blogHostUrl ?: "") & ")");
				}
				if (len(arguments.args.body ?: "")) {
					cfhttpparam(type="body", value=toString(arguments.args.body));
				}
			}
			out.status = val(listFirst(answer.statusCode ?: "0", " "));
			if (structKeyExists(answer, "responseHeader") and isStruct(answer.responseHeader)) {
				for (name in answer.responseHeader) {
					out.headers[lCase(name)] = isSimpleValue(answer.responseHeader[name]) ? toString(answer.responseHeader[name]) : "";
				}
			}
			out.body = left(isSimpleValue(answer.fileContent ?: "") ? toString(answer.fileContent ?: "") : "", maxBytes);
			if (out.status eq 0) {
				out.error = len(answer.errorDetail ?: "") ? answer.errorDetail : "No answer from " & hostOf(address) & ".";
			}
		} catch (any callError) {
			out.error = callError.message;
		}
		return out;
	}

	/**
	 * @hint Why an address can't be called, or an empty string: it must be http(s), its server must be found, and it must not be on
	 * this server's own network (unless the blog itself is: a test copy). The same rule as webhooks (Webhooks.cfc).
	 */
	public string function addressProblem(required string address) output="false" {
		var host = hostOf(arguments.address);
		var ips = "";
		var ip = "";
		if (not reFindNoCase("^https?://[^/ ]+", trim(arguments.address))) {
			return "The address has to start with https:// (or http://).";
		}
		if (not len(host)) {
			return "That address has no server name in it.";
		}
		if (blogIsOnPrivateNetwork()) {
			return "";
		}
		try {
			ips = createObject("java", "java.net.InetAddress").getAllByName(host);
		} catch (any lookupError) {
			return "The server name " & host & " couldn't be found.";
		}
		for (ip in ips) {
			if (ip.isLoopbackAddress() or ip.isSiteLocalAddress() or ip.isLinkLocalAddress() or ip.isAnyLocalAddress() or ip.isMulticastAddress()) {
				return "That address is on this server's own network, which a plugin isn't allowed to reach.";
			}
		}
		return "";
	}

	private boolean function blogIsOnPrivateNetwork() output="false" hint="A test copy (localhost, a private address) may call its own network." {
		var host = hostOf(application.blogHostUrl ?: "");
		var ip = "";
		if (not len(host)) {
			return false;
		}
		try {
			ip = createObject("java", "java.net.InetAddress").getByName(host);
			return ip.isLoopbackAddress() or ip.isSiteLocalAddress();
		} catch (any lookupError) {
			return false;
		}
	}

	public string function hostOf(required string address) output="false" {
		var match = reFindNoCase("^https?://([^/:?##]+)", trim(arguments.address), 1, true);
		return match.pos[1] and arrayLen(match.pos) gt 1 ? mid(trim(arguments.address), match.pos[2], match.len[2]) : "";
	}

	// ********************************************************************************************
	//	What plugins provide to the blog (2026-12-16): "provides" in plugin.json
	// ********************************************************************************************

	/**
	 * @hint Where an IP address is, from the plugin that provides "geo" (Visitor locations): { countryCode, country, region, city,
	 * latitude, longitude, source }, or {} when no plugin that is on provides it, or it doesn't know. Never throws, and is meant to be
	 * fast: it is called when a new IP address is logged (Visitors.cfc saveIpAddress).
	 */
	public struct function geo(required string ip) output="false" {
		var name = geoProvider();
		var answer = {};
		if (not len(name) or not len(trim(arguments.ip))) {
			return {};
		}
		try {
			answer = invoke(application.galaxiePlugins[name].instance, "geoLookup", { ip: trim(arguments.ip), plugin: application.galaxiePlugins[name].context });
			return isStruct(answer ?: "") ? answer : {};
		} catch (any geoError) {
			// At most one line a minute, so a broken database doesn't fill the log on a busy blog.
			if (not isDate(application.galaxieGeoErrorLogged ?: "") or dateDiff("s", application.galaxieGeoErrorLogged, now()) gt 60) {
				application.galaxieGeoErrorLogged = now();
				cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#name# geoLookup: #geoError.message#");
			}
			return {};
		}
	}

	public string function geoProvider() output="false" hint="The name of the loaded plugin that provides geo, or an empty string." {
		var name = "";
		for (name in application.galaxiePlugins ?: {}) {
			if (arrayFindNoCase(application.galaxiePlugins[name].manifest.provides ?: [], "geo") and structKeyExists(application.galaxiePlugins[name].instance, "geoLookup")) {
				return name;
			}
		}
		return "";
	}

	public boolean function hasGeo() output="false" hint="Whether a plugin that provides visitor locations is on (the grids show their Country and City columns then)." {
		return len(geoProvider()) gt 0;
	}

	public struct function geoCredit() output="false" hint="The credit the location data needs where it's shown: { text, url }, or {} (the provider's geoCredit())." {
		var name = geoProvider();
		var credit = {};
		if (not len(name) or not structKeyExists(application.galaxiePlugins[name].instance, "geoCredit")) {
			return {};
		}
		try {
			credit = application.galaxiePlugins[name].instance.geoCredit();
		} catch (any creditError) {}
		return isStruct(credit) and len(credit.text ?: "") ? { "text": toString(credit.text), "url": toString(credit.url ?: "") } : {};
	}

	// ********************************************************************************************
	//	Large files and data of a plugin's own (2026-12-16): plugin.download(), plugin.dataFolder()
	// ********************************************************************************************

	/**
	 * @hint Downloads a large file straight to disk, for the plugin named. args: url (https, on a host in its plugin.json
	 * "downloads"), toFile (a file name: it is saved in the plugin's data folder), maxBytes (300 MB), timeout (seconds, 600),
	 * progress (a struct it keeps up to date, 2026-12-16: bytes so far, total when the server says, moved, the time anything last
	 * arrived; set its cancelled to true to stop). Follows up to three redirects, each to an allowed host. Gives up when nothing
	 * arrives for 45 seconds. Returns { status, bytes, file (its full path), error }. Never throws; a download that fails or is too
	 * large leaves no file.
	 */
	public struct function download(required string pluginName, required struct args) output="false" {
		var out = { "status": 0, "bytes": 0, "file": "", "error": "" };
		var address = trim(toString(arguments.args.url ?: ""));
		var fileName = trim(toString(arguments.args.toFile ?: ""));
		var maxBytes = max(1000, int(val(arguments.args.maxBytes ?: 300 * 1024 * 1024)));
		var timeout = min(3600, max(10, int(val(arguments.args.timeout ?: 600))));
		var allowed = readManifest(arguments.pluginName).downloads;
		var folder = dataFolder(arguments.pluginName);
		var target = "";
		var answer = {};
		var hops = 0;
		var problem = "";
		var started = getTickCount();
		var progress = isStruct(arguments.args.progress ?: "") ? arguments.args.progress : {};
		if (not reFind("^[A-Za-z0-9][A-Za-z0-9._-]{0,150}$", fileName) or find("..", fileName)) {
			out.error = "That file name can't be used.";
			return out;
		}
		target = folder & fileName;
		out.file = target;
		try {
			while (true) {
				if (not reFindNoCase("^https://", address)) {
					out.error = "A download has to use https://.";
					return out;
				}
				if (not arrayFindNoCase(allowed, hostOf(address))) {
					out.error = hostOf(address) & " isn't one of the places this plugin may download from (""downloads"" in its plugin.json).";
					return out;
				}
				problem = addressProblem(address);
				if (len(problem)) {
					out.error = problem;
					return out;
				}
				if (fileExists(target)) {
					fileDelete(target);
				}
				progress.moved = now();
				answer = fetchToFile(address, target, maxBytes, timeout - int((getTickCount() - started) / 1000), progress);
				out.status = answer.status;
				if (listFind("301,302,303,307,308", out.status) and hops lt 3) {
					hops++;
					address = answer.location;
					continue;
				}
				break;
			}
			if (len(answer.error)) {
				out.error = answer.error;
			} else if (out.status neq 200) {
				out.error = hostOf(address) & " answered " & out.status & ".";
			} else if (not fileExists(target)) {
				out.error = "The file wasn't saved in " & folder & ".";
			} else {
				out.bytes = getFileInfo(target).size;
				if (out.bytes gt maxBytes) {
					out.error = "The file is larger than " & numberFormat(maxBytes / 1048576) & " MB.";
				}
			}
		} catch (any downloadError) {
			out.error = downloadError.message;
		}
		if (len(out.error) and fileExists(target)) {
			try { fileDelete(target); } catch (any cleanError) {}
		}
		return out;
	}

	/**
	 * @hint One request of download(), read a part at a time so its progress can be shown (cfhttp says nothing until it's done).
	 * Returns { status, location, error }.
	 */
	private struct function fetchToFile(required string address, required string target, required numeric maxBytes, required numeric seconds, required struct progress) output="false" {
		var out = { "status": 0, "location": "", "error": "" };
		var ends = getTickCount() + max(1, arguments.seconds) * 1000;
		var connection = "";
		var input = "";
		var output = "";
		var part = "";
		var bytes = 0;
		var total = 0;
		try {
			connection = createObject("java", "java.net.URL").init(arguments.address).openConnection();
			callConnection(connection, "setConnectTimeout", ["int"], [javaCast("int", 20000)]);
			callConnection(connection, "setReadTimeout", ["int"], [javaCast("int", 45000)]);
			callConnection(connection, "setInstanceFollowRedirects", ["boolean"], [javaCast("boolean", false)]);
			callConnection(connection, "setRequestProperty", ["java.lang.String", "java.lang.String"], ["User-Agent", "Galaxie-Blog/" & application.blog.getVersion()]);
			out.status = callConnection(connection, "getResponseCode");
			out.location = callConnection(connection, "getHeaderField", ["java.lang.String"], ["Location"]) ?: "";
			if (out.status neq 200) {
				return out;
			}
			total = max(0, val(callConnection(connection, "getContentLengthLong")));
			if (total gt arguments.maxBytes) {
				out.error = "The file is larger than " & numberFormat(arguments.maxBytes / 1048576) & " MB.";
				return out;
			}
			arguments.progress.bytes = 0;
			arguments.progress.total = total;
			arguments.progress.moved = now();
			input = createObject("java", "java.io.BufferedInputStream").init(callConnection(connection, "getInputStream"), javaCast("int", 65536));
			output = createObject("java", "java.io.FileOutputStream").init(createObject("java", "java.io.File").init(arguments.target));
			while (true) {
				part = input.readNBytes(javaCast("int", 262144));
				if (arrayLen(part) eq 0) {
					break;
				}
				if (structKeyExists(arguments.progress, "cancelled")) {
					out.error = "It was stopped.";
					break;
				}
				output.write(part);
				bytes += arrayLen(part);
				arguments.progress.bytes = bytes;
				arguments.progress.moved = now();
				if (bytes gt arguments.maxBytes) {
					out.error = "The file is larger than " & numberFormat(arguments.maxBytes / 1048576) & " MB.";
					break;
				}
				if (getTickCount() gt ends) {
					out.error = "It took too long.";
					break;
				}
			}
			if (not len(out.error) and total and bytes neq total) {
				out.error = "Only " & numberFormat(bytes / 1048576, "0.0") & " of " & numberFormat(total / 1048576, "0.0") & " MB arrived.";
			}
		} catch (any fetchError) {
			out.error = fetchProblem(fetchError, hostOf(arguments.address), bytes);
		} finally {
			if (isObject(output)) { try { output.close(); } catch (any closeError) {} }
			if (isObject(input)) { try { input.close(); } catch (any closeError) {} }
			if (isObject(connection)) { try { callConnection(connection, "disconnect"); } catch (any closeError) {} }
		}
		return out;
	}

	private string function fetchProblem(required any error, required string host, required numeric bytes) output="false" hint="Why a download stopped, in plain words." {
		var kind = toString(arguments.error.type ?: "");
		var message = toString(arguments.error.message ?: "");
		// ColdFusion gives the reflection error, with Java's own one inside it.
		if (findNoCase("InvocationTargetException", kind)) {
			try {
				kind = arguments.error.getCause().getClass().getName();
				message = arguments.error.getCause().getMessage() ?: "";
			} catch (any noCause) {}
		}
		if (findNoCase("UnknownHost", kind)) {
			return "The server name " & arguments.host & " couldn't be found.";
		}
		if (findNoCase("SocketTimeout", kind)) {
			return arguments.bytes ? arguments.host & " stopped sending." : arguments.host & " didn't answer. A firewall on this server may be blocking it.";
		}
		if (findNoCase("ConnectException", kind) or findNoCase("NoRouteToHost", kind)) {
			return "This server couldn't connect to " & arguments.host & " (" & message & ").";
		}
		return len(message) ? message : kind;
	}

	/**
	 * @hint Calls a method of a Java connection through its public class: ColdFusion can't call methods on the class Java really
	 * uses for https, which Java keeps to itself. types: the Java names of the method's parameters.
	 */
	private any function callConnection(required any connection, required string method, array types = [], array values = []) output="false" {
		var arrays = createObject("java", "java.lang.reflect.Array");
		var classes = createObject("java", "java.lang.Class");
		var args = arrays.newInstance(classes.forName("java.lang.Object"), javaCast("int", arrayLen(arguments.values)));
		var candidate = "";
		var wanted = "";
		var same = false;
		var i = 0;
		for (i = 1; i lte arrayLen(arguments.values); i++) {
			arrays.set(args, javaCast("int", i - 1), arguments.values[i]);
		}
		for (candidate in classes.forName("java.net.HttpURLConnection").getMethods()) {
			if (candidate.getName() neq arguments.method) {
				continue;
			}
			wanted = candidate.getParameterTypes();
			same = arrayLen(wanted) eq arrayLen(arguments.types);
			for (i = 1; same and i lte arrayLen(arguments.types); i++) {
				same = wanted[i].getName() eq arguments.types[i];
			}
			if (same) {
				return candidate.invoke(arguments.connection, args);
			}
		}
		throw(message="java.net.HttpURLConnection has no " & arguments.method & ".");
	}

	/**
	 * @hint The folder where a plugin keeps large data files of its own (a database it downloads), with a slash at the end. Outside
	 * the blog's folder when the server allows it: pluginDataFolder in galaxie.ini, else galaxie-data\<the blog's folder> beside the
	 * blog's folder (where Files keeps its backups, galaxie-backups). Else inside the plugin's data folder, in a folder with a name
	 * nobody can guess and with rules that stop the web server sending it. Made when it's missing. Never in git: see .gitignore.
	 */
	public string function dataFolder(required string pluginName) output="false" {
		var base = "";
		var root = "";
		var parent = "";
		var probe = "";
		var name = arguments.pluginName;
		if (not isPluginName(name)) {
			throw(message="Not a plugin name.");
		}
		if (structKeyExists(application, "galaxiePluginDataFolders") and structKeyExists(application.galaxiePluginDataFolders, name) and directoryExists(application.galaxiePluginDataFolders[name])) {
			return application.galaxiePluginDataFolders[name];
		}
		try {
			base = trim(getProfileString(application.blogIniPath, "default", "pluginDataFolder"));
		} catch (any iniError) {}
		if (not len(base)) {
			root = createObject("java", "java.io.File").init(application.rootDirectoryPath).getCanonicalFile();
			parent = root.getParent();
			if (not isNull(parent)) {
				base = reReplace(replace(parent, "\", "/", "all"), "/+$", "") & "/galaxie-data/" & reReplace(root.getName(), "[^A-Za-z0-9_-]", "", "all");
			}
		}
		if (len(base)) {
			base = replace(base, "\", "/", "all");
			base = (right(base, 1) eq "/" ? base : base & "/") & name & "/";
			// Java, not directoryCreate and fileWrite: BoxLang reads a path that starts with / and doesn't exist yet as one under the
			// web root.
			try {
				createObject("java", "java.io.File").init(base).mkdirs();
				probe = createObject("java", "java.io.File").init(base & ".write-check-" & replace(createUUID(), "-", "", "all"));
				if (not probe.createNewFile()) {
					throw(message="Can't write there.");
				}
				probe.delete();
			} catch (any outsideError) {
				base = "";
			}
		}
		if (not len(base)) {
			base = inboxFolder(name) & "store-" & lCase(left(hash(application.applicationName & name & (application.rootDirectoryPath ?: ""), "SHA-256"), 24)) & "/";
			createObject("java", "java.io.File").init(base).mkdirs();
		}
		if (not structKeyExists(application, "galaxiePluginDataFolders")) {
			application.galaxiePluginDataFolders = {};
		}
		application.galaxiePluginDataFolders[name] = base;
		return base;
	}

	/**
	 * @hint plugins/<name>/data/, with a slash at the end: where Files may put a data file for the plugin (an .mmdb the owner
	 * uploads), even with code uploads off. Made when it's missing, with web.config and .htaccess rules so the web server won't
	 * send what's in it.
	 */
	public string function inboxFolder(required string pluginName) output="false" {
		var folder = "";
		if (not isPluginName(arguments.pluginName)) {
			throw(message="Not a plugin name.");
		}
		folder = folderPath() & arguments.pluginName & "/data/";
		createObject("java", "java.io.File").init(folder).mkdirs();
		try {
			if (not fileExists(folder & "web.config")) {
				fileWrite(folder & "web.config", '<?xml version="1.0" encoding="UTF-8"?>' & chr(10) & '<configuration><system.webServer><authorization><deny users="*" /></authorization><security><requestFiltering><fileExtensions allowUnlisted="false" /></requestFiltering></security></system.webServer></configuration>' & chr(10));
			}
			if (not fileExists(folder & ".htaccess")) {
				fileWrite(folder & ".htaccess", "Require all denied" & chr(10));
			}
		} catch (any ruleError) {}
		return folder;
	}

	/**
	 * @hint A Java class from the jars in the plugin's lib folder (2026-12-16), through a class loader of its own, so it works on
	 * Adobe ColdFusion, Lucee and BoxLang without changing Application.cfc or restarting the server. Kept for the life of the blog.
	 */
	public any function javaClass(required string pluginName, required string className) output="false" {
		var key = arguments.pluginName;
		var jars = [];
		var urls = "";
		var i = 0;
		var urlClass = "";
		if (not isPluginName(key)) {
			throw(message="Not a plugin name.");
		}
		if (not structKeyExists(application, "galaxiePluginLoaders")) {
			application.galaxiePluginLoaders = {};
		}
		if (not structKeyExists(application.galaxiePluginLoaders, key)) {
			lock name="galaxiePluginLoader_#application.applicationName#_#key#" type="exclusive" timeout="20" {
				if (not structKeyExists(application.galaxiePluginLoaders, key)) {
					jars = directoryExists(folderPath() & key & "/lib") ? directoryList(folderPath() & key & "/lib", false, "path", "*.jar", "name asc") : [];
					if (not arrayLen(jars)) {
						throw(message="The plugin's lib folder has no .jar files.");
					}
					// The class of a real URL (a class proxy's getClass() differs between engines).
					urlClass = createObject("java", "java.io.File").init(jars[1]).toURI().toURL().getClass();
					urls = createObject("java", "java.lang.reflect.Array").newInstance(urlClass, javaCast("int", arrayLen(jars)));
					for (i = 1; i lte arrayLen(jars); i++) {
						createObject("java", "java.lang.reflect.Array").set(urls, javaCast("int", i - 1), createObject("java", "java.io.File").init(jars[i]).toURI().toURL());
					}
					application.galaxiePluginLoaders[key] = createObject("java", "java.net.URLClassLoader").init(urls, createObject("java", "java.lang.Thread").currentThread().getContextClassLoader());
				}
			}
		}
		return application.galaxiePluginLoaders[key].loadClass(arguments.className);
	}

	/**
	 * @hint A new object of a class from the plugin's lib folder: the public constructor that takes exactly these arguments.
	 */
	public any function newJava(required string pluginName, required string className, array args = []) output="false" {
		var cls = javaClass(arguments.pluginName, arguments.className);
		var ctor = "";
		var lastError = "";
		var types = "";
		var fits = true;
		var i = 0;
		for (ctor in cls.getConstructors()) {
			fits = ctor.getParameterCount() eq arrayLen(arguments.args);
			if (fits) {
				// Only a constructor whose parameters take these arguments (a File isn't an InputStream), so its error is the real one.
				types = ctor.getParameterTypes();
				for (i = 1; i lte arrayLen(arguments.args); i++) {
					if (not types[i].isPrimitive() and not types[i].isInstance(arguments.args[i])) {
						fits = false;
					}
				}
			}
			if (fits) {
				try {
					return ctor.newInstance(arguments.args);
				} catch (any ctorError) {
					// The constructor's own error (eg. "not a valid database") rather than the reflection wrapper's.
					lastError = len(ctorError.message ?: "") ? ctorError.message : (ctorError.detail ?: "");
					try {
						// Adobe CF and BoxLang hand back the reflection wrapper: the real message is down its causes.
						var cause = ctorError.getCause();
						var depth = 0;
						while (not isNull(cause) and depth lt 10) {
							var causeMessage = cause.getMessage();
							if (not isNull(causeMessage) and len(causeMessage)) {
								lastError = causeMessage;
							}
							cause = cause.getCause();
							depth++;
						}
					} catch (any noCause) {}
				}
			}
		}
		throw(message=len(lastError) ? lastError : "#arguments.className# has no constructor that takes #arrayLen(arguments.args)# arguments.");
	}

	public void function forgetJava(required string pluginName) output="false" hint="Drops the plugin's class loader (when it is turned off), so new jars are read next time." {
		if (structKeyExists(application, "galaxiePluginLoaders") and structKeyExists(application.galaxiePluginLoaders, arguments.pluginName)) {
			try { application.galaxiePluginLoaders[arguments.pluginName].close(); } catch (any closeError) {}
			structDelete(application.galaxiePluginLoaders, arguments.pluginName);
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
		var info = { "name": arguments.name, "title": arguments.name, "version": "", "author": "", "description": "", "summary": "", "homepage": "", "requires": "", "does": [], "doesNot": [], "sends": [], "problem": "", "hasAdminPage": javaCast("boolean", hasAdminPage(arguments.name)), "routes": [], "integration": {}, "provides": [], "downloads": [] };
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
			// Public addresses (2026-12-13): "/.well-known/webfinger" (exactly that) or "/fediverse/*" (that and anything under it).
			// Only plain paths: letters, digits, dots, dashes, underscores and slashes, starting with a slash.
			if (structKeyExists(json, "routes") and isArray(json.routes)) {
				for (line in json.routes) {
					if (isSimpleValue(line) and reFind("^/[A-Za-z0-9._/-]{1,100}(/\*)?$", trim(line)) and not find("..", line) and arrayLen(info.routes) lt 20) {
						arrayAppend(info.routes, trim(line));
					}
				}
			}
			// What the plugin provides to the blog (2026-12-16): "geo" (geoLookup(ip, plugin), see geo()). Short lower-case names.
			if (structKeyExists(json, "provides") and isArray(json.provides)) {
				for (line in json.provides) {
					if (isSimpleValue(line) and reFind("^[a-z]{1,30}$", trim(line)) and arrayLen(info.provides) lt 5) {
						arrayAppend(info.provides, trim(line));
					}
				}
			}
			// The only hosts plugin.download() may fetch large files from (2026-12-16), eg. ["download.db-ip.com"].
			if (structKeyExists(json, "downloads") and isArray(json.downloads)) {
				for (line in json.downloads) {
					if (isSimpleValue(line) and reFind("^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$", lCase(trim(line))) and arrayLen(info.downloads) lt 10) {
						arrayAppend(info.downloads, lCase(trim(line)));
					}
				}
			}
			// A card in Integrations (2026-12-13): { "title": "...", "order": 10, "offText": "What it does, for when it's off." }.
			if (structKeyExists(json, "integration") and isStruct(json.integration)) {
				info.integration = {
					"title": left(trim(toString(json.integration.title ?: info.title)), 100),
					"order": val(json.integration.order ?: 50),
					"offText": left(trim(toString(json.integration.offText ?: "")), 500)
				};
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
			cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#arguments.name# was turned off: #left(arguments.message, 500)#");
			application.blog.visitors.adminActivity({ "kind": "pluginOff", "name": arguments.name }, true);
		} catch (any noteError) {}
	}

	private void function reloadAll() output="false" hint="Clears every listener; the next request adds back the webhooks, the API's change log and the plugins that are on." {
		application.blog.hooks.clear();
		structDelete(application, "galaxiePluginsLoaded");
		application.galaxiePlugins = {};
		application.galaxiePluginTicks = {};
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

}
