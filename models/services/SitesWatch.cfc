/*
	The status page for many sites (multi-site management step 5, 2026-12-22; plan: "Galaxie multi-site management", Status page on GB).
	One blog, usually galaxieblog.org, keeps a list of Galaxie sites, on any server, and checks each one every 5 minutes: its home page
	(up, and how long it took) and its status address (/api/v1/index.cfm/status, with a sites token made on that site: its build,
	database version, errors, the last time it couldn't start, and memory). The Sites window (151, admin/adminInterface/sites.cfm)
	shows them, with the sites that need a look at the top, and the blog's email gets one message when a site goes down and one
	when it comes back.

	Off unless switched on in the Sites window (setEnabled, 2026-12-24), which writes sitesPage=yes under [default] in
	config/galaxie.ini.cfm, the one place it's kept. Nothing runs without it. The check runs from a cfschedule task (galaxieSitesWatch<blogId>) that exists only while the list has a site.

	Kept in two files in config/, which is never served (config/Application.cfc answers 404): sitesWatch.json.cfm, the list, with
	each sites token encrypted by a key in galaxie.ini.cfm ([sites] encryptionKey), so a copy of the list alone can't use them;
	and sitesWatchState.json.cfm, what the last checks found. No database table, so the page works on every database and adds
	nothing for a database update to do. Remote jobs for the servers' agents (below) are kept in sitesJobs.json.cfm, the last 50.
*/
component output="false" hint="Watches many Galaxie sites from one blog: the Sites window and its 5-minute check (2026-12-22)." {

	variables.errorPageText = "An unexpected error occurred";
	variables.downAfter = 2;

	public any function init() output="false" {
		variables.folder = application.rootDirectoryPath & "config/";
		variables.listFile = variables.folder & "sitesWatch.json.cfm";
		variables.stateFile = variables.folder & "sitesWatchState.json.cfm";
		variables.jobsFile = variables.folder & "sitesJobs.json.cfm";
		return this;
	}

	public boolean function enabled() output="false" hint="sitesPage=yes in config/galaxie.ini.cfm." {
		try {
			return lCase(trim(getProfileString(application.blogIniPath, "default", "sitesPage"))) eq "yes";
		} catch (any e) {
			return false;
		}
	}

	public struct function setEnabled(required boolean on) output="false" hint="Writes sitesPage=yes or no, and reads it back: a server that can't write the file says so. Off also removes the 5-minute task; the list is kept, and on again brings its task back. { success, message }" {
		var problem = "";
		try {
			setProfileString(application.blogIniPath, "default", "sitesPage", arguments.on ? "yes" : "no");
		} catch (any e) {
			problem = e.message;
		}
		if (enabled() neq arguments.on) {
			cflog(file = "galaxieBlogErrors", type = "error", text = (request.galaxieLogSite ?: "") & "Sites: sitesPage could not be written to galaxie.ini.cfm. #problem#");
			return { "success": false, "message": "Nothing was changed: the server can't write to config/galaxie.ini.cfm. Let the account that ColdFusion or Lucee runs as change that file, then save again. Or put sitesPage=#arguments.on ? 'yes' : 'no'# under [default] in it yourself." };
		}
		if (not arguments.on) {
			removeTask();
		} else if (arrayLen(readList().sites)) {
			ensureTask();
		}
		return { "success": true, "message": arguments.on ? "Switched on." : "Switched off. Your list is kept for when you switch it on again." };
	}

	// ********************************************************************************************
	//	The list
	// ********************************************************************************************

	public array function getSites() output="false" hint="The sites on the list, without their tokens (hasToken says whether one is kept)." {
		var out = [];
		var site = {};
		for (site in readList().sites) {
			arrayAppend(out, { "id": site.id, "name": site.name, "url": site.url, "home": site.home, "server": site.server, "channel": site.channel, "hasToken": len(site.token) gt 0 });
		}
		return out;
	}

	public string function getReleasesUrl() output="false" {
		return readList().releasesUrl;
	}

	public struct function saveSite(string id = "", required string name, required string url, string home = "", string server = "", string channel = "live", string token = "", string keysToken = "") output="false" hint="Adds a site, or changes one (id). An empty token keeps the one already kept. { success, message, id }" {
		var list = {};
		var site = {};
		var found = 0;
		var i = 0;
		var siteName = trim(arguments.name);
		var address = reReplace(trim(arguments.url), "/+$", "");
		var homeAddress = trim(arguments.home);
		if (not reFind("^[A-Za-z0-9][A-Za-z0-9._-]{0,59}$", siteName)) {
			return { "success": false, "message": "Give the site a short name: letters, digits, dots, dashes and underscores, such as savewoodcreek." };
		}
		if (not reFindNoCase("^https?://[^\s/?##]+(/[^\s?##]*)?$", address)) {
			return { "success": false, "message": "The blog's address should start with https://, such as https://www.savewoodcreek.org/blog." };
		}
		if (len(homeAddress) and not reFindNoCase("^https?://[^\s/?##]+(/[^\s?##]*)?$", homeAddress)) {
			return { "success": false, "message": "The front page's address should start with https://, or be left empty for the blog's own." };
		}
		if (not listFind("early,live,hold", arguments.channel)) {
			return { "success": false, "message": "The channel is early, live or hold." };
		}
		if (len(trim(arguments.token)) and not reFind("^[A-Za-z0-9._~+/=-]{16,200}$", trim(arguments.token))) {
			return { "success": false, "message": "That doesn't look like a Galaxie API token." };
		}
		if (len(trim(arguments.keysToken)) and not reFind("^glx_[a-f0-9]{64}$", trim(arguments.keysToken))) {
			return { "success": false, "message": "The Keys token doesn't look like a Galaxie API token." };
		}
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			list = readList();
			for (i = 1; i lte arrayLen(list.sites); i++) {
				if (len(arguments.id) and list.sites[i].id eq arguments.id) {
					found = i;
				} else if (list.sites[i].name eq siteName) {
					return { "success": false, "message": "There's already a site called #siteName# on the list." };
				}
			}
			if (len(arguments.id) and not found) {
				return { "success": false, "message": "That site isn't on the list any more." };
			}
			site = found ? list.sites[found] : { "id": "s" & lCase(left(replace(createUUID(), "-", "", "all"), 12)), "token": "", "keysToken": "", "added": isoNow() };
			// A new address: its Keys token has to be pasted again, so a key never follows a changed address by itself.
			if (found and site.url neq address and len(site.keysToken)) {
				site["keysToken"] = "";
				local.tokenGone = true;
			}
			site["name"] = siteName;
			site["url"] = address;
			site["home"] = homeAddress;
			site["server"] = left(trim(arguments.server), 60);
			site["channel"] = arguments.channel;
			if (len(trim(arguments.token))) {
				site["token"] = "enc1:" & encrypt(trim(arguments.token), encryptionKey(), "AES/CBC/PKCS5Padding", "Base64");
			}
			if (len(trim(arguments.keysToken))) {
				site["keysToken"] = "enc1:" & encrypt(trim(arguments.keysToken), encryptionKey(), "AES/CBC/PKCS5Padding", "Base64");
			}
			if (found) {
				list.sites[found] = site;
			} else {
				arrayAppend(list.sites, site);
			}
			writeList(list);
		}
		ensureTask();
		return { "success": true, "message": found ? "#siteName# is saved." & (structKeyExists(local, "tokenGone") and not len(trim(arguments.keysToken)) ? " Its address changed, so paste its Keys token again." : "") : "#siteName# is on the list. Press Check now to see it.", "id": site.id };
	}

	public struct function addThisBlog() output="false" hint="This blog on its own list, with nothing to type: its title as the short name, and its address. { success, message, id }" {
		var address = reReplace(trim(application.blogHostUrl), "/+$", "");
		var name = "";
		var site = {};
		for (site in readList().sites) {
			if (site.url eq address) {
				return { "success": false, "message": "This blog is already on the list, as #site.name#." };
			}
		}
		// A site's name has only letters, digits, dots, dashes and underscores: Gregory's Blog becomes Gregorys-Blog.
		name = reReplace(application.BlogDbObj.getBlogTitle() ?: "", "['#chr(8217)#]", "", "all");
		name = reReplace(reReplace(name, "[^A-Za-z0-9._-]+", "-", "all"), "^[._-]+", "");
		name = reReplace(left(name, 60), "[._-]+$", "");
		if (not len(name)) {
			name = reReplace(reReplaceNoCase(address, "^https?://([^/:]+).*$", "\1"), "[^A-Za-z0-9.-]", "", "all");
		}
		return saveSite(name = name, url = address);
	}

	public struct function removeSite(required string id) output="false" {
		var list = {};
		var kept = [];
		var site = {};
		var name = "";
		var state = {};
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			list = readList();
			for (site in list.sites) {
				if (site.id eq arguments.id) {
					name = site.name;
				} else {
					arrayAppend(kept, site);
				}
			}
			if (not len(name)) {
				return { "success": false, "message": "That site isn't on the list any more." };
			}
			list["sites"] = kept;
			writeList(list);
			state = readState();
			structDelete(state.sites, arguments.id);
			writeState(state);
		}
		if (not arrayLen(kept)) {
			removeTask();
		}
		return { "success": true, "message": "#name# is off the list. Its own blog isn't changed." };
	}

	public struct function setReleasesUrl(string url = "") output="false" hint="The promoted builds list (releases.txt), so a site behind the newest one shows at the top. Empty: not checked." {
		var list = {};
		var address = trim(arguments.url);
		if (len(address) and not reFindNoCase("^https?://\S+$", address)) {
			return { "success": false, "message": "The list's address should start with https://." };
		}
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			list = readList();
			list["releasesUrl"] = address;
			writeList(list);
		}
		return { "success": true, "message": len(address) ? "Saved. The next check compares each site with the newest promoted build." : "Saved. Builds aren't compared." };
	}

	// ********************************************************************************************
	//	Checking
	// ********************************************************************************************

	public struct function checkAll(boolean force = false) output="false" hint="Checks every site on the list (the scheduled task every 5 minutes, and Check now). Skipped when the last run was under a minute ago, unless force. { ran, checked, down }" {
		var list = readList();
		var state = {};
		var site = {};
		var before = {};
		var result = {};
		var newest = "";
		var checked = 0;
		var down = 0;
		var mails = [];
		var mail = {};
		if (not arrayLen(list.sites)) {
			return { "ran": false, "checked": 0, "down": 0 };
		}
		cflock(name = lockName() & "Run", type = "exclusive", timeout = 1, throwOnTimeout = false) {
			state = readState();
			if (not arguments.force and len(state.lastRun) and dateDiff("s", parseIso(state.lastRun), now()) lt 60) {
				return { "ran": false, "checked": 0, "down": 0 };
			}
			newest = newestPromoted(list.releasesUrl);
			for (site in list.sites) {
				before = structKeyExists(state.sites, site.id) ? state.sites[site.id] : {};
				result = checkOne(site, before);
				// A site reports its build as 20261225a, the list has the tag, build-20261225a (msTestL, 2026-12-22).
				result["behind"] = len(newest) and site.channel neq "hold" and structKeyExists(result.status, "build") and len(result.status.build) and compare(buildKey(result.status.build), buildKey(newest)) lt 0;
				result["newest"] = newest;
				// Down after two checks in a row (a passing 503 while a build starts isn't news), and one email each way.
				if (result.up) {
					result["fails"] = 0;
					result["downSince"] = "";
					result["notifiedDown"] = false;
					if (structKeyExists(before, "notifiedDown") and before.notifiedDown) {
						arrayAppend(mails, { "site": site, "kind": "up", "result": result, "since": before.downSince ?: "" });
					}
				} else {
					down = down + 1;
					result["fails"] = (structKeyExists(before, "fails") ? val(before.fails) : 0) + 1;
					result["downSince"] = (structKeyExists(before, "downSince") and len(before.downSince)) ? before.downSince : result.checkedAt;
					result["notifiedDown"] = structKeyExists(before, "notifiedDown") and before.notifiedDown;
					if (result.fails gte variables.downAfter and not result.notifiedDown) {
						result["notifiedDown"] = true;
						arrayAppend(mails, { "site": site, "kind": "down", "result": result, "since": result.downSince });
					}
				}
				state.sites[site.id] = result;
				checked = checked + 1;
			}
			state["lastRun"] = isoNow();
			// Read again before writing: an agent may have reported while the sites were being checked.
			cflock(name = lockName(), type = "exclusive", timeout = 20) {
				local.fresh = readState();
				local.fresh["sites"] = state.sites;
				local.fresh["lastRun"] = state.lastRun;
				writeState(local.fresh);
			}
		}
		// An email that couldn't be sent is tried again at the next check: the site isn't marked as told (2026-12-22).
		for (mail in mails) {
			if (not sendNotice(mail.site, mail.kind, mail.result, mail.since)) {
				cflock(name = lockName(), type = "exclusive", timeout = 20) {
					state = readState();
					if (structKeyExists(state.sites, mail.site.id)) {
						state.sites[mail.site.id]["notifiedDown"] = mail.kind eq "up";
						writeState(state);
					}
				}
			}
		}
		return { "ran": checked gt 0, "checked": checked, "down": down };
	}

	private struct function checkOne(required struct site, required struct before) output="false" hint="One site's home page and status address." {
		var out = { "checkedAt": isoNow(), "up": false, "homeCode": 0, "homeMs": 0, "usualMs": 0, "slow": false, "problem": "", "status": {}, "statusProblem": "" };
		var home = len(arguments.site.home) ? arguments.site.home : arguments.site.url & "/";
		var answer = {};
		var started = 0;
		var body = "";
		var token = "";
		var data = {};
		var usual = structKeyExists(arguments.before, "usualMs") ? val(arguments.before.usualMs) : 0;
		// The home page: up when it answers 200 with neither the error page nor the being-updated page.
		try {
			started = getTickCount();
			cfhttp(method = "get", url = home, timeout = 30, redirect = true, throwOnError = false, result = "answer") {
				cfhttpparam(type = "header", name = "User-Agent", value = "Mozilla/5.0 (compatible; Galaxie-Sites/1)");
			}
			out.homeMs = getTickCount() - started;
			out.homeCode = val(left(answer.statusCode ?: "", 3));
			body = toString(answer.fileContent ?: "");
		} catch (any e) {
			out.homeCode = 0;
			out.problem = "the home page doesn't answer (#left(e.message, 120)#)";
		}
		if (not len(out.problem)) {
			if (out.homeCode eq 0) {
				out.problem = "the home page doesn't answer";
			} else if (out.homeCode neq 200) {
				out.problem = "the home page answers #out.homeCode#";
			} else if (reFindNoCase("This site is being updated|This site is not available right now", body)) {
				out.problem = "the home page shows the being updated page";
			} else if (findNoCase(variables.errorPageText, body)) {
				out.problem = "the home page shows the blog's error page" & (reFindNoCase("Error [0-9A-F]{6}", body) ? " (" & reMatchNoCase("Error [0-9A-F]{6}", body)[1] & ")" : "");
			} else {
				out.up = true;
			}
		}
		// Slow: more than twice its usual time. The usual time follows the good checks slowly, so one slow page doesn't move it much.
		if (out.up) {
			out.slow = usual gt 0 and out.homeMs gt 2 * usual and out.homeMs gt 1000;
			out.usualMs = usual gt 0 ? round(usual * 0.8 + out.homeMs * 0.2) : out.homeMs;
		} else {
			out.usualMs = usual;
		}
		// The status address, when a sites token is kept.
		token = siteToken(arguments.site);
		if (not len(token)) {
			out.statusProblem = len(arguments.site.token) ? "the sites token can't be read (was galaxie.ini.cfm replaced?): add it again" : "no sites token, so only the home page is checked";
		} else {
			try {
				cfhttp(method = "get", url = arguments.site.url & "/api/v1/index.cfm?route=/status", timeout = 30, redirect = false, throwOnError = false, result = "answer") {
					cfhttpparam(type = "header", name = "Authorization", value = "Bearer " & token);
					cfhttpparam(type = "header", name = "User-Agent", value = "Mozilla/5.0 (compatible; Galaxie-Sites/1)");
				}
				if (val(left(answer.statusCode ?: "", 3)) eq 200) {
					data = deserializeJSON(toString(answer.fileContent));
					out.status = statusSummary(isStruct(data) and structKeyExists(data, "data") ? data.data : {});
				} else if (listFind("401,403", val(left(answer.statusCode ?: "", 3)))) {
					out.statusProblem = "the site refused the sites token (#val(left(answer.statusCode, 3))#): make a new one with Site status on that site";
				} else if (val(left(answer.statusCode ?: "", 3)) eq 404) {
					out.statusProblem = "the site has no status address yet (its build is older than multi-site management)";
				} else {
					out.statusProblem = "the status address answers #val(left(answer.statusCode ?: '', 3))#";
				}
			} catch (any e) {
				out.statusProblem = "the status address doesn't answer (#left(e.message, 120)#)";
			}
		}
		return out;
	}

	private struct function statusSummary(required struct data) output="false" hint="The parts of a site's status answer the page shows." {
		var d = arguments.data;
		var out = { "build": "", "version": "", "databaseVersion": "", "engine": "", "errors24": 0, "latestError": "", "latestErrorTime": "", "startupError": "", "startupErrorTime": "", "serverUsedMB": "", "serverMaxMB": "", "siteMB": "", "blogName": "" };
		try { out.build = toString(d.build.build ?: ""); } catch (any e) {}
		try { out.version = toString(d.galaxie.version ?: ""); out.databaseVersion = toString(d.galaxie.databaseVersion ?: ""); } catch (any e) {}
		try { out.engine = trim(toString(d.engine.name ?: "") & " " & toString(d.engine.version ?: "")); } catch (any e) {}
		try { out.errors24 = val(d.errors.last24Hours ?: 0); } catch (any e) {}
		try {
			if (isStruct(d.errors.latest) and structKeyExists(d.errors.latest, "message")) {
				out.latestError = left(toString(d.errors.latest.message), 300);
				out.latestErrorTime = toString(d.errors.latest.time ?: "");
			}
		} catch (any e) {}
		try { out.startupError = left(toString(d.lastStartupError.error ?: ""), 300); out.startupErrorTime = toString(d.lastStartupError.time ?: ""); } catch (any e) {}
		try {
			if (structKeyExists(d, "memory") and isStruct(d.memory)) {
				if (structKeyExists(d.memory, "serverUsedMB") and isNumeric(d.memory.serverUsedMB)) { out.serverUsedMB = d.memory.serverUsedMB; }
				if (structKeyExists(d.memory, "serverMaxMB") and isNumeric(d.memory.serverMaxMB)) { out.serverMaxMB = d.memory.serverMaxMB; }
				if (structKeyExists(d.memory, "siteStartMB") and isNumeric(d.memory.siteStartMB)) { out.siteMB = d.memory.siteStartMB; }
			}
		} catch (any e) {}
		try { out.blogName = toString(d.blog.name ?: ""); } catch (any e) {}
		return out;
	}

	private string function newestPromoted(required string releasesUrl) output="false" hint="The newest build on the promoted list (its last line that isn't a comment), or empty." {
		var answer = {};
		var line = "";
		var newest = "";
		if (not len(arguments.releasesUrl)) {
			return "";
		}
		try {
			cfhttp(method = "get", url = arguments.releasesUrl, timeout = 10, throwOnError = false, result = "answer");
			if (val(left(answer.statusCode ?: "", 3)) eq 200) {
				for (line in listToArray(toString(answer.fileContent), chr(10))) {
					line = trim(line);
					if (len(line) and left(line, 1) neq "##") {
						newest = listFirst(line, " " & chr(9));
					}
				}
			}
		} catch (any e) {}
		return newest;
	}

	// ********************************************************************************************
	//	What the page shows
	// ********************************************************************************************

	public struct function getState() output="false" hint="Every site with what its last check found, those that need a look first, and each server's memory per site." {
		var list = readList();
		var state = readState();
		var rows = [];
		var row = {};
		var site = {};
		var found = {};
		var servers = {};
		var key = "";
		for (site in list.sites) {
			found = structKeyExists(state.sites, site.id) ? state.sites[site.id] : {};
			row = { "id": site.id, "name": site.name, "url": site.url, "home": site.home, "server": site.server, "channel": site.channel, "hasToken": len(site.token) gt 0, "hasKeysToken": len(site.keysToken ?: "") gt 0, "check": found };
			row["rank"] = not structKeyExists(found, "checkedAt") ? 5 : (not found.up ? 0 : (found.slow ? 1 : ((found.behind ?: false) ? 2 : (len(found.statusProblem) ? 3 : (val(found.status.errors24 ?: 0) gt 20 ? 3 : 4)))));
			arrayAppend(rows, row);
			key = len(site.server) ? site.server : "(no server named)";
			if (not structKeyExists(servers, key)) {
				servers[key] = { "name": key, "sites": 0, "usedMB": "", "maxMB": "" };
			}
			servers[key].sites = servers[key].sites + 1;
			if (structKeyExists(found, "status") and structKeyExists(found.status, "serverUsedMB") and isNumeric(found.status.serverUsedMB)) {
				servers[key].usedMB = found.status.serverUsedMB;
				servers[key].maxMB = found.status.serverMaxMB;
			}
		}
		arraySort(rows, function (a, b) {
			return a.rank neq b.rank ? (a.rank lt b.rank ? -1 : 1) : compareNoCase(a.name, b.name);
		});
		for (key in servers) {
			servers[key]["perSiteMB"] = isNumeric(servers[key].usedMB) ? round(servers[key].usedMB / servers[key].sites) : "";
		}
		return { "sites": rows, "servers": servers, "lastRun": state.lastRun, "releasesUrl": list.releasesUrl, "taskName": taskName(), "taskOk": arrayLen(list.sites) eq 0 or taskExists() };
	}

	// ********************************************************************************************
	//	Each site's optional keys (2026-12-24): a table of what is set, and replacing one on the sites ticked
	//	Every site answers for itself (its SiteKeys.cfc, over /keys). No key is kept here: a new one is only passed on, while
	//	the request runs, and nothing here ever holds a site's keys, only their last four characters and fingerprints, on screen.
	// ********************************************************************************************

	private any function siteKeys() output="false" {
		return createObject("component", application.modelsComponentPath & ".services.SiteKeys").init();
	}

	private boolean function isThisBlog(required string address) output="false" {
		return compareNoCase(reReplace(arguments.address, "/+$", ""), reReplace(trim(application.blogHostUrl), "/+$", "")) eq 0;
	}

	private boolean function safeForKeys(required string address) output="false" hint="A key only goes over https, or to this same computer." {
		return reFindNoCase("^https://", arguments.address) gt 0 or reFindNoCase("^http://(localhost|127\.0\.0\.1)(:[0-9]+)?(/|$)", arguments.address) gt 0;
	}

	private array function keySites() output="false" hint="This blog first, then the sites on the list." {
		var out = [];
		var site = {};
		var here = { "id": "this", "name": "This blog", "url": reReplace(trim(application.blogHostUrl), "/+$", "") };
		for (site in readList().sites) {
			if (isThisBlog(site.url)) {
				here = site;
			} else {
				arrayAppend(out, site);
			}
		}
		arrayPrepend(out, here);
		return out;
	}

	public struct function getKeys(boolean test = false) output="false" hint="{ keys: [{ id, label, public, test, replace }], sites: [{ id, name, thisBlog, problem, mayChange, whyNot, note, keys }] }. test: each site tests its keys first (at most once every 5 minutes)." {
		var out = { "keys": [], "sites": [] };
		var item = {};
		var site = {};
		var row = {};
		var state = {};
		for (item in siteKeys().catalog()) {
			arrayAppend(out.keys, { "id": item.id, "label": item.label, "public": javaCast("boolean", item.public), "test": javaCast("boolean", item.test), "replace": javaCast("boolean", item.replace) });
		}
		for (site in keySites()) {
			row = { "id": site.id, "name": site.name, "thisBlog": javaCast("boolean", isThisBlog(site.url)), "problem": "", "mayChange": false, "whyNot": "", "note": "", "keys": {} };
			if (row.thisBlog) {
				local.tested = arguments.test ? siteKeys().testAll() : { "message": "" };
				state = siteKeys().getState();
				state["tested"] = local.tested;
				state["acceptsChanges"] = true;
			} else {
				state = askForKeys(site, arguments.test);
			}
			if (structKeyExists(state, "problem")) {
				row["problem"] = state.problem;
			} else {
				if (structKeyExists(state, "tested") and isStruct(state.tested)) {
					row["note"] = left(toString(state.tested.message ?: ""), 200);
				}
				for (item in (isArray(state.keys ?: "") ? state.keys : [])) {
					if (isStruct(item) and structKeyExists(item, "id")) {
						// Only what the table needs, whatever the site sent.
						row.keys[left(toString(item.id), 40)] = { "state": listFind("set,missing,failing", item.state ?: "") ? item.state : "missing", "ends": left(toString(item.ends ?: ""), 7), "shown": left(toString(item.shown ?: ""), 210),
							"fingerprint": left(toString(item.fingerprint ?: ""), 65), "testedAt": left(toString(item.testedAt ?: ""), 20), "problem": left(toString(item.problem ?: ""), 300) };
					}
				}
			}
			if (not row.thisBlog) {
				if (len(row.problem)) {
					row["whyNot"] = "its keys can't be read";
				} else if (not (isBoolean(state.acceptsChanges ?: "") and state.acceptsChanges)) {
					row["whyNot"] = "it doesn't accept key changes yet";
				} else if (not len(site.keysToken ?: "")) {
					row["whyNot"] = "it has no Keys token here yet";
				}
			}
			row["mayChange"] = javaCast("boolean", not len(row.whyNot));
			arrayAppend(out.sites, row);
		}
		return out;
	}

	private struct function askForKeys(required struct site, required boolean test) output="false" hint="What a site says about its keys, or { problem }." {
		var token = siteToken(arguments.site);
		var answer = {};
		var data = {};
		var code = 0;
		if (not len(token)) {
			return { "problem": "no sites token (Edit, above)" };
		}
		if (not safeForKeys(arguments.site.url)) {
			return { "problem": "its address isn't https" };
		}
		try {
			cfhttp(method = "get", url = arguments.site.url & "/api/v1/index.cfm?route=/keys" & (arguments.test ? "&test=1" : ""), timeout = arguments.test ? 180 : 20, redirect = false, throwOnError = false, result = "answer") {
				cfhttpparam(type = "header", name = "Authorization", value = "Bearer " & token);
				cfhttpparam(type = "header", name = "User-Agent", value = "Mozilla/5.0 (compatible; Galaxie-Sites/1)");
			}
			code = val(left(answer.statusCode ?: "", 3));
			if (code eq 200) {
				data = deserializeJSON(toString(answer.fileContent));
				if (isStruct(data) and isStruct(data.data ?: "") and isArray(data.data.keys ?: "")) {
					return data.data;
				}
			}
		} catch (any e) {
			return { "problem": "it doesn't answer" };
		}
		if (listFind("401,403", code)) {
			return { "problem": "it refused the sites token (#code#)" };
		}
		if (code eq 404) {
			return { "problem": "its build is too old for this" };
		}
		return { "problem": code ? "it answers #code#" : "it doesn't answer" };
	}

	public string function checkKeySend(required string key, required string value, required string siteIds) output="false" hint="Empty when a new key may be sent, otherwise why not. Before the second step, so a slip doesn't use it up." {
		var item = siteKeys().findKey(arguments.key);
		if (structIsEmpty(item)) {
			return "Pick the key to replace.";
		}
		if (not arrayLen(pickedSites(arguments.siteIds))) {
			return "Tick at least one site.";
		}
		return siteKeys().checkValue(item, arguments.value);
	}

	private array function pickedSites(required string siteIds) output="false" {
		var out = [];
		var site = {};
		for (site in keySites()) {
			if (listFind(arguments.siteIds, site.id)) {
				arrayAppend(out, site);
			}
		}
		return out;
	}

	public struct function sendKey(required string key, required string value, required string siteIds, required string by) output="false" hint="Sends a new key to the sites picked, one after another. { success, message, results: [{ name, success, result, message }] }. The caller has checked checkKeySend and the second step." {
		var out = { "success": true, "message": "", "results": [] };
		var site = {};
		var done = {};
		var good = 0;
		for (site in pickedSites(arguments.siteIds)) {
			try {
				done = isThisBlog(site.url) ? siteKeys().replaceKey(arguments.key, arguments.value, arguments.by) : sendKeyTo(site, arguments.key, trim(arguments.value));
			} catch (any e) {
				done = { "success": false, "result": "refused", "message": "Something went wrong on this blog, so look at that site's key before you rely on it." };
			}
			good = good + (done.success ? 1 : 0);
			arrayAppend(out.results, { "name": site.name, "success": javaCast("boolean", done.success), "result": done.result, "message": left(replace(done.message, trim(arguments.value), "(key)", "all"), 500) });
			cflog(file = "galaxieSiteKeys", type = done.success ? "information" : "warning", text = (request.galaxieLogSite ?: "") & "Sites window, #arguments.by#: #arguments.key# to #site.name#: #done.result#");
		}
		out["success"] = good eq arrayLen(out.results);
		if (good) {
			out["message"] = "Replaced on #good# of #arrayLen(out.results)# site#arrayLen(out.results) eq 1 ? '' : 's'#." & (out.success ? "" : " The rest kept the old key, unless the line below says otherwise.");
		} else {
			out["message"] = "The key wasn't replaced on any site. Each kept its old one, unless its line below says otherwise.";
		}
		return out;
	}

	private struct function sendKeyTo(required struct site, required string key, required string value) output="false" {
		var token = siteToken(arguments.site, "keysToken");
		var answer = {};
		var data = {};
		var code = 0;
		if (not safeForKeys(arguments.site.url)) {
			return { "success": false, "result": "refused", "message": "Not sent: its address isn't https." };
		}
		if (not len(token)) {
			return { "success": false, "result": "refused", "message": "Not sent: there's no Keys token for it (Edit, above)." };
		}
		try {
			cfhttp(method = "post", url = arguments.site.url & "/api/v1/index.cfm?route=/keys/" & arguments.key, timeout = 90, redirect = false, throwOnError = false, charset = "utf-8", result = "answer") {
				cfhttpparam(type = "header", name = "Authorization", value = "Bearer " & token);
				cfhttpparam(type = "header", name = "User-Agent", value = "Mozilla/5.0 (compatible; Galaxie-Sites/1)");
				// Not named "value": Application.cfc rejectBadInput on Lucee then takes it for the method name, and refuses a long one.
				cfhttpparam(type = "formfield", name = "newKey", value = arguments.value);
			}
			code = val(left(answer.statusCode ?: "", 3));
			data = isJSON(toString(answer.fileContent ?: "")) ? deserializeJSON(toString(answer.fileContent)) : {};
		} catch (any e) {
			code = 0;
		}
		if (code eq 200 and isStruct(data) and isStruct(data.data ?: "")) {
			return { "success": true, "result": listFind("tested,saved", data.data.result ?: "") ? data.data.result : "saved", "message": left(toString(data.data.message ?: "Saved."), 400) };
		}
		if (code and isStruct(data) and isStruct(data.error ?: "")) {
			return { "success": false, "result": (data.error.code ?: "") eq "key_kept" ? "kept" : "refused", "message": left(toString(data.error.message ?: ""), 400) };
		}
		return { "success": false, "result": "refused", "message": code ? "It answered #code#. Its key wasn't replaced." : "It didn't answer in time, so it isn't known whether its key was replaced. Press Show the keys to see." };
	}

	// ********************************************************************************************
	//	Agents and remote jobs (multi-site management, 2026-12-22; plan: Managing every server from one place)
	//	Each server runs  galaxie-release agent  every minute. It asks this blog for jobs with its own agent token
	//	(api/sitesAgent.cfm), runs them with its local commands and posts the result back. A job only names an action
	//	(check, apply a build, roll back), a site and a build tag, never a command, and each server decides for itself
	//	what it lets a job do (remote = off, check or apply in its sites.conf) and checks that a build is signed. This blog
	//	holds no server password; it keeps only the hash of each agent token.
	// ********************************************************************************************

	public struct function addAgent(required string server) output="false" hint="A server that may fetch jobs. The token is returned once and only its hash is kept. { success, message, token, id }" {
		var list = {};
		var agent = {};
		var name = trim(arguments.server);
		var token = "";
		if (not reFind("^[A-Za-z0-9][A-Za-z0-9._-]{0,39}$", name)) {
			return { "success": false, "message": "Give the server a short name: letters, digits, dots, dashes and underscores, such as GA." };
		}
		token = "gxa_" & lCase(replace(createUUID(), "-", "", "all")) & lCase(left(hash(generateSecretKey("AES") & createUUID(), "SHA-256"), 24));
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			list = readList();
			for (agent in list.agents) {
				if (agent.server eq name) {
					return { "success": false, "message": "There's already an agent for #name#. Remove it first to make a new token." };
				}
			}
			agent = { "id": "a" & lCase(left(replace(createUUID(), "-", "", "all"), 12)), "server": name, "tokenHash": hash(token, "SHA-256"), "added": isoNow() };
			arrayAppend(list.agents, agent);
			writeList(list);
		}
		return { "success": true, "message": "The agent for #name# is added. Copy its token now: it isn't shown again.", "token": token, "id": agent.id };
	}

	public struct function removeAgent(required string id) output="false" hint="The server's token stops working at once, and its waiting jobs are dropped." {
		var list = {};
		var kept = [];
		var agent = {};
		var name = "";
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			list = readList();
			for (agent in list.agents) {
				if (agent.id eq arguments.id) { name = agent.server; } else { arrayAppend(kept, agent); }
			}
			if (len(name)) {
				list["agents"] = kept;
				writeList(list);
				dropJobs(arguments.id, "the agent was removed");
			}
		}
		return len(name) ? { "success": true, "message": "The agent for #name# is removed: its token no longer works." } : { "success": false, "message": "That agent isn't there any more." };
	}

	public struct function findAgent(required string token) output="false" hint="The agent whose token this is, or empty." {
		var agent = {};
		var wanted = "";
		if (not reFind("^gxa_[a-f0-9]{56}$", arguments.token)) {
			return {};
		}
		wanted = hash(arguments.token, "SHA-256");
		for (agent in readList().agents) {
			if (compare(agent.tokenHash, wanted) eq 0) {
				return agent;
			}
		}
		return {};
	}

	public void function agentHello(required struct agent, required string sitesText, string address = "") output="false" hint="What the agent reports each minute: the sites in its sites.conf (no folders), their release and what remote jobs may do there." {
		var state = {};
		var sites = [];
		var line = "";
		var f = [];
		for (line in listToArray(arguments.sitesText, chr(10))) {
			f = listToArray(trim(line), "|", true);
			if (arrayLen(f) gte 6 and reFind("^[A-Za-z0-9_-]{1,60}$", f[1])) {
				arrayAppend(sites, { "name": f[1], "url": left(f[2], 300), "channel": left(f[3], 10), "order": val(f[4]), "release": left(f[5], 60), "remote": listFind("off,check,apply", f[6]) ? f[6] : "off" });
			}
			if (arrayLen(sites) gte 100) { break; }
		}
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			state = readState();
			state.agents[arguments.agent.id] = { "lastSeen": isoNow(), "address": left(arguments.address, 60), "sites": sites };
			writeState(state);
		}
	}

	public struct function queueJob(required string agentId, required string site, required string action, string tag = "", string by = "") output="false" hint="A job for one site on one server: check, apply a build, or roll back. { success, message }" {
		var list = readList();
		var state = readState();
		var agent = {};
		var found = {};
		var s = {};
		var jobs = {};
		var job = {};
		for (agent in list.agents) {
			if (agent.id eq arguments.agentId) { found = agent; }
		}
		if (structIsEmpty(found)) {
			return { "success": false, "message": "That server's agent isn't there any more." };
		}
		if (not listFind("check,apply,rollback,promote", arguments.action)) {
			return { "success": false, "message": "A job is check, apply, rollback or promote (promote: galaxieblog.org's own server only)." };
		}
		if (arguments.action neq "rollback" and not reFind("^[A-Za-z0-9._-]{1,60}$", arguments.tag)) {
			return { "success": false, "message": "Which build? For example build-20261222c." };
		}
		// Only a site the agent reported, and only what that server allows (it checks again itself).
		if (not structKeyExists(state.agents, found.id)) {
			return { "success": false, "message": "#found.server#'s agent hasn't reported yet, so its sites aren't known." };
		}
		for (s in state.agents[found.id].sites) {
			if (s.name eq arguments.site) {
				if (s.remote eq "off" or (s.remote eq "check" and arguments.action neq "check")) {
					return { "success": false, "message": "#found.server# doesn't let remote jobs #arguments.action# #s.name# (remote = #s.remote# in its sites.conf)." };
				}
				cflock(name = lockName(), type = "exclusive", timeout = 20) {
					jobs = readJobs();
					for (job in jobs.jobs) {
						if (job.agentId eq found.id and job.site eq s.name and listFind("queued,running", job.status)) {
							return { "success": false, "message": "#s.name# on #found.server# already has a job waiting or running." };
						}
					}
					job = { "id": "j" & lCase(left(replace(createUUID(), "-", "", "all"), 12)), "agentId": found.id, "server": found.server, "site": s.name, "action": arguments.action,
						"tag": arguments.action eq "rollback" ? "" : arguments.tag, "by": left(arguments.by, 60), "at": isoNow(), "status": "queued", "startedAt": "", "finishedAt": "", "rc": "", "output": "" };
					arrayPrepend(jobs.jobs, job);
					while (arrayLen(jobs.jobs) gt 50) { arrayDeleteAt(jobs.jobs, arrayLen(jobs.jobs)); }
					writeJobs(jobs);
				}
				return { "success": true, "id": job.id, "message": "Queued: #arguments.action# #s.name# on #found.server#. Its agent picks it up within a minute." };
			}
		}
		return { "success": false, "message": "#found.server#'s agent doesn't report a site called #arguments.site#." };
	}

	public string function agentJobs(required struct agent) output="false" hint="The jobs waiting for this agent, oldest first, one per line: job <tab> id <tab> site <tab> action <tab> tag. A job that waited more than 30 minutes is dropped instead." {
		var jobs = {};
		var job = {};
		var out = [];
		var i = 0;
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			jobs = readJobs();
			for (i = arrayLen(jobs.jobs); i gte 1; i--) {
				job = jobs.jobs[i];
				if (job.agentId eq arguments.agent.id and job.status eq "queued") {
					if (dateDiff("n", parseIso(job.at), now()) gt 30) {
						jobs.jobs[i]["status"] = "expired";
						jobs.jobs[i]["output"] = "Not picked up within 30 minutes, so it was dropped. Queue it again if it's still wanted.";
					} else {
						arrayAppend(out, "job" & chr(9) & job.id & chr(9) & job.site & chr(9) & job.action & chr(9) & job.tag);
					}
				}
			}
			writeJobs(jobs);
		}
		return arrayToList(out, chr(10));
	}

	public boolean function agentJobStart(required struct agent, required string id) output="false" hint="The agent starts a job: true when it was still waiting (it is then running), false otherwise." {
		var jobs = {};
		var i = 0;
		var ok = false;
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			jobs = readJobs();
			for (i = 1; i lte arrayLen(jobs.jobs); i++) {
				if (jobs.jobs[i].id eq arguments.id and jobs.jobs[i].agentId eq arguments.agent.id and jobs.jobs[i].status eq "queued") {
					jobs.jobs[i]["status"] = "running";
					jobs.jobs[i]["startedAt"] = isoNow();
					ok = true;
				}
			}
			if (ok) { writeJobs(jobs); }
		}
		return ok;
	}

	public boolean function agentJobResult(required struct agent, required string id, required string rc, string output = "") output="false" hint="The agent's result: rc 0 done, 3 refused by the server, anything else failed." {
		var jobs = {};
		var i = 0;
		var ok = false;
		cflock(name = lockName(), type = "exclusive", timeout = 20) {
			jobs = readJobs();
			for (i = 1; i lte arrayLen(jobs.jobs); i++) {
				if (jobs.jobs[i].id eq arguments.id and jobs.jobs[i].agentId eq arguments.agent.id and listFind("queued,running", jobs.jobs[i].status)) {
					jobs.jobs[i]["status"] = arguments.rc eq "0" ? "done" : (arguments.rc eq "3" ? "refused" : "failed");
					jobs.jobs[i]["rc"] = left(arguments.rc, 5);
					jobs.jobs[i]["finishedAt"] = isoNow();
					jobs.jobs[i]["output"] = right(arguments.output, 20000);
					ok = true;
				}
			}
			if (ok) { writeJobs(jobs); }
		}
		return ok;
	}

	public struct function getAgents() output="false" hint="The agents with what each last reported, and the newest jobs." {
		var list = readList();
		var state = readState();
		var out = [];
		var agent = {};
		var seen = {};
		for (agent in list.agents) {
			seen = structKeyExists(state.agents, agent.id) ? state.agents[agent.id] : { "lastSeen": "", "address": "", "sites": [] };
			arrayAppend(out, { "id": agent.id, "server": agent.server, "added": agent.added, "lastSeen": seen.lastSeen, "address": seen.address, "sites": seen.sites,
				"late": not len(seen.lastSeen) or dateDiff("n", parseIso(seen.lastSeen), now()) gt 5 });
		}
		return { "agents": out, "jobs": readJobs().jobs };
	}

	private void function dropJobs(required string agentId, required string why) output="false" {
		var jobs = readJobs();
		var i = 0;
		for (i = 1; i lte arrayLen(jobs.jobs); i++) {
			if (jobs.jobs[i].agentId eq arguments.agentId and jobs.jobs[i].status eq "queued") {
				jobs.jobs[i]["status"] = "expired";
				jobs.jobs[i]["output"] = arguments.why;
			}
		}
		writeJobs(jobs);
	}

	private struct function readJobs() output="false" {
		var data = readJson(variables.jobsFile);
		return { "jobs": (structKeyExists(data, "jobs") and isArray(data.jobs)) ? data.jobs : [] };
	}

	private void function writeJobs(required struct jobs) output="false" {
		writeJson(variables.jobsFile, arguments.jobs);
	}

	public boolean function taskExists() output="false" hint="Whether the 5-minute task is on this server (the window warns when it isn't, eg when the ColdFusion scheduler isn't working)." {
		var tasks = "";
		try {
			cfschedule(action = "list", result = "tasks");
			return queryExecute("SELECT Task FROM tasks WHERE Task = :name", { name = { value = taskName(), cfsqltype = "cf_sql_varchar" } }, { dbtype = "query" }).recordCount gt 0;
		} catch (any e) {
			return false;
		}
	}

	// ********************************************************************************************
	//	Email
	// ********************************************************************************************

	private boolean function sendNotice(required struct site, required string kind, required struct result, string since = "") output="false" hint="One email when a site goes down, one when it comes back, to the blog's email address. false when it couldn't be sent." {
		var to = "";
		var subject = "";
		var body = "";
		try {
			to = trim(application.BlogDbObj.getBlogEmail());
			if (not len(to)) {
				cflog(file = "galaxieBlogErrors", type = "error", text = (request.galaxieLogSite ?: "") & "Sites: #arguments.site.name# is #arguments.kind eq 'down' ? 'down' : 'back up'#, but the blog has no email address to tell (Blog Settings).");
				return true;
			}
			if (arguments.kind eq "down") {
				subject = "#arguments.site.name# is down";
				body = "<p><b>#encodeForHtml(arguments.site.name)#</b> (#encodeForHtml(arguments.site.url)#) has failed two checks in a row, since #encodeForHtml(isoToText(arguments.since))#: #encodeForHtml(arguments.result.problem)#.</p>"
					& "<p>You'll get one more email when it's back. The Sites window on #encodeForHtml(application.blogHostUrl)# shows the details.</p>";
			} else {
				subject = "#arguments.site.name# is back up";
				body = "<p><b>#encodeForHtml(arguments.site.name)#</b> (#encodeForHtml(arguments.site.url)#) answers again: its home page took #numberFormat(arguments.result.homeMs)# ms.</p>"
					& (len(arguments.since) ? "<p>It was down from #encodeForHtml(isoToText(arguments.since))# until #encodeForHtml(isoToText(arguments.result.checkedAt))#.</p>" : "");
			}
			body = createObject("component", application.rendererComponentPath).renderEmail(email = to, emailTitle = subject, emailTitleLink = application.blogHostUrl & "/admin/", emailBody = body);
			createObject("component", application.utilsComponentPath).mail(to = to, subject = subject, body = body, kind = "sites");
			return true;
		} catch (any e) {
			cflog(file = "galaxieBlogErrors", type = "error", text = (request.galaxieLogSite ?: "") & "Sites: the #arguments.kind# email for #arguments.site.name# could not be sent: #e.message#");
			return false;
		}
	}

	// ********************************************************************************************
	//	The scheduled task
	// ********************************************************************************************

	public string function taskName() output="false" {
		return "galaxieSitesWatch" & application.BlogDbObj.getBlogId();
	}

	public void function ensureTask() output="false" hint="The 5-minute task that runs api/sitesWatch.cfm, made when the first site is added." {
		var tasks = "";
		var existing = "";
		try {
			cfschedule(action = "list", result = "tasks");
			existing = queryExecute("SELECT Task FROM tasks WHERE Task = :name", { name = { value = taskName(), cfsqltype = "cf_sql_varchar" } }, { dbtype = "query" });
			if (not existing.recordCount) {
				cfschedule(action = "update", task = taskName(), operation = "HTTPRequest", startDate = dateFormat(now()), startTime = timeFormat(now()), url = "#application.blogHostUrl#/api/sitesWatch.cfm", interval = "300");
			}
		} catch (any e) {
			cflog(file = "galaxieBlogErrors", type = "error", text = (request.galaxieLogSite ?: "") & "Sites: the 5-minute check task could not be made: #e.message#");
		}
	}

	public void function removeTask() output="false" {
		try {
			cfschedule(action = "delete", task = taskName());
		} catch (any e) {}
	}

	// ********************************************************************************************
	//	Files and the key
	// ********************************************************************************************

	private string function lockName() output="false" {
		return "galaxieSitesWatch_" & hash(variables.folder);
	}

	private struct function readList() output="false" {
		var data = readJson(variables.listFile);
		var site = {};
		var out = { "version": 1, "releasesUrl": "", "sites": [], "agents": [] };
		var agent = {};
		if (structKeyExists(data, "releasesUrl")) {
			out.releasesUrl = toString(data.releasesUrl);
		}
		if (structKeyExists(data, "sites") and isArray(data.sites)) {
			for (site in data.sites) {
				if (isStruct(site) and structKeyExists(site, "id") and structKeyExists(site, "name") and structKeyExists(site, "url")) {
					arrayAppend(out.sites, { "id": toString(site.id), "name": toString(site.name), "url": toString(site.url), "home": toString(site.home ?: ""), "server": toString(site.server ?: ""), "channel": toString(site.channel ?: "live"), "token": toString(site.token ?: ""), "keysToken": toString(site.keysToken ?: ""), "added": toString(site.added ?: "") });
				}
			}
		}
		if (structKeyExists(data, "agents") and isArray(data.agents)) {
			for (agent in data.agents) {
				if (isStruct(agent) and structKeyExists(agent, "id") and structKeyExists(agent, "server") and structKeyExists(agent, "tokenHash")) {
					arrayAppend(out.agents, { "id": toString(agent.id), "server": toString(agent.server), "tokenHash": toString(agent.tokenHash), "added": toString(agent.added ?: "") });
				}
			}
		}
		return out;
	}

	private void function writeList(required struct list) output="false" {
		writeJson(variables.listFile, arguments.list);
	}

	private struct function readState() output="false" {
		var data = readJson(variables.stateFile);
		return { "lastRun": toString(data.lastRun ?: ""), "sites": (structKeyExists(data, "sites") and isStruct(data.sites)) ? data.sites : {}, "agents": (structKeyExists(data, "agents") and isStruct(data.agents)) ? data.agents : {} };
	}

	private void function writeState(required struct state) output="false" {
		writeJson(variables.stateFile, arguments.state);
	}

	private struct function readJson(required string path) output="false" {
		var data = {};
		try {
			if (fileExists(arguments.path)) {
				data = deserializeJSON(fileRead(arguments.path, "utf-8"));
			}
		} catch (any e) {
			cflog(file = "galaxieBlogErrors", type = "error", text = (request.galaxieLogSite ?: "") & "Sites: #getFileFromPath(arguments.path)# could not be read: #e.message#");
			data = {};
		}
		return isStruct(data) ? data : {};
	}

	private void function writeJson(required string path, required struct data) output="false" hint="Written to a new file and moved over the old one, so a reader never sees half a file." {
		var temp = arguments.path & "." & createUUID() & ".tmp";
		fileWrite(temp, serializeJSON(arguments.data), "utf-8");
		if (fileExists(arguments.path)) {
			fileDelete(arguments.path);
		}
		fileMove(temp, arguments.path);
	}

	private string function siteToken(required struct site, string which = "token") output="false" hint="The site's sites token, or its Keys token (which = keysToken), or empty." {
		var kept = structKeyExists(arguments.site, arguments.which) ? arguments.site[arguments.which] : "";
		if (left(kept, 5) neq "enc1:") {
			return "";
		}
		try {
			return decrypt(mid(kept, 6, len(kept)), encryptionKey(), "AES/CBC/PKCS5Padding", "Base64");
		} catch (any e) {
			return "";
		}
	}

	private string function encryptionKey() output="false" hint="[sites] encryptionKey in galaxie.ini.cfm, made the first time it's needed." {
		var key = "";
		if (structKeyExists(variables, "key") and len(variables.key)) {
			return variables.key;
		}
		key = trim(getProfileString(application.blogIniPath, "sites", "encryptionKey"));
		if (not len(key)) {
			key = generateSecretKey("AES");
			setProfileString(application.blogIniPath, "sites", "encryptionKey", key);
			if (trim(getProfileString(application.blogIniPath, "sites", "encryptionKey")) neq key) {
				throw(message = "The sites token couldn't be kept: galaxie.ini.cfm can't be written.");
			}
		}
		variables.key = key;
		return key;
	}

	private string function buildKey(required string build) output="false" hint="A build without its tag's build- in front, so the two forms compare." {
		return reReplaceNoCase(trim(arguments.build), "^build-", "");
	}

	private string function isoNow() output="false" {
		return dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd'T'HH:nn:ss'Z'");
	}

	private date function parseIso(required string value) output="false" hint="An isoNow() value as a local date and time." {
		var v = reReplace(arguments.value, "[TZ]", " ", "all");
		return dateConvert("utc2local", parseDateTime(trim(v)));
	}

	private string function isoToText(required string value) output="false" {
		return len(arguments.value) ? replace(replace(arguments.value, "T", " "), "Z", " UTC") : "";
	}

}
