/*
	File manager (2026-12-16, owner; the proposal "Galaxie file manager", Tools > File Manager, window 137). Browse the blog's folders,
	upload by drag and drop, unzip a zip after a preview, download files, folders and backups, rename, move and delete, and clear
	the template cache for files. It replaces Raymond Camden's admin/filemanager.cfm from BlogCFC (removed in 5.3).

	Who may do what. api/Files.cfc checks the CSRF token, the Manage Files capability (EditFile, in Roles) and that the user has
	two-step sign-in (an authenticator app or a passkey) before it calls anything here. Roles (2026-12-16, owner) then say which
	folders a person works in. The other folders aren't listed for them, and the server refuses them too (canSee, writeProblem):
		Manage Files    (EditFile)       the media folders: enclosures, images, assets/images, assets/enclosures
		Manage Themes   (EditTheme)      also the theme folders (themeRoots): CSS, fonts and the themes' own pictures
		Manage Plugins  (ManagePlugins)  also plugins/
		The owner                        everything; alone in the code level, backups, restore, export, and downloading CFML source
	And what they may put there:
		Media      pictures, fonts, video, sound, captions, PDFs and zips, in the media and theme folders.
		Code       .cfm, .cfc, .bx, .js, .css, .json and the like, only after a fresh second step (a code from their app or a
		           passkey, good for 15 minutes, TwoStep.cfc isFresh), and only where the code level reaches. Manage Plugins: in
		           plugins/. Manage Themes: styles and scripts (never CFML) in the theme folders, with Whole site on. Anywhere
		           else: the owner.
		               off         nowhere (the default)
		               plugins     the plugins folder
		               everywhere  the whole blog folder (Whole site). It turns itself off after 60 minutes.
		           The owner sets the level in the window. Raising it also needs a click on a link emailed to the owner's address
		           (admin/fileManagerConfirm.cfm), so a stolen session can't raise it. Lowering it is instant. codeUploads in
		           galaxie.ini (off, plugins or everywhere) caps the level for hosts who want that; nobody has to set it.
		Data       a plugin's data file (2026-12-16: .mmdb and .mmdb.gz, the Visitor locations database), only straight in a plugin's
		           data folder (plugins/<name>/data/), and only by someone who may manage plugins (Plugins.cfc canManage()). It
		           isn't code, so the code level doesn't matter: it works with code uploads off. The plugin picks it up from there (Plugins.cfc inboxFolder). Up to 300 MB; no backup
		           is kept of a data file it replaces, since it can be downloaded again.
		Never      config/, .git, WEB-INF, cache/, the backups folder, galaxie.ini and other settings and key files, anything
		           outside the blog folder, and server-side types other than CFML (.jsp, .class, .jar, .exe, .php, web.config...).
		           They aren't shown, written or sent. Every path is resolved with getCanonicalPath() and must stay in the blog
		           folder, so .., drive letters and links can't leave it.

	Before a file is replaced, moved or deleted it is copied to a backup set (one set per action, so a whole zip is restored in
	one step). Sets live outside the web root when the server allows it (fileBackupFolder in galaxie.ini names the folder). Every
	write and download is in the FileLog table and the galaxieFiles log. After .cfm and .cfc files are written, their compiled
	copies are cleared (TemplateCache.cfc) and the plugins are made again when one of them was in plugins/.
*/
component displayName="FileManager" output="false" hint="The file manager (Tools > File Manager, 2026-12-16): folders, uploads, zips, downloads, backups and the code level." {

	variables.mediaExtensions = "jpg,jpeg,png,gif,webp,avif,ico,bmp,mp4,webm,mov,m4v,mp3,wav,ogg,oga,m4a,vtt,srt,pdf,txt,csv,woff,woff2,ttf,otf,eot,zip";
	variables.codeExtensions = "cfm,cfc,cfml,bx,bxs,bxm,js,mjs,css,json,html,htm,xml,md,svg,map,txt";
	// CFML source: only the owner sees inside it (download).
	variables.sourceExtensions = "cfm,cfc,cfml,bx,bxs,bxm";
	variables.neverExtensions = "jsp,jspx,jsw,jsv,jspf,class,jar,war,ear,exe,dll,com,bat,cmd,ps1,psm1,vbs,sh,php,php3,php4,php5,phtml,phar,asp,aspx,ascx,ashx,asmx,axd,cer,cshtml,vbhtml,shtml,shtm,stm,pl,py,cgi,rb,config,ini,htaccess,htpasswd,key,pem,pfx,p12,crt,env,log";
	variables.neverNames = "web.config,.htaccess,.htpasswd,.user.ini,cfadmin.json,galaxie.ini.cfm,galaxie.ini,.env,server.json,.cfconfig.json";
	variables.neverFolders = "config,.git,.github,WEB-INF,META-INF,cache,lucee-server,lucee-web,.cfusion,node_modules";
	variables.mediaRoots = "enclosures,images,assets/images,assets/enclosures";
	// The themes' own folders, also those inside a media folder: Manage Themes. images/footer is made by the theme editor.
	variables.themeRoots = "assets/css,assets/fonts,images/background,images/bg,images/borders,images/corner,images/divider,images/footer,images/header,images/logo,images/separator";
	variables.maxFileBytes = 100 * 1024 * 1024;
	// A plugin's data file (2026-12-16): a database such as dbip-city-lite-2026-12.mmdb(.gz), straight in plugins/<name>/data/.
	variables.dataNamePattern = "\.mmdb(\.gz)?$";
	variables.dataFolderPattern = "^plugins/[A-Za-z][A-Za-z0-9_-]{0,49}/data/[^/]+$";
	variables.maxDataBytes = 300 * 1024 * 1024;
	variables.maxZipFiles = 3000;
	variables.maxZipBytes = 300 * 1024 * 1024;
	variables.maxDownloadBytes = 500 * 1024 * 1024;
	variables.maxBackupSets = 200;
	variables.wholeSiteMinutes = 60;
	variables.confirmMinutes = 15;
	variables.levels = "off,plugins,everywhere";
	// Keys of the answers that are added later are written result["cache"], not result.cache: Adobe ColdFusion sends the
	// second as CACHE, which the window doesn't find.

	public any function init(string rootDirectory = "") output="false" {
		var rootPath = len(arguments.rootDirectory) ? arguments.rootDirectory : application.rootDirectoryPath;
		variables.root = createObject("java", "java.io.File").init(rootPath).getCanonicalPath();
		variables.sep = createObject("java", "java.io.File").separator;
		return this;
	}

	/* ****************************************************************************************************************
		Paths
	***************************************************************************************************************** */

	public string function clean(required string rel) output="false" hint="A relative path with forward slashes, no leading or trailing slash." {
		var p = trim(replace(arguments.rel, "\", "/", "all"));
		p = reReplace(p, "/{2,}", "/", "all");
		p = reReplace(p, "^/+|/+$", "", "all");
		return p;
	}

	public string function fullPath(required string rel) output="false" hint="The canonical full path, or empty when it would leave the blog folder." {
		var p = clean(arguments.rel);
		var full = "";
		if (find("..", p) or find(":", p) or reFind("[[:cntrl:]]", p)) {
			return "";
		}
		if (not len(p)) {
			return variables.root;
		}
		full = createObject("java", "java.io.File").init(variables.root, p).getCanonicalPath();
		if (full neq variables.root and left(full, len(variables.root) + 1) neq variables.root & variables.sep) {
			return "";
		}
		// The path has to be the file's own name for itself: no . folders, no names ending in a dot or a space (Windows drops
		// those), no short names like GALAXI~1.CFM and no links. Otherwise config./galaxie.ini.cfm. would get past isHidden().
		if (compareNoCase(relOf(full), p) neq 0) {
			return "";
		}
		return full;
	}

	public string function relOf(required string full) output="false" hint="The relative path of a full path in the blog folder." {
		var f = createObject("java", "java.io.File").init(arguments.full).getCanonicalPath();
		if (f eq variables.root) {
			return "";
		}
		return replace(mid(f, len(variables.root) + 2, len(f)), "\", "/", "all");
	}

	public string function extOf(required string name) output="false" {
		var n = listLast(arguments.name, "/");
		return find(".", n) ? lCase(listLast(n, ".")) : "";
	}

	public boolean function isHidden(required string rel) output="false" hint="Never shown, written or sent: secret files and the folders that hold the server's own things." {
		var p = clean(arguments.rel);
		var segments = listToArray(p, "/");
		var name = "";
		var i = 0;
		var backupRel = "";
		if (not arrayLen(segments)) {
			return false;
		}
		if (listFindNoCase(variables.neverFolders, segments[1])) {
			return true;
		}
		for (i = 1; i lte arrayLen(segments); i++) {
			if (segments[i] eq ".git" or segments[i] eq "WEB-INF") {
				return true;
			}
		}
		name = lCase(segments[arrayLen(segments)]);
		if (listFindNoCase(variables.neverNames, name) or left(name, 4) eq ".env" or reFind("\.ini(\.cfm)?$", name)
			or listFindNoCase("key,pem,pfx,p12,crt,env", extOf(name))) {
			return true;
		}
		backupRel = backupRootRel();
		if (len(backupRel) and (p eq backupRel or left(p, len(backupRel) + 1) eq backupRel & "/")) {
			return true;
		}
		return false;
	}

	public string function uploadExtensions() output="false" hint="What cffile may take into the temp folder. The engines refuse .cfm, .cfc, .js and others by default, so the kinds that Files knows are named. Adobe ColdFusion takes * for any; Lucee doesn't." {
		return templateCache().engine() eq "adobe" ? "*" : listRemoveDuplicates(variables.mediaExtensions & "," & variables.codeExtensions & ",mmdb,gz");
	}

	public string function kindOf(required string name) output="false" hint="media, code, data or refused." {
		var e = extOf(arguments.name);
		if (reFindNoCase(variables.dataNamePattern, listLast(arguments.name, "/"))) {
			return "data";
		}
		if (not len(e) or listFindNoCase(variables.neverExtensions, e) or listFindNoCase(variables.neverNames, lCase(listLast(arguments.name, "/")))) {
			return "refused";
		}
		if (listFindNoCase(variables.mediaExtensions, e)) {
			return "media";
		}
		if (listFindNoCase(variables.codeExtensions, e)) {
			return "code";
		}
		return "refused";
	}

	public boolean function inMediaFolder(required string rel) output="false" hint="In a folder for media: a media folder or a theme folder." {
		return len(rootOf(clean(arguments.rel))) gt 0;
	}

	public string function areaOf(required string rel) output="false" hint="media, theme, plugins or other: which capability a path belongs to." {
		var p = clean(arguments.rel);
		var r = rootOf(p);
		if (p eq "plugins" or inPlugins(p)) {
			return "plugins";
		}
		return not len(r) ? "other" : (listFindNoCase(variables.themeRoots, r) ? "theme" : "media");
	}

	public boolean function canSee(required string rel, required boolean isFolder, struct ctx = {}) output="false" hint="Whether the signed-in user's role includes this file or folder. What it doesn't include isn't listed." {
		var p = clean(arguments.rel);
		var c = structIsEmpty(arguments.ctx) ? context() : arguments.ctx;
		var r = "";
		if (c.owner or (arguments.isFolder and not len(p))) {
			return true;
		}
		switch (areaOf(p)) {
			case "media": return true;
			case "theme": return c.themes;
			case "plugins": return c.plugins;
		}
		// A folder on the way to one they may see (assets, for assets/images).
		if (arguments.isFolder) {
			for (r in listToArray(variables.mediaRoots & (c.themes ? "," & variables.themeRoots : ""))) {
				if (left(r, len(p) + 1) eq p & "/") {
					return true;
				}
			}
		}
		return false;
	}

	public string function roleProblem(required string rel) output="false" hint="Why this path isn't in the signed-in user's role, and who can open it." {
		switch (areaOf(arguments.rel)) {
			case "theme": return "Your role doesn't include the theme folders. An administrator can add Manage Themes to it in Roles.";
			case "plugins": return "Your role doesn't include the plugins folder. The blog's owner can add Manage Plugins to it in Roles.";
		}
		return "Only the blog's owner can work in that folder.";
	}

	public boolean function inPlugins(required string rel) output="false" {
		var p = clean(arguments.rel);
		return left(p, 8) eq "plugins/";
	}

	public string function safeName(required string name) output="false" hint="A file or folder name with only letters, digits, spaces and . _ - ( ) +. Empty when nothing is left." {
		var n = trim(listLast(replace(arguments.name, "\", "/", "all"), "/"));
		n = reReplace(n, "[^A-Za-z0-9 ._()+-]", "-", "all");
		n = reReplace(n, "-{2,}", "-", "all");
		n = reReplace(n, "^[ .-]+", "", "all");
		n = reReplace(n, "[ .]+$", "", "all");
		return left(n, 150);
	}

	/* ****************************************************************************************************************
		Who may write where
	***************************************************************************************************************** */

	public struct function context() output="false" hint="{ owner, files, themes, plugins, fresh, level } for the signed-in user." {
		var owner = false;
		try { owner = application.blog.plugins.isOwner(); } catch (any ownerError) {}
		return {
			"owner": owner, "files": hasCapability("EditFile"),
			"themes": owner or hasCapability("EditTheme"),
			"plugins": hasCapability("ManagePlugins"),
			"fresh": twoStep().isFresh("files"), "level": level().effective
		};
	}

	private boolean function hasCapability(required string capability) output="false" hint="The only place Files asks about a role. It asks the blog's own checks: Plugins.cfc canManage() for Manage Plugins (the owner always may), otherwise Users.cfc isCapabilityAuthorized." {
		if (arguments.capability eq "ManagePlugins") {
			return application.blog.plugins.canManage();
		}
		return application.Udf.isLoggedIn() and application.blog.users.isCapabilityAuthorized(session.capabilityList ?: "", arguments.capability);
	}

	public string function writeProblem(required string rel, required boolean isFolder, struct ctx = {}) output="false" hint="Empty when the signed-in user may write (add, replace, rename, move or delete) this path, otherwise why not." {
		var p = clean(arguments.rel);
		var kind = "";
		var c = structIsEmpty(arguments.ctx) ? context() : arguments.ctx;
		if (not len(p) or not len(fullPath(p))) {
			return "That path isn't in the blog's folder.";
		}
		if (isHidden(p)) {
			return "The File Manager can't change anything in that folder.";
		}
		if (not canSee(p, arguments.isFolder, c)) {
			return roleProblem(p);
		}
		if (arguments.isFolder) {
			if (inMediaFolder(p) and listLen(p, "/") gt listLen(rootOf(p), "/")) {
				return "";
			}
			return codeProblem(p, c);
		}
		kind = kindOf(p);
		if (kind eq "data") {
			if (not reFind(variables.dataFolderPattern, p)) {
				return "A data file (.mmdb) goes straight in a plugin's data folder, such as plugins/geolocation/data.";
			}
			return c.plugins ? "" : roleProblem(p);
		}
		if (kind eq "refused") {
			return "That kind of file (." & extOf(p) & ") can't be put on the blog with the File Manager.";
		}
		if (kind eq "media" and inMediaFolder(p)) {
			return "";
		}
		return codeProblem(p, c);
	}

	public array function uploadFolders(struct ctx = {}) output="false" hint="Where this person can upload now, for the window's links: the media folders, and plugins when the code level reaches it." {
		var c = structIsEmpty(arguments.ctx) ? context() : arguments.ctx;
		var out = [];
		var r = "";
		for (r in listToArray(variables.mediaRoots & ",assets/fonts")) {
			if (directoryExists(fullPath(r)) and canSee(r, true, c)) {
				arrayAppend(out, r);
			}
		}
		if (c.plugins and listFind(",fresh", codeProblem("plugins/x.cfm", c), ",", true)) {
			arrayAppend(out, "plugins");
		}
		return out;
	}

	private string function rootOf(required string rel) output="false" hint="The media or theme folder that a path is in (the deepest one), or empty." {
		var r = "";
		var best = "";
		for (r in listToArray(variables.mediaRoots & "," & variables.themeRoots)) {
			if ((arguments.rel eq r or left(arguments.rel, len(r) + 1) eq r & "/") and len(r) gt len(best)) {
				best = r;
			}
		}
		return best;
	}

	private string function codeProblem(required string rel, required struct ctx) output="false" {
		var area = areaOf(arguments.rel);
		if (not arguments.ctx.owner) {
			// Roles open plugins/ and the theme folders to code, never further than the owner's code level.
			if (area eq "media" or area eq "other") {
				return "Only the blog's owner can change code files here.";
			}
			if (area eq "theme" and listFindNoCase(variables.sourceExtensions, extOf(arguments.rel))) {
				return "Only the blog's owner can put .cfm and .cfc files in the theme folders.";
			}
			if (area eq "theme" and arguments.ctx.level neq "everywhere") {
				return "Style and script files in the theme folders can be changed only while the blog's owner has Whole site on (File Manager, Settings).";
			}
		}
		if (arguments.ctx.level eq "off") {
			return area eq "plugins" and not arguments.ctx.owner ? "Plugin uploads are off. The blog's owner can turn them on in the File Manager, under Settings." : "Code uploads are off. The owner can turn them on in the File Manager, under Settings.";
		}
		if (arguments.ctx.level eq "plugins" and not inPlugins(arguments.rel)) {
			return "Code uploads reach the plugins folder only. In the File Manager, under Settings, turn on Whole site to change other folders.";
		}
		if (not arguments.ctx.fresh) {
			return "fresh";
		}
		return "";
	}

	public boolean function canDownload(required string rel, struct ctx = {}) output="false" {
		var c = structIsEmpty(arguments.ctx) ? context() : arguments.ctx;
		if (isHidden(arguments.rel) or not len(fullPath(arguments.rel)) or not canSee(arguments.rel, directoryExists(fullPath(arguments.rel)), c)) {
			return false;
		}
		if (listFindNoCase(variables.sourceExtensions, extOf(arguments.rel))) {
			return c.owner;
		}
		return true;
	}

	/* ****************************************************************************************************************
		Browsing
	***************************************************************************************************************** */

	public struct function listFolder(string rel = "") output="false" hint="{ success, path, folders: [{ name, path }], files: [{ name, path, size, modified, kind, writable, download }], message }" {
		var p = clean(arguments.rel);
		var full = fullPath(p);
		var rows = "";
		var out = { "success": true, "path": p, "folders": [], "files": [], "message": "", "canAdd": false, "canAddCode": false };
		var c = context();
		var leftOut = false;
		var codeHere = "";
		var childRel = "";
		var problem = "";
		if (not len(full) or not directoryExists(full) or (len(p) and isHidden(p))) {
			return { "success": false, "message": "That folder isn't there." };
		}
		if (not canSee(p, true, c)) {
			return { "success": false, "message": roleProblem(p) };
		}
		rows = directoryList(full, false, "query");
		cfloop(query="rows") {
			childRel = (len(p) ? p & "/" : "") & rows.name;
			if (isHidden(childRel)) {
				continue;
			}
			// Not in their role: not shown at all (2026-12-16, owner).
			if (not canSee(childRel, rows.type eq "Dir", c)) {
				leftOut = true;
				continue;
			}
			if (rows.type eq "Dir") {
				problem = writeProblem(childRel, true, c);
				arrayAppend(out.folders, { "name": rows.name, "path": childRel, "writable": not len(problem) or problem eq "fresh", "download": true });
			} else {
				problem = writeProblem(childRel, false, c);
				arrayAppend(out.files, {
					"name": rows.name, "path": childRel, "size": javaCast("long", val(rows.size)),
					"modified": iso(rows.dateLastModified),
					"ext": extOf(rows.name), "kind": kindOf(rows.name),
					"writable": not len(problem) or problem eq "fresh", "needsFresh": problem eq "fresh",
					"download": canDownload(childRel, c)
				});
			}
		}
		arraySort(out.folders, function (a, b) { return compareNoCase(a.name, b.name); });
		arraySort(out.files, function (a, b) { return compareNoCase(a.name, b.name); });
		// What may be added here: media in a media folder; code where the code level reaches.
		codeHere = codeProblem(p & "/x", c);
		out.canAddCode = not len(codeHere) or codeHere eq "fresh";
		// A plugin's data folder takes a data file whatever the code level is (2026-12-16).
		out["canAddData"] = c.plugins and reFind(variables.dataFolderPattern, p & "/x.mmdb") gt 0;
		out.canAdd = inMediaFolder(p) or out.canAddCode or out.canAddData;
		out["canAddFolder"] = inMediaFolder(p) or out.canAddCode;
		out["needsFresh"] = codeHere eq "fresh";
		// Why something is missing here, for the window to say: only when it matters.
		out["hint"] = "";
		if (not c.owner) {
			if (areaOf(p) eq "plugins" and not out.canAddCode and not out.canAddData) {
				out["hint"] = codeHere;
			} else if (leftOut and not arrayLen(out.folders) and not arrayLen(out.files)) {
				out["hint"] = "What is in this folder isn't included in your role. An administrator can change that in Roles.";
			}
		}
		if (out.canAddData and not out.canAddCode) {
			out["hint"] = "Only a data file (.mmdb or .mmdb.gz) can be uploaded here while code uploads are off.";
		}
		return out;
	}

	public struct function details(required string rel) output="false" hint="One file: { success, name, path, size, modified, kind, backups: [{ setId, created, user, action }] }" {
		var p = clean(arguments.rel);
		var full = fullPath(p);
		var info = {};
		var c = context();
		if (not len(full) or isHidden(p) or not fileExists(full) or not canSee(p, false, c)) {
			return { "success": false, "message": "That file isn't there." };
		}
		info = getFileInfo(full);
		return { "success": true, "name": listLast(p, "/"), "path": p, "size": javaCast("long", info.size), "modified": iso(info.lastModified),
			"kind": kindOf(p), "backups": c.owner ? backupsOf(p) : [] };
	}

	/* ****************************************************************************************************************
		Writing files: one at a time (an upload), a zip (preview, then apply), folders, rename and move, delete.
	***************************************************************************************************************** */

	public struct function placeFile(required string tempPath, required string folderRel, required string fileName) output="false" hint="An uploaded file, from the temp folder to its place. { success, path, replaced, message, cache }" {
		var folder = clean(arguments.folderRel);
		var name = safeName(arguments.fileName);
		var rel = (len(folder) ? folder & "/" : "") & name;
		var full = "";
		var problem = "";
		var replaced = false;
		var set = {};
		var bytes = 0;
		var result = {};
		try {
			if (not len(name)) {
				return { "success": false, "message": "That file name can't be used." };
			}
			problem = writeProblem(rel, false);
			if (problem eq "fresh") {
				return { "success": false, "fresh": true, "message": "Confirm it's you first: a code from your authenticator app, or a passkey." };
			}
			if (len(problem)) {
				return { "success": false, "message": problem };
			}
			full = fullPath(rel);
			if (not directoryExists(getDirectoryFromPath(full))) {
				return { "success": false, "message": "That folder isn't there." };
			}
			bytes = getFileInfo(arguments.tempPath).size;
			if (kindOf(rel) eq "data") {
				if (bytes gt variables.maxDataBytes) {
					return { "success": false, "message": "That file is larger than 300 MB." };
				}
			} else if (bytes gt variables.maxFileBytes) {
				return { "success": false, "message": "That file is larger than 100 MB." };
			}
			if (kindOf(rel) eq "media" and not looksRight(arguments.tempPath, rel)) {
				return { "success": false, "message": "That isn't a picture, though its name says it is." };
			}
			if (directoryExists(full)) {
				return { "success": false, "message": "There is a folder with that name." };
			}
			replaced = fileExists(full);
			// A data file isn't backed up: it's large, and the plugin can download it again.
			if (replaced and kindOf(rel) neq "data") {
				set = newBackupSet("upload", rel);
				addToBackupSet(set, rel);
				finishBackupSet(set);
			}
			cffile(action="move", source=arguments.tempPath, destination=full, mode="644");
			result = { "success": true, "path": rel, "name": name, "replaced": replaced, "message": "" };
			result["cache"] = afterWrite([rel]);
			logAction(replaced ? "replace" : "upload", rel, bytes, hashOf(full), result.cache.summary);
			return result;
		} catch (any writeError) {
			return { "success": false, "message": "The file wasn't saved: " & writeError.message };
		} finally {
			if (fileExists(arguments.tempPath)) {
				try { fileDelete(arguments.tempPath); } catch (any cleanError) {}
			}
		}
	}

	public struct function zipPreview(required string tempZip, required string folderRel) output="false" hint="What a zip would add and replace, before anything is written. Keeps it in this session. { success, jobId, entries: [{ path, size, status, message }], message }" {
		var folder = clean(arguments.folderRel);
		var rows = [];
		var c = context();
		var name = "";
		var rel = "";
		var problem = "";
		var total = 0;
		var jobId = lCase(replace(createUUID(), "-", "", "all"));
		var keep = getTempDirectory() & "galaxie-files-zip-" & jobId & ".zip";
		var anyFresh = false;
		if (not len(fullPath(folder)) or not directoryExists(fullPath(folder)) or (len(folder) and isHidden(folder))) {
			fileDelete(arguments.tempZip);
			return { "success": false, "message": "That folder isn't there." };
		}
		try {
			local.entries = zipEntries(arguments.tempZip);
		} catch (any zipError) {
			fileDelete(arguments.tempZip);
			return { "success": false, "message": "That zip can't be read: " & zipError.message };
		}
		if (arrayLen(local.entries) gt variables.maxZipFiles) {
			fileDelete(arguments.tempZip);
			return { "success": false, "message": "That zip has more than " & variables.maxZipFiles & " files." };
		}
		for (local.entry in local.entries) {
			name = replace(local.entry.name, "\", "/", "all");
			if (local.entry.folder or right(name, 1) eq "/") {
				continue;
			}
			total += val(local.entry.size);
			rel = (len(folder) ? folder & "/" : "") & name;
			// Zip slip: a name with .., a drive or a leading slash, or one that resolves outside the folder it was dropped on.
			if (find("..", name) or find(":", name) or left(name, 1) eq "/" or not len(fullPath(rel))
				or (len(folder) and left(relOf(fullPath(rel)), len(folder) + 1) neq folder & "/")) {
				arrayAppend(rows, { "path": name, "size": javaCast("long", val(local.entry.size)), "status": "refused", "message": "It would land outside this folder." });
				continue;
			}
			if (clean(rel) neq rel or safeName(listLast(name, "/")) neq listLast(name, "/")) {
				arrayAppend(rows, { "path": name, "size": javaCast("long", val(local.entry.size)), "status": "refused", "message": "Its name has characters the File Manager doesn't use." });
				continue;
			}
			// Only by itself: it's larger than a file in a zip may be, and no backup is kept of one.
			problem = kindOf(rel) eq "data" ? "Upload a data file (.mmdb) by itself, not in a zip." : writeProblem(rel, false, c);
			if (problem eq "fresh") {
				anyFresh = true;
				problem = "";
			}
			if (len(problem)) {
				arrayAppend(rows, { "path": name, "size": javaCast("long", val(local.entry.size)), "status": "refused", "message": problem });
			} else {
				arrayAppend(rows, { "path": name, "size": javaCast("long", val(local.entry.size)), "status": fileExists(fullPath(rel)) ? "replaces" : "new", "message": "" });
			}
		}
		if (total gt variables.maxZipBytes) {
			fileDelete(arguments.tempZip);
			return { "success": false, "message": "Unzipped, that would be more than 300 MB." };
		}
		cffile(action="move", source=arguments.tempZip, destination=keep);
		if (not structKeyExists(session, "fileManagerZips")) {
			session.fileManagerZips = {};
		}
		session.fileManagerZips[jobId] = { "zip": keep, "folder": folder, "created": now() };
		return { "success": true, "jobId": jobId, "folder": folder, "entries": rows, "needsFresh": anyFresh, "message": "" };
	}

	public struct function zipApply(required string jobId, required array paths) output="false" hint="Unzips the files picked in the preview. One backup set for everything it replaces; the cache is cleared once. { success, written, refused, message, cache }" {
		var job = {};
		var work = "";
		var c = context();
		var written = [];
		var refused = [];
		var set = {};
		var hasSet = false;
		var name = "";
		var rel = "";
		var problem = "";
		var full = "";
		var source = "";
		var result = {};
		if (not structKeyExists(session, "fileManagerZips") or not structKeyExists(session.fileManagerZips, arguments.jobId)) {
			return { "success": false, "message": "That zip is no longer waiting. Drop it again." };
		}
		job = session.fileManagerZips[arguments.jobId];
		// A fresh second step is checked before anything is written, so a zip is never left half done for it.
		for (name in arguments.paths) {
			if (writeProblem((len(job.folder) ? job.folder & "/" : "") & replace(name, "\", "/", "all"), false, c) eq "fresh") {
				return { "success": false, "fresh": true, "message": "Confirm it's you first: a code from your authenticator app, or a passkey." };
			}
		}
		structDelete(session.fileManagerZips, arguments.jobId);
		work = getTempDirectory() & "galaxie-files-unzip-" & arguments.jobId;
		try {
			cfdirectory(action="create", directory=work, recurse="true");
			for (name in arguments.paths) {
				name = replace(name, "\", "/", "all");
				rel = (len(job.folder) ? job.folder & "/" : "") & name;
				// Checked again: nothing the preview showed is trusted.
				if (find("..", name) or find(":", name) or left(name, 1) eq "/" or not len(fullPath(rel)) or clean(rel) neq rel
					or (len(job.folder) and left(relOf(fullPath(rel)), len(job.folder) + 1) neq job.folder & "/")) {
					arrayAppend(refused, { "path": name, "message": "It would land outside this folder." });
					continue;
				}
				problem = kindOf(rel) eq "data" ? "Upload a data file (.mmdb) by itself, not in a zip." : writeProblem(rel, false, c);
				if (problem eq "fresh") {
					return { "success": false, "fresh": true, "message": "Confirm it's you first: a code from your authenticator app, or a passkey." };
				}
				if (len(problem)) {
					arrayAppend(refused, { "path": name, "message": problem });
					continue;
				}
				source = createObject("java", "java.io.File").init(work, name).getCanonicalPath();
				if (left(source, len(createObject("java", "java.io.File").init(work).getCanonicalPath()) + 1) eq createObject("java", "java.io.File").init(work).getCanonicalPath() & variables.sep) {
					unzipOne(job.zip, name, source);
				}
				if (not fileExists(source) or left(source, len(createObject("java", "java.io.File").init(work).getCanonicalPath()) + 1) neq createObject("java", "java.io.File").init(work).getCanonicalPath() & variables.sep) {
					arrayAppend(refused, { "path": name, "message": "It wasn't in the zip." });
					continue;
				}
				if (kindOf(rel) eq "media" and not looksRight(source, rel)) {
					arrayAppend(refused, { "path": name, "message": "That isn't a picture, though its name says it is." });
					continue;
				}
				full = fullPath(rel);
				if (fileExists(full)) {
					if (not hasSet) {
						set = newBackupSet("unzip", job.folder & " (" & listLast(job.zip, "/\") & ")");
						hasSet = true;
					}
					addToBackupSet(set, rel);
				}
				if (not directoryExists(getDirectoryFromPath(full))) {
					cfdirectory(action="create", directory=getDirectoryFromPath(full), recurse="true");
				}
				cffile(action="move", source=source, destination=full, mode="644");
				arrayAppend(written, rel);
			}
			if (hasSet) {
				finishBackupSet(set);
			}
			result = { "success": true, "written": written, "refused": refused, "backupSet": hasSet ? set.id : "", "message": "" };
			result["cache"] = afterWrite(written);
			logAction("unzip", job.folder, arrayLen(written), "", arrayLen(written) & " files written, " & arrayLen(refused) & " refused. " & result.cache.summary);
			for (rel in written) {
				logAction("unzip-file", rel, getFileInfo(fullPath(rel)).size, hashOf(fullPath(rel)), "");
			}
			return result;
		} catch (any unzipError) {
			if (hasSet) {
				try { finishBackupSet(set); } catch (any setError) {}
			}
			return { "success": false, "written": written, "message": "The zip stopped part way: " & unzipError.message & (arrayLen(written) ? " " & arrayLen(written) & " files were written; their backups are in Backups." : "") };
		} finally {
			try { if (directoryExists(work)) { directoryDelete(work, true); } } catch (any cleanError) {}
			try { if (fileExists(job.zip)) { fileDelete(job.zip); } } catch (any cleanZipError) {}
		}
	}

	public struct function zipDiscard(required string jobId) output="false" {
		if (structKeyExists(session, "fileManagerZips") and structKeyExists(session.fileManagerZips, arguments.jobId)) {
			try { fileDelete(session.fileManagerZips[arguments.jobId].zip); } catch (any cleanError) {}
			structDelete(session.fileManagerZips, arguments.jobId);
		}
		return { "success": true };
	}

	public struct function makeFolder(required string parentRel, required string name) output="false" {
		var n = safeName(arguments.name);
		var rel = (len(clean(arguments.parentRel)) ? clean(arguments.parentRel) & "/" : "") & n;
		var problem = "";
		if (not len(n) or find(".", n) eq 1) {
			return { "success": false, "message": "That folder name can't be used." };
		}
		problem = writeProblem(rel, true);
		if (problem eq "fresh") {
			return { "success": false, "fresh": true, "message": "Confirm it's you first." };
		}
		if (len(problem)) {
			return { "success": false, "message": problem };
		}
		if (directoryExists(fullPath(rel)) or fileExists(fullPath(rel))) {
			return { "success": false, "message": "There's already something with that name." };
		}
		cfdirectory(action="create", directory=fullPath(rel));
		logAction("new-folder", rel, 0, "", "");
		return { "success": true, "path": rel };
	}

	public struct function move(required string fromRel, required string toRel) output="false" hint="Rename or move a file, or rename or move an empty folder. The file is backed up first. { success, path, message, cache }" {
		var fromP = clean(arguments.fromRel);
		var toP = clean(arguments.toRel);
		var fromFull = fullPath(fromP);
		var isFolder = len(fromFull) and directoryExists(fromFull);
		var problem = "";
		var set = {};
		var result = {};
		if (safeName(listLast(toP, "/")) neq listLast(toP, "/") or not len(listLast(toP, "/"))) {
			return { "success": false, "message": "That name can't be used." };
		}
		if (not len(fromFull) or not (isFolder or fileExists(fromFull))) {
			return { "success": false, "message": "That isn't there any more." };
		}
		for (problem in [writeProblem(fromP, isFolder), writeProblem(toP, isFolder)]) {
			if (problem eq "fresh") {
				return { "success": false, "fresh": true, "message": "Confirm it's you first." };
			}
			if (len(problem)) {
				return { "success": false, "message": problem };
			}
		}
		if (directoryExists(fullPath(toP)) or fileExists(fullPath(toP))) {
			return { "success": false, "message": "There's already something with that name there." };
		}
		if (not directoryExists(getDirectoryFromPath(fullPath(toP)))) {
			return { "success": false, "message": "That folder isn't there." };
		}
		if (isFolder) {
			if (arrayLen(directoryList(fromFull, false, "name"))) {
				return { "success": false, "message": "Only an empty folder can be renamed or moved here. Move what is in it first." };
			}
			if (not createObject("java", "java.io.File").init(fromFull).renameTo(createObject("java", "java.io.File").init(fullPath(toP)))) {
				return { "success": false, "message": "The folder couldn't be renamed (is something using it?)." };
			}
			logAction("move-folder", fromP & " -> " & toP, 0, "", "");
			return { "success": true, "path": toP, "message": "" };
		}
		set = newBackupSet("move", fromP & " -> " & toP);
		addToBackupSet(set, fromP);
		finishBackupSet(set);
		cffile(action="rename", source=fromFull, destination=fullPath(toP));
		result = { "success": true, "path": toP, "message": "" };
		result["cache"] = afterWrite([fromP, toP]);
		logAction("move", fromP & " -> " & toP, getFileInfo(fullPath(toP)).size, "", result.cache.summary);
		return result;
	}

	public struct function remove(required array rels) output="false" hint="Deletes files and empty folders. Files are backed up first, in one set. { success, removed, refused, message, cache }" {
		var c = context();
		var removed = [];
		var refused = [];
		var set = {};
		var hasSet = false;
		var p = "";
		var full = "";
		var problem = "";
		var result = {};
		for (p in arguments.rels) {
			if (len(fullPath(clean(p))) and writeProblem(clean(p), directoryExists(fullPath(clean(p))), c) eq "fresh") {
				return { "success": false, "fresh": true, "message": "Confirm it's you first." };
			}
		}
		for (p in arguments.rels) {
			p = clean(p);
			full = fullPath(p);
			if (not len(p) or not len(full) or not (fileExists(full) or directoryExists(full))) {
				arrayAppend(refused, { "path": p, "message": "It isn't there." });
				continue;
			}
			problem = writeProblem(p, directoryExists(full), c);
			if (problem eq "fresh") {
				return { "success": false, "fresh": true, "message": "Confirm it's you first." };
			}
			if (len(problem)) {
				arrayAppend(refused, { "path": p, "message": problem });
				continue;
			}
			if (directoryExists(full)) {
				if (arrayLen(directoryList(full, false, "name"))) {
					arrayAppend(refused, { "path": p, "message": "Only an empty folder can be deleted. Delete what is in it first." });
					continue;
				}
				directoryDelete(full);
			} else {
				if (not hasSet) {
					set = newBackupSet("delete", arrayLen(arguments.rels) eq 1 ? p : arrayLen(arguments.rels) & " items");
					hasSet = true;
				}
				addToBackupSet(set, p);
				fileDelete(full);
			}
			arrayAppend(removed, p);
			logAction("delete", p, 0, "", "");
		}
		if (hasSet) {
			finishBackupSet(set);
		}
		result = { "success": true, "removed": removed, "refused": refused, "message": "" };
		result["cache"] = afterWrite(removed);
		return result;
	}

	/* ****************************************************************************************************************
		The template cache: cleared after .cfm and .cfc files are written, and by hand for the files picked.
	***************************************************************************************************************** */

	public struct function afterWrite(required array rels) output="false" hint="{ cleared, reloadedPlugins, ormReload, reinit, summary }" {
		var templates = [];
		var rel = "";
		var plugins = false;
		var out = { "cleared": 0, "reloadedPlugins": false, "ormReload": false, "reinit": false, "summary": "", "message": "" };
		var cleared = {};
		for (rel in arguments.rels) {
			if (templateCache().isTemplate(rel)) {
				if (fileExists(fullPath(rel))) {
					arrayAppend(templates, rel);
				}
				if (inPlugins(rel)) { plugins = true; }
				if (left(rel, 16) eq "models/entities/") { out.ormReload = true; }
				if (listFindNoCase("Application.cfc,Application.cfm", rel)) { out.reinit = true; }
			}
		}
		if (arrayLen(templates)) {
			cleared = templateCache().clear(templates, plugins);
			out.cleared = cleared.success ? arrayLen(templates) : 0;
			out.reloadedPlugins = plugins and cleared.success;
			out.message = cleared.message;
			out.summary = cleared.message;
		} else if (plugins) {
			templateCache().reloadPlugins();
			out.reloadedPlugins = true;
			out.summary = "The plugins are made again on the next request.";
			out.message = out.summary;
		}
		return out;
	}

	public struct function clearCache(required array rels) output="false" hint="By hand: the files or folders picked. { success, message }" {
		var picked = [];
		var p = "";
		var plugins = false;
		var result = {};
		var c = context();
		var problem = "";
		for (p in arguments.rels) {
			p = clean(p);
			if (len(p) and not isHidden(p) and len(fullPath(p))) {
				// The owner may clear any file. Anyone else: what they may change.
				if (not c.owner) {
					problem = writeProblem(p eq "plugins" ? "plugins/x.cfm" : p, p neq "plugins" and directoryExists(fullPath(p)), c);
					if (len(problem) and problem neq "fresh") {
						return { "success": false, "message": "You can clear the cache only for files you can change." };
					}
				}
				arrayAppend(picked, p);
				if (inPlugins(p) or p eq "plugins") { plugins = true; }
			}
		}
		if (not arrayLen(picked)) {
			return { "success": false, "message": "Pick the .cfm and .cfc files, or folders, to clear." };
		}
		result = templateCache().clear(picked, plugins);
		logAction("clear-cache", arrayToList(picked, ", "), result.cleared, "", result.message);
		return { "success": result.success, "message": result.message, "engine": result.engine };
	}

	public struct function reloadPlugins() output="false" {
		if (not context().plugins) {
			return { "success": false, "message": roleProblem("plugins") };
		}
		templateCache().reloadPlugins();
		logAction("reload-plugins", "plugins", 0, "", "");
		return { "success": true, "message": "The plugins are made again on the next request." };
	}

	/* ****************************************************************************************************************
		Downloads: a one-time ticket, made by a POST with the CSRF token, good for a minute. The POST makes the zip too
		(2026-12-16), so the window can say what went wrong; the browser's own download couldn't.
	***************************************************************************************************************** */

	public struct function downloadTicket(required array rels) output="false" hint="{ success, ticket, fileName, size, message }. An empty path is the whole blog." {
		var c = context();
		var ready = {};
		var picked = [];
		var p = "";
		var ticket = lCase(replace(createUUID(), "-", "", "all")) & lCase(replace(createUUID(), "-", "", "all"));
		for (p in arguments.rels) {
			p = clean(p);
			if (left(p, 9) eq "@backups/") {
				if (not c.owner) {
					return { "success": false, "message": "Only the blog's owner can download backups." };
				}
				if (not len(backupSetPath(mid(p, 10, 100)))) {
					return { "success": false, "message": "That backup isn't there." };
				}
				arrayAppend(picked, p);
				continue;
			}
			// First: a path that doesn't resolve is refused. BoxLang says an empty path exists, and would list some other folder.
			if (not len(fullPath(p))) {
				return { "success": false, "message": "You can't download that." };
			}
			if (len(p) and not canDownload(p, c)) {
				return { "success": false, "message": canSee(p, directoryExists(fullPath(p)), c) ? "You can't download " & p & "." : roleProblem(p) };
			}
			if (not fileExists(fullPath(p)) and not directoryExists(fullPath(p))) {
				return { "success": false, "message": p & " isn't there." };
			}
			arrayAppend(picked, p);
		}
		if (not arrayLen(picked)) {
			return { "success": false, "message": "Pick what to download." };
		}
		if (not structKeyExists(session, "fileManagerTickets")) {
			session.fileManagerTickets = {};
		}
		ready = makeDownload(picked, ticket, c);
		if (not ready.success) {
			return ready;
		}
		session.fileManagerTickets[ticket] = { "ready": ready, "until": dateAdd("n", 1, now()) };
		return { "success": true, "ticket": ticket, "fileName": ready.fileName, "size": javaCast("long", getFileInfo(ready.path).size), "message": "" };
	}

	public struct function takeTicket(required string ticket) output="false" hint="The download a ticket stands for: { success, path, fileName, temporary, message }. The ticket is used up." {
		var t = {};
		if (not structKeyExists(session, "fileManagerTickets") or not structKeyExists(session.fileManagerTickets, arguments.ticket)) {
			return { "success": false, "message": "That download link has been used or has run out. Press Download again." };
		}
		t = session.fileManagerTickets[arguments.ticket];
		structDelete(session.fileManagerTickets, arguments.ticket);
		if (dateCompare(now(), t.until) gt 0) {
			if (t.ready.temporary and fileExists(t.ready.path)) {
				fileDelete(t.ready.path);
			}
			return { "success": false, "message": "That download link has run out. Press Download again." };
		}
		if (not fileExists(t.ready.path)) {
			return { "success": false, "message": "That file isn't there any more. Press Download again." };
		}
		return t.ready;
	}

	private struct function makeDownload(required array paths, required string ticket, required struct c) output="false" hint="One file as it is, or a zip in the temp folder: { success, path, fileName, temporary, message }." {
		var work = "";
		var zipPath = "";
		var p = "";
		var total = 0;
		var copied = 0;
		var f = "";
		var found = [];
		var old = "";
		var inZip = "";
		// One file: sent as it is.
		if (arrayLen(arguments.paths) eq 1 and left(arguments.paths[1], 9) neq "@backups/" and fileExists(fullPath(arguments.paths[1]))) {
			logAction("download", arguments.paths[1], getFileInfo(fullPath(arguments.paths[1])).size, "", "");
			return { "success": true, "path": fullPath(arguments.paths[1]), "fileName": listLast(arguments.paths[1], "/"), "temporary": false };
		}
		// Zips that were made and never fetched.
		old = directoryList(getTempDirectory(), false, "query", "galaxie-files-*.zip");
		cfloop(query="old") {
			if (reFind("^galaxie-files-[a-f0-9]{64}\.zip$", old.name) and dateDiff("n", old.dateLastModified, now()) gt 60) {
				try { fileDelete(getTempDirectory() & old.name); } catch (any inUse) {}
			}
		}
		// Anything else: a zip, made in the temp folder and deleted after it is sent. Hidden files are left out of folders.
		work = getTempDirectory() & "galaxie-files-download-" & arguments.ticket;
		cfdirectory(action="create", directory=work, recurse="true");
		try {
			for (p in arguments.paths) {
				if (left(p, 9) eq "@backups/") {
					copyFolder(backupSetPath(mid(p, 10, 100)), work & "/backup-" & mid(p, 10, 100));
					continue;
				}
				if (fileExists(fullPath(p))) {
					total += getFileInfo(fullPath(p)).size;
					copyOne(fullPath(p), work & "/" & listLast(p, "/"));
					copied++;
					continue;
				}
				found = directoryList(fullPath(p), true, "path", "", "", "file");
				for (f in found) {
					local.rel = relOf(f);
					if (canDownload(local.rel, arguments.c)) {
						total += getFileInfo(f).size;
						if (total gt variables.maxDownloadBytes) {
							return { "success": false, "message": "That is more than 500 MB. Download a smaller folder or fewer files." };
						}
						inZip = len(p) ? listLast(p, "/") & "/" & mid(local.rel, len(p) + 2, len(local.rel)) : "blog/" & local.rel;
						copyOne(f, work & "/" & inZip);
						copied++;
					}
				}
			}
			if (not copied and not reFind("@backups/", arrayToList(arguments.paths))) {
				return { "success": false, "message": "There are no files in it to download." };
			}
			zipPath = getTempDirectory() & "galaxie-files-" & arguments.ticket & ".zip";
			zipFolder(work, zipPath);
		} finally {
			try { directoryDelete(work, true); } catch (any cleanError) {}
		}
		logAction("download-zip", arrayLen(arguments.paths) eq 1 and not len(arguments.paths[1]) ? "(the whole blog)" : arrayToList(arguments.paths, ", "), total, "", copied & " files");
		return { "success": true, "path": zipPath, "fileName": (arrayLen(arguments.paths) eq 1 ? (len(arguments.paths[1]) ? reReplace(listLast(arguments.paths[1], "/"), "^@backups/", "backup-") : "blog") : "galaxie-files") & "-" & dateFormat(now(), "yyyy-mm-dd") & ".zip", "temporary": true };
	}

	/* Zips are read and written with java.util.zip, the same on Adobe ColdFusion, Lucee and BoxLang. */

	public array function zipEntries(required string zipPath) output="false" hint="[{ name, size, folder }] for every entry, sizes as the zip says them." {
		var out = [];
		var zip = createObject("java", "java.util.zip.ZipFile").init(arguments.zipPath);
		var entry = "";
		try {
			// Collections.list: Adobe ColdFusion may not call the private class that entries() gives back.
			for (entry in createObject("java", "java.util.Collections").list(zip.entries())) {
				arrayAppend(out, { "name": entry.getName(), "size": max(0, entry.getSize()), "folder": entry.isDirectory() });
			}
		} finally {
			zip.close();
		}
		return out;
	}

	private void function unzipOne(required string zipPath, required string name, required string destination) output="false" hint="One entry to a file. Stops at maxFileBytes, whatever the zip claims the size is." {
		var zip = createObject("java", "java.util.zip.ZipFile").init(arguments.zipPath);
		var entry = zip.getEntry(arguments.name);
		var input = "";
		var output = "";
		var buffer = "";
		var count = 0;
		var total = 0;
		try {
			if (isNull(entry) or entry.isDirectory()) {
				return;
			}
			if (not directoryExists(getDirectoryFromPath(arguments.destination))) {
				makeDir(getDirectoryFromPath(arguments.destination));
			}
			// In a public class of Java's: Adobe ColdFusion may not read from the private one that getInputStream() gives back.
			input = createObject("java", "java.io.BufferedInputStream").init(zip.getInputStream(entry));
			output = createObject("java", "java.io.FileOutputStream").init(arguments.destination);
			buffer = createObject("java", "java.lang.reflect.Array").newInstance(createObject("java", "java.lang.Byte").TYPE, 65536);
			count = input.read(buffer);
			while (count gt 0) {
				total += count;
				if (total gt variables.maxFileBytes) {
					throw(message="#arguments.name# is larger than 100 MB unzipped.");
				}
				output.write(buffer, 0, count);
				count = input.read(buffer);
			}
		} finally {
			if (isObject(output)) { output.close(); }
			if (isObject(input)) { input.close(); }
			zip.close();
		}
	}

	private void function zipFolder(required string folder, required string zipPath) output="false" hint="Every file under folder, with paths relative to it." {
		var base = createObject("java", "java.io.File").init(arguments.folder).getCanonicalPath();
		var output = createObject("java", "java.util.zip.ZipOutputStream").init(createObject("java", "java.io.FileOutputStream").init(arguments.zipPath));
		var f = "";
		try {
			for (f in directoryList(arguments.folder, true, "path", "", "", "file")) {
				output.putNextEntry(createObject("java", "java.util.zip.ZipEntry").init(replace(mid(f, len(base) + 2, len(f)), "\", "/", "all")));
				createObject("java", "java.nio.file.Files").copy(createObject("java", "java.io.File").init(f).toPath(), output);
				output.closeEntry();
			}
		} finally {
			output.close();
		}
	}

	private void function copyOne(required string source, required string destination) output="false" {
		if (not directoryExists(getDirectoryFromPath(arguments.destination))) {
			cfdirectory(action="create", directory=getDirectoryFromPath(arguments.destination), recurse="true");
		}
		cffile(action="copy", source=arguments.source, destination=arguments.destination);
	}

	private void function copyFolder(required string source, required string destination) output="false" {
		var f = "";
		var base = createObject("java", "java.io.File").init(arguments.source).getCanonicalPath();
		for (f in directoryList(arguments.source, true, "path", "", "", "file")) {
			copyOne(f, arguments.destination & "/" & replace(mid(f, len(base) + 2, len(f)), "\", "/", "all"));
		}
	}

	/* ****************************************************************************************************************
		Backups. A set is a folder: set.json ({ id, created, user, action, note, files: [{ path, size }] }) and files/<path>.bak.
		The .bak ending keeps the web server from running a backed-up .cfm, when the folder has to be inside the web root.
	***************************************************************************************************************** */

	public string function backupRoot() output="false" hint="Where the sets are kept: fileBackupFolder in galaxie.ini, else galaxie-backups beside the website's folder (off the web), else cache/fileBackups." {
		var named = "";
		var outside = "";
		var site = "";
		if (structKeyExists(application, "galaxieFileBackupRoot") and len(application.galaxieFileBackupRoot)) {
			return application.galaxieFileBackupRoot;
		}
		try {
			named = trim(getProfileString(application.blogIniPath, "default", "fileBackupFolder"));
		} catch (any iniError) {}
		if (not len(named)) {
			// A blog in a folder of the site (example.com/blog): beside the blog would still be on the web, so go above the site's
			// own folder. The hash keeps two blogs with the same folder name on one server apart.
			site = createObject("java", "java.io.File").init(expandPath("/")).getCanonicalPath();
			if (compareNoCase(left(variables.root & variables.sep, len(site) + 1), site & variables.sep) neq 0) {
				site = variables.root;
			}
			outside = createObject("java", "java.io.File").init(site).getParent();
			if (len(outside ?: "")) {
				named = outside & variables.sep & "galaxie-backups" & variables.sep & reReplace(listLast(variables.root, "/\"), "[^A-Za-z0-9_-]", "", "all") & "-" & left(lCase(hash(variables.root, "SHA-256")), 8) & "-files";
				try {
					if (not directoryExists(named)) { makeDir(named); }
				} catch (any outsideError) {
					named = "";
				}
			}
		}
		if (not len(named)) {
			named = variables.root & variables.sep & "cache" & variables.sep & "fileBackups";
		}
		if (not directoryExists(named)) {
			makeDir(named);
		}
		named = createObject("java", "java.io.File").init(named).getCanonicalPath();
		hideBackupsFromWeb(named);
		application.galaxieFileBackupRoot = named;
		return application.galaxieFileBackupRoot;
	}

	private void function hideBackupsFromWeb(required string dir) output="false" hint="When the backups folder is inside the website: stops the web server from listing it. The sets' names are random, but ColdFusion's own web server lists a folder with no index page, and a listing would give them, and so the saved source, to anyone." {
		var site = createObject("java", "java.io.File").init(expandPath("/")).getCanonicalPath();
		var d = arguments.dir & variables.sep;
		if (compareNoCase(left(d, len(site) + 1), site & variables.sep) neq 0 and compareNoCase(left(d, len(variables.root) + 1), variables.root & variables.sep) neq 0) {
			return;
		}
		if (not fileExists(d & "index.cfm")) {
			fileWrite(d & "index.cfm", "<" & "cfheader statuscode=""404""><" & "cfabort>", "utf-8");
		}
		if (not fileExists(d & ".htaccess")) {
			fileWrite(d & ".htaccess", "Require all denied" & chr(10), "utf-8");
		}
	}

	private string function backupRootRel() output="false" hint="The backups folder relative to the blog folder, when it is inside it." {
		var r = application.galaxieFileBackupRoot ?: "";
		if (len(r) and left(r, len(variables.root) + 1) eq variables.root & variables.sep) {
			return relOf(r);
		}
		return "";
	}

	public struct function newBackupSet(required string action, string note = "") output="false" {
		// Milliseconds after the time, so sets made in the same second still sort in the order they were made. Java writes all of
		// it from one clock reading (getTickCount() mod 1000 doesn't fit in Adobe ColdFusion's integer).
		var id = createObject("java", "java.text.SimpleDateFormat").init("yyyyMMdd-HHmmss-SSS").format(createObject("java", "java.util.Date").init()) & left(lCase(hash(createUUID() & rand("SHA1PRNG"), "SHA-256")), 21);
		var dir = backupRoot() & variables.sep & id;
		makeDir(dir & variables.sep & "files");
		return { "id": id, "dir": dir, "created": iso(now()), "user": session.userName ?: "", "action": arguments.action, "note": arguments.note, "files": [] };
	}

	public void function addToBackupSet(required struct set, required string rel) output="false" {
		var source = fullPath(arguments.rel);
		var dest = arguments.set.dir & variables.sep & "files" & variables.sep & replace(arguments.rel, "/", variables.sep, "all") & ".bak";
		if (not len(source) or not fileExists(source)) {
			return;
		}
		if (not directoryExists(getDirectoryFromPath(dest))) {
			makeDir(getDirectoryFromPath(dest));
		}
		cffile(action="copy", source=source, destination=dest);
		arrayAppend(arguments.set.files, { "path": arguments.rel, "size": javaCast("long", getFileInfo(source).size) });
	}

	public void function finishBackupSet(required struct set) output="false" {
		var saved = duplicate(arguments.set);
		structDelete(saved, "dir");
		fileWrite(arguments.set.dir & variables.sep & "set.json", serializeJSON(saved), "utf-8");
		pruneBackups();
	}

	public string function backupSetPath(required string id) output="false" hint="The folder of a set, or empty when there's no such set." {
		var dir = "";
		if (not reFind("^[0-9]{8}-[0-9]{6}-[0-9]{3}[0-9a-f]{21}$", arguments.id)) {
			return "";
		}
		dir = backupRoot() & variables.sep & arguments.id;
		return fileExists(dir & variables.sep & "set.json") ? dir : "";
	}

	public array function listBackups(numeric limit = 100) output="false" hint="The newest sets first: [{ id, created, user, action, note, files: [{ path, size }] }]" {
		var out = [];
		var dirs = [];
		var d = "";
		var info = {};
		try {
			dirs = setFolders();
		} catch (any listError) {
			return out;
		}
		for (d in dirs) {
			if (arrayLen(out) gte arguments.limit) { break; }
			if (len(backupSetPath(d))) {
				try {
					info = deserializeJSON(fileRead(backupSetPath(d) & variables.sep & "set.json", "utf-8"));
					arrayAppend(out, info);
				} catch (any readError) {}
			}
		}
		return out;
	}

	public array function backupsOf(required string rel) output="false" hint="The sets that hold a copy of this file, newest first." {
		var out = [];
		var s = {};
		var f = {};
		for (s in listBackups(variables.maxBackupSets)) {
			for (f in s.files) {
				if (f.path eq arguments.rel) {
					arrayAppend(out, { "setId": s.id, "created": s.created, "user": s.user, "action": s.action, "size": f.size });
					break;
				}
			}
		}
		return out;
	}

	public struct function restore(required string setId, string onlyPath = "") output="false" hint="Puts the files of a set back (or only one of them). What they replace is backed up first, in a new set. { success, restored, message, cache }" {
		var dir = backupSetPath(arguments.setId);
		var info = {};
		var c = context();
		var restored = [];
		var refused = [];
		var f = {};
		var problem = "";
		var set = {};
		var hasSet = false;
		var source = "";
		var result = {};
		if (not c.owner) {
			return { "success": false, "message": "Only the blog's owner can restore backups." };
		}
		if (not len(dir)) {
			return { "success": false, "message": "That backup isn't there." };
		}
		info = deserializeJSON(fileRead(dir & variables.sep & "set.json", "utf-8"));
		for (f in info.files) {
			if (len(arguments.onlyPath) and f.path neq arguments.onlyPath) {
				continue;
			}
			problem = writeProblem(f.path, false, c);
			if (problem eq "fresh") {
				return { "success": false, "fresh": true, "message": "Confirm it's you first." };
			}
			if (len(problem)) {
				arrayAppend(refused, { "path": f.path, "message": problem });
				continue;
			}
			source = dir & variables.sep & "files" & variables.sep & replace(f.path, "/", variables.sep, "all") & ".bak";
			if (not fileExists(source)) {
				arrayAppend(refused, { "path": f.path, "message": "The copy is missing from the backup." });
				continue;
			}
			if (fileExists(fullPath(f.path))) {
				if (not hasSet) {
					set = newBackupSet("restore", "before restoring " & arguments.setId);
					hasSet = true;
				}
				addToBackupSet(set, f.path);
			}
			if (not directoryExists(getDirectoryFromPath(fullPath(f.path)))) {
				makeDir(getDirectoryFromPath(fullPath(f.path)));
			}
			cffile(action="copy", source=source, destination=fullPath(f.path));
			arrayAppend(restored, f.path);
		}
		if (hasSet) {
			finishBackupSet(set);
		}
		result = { "success": true, "restored": restored, "refused": refused, "message": "" };
		result["cache"] = afterWrite(restored);
		logAction("restore", arguments.setId & (len(arguments.onlyPath) ? " " & arguments.onlyPath : ""), arrayLen(restored), "", result.cache.summary);
		return result;
	}

	public struct function exportContent() output="false" hint="The blog's content (Backup, Import and Export's export) kept as a backup set. { success, setId, message }" {
		var pkgObj = createObject("component", application.modelsComponentPath & ".BlogPackage").init();
		var made = pkgObj.exportPackage(0);
		var set = newBackupSet("content-export", made.fileName);
		var dest = set.dir & variables.sep & "files" & variables.sep & made.fileName & ".bak";
		cffile(action="move", source=made.path, destination=dest);
		arrayAppend(set.files, { "path": made.fileName, "size": javaCast("long", getFileInfo(dest).size), "export": true });
		finishBackupSet(set);
		logAction("export-content", made.fileName, getFileInfo(dest).size, "", "");
		return { "success": true, "setId": set.id, "message": "The content export is kept in Backups." };
	}

	private array function setFolders() output="false" hint="The names of the sets' folders, newest first. Sorted here: Lucee doesn't sort directoryList's names the way Adobe ColdFusion does, and pruneBackups deletes from the end." {
		var dirs = [];
		var d = "";
		for (d in directoryList(backupRoot(), false, "name", "", "", "dir")) {
			arrayAppend(dirs, listLast(d, "/\"));
		}
		arraySort(dirs, "textnocase", "desc");
		return dirs;
	}

	private void function pruneBackups() output="false" {
		var dirs = [];
		var i = 0;
		try {
			dirs = setFolders();
			for (i = variables.maxBackupSets + 1; i lte arrayLen(dirs); i++) {
				if (len(backupSetPath(dirs[i]))) {
					directoryDelete(backupSetPath(dirs[i]), true);
				}
			}
		} catch (any pruneError) {}
	}

	/* ****************************************************************************************************************
		The code level and its switch
	***************************************************************************************************************** */

	public struct function level() output="false" hint="{ base: off|plugins, wholeSiteUntil, cap, effective: off|plugins|everywhere, pending }" {
		var base = signIn().getSetting("fileManagerLevel", "off");
		var until = signIn().getSetting("fileManagerWholeSiteUntil", "");
		var cap = "everywhere";
		var effective = "";
		var pending = {};
		try {
			if (structKeyExists(application, "blogIniPath")) {
				cap = lCase(trim(getProfileString(application.blogIniPath, "default", "codeUploads")));
			}
		} catch (any iniError) {}
		if (not listFindNoCase(variables.levels, cap)) { cap = "everywhere"; }
		if (not listFindNoCase("off,plugins", base)) { base = "off"; }
		effective = base;
		if (len(until) and isDate(until) and dateCompare(now(), parseDateTime(until)) lt 0) {
			effective = "everywhere";
		} else {
			until = "";
		}
		if (listFind(variables.levels, effective) gt listFind(variables.levels, cap)) {
			effective = cap;
		}
		try {
			pending = deserializeJSON(signIn().getSetting("fileManagerPending", "{}"));
			if (not isStruct(pending) or not structKeyExists(pending, "until") or dateCompare(now(), parseDateTime(pending.until)) gt 0) {
				pending = {};
			}
		} catch (any pendingError) { pending = {}; }
		return { "base": base, "wholeSiteUntil": until, "cap": cap, "effective": effective, "pending": structIsEmpty(pending) ? "" : pending.level };
	}

	public struct function lower(required string newLevel) output="false" hint="Lowering is instant: plugins or off; it also ends Whole site." {
		var before = level();
		if (not listFindNoCase("off,plugins", arguments.newLevel)) {
			return { "success": false, "message": "That isn't a level." };
		}
		if (listFind(variables.levels, arguments.newLevel) gt listFind("off,plugins", before.base) and before.effective neq "everywhere") {
			return { "success": false, "message": "Raising the level needs the emailed link." };
		}
		signIn().setSetting("fileManagerLevel", arguments.newLevel);
		signIn().setSetting("fileManagerWholeSiteUntil", "");
		signIn().setSetting("fileManagerPending", "{}");
		logAction("level", arguments.newLevel, 0, "", "lowered from " & before.effective);
		notifyOwner("Code uploads are now " & labelOf(arguments.newLevel), "The code-upload level in the File Manager was set to " & labelOf(arguments.newLevel) & " by " & (session.userName ?: "?") & " from " & cgi.remote_addr & ".");
		return { "success": true, "level": level(), "message": "Code uploads are now " & labelOf(arguments.newLevel) & "." };
	}

	public struct function requestRaise(required string newLevel) output="false" hint="The owner, after a fresh second step, asks to raise the level: a link is emailed to the owner's address. { success, message }" {
		var current = level();
		var token = "";
		var owner = [];
		var link = "";
		if (not listFindNoCase("plugins,everywhere", arguments.newLevel)) {
			return { "success": false, "message": "That isn't a level." };
		}
		if (listFind(variables.levels, arguments.newLevel) gt listFind(variables.levels, current.cap)) {
			return { "success": false, "message": "This server's galaxie.ini (codeUploads=" & current.cap & ") doesn't allow " & labelOf(arguments.newLevel) & "." };
		}
		owner = application.blog.users.getBlogOwner();
		if (not arrayLen(owner) or not len(owner[1]["Email"] ?: "") or not isValid("email", owner[1]["Email"])) {
			return { "success": false, "message": "The owner's account has no email address to send the link to. Add one in your profile first." };
		}
		token = lCase(hash(createUUID() & rand("SHA1PRNG") & now(), "SHA-256"));
		signIn().setSetting("fileManagerPending", serializeJSON({ "hash": hash(token, "SHA-256"), "level": arguments.newLevel, "user": session.userName ?: "", "until": iso(dateAdd("n", variables.confirmMinutes, now()), " ") }));
		link = (application.blogHostUrl ?: "") & "/admin/fileManagerConfirm.cfm?token=" & token;
		createObject("component", application.utilsComponentPath).mail(
			to = owner[1]["Email"],
			subject = "Confirm: " & labelOf(arguments.newLevel) & " code uploads in the File Manager",
			body = "<p>Someone signed in as <b>" & encodeForHtml(session.userName ?: "") & "</b> from " & encodeForHtml(cgi.remote_addr) & " asked to turn code uploads up to <b>" & labelOf(arguments.newLevel) & "</b> in the File Manager.</p>"
				& (arguments.newLevel eq "everywhere" ? "<p>Whole site lets the owner change any file of the blog, and turns itself off after " & variables.wholeSiteMinutes & " minutes.</p>" : "")
				& "<p><a href=""" & link & """>Confirm it</a> within " & variables.confirmMinutes & " minutes, signed in as the owner. The page asks once more before anything changes.</p>"
				& "<p>If this wasn't you, don't open the link: nothing changes. Then change your password.</p>",
			cc = "",
			kind = "File manager"
		);
		logAction("level-requested", arguments.newLevel, 0, "", "link emailed to the owner");
		return { "success": true, "message": "We emailed a link to the owner's address. Open it within " & variables.confirmMinutes & " minutes, signed in as the owner, to turn on " & labelOf(arguments.newLevel) & "." };
	}

	public struct function pendingFor(required string token) output="false" hint="For the confirmation page: { success, level, message } without using the link up." {
		var pending = {};
		try { pending = deserializeJSON(signIn().getSetting("fileManagerPending", "{}")); } catch (any readError) { pending = {}; }
		if (not isStruct(pending) or not structKeyExists(pending, "hash") or not len(arguments.token)
			or compare(pending.hash, hash(arguments.token, "SHA-256")) neq 0) {
			return { "success": false, "message": "This link isn't valid any more. Ask for a new one in the File Manager, under Settings." };
		}
		if (dateCompare(now(), parseDateTime(pending.until)) gt 0) {
			return { "success": false, "message": "This link has run out. Ask for a new one in the File Manager, under Settings." };
		}
		return { "success": true, "level": pending.level, "label": labelOf(pending.level), "message": "" };
	}

	public struct function confirmRaise(required string token) output="false" hint="The emailed link, confirmed by the owner, signed in. The link works once." {
		var pending = pendingFor(arguments.token);
		if (not pending.success) {
			return pending;
		}
		if (not context().owner) {
			return { "success": false, "message": "Sign in as the blog's owner to confirm." };
		}
		signIn().setSetting("fileManagerPending", "{}");
		if (pending.level eq "everywhere") {
			if (level().base eq "off") {
				// Whole site ends back at off, where it started.
				signIn().setSetting("fileManagerLevel", "off");
			}
			signIn().setSetting("fileManagerWholeSiteUntil", iso(dateAdd("n", variables.wholeSiteMinutes, now()), " "));
		} else {
			signIn().setSetting("fileManagerLevel", "plugins");
			signIn().setSetting("fileManagerWholeSiteUntil", "");
		}
		logAction("level", pending.level, 0, "", "raised with the emailed link");
		notifyOwner("Code uploads are now " & pending.label, "Code uploads in the File Manager were turned up to " & pending.label & " by " & (session.userName ?: "?") & " from " & cgi.remote_addr & (pending.level eq "everywhere" ? ". Whole site turns itself off after " & variables.wholeSiteMinutes & " minutes." : "."));
		return { "success": true, "level": pending.level, "label": pending.label, "message": "Code uploads are now " & pending.label & (pending.level eq "everywhere" ? ", for " & variables.wholeSiteMinutes & " minutes." : ".") };
	}

	public string function labelOf(required string lvl) output="false" {
		switch (arguments.lvl) {
			case "plugins": return "Plugins folder";
			case "everywhere": return "Whole site";
		}
		return "Off";
	}

	private void function notifyOwner(required string subject, required string text) output="false" {
		var owner = [];
		try {
			owner = application.blog.users.getBlogOwner();
			if (arrayLen(owner) and isValid("email", owner[1]["Email"] ?: "")) {
				createObject("component", application.utilsComponentPath).mail(to = owner[1]["Email"], subject = arguments.subject, body = "<p>" & encodeForHtml(arguments.text) & "</p><p>The File Manager keeps a log of every change (Tools, File Manager, Log).</p>", cc = "", kind = "File manager");
			}
		} catch (any mailError) {
			cflog(file="galaxieFiles", type="warning", text=(request.galaxieLogSite ?: "") & "The owner couldn't be emailed: #mailError.message#");
		}
	}

	/* ****************************************************************************************************************
		The log: FileLog, and the galaxieFiles log file.
	***************************************************************************************************************** */

	public void function logAction(required string action, required string path, numeric bytes = 0, string sha = "", string detail = "") output="false" {
		cflog(file="galaxieFiles", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName ?: '?'# #cgi.remote_addr# #arguments.action# #left(arguments.path, 500)# #arguments.detail#");
		try {
			ensureTable();
			queryExecute("INSERT INTO FileLog (BlogRef, UserName, IpAddress, Action, Path, Bytes, Sha256, Detail, Created) VALUES (:blogId, :userName, :ip, :action, :path, :bytes, :sha, :detail, :created)", {
				blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
				userName = { value = left(session.userName ?: "", 100), cfsqltype = "cf_sql_varchar" },
				ip = { value = left(cgi.remote_addr, 64), cfsqltype = "cf_sql_varchar" },
				action = { value = left(arguments.action, 30), cfsqltype = "cf_sql_varchar" },
				path = { value = left(arguments.path, 1000), cfsqltype = "cf_sql_varchar" },
				bytes = { value = arguments.bytes, cfsqltype = "cf_sql_bigint" },
				sha = { value = left(arguments.sha, 64), cfsqltype = "cf_sql_varchar" },
				detail = { value = left(arguments.detail, 2000), cfsqltype = "cf_sql_varchar" },
				created = { value = now(), cfsqltype = "cf_sql_timestamp" }
			});
		} catch (any logError) {
			cflog(file="galaxieFiles", type="error", text=(request.galaxieLogSite ?: "") & "FileLog: #logError.message#");
		}
	}

	public array function readLog(numeric limit = 200, string onlyUser = "") output="false" hint="The newest first: [{ when, user, ip, action, path, bytes, detail }]. onlyUser: that person's own entries." {
		var rows = "";
		var out = [];
		ensureTable();
		rows = queryExecute("SELECT FileLogId, UserName, IpAddress, Action, Path, Bytes, Detail, Created FROM FileLog WHERE BlogRef = :blogId" & (len(arguments.onlyUser) ? " AND UserName = :onlyUser" : "") & " ORDER BY FileLogId DESC",
			len(arguments.onlyUser) ? { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, onlyUser = { value = arguments.onlyUser, cfsqltype = "cf_sql_varchar" } } : { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { maxrows = arguments.limit });
		cfloop(query="rows") {
			arrayAppend(out, { "when": iso(rows.Created), "user": rows.UserName, "ip": rows.IpAddress, "action": rows.Action, "path": rows.Path, "bytes": javaCast("long", val(rows.Bytes)), "detail": rows.Detail ?: "" });
		}
		return out;
	}

	public boolean function looksRight(required string full, required string name) output="false" hint="A picture's first bytes match its ending (jpg, png, gif, webp, bmp); other files aren't checked." {
		var e = extOf(arguments.name);
		var stream = "";
		var bytes = [];
		var b = 0;
		var i = 0;
		var hex = "";
		if (not listFindNoCase("jpg,jpeg,png,gif,webp,bmp", e)) {
			return true;
		}
		try {
			stream = createObject("java", "java.io.FileInputStream").init(arguments.full);
			for (i = 1; i lte 12; i++) {
				b = stream.read();
				if (b lt 0) { break; }
				hex = hex & right("0" & formatBaseN(b, 16), 2);
			}
		} catch (any readError) {
			return false;
		} finally {
			if (isObject(stream)) { try { stream.close(); } catch (any closeError) {} }
		}
		hex = uCase(hex);
		switch (e) {
			case "jpg": case "jpeg": return left(hex, 6) eq "FFD8FF";
			case "png": return left(hex, 16) eq "89504E470D0A1A0A";
			case "gif": return left(hex, 8) eq "47494638";
			case "webp": return left(hex, 8) eq "52494646" and mid(hex, 17, 8) eq "57454250";
			case "bmp": return left(hex, 4) eq "424D";
		}
		return true;
	}

	public string function iso(required date d, string between = "T") output="false" hint="2026-12-16T21:05:00, built by hand so every engine gives the same text (BoxLang reads date masks differently)." {
		var w = arguments.d;
		return year(w) & "-" & right("0" & month(w), 2) & "-" & right("0" & day(w), 2) & arguments.between & right("0" & hour(w), 2) & ":" & right("0" & minute(w), 2) & ":" & right("0" & second(w), 2);
	}

	private string function hashOf(required string full) output="false" {
		try {
			return lCase(hash(fileReadBinary(arguments.full), "SHA-256"));
		} catch (any hashError) {
			return "";
		}
	}

	private void function ensureTable() output="false" hint="Creates FileLog the first time it's needed, once per application start." {
		var updater = "";
		if (structKeyExists(application, "fileLogTableReady")) {
			return;
		}
		lock name="galaxieFileLogTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "fileLogTableReady")) {
				updater = createObject("component", application.modelsComponentPath & ".DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("FileLog", {
					sqlServer: "CREATE TABLE FileLog (FileLogId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserName NVARCHAR(100) NULL, IpAddress NVARCHAR(64) NULL, Action NVARCHAR(30) NOT NULL, Path NVARCHAR(1000) NULL, Bytes BIGINT NULL, Sha256 NVARCHAR(64) NULL, Detail NVARCHAR(2000) NULL, Created DATETIME NOT NULL)",
					mySql: "CREATE TABLE FileLog (FileLogId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserName VARCHAR(100) NULL, IpAddress VARCHAR(64) NULL, Action VARCHAR(30) NOT NULL, Path VARCHAR(1000) NULL, Bytes BIGINT NULL, Sha256 VARCHAR(64) NULL, Detail VARCHAR(2000) NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE FileLog (FileLogId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserName VARCHAR(100) NULL, IpAddress VARCHAR(64) NULL, Action VARCHAR(30) NOT NULL, Path VARCHAR(1000) NULL, Bytes BIGINT NULL, Sha256 VARCHAR(64) NULL, Detail VARCHAR(2000) NULL, Created TIMESTAMP NOT NULL)"
				});
				application.fileLogTableReady = true;
			}
		}
	}

	/* ****************************************************************************************************************
		Helpers
	***************************************************************************************************************** */

	private void function makeDir(required string full) output="false" hint="A folder and the ones above it. directoryCreate() takes only the path on Adobe ColdFusion 2023, so Java makes them, the same on every engine." {
		var dir = createObject("java", "java.io.File").init(arguments.full);
		if (not dir.isDirectory() and not dir.mkdirs() and not dir.isDirectory()) {
			throw(message="The folder #arguments.full# couldn't be made. Check that ColdFusion may write there.");
		}
	}

	public any function templateCache() output="false" {
		if (not structKeyExists(variables, "cacheObj")) {
			variables.cacheObj = createObject("component", application.modelsComponentPath & ".services.TemplateCache").init(variables.root);
		}
		return variables.cacheObj;
	}

	public any function signIn() output="false" {
		if (not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "encryptText") or not structKeyExists(application.signIn, "setSetting")) {
			application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init();
		}
		return application.signIn;
	}

	public any function twoStep() output="false" {
		if (not structKeyExists(variables, "twoStepObj")) {
			variables.twoStepObj = createObject("component", application.modelsComponentPath & ".TwoStep").init(signIn());
		}
		return variables.twoStepObj;
	}

}
