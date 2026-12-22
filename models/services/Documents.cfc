/*
	Documents (2026-12-17, owner: "it would also be nice to have document functionality in the blog and limit the rights of certain files to
	specific groups"; "admins should have access to everything"; "I may use this for my own purposes at work").

	Files for people to download, in folders, each folder and file open to everyone, to signed-in members, or to some member groups
	(Member Groups: by hand, or by rules on Windows groups, Microsoft groups and app roles).

	Where things are:
		admin/adminInterface/documents.cfm       the Documents window (139): folders, uploads, who can open what, versions, the download log
		admin/adminInterface/insertDocuments.cfm the Insert Documents window (140) of the post editor
		api/Documents.cfc                        what both call, and what the readers' list calls
		documents/index.cfm, documents/get.cfm   the readers' page, and the one address a file is ever sent from
		assets/js/documents.js                   the readers' list, on that page and in posts and pages

	Who can open a file:
		An admin user (anyone signed in to the administration): every file. Everyone else has to pass the file's own setting AND the
		setting of every folder it is in, so a file or a folder inside another can only narrow who can open it, never widen it. The
		values are the same as Post.ReadAccess: empty (a top folder: everyone; anything inside: the same as its folder), members, or
		groups:,1,4,. Anything else is refused. It is worked out on the server for every list, every search and every download.
		Managing (uploading, changing, deleting, who can open what) needs the Manage Documents capability (ManageDocuments).

	The files themselves are never inside the website: they are in galaxieDocuments/<blog id>/ beside the web root, under random names
	ending in .bin, or in tools/data/documents/ with the folder closed to the web when that can't be made (as Shop.cfc does). Only
	documents/get.cfm sends them, as an attachment, and writes the download log first: a file that can't be logged isn't sent.

	An upload comes in parts of a few megabytes (startUpload, addPart, finishUpload), so a large file needs no change to the limits of
	IIS or ColdFusion. A file with a name that is already in the folder becomes a new version of it.

	The tables (DocumentFolder, Document, DocumentVersion, DocumentDownload) are made with raw SQL the first time they're needed, like
	StatDaily, so no ORM reload and no database step are needed. Careful: on Adobe ColdFusion, x ?: y is y when x is 0.
*/
component output="false" hint="Documents: files in folders, who can open them, versions and the download log." {

	// What can be uploaded, and the first bytes each kind must have. Nothing here can run on the server, and it is never run: see above.
	variables.kinds = {
		"pdf": "pdf", "txt": "text", "csv": "text", "zip": "zip",
		"jpg": "jpg", "jpeg": "jpg", "png": "png", "gif": "gif", "webp": "webp",
		"docx": "zip", "xlsx": "zip", "pptx": "zip", "odt": "zip", "ods": "zip", "odp": "zip",
		"doc": "ole", "xls": "ole", "ppt": "ole", "rtf": "rtf"
	};
	variables.partSize = 4 * 1024 * 1024;

	public any function init() output="false" {
		return this;
	}

	// ********************************************************************************************
	//	Set-up: the capability, the tables, the private folder, the settings
	// ********************************************************************************************

	public void function ensureCapability() output="false" hint="Makes the Manage Documents capability when the blog doesn't have it yet and gives it to the Administrator role, once, as Plugins.cfc ensureManageCapability does. The admin home and the Roles window call it. Never throws." {
		var capability = "";
		var admins = [];
		var blogId = javaCast("int", application.BlogDbObj.getBlogId());
		if (structKeyExists(application, "galaxieManageDocumentsChecked")) {
			return;
		}
		try {
			lock name="galaxieDocumentsCapability_#application.applicationName#" type="exclusive" timeout="20" {
				capability = ormExecuteQuery("FROM Capability WHERE CapabilityName = :name", { name: "ManageDocuments" });
				if (arrayLen(capability)) {
					capability = capability[1];
				} else {
					transaction {
						capability = entityNew("Capability");
						capability.setCapabilityUuid(createUUID());
						capability.setCapabilityName("ManageDocuments");
						capability.setCapabilityUiLabel("Manage Documents");
						capability.setCapabilityDescription("May upload, change and delete documents, choose who can open them, and see who downloaded them.");
						capability.setDate(now());
						entitySave(capability);
					}
				}
				if (application.events.getSetting(0, "documentsCapabilityGiven", "") neq "yes") {
					admins = ormExecuteQuery("FROM Role as Role WHERE Role.BlogRef.BlogId = :blogId AND Role.RoleName = :name", { blogId: blogId, name: "Administrator" });
					if (arrayLen(admins)) {
						if (not arrayLen(ormExecuteQuery("FROM RoleCapability WHERE RoleRef = :role AND CapabilityRef = :capability", { role: admins[1], capability: capability }))) {
							queryExecute("INSERT INTO RoleCapability (BlogRef, RoleRef, CapabilityRef, #application.sqlDate#) VALUES (:blogId, :roleId, :capId, :now)", {
								blogId: num(blogId), roleId: num(admins[1].getRoleId()), capId: num(capability.getCapabilityId()), now: stampParam() });
						}
						application.events.setSetting(0, "documentsCapabilityGiven", "yes");
					}
					// The person who is signed in has it now, not only after signing in again.
					if (structKeyExists(session, "roles") and structKeyExists(session, "capabilityList")) {
						session.capabilityList = application.blog.users.getCapabilitiesByRole(session.roles, "capabilityList");
						session.capabilityIdList = application.blog.users.getCapabilitiesByRole(session.roles, "capabilityIdList");
					}
				}
				application.galaxieManageDocumentsChecked = now();
			}
		} catch (any capabilityError) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "The Manage Documents capability couldn't be made: #capabilityError.message#");
		}
	}

	public void function ensureTables() output="false" hint="Makes the tables and their indexes the first time they're needed, once per application start." {
		var updater = "";
		if (structKeyExists(application, "documentTablesReady")) {
			return;
		}
		lock name="galaxieDocumentTables_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "documentTablesReady")) {
				updater = createObject("component", application.modelsComponentPath & ".DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("DocumentFolder", {
					sqlServer: "CREATE TABLE DocumentFolder (DocumentFolderId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, ParentRef INT NOT NULL, FolderName NVARCHAR(150) NOT NULL, ReadAccess NVARCHAR(255) NULL, Created DATETIME NULL, CreatedBy NVARCHAR(125) NULL)",
					mySql: "CREATE TABLE DocumentFolder (DocumentFolderId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, ParentRef INT NOT NULL, FolderName VARCHAR(150) NOT NULL, ReadAccess VARCHAR(255) NULL, Created DATETIME NULL, CreatedBy VARCHAR(125) NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE DocumentFolder (DocumentFolderId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, ParentRef INT NOT NULL, FolderName VARCHAR(150) NOT NULL, ReadAccess VARCHAR(255) NULL, Created TIMESTAMP NULL, CreatedBy VARCHAR(125) NULL)"
				});
				updater.createTableIfMissing("Document", {
					sqlServer: "CREATE TABLE Document (DocumentId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, FolderRef INT NOT NULL, FileTitle NVARCHAR(200) NOT NULL, Description NVARCHAR(1000) NULL, ReadAccess NVARCHAR(255) NULL, VersionRef INT NULL, Created DATETIME NULL, CreatedBy NVARCHAR(125) NULL, Updated DATETIME NULL, Deleted DATETIME NULL)",
					mySql: "CREATE TABLE Document (DocumentId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, FolderRef INT NOT NULL, FileTitle VARCHAR(200) NOT NULL, Description VARCHAR(1000) NULL, ReadAccess VARCHAR(255) NULL, VersionRef INT NULL, Created DATETIME NULL, CreatedBy VARCHAR(125) NULL, Updated DATETIME NULL, Deleted DATETIME NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE Document (DocumentId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, FolderRef INT NOT NULL, FileTitle VARCHAR(200) NOT NULL, Description VARCHAR(1000) NULL, ReadAccess VARCHAR(255) NULL, VersionRef INT NULL, Created TIMESTAMP NULL, CreatedBy VARCHAR(125) NULL, Updated TIMESTAMP NULL, Deleted TIMESTAMP NULL)"
				});
				updater.createTableIfMissing("DocumentVersion", {
					sqlServer: "CREATE TABLE DocumentVersion (DocumentVersionId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, DocumentRef INT NOT NULL, VersionNumber INT NOT NULL, StoredName VARCHAR(80) NOT NULL, FileSize BIGINT NOT NULL, FileHash VARCHAR(64) NULL, Note NVARCHAR(255) NULL, Created DATETIME NULL, CreatedBy NVARCHAR(125) NULL)",
					mySql: "CREATE TABLE DocumentVersion (DocumentVersionId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, DocumentRef INT NOT NULL, VersionNumber INT NOT NULL, StoredName VARCHAR(80) NOT NULL, FileSize BIGINT NOT NULL, FileHash VARCHAR(64) NULL, Note VARCHAR(255) NULL, Created DATETIME NULL, CreatedBy VARCHAR(125) NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE DocumentVersion (DocumentVersionId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, DocumentRef INT NOT NULL, VersionNumber INT NOT NULL, StoredName VARCHAR(80) NOT NULL, FileSize BIGINT NOT NULL, FileHash VARCHAR(64) NULL, Note VARCHAR(255) NULL, Created TIMESTAMP NULL, CreatedBy VARCHAR(125) NULL)"
				});
				// The log keeps the names as they were, so a row still says what it was about after a file, a version or a member is gone.
				updater.createTableIfMissing("DocumentDownload", {
					sqlServer: "CREATE TABLE DocumentDownload (DocumentDownloadId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, DocumentRef INT NOT NULL, VersionNumber INT NOT NULL, FileTitle NVARCHAR(200) NOT NULL, FolderPath NVARCHAR(500) NULL, Outcome VARCHAR(10) NOT NULL, PersonKind VARCHAR(10) NOT NULL, PersonRef INT NULL, PersonName NVARCHAR(125) NULL, PersonEmail NVARCHAR(255) NULL, IpAddress VARCHAR(120) NULL, Created DATETIME NOT NULL)",
					mySql: "CREATE TABLE DocumentDownload (DocumentDownloadId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, DocumentRef INT NOT NULL, VersionNumber INT NOT NULL, FileTitle VARCHAR(200) NOT NULL, FolderPath VARCHAR(500) NULL, Outcome VARCHAR(10) NOT NULL, PersonKind VARCHAR(10) NOT NULL, PersonRef INT NULL, PersonName VARCHAR(125) NULL, PersonEmail VARCHAR(255) NULL, IpAddress VARCHAR(120) NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE DocumentDownload (DocumentDownloadId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, DocumentRef INT NOT NULL, VersionNumber INT NOT NULL, FileTitle VARCHAR(200) NOT NULL, FolderPath VARCHAR(500) NULL, Outcome VARCHAR(10) NOT NULL, PersonKind VARCHAR(10) NOT NULL, PersonRef INT NULL, PersonName VARCHAR(125) NULL, PersonEmail VARCHAR(255) NULL, IpAddress VARCHAR(120) NULL, Created TIMESTAMP NOT NULL)"
				});
				try {
					updater.ensureIndexes([
						{ name: "IX_Document_Folder", table: "Document", columns: [ { name: "BlogRef" }, { name: "FolderRef" } ] },
						{ name: "IX_DocumentVersion_Document", table: "DocumentVersion", columns: [ { name: "DocumentRef" } ] },
						{ name: "IX_DocumentDownload_Document", table: "DocumentDownload", columns: [ { name: "BlogRef" }, { name: "DocumentRef" } ] }
					]);
				} catch (any indexError) {
					cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Documents: an index wasn't made: #indexError.message#");
				}
				application.documentTablesReady = true;
			}
		}
	}

	public string function getFileFolder() output="false" hint="The private folder for the files, ending in a slash: galaxieDocuments/<blog id>/ beside the website's root folder when it can be made there, otherwise tools/data/documents inside the blog. Both are closed to the web. Empty when neither can be made." {
		var webRoot = expandPath("/");
		var blogRoot = getDirectoryFromPath(expandPath(application.baseUrl & "/index.cfm"));
		var folder = "";
		if (structKeyExists(variables, "fileFolder") and directoryExists(variables.fileFolder)) {
			return variables.fileFolder;
		}
		// Without its last slash, so the folder above it can be found.
		while (len(webRoot) gt 3 and listFind('\,/', right(webRoot, 1))) {
			webRoot = left(webRoot, len(webRoot) - 1);
		}
		// Tomcat on its own (Lucee's installer, for one) gives every folder in webapps an address, so beside the website isn't private there: one folder up is.
		if (listLast(getDirectoryFromPath(webRoot), "\/") eq "webapps") {
			webRoot = left(getDirectoryFromPath(webRoot), len(getDirectoryFromPath(webRoot)) - 1);
		}
		for (folder in [ getDirectoryFromPath(webRoot) & "galaxieDocuments/" & application.BlogDbObj.getBlogId() & "/", blogRoot & "tools/data/documents/" ]) {
			try {
				if (not directoryExists(folder & "parts")) {
					createObject("java", "java.io.File").init(folder & "parts").mkdirs();
				}
				if (directoryExists(folder & "parts")) {
					closeToWeb(folder);
					variables.fileFolder = folder;
					return folder;
				}
			} catch (any folderError) {}
		}
		return "";
	}

	private void function closeToWeb(required string folder) output="false" hint="An Apache and an IIS deny-all file, as Shop.cfc does. Also finds out whether the folder can be written to." {
		if (not fileExists(arguments.folder & ".htaccess")) {
			fileWrite(arguments.folder & ".htaccess", "Require all denied" & chr(10) & "Deny from all");
		}
		if (not fileExists(arguments.folder & "web.config")) {
			fileWrite(arguments.folder & "web.config", '<?xml version="1.0" encoding="UTF-8"?><configuration><system.webServer><authorization><deny users="*" /></authorization></system.webServer></configuration>');
		}
	}

	public numeric function maxMb() output="false" hint="The largest file that can be uploaded, in MB (Documents, Settings). 100 unless it was changed." {
		var saved = application.events.getSetting(0, "documentsMaxMb", "100");
		return isNumeric(saved) and saved gte 1 ? min(2000, int(saved)) : 100;
	}

	public struct function saveSettings(required string maxMb) output="false" {
		if (not reFind("^[0-9]{1,4}$", trim(arguments.maxMb)) or val(arguments.maxMb) lt 1 or val(arguments.maxMb) gt 2000) {
			return no("The largest file should be a whole number from 1 to 2000 MB.");
		}
		application.events.setSetting(0, "documentsMaxMb", toString(int(val(arguments.maxMb))));
		return { "success": true, "message": "Saved. Files up to " & int(val(arguments.maxMb)) & " MB can be uploaded." };
	}

	public string function kindList() output="false" hint="The extensions that can be uploaded, as a list." {
		return lCase(listSort(structKeyList(variables.kinds), "textnocase"));
	}

	public struct function serverLimit() output="false" hint="What this server takes in one request: { engine, engineMb, iisMb, partSize }. 0 where it can't be read. partSize (bytes) is 4 MB, or less on a server that takes less." {
		var result = { "engine": application.serverProduct eq "Lucee" ? "Lucee" : "ColdFusion", "engineMb": 0, "iisMb": 0, "partSize": whole(variables.partSize) };
		var config = "";
		var found = "";
		var least = 0;
		try {
			if (application.serverProduct neq "Lucee") {
				result["engineMb"] = int(val(createObject("java", "coldfusion.server.ServiceFactory").getRuntimeService().getPostSizeLimit()));
			}
		} catch (any engineError) {}
		try {
			// IIS takes 30 MB (30,000,000 bytes) unless a web.config says something else; the blog's own wins over the website's.
			if (findNoCase("IIS", cgi.server_software)) {
				result["iisMb"] = 28;
				for (config in [ expandPath("/web.config"), expandPath(application.baseUrl & "/web.config") ]) {
					if (fileExists(config)) {
						found = reFindNoCase('maxAllowedContentLength\s*=\s*"([0-9]+)"', fileRead(config), 1, true);
						if (arrayLen(found.pos) gt 1 and found.pos[1]) {
							result["iisMb"] = int(val(mid(fileRead(config), found.pos[2], found.len[2])) / 1048576);
						}
					}
				}
			}
		} catch (any configError) {}
		for (least in [ result.engineMb, result.iisMb ]) {
			if (least gt 0 and least lte 4) {
				result["partSize"] = min(result.partSize, int(least * 1048576 * .8));
			}
		}
		return result;
	}

	// ********************************************************************************************
	//	Who is asking
	// ********************************************************************************************

	public boolean function isAdmin() output="false" hint="Signed in to the administration: opens every document (owner, 2026-12-17)." {
		return structKeyExists(session, "loggedIn") and isBoolean(session.loggedIn) and session.loggedIn;
	}

	public boolean function canManage() output="false" {
		return isAdmin() and application.blog.users.sessionMay("ManageDocuments");
	}

	public boolean function siteIsClosed() output="false" hint="Intranet mode (Application.cfc intranetGate) and nobody is signed in: then not even open documents are for this visitor. The gate lets /api/ through, so the list asks here." {
		if (isAdmin()) {
			return false;
		}
		try {
			if (application.signIn.getSetting("windowsIntranet", "") neq "1"
				or not createObject("component", application.modelsComponentPath & ".WindowsSignIn").init(application.signIn).isIntranet()) {
				return false;
			}
		} catch (any settingError) {
			return false;
		}
		return structIsEmpty(application.members.getCurrentMember());
	}

	private struct function person() output="false" hint="{ kind (admin, member, visitor), id, name, email } for the log." {
		var member = {};
		if (isAdmin()) {
			return { "kind": "admin", "id": whole(session.userId ?: 0), "name": who(), "email": session.userName ?: "" };
		}
		member = application.members.getCurrentMember();
		if (not structIsEmpty(member)) {
			return { "kind": "member", "id": member.memberId, "name": member.name, "email": member.email };
		}
		return { "kind": "visitor", "id": 0, "name": "", "email": "" };
	}

	private string function who() output="false" hint="The signed-in admin user's name, for Created by." {
		var full = session.fullName ?: "";
		return left(len(full) ? full : (session.userName ?: ""), 125);
	}

	private string function ipAddress() output="false" hint="The address the request really came from. One that a proxy or the visitor claims in X-Forwarded-For is added in brackets, since anyone can send that." {
		var headers = getHTTPRequestData(false).headers;
		var claimed = structKeyExists(headers, "X-Forwarded-For") ? trim(reReplace(toString(headers["X-Forwarded-For"]), "[^0-9A-Fa-f:., ]", "", "all")) : "";
		return left(cgi.remote_addr & (len(claimed) and claimed neq cgi.remote_addr ? " (forwarded for " & left(claimed, 60) & ")" : ""), 120);
	}

	// ********************************************************************************************
	//	Who can open what
	// ********************************************************************************************

	private struct function folders() output="false" hint="Every folder by id: { id, parent, name, access }. Read once per request; changed() forgets it." {
		var rows = "";
		var all = {};
		if (not structKeyExists(request, "galaxieDocumentFolders")) {
			ensureTables();
			rows = queryExecute("SELECT DocumentFolderId, ParentRef, FolderName, ReadAccess FROM DocumentFolder WHERE BlogRef = :blogId", { blogId: blogParam() });
			cfloop(query="rows") {
				all[rows.DocumentFolderId] = { "id": whole(rows.DocumentFolderId), "parent": whole(rows.ParentRef), "name": text(rows.FolderName), "access": trim(text(rows.ReadAccess)) };
			}
			request.galaxieDocumentFolders = all;
		}
		return request.galaxieDocumentFolders;
	}

	private void function changed() output="false" {
		structDelete(request, "galaxieDocumentFolders");
		structDelete(request, "galaxieDocumentCanOpen");
	}

	private array function chain(required numeric folderId) output="false" hint="The folder and the ones it is in, from the top. Empty when one of them is missing, which opens it to nobody but admins." {
		var all = folders();
		var line = [];
		var id = arguments.folderId;
		while (id gt 0) {
			if (not structKeyExists(all, id) or arrayLen(line) gt 40) {
				return [];
			}
			arrayPrepend(line, all[id]);
			id = all[id].parent;
		}
		return line;
	}

	private boolean function passes(required string access) output="false" hint="One setting. Empty passes: everyone for a top folder, the same as its folder below that. The rest is asked of Members.cfc canReadPost, which refuses what it doesn't know." {
		return not len(arguments.access) or application.members.canReadPost(arguments.access);
	}

	public boolean function canOpenFolder(required numeric folderId) output="false" {
		var line = "";
		var open = true;
		var one = "";
		if (isAdmin()) {
			return true;
		}
		if (siteIsClosed()) {
			return false;
		}
		if (not structKeyExists(request, "galaxieDocumentCanOpen")) {
			request.galaxieDocumentCanOpen = {};
		}
		if (not structKeyExists(request.galaxieDocumentCanOpen, arguments.folderId)) {
			line = chain(arguments.folderId);
			open = arrayLen(line) gt 0;
			for (one in line) {
				open = open and passes(one.access);
			}
			request.galaxieDocumentCanOpen[arguments.folderId] = open;
		}
		return request.galaxieDocumentCanOpen[arguments.folderId];
	}

	private boolean function canOpenRow(required struct doc) output="false" hint="Whether this visitor can open a document (what readDocument or docsWhere gave)." {
		return isAdmin() or (not len(arguments.doc.deleted) and canOpenFolder(arguments.doc.folder) and passes(arguments.doc.access));
	}

	private struct function cleanAccess(required string value) output="false" hint="{ ok, access, message }: the value to keep for what the Access panel sent. A group that isn't there any more is dropped; none left is refused, never widened." {
		var v = trim(arguments.value);
		var ids = "";
		if (not len(v) or v eq "members") {
			return { "ok": true, "access": v, "message": "" };
		}
		if (left(v, 7) eq "groups:") {
			ids = application.memberGroups.accessForGroups(application.memberGroups.groupIdsFromAccess(v));
			if (len(ids) gt 255) {
				return { "ok": false, "access": "", "message": "That's too many groups for one file or folder. Make one group for all of them." };
			}
			return len(ids) ? { "ok": true, "access": ids, "message": "" } : { "ok": false, "access": "", "message": "Pick at least one group." };
		}
		return { "ok": false, "access": "", "message": "Choose who can open it." };
	}

	private struct function groupNames() output="false" hint="{ group id: name }" {
		var names = {};
		var g = "";
		if (not structKeyExists(request, "galaxieDocumentGroupNames")) {
			for (g in application.memberGroups.getGroups()) {
				names[g.groupId] = g.name;
			}
			request.galaxieDocumentGroupNames = names;
		}
		return request.galaxieDocumentGroupNames;
	}

	private string function inWords(required string access, required boolean top hint="A top folder: empty is everyone.") output="false" {
		var names = groupNames();
		var list = [];
		var id = "";
		if (not len(arguments.access)) {
			return arguments.top ? "Everyone" : "";
		}
		if (arguments.access eq "members") {
			return "Signed-in members";
		}
		if (left(arguments.access, 7) eq "groups:") {
			for (id in listToArray(application.memberGroups.groupIdsFromAccess(arguments.access))) {
				arrayAppend(list, structKeyExists(names, id) ? names[id] : "a group that was deleted");
			}
			return arrayLen(list) ? arrayToList(list, " or ") : "Admin users only";
		}
		return "Admin users only";
	}

	public string function whoCanOpen(required numeric folderId, string access="") output="false" hint="Who can open a folder, or a file in it with this access of its own, in words: Everyone, Signed-in members, or the groups. More than one limit on the way: all of them, joined with 'and also'." {
		var line = duplicate(chain(arguments.folderId));
		var parts = [];
		var strict = [];
		var one = "";
		var words = "";
		if (not arrayLen(line)) {
			return "Admin users only";
		}
		arrayAppend(line, { "access": trim(arguments.access), "parent": 1 });
		for (one in line) {
			words = inWords(one.access, one.parent eq 0);
			if (len(words) and not arrayFind(parts, words)) {
				arrayAppend(parts, words);
				if (words neq "Everyone" and words neq "Signed-in members") {
					arrayAppend(strict, words);
				}
			}
		}
		// Everyone says nothing once there is a limit; members says nothing once there are groups.
		if (arrayLen(strict)) {
			return arrayToList(strict, ", and also ");
		}
		return arrayFind(parts, "Signed-in members") ? "Signed-in members" : "Everyone";
	}

	// ********************************************************************************************
	//	Lists
	// ********************************************************************************************

	private array function docsWhere(string where="", struct params={}) output="false" {
		var list = [];
		var rows = "";
		var all = duplicate(arguments.params);
		ensureTables();
		all.blogId = blogParam();
		rows = queryExecute("SELECT d.DocumentId, d.FolderRef, d.FileTitle, d.Description, d.ReadAccess, d.Updated, d.Deleted, v.DocumentVersionId, v.VersionNumber, v.StoredName, v.FileSize, v.CreatedBy AS VersionBy FROM Document d JOIN DocumentVersion v ON v.DocumentVersionId = d.VersionRef WHERE d.BlogRef = :blogId "
			& arguments.where & " ORDER BY d.FileTitle, d.DocumentId", all);
		cfloop(query="rows") {
			arrayAppend(list, {
				"id": whole(rows.DocumentId), "folder": whole(rows.FolderRef), "name": text(rows.FileTitle), "description": text(rows.Description), "access": trim(text(rows.ReadAccess)),
				"ext": lCase(listLast(text(rows.FileTitle), ".")), "size": whole(rows.FileSize), "version": whole(rows.VersionNumber), "versionId": whole(rows.DocumentVersionId),
				"updated": stamp(rows.Updated), "by": text(rows.VersionBy), "deleted": stamp(rows.Deleted), "stored": text(rows.StoredName)
			});
		}
		return list;
	}

	public struct function readDocument(required numeric documentId) output="false" hint="One document, or an empty struct. Deleted ones too (see deleted)." {
		var rows = docsWhere("AND d.DocumentId = :id", { id: num(arguments.documentId) });
		return arrayLen(rows) ? rows[1] : {};
	}

	private struct function forManager(required struct doc) output="false" {
		var d = duplicate(arguments.doc);
		structDelete(d, "stored");
		d["who"] = whoCanOpen(d.folder, d.access);
		d["path"] = pathText(d.folder);
		return d;
	}

	private array function pathOf(required numeric folderId) output="false" {
		var list = [];
		var f = "";
		for (f in chain(arguments.folderId)) {
			arrayAppend(list, { "id": f.id, "name": f.name });
		}
		return list;
	}

	private string function pathText(required numeric folderId) output="false" {
		var names = [];
		var f = "";
		for (f in chain(arguments.folderId)) {
			arrayAppend(names, f.name);
		}
		return arrayToList(names, " / ");
	}

	private array function subfolders(required numeric folderId) output="false" {
		var list = [];
		var all = folders();
		var id = "";
		for (id in all) {
			if (all[id].parent eq arguments.folderId) {
				arrayAppend(list, all[id]);
			}
		}
		arraySort(list, function (a, b) { return compareNoCase(a.name, b.name); });
		return list;
	}

	public struct function listFolder(required numeric folderId) output="false" hint="What the Documents window shows of a folder (0: the top)." {
		var result = { "success": true, "folder": whole(arguments.folderId), "path": pathOf(arguments.folderId), "folders": [], "documents": [], "who": "", "access": "" };
		var f = "";
		var d = "";
		if (arguments.folderId gt 0 and not arrayLen(result.path)) {
			return no("That folder isn't there any more.");
		}
		for (f in subfolders(arguments.folderId)) {
			arrayAppend(result.folders, { "id": f.id, "name": f.name, "access": f.access, "who": whoCanOpen(f.id), "parent": f.parent, "hasFolders": arrayLen(subfolders(f.id)) gt 0 });
		}
		if (arguments.folderId gt 0) {
			result["who"] = whoCanOpen(arguments.folderId);
			result["access"] = folders()[arguments.folderId].access;
			for (d in docsWhere("AND d.FolderRef = :folder AND d.Deleted IS NULL", { folder: num(arguments.folderId) })) {
				arrayAppend(result.documents, forManager(d));
			}
		}
		return result;
	}

	public struct function searchAll(required string words) output="false" hint="The Documents window's search: every folder, by name and description." {
		var list = [];
		var d = "";
		for (d in withWords(arguments.words)) {
			arrayAppend(list, forManager(d));
		}
		return { "success": true, "documents": list };
	}

	private array function withWords(required string words) output="false" hint="The documents whose name or description has every word. Not yet checked for who is asking." {
		var where = "AND d.Deleted IS NULL";
		var params = {};
		var word = "";
		var n = 0;
		for (word in listToArray(left(trim(reReplace(arguments.words, "[[:cntrl:]]", " ", "all")), 200), " ")) {
			n++;
			if (n gt 8) { break; }
			params["w" & n] = txt("%" & reReplace(lCase(word), "([%_\[!])", "!\1", "all") & "%");
			where = where & " AND (LOWER(d.FileTitle) LIKE :w" & n & " ESCAPE '!' OR LOWER(d.Description) LIKE :w" & n & " ESCAPE '!')";
		}
		return n ? docsWhere(where, params) : [];
	}

	public struct function readerList(numeric folderId="0" hint="0: everything.", string words="") output="false" hint="What this visitor may open, in a folder and the ones in it: { success, title, groups: [{ id, path, documents: [{ id, name, description, ext, size, updated }] }] }. Nothing else is named or counted." {
		var result = { "success": true, "title": "", "groups": [] };
		var byFolder = {};
		var line = [];
		var f = "";
		var d = "";
		var id = "";
		var inside = false;
		var docs = [];
		if (siteIsClosed() or (arguments.folderId gt 0 and (not arrayLen(chain(arguments.folderId)) or not canOpenFolder(arguments.folderId)))) {
			return result;
		}
		docs = len(trim(arguments.words)) ? withWords(arguments.words) : docsWhere("AND d.Deleted IS NULL");
		for (d in docs) {
			line = chain(d.folder);
			if (not arrayLen(line) or not canOpenRow(d)) {
				continue;
			}
			inside = arguments.folderId eq 0;
			for (f in line) {
				inside = inside or f.id eq arguments.folderId;
			}
			if (not inside) {
				continue;
			}
			if (not structKeyExists(byFolder, d.folder)) {
				byFolder[d.folder] = { "id": d.folder, "path": pathText(d.folder), "documents": [] };
			}
			arrayAppend(byFolder[d.folder].documents, { "id": d.id, "name": d.name, "description": d.description, "ext": d.ext, "size": d.size, "updated": d.updated });
		}
		for (id in byFolder) {
			arrayAppend(result.groups, byFolder[id]);
		}
		arraySort(result.groups, function (a, b) { return compareNoCase(a.path, b.path); });
		if (arguments.folderId gt 0) {
			result["title"] = folders()[arguments.folderId].name;
		}
		return result;
	}

	public array function folderChoices() output="false" hint="Every folder for a dropdown: [{ id, path, who }], by path." {
		var list = [];
		var all = folders();
		var id = "";
		for (id in all) {
			if (arrayLen(chain(id))) {
				arrayAppend(list, { "id": all[id].id, "path": pathText(id), "who": whoCanOpen(id) });
			}
		}
		arraySort(list, function (a, b) { return compareNoCase(a.path, b.path); });
		return list;
	}

	// ********************************************************************************************
	//	Folders
	// ********************************************************************************************

	private string function cleanName(required string name, required numeric most) output="false" hint="A name without path parts, control characters or the characters Windows refuses in a file name." {
		var n = trim(reReplace(reReplace(arguments.name, '[[:cntrl:]]', " ", "all"), '[\\/:*?"<>|]', "-", "all"));
		n = trim(reReplace(n, "^\.+|[. ]+$", "", "all"));
		return left(n, arguments.most);
	}

	private numeric function folderNamed(required numeric parentId, required string name) output="false" hint="The id of the folder with this name in a folder, or 0." {
		var f = "";
		for (f in subfolders(arguments.parentId)) {
			if (compareNoCase(f.name, arguments.name) eq 0) {
				return f.id;
			}
		}
		return 0;
	}

	public struct function saveFolder(required numeric folderId hint="0: a new one.", required numeric parentId, required string name, string access="") output="false" hint="Makes a folder, or renames one (its access has its own call)." {
		var n = cleanName(arguments.name, 150);
		var there = 0;
		var checked = {};
		var parent = arguments.parentId;
		if (not len(n)) {
			return no("Give the folder a name.");
		}
		if (arguments.folderId gt 0) {
			if (not structKeyExists(folders(), arguments.folderId)) {
				return no("That folder isn't there any more.");
			}
			parent = folders()[arguments.folderId].parent;
		} else if (parent gt 0 and not arrayLen(chain(parent))) {
			return no("The folder to put it in isn't there any more.");
		}
		there = folderNamed(parent, n);
		if (there and there neq arguments.folderId) {
			return no("There is already a folder called " & n & " here.");
		}
		if (arguments.folderId gt 0) {
			queryExecute("UPDATE DocumentFolder SET FolderName = :name WHERE DocumentFolderId = :id AND BlogRef = :blogId", { name: txt(n), id: num(arguments.folderId), blogId: blogParam() });
			changed();
			return { "success": true, "id": arguments.folderId, "message": "Renamed." };
		}
		checked = cleanAccess(arguments.access);
		if (not checked.ok) {
			return no(checked.message);
		}
		if (arrayLen(chain(parent)) gte 20) {
			return no("Folders can't go deeper than this.");
		}
		queryExecute("INSERT INTO DocumentFolder (BlogRef, ParentRef, FolderName, ReadAccess, Created, CreatedBy) VALUES (:blogId, :parent, :name, :access, :now, :by)",
			{ blogId: blogParam(), parent: num(parent), name: txt(n), access: txt(checked.access), now: stampParam(), by: txt(who()) });
		changed();
		there = folderNamed(parent, n);
		return { "success": true, "id": there, "message": "Folder made. Who can open it: " & whoCanOpen(there) & "." };
	}

	public struct function removeFolder(required numeric folderId) output="false" hint="Only an empty folder, as in the File Manager." {
		if (not structKeyExists(folders(), arguments.folderId)) {
			return no("That folder isn't there any more.");
		}
		if (arrayLen(subfolders(arguments.folderId)) or arrayLen(docsWhere("AND d.FolderRef = :folder AND d.Deleted IS NULL", { folder: num(arguments.folderId) }))) {
			return no("Only an empty folder can be deleted. Move or delete what is in it first.");
		}
		queryExecute("DELETE FROM DocumentFolder WHERE DocumentFolderId = :id AND BlogRef = :blogId", { id: num(arguments.folderId), blogId: blogParam() });
		changed();
		return { "success": true, "message": "Deleted." };
	}

	public struct function setAccess(required string kind hint="folder or document", required numeric id, required string access) output="false" {
		var isFolder = arguments.kind eq "folder";
		var doc = isFolder ? {} : readDocument(arguments.id);
		var checked = {};
		if (isFolder ? not structKeyExists(folders(), arguments.id) : structIsEmpty(doc)) {
			return no("It isn't there any more.");
		}
		checked = cleanAccess(arguments.access);
		if (not checked.ok) {
			return no(checked.message);
		}
		if (isFolder) {
			queryExecute("UPDATE DocumentFolder SET ReadAccess = :access WHERE DocumentFolderId = :id AND BlogRef = :blogId", { access: txt(checked.access), id: num(arguments.id), blogId: blogParam() });
		} else {
			queryExecute("UPDATE Document SET ReadAccess = :access WHERE DocumentId = :id AND BlogRef = :blogId", { access: txt(checked.access), id: num(arguments.id), blogId: blogParam() });
		}
		changed();
		return { "success": true, "message": "Saved. Who can open it: " & (isFolder ? whoCanOpen(arguments.id) : whoCanOpen(doc.folder, checked.access)) & "." };
	}

	public struct function moveItem(required string kind, required numeric id, required numeric folderId, boolean sure="false") output="false" hint="Puts a file or a folder in another folder. When other people could open it there, it asks first: { success: false, ask: the question }." {
		var isFolder = arguments.kind eq "folder";
		var doc = isFolder ? {} : readDocument(arguments.id);
		var before = "";
		var after = "";
		var f = "";
		var name = "";
		if (isFolder ? not structKeyExists(folders(), arguments.id) : structIsEmpty(doc)) {
			return no("It isn't there any more.");
		}
		if (arguments.folderId gt 0 and not arrayLen(chain(arguments.folderId))) {
			return no("That folder isn't there any more.");
		}
		if (arguments.folderId lte 0 and not isFolder) {
			return no("Files go in a folder.");
		}
		if (isFolder) {
			name = folders()[arguments.id].name;
			if (folders()[arguments.id].parent eq arguments.folderId) {
				return { "success": true, "message": "" };
			}
			for (f in chain(arguments.folderId)) {
				if (f.id eq arguments.id) {
					return no("A folder can't go inside itself.");
				}
			}
			if (folderNamed(arguments.folderId, name)) {
				return no("There is already a folder called " & name & " there.");
			}
			before = whoCanOpen(arguments.id);
			// What it would be there: the new folder's limits and its own. At the top, empty means everyone.
			after = arguments.folderId gt 0 ? whoCanOpen(arguments.folderId, folders()[arguments.id].access) : inWords(folders()[arguments.id].access, true);
		} else {
			name = doc.name;
			if (doc.folder eq arguments.folderId) {
				return { "success": true, "message": "" };
			}
			if (documentNamed(arguments.folderId, name)) {
				return no("There is already a file called " & name & " there.");
			}
			before = whoCanOpen(doc.folder, doc.access);
			after = whoCanOpen(arguments.folderId, doc.access);
		}
		if (compare(before, after) neq 0 and not arguments.sure) {
			return { "success": false, "ask": true, "name": name, "before": before, "after": after, "message": "" };
		}
		if (isFolder) {
			queryExecute("UPDATE DocumentFolder SET ParentRef = :folder WHERE DocumentFolderId = :id AND BlogRef = :blogId", { folder: num(arguments.folderId), id: num(arguments.id), blogId: blogParam() });
		} else {
			queryExecute("UPDATE Document SET FolderRef = :folder WHERE DocumentId = :id AND BlogRef = :blogId", { folder: num(arguments.folderId), id: num(arguments.id), blogId: blogParam() });
		}
		changed();
		return { "success": true, "message": "Moved." };
	}

	// ********************************************************************************************
	//	Files
	// ********************************************************************************************

	private numeric function documentNamed(required numeric folderId, required string name) output="false" hint="The id of the file with this name in a folder (not a deleted one), or 0." {
		var d = "";
		for (d in docsWhere("AND d.FolderRef = :folder AND d.Deleted IS NULL", { folder: num(arguments.folderId) })) {
			if (compareNoCase(d.name, arguments.name) eq 0) {
				return d.id;
			}
		}
		return 0;
	}

	public struct function saveDocument(required numeric documentId, required string name, required string description) output="false" hint="The name and description. The kind of file (its extension) stays." {
		var doc = readDocument(arguments.documentId);
		var n = cleanName(arguments.name, 200);
		var there = 0;
		if (structIsEmpty(doc) or len(doc.deleted)) {
			return no("That file isn't there any more.");
		}
		if (not len(n)) {
			return no("Give the file a name.");
		}
		if (listLen(n, ".") lt 2 or lCase(listLast(n, ".")) neq doc.ext) {
			n = left(n, 200 - len(doc.ext) - 1) & "." & doc.ext;
		}
		there = documentNamed(doc.folder, n);
		if (there and there neq doc.id) {
			return no("There is already a file called " & n & " here.");
		}
		queryExecute("UPDATE Document SET FileTitle = :name, Description = :description WHERE DocumentId = :id AND BlogRef = :blogId",
			{ name: txt(n), description: txt(left(trim(arguments.description), 1000)), id: num(doc.id), blogId: blogParam() });
		return { "success": true, "message": "Saved." };
	}

	public struct function removeDocument(required numeric documentId) output="false" hint="Into Deleted files, where it stays for 30 days. Readers can't see or download it there." {
		var doc = readDocument(arguments.documentId);
		if (structIsEmpty(doc) or len(doc.deleted)) {
			return no("That file isn't there any more.");
		}
		queryExecute("UPDATE Document SET Deleted = :now WHERE DocumentId = :id AND BlogRef = :blogId", { now: stampParam(), id: num(doc.id), blogId: blogParam() });
		return { "success": true, "message": "Deleted. It stays in Deleted files for 30 days." };
	}

	public array function deletedDocuments() output="false" hint="Deleted files, newest first. Ones deleted more than 30 days ago go for good first." {
		var list = [];
		var d = "";
		for (d in docsWhere("AND d.Deleted IS NOT NULL")) {
			if (dateDiff("d", parseDateTime(replace(d.deleted, "T", " ")), now()) gte 30) {
				purge(d.id);
			} else {
				arrayAppend(list, forManager(d));
			}
		}
		arraySort(list, function (a, b) { return compare(b.deleted, a.deleted); });
		return list;
	}

	public struct function restoreDocument(required numeric documentId, numeric folderId="0" hint="Where to put it when its own folder is gone.") output="false" {
		var doc = readDocument(arguments.documentId);
		var target = 0;
		if (structIsEmpty(doc) or not len(doc.deleted)) {
			return no("That file isn't there any more.");
		}
		target = arrayLen(chain(doc.folder)) ? doc.folder : arguments.folderId;
		if (not arrayLen(chain(target))) {
			return no("Its folder is gone. Open the folder to put it in, then restore it.");
		}
		if (documentNamed(target, doc.name)) {
			return no("There is a file called " & doc.name & " in " & pathText(target) & " now. Rename or move that one first.");
		}
		queryExecute("UPDATE Document SET Deleted = NULL, FolderRef = :folder WHERE DocumentId = :id AND BlogRef = :blogId", { folder: num(target), id: num(doc.id), blogId: blogParam() });
		return { "success": true, "message": doc.name & " is back in " & pathText(target) & ". Who can open it: " & whoCanOpen(target, doc.access) & "." };
	}

	public struct function deleteForGood(required numeric documentId) output="false" {
		var doc = readDocument(arguments.documentId);
		if (structIsEmpty(doc) or not len(doc.deleted)) {
			return no("That file isn't there any more.");
		}
		purge(doc.id);
		return { "success": true, "message": doc.name & " and its versions are gone for good." };
	}

	private void function purge(required numeric documentId) output="false" hint="The file, its versions and their stored files. The download log keeps its rows." {
		var rows = queryExecute("SELECT DocumentVersionId, StoredName FROM DocumentVersion WHERE DocumentRef = :id AND BlogRef = :blogId", { id: num(arguments.documentId), blogId: blogParam() });
		queryExecute("DELETE FROM Document WHERE DocumentId = :id AND BlogRef = :blogId", { id: num(arguments.documentId), blogId: blogParam() });
		queryExecute("DELETE FROM DocumentVersion WHERE DocumentRef = :id AND BlogRef = :blogId", { id: num(arguments.documentId), blogId: blogParam() });
		cfloop(query="rows") {
			deleteStored(text(rows.StoredName));
		}
	}

	private void function deleteStored(required string storedName) output="false" hint="A stored file that no version uses any more." {
		if (not reFind("^[a-f0-9]{64}\.bin$", arguments.storedName)
			or queryExecute("SELECT DocumentVersionId FROM DocumentVersion WHERE StoredName = :stored", { stored: txt(arguments.storedName) }).recordCount) {
			return;
		}
		dropFile(getFileFolder() & arguments.storedName);
	}

	// ********************************************************************************************
	//	Uploads, in parts
	// ********************************************************************************************

	public struct function startUpload(required string folderId, required string name, required string size) output="false" hint="{ success, upload (its id), partSize, replaces (the version it will be, when the name is there already) }" {
		var n = cleanName(listLast(replace(arguments.name, "\", "/", "all"), "/"), 200);
		var ext = listLen(n, ".") gt 1 ? lCase(listLast(n, ".")) : "";
		var id = "";
		var there = 0;
		var old = "";
		if (not arrayLen(chain(val(arguments.folderId)))) {
			return no("Open or make a folder first. Files go in a folder, which says who can open them.");
		}
		if (not structKeyExists(variables.kinds, ext)) {
			return no(n & ": this kind of file can't be added. These can: " & replace(kindList(), ",", ", ", "all") & ". Put anything else in a zip.");
		}
		if (not reFind("^[0-9]{1,12}$", arguments.size) or arguments.size eq 0) {
			return no(n & " is empty.");
		}
		if (arguments.size gt maxMb() * 1048576) {
			return no(n & " is larger than " & maxMb() & " MB, the most one file can be here (Settings).");
		}
		if (not len(getFileFolder())) {
			return no("The private folder for documents couldn't be made. The server needs to be able to write beside the website's folder, or in tools/data.");
		}
		if (not structKeyExists(session, "galaxieDocumentUploads")) {
			session.galaxieDocumentUploads = {};
		}
		// Parts of uploads that never finished.
		old = directoryList(getFileFolder() & "parts", false, "query", "*.part");
		cfloop(query="old") {
			if (dateDiff("h", old.dateLastModified, now()) gt 24) {
				dropFile(getFileFolder() & "parts/" & old.name);
			}
		}
		id = newId();
		session.galaxieDocumentUploads[id] = { "folder": val(arguments.folderId), "name": n, "ext": ext, "size": val(arguments.size), "got": 0, "part": 0 };
		there = documentNamed(val(arguments.folderId), n);
		return { "success": true, "upload": id, "partSize": whole(serverLimit().partSize), "replaces": whole(there ? readDocument(there).version + 1 : 0), "message": "" };
	}

	public struct function addPart(required string upload, required string number, required string tempPath) output="false" hint="Adds the next part to an upload. tempPath is deleted." {
		var job = jobOf(arguments.upload);
		var bytes = "";
		var out = "";
		var problem = "";
		if (structIsEmpty(job)) {
			dropFile(arguments.tempPath);
			return no("That upload isn't there any more. Try it again.");
		}
		lock name="galaxieDocumentPart_#arguments.upload#" type="exclusive" timeout="60" {
			if (val(arguments.number) neq job.part + 1) {
				problem = "A part of the file arrived out of order. Try it again.";
			} else {
				bytes = fileReadBinary(arguments.tempPath);
				if (job.got + arrayLen(bytes) gt job.size) {
					problem = "More arrived than the file's size. Try it again.";
				} else {
					out = createObject("java", "java.io.FileOutputStream").init(partFile(arguments.upload), javaCast("boolean", true));
					try {
						out.write(bytes);
					} finally {
						out.close();
					}
					job.got = job.got + arrayLen(bytes);
					job.part = job.part + 1;
				}
			}
		}
		dropFile(arguments.tempPath);
		if (len(problem)) {
			cancelUpload(arguments.upload);
			return no(problem);
		}
		return { "success": true, "got": whole(job.got), "message": "" };
	}

	public struct function finishUpload(required string upload, boolean unzip="false") output="false" hint="Checks the whole file and puts it in its folder, or unzips it there." {
		var job = jobOf(arguments.upload);
		var path = "";
		var result = {};
		if (structIsEmpty(job)) {
			return no("That upload isn't there any more. Try it again.");
		}
		path = partFile(arguments.upload);
		structDelete(session.galaxieDocumentUploads, arguments.upload);
		if (job.got neq job.size or not fileExists(path) or getFileInfo(path).size neq job.size) {
			dropFile(path);
			return no(job.name & " didn't arrive whole. Try it again.");
		}
		if (arguments.unzip and job.ext eq "zip") {
			try {
				result = unzipInto(path, job.folder);
			} finally {
				dropFile(path);
			}
			return result;
		}
		return place(path, job.folder, job.name);
	}

	public void function cancelUpload(required string upload) output="false" {
		if (not structIsEmpty(jobOf(arguments.upload))) {
			structDelete(session.galaxieDocumentUploads, arguments.upload);
			dropFile(partFile(arguments.upload));
		}
	}

	private struct function jobOf(required string upload) output="false" hint="The upload with this id, which only the session that started it has." {
		if (reFind("^[a-f0-9]{64}$", arguments.upload) and structKeyExists(session, "galaxieDocumentUploads") and structKeyExists(session.galaxieDocumentUploads, arguments.upload)) {
			return session.galaxieDocumentUploads[arguments.upload];
		}
		return {};
	}

	private string function partFile(required string upload) output="false" {
		return getFileFolder() & "parts/" & arguments.upload & ".part";
	}

	private void function dropFile(required string path) output="false" hint="Deletes a file if it is there. Never throws." {
		try {
			if (fileExists(arguments.path)) { fileDelete(arguments.path); }
		} catch (any dropError) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Documents: a file couldn't be deleted: #dropError.message#");
		}
	}

	private string function contentProblem(required string path, required string ext) output="false" hint="Why the file's first bytes don't fit its extension, or empty." {
		var stream = createObject("java", "java.io.FileInputStream").init(arguments.path);
		var start = "";
		var ok = true;
		try {
			start = lCase(binaryEncode(stream.readNBytes(javaCast("int", 1024)), "hex"));
		} finally {
			stream.close();
		}
		switch (variables.kinds[arguments.ext]) {
			case "pdf": ok = find("255044462d", start) gt 0; break;
			case "zip": ok = listFind("504b0304,504b0506,504b0708", left(start, 8)) gt 0; break;
			case "ole": ok = left(start, 16) eq "d0cf11e0a1b11ae1"; break;
			case "rtf": ok = left(start, 10) eq "7b5c727466"; break;
			case "jpg": ok = left(start, 6) eq "ffd8ff"; break;
			case "png": ok = left(start, 16) eq "89504e470d0a1a0a"; break;
			case "gif": ok = left(start, 8) eq "47494638"; break;
			case "webp": ok = left(start, 8) eq "52494646" and mid(start, 17, 8) eq "57454250"; break;
			// A program renamed to .txt: Windows (MZ and a zero soon after), Linux (ELF).
			case "text": ok = left(start, 8) neq "7f454c46" and not (left(start, 4) eq "4d5a" and find("0000", start)); break;
		}
		return ok ? "" : "what's in it isn't a ." & arguments.ext & " file";
	}

	private struct function place(required string path, required numeric folderId, required string name, string note="") output="false" hint="Checks a file that arrived and makes it a document, or a new version of the one with its name. The file is moved or deleted." {
		var problem = contentProblem(arguments.path, lCase(listLast(arguments.name, ".")));
		var stored = newId() & ".bin";
		var size = getFileInfo(arguments.path).size;
		var digest = "";
		var id = 0;
		var isNew = false;
		var number = 0;
		if (len(problem)) {
			dropFile(arguments.path);
			return no(arguments.name & " wasn't added: " & problem & ".");
		}
		digest = hashOf(arguments.path);
		fileMove(arguments.path, getFileFolder() & stored);
		try {
			lock name="galaxieDocumentPlace_#application.applicationName#_#arguments.folderId#" type="exclusive" timeout="30" {
				id = documentNamed(arguments.folderId, arguments.name);
				isNew = id eq 0;
				transaction {
					if (isNew) {
						queryExecute("INSERT INTO Document (BlogRef, FolderRef, FileTitle, Description, ReadAccess, VersionRef, Created, CreatedBy, Updated) VALUES (:blogId, :folder, :name, '', '', 0, :now, :by, :now)",
							{ blogId: blogParam(), folder: num(arguments.folderId), name: txt(arguments.name), now: stampParam(), by: txt(who()) });
						id = whole(queryExecute("SELECT MAX(DocumentId) AS NewId FROM Document WHERE BlogRef = :blogId AND FolderRef = :folder AND VersionRef = 0", { blogId: blogParam(), folder: num(arguments.folderId) }).NewId);
					}
					number = addVersionRow(id, stored, size, digest, arguments.note);
				}
			}
		} catch (any saveError) {
			dropFile(getFileFolder() & stored);
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Documents: #arguments.name# couldn't be saved: #saveError.message# #saveError.detail#");
			return no(arguments.name & " couldn't be saved. The error log says why.");
		}
		return { "success": true, "id": whole(id), "version": whole(number), "isNew": isNew, "message": isNew ? arguments.name & " added." : arguments.name & " is now version " & number & "." };
	}

	private numeric function addVersionRow(required numeric documentId, required string stored, required numeric size, required string digest, string note="") output="false" hint="A new newest version. Returns its number. Inside a transaction." {
		var number = 1 + val(queryExecute("SELECT MAX(VersionNumber) AS Latest FROM DocumentVersion WHERE DocumentRef = :id", { id: num(arguments.documentId) }).Latest);
		var versionId = 0;
		queryExecute("INSERT INTO DocumentVersion (BlogRef, DocumentRef, VersionNumber, StoredName, FileSize, FileHash, Note, Created, CreatedBy) VALUES (:blogId, :id, :number, :stored, :size, :digest, :note, :now, :by)",
			{ blogId: blogParam(), id: num(arguments.documentId), number: num(number), stored: txt(arguments.stored), size: { value: arguments.size, cfsqltype: "cf_sql_bigint" }, digest: txt(arguments.digest), note: txt(left(arguments.note, 255)), now: stampParam(), by: txt(who()) });
		versionId = val(queryExecute("SELECT DocumentVersionId FROM DocumentVersion WHERE DocumentRef = :id AND VersionNumber = :number", { id: num(arguments.documentId), number: num(number) }).DocumentVersionId);
		queryExecute("UPDATE Document SET VersionRef = :version, Updated = :now WHERE DocumentId = :id", { version: num(versionId), id: num(arguments.documentId), now: stampParam() });
		return number;
	}

	private string function hashOf(required string path) output="false" hint="SHA-256 of a file, read in pieces." {
		var digest = createObject("java", "java.security.MessageDigest").getInstance("SHA-256");
		var stream = createObject("java", "java.io.FileInputStream").init(arguments.path);
		var piece = "";
		try {
			while (true) {
				piece = stream.readNBytes(javaCast("int", 1048576));
				if (not arrayLen(piece)) { break; }
				digest.update(piece);
			}
		} finally {
			stream.close();
		}
		return lCase(binaryEncode(digest.digest(), "hex"));
	}

	private struct function unzipInto(required string path, required numeric folderId) output="false" hint="Every file in a zip that can be a document, in its folders (made when missing, open to the same people as the folder it goes in). At most 1,000 files, each up to the limit, and 20 times the limit together." {
		var zip = createObject("java", "java.util.zip.ZipInputStream").init(createObject("java", "java.io.FileInputStream").init(arguments.path));
		var entryName = "";
		var added = 0;
		var refused = [];
		var total = 0;
		var most = maxMb() * 1048576;
		var temp = "";
		var parts = [];
		var target = 0;
		var name = "";
		var part = "";
		var made = {};
		var there = 0;
		var wrote = 0;
		var i = 0;
		var seen = 0;
		setting requesttimeout="900";
		try {
			while (true) {
				local.entry = zip.getNextEntry();
				if (isNull(local.entry)) { break; }
				if (local.entry.isDirectory()) { continue; }
				entryName = replace(local.entry.getName(), "\", "/", "all");
				parts = listToArray(entryName, "/");
				if (not arrayLen(parts)) { continue; }
				name = cleanName(parts[arrayLen(parts)], 200);
				// What Macs and Windows add to a zip.
				if (parts[1] eq "__MACOSX" or left(parts[arrayLen(parts)], 1) eq "." or name eq "Thumbs.db") { continue; }
				seen++;
				if (seen gt 1000) {
					arrayAppend(refused, "the rest (a zip can have up to 1,000 files)");
					break;
				}
				if (arrayLen(parts) gt 15 or arrayFind(parts, "..") or listLen(name, ".") lt 2 or not structKeyExists(variables.kinds, lCase(listLast(name, ".")))) {
					arrayAppend(refused, entryName & " (not a kind that can be added)");
					continue;
				}
				// Out of the zip first, so a refused file leaves no empty folders. The size a zip claims can't be trusted: it is counted as it comes out.
				temp = getFileFolder() & "parts/" & newId() & ".part";
				wrote = copyLimited(zip, temp, min(most, most * 20 - total));
				if (wrote lte 0) {
					dropFile(temp);
					arrayAppend(refused, entryName & (wrote eq 0 ? " (empty)" : " (too large)"));
					if (total gte most * 19) { arrayAppend(refused, "the rest (too large together)"); break; }
					continue;
				}
				total = total + wrote;
				target = arguments.folderId;
				for (i = 1; i lt arrayLen(parts) and target gt 0; i++) {
					part = cleanName(parts[i], 150);
					there = len(part) ? folderNamed(target, part) : 0;
					if (len(part) and not there) {
						made = saveFolder(0, target, part, "");
						there = made.success ? made.id : 0;
					}
					target = there;
				}
				if (target lte 0) {
					dropFile(temp);
					arrayAppend(refused, entryName & " (its folder couldn't be made)");
					continue;
				}
				made = place(temp, target, name);
				if (made.success) { added++; } else { arrayAppend(refused, made.message); }
			}
		} catch (any zipError) {
			arrayAppend(refused, "the rest (the zip couldn't be read: " & zipError.message & ")");
		} finally {
			zip.close();
		}
		return { "success": added gt 0, "added": added, "refused": refused, "message": added & (added eq 1 ? " file" : " files") & " added from the zip." & (arrayLen(refused) ? " Not added: " & arrayToList(arraySlice(refused, 1, min(10, arrayLen(refused))), "; ") & (arrayLen(refused) gt 10 ? "; and " & (arrayLen(refused) - 10) & " more" : "") & "." : "") };
	}

	private numeric function copyLimited(required any source, required string target, required numeric most) output="false" hint="Writes what a stream still has to a file. Returns its size, or -1 when it is larger than most. Doesn't close the stream." {
		var out = createObject("java", "java.io.FileOutputStream").init(arguments.target);
		var size = 0;
		var piece = "";
		try {
			while (true) {
				piece = arguments.source.readNBytes(javaCast("int", 262144));
				if (not arrayLen(piece)) { break; }
				size = size + arrayLen(piece);
				if (size gt arguments.most) { size = -1; break; }
				out.write(piece);
			}
		} finally {
			out.close();
		}
		return size;
	}

	// ********************************************************************************************
	//	Versions
	// ********************************************************************************************

	public struct function details(required numeric documentId) output="false" hint="A file's versions (newest first) and how often it was downloaded, for the window." {
		var doc = readDocument(arguments.documentId);
		var result = { "success": true, "document": {}, "versions": [], "downloads": 0 };
		var rows = "";
		if (structIsEmpty(doc)) {
			return no("That file isn't there any more.");
		}
		result["document"] = forManager(doc);
		rows = queryExecute("SELECT DocumentVersionId, VersionNumber, FileSize, Note, Created, CreatedBy FROM DocumentVersion WHERE DocumentRef = :id AND BlogRef = :blogId ORDER BY VersionNumber DESC", { id: num(doc.id), blogId: blogParam() });
		cfloop(query="rows") {
			arrayAppend(result.versions, { "id": whole(rows.DocumentVersionId), "number": whole(rows.VersionNumber), "size": whole(rows.FileSize), "note": text(rows.Note), "created": stamp(rows.Created), "by": text(rows.CreatedBy), "newest": rows.DocumentVersionId eq doc.versionId });
		}
		result["downloads"] = whole(queryExecute("SELECT COUNT(*) AS Total FROM DocumentDownload WHERE DocumentRef = :id AND BlogRef = :blogId AND Outcome = 'sent'", { id: num(doc.id), blogId: blogParam() }).Total);
		return result;
	}

	private struct function readVersion(required numeric versionId) output="false" {
		var v = queryExecute("SELECT DocumentVersionId, DocumentRef, VersionNumber, StoredName, FileSize, FileHash FROM DocumentVersion WHERE DocumentVersionId = :id AND BlogRef = :blogId", { id: num(arguments.versionId), blogId: blogParam() });
		if (not v.recordCount) {
			return {};
		}
		return { "id": whole(v.DocumentVersionId), "document": whole(v.DocumentRef), "number": whole(v.VersionNumber), "stored": text(v.StoredName), "size": whole(v.FileSize), "digest": text(v.FileHash) };
	}

	public struct function restoreVersion(required numeric versionId) output="false" hint="Makes an older version the newest again, as a new version, so the history stays whole." {
		var v = readVersion(arguments.versionId);
		var doc = structIsEmpty(v) ? {} : readDocument(v.document);
		var number = 0;
		if (structIsEmpty(doc) or len(doc.deleted)) {
			return no("That version isn't there any more.");
		}
		if (doc.versionId eq v.id) {
			return no("That's the version readers get already.");
		}
		lock name="galaxieDocumentPlace_#application.applicationName#_#doc.folder#" type="exclusive" timeout="30" {
			transaction {
				number = addVersionRow(doc.id, v.stored, v.size, v.digest, "Version " & v.number & " again");
			}
		}
		return { "success": true, "message": "Version " & v.number & " is back, as version " & number & "." };
	}

	public struct function removeVersion(required numeric versionId) output="false" hint="An older version, for good. The one readers get can't go: upload or restore another first, or delete the file." {
		var v = readVersion(arguments.versionId);
		var doc = structIsEmpty(v) ? {} : readDocument(v.document);
		if (structIsEmpty(doc)) {
			return no("That version isn't there any more.");
		}
		if (doc.versionId eq v.id) {
			return no("Readers get this version. Upload a new one or restore an older one first, or delete the file.");
		}
		queryExecute("DELETE FROM DocumentVersion WHERE DocumentVersionId = :id AND BlogRef = :blogId", { id: num(v.id), blogId: blogParam() });
		deleteStored(v.stored);
		return { "success": true, "message": "Version " & v.number & " is gone." };
	}

	// ********************************************************************************************
	//	Downloads
	// ********************************************************************************************

	public struct function prepareDownload(required string documentId, string versionId="") output="false" hint="For documents/get.cfm: { status (200, 401 = not signed in, 404 = not there or not for them, 500), path, name, message }. The same answer for a file that isn't there and one that isn't for this person, so nothing tells them apart. Written in the log before it is sent." {
		var id = reFind("^[0-9]{1,9}$", arguments.documentId) ? val(arguments.documentId) : 0;
		var doc = id ? readDocument(id) : {};
		var v = {};
		var me = person();
		var notHere = { "status": me.kind eq "visitor" ? 401 : 404, "path": "", "name": "", "message": "This document isn't here, or it isn't shared with you." };
		if (structIsEmpty(doc) or siteIsClosed()) {
			return notHere;
		}
		if (not canOpenRow(doc)) {
			if (me.kind neq "visitor" and not len(doc.deleted)) {
				writeDownload(doc, doc.version, "refused", me);
			}
			return notHere;
		}
		// An older version or a deleted file: only for people who manage documents. Readers always get the newest.
		if ((len(arguments.versionId) or len(doc.deleted)) and not canManage()) {
			return notHere;
		}
		v = readVersion(reFind("^[0-9]{1,9}$", arguments.versionId) ? val(arguments.versionId) : doc.versionId);
		if (structIsEmpty(v) or v.document neq doc.id) {
			return notHere;
		}
		if (not reFind("^[a-f0-9]{64}\.bin$", v.stored) or not fileExists(getFileFolder() & v.stored)) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Documents: the stored file of #doc.name# (document #doc.id#, version #v.number#) is missing from the private folder.");
			return { "status": 500, "path": "", "name": "", "message": "The file is missing from the server. Please tell the site's administrator." };
		}
		if (not writeDownload(doc, v.number, "sent", me)) {
			return { "status": 500, "path": "", "name": "", "message": "The download couldn't be written down, so it wasn't sent. Please try again in a moment." };
		}
		return { "status": 200, "path": getFileFolder() & v.stored, "name": doc.name, "size": v.size, "message": "" };
	}

	private boolean function writeDownload(required struct doc, required numeric version, required string outcome, required struct me) output="false" hint="One row in the download log. False when it couldn't be written." {
		try {
			queryExecute("INSERT INTO DocumentDownload (BlogRef, DocumentRef, VersionNumber, FileTitle, FolderPath, Outcome, PersonKind, PersonRef, PersonName, PersonEmail, IpAddress, Created) VALUES (:blogId, :id, :version, :name, :path, :outcome, :kind, :person, :personName, :email, :ip, :now)",
				{ blogId: blogParam(), id: num(arguments.doc.id), version: num(arguments.version), name: txt(arguments.doc.name), path: txt(left(pathText(arguments.doc.folder), 500)), outcome: txt(arguments.outcome),
				  kind: txt(arguments.me.kind), person: num(arguments.me.id), personName: txt(left(arguments.me.name, 125)), email: txt(left(arguments.me.email, 255)), ip: txt(ipAddress()), now: stampParam() });
			return true;
		} catch (any logError) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Documents: a download couldn't be logged: #logError.message# #logError.detail#");
			return false;
		}
	}

	public array function readLog(numeric documentId="0" hint="0: every file.", numeric most="500" hint="0: all of them.") output="false" hint="The download log, newest first." {
		var list = [];
		var params = { blogId: blogParam() };
		var where = "";
		var rows = "";
		var options = {};
		ensureTables();
		if (arguments.documentId gt 0) {
			params.id = num(arguments.documentId);
			where = " AND DocumentRef = :id";
		}
		if (arguments.most gt 0) {
			options.maxrows = arguments.most;
		}
		rows = queryExecute("SELECT DocumentRef, VersionNumber, FileTitle, FolderPath, Outcome, PersonKind, PersonName, PersonEmail, IpAddress, Created FROM DocumentDownload WHERE BlogRef = :blogId" & where & " ORDER BY DocumentDownloadId DESC", params, options);
		cfloop(query="rows") {
			arrayAppend(list, { "document": whole(rows.DocumentRef), "version": whole(rows.VersionNumber), "name": text(rows.FileTitle), "path": text(rows.FolderPath), "outcome": text(rows.Outcome), "kind": text(rows.PersonKind), "person": text(rows.PersonName), "email": text(rows.PersonEmail), "ip": text(rows.IpAddress), "when": stamp(rows.Created) });
		}
		return list;
	}

	public string function logCsv(numeric documentId="0") output="false" hint="The whole log as a CSV file. A value that a spreadsheet would read as a formula gets an apostrophe in front." {
		var out = createObject("java", "java.lang.StringBuilder").init();
		var row = "";
		var cells = [];
		var cell = "";
		out.append("When,Result,Who,Email or user name,Signed in as,File,Version,Folder,IP address" & chr(13) & chr(10));
		for (row in readLog(arguments.documentId, 0)) {
			cells = [];
			for (cell in [ replace(row.when, "T", " "), row.outcome eq "sent" ? "Downloaded" : "Refused", row.person, row.email, row.kind eq "admin" ? "Admin user" : (row.kind eq "member" ? "Member" : "Not signed in"), row.name, toString(row.version), row.path, row.ip ]) {
				arrayAppend(cells, '"' & replace((reFind("^[=+\-@\t]", cell) ? "'" : "") & cell, '"', '""', "all") & '"');
			}
			out.append(arrayToList(cells) & chr(13) & chr(10));
		}
		return out.toString();
	}

	// ********************************************************************************************
	//	The Access panel's groups
	// ********************************************************************************************

	public struct function accessChoices() output="false" hint="The member groups to choose from, each with how people get in (its rules in words), and the Windows groups, Microsoft groups and app roles people have signed in with that no group uses yet." {
		var result = { "success": true, "membersOn": application.members.isEnabled(), "mayAddGroups": application.blog.users.sessionMay("EditUser"), "groups": [], "work": [] };
		var g = "";
		var r = "";
		var rules = {};
		var used = {};
		var rows = "";
		var name = "";
		var key = "";
		var seen = {};
		for (r in application.memberGroups.getRules()) {
			if (not structKeyExists(rules, r.groupId)) { rules[r.groupId] = []; }
			arrayAppend(rules[r.groupId], r.text);
			if (arrayLen(r.conditions) eq 1 and listFind("groups,roles", r.conditions[1].detail)) {
				used[r.conditions[1].detail & "|" & lCase(r.conditions[1].value)] = true;
			}
		}
		for (g in application.memberGroups.getGroups()) {
			arrayAppend(result.groups, { "id": whole(g.groupId), "name": g.name, "members": whole(g.members), "rules": structKeyExists(rules, g.groupId) ? rules[g.groupId] : [] });
		}
		if (result.mayAddGroups) {
			try {
				// The last sign-ins are enough to find the names.
				rows = queryExecute("SELECT DetailName, DetailValue, Source FROM MemberDetail WHERE BlogRef = :blogId AND DetailName IN ('groups', 'roles') ORDER BY Updated DESC", { blogId: blogParam() }, { maxrows: 500 });
				cfloop(query="rows") {
					for (name in listToArray(text(rows.DetailValue))) {
						name = trim(name);
						key = rows.DetailName & "|" & lCase(name);
						if (len(name) and not structKeyExists(seen, key) and not structKeyExists(used, key) and arrayLen(result.work) lt 2000) {
							seen[key] = true;
							arrayAppend(result.work, { "kind": text(rows.DetailName), "value": name, "source": text(rows.Source), "isId": reFind("^[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}$", name) gt 0 });
						}
					}
				}
				arraySort(result.work, function (a, b) { return compareNoCase(a.value, b.value); });
			} catch (any detailError) {}
		}
		return result;
	}

	public struct function addWorkGroup(required string kind hint="groups or roles", required string value, string name="") output="false" hint="Makes a member group that people are in as long as their Windows or Microsoft account has this group or app role. Needs Manage Users, as Member Groups does (the caller checks)." {
		var v = left(trim(arguments.value), 255);
		var label = len(trim(arguments.name)) ? trim(arguments.name) : v;
		var made = {};
		var rule = {};
		if (not listFind("groups,roles", arguments.kind) or not len(v)) {
			return no("Pick a group or an app role.");
		}
		made = application.memberGroups.saveGroup(0, label, arguments.kind eq "groups" ? "From the group " & v & " at work" : "From the app role " & v);
		if (not made.success) {
			return no(made.message);
		}
		rule = application.memberGroups.saveRule(made.groupId, [ { "detail": arguments.kind, "operator": "includes", "value": v } ]);
		if (not rule.success) {
			return no(rule.message);
		}
		return { "success": true, "id": whole(made.groupId), "message": label & " added. People are in it as long as their work account says so." };
	}

	// ********************************************************************************************
	//	Small helpers
	// ********************************************************************************************

	private struct function no(required string message) output="false" {
		return { "success": false, "message": arguments.message };
	}

	private string function newId() output="false" {
		return lCase(hash(generateSecretKey("AES", 256) & createUUID(), "SHA-256"));
	}

	private string function text(any value) output="false" hint="A database value as text; NULL is empty. (Not ?:, see above.)" {
		return structKeyExists(arguments, "value") and not isNull(arguments.value) ? toString(arguments.value) : "";
	}

	private string function stamp(any value) output="false" hint="A date as yyyy-mm-ddTHH:nn:ss, in the server's time, or empty." {
		return structKeyExists(arguments, "value") and not isNull(arguments.value) and isDate(arguments.value) ? dateFormat(arguments.value, "yyyy-mm-dd") & "T" & timeFormat(arguments.value, "HH:mm:ss") : "";
	}

	private any function whole(any value) output="false" hint="A whole number. val() gives a decimal on Adobe ColdFusion, which would reach the browser as 1.0." {
		return javaCast("long", structKeyExists(arguments, "value") and not isNull(arguments.value) ? val(arguments.value) : 0);
	}

	private struct function blogParam() output="false" { return { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }; }
	private struct function num(required numeric value) output="false" { return { value: arguments.value, cfsqltype: "cf_sql_integer" }; }
	private struct function txt(required string value) output="false" hint="Text in any language: SQL Server only keeps it as NVARCHAR, and the other databases' drivers don't all take that type." { return { value: arguments.value, cfsqltype: (application.databaseType ?: "") eq "sqlServer" ? "cf_sql_nvarchar" : "cf_sql_varchar" }; }
	private struct function stampParam() output="false" { return { value: now(), cfsqltype: "cf_sql_timestamp" }; }

}
