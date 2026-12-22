/*
	Visitor locations (2026-12-16, owner; the proposal "Visitor locations plugin"). Where each visitor's IP address is - country,
	region and city, and the coordinates when the owner turns that on - looked up on the blog's own server from the free DB-IP Lite
	database (CC BY 4.0, https://db-ip.com). No visitor's address is sent anywhere. Each address is looked up once, when it is first
	logged (Visitors.cfc saveIpAddress, through Plugins.cfc geo), so pages don't get slower.

	The database is never in git or a release package. The plugin downloads it from DB-IP's fixed address
	(https://download.db-ip.com/free/dbip-city-lite-YYYY-MM.mmdb.gz) when it's turned on, when Update now is pressed and, once a
	day, when a new month's file is out. When the server can't download (a host that blocks it), the owner uploads the file with
	Files to plugins/geolocation/data/ (a data file: it works with code uploads off), and the plugin picks it up within a minute.
	It keeps the file in its data folder (Plugins.cfc dataFolder: outside the blog's folder when the server allows it).

	A new file is unpacked under a temporary name, opened and tested before it replaces the old one, so a bad download never stops
	lookups. Files are named by month; the reader is switched to the new one and the old one deleted (on Windows a file that was
	read can stay locked for a while: it is deleted on a later minute).

	Reading the .mmdb: MaxMind's DB Reader for Java (lib/maxmind-db-3.2.0.jar, Apache 2.0, Java 11 or later), loaded with a class
	loader of the plugin's own (plugin.javaClass), on Adobe ColdFusion, Lucee and BoxLang alike. One reader is shared by every
	request (it is thread-safe) and kept in application.galaxieGeo.
*/
component output="false" {

	variables.credit = { "text": "IP Geolocation by DB-IP", "url": "https://db-ip.com" };
	variables.readerClass = "com.maxmind.db.Reader";
	variables.downloadHost = "https://download.db-ip.com/free/";
	variables.helpUrl = "https://galaxieblog.org/visitor-locations";
	// Addresses to try a new file with: one of them must have a country, or the file isn't used.
	variables.testAddresses = ["8.8.8.8", "1.1.1.1", "9.9.9.9", "81.2.69.160", "2001:4860:4860::8888"];
	variables.backfillBatch = 500;

	// ********************************************************************************************
	//	What Galaxie calls
	// ********************************************************************************************

	public void function onEnable(required any plugin) {
		var javaVersion = val(listFirst(createObject("java", "java.lang.System").getProperty("java.specification.version"), "."));
		if (javaVersion lt 11) {
			throw(message="Visitor locations needs Java 11 or later; this server runs Java " & javaVersion & ".");
		}
		// The reader library loads (the jar is in lib/), or the plugin stays off with the reason.
		arguments.plugin.javaClass(variables.readerClass);
		arguments.plugin.dataFolder();
		arguments.plugin.inboxFolder();
		// The first download starts within a minute.
		if (not len(currentFile(arguments.plugin))) {
			arguments.plugin.setSetting("updateRequested", "1");
		}
	}

	public void function onLoad(required any plugin) {
		variables.plugin = arguments.plugin;
		arguments.plugin.every(1, "onTick");
	}

	public void function onDisable(required any plugin) {
		closeReader();
	}

	public void function setPlugin(required any plugin) {
		variables.plugin = arguments.plugin;
	}

	/**
	 * @hint Where an IP address is: { countryCode, country, region, city, latitude, longitude, source }, as the owner chose to keep
	 * it. { source } alone when the database has no answer (a private address), so it isn't looked up again; {} when there is no
	 * database yet. Called by Plugins.cfc geo(); fast (the file is memory-mapped).
	 */
	public struct function geoLookup(required string ip, any plugin = "") {
		var geo = state();
		var record = "";
		var place = {};
		var value = "";
		if (isSimpleValue(geo.reader)) {
			if (not isObject(arguments.plugin)) {
				return {};
			}
			openReader(arguments.plugin);
			geo = state();
			if (isSimpleValue(geo.reader)) {
				return {};
			}
		}
		record = lookup(geo.reader, arguments.ip);
		place = { "source": geo.source };
		if (isSimpleValue(record)) {
			return place;
		}
		value = item(record, "country");
		place["countryCode"] = text(item(value, "iso_code"));
		place["country"] = englishName(value);
		if (geo.keep eq "city") {
			value = item(record, "subdivisions");
			place["region"] = not isSimpleValue(value) and value.size() gt 0 ? englishName(value.get(javaCast("int", 0))) : "";
			place["city"] = englishName(item(record, "city"));
			if (geo.coordinates) {
				value = item(record, "location");
				place["latitude"] = text(item(value, "latitude"));
				place["longitude"] = text(item(value, "longitude"));
			}
		}
		return place;
	}

	public struct function geoCredit() {
		return variables.credit;
	}

	/**
	 * @hint Every minute: a file the owner uploaded with Files, an update that's asked for or due, the next batch of past visitors,
	 * place names saved with a question mark, and old files left to delete.
	 */
	public void function onTick(required any plugin) {
		variables.plugin = arguments.plugin;
		try {
			takeUploadedFile();
		} catch (any uploadError) {
			fail("The file uploaded in the File Manager couldn't be used: " & uploadError.message);
		}
		if (variables.plugin.getSetting("updateRequested", "") eq "1" or dailyCheckDue()) {
			startUpdate();
		}
		if (variables.plugin.getSetting("backfill", "") eq "1") {
			try {
				application.blog.visitors.fillLocations(variables.backfillBatch);
				pastBatchRan();
				if (not application.blog.visitors.countWithoutLocation()) {
					variables.plugin.setSetting("backfill", "");
					variables.plugin.log("Looked up every past visitor.");
				}
			} catch (any backfillError) {
				pastBatchRan(backfillError.message);
				variables.plugin.log("Looking up past visitors: " & backfillError.message, "error");
			}
		}
		repairPlaceNames();
		deleteOldFiles();
	}

	private void function repairPlaceNames() hint="Places saved with a ? instead of a letter (2026-12-22, owner): looked up again, a batch a minute, then once a day (models/services/PlaceNames.cfc)." {
		var message = "";
		try {
			if (application.blog.getPlaceNames().isDue()) {
				message = application.blog.getPlaceNames().repair(variables.backfillBatch);
				if (len(message)) {
					variables.plugin.log(message);
				}
			}
		} catch (any repairError) {
			variables.plugin.log("Looking up place names with a question mark: " & repairError.message, "error");
		}
	}

	public struct function adminAction(required string action, required struct data, required any plugin) {
		variables.plugin = arguments.plugin;
		switch (arguments.action) {
			case "save":
				return saveSettings(arguments.data);
			case "update":
				// At once (2026-12-16), not with the next minute's timer: the card shows how it goes.
				startUpdate();
				return { "success": true, "progress": getProgress() };
			case "progress":
				// Asked for and not started yet (the plugin was just turned on, or City/Country was changed): start it now.
				if (variables.plugin.getSetting("updateRequested", "") eq "1") {
					startUpdate();
				}
				return { "success": true, "progress": getProgress() };
			case "check":
				request.galaxieGeoCheckNow = true;
				try {
					if (takeUploadedFile()) {
						return { "success": true, "message": "The uploaded file is in use: " & currentFile(variables.plugin) & "." };
					}
				} catch (any checkError) {
					fail("The file uploaded in the File Manager couldn't be used: " & checkError.message);
					return { "success": false, "message": checkError.message };
				}
				return { "success": false, "message": "There's no .mmdb or .mmdb.gz file in plugins/geolocation/data/ yet." };
			case "backfill":
				application.galaxieGeoPast = { "since": now(), "last": "", "gap": 0, "error": "" };
				variables.plugin.setSetting("backfillTotal", application.blog.visitors.countWithoutLocation());
				variables.plugin.setSetting("backfill", "1");
				return { "success": true, "past": getPast() };
			case "past":
				return { "success": true, "past": getPast() };
			case "clear":
				application.blog.visitors.clearLocations();
				variables.plugin.setSetting("backfill", "");
				return { "success": true, "message": "Removed every location.", "past": getPast() };
			case "status":
				return { "success": true, "status": getStatus() };
		}
		return { "success": false, "message": "Visitor locations doesn't know " & arguments.action & "." };
	}

	// ********************************************************************************************
	//	The card (settings.cfm)
	// ********************************************************************************************

	public struct function getStatus() {
		var file = currentFile(variables.plugin);
		var folder = variables.plugin.dataFolder();
		var bytes = len(file) and fileExists(folder & file) ? getFileInfo(folder & file).size : 0;
		var withLocation = 0;
		var withoutLocation = 0;
		// Before the update has added the columns, the counts can't be read: the card still shows.
		try {
			withLocation = application.blog.visitors.countWithLocation();
			withoutLocation = application.blog.visitors.countWithoutLocation();
		} catch (any countError) {}
		return {
			"file": file,
			"bytes": bytes,
			"folder": folder,
			"inbox": "plugins/" & variables.plugin.getName() & "/data",
			// Whether the server could make it: not when the plugin's folder belongs to someone else (files put there as root).
			"inboxReady": directoryExists(variables.plugin.inboxFolder()),
			"edition": edition(),
			"keep": variables.plugin.getSetting("keep", "city"),
			"coordinates": variables.plugin.getSetting("coordinates", "") eq "1",
			"autoUpdate": variables.plugin.getSetting("autoUpdate", "1") eq "1",
			"lastCheck": variables.plugin.getSetting("lastCheck", ""),
			"lastResult": variables.plugin.getSetting("lastResult", ""),
			"lastError": variables.plugin.getSetting("lastError", ""),
			"updating": variables.plugin.getSetting("updateRequested", "") eq "1" or isUnfinished(),
			"backfill": variables.plugin.getSetting("backfill", "") eq "1",
			"withoutLocation": withoutLocation,
			"withLocation": withLocation,
			"placesWaiting": application.blog.getPlaceNames().getState().waiting,
			"timersRunning": variables.plugin.timersRunning(),
			"credit": variables.credit,
			"helpUrl": variables.helpUrl
		};
	}

	private struct function saveSettings(required struct data) {
		var wanted = lCase(toString(arguments.data.edition ?: "city")) eq "country" ? "country" : "city";
		var changedEdition = wanted neq edition();
		var hadCoordinates = variables.plugin.getSetting("coordinates", "") eq "1";
		var coordinates = isBoolean(arguments.data.coordinates ?: "") and arguments.data.coordinates;
		variables.plugin.setSetting("edition", wanted);
		variables.plugin.setSetting("keep", lCase(toString(arguments.data.keep ?: "city")) eq "country" ? "country" : "city");
		variables.plugin.setSetting("coordinates", coordinates ? "1" : "");
		variables.plugin.setSetting("autoUpdate", isBoolean(arguments.data.autoUpdate ?: "") and not arguments.data.autoUpdate ? "0" : "1");
		if (hadCoordinates and not coordinates) {
			application.blog.visitors.clearCoordinates();
		}
		forgetSettings();
		if (changedEdition) {
			variables.plugin.setSetting("updateRequested", "1");
			return { "success": true, "message": "Saved. The " & (wanted eq "city" ? "City" : "Country") & " Lite file is downloading now.", "downloading": true };
		}
		return { "success": true, "message": "Saved. It applies to addresses logged from now on." };
	}

	// ********************************************************************************************
	//	Getting the file
	// ********************************************************************************************

	private boolean function dailyCheckDue() {
		var last = variables.plugin.getSetting("lastCheck", "");
		if (variables.plugin.getSetting("autoUpdate", "1") neq "1" or not len(currentFile(variables.plugin))) {
			return false;
		}
		return not isDate(last) or dateDiff("h", parseDateTime(last), now()) ge 24;
	}

	/**
	 * @hint How the download is going (2026-12-16, owner: "a status indicator showing the download completion"): kept in memory by
	 * runUpdate(), read every second by the card. { id, stage: connecting, downloading, unpacking, testing, done or failed, bytes,
	 * total, moved: when it last got further, message }.
	 */
	private struct function progressNow() {
		return isStruct(application.galaxieGeoProgress ?: "") ? application.galaxieGeoProgress : { "id": "", "stage": "", "bytes": 0, "total": 0, "moved": now(), "message": "" };
	}

	// Not ended, whether it still gets further or not.
	private boolean function isUnfinished() {
		return listFind("connecting,downloading,unpacking,testing", progressNow().stage) gt 0;
	}

	// Nothing has happened for a minute (a server that blocks downloads is noticed sooner: Plugins.cfc download gives up by itself).
	private boolean function isStuck() {
		return isUnfinished() and dateDiff("s", progressNow().moved, now()) ge 60;
	}

	private boolean function isRunning() {
		return isUnfinished() and not isStuck();
	}

	public struct function getProgress() {
		var progress = progressNow();
		var stuck = isStuck();
		var file = currentFile(variables.plugin);
		var why = { "connecting": "The server hasn't reached download.db-ip.com. A firewall may be blocking it.", "downloading": "DB-IP stopped sending the file.",
			"unpacking": "The file can't be unpacked in " & variables.plugin.dataFolder() & ". The disk may be full.", "testing": "The new file is taking too long to open." };
		return {
			"stage": stuck ? "stuck" : progress.stage,
			"running": isRunning(),
			"bytes": progress.bytes,
			"total": progress.total,
			"message": stuck ? "It looks stuck: nothing has happened for " & dateDiff("n", progress.moved, now()) & " min. " & why[progress.stage] & " You can press Update now to try again." : progress.message,
			"file": file,
			"size": len(file) and fileExists(variables.plugin.dataFolder() & file) ? getFileInfo(variables.plugin.dataFolder() & file).size : 0
		};
	}

	/**
	 * @hint How far Look up past visitors is (2026-12-17, owner: "a progress bar here too"). The minute timer does a batch at a time, so
	 * secondsLeft is the batches left times the time between the last two (a minute until that's known), and late is true when they
	 * come slower than the timer should: then the blog's recurring task isn't running, and page views start the batches.
	 */
	public struct function getPast() {
		var past = pastState();
		var running = variables.plugin.getSetting("backfill", "") eq "1";
		var remaining = application.blog.visitors.countWithoutLocation();
		var total = val(variables.plugin.getSetting("backfillTotal", "0"));
		var waited = dateDiff("s", isDate(past.last) ? past.last : past.since, now());
		var late = past.gap gt 100 or waited gt 100;
		// Until two batches have run: a minute, or the three minutes page views wait for the timer.
		var gap = max(past.gap gt 0 ? past.gap : 60, late ? 180 : 0);
		// Started before this was counted, or more were added than there were.
		if (running and total lt remaining) {
			total = remaining;
			variables.plugin.setSetting("backfillTotal", total);
		}
		return {
			"running": running,
			"total": total,
			"remaining": remaining,
			"done": max(0, total - remaining),
			"withLocation": application.blog.visitors.countWithLocation(),
			"batch": variables.backfillBatch,
			"nextIn": max(0, gap - waited),
			"secondsLeft": max(0, ceiling(remaining / variables.backfillBatch) * gap - min(waited, gap)),
			"late": late,
			"error": past.error
		};
	}

	private struct function pastState() {
		if (not structKeyExists(application, "galaxieGeoPast")) {
			application.galaxieGeoPast = { "since": now(), "last": "", "gap": 0, "error": "" };
		}
		return application.galaxieGeoPast;
	}

	private void function pastBatchRan(string error = "") {
		var past = pastState();
		past.gap = isDate(past.last) ? dateDiff("s", past.last, now()) : 0;
		past.last = now();
		past.error = arguments.error;
	}

	private void function step(required struct progress, required string stage, string message = "") {
		arguments.progress.message = arguments.message;
		arguments.progress.moved = now();
		arguments.progress.stage = arguments.stage;
	}

	/**
	 * @hint Starts the update in a thread of its own, so a download of a few minutes doesn't hold up the other plugins' timers.
	 */
	private void function startUpdate() {
		lock name="galaxieGeoUpdate_#application.applicationName#" type="exclusive" timeout="10" {
			if (isRunning()) {
				// What was asked for while one runs (the other edition) is started when this one has ended.
				return;
			}
			// One that got stuck stops by itself if it ever wakes up.
			if (isUnfinished()) {
				application.galaxieGeoProgress.cancelled = true;
			}
			application.galaxieGeoProgress = { "id": lCase(left(replace(createUUID(), "-", "", "all"), 8)), "stage": "connecting", "bytes": 0, "total": 0, "moved": now(), "message": "" };
		}
		variables.plugin.setSetting("updateRequested", "");
		variables.plugin.setSetting("lastCheck", isoStamp(now()));
		// The thread shares this component's variables (variables.plugin); nothing is passed as an attribute, which some engines copy.
		try {
			thread name="galaxieGeoUpdate_#replace(createUUID(), '-', '', 'all')#" action="run" {
				runUpdate();
			}
		} catch (any threadError) {
			// Adobe ColdFusion can't start a thread from a thread, and the minute's work runs in one when a page view starts it
			// (Plugins.cfc runTicksIfLate): the first download on GA never started (2026-12-16). That is in the background already,
			// so the download runs right here. The next minute's work of this plugin is skipped until it's done; the others' isn't.
			runUpdate();
		}
	}

	/**
	 * @hint Finds this month's file (or last month's, early in a month), and downloads it when it's newer than the one in use.
	 */
	public void function runUpdate() {
		var progress = progressNow();
		var problem = "";
		setting requesttimeout="1800";
		try {
			problem = getNewest(progress);
		} catch (any updateError) {
			problem = "The update failed: " & updateError.message;
		}
		if (structKeyExists(progress, "cancelled")) {
			return;
		}
		if (len(problem)) {
			try { fail(problem); } catch (any ignore) {}
			step(progress, "failed", problem);
		} else {
			step(progress, "done", variables.plugin.getSetting("lastResult", ""));
		}
	}

	private string function getNewest(required struct progress) hint="runUpdate()'s work. Returns what went wrong, or nothing." {
		var file = "";
		var candidate = "";
		var check = {};
		var got = {};
		var months = [now(), dateAdd("m", -1, now())];
		var when = "";
		for (when in months) {
			candidate = "dbip-" & edition() & "-lite-" & year(when) & "-" & two(month(when)) & ".mmdb";
			check = variables.plugin.http({ url: variables.downloadHost & candidate & ".gz", method: "HEAD", timeout: 20 });
			arguments.progress.moved = now();
			if (check.status eq 200) {
				file = candidate;
				break;
			}
			// No answer at all (ColdFusion calls a time-out 408): last month's address won't answer either.
			if (noAnswer(check.status)) {
				break;
			}
		}
		if (not len(file)) {
			return noAnswer(check.status) ? "DB-IP (download.db-ip.com) couldn't be reached" & (len(check.error ?: "") ? ": " & reReplace(check.error, "\.+$", "") : "") & ". If the server can't download, upload the file in the File Manager instead."
				: "DB-IP's file for this month isn't out yet (it answered " & check.status & ").";
		}
		// The same month under a second name (install) is the same file: without this it was downloaded again every day.
		if (file eq reReplace(currentFile(variables.plugin), "-[0-9a-f]{6}\.mmdb$", ".mmdb")) {
			done("Checked " & stamp(now()) & ": " & file & " is the newest.");
			return "";
		}
		step(arguments.progress, "downloading");
		// A name of its own for each try, so one that got stuck can't write in it.
		got = variables.plugin.download({ url: variables.downloadHost & file & ".gz", toFile: file & "-" & arguments.progress.id & ".gz.part", maxBytes: 300 * 1024 * 1024, timeout: 1500, progress: arguments.progress });
		if (len(got.error)) {
			return "The download didn't finish: " & got.error & " If the server can't download, upload the file in the File Manager instead.";
		}
		if (structKeyExists(arguments.progress, "cancelled")) {
			try { fileDelete(got.file); } catch (any cleanError) {}
			return "";
		}
		install(got.file, file, arguments.progress);
		return "";
	}

	private boolean function noAnswer(required numeric status) {
		return listFind("0,408", arguments.status) gt 0;
	}

	/**
	 * @hint A .mmdb or .mmdb.gz the owner put in plugins/geolocation/data/ with Files. Returns whether one was taken.
	 */
	public boolean function takeUploadedFile() {
		var inbox = variables.plugin.inboxFolder();
		var found = directoryList(inbox, false, "query", "*.mmdb*", "dateLastModified desc", "file");
		var name = "";
		var modified = "";
		var target = "";
		var row = "";
		for (row in found) {
			if (reFindNoCase("\.mmdb(\.gz)?$", row.name)) {
				name = row.name;
				modified = row.dateLastModified;
				break;
			}
		}
		if (not len(name)) {
			return false;
		}
		// A file still being written (an upload, or a copy by FTP) waits a minute, unless Check the file was pressed.
		if (dateDiff("s", modified, now()) lt 20 and not structKeyExists(request, "galaxieGeoCheckNow")) {
			return false;
		}
		target = reReplaceNoCase(name, "\.gz$", "");
		if (not reFindNoCase("^dbip-(city|country)-lite-\d{4}-\d{2}\.mmdb$", target)) {
			target = "uploaded-" & replace(replace(isoStamp(now()), " ", "-"), ":", "", "all") & ".mmdb";
		}
		install(inbox & name, target);
		// The kind that was uploaded is the kind that's checked each day, or a Country file would be replaced by the City file.
		if (reFindNoCase("^dbip-(city|country)-lite-", target)) {
			variables.plugin.setSetting("edition", lCase(listGetAt(target, 2, "-")));
		}
		return true;
	}

	/**
	 * @hint Unpacks (when it's .gz) and tests a new file, then puts it in use under its final name. The old one is deleted later.
	 */
	private void function install(required string source, required string finalName, struct progress = {}) {
		var folder = variables.plugin.dataFolder();
		var temp = folder & "incoming-" & replace(createUUID(), "-", "", "all") & ".mmdb.part";
		var test = "";
		var meta = "";
		try {
			if (reFindNoCase("\.gz(\.part)?$", arguments.source)) {
				step(arguments.progress, "unpacking");
				gunzip(arguments.source, temp, arguments.progress);
			} else {
				moveFile(arguments.source, temp);
			}
			// The same name again (the same month uploaded twice): a new name, so the file in use is never written over.
			while (fileExists(folder & arguments.finalName)) {
				arguments.finalName = reReplace(arguments.finalName, "(-[0-9a-f]{6})?\.mmdb$", "") & "-" & lCase(left(replace(createUUID(), "-", "", "all"), 6)) & ".mmdb";
			}
			// Its final name before it is opened (2026-12-16): Windows keeps a file that was opened locked for a while, also after
			// it is closed, so it couldn't be renamed after the test. It isn't in use until currentFile names it, below.
			step(arguments.progress, "testing");
			application.galaxieGeoInstalling = arguments.finalName;
			moveFile(temp, folder & arguments.finalName);
			test = openFile(folder & arguments.finalName);
			try {
				meta = test.getMetadata();
				if (not passesTest(test)) {
					throw(message="It doesn't look like an IP location database: none of the test addresses has a country.");
				}
			} finally {
				test.close();
			}
			variables.plugin.setSetting("currentFile", arguments.finalName);
		} catch (any installError) {
			// On Windows the refused file can still be locked: deleteOldFiles() takes it away on a later minute.
			for (var leftover in [temp, folder & arguments.finalName]) {
				if (fileExists(leftover)) {
					try { fileDelete(leftover); } catch (any cleanError) {}
				}
			}
			rethrow;
		} finally {
			structDelete(application, "galaxieGeoInstalling");
			if (fileExists(arguments.source)) {
				try { fileDelete(arguments.source); } catch (any cleanError) {}
			}
		}
		openReader(variables.plugin);
		done("In use since " & stamp(now()) & ": " & arguments.finalName
			& (isObject(meta) ? " (" & meta.getDatabaseType() & ", built " & stamp(meta.getBuildDate(), false) & ")" : "") & ".");
		variables.plugin.log("Now using " & arguments.finalName & ".");
	}

	private boolean function passesTest(required any reader) {
		var ip = "";
		var record = "";
		for (ip in variables.testAddresses) {
			record = lookup(arguments.reader, ip);
			if (len(text(item(item(record, "country"), "iso_code")))) {
				return true;
			}
		}
		return false;
	}

	private void function gunzip(required string source, required string target, struct progress = {}) {
		var input = createObject("java", "java.util.zip.GZIPInputStream").init(createObject("java", "java.io.FileInputStream").init(createObject("java", "java.io.File").init(arguments.source)), javaCast("int", 65536));
		var output = "";
		var part = "";
		if (fileExists(arguments.target)) {
			fileDelete(arguments.target);
		}
		try {
			// A File, not a path: BoxLang can't tell FileOutputStream(String) from FileOutputStream(File) apart.
			output = createObject("java", "java.io.FileOutputStream").init(createObject("java", "java.io.File").init(arguments.target));
			try {
				while (true) {
					part = input.readNBytes(javaCast("int", 1048576));
					if (arrayLen(part) eq 0) {
						break;
					}
					output.write(part);
					arguments.progress.moved = now();
				}
			} finally {
				output.close();
			}
		} finally {
			input.close();
		}
	}

	private void function moveFile(required string source, required string target) {
		// Java's own move (BoxLang reads a path that starts with / and doesn't exist yet as one under the web root). Across drives
		// (the inbox in the blog, the data folder beside it) Files.move copies and then deletes.
		var nio = createObject("java", "java.nio.file.Files");
		var from = createObject("java", "java.io.File").init(arguments.source).toPath();
		var to = createObject("java", "java.io.File").init(arguments.target).toPath();
		var options = createObject("java", "java.lang.reflect.Array").newInstance(createObject("java", "java.lang.Class").forName("java.nio.file.CopyOption"), javaCast("int", 0));
		nio.move(from, to, options);
	}

	private void function deleteOldFiles() {
		var folder = variables.plugin.dataFolder();
		var keep = currentFile(variables.plugin);
		var row = "";
		for (row in directoryList(folder, false, "query", "", "name asc", "file")) {
			if (row.name neq keep and row.name neq (application.galaxieGeoInstalling ?: "") and ((len(keep) and reFindNoCase("\.mmdb$", row.name)) or (reFindNoCase("\.part$", row.name) and dateDiff("h", row.dateLastModified, now()) ge 2 and not isRunning()))) {
				try { fileDelete(folder & row.name); } catch (any lockedError) {}
			}
		}
	}

	public void function fail(required string message) {
		variables.plugin.setSetting("lastError", left(stamp(now()) & ": " & arguments.message, 1000));
		variables.plugin.log(arguments.message, "error");
		// A notice only when there's no database at all, or a download that was asked for failed: a failed daily check is retried.
		if (not len(currentFile(variables.plugin)) or not isDate(variables.plugin.getSetting("lastNotice", "")) or dateDiff("d", parseDateTime(variables.plugin.getSetting("lastNotice", "")), now()) ge 7) {
			variables.plugin.setSetting("lastNotice", isoStamp(now()));
			variables.plugin.notify("Visitor locations", arguments.message);
		}
	}

	private string function stamp(required date when, boolean withTime = true) {
		// Built by hand: date masks read differently on BoxLang without its CFML compatibility module.
		var d = arguments.when;
		var text = listGetAt("Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec", month(d)) & " " & day(d) & ", " & year(d);
		if (arguments.withTime) {
			var h = hour(d) mod 12;
			text &= " " & (h eq 0 ? 12 : h) & ":" & two(minute(d)) & (hour(d) lt 12 ? " AM" : " PM");
		}
		return text;
	}

	private string function isoStamp(required date when) {
		var d = arguments.when;
		return year(d) & "-" & two(month(d)) & "-" & two(day(d)) & " " & two(hour(d)) & ":" & two(minute(d)) & ":" & two(second(d));
	}

	private string function two(required numeric n) {
		return right("0" & int(arguments.n), 2);
	}

	private void function done(required string message) {
		variables.plugin.setSetting("lastResult", left(arguments.message, 1000));
		variables.plugin.setSetting("lastError", "");
	}

	// ********************************************************************************************
	//	The reader
	// ********************************************************************************************

	private struct function state() {
		if (not structKeyExists(application, "galaxieGeo") or not isStruct(application.galaxieGeo)) {
			application.galaxieGeo = { "reader": "", "source": "", "keep": "city", "coordinates": false, "triedAt": "" };
		}
		return application.galaxieGeo;
	}

	private void function forgetSettings() {
		var geo = state();
		geo.keep = variables.plugin.getSetting("keep", "city") eq "country" ? "country" : "city";
		geo.coordinates = variables.plugin.getSetting("coordinates", "") eq "1";
	}

	/**
	 * @hint Opens the file in use and puts its reader in use; the old reader is closed. At most one try a minute when it fails.
	 */
	public void function openReader(required any plugin) {
		var geo = state();
		var file = currentFile(arguments.plugin);
		var reader = "";
		var old = "";
		lock name="galaxieGeoReader_#application.applicationName#" type="exclusive" timeout="30" {
			if (not len(file) or not fileExists(arguments.plugin.dataFolder() & file)) {
				return;
			}
			if (isSimpleValue(geo.reader) and isDate(geo.triedAt) and dateDiff("s", geo.triedAt, now()) lt 60 and geo.source eq reReplace(file, "\.mmdb$", "")) {
				return;
			}
			geo.triedAt = now();
			variables.plugin = arguments.plugin;
			reader = openFile(arguments.plugin.dataFolder() & file);
			old = geo.reader;
			geo.reader = reader;
			geo.source = left(reReplace(file, "\.mmdb$", ""), 40);
			forgetSettings();
			if (isObject(old)) {
				try { old.close(); } catch (any closeError) {}
			}
		}
	}

	private void function closeReader() {
		var geo = state();
		if (isObject(geo.reader)) {
			try { geo.reader.close(); } catch (any closeError) {}
		}
		structDelete(application, "galaxieGeo");
	}

	private any function openFile(required string path) {
		return variables.plugin.newJava(variables.readerClass, [createObject("java", "java.io.File").init(arguments.path)]);
	}

	private string function currentFile(required any plugin) {
		return arguments.plugin.getSetting("currentFile", "");
	}

	private string function edition() {
		return variables.plugin.getSetting("edition", "city") eq "country" ? "country" : "city";
	}

	private any function objectClass() {
		if (not structKeyExists(variables, "objectClassCache")) {
			variables.objectClassCache = createObject("java", "java.lang.Object").init().getClass();
		}
		return variables.objectClassCache;
	}

	// The record is a java.util.Map of maps, lists, strings and numbers. Missing values come back as "" (never null), so nothing here
	// has to handle a null, which the engines treat differently.

	private any function lookup(required any reader, required string ip) {
		var found = "";
		// Only an address written out: Java would look anything else up in DNS, and the address can come from a request header.
		if (not isAddress(arguments.ip)) {
			return "";
		}
		try {
			found = arguments.reader.get(createObject("java", "java.net.InetAddress").getByName(trim(arguments.ip)), objectClass());
		} catch (any notAnAddress) {
			return "";
		}
		return isNull(found) ? "" : found;
	}

	private boolean function isAddress(required string ip) {
		var a = trim(arguments.ip);
		var part = "";
		if (len(a) gt 45) {
			return false;
		}
		if (reFind("^[0-9]{1,3}(\.[0-9]{1,3}){3}$", a)) {
			for (part in listToArray(a, ".")) {
				if (val(part) gt 255) {
					return false;
				}
			}
			return true;
		}
		// IPv6: hex, colons and an optional dotted tail; Java reads anything with a colon as a literal, never a name.
		return find(":", a) gt 0 and reFind("^[0-9A-Fa-f:.]+$", a) gt 0;
	}

	private any function item(required any map, required string key) {
		var found = "";
		if (isSimpleValue(arguments.map)) {
			return "";
		}
		found = arguments.map.get(arguments.key);
		return isNull(found) ? "" : found;
	}

	private string function text(required any value) {
		return isSimpleValue(arguments.value) ? toString(arguments.value) : "";
	}

	private string function englishName(required any map) {
		return text(item(item(arguments.map, "names"), "en"));
	}

}
