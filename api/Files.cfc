/*
	Files (2026-12-16): what the file manager window (Tools > File Manager, window 137, admin/adminInterface/fileManager.cfm) calls. Every
	call needs a signed-in user with the Manage Files capability (EditFile), the window's CSRF token, and two-step sign-in
	set up (an authenticator app or a passkey). Who may write where, the code level, backups and the log are in
	models/services/FileManager.cfc; the template cache in models/services/TemplateCache.cfc.
*/
component displayName="Files" extends="ApiBase" output="false" hint="The file manager (2026-12-16): what the Files window calls. Called by the browser." {

	private any function files() output="false" {
		return createObject("component", application.modelsComponentPath & ".services.FileManager").init(application.rootDirectoryPath);
	}

	private string function answer(required struct response) output="false" {
		return serializeJSON(arguments.response);
	}

	private string function gate(required string csrfToken) output="false" hint="Empty when the call may go on, otherwise the answer to send." {
		secureFunction("EditFile");
		if (not len(arguments.csrfToken) or not verifyCsrfToken(arguments.csrfToken)) {
			return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
		}
		if (not files().twoStep().hasSecondStep()) {
			return answer({ "success": false, "needsTwoStep": true, "message": "The File Manager needs two-step sign-in. Set up an authenticator app or a passkey in your profile first." });
		}
		return "";
	}

	private array function pathsOf(required string json) output="false" {
		var list = [];
		try { list = deserializeJSON(arguments.json); } catch (any parseError) { list = []; }
		return isArray(list) ? list : [];
	}

	remote string function getState(string csrfToken = "") returnformat="plain" output="false" hint="Who is looking, the code level and whether a fresh second step is in force." {
		var stop = gate(arguments.csrfToken);
		var fm = "";
		var ctx = {};
		if (len(stop)) { return stop; }
		fm = files();
		ctx = fm.context();
		return answer({
			"success": true, "owner": ctx.owner, "themes": ctx.themes, "plugins": ctx.plugins, "fresh": ctx.fresh, "level": fm.level(), "uploadFolders": fm.uploadFolders(ctx),
			"hasCode": fm.twoStep().isOn(val(session.userId ?: 0)), "hasPasskey": fm.twoStep().hasPasskeys(val(session.userId ?: 0)),
			"engine": fm.templateCache().engine(), "backupFolder": ctx.owner ? fm.backupRoot() : ""
		});
	}

	remote string function list(string csrfToken = "", string path = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().listFolder(arguments.path));
	}

	remote string function details(string csrfToken = "", string path = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().details(arguments.path));
	}

	remote string function upload(string csrfToken = "", string folder = "", string unzip = "false", any file = "" hint="The upload itself. Adobe ColdFusion refuses the call when a form field isn't an argument.") returnformat="plain" output="false" hint="One file from the window's Uppy (field name file). A zip with unzip=true is listed for a preview instead of being saved." {
		var stop = gate(arguments.csrfToken);
		var temp = "";
		if (len(stop)) { return stop; }
		try {
			// To the temp folder first (it isn't on the web), under a name of the server's own; FileManager checks it by the name it
			// will have, and moves it into place. allowedextensions: the engines refuse .cfm and .cfc by default. The result isn't a var: the engines don't all write a tag's result into a function's local scope (as Themes.cfc uploadFont does).
			cffile(action="upload", filefield="file", destination=getTempDirectory(), nameconflict="makeunique", mode="600", allowedextensions=files().uploadExtensions(), result="filesUploaded");
		} catch (any uploadError) {
			if (findNoCase("extension", uploadError.message)) {
				return answer({ "success": false, "message": "That kind of file can't be put on the blog with the File Manager." });
			}
			return answer({ "success": false, "message": "The file didn't arrive: " & uploadError.message });
		}
		temp = filesUploaded.serverDirectory & "/" & filesUploaded.serverFile;
		if (isBoolean(arguments.unzip) and arguments.unzip and lCase(listLast(filesUploaded.clientFile, ".")) eq "zip") {
			return answer(files().zipPreview(temp, arguments.folder));
		}
		return answer(files().placeFile(temp, arguments.folder, filesUploaded.clientFile));
	}

	remote string function zipApply(string csrfToken = "", string jobId = "", string paths = "[]") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		setting requesttimeout="600";
		return answer(files().zipApply(reReplace(arguments.jobId, "[^a-f0-9]", "", "all"), pathsOf(arguments.paths)));
	}

	remote string function zipDiscard(string csrfToken = "", string jobId = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().zipDiscard(reReplace(arguments.jobId, "[^a-f0-9]", "", "all")));
	}

	remote string function makeFolder(string csrfToken = "", string path = "", string name = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().makeFolder(arguments.path, arguments.name));
	}

	remote string function move(string csrfToken = "", string fromPath = "", string toPath = "") returnformat="plain" output="false" hint="Rename or move." {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().move(arguments.fromPath, arguments.toPath));
	}

	remote string function remove(string csrfToken = "", string paths = "[]") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().remove(pathsOf(arguments.paths)));
	}

	remote string function clearCache(string csrfToken = "", string paths = "[]") returnformat="plain" output="false" hint="Clears the template cache for the files and folders picked." {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		setting requesttimeout="300";
		return answer(files().clearCache(pathsOf(arguments.paths)));
	}

	remote string function reloadPlugins(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().reloadPlugins());
	}

	remote string function downloadTicket(string csrfToken = "", string paths = "[]") returnformat="plain" output="false" hint="Makes the download (a zip for folders or several files) and a one-time link for it, good for a minute." {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		setting requesttimeout="600";
		return answer(files().downloadTicket(pathsOf(arguments.paths)));
	}

	remote void function download(string ticket = "") output="true" hint="Sends what a ticket stands for. The ticket belongs to this session and works once." {
		var ready = {};
		secureFunction("EditFile");
		setting requesttimeout="600";
		ready = files().takeTicket(reReplace(arguments.ticket, "[^a-f0-9]", "", "all"));
		if (not ready.success) {
			cfheader(statuscode="404");
			cfcontent(type="text/plain; charset=utf-8", reset="true");
			writeOutput(ready.message);
			abort;
		}
		cfheader(name="Content-Disposition", value='attachment; filename="' & reReplace(ready.fileName, "[^A-Za-z0-9 ._()+-]", "-", "all") & '"');
		cfheader(name="X-Content-Type-Options", value="nosniff");
		cfheader(name="Cache-Control", value="no-store");
		cfcontent(file=ready.path, type="application/octet-stream", deletefile=ready.temporary, reset="true");
	}

	remote string function backups(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var fm = "";
		if (len(stop)) { return stop; }
		fm = files();
		if (not fm.context().owner) {
			return answer({ "success": false, "message": "Only the blog's owner can see the backups." });
		}
		return answer({ "success": true, "sets": fm.listBackups(), "folder": fm.backupRoot() });
	}

	remote string function restore(string csrfToken = "", string setId = "", string path = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().restore(arguments.setId, arguments.path));
	}

	remote string function exportContent(string csrfToken = "") returnformat="plain" output="false" hint="The blog's content export, kept in Backups." {
		var stop = gate(arguments.csrfToken);
		var fm = "";
		if (len(stop)) { return stop; }
		fm = files();
		if (not fm.context().owner) {
			return answer({ "success": false, "message": "Only the blog's owner can keep exports in Backups. Use Backup, Import and Export to download one." });
		}
		setting requesttimeout="900";
		return answer(fm.exportContent());
	}

	remote string function readLog(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer({ "success": true, "rows": files().readLog(300, files().context().owner ? "" : (session.userName ?: "-")) });
	}

	/* A fresh second step: a code from the app, or a passkey. */

	remote string function freshCode(string csrfToken = "", string code = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(files().twoStep().freshWithCode(arguments.code, "files"));
	}

	remote string function freshPasskeyOptions(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var options = {};
		if (len(stop)) { return stop; }
		options = files().twoStep().freshPasskeyOptions();
		return answer({ "success": not structIsEmpty(options), "options": options, "message": structIsEmpty(options) ? "You have no passkey. Use a code from your authenticator app." : "" });
	}

	remote string function freshPasskey(string csrfToken = "", string credential = "{}") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var data = {};
		if (len(stop)) { return stop; }
		try { data = deserializeJSON(arguments.credential); } catch (any parseError) { data = {}; }
		return answer(files().twoStep().freshWithPasskey(isStruct(data) ? data : {}, "files"));
	}

	/* The code level: lowering is instant; raising needs the owner, a fresh second step and the emailed link. */

	remote string function setLevel(string csrfToken = "", string level = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var fm = "";
		var current = {};
		if (len(stop)) { return stop; }
		fm = files();
		if (not fm.context().owner) {
			return answer({ "success": false, "message": "Only the blog's owner can change the code level." });
		}
		current = fm.level();
		if (arguments.level eq "off" or (arguments.level eq "plugins" and listFindNoCase("plugins,everywhere", current.effective))) {
			return answer(fm.lower(arguments.level));
		}
		if (not fm.twoStep().isFresh("files")) {
			return answer({ "success": false, "fresh": true, "message": "Confirm it's you first: a code from your authenticator app, or a passkey." });
		}
		return answer(fm.requestRaise(arguments.level));
	}

	remote string function confirmLevel(string csrfToken = "", string token = "") returnformat="plain" output="false" hint="The emailed link's page (admin/fileManagerConfirm.cfm) posts here." {
		secureFunction("EditFile");
		if (not len(arguments.csrfToken) or not verifyCsrfToken(arguments.csrfToken)) {
			return answer({ "success": false, "message": "Your session ran out. Sign in again and open the link once more." });
		}
		return answer(files().confirmRaise(reReplace(arguments.token, "[^a-f0-9]", "", "all")));
	}

}
