/*
	Documents (2026-12-17): what the Documents window (139, admin/adminInterface/documents.cfm) and the readers' list (assets/js/documents.js,
	on /documents/ and in posts and pages) call. Who can open what is in models/services/Documents.cfc.

	readerList is for everyone and only ever names what the visitor may open. Everything else needs a signed-in user with the Manage
	Documents capability (ManageDocuments) and the window's CSRF token. A file itself is only sent by documents/get.cfm.
*/
component displayName="Documents" extends="ApiBase" output="false" hint="Documents (2026-12-17): the Documents window's calls and the readers' list. Called by the browser." {

	private any function docs() output="false" {
		return application.blog.getDocuments();
	}

	private string function answer(required struct response) output="false" {
		cfheader(name="Cache-Control", value="no-store");
		return serializeJSON(arguments.response);
	}

	private string function gate(required string csrfToken) output="false" hint="Empty when the call may go on, otherwise the answer to send." {
		secureFunction("ManageDocuments");
		if (not len(arguments.csrfToken) or not verifyCsrfToken(arguments.csrfToken)) {
			return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
		}
		return "";
	}

	private numeric function idOf(required string value) output="false" hint="An id from the browser; anything else is 0." {
		return reFind("^[0-9]{1,9}$", trim(arguments.value)) ? val(arguments.value) : 0;
	}

	private boolean function yes(required string value) output="false" {
		return listFindNoCase("true,1,yes", arguments.value) gt 0;
	}

	// ********************************************************************************************
	//	Readers
	// ********************************************************************************************

	remote string function readerList(string folder = "", string words = "", string returnUrl = "") returnformat="plain" output="false" hint="The documents this visitor may open, in a folder (empty or *: all of them), and whether signing in could show more: { success, title, groups, signedIn, canSignIn, again: { needed, label, url } }." {
		var response = { "success": true, "title": "", "groups": [], "signedIn": false, "canSignIn": false, "again": { "needed": false, "url": "", "label": "" } };
		var list = {};
		var folderId = idOf(arguments.folder);
		try {
			// A folder that isn't a number (or * or empty) shows nothing, not everything.
			if (folderId or not len(trim(arguments.folder)) or trim(arguments.folder) eq "*") {
				list = docs().readerList(folderId, arguments.words);
				response["title"] = list.title;
				response["groups"] = list.groups;
			}
			response["signedIn"] = docs().isAdmin() or not structIsEmpty(application.members.getCurrentMember());
			response["canSignIn"] = not response.signedIn and application.members.isEnabled();
			// Their work groups were confirmed too long ago, so documents for a group may be missing from the list.
			if (response.signedIn and not docs().isAdmin()) {
				response["again"] = application.members.signInAgain(returnUrl = left(arguments.returnUrl, 1000));
			}
		} catch (any listError) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Documents: the list couldn't be made: #listError.message# #listError.detail#");
			response["success"] = false;
		}
		return answer(response);
	}

	// ********************************************************************************************
	//	The Documents window
	// ********************************************************************************************

	remote string function getState(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer({ "success": true, "maxMb": docs().maxMb(), "kinds": listToArray(docs().kindList()), "server": docs().serverLimit(), "folder": docs().getFileFolder(), "insideSite": findNoCase("/tools/data/documents/", docs().getFileFolder()) gt 0 });
	}

	remote string function list(string csrfToken = "", string folder = "0") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().listFolder(idOf(arguments.folder)));
	}

	remote string function search(string csrfToken = "", string words = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().searchAll(arguments.words));
	}

	remote string function details(string csrfToken = "", string id = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().details(idOf(arguments.id)));
	}

	remote string function saveFolder(string csrfToken = "", string id = "0", string parent = "0", string name = "", string access = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().saveFolder(idOf(arguments.id), idOf(arguments.parent), arguments.name, arguments.access));
	}

	remote string function removeFolder(string csrfToken = "", string id = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().removeFolder(idOf(arguments.id)));
	}

	remote string function saveDocument(string csrfToken = "", string id = "", string name = "", string description = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().saveDocument(idOf(arguments.id), arguments.name, arguments.description));
	}

	remote string function setAccess(string csrfToken = "", string kind = "", string id = "", string access = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().setAccess(arguments.kind eq "folder" ? "folder" : "document", idOf(arguments.id), arguments.access));
	}

	remote string function moveItem(string csrfToken = "", string kind = "", string id = "", string folder = "", string sure = "false") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().moveItem(arguments.kind eq "folder" ? "folder" : "document", idOf(arguments.id), idOf(arguments.folder), yes(arguments.sure)));
	}

	remote string function removeDocument(string csrfToken = "", string id = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().removeDocument(idOf(arguments.id)));
	}

	remote string function deleted(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer({ "success": true, "documents": docs().deletedDocuments() });
	}

	remote string function restoreDocument(string csrfToken = "", string id = "", string folder = "0") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().restoreDocument(idOf(arguments.id), idOf(arguments.folder)));
	}

	remote string function deleteForGood(string csrfToken = "", string id = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().deleteForGood(idOf(arguments.id)));
	}

	remote string function restoreVersion(string csrfToken = "", string id = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().restoreVersion(idOf(arguments.id)));
	}

	remote string function removeVersion(string csrfToken = "", string id = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().removeVersion(idOf(arguments.id)));
	}

	// An upload: start, its parts one after another, finish. See models/services/Documents.cfc.

	remote string function startUpload(string csrfToken = "", string folder = "", string name = "", string size = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().startUpload(idOf(arguments.folder), arguments.name, arguments.size));
	}

	remote string function addPart(string csrfToken = "", string upload = "", string number = "", any part = "" hint="The upload itself. Adobe ColdFusion refuses the call when a form field isn't an argument.") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		setting requesttimeout="300";
		try {
			// To the temp folder first, which isn't on the web, always as a .part file. The result isn't a var, as in Files.cfc upload.
			cffile(action="upload", filefield="part", destination=getTempDirectory(), nameconflict="makeunique", mode="600", allowedextensions="part", result="documentPart");
		} catch (any uploadError) {
			return answer({ "success": false, "message": "A part of the file didn't arrive: " & uploadError.message });
		}
		return answer(docs().addPart(arguments.upload, arguments.number, documentPart.serverDirectory & "/" & documentPart.serverFile));
	}

	remote string function finishUpload(string csrfToken = "", string upload = "", string unzip = "false") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		setting requesttimeout="900";
		return answer(docs().finishUpload(arguments.upload, yes(arguments.unzip)));
	}

	remote string function cancelUpload(string csrfToken = "", string upload = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		docs().cancelUpload(arguments.upload);
		return answer({ "success": true });
	}

	// The Access panel.

	remote string function accessChoices(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().accessChoices());
	}

	remote string function addWorkGroup(string csrfToken = "", string kind = "", string value = "", string name = "") returnformat="plain" output="false" hint="A new member group, so it needs Manage Users too, like Member Groups." {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		secureFunction("EditUser");
		return answer(docs().addWorkGroup(arguments.kind, arguments.value, arguments.name));
	}

	remote string function saveSettings(string csrfToken = "", string maxMb = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(docs().saveSettings(arguments.maxMb));
	}

	// The download log.

	remote string function readLog(string csrfToken = "", string id = "0") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer({ "success": true, "rows": docs().readLog(idOf(arguments.id)) });
	}

	remote void function logCsv(string id = "0") output="true" hint="The whole log as a CSV file, for a spreadsheet. A link, so it has no token: it changes nothing." {
		secureFunction("ManageDocuments");
		setting requesttimeout="300";
		cfheader(name="Content-Disposition", value='attachment; filename="document-downloads-' & dateFormat(now(), "yyyy-mm-dd") & '.csv"');
		cfheader(name="X-Content-Type-Options", value="nosniff");
		cfheader(name="Cache-Control", value="no-store");
		// The byte order mark tells Excel that it is UTF-8.
		cfcontent(type="text/csv; charset=utf-8", variable=charsetDecode(chr(65279) & docs().logCsv(idOf(arguments.id)), "utf-8"), reset="true");
	}

}
