/*
	What the galaxie commands share (2026-11-23): the blog's folder and version, its .env, its address and API, the plugin
	folders, and Galaxie's releases on GitHub. Nothing here prints: the commands do.
*/
component singleton {

	property name="serverService" inject="ServerService";
	property name="fileSystemUtil" inject="FileSystem";

	variables.releasesApi = "https://api.github.com/repos/GregoryAlexander77/Galaxie-Blog/releases";
	variables.userAgent = "galaxie-commandbox/1.0";
	// The same rule as the blog's (models/services/Plugins.cfc namePattern).
	variables.pluginNamePattern = "^[A-Za-z][A-Za-z0-9_-]{0,49}$";

	// ********************************************************************************************
	//	The blog's folder
	// ********************************************************************************************

	/**
	 * @hint The Galaxie Blog folder at or above this folder (with a slash at the end), or "" when there's none.
	 */
	public string function findRoot(required string directory) {
		var dir = normalize(arguments.directory);
		var parent = "";
		while (len(dir)) {
			if (isBlogFolder(dir)) {
				return dir;
			}
			parent = normalize(getDirectoryFromPath(left(dir, len(dir) - 1)));
			if (parent eq dir or len(parent) lt 2) {
				break;
			}
			dir = parent;
		}
		return "";
	}

	public boolean function isBlogFolder(required string dir) {
		return fileExists(arguments.dir & "Application.cfc") and len(versionFile(arguments.dir)) gt 0;
	}

	/**
	 * @hint The file that holds the version: models/Galaxie.cfc from 5.08, org/camden/blog/blog.cfc before.
	 */
	public string function versionFile(required string root) {
		var candidate = "";
		for (candidate in ["models/Galaxie.cfc", "org/camden/blog/blog.cfc"]) {
			if (fileExists(arguments.root & candidate)) {
				return arguments.root & candidate;
			}
		}
		return "";
	}

	/**
	 * @hint { version: "5.07", name: "5.07 (Sea Dog)" } of the files in this folder; empty strings when it can't be read.
	 */
	public struct function filesVersion(required string root) {
		var out = { version: "", name: "" };
		var path = versionFile(arguments.root);
		var text = "";
		var found = {};
		if (not len(path)) {
			return out;
		}
		text = fileRead(path, "utf-8");
		// "<" & "cfset": Lucee reads that word in a string as a tag.
		found = reFindNoCase("<" & 'cfset\s+version\s*=\s*"([0-9.]+)"', text, 1, true);
		if (found.pos[1]) {
			out.version = mid(text, found.pos[2], found.len[2]);
		}
		found = reFindNoCase("<" & 'cfset\s+versionName\s*=\s*"([^"]+)"', text, 1, true);
		if (found.pos[1]) {
			out.name = mid(text, found.pos[2], found.len[2]);
		}
		return out;
	}

	/**
	 * @hint The blog's settings file, or "" before the blog was installed.
	 */
	public string function settingsFile(required string root) {
		var candidate = "";
		for (candidate in ["config/galaxie.ini.cfm", "org/camden/blog/blog.ini.cfm"]) {
			if (fileExists(arguments.root & candidate)) {
				return arguments.root & candidate;
			}
		}
		return "";
	}

	/**
	 * @hint Whether the installer finished: installed=true in the settings file. Only that line is read.
	 */
	public boolean function isInstalled(required string root) {
		var path = settingsFile(arguments.root);
		return len(path) and reFindNoCase("(^|[\r\n])[ \t]*installed[ \t]*=[ \t]*(true|yes|1)[ \t]*([\r\n]|$)", fileRead(path, "utf-8")) gt 0;
	}

	/**
	 * @hint The NAME=value lines of the folder's .env (no quotes, no comments).
	 */
	public struct function readEnv(required string root) {
		var out = {};
		var line = "";
		var at = 0;
		if (not fileExists(arguments.root & ".env")) {
			return out;
		}
		for (line in listToArray(fileRead(arguments.root & ".env", "utf-8"), chr(10))) {
			line = trim(line);
			at = find("=", line);
			if (not len(line) or left(line, 1) eq "##" or at lt 2) {
				continue;
			}
			out[trim(left(line, at - 1))] = reReplace(trim(mid(line, at + 1, len(line))), "^([""'])(.*)\1$", "\2");
		}
		return out;
	}

	public boolean function isGitCheckout(required string root) {
		return directoryExists(arguments.root & ".git") or fileExists(arguments.root & ".git");
	}

	/**
	 * @hint CommandBox reads --name=value as a flag called "name=value" and drops the value. Throws a clear message for one, so update never goes to GitHub when from= was meant.
	 */
	public void function refuseDashedValues(required struct args) {
		var key = "";
		for (key in arguments.args) {
			if (find("=", key)) {
				throw(type = "galaxie.option", message = "Write " & key & " without the dashes: CommandBox reads name=value, not --name=value.");
			}
		}
	}

	// ********************************************************************************************
	//	The running blog: its address and API
	// ********************************************************************************************

	/**
	 * @hint The CommandBox server of this folder: { found, running, url }.
	 */
	public struct function serverOf(required string root) {
		var out = { found: false, running: false, url: "" };
		var info = {};
		try {
			info = serverService.getServerInfoByWebroot(arguments.root);
			if (structCount(info)) {
				out.found = true;
				out.running = serverService.isServerRunning(info);
				out.url = info.defaultBaseURL ?: "";
				if (not len(out.url) and len(info.port ?: "")) {
					out.url = "http://" & (len(info.host ?: "") ? info.host : "localhost") & ":" & info.port;
				}
			}
		} catch (any lookupError) {}
		return out;
	}

	/**
	 * @hint The blog's address: the url option, else GALAXIE_URL in .env, else this folder's running CommandBox server. No slash at the end.
	 */
	public string function blogUrl(string root = "", string given = "") {
		var env = len(arguments.root) ? readEnv(arguments.root) : {};
		var address = trim(arguments.given);
		if (not len(address)) {
			address = trim(env.GALAXIE_URL ?: "");
		}
		if (not len(address) and len(arguments.root)) {
			local.found = serverOf(arguments.root);
			if (local.found.running) {
				address = local.found.url;
			}
		}
		return reReplace(address, "/+$", "");
	}

	/**
	 * @hint The API token: the token option, else GALAXIE_TOKEN in .env.
	 */
	public string function apiToken(string root = "", string given = "") {
		var env = len(arguments.root) ? readEnv(arguments.root) : {};
		return len(trim(arguments.given)) ? trim(arguments.given) : trim(env.GALAXIE_TOKEN ?: "");
	}

	/**
	 * @hint GET a route of the blog's API. { status, json (struct or ""), text, error, retryAfter }. toFile: write the answer there (for /backup).
	 */
	public struct function apiGet(required string baseUrl, required string route, string token = "", string toFile = "") {
		var out = { status: 0, json: "", text: "", error: "", retryAfter: "" };
		var address = arguments.baseUrl & "/api/v1/index.cfm?route=" & urlEncodedFormat(arguments.route);
		var result = {};
		var attrs = { url: address, method: "get", timeout: len(arguments.toFile) ? 900 : 30, redirect: true, throwOnError: false, result: "result" };
		// A route with its own options (posts?page=2) keeps them after the route.
		if (find("?", arguments.route)) {
			address = arguments.baseUrl & "/api/v1/index.cfm?route=" & urlEncodedFormat(listFirst(arguments.route, "?")) & "&" & listRest(arguments.route, "?");
			attrs.url = address;
		}
		if (len(arguments.toFile)) {
			attrs.getAsBinary = "yes";
		}
		try {
			cfhttp(attributeCollection = attrs) {
				cfhttpparam(type = "header", name = "User-Agent", value = variables.userAgent);
				cfhttpparam(type = "header", name = "Accept", value = "application/json");
				if (len(token)) {
					cfhttpparam(type = "header", name = "Authorization", value = "Bearer " & token);
				}
			}
		} catch (any httpError) {
			out.error = httpError.message;
			return out;
		}
		out.status = val(result.statusCode);
		out.retryAfter = result.responseHeader["Retry-After"] ?: "";
		if (out.status eq 0) {
			out.error = "The blog didn't answer at " & arguments.baseUrl & " (" & (result.errorDetail ?: result.statusCode) & ").";
			return out;
		}
		if (len(arguments.toFile) and out.status eq 200 and findNoCase("zip", result.mimeType ?: "")) {
			fileWrite(arguments.toFile, result.fileContent);
			return out;
		}
		out.text = isBinary(result.fileContent) ? charsetEncode(result.fileContent, "utf-8") : toString(result.fileContent);
		if (isJSON(out.text)) {
			out.json = deserializeJSON(out.text);
			if (isStruct(out.json) and structKeyExists(out.json, "error") and isStruct(out.json.error)) {
				out.error = out.json.error.message ?: "";
			}
		} else if (out.status neq 200) {
			out.error = "The blog answered " & result.statusCode & ".";
		}
		return out;
	}

	// ********************************************************************************************
	//	Releases on GitHub
	// ********************************************************************************************

	/**
	 * @hint The newest release, or the one with this version: { version, tag, title, published, zipUrl, pageUrl }. Throws when GitHub can't be reached.
	 */
	public struct function release(string version = "") {
		var address = len(arguments.version) ? variables.releasesApi & "/tags/v" & reReplace(arguments.version, "^v", "") : variables.releasesApi & "/latest";
		var result = {};
		var data = {};
		cfhttp(url = address, method = "get", timeout = 20, redirect = true, throwOnError = false, result = "result") {
			cfhttpparam(type = "header", name = "User-Agent", value = variables.userAgent);
			cfhttpparam(type = "header", name = "Accept", value = "application/vnd.github+json");
		}
		if (val(result.statusCode) eq 404) {
			throw(type = "galaxie.noRelease", message = len(arguments.version) ? "There's no release " & arguments.version & " on GitHub." : "GitHub lists no release.");
		}
		if (val(result.statusCode) neq 200 or not isJSON(result.fileContent)) {
			throw(type = "galaxie.github", message = "GitHub didn't answer (" & result.statusCode & "). Try again later.");
		}
		data = deserializeJSON(result.fileContent);
		return {
			version: versionNumber(data.tag_name ?: ""),
			tag: data.tag_name ?: "",
			title: data.name ?: "",
			published: left(data.published_at ?: "", 10),
			zipUrl: data.zipball_url ?: "",
			pageUrl: data.html_url ?: ""
		};
	}

	/**
	 * @hint "v5.07" or "5.07 (Sea Dog)" to 5.07.
	 */
	public string function versionNumber(required string text) {
		var found = reFind("[0-9]+(\.[0-9]+)?", arguments.text, 1, true);
		return found.pos[1] ? mid(arguments.text, found.pos[1], found.len[1]) : "";
	}

	/**
	 * @hint Galaxie's versions are decimals, as the blog compares them: 5.07 comes before 5.1. -1, 0 or 1.
	 */
	public numeric function compareVersions(required string first, required string second) {
		var a = val(arguments.first);
		var b = val(arguments.second);
		return a lt b ? -1 : (a gt b ? 1 : 0);
	}

	/**
	 * @hint Downloads an address to a file (following GitHub's redirect). Throws on anything but 200.
	 */
	public void function download(required string address, required string toFile) {
		var result = {};
		cfhttp(url = arguments.address, method = "get", timeout = 900, redirect = true, throwOnError = false, getAsBinary = "yes", result = "result") {
			cfhttpparam(type = "header", name = "User-Agent", value = variables.userAgent);
		}
		if (val(result.statusCode) neq 200) {
			throw(type = "galaxie.download", message = "The download failed (" & result.statusCode & ").");
		}
		fileWrite(arguments.toFile, result.fileContent);
	}

	// ********************************************************************************************
	//	Plugins
	// ********************************************************************************************

	public boolean function isPluginName(required string name) {
		return reFind(variables.pluginNamePattern, arguments.name) gt 0;
	}

	/**
	 * @hint Every folder in plugins/ with a plugin.json: [{ name, title, version, requires, description, problem }], by name.
	 */
	public array function plugins(required string root) {
		var out = [];
		var folder = arguments.root & "plugins/";
		var item = "";
		if (not directoryExists(folder)) {
			return out;
		}
		for (item in directoryList(folder, false, "query", "", "name asc", "dir")) {
			if (fileExists(folder & item.name & "/plugin.json")) {
				arrayAppend(out, readManifest(folder & item.name & "/", item.name, filesVersion(arguments.root).version));
			}
		}
		return out;
	}

	/**
	 * @hint A plugin folder's plugin.json, with what's wrong with it in problem (the blog's own checks).
	 */
	public struct function readManifest(required string folder, required string name, string blogVersion = "") {
		var info = { name: arguments.name, title: arguments.name, version: "", requires: "", description: "", author: "", problem: "" };
		var json = {};
		var key = "";
		try {
			json = deserializeJSON(fileRead(arguments.folder & "plugin.json", "utf-8"));
			for (key in ["name", "title", "version", "requires", "description", "author"]) {
				if (structKeyExists(json, key) and isSimpleValue(json[key]) and len(trim(json[key]))) {
					info[key] = trim(json[key]);
				}
			}
		} catch (any readError) {
			info.problem = "Its plugin.json can't be read.";
			return info;
		}
		if (not isPluginName(arguments.name)) {
			info.problem = "Its folder name has to start with a letter and have only letters, digits, dashes and underscores.";
		} else if (not fileExists(arguments.folder & "Plugin.cfc")) {
			info.problem = "Its folder has no Plugin.cfc.";
		} else if (len(info.requires) and len(arguments.blogVersion) and compareVersions(arguments.blogVersion, info.requires) lt 0) {
			info.problem = "It needs Galaxie Blog " & info.requires & " or later.";
		}
		return info;
	}

	/**
	 * @hint Whether every name in a zip stays inside the folder it's unpacked to (no .., no drive, no leading slash).
	 */
	public boolean function zipIsSafe(required string zipFile) {
		var entries = "";
		var entry = "";
		cfzip(action = "list", file = arguments.zipFile, name = "entries");
		for (entry in entries) {
			local.path = replace(entry.name, "\", "/", "all");
			if (left(local.path, 1) eq "/" or find(":", local.path) or reFind("(^|/)\.\.(/|$)", local.path)) {
				return false;
			}
		}
		return true;
	}

	// ********************************************************************************************
	//	Files
	// ********************************************************************************************

	public string function normalize(required string path) {
		var out = replace(arguments.path, "\", "/", "all");
		return right(out, 1) eq "/" ? out : out & "/";
	}

	public string function tempFolder(required string label) {
		var dir = normalize(getTempDirectory()) & "galaxie-" & arguments.label & "-" & createUUID() & "/";
		directoryCreate(dir, true, true);
		return dir;
	}

	public string function stamp() {
		return dateTimeFormat(now(), "yyyy-mm-dd-HHnn");
	}

	public string function sizeText(required numeric bytes) {
		if (arguments.bytes ge 1048576) {
			return numberFormat(arguments.bytes / 1048576, "0.0") & " MB";
		}
		return numberFormat(ceiling(arguments.bytes / 1024)) & " KB";
	}

}
