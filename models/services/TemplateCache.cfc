/*
	Template cache (2026-12-16, file manager). ColdFusion with Trusted Cache on keeps running the compiled copy of a .cfm or .cfc
	after a new one is uploaded, and the blog keeps each plugin it made at start in memory. This clears the compiled copies of
	the files named (or of every .cfm and .cfc of the blog) and makes the plugins again on the next request, without restarting
	ColdFusion or opening its Administrator.

	Each engine has its own way:
		Adobe ColdFusion  cfide.adminapi.runtime clearTrustedCache(templateList): only the files named. It signs in to the CF
		                  Administrator API with the password in a JSON file outside the web root ({ "password": "...",
		                  "username": "..." }, username only when CF Admin has user names). The file is named by cfAdminSecretFile
		                  in galaxie.ini, or C:\inetpub\services\secret\cfadmin\cfadmin.json, the file the server's other
		                  cache-clear page already used.
		Lucee             inspectTemplates() (5.3.6 and later): every template is checked once on its next request. No password.
		BoxLang           pagePoolClear(): the compiled templates are made again as they are requested. No password.

	Only files inside the blog's folder, ending in .cfm, .cfc, .cfml, .bx, .bxs or .bxm, can be named. The callers check who may
	clear (tools/TestUtility.cfc: Edit Site; api/Files.cfc: the file manager's rules) and send the CSRF token; this checks paths.
	Reached as application.blog.templateCache, or made with init(rootDirectory).
*/
component displayName="TemplateCache" output="false" hint="Clears the compiled copies of the blog's templates after files are uploaded, and reloads the plugins (2026-12-16)." {

	variables.extensions = "cfm,cfc,cfml,bx,bxs,bxm";
	variables.defaultSecretFile = "C:\inetpub\services\secret\cfadmin\cfadmin.json";

	public any function init(string rootDirectory = "") output="false" {
		var rootPath = len(arguments.rootDirectory) ? arguments.rootDirectory : (application.rootDirectoryPath ?: expandPath("/"));
		variables.root = createObject("java", "java.io.File").init(rootPath).getCanonicalPath();
		variables.sep = createObject("java", "java.io.File").separator;
		return this;
	}

	public string function engine() output="false" hint="adobe, lucee or boxlang." {
		if (structKeyExists(server, "boxlang")) {
			return "boxlang";
		}
		if (structKeyExists(server, "lucee")) {
			return "lucee";
		}
		return "adobe";
	}

	public boolean function isTemplate(required string path) output="false" hint="Whether the file is one the engine compiles." {
		return listFindNoCase(variables.extensions, listLast(arguments.path, ".")) gt 0;
	}

	public string function resolve(required string relativePath) output="false" hint="The full path of a file in the blog's folder, or empty when the path leaves the folder." {
		var rel = trim(replace(arguments.relativePath, "\", "/", "all"));
		var full = "";
		if (not len(rel) or find("..", rel) or find(":", rel) or left(rel, 1) eq "/") {
			return "";
		}
		full = createObject("java", "java.io.File").init(variables.root, rel).getCanonicalPath();
		if (left(full, len(variables.root) + 1) neq variables.root & variables.sep) {
			return "";
		}
		return full;
	}

	/**
	 * @hint Clears the compiled copies. files: paths relative to the blog's folder (an array or a comma-separated list); a folder
	 * means every template in it. Empty: every template of the blog. Returns { success, cleared, skipped, engine, message }.
	 * Plugins are made again on the next request when reloadPlugins is true. Never throws.
	 */
	public struct function clear(any files = "", boolean reloadPlugins = true) output="false" {
		var parts = isArray(arguments.files) ? arguments.files : listToArray(arguments.files, ",");
		var templates = [];
		var skipped = [];
		var full = "";
		var found = [];
		var result = { "success": false, "cleared": 0, "skipped": [], "engine": engine(), "message": "" };
		var i = 0;
		var j = 0;
		for (i = 1; i lte arrayLen(parts); i++) {
			if (not len(trim(parts[i]))) {
				continue;
			}
			full = resolve(parts[i]);
			if (len(full) and directoryExists(full)) {
				found = directoryList(full, true, "path", "*.cfm|*.cfc|*.cfml|*.bx|*.bxs|*.bxm");
				for (j = 1; j lte arrayLen(found); j++) {
					arrayAppend(templates, found[j]);
				}
			} else if (len(full) and fileExists(full) and isTemplate(full)) {
				arrayAppend(templates, full);
			} else {
				arrayAppend(skipped, parts[i]);
			}
		}
		result.skipped = skipped;
		if (arrayLen(parts) and not arrayLen(templates)) {
			result.message = arrayLen(skipped) ? "Nothing to clear: none of these is a template in the blog folder (" & arrayToList(skipped, ", ") & ")." : "Nothing to clear: there are no templates there.";
			return result;
		}
		if (not arrayLen(parts)) {
			templates = directoryList(variables.root, true, "path", "*.cfm|*.cfc|*.cfml|*.bx|*.bxs|*.bxm");
		}
		try {
			if (result.engine eq "adobe") {
				result.message = clearAdobe(templates);
				result.success = not len(result.message);
			} else if (result.engine eq "lucee") {
				// Adobe ColdFusion has neither function; it only looks a function up when the line runs, and it never runs there.
				inspectTemplates();
				result.success = true;
			} else {
				pagePoolClear();
				result.success = true;
			}
		} catch (any clearError) {
			result.message = "The cache wasn't cleared: " & clearError.message;
		}
		if (result.success) {
			result.cleared = arrayLen(templates);
			result.message = (result.engine eq "adobe" ? "Cleared " & arrayLen(templates) & " template" & (arrayLen(templates) eq 1 ? "" : "s") : "The engine checks every template again on its next request (" & arrayLen(templates) & " named)")
				& (arrayLen(skipped) ? "; skipped, not found in the blog folder: " & arrayToList(skipped, ", ") : "") & ".";
		}
		cflog(file="galaxiePlugins", type="information", text=(request.galaxieLogSite ?: "") & "TemplateCache clear (#result.engine#): #result.success ? result.cleared & ' templates' : result.message# by #session.userName ?: '?'#");
		if (arguments.reloadPlugins and result.success) {
			this.reloadPlugins();
			result.message = result.message & " The plugins are made again on the next request.";
		}
		return result;
	}

	public void function reloadPlugins() output="false" hint="Every plugin that is on is made again on the next request, from its Plugin.cfc on disk (the same as turning it off and on)." {
		// Hooks.cfc clear(): every listener goes, and the next request adds back the webhooks, the API's change log and the plugins that are on.
		lock name="galaxieHooks_#application.applicationName#" type="exclusive" timeout="5" {
			application.galaxieHookListeners = {};
			structDelete(application, "galaxieWebhooksListening");
			structDelete(application, "galaxieApiChangesListening");
			structDelete(application, "galaxiePluginsLoaded");
		}
	}

	public string function secretFile() output="false" hint="The JSON file with the CF Administrator password: cfAdminSecretFile in galaxie.ini, or the default." {
		var named = "";
		try {
			if (structKeyExists(application, "blogIniPath")) {
				named = trim(getProfileString(application.blogIniPath, "default", "cfAdminSecretFile"));
			}
		} catch (any iniError) {}
		return len(named) ? named : variables.defaultSecretFile;
	}

	private string function clearAdobe(required array templates) output="false" hint="Empty when cleared, otherwise why not." {
		var secretPath = secretFile();
		var secret = {};
		var admin = "";
		var runtime = "";
		var loggedIn = false;
		var batch = "";
		var i = 0;
		if (not fileExists(secretPath)) {
			return "The cache wasn't cleared: there is no " & secretPath & " on this server (it holds the CF Administrator password; see cfAdminSecretFile in galaxie.ini).";
		}
		try {
			// Notepad can save the file with a byte order mark, which deserializeJSON doesn't accept.
			secret = deserializeJSON(trim(replace(fileRead(secretPath, "utf-8"), chr(65279), "", "all")));
		} catch (any readError) {
			return "The cache wasn't cleared: " & secretPath & " isn't valid JSON.";
		}
		try {
			admin = createObject("component", "cfide.adminapi.administrator");
		} catch (any apiError) {
			return "The cache wasn't cleared: this server has no CF Administrator API (cfide.adminapi).";
		}
		if (len(secret.username ?: "")) {
			loggedIn = admin.login(secret.password ?: "", secret.username);
		} else {
			loggedIn = admin.login(secret.password ?: "");
		}
		if (not loggedIn) {
			return "The cache wasn't cleared: the CF Administrator didn't accept the password in " & secretPath & ".";
		}
		runtime = createObject("component", "cfide.adminapi.runtime");
		// The Administrator API takes at most 4000 characters a call, so the list goes in batches. Only these templates are
		// cleared, never the server-wide component cache (clearing that is what made the first cfbloggers page hang).
		for (i = 1; i lte arrayLen(arguments.templates); i++) {
			if (len(batch) and len(batch) + len(arguments.templates[i]) + 1 gt 3900) {
				runtime.clearTrustedCache(templateList = batch);
				batch = "";
			}
			batch = listAppend(batch, arguments.templates[i]);
		}
		if (len(batch)) {
			runtime.clearTrustedCache(templateList = batch);
		}
		admin.logout();
		return "";
	}

}
