component displayName="Settings" extends="ApiBase" output="false" hint="Blog options and settings, JSON-LD, custom windows, the email and notification logs, import and export, maintenance, the database update and the setup wizard. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	remote function getEmailLogForGrid(required any csrfToken = "", any gridType = "kendo") returnformat="json" output="false"
			hint="The Email Log window (118, 2026-10-31): what the blog sent in the last 90 days, newest first (EmailLog.cfc). The grids filter and sort it in the browser. jsGrid gets { data: [...] }, Kendo the array." {
		var rows = [];
		var row = "";
		var response = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// The same rights as the Error Log: the addresses are the blog's subscribers, commenters and members.
		secureFunction('EditUser');
		rows = application.blog.getEmailLog().getRows();
		for (row in rows) {
			row["Sent"] = dateTimeFormat(row["Sent"], "yyyy-mm-dd'T'HH:nn:ss");
		}
		response = arguments.gridType eq "jsGrid" ? { "data": rows } : rows;
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function exportEmailLog(required any csrfToken = "") returnformat="plain" output="false"
			hint="The Email Log as an Excel file (2026-10-31): the same rows as the window. ExcelExport.cfc." {
		var exporter = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			return "Invalid token";
		}
		secureFunction('EditUser');
		exporter = createObject("component", application.modelsComponentPath & ".ExcelExport");
		exporter.send(exporter.build(application.blog.getEmailLog().getRows(), [
			{ field: "Sent", title: "Sent", type: "date" },
			{ field: "ToAddress", title: "To", width: 36 },
			{ field: "Kind", title: "Kind", width: 20 },
			{ field: "Subject", title: "Subject", width: 60 },
			{ field: "Status", title: "Status", width: 10 },
			{ field: "ErrorMessage", title: "Error", width: 50 }
		], "Email Log"), "email-log-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx");
	}

	remote function getNotificationLogForGrid(required any csrfToken = "", any gridType = "kendo") returnformat="json" output="false"
			hint="The Notification Log window (128, 2026-11-16, owner): every notification sent in the last 90 days, newest first (NotificationLog.cfc). The grids filter and sort it in the browser. jsGrid gets { data: [...] }, Kendo the array." {
		var rows = [];
		var row = "";
		var response = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// The same rights as the Email Log: the rows hold subscribers', commenters' and members' names and addresses.
		secureFunction('EditUser');
		rows = application.blog.getNotificationLog().getRows();
		for (row in rows) {
			row["Sent"] = dateTimeFormat(row["Sent"], "yyyy-mm-dd'T'HH:nn:ss");
		}
		response = arguments.gridType eq "jsGrid" ? { "data": rows } : rows;
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function exportNotificationLog(required any csrfToken = "") returnformat="plain" output="false"
			hint="The Notification Log as an Excel file (2026-11-16, owner): the same rows as the window. ExcelExport.cfc." {
		var exporter = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			return "Invalid token";
		}
		secureFunction('EditUser');
		exporter = createObject("component", application.modelsComponentPath & ".ExcelExport");
		exporter.send(exporter.build(application.blog.getNotificationLog().getRows(), [
			{ field: "Sent", title: "Sent", type: "date" },
			{ field: "Audience", title: "For", width: 10 },
			{ field: "SentTo", title: "Sent to", width: 36 },
			{ field: "Kind", title: "Kind", width: 18 },
			{ field: "Title", title: "Title", width: 26 },
			{ field: "Message", title: "Message", width: 70 },
			{ field: "Cause", title: "Caused by", width: 24 },
			{ field: "Status", title: "Status", width: 40 },
			{ field: "Page", title: "Page", width: 40 }
		], "Notification Log"), "notification-log-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx");
	}

	// ***********************************************************************************************
	//	Import and Export (window 41, 2026-11-17, owner): Galaxie Blog packages for backups, moving a blog, and importing
	//	from other blog software. See models/BlogPackage.cfc. Only for people who can change server settings.
	// ************************************************************************************************

	// ************************************************************************************************
	//	Languages (5.35, admin/adminInterface/languages.cfm): the languages the blog offers its readers. Edit Server Settings.
	// ************************************************************************************************

	remote function saveLanguages(required any csrfToken = "", string languages = "[]" hint="JSON: [{ code, name, locale, direction, isMain, active }] in the order to show them.") returnformat="json" output="false"
			hint="Saves the blog's languages. Returns { success, errorMessage, languages }." {
		var response = { "success": false, "errorMessage": "", "languages": [] };
		var list = [];
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		try {
			list = isJson(arguments.languages) ? deserializeJson(arguments.languages) : [];
			if (not isArray(list)) {
				list = [];
			}
			response[ "languages" ] = application.blog.getTranslations().saveLanguages(list);
			// Every cached page shows the switcher and the main language's lists, so start them again.
			application.blog.flushGalaxieCache(type="all");
			response[ "success" ] = true;
		} catch (any cfcatch) {
			response[ "errorMessage" ] = cfcatch.message;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	// ************************************************************************************************
	//	Wording (5.35, admin/adminInterface/wording.cfm in the Languages window): the owner's own words for the reader text and
	//	emails, in any language, kept in the BlogText table (models/Wording.cfc). Edit Server Settings.
	// ************************************************************************************************

	remote function getWording(required any csrfToken = "", string language = "") returnformat="json" output="false"
			hint="The phrases of a language with Galaxie's wording and the owner's. Returns { success, errorMessage, language, rows, places, notes }." {
		var response = { "success": false, "errorMessage": "", "language": "", "rows": [], "places": {}, "notes": {} };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		try {
			response[ "language" ] = application.blog.getWording().storeCode(len(arguments.language) ? arguments.language : application.blog.getMainLanguage());
			response[ "rows" ] = application.blog.getWording().getRows(response.language);
			// Only links: without them the wording still loads.
			try {
				response[ "places" ] = application.blog.getWording().getPlaces(response.language);
				response[ "notes" ] = application.blog.getWording().getNotes();
			} catch (any placesError) {
				cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "The Wording editor's See it links: #placesError.message#");
			}
			response[ "success" ] = true;
		} catch (any cfcatch) {
			response[ "errorMessage" ] = cfcatch.message;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveWording(required any csrfToken = "", string language = "", string changes = "[]" hint="JSON: [{ key, form, value }]. An empty value puts Galaxie's wording back.") returnformat="json" output="false"
			hint="Saves the owner's wording for a language: all the changes, or none if one can't be used. Returns { success, errorMessage, saved, errors, rows }." {
		var response = { "success": false, "errorMessage": "", "saved": 0, "errors": [], "rows": [] };
		var list = [];
		var result = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		try {
			list = isJson(arguments.changes) ? deserializeJson(arguments.changes) : [];
			if (not isArray(list)) {
				list = [];
			}
			result = application.blog.getWording().save(len(arguments.language) ? arguments.language : application.blog.getMainLanguage(), list);
			response[ "saved" ] = result.saved;
			response[ "errors" ] = result.errors;
			if (not arrayLen(result.errors)) {
				// Cached pages and the pages' script text hold the old words.
				application.blog.flushGalaxieCache(type="all");
				response[ "rows" ] = application.blog.getWording().getRows(len(arguments.language) ? arguments.language : application.blog.getMainLanguage());
				response[ "success" ] = true;
			} else {
				response[ "errorMessage" ] = "Nothing was saved: fix the phrases marked below.";
			}
		} catch (any cfcatch) {
			response[ "errorMessage" ] = cfcatch.message;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function exportBlogPackage(required any csrfToken = "", string downloadToken = "" hint="Sent back as the galaxieBackupDone cookie with the zip, so the page can say the download is complete (2026-12-09).") returnformat="plain" output="false"
			hint="Downloads this blog's content as a Galaxie Blog package (a zip)." {
		var made = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			return "Invalid token";
		}
		secureFunction('EditServerSetting');
		cfsetting(requesttimeout="900");
		made = createObject("component", application.modelsComponentPath & ".BlogPackage").init().exportPackage(progressToken=arguments.downloadToken);
		cfheader(name="Content-Disposition", value='attachment; filename="#made.fileName#"');
		// Tells Backup, Import and Export that the zip has arrived (owner, 2026-12-09: the button now says Download complete).
		// Letters and digits only, so nothing else can be put in the header.
		if (reFind("^[A-Za-z0-9]{1,32}$", arguments.downloadToken)) {
			cfheader(name="Set-Cookie", value="galaxieBackupDone=#arguments.downloadToken#; Path=/; Max-Age=600; SameSite=Lax#(cgi.https eq 'on' ? '; Secure' : '')#");
		}
		cfcontent(type="application/zip", file=made.path, deletefile="true");
	}

	remote function exportBlogPackageProgress(required any csrfToken = "", required string downloadToken) returnformat="json" output="false"
			hint="How far the backup being made for this download token is (2026-12-19): { success, percent, label }. Backup, Import and Export asks every second for its progress bar." {
		var response = { "success": false, "percent": 0, "label": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		structAppend(response, createObject("component", application.modelsComponentPath & ".BlogPackage").init().exportProgress(arguments.downloadToken), true);
		response[ "success" ] = true;
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function uploadImportPart(
		required any csrfToken = "",
		required string uploadId,
		required numeric offset,
		// The piece's form field. Declared so strict argument checking accepts it; cffile reads it from the form.
		any part = ""
	) returnformat="json" output="false"
			hint="One piece of a package or WordPress file, sent before openBlogPackage or readWordPress: { success, size, errorMessage }. size is how much of the file is here." {
		var response = { "success": false, "errorMessage": "", "size": 0 };
		var uploaded = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		try {
			cffile(action="upload", fileField="part", destination=getTempDirectory(), nameConflict="makeUnique", result="uploaded");
			response[ "size" ] = createObject("component", application.modelsComponentPath & ".BlogPackage").init().savePart(arguments.uploadId, arguments.offset, uploaded.serverDirectory & "/" & uploaded.serverFile);
			response[ "success" ] = true;
		} catch (any cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message); }
		if (isStruct(uploaded) and fileExists(uploaded.serverDirectory & "/" & uploaded.serverFile)) {
			try { cffile(action="delete", file="#uploaded.serverDirectory#/#uploaded.serverFile#"); } catch (any cfcatch) {}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function openBlogPackage(
		required any csrfToken = "",
		required string uploadId hint="The file uploadImportPart put together."
	) returnformat="json" output="false"
			hint="Takes an uploaded package and shows what's in it: { success, jobId, preview, errorMessage }. Nothing is imported yet." {
		var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} };
		var uploaded = "";
		var opened = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		cfsetting(requesttimeout="600");
		try {
			uploaded = createObject("component", application.modelsComponentPath & ".BlogPackage").init().uploadPath(arguments.uploadId);
			opened = createObject("component", application.modelsComponentPath & ".BlogPackage").init().openPackage(uploaded);
			response[ "success" ] = true;
			response[ "jobId" ] = opened.jobId;
			response[ "preview" ] = opened.preview;
		} catch (GalaxiePackage cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message);
		} catch (any cfcatch) { response[ "errorMessage" ] = "The package could not be read: " & errorText(cfcatch.message); }
		if (len(uploaded) and fileExists(uploaded)) {
			try { cffile(action="delete", file=uploaded); } catch (any cfcatch) {}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function readBlogCfc(required any csrfToken = "", required string dsn, string blogName = "", string enclosureFolder = "") returnformat="json" output="false"
			hint="Reads a BlogCFC blog from its datasource into an import (importers/BlogCfcImporter.cfc) and shows what's in it: { success, jobId, preview, errorMessage }. Nothing is imported yet." {
		var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} };
		var opened = "";
		var folder = trim(arguments.enclosureFolder);
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		cfsetting(requesttimeout="600");
		if (not reFind("^[A-Za-z0-9_.\- ]{1,100}$", trim(arguments.dsn))) {
			response[ "errorMessage" ] = "Type the datasource's name as it is in the ColdFusion or Lucee Administrator.";
		} else if (len(folder) and not directoryExists(folder)) {
			response[ "errorMessage" ] = "There's no folder at " & folder & " on this server.";
		} else {
			try {
				opened = createObject("component", application.modelsComponentPath & ".importers.BlogCfcImporter").init().build(trim(arguments.dsn), left(trim(arguments.blogName), 50), reReplace(replace(folder, "\", "/", "all"), "/$", ""));
				response[ "success" ] = true;
				response[ "jobId" ] = opened.jobId;
				response[ "preview" ] = opened.preview;
			} catch (GalaxiePackage cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message);
			} catch (any cfcatch) { response[ "errorMessage" ] = "BlogCFC could not be read: " & errorText(cfcatch.message); }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function readWordPress(
		required any csrfToken = "",
		required string uploadId hint="The file uploadImportPart put together.",
		any downloadPictures = "true"
	) returnformat="json" output="false"
			hint="Reads an uploaded WordPress export file (importers/WordPressImporter.cfc) into an import and shows what's in it: { success, jobId, preview, errorMessage }. Nothing is imported yet." {
		var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} };
		var uploaded = "";
		var opened = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		cfsetting(requesttimeout="600");
		try {
			uploaded = createObject("component", application.modelsComponentPath & ".BlogPackage").init().uploadPath(arguments.uploadId);
			opened = createObject("component", application.modelsComponentPath & ".importers.WordPressImporter").init().build(uploaded, isBoolean(arguments.downloadPictures) and arguments.downloadPictures);
			response[ "success" ] = true;
			response[ "jobId" ] = opened.jobId;
			response[ "preview" ] = opened.preview;
		} catch (GalaxiePackage cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message);
		} catch (any cfcatch) { response[ "errorMessage" ] = "The WordPress file could not be read: " & errorText(cfcatch.message); }
		if (len(uploaded) and fileExists(uploaded)) {
			try { cffile(action="delete", file=uploaded); } catch (any cfcatch) {}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function readWix(required any csrfToken = "", required string apiKey, required string siteId, any downloadPictures = "true") returnformat="json" output="false"
			hint="Reads a Wix blog through Wix's API (importers/WixImporter.cfc) into an import and shows what's in it: { success, jobId, preview, errorMessage }. The API key is used for this call only and never saved or logged." {
		var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} };
		var opened = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		cfsetting(requesttimeout="600");
		if (not len(trim(arguments.apiKey)) or len(arguments.apiKey) gt 5000) {
			response[ "errorMessage" ] = "Paste the API key you made in Wix's API Keys Manager.";
		} else {
			try {
				opened = createObject("component", application.modelsComponentPath & ".importers.WixImporter").init().build(trim(arguments.apiKey), trim(arguments.siteId), isBoolean(arguments.downloadPictures) and arguments.downloadPictures);
				response[ "success" ] = true;
				response[ "jobId" ] = opened.jobId;
				response[ "preview" ] = opened.preview;
			} catch (GalaxiePackage cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message);
			} catch (any cfcatch) { response[ "errorMessage" ] = "Wix could not be read: " & errorText(cfcatch.message); }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function readFeed(required any csrfToken = "", required string feedUrl, any downloadPictures = "true", any allPages = "true") returnformat="json" output="false"
			hint="Import from a feed (2026-11-19): reads a blog's RSS or Atom feed, and its older pages where the feed allows it (importers/FeedImporter.cfc), into an import and shows what's in it: { success, jobId, preview, errorMessage }." {
		var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} };
		var opened = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		cfsetting(requesttimeout="600");
		if (not len(trim(arguments.feedUrl)) or len(arguments.feedUrl) gt 2000) {
			response[ "errorMessage" ] = "Paste the address of the blog's feed.";
		} else {
			try {
				opened = createObject("component", application.modelsComponentPath & ".importers.FeedImporter").init().build(trim(arguments.feedUrl),
					isBoolean(arguments.downloadPictures) and arguments.downloadPictures, isBoolean(arguments.allPages) and arguments.allPages);
				response[ "success" ] = true;
				response[ "jobId" ] = opened.jobId;
				response[ "preview" ] = opened.preview;
			} catch (GalaxiePackage cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message);
			} catch (any cfcatch) { response[ "errorMessage" ] = "The feed could not be read: " & errorText(cfcatch.message); }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function importBlogPackageStep(required any csrfToken = "", required string jobId, boolean makeWebp = false, boolean webpDone = false) returnformat="json" output="false"
			hint="Imports the next part of an opened package. The window calls it until finished is true: { success, finished, stepLabel, percent, counts, notes, errorMessage }, and once pictures when it should make WebP copies." {
		var response = { "success": false, "errorMessage": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		try {
			response = createObject("component", application.modelsComponentPath & ".BlogPackage").init().importStep(arguments.jobId, arguments.makeWebp, arguments.webpDone);
			response[ "success" ] = true;
			response[ "errorMessage" ] = "";
		} catch (GalaxiePackage cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message);
		} catch (any cfcatch) {
			response[ "errorMessage" ] = "The import stopped: " & errorText(cfcatch.message) & (len(cfcatch.detail) ? " " & errorText(cfcatch.detail) : "") & " Press Import again to carry on from here.";
			// Where it happened, for whoever has to look into it.
			if (isArray(cfcatch.tagContext ?: "") and arrayLen(cfcatch.tagContext)) {
				response[ "errorMessage" ] &= " (" & listLast(cfcatch.tagContext[1].template, "/\") & ", line " & cfcatch.tagContext[1].line & ")";
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveImportWebp(
		required any csrfToken = "",
		required string jobId,
		required string rel,
		any hero = "false",
		// The copy's form field; not there when the server has to make it.
		any webpCopy = ""
	) returnformat="json" output="false"
			hint="The WebP copy the browser made of an imported picture (BlogPackage.cfc saveWebpCopy): { success, errorMessage }." {
		var response = { "success": false, "errorMessage": "" };
		var uploaded = "";
		var copyPath = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		try {
			if (len(arguments.webpCopy)) {
				cffile(action="upload", fileField="webpCopy", destination=getTempDirectory(), nameConflict="makeUnique", result="uploaded");
				copyPath = uploaded.serverDirectory & "/" & uploaded.serverFile;
			}
			response[ "success" ] = createObject("component", application.modelsComponentPath & ".BlogPackage").init().saveWebpCopy(arguments.jobId, arguments.rel, copyPath, isBoolean(arguments.hero) and arguments.hero);
		} catch (any cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message); }
		if (len(copyPath) and fileExists(copyPath)) {
			try { cffile(action="delete", file=copyPath); } catch (any cfcatch) {}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function discardBlogPackage(required any csrfToken = "", required string jobId) returnformat="json" output="false" hint="Throws away an opened package that wasn't imported." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		try {
			createObject("component", application.modelsComponentPath & ".BlogPackage").init().discard(arguments.jobId);
			response[ "success" ] = true;
		} catch (any cfcatch) {}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	// ****************************************************************************************************
	//	Site maintenance functions
	//
	//	Note: the actual side effects for both of these (flushing caches / reinitializing app vars, and
	//	reloading the ORM metadata) are NOT performed here. They already run in Application.cfc's
	//	onRequestStart, gated on the URL.reinit / URL.reloadOrm params, which every request into the
	//	application passes through -- including this one, since the calling JS appends the same param to
	//	this very AJAX request's URL (e.g. "...&method=refreshSite&reinit=1"). By the time either function
	//	body below executes, onRequestStart has already run for this request and already done the work.
	//	These two functions exist purely to give the client a CSRF-checked, capability-checked, definitive
	//	success/failure response it can use to show a confirmation window -- a plain page navigation (the
	//	original approach for Refresh Site) has no way to report back to a Kendo window on the admin page
	//	it just navigated away from.
	// ****************************************************************************************************

	remote function refreshSite(
		required any csrfToken = "" hint="Pass in the csrfToken",
		/* Not read in the function body -- Application.cfc's onRequestStart already consumed
			URL.reinit before this function ran. It just needs to be declared here so that ColdFusion's
			strict remote-method argument binding doesn't reject "reinit" as an unrecognized param when
			the calling JS includes it on this same request's URL. */
		string reinit = "" hint="Unused -- see above."
	) returnformat="json" output="false"
			hint="Confirms that the site was reinitialized after the calling request also carried URL.reinit=1." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response[ "errorMessage" ] = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON( response );
			}
		}

		/* Secure this function. Any logged in user may refresh the site -- this matches the Refresh
			Site icon's existing visibility, which (unlike most other admin icons) has never been
			restricted to a specific capability. */
		secureFunction('EditServerSetting');

		response[ "success" ] = true;

		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;
	}

	remote function reloadOrmObjects(
		required any csrfToken = "" hint="Pass in the csrfToken",
		/* Not read in the function body -- Application.cfc's onRequestStart already consumed
			URL.reloadOrm before this function ran. It just needs to be declared here so that ColdFusion's
			strict remote-method argument binding doesn't reject "reloadOrm" as an unrecognized param when
			the calling JS includes it on this same request's URL. */
		string reloadOrm = "" hint="Unused -- see above."
	) returnformat="json" output="false"
			hint="Confirms that the ORM metadata was reloaded after the calling request also carried URL.reloadOrm=1." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response[ "errorMessage" ] = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON( response );
			}
		}

		/* Secure this function. Any logged in user may reload the ORM objects, matching the same
			(deliberately unrestricted) visibility as Refresh Site. */
		secureFunction('EditServerSetting');

		response[ "success" ] = true;

		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;
	}

	// ****************************************************************************************************
	//	Custom Window functions
	// ****************************************************************************************************

	remote function saveCustomWindow(
		required any csrfToken = "",
		string postId = "",
		string customWindowId = "",
		required string buttonLabel,
		required string windowTitle,
		string unitMeasure = "px",
		required string windowHeight,
		required string windowWidth,
		string cfincludePath = "",
		string windowContent = "",
		boolean active = "true",
		// These arguments are needed after CF2023 update. This is not used other than to prevent an error
		string selectorid = "",
		string unitmeasurement = ""
	) output="false" returnformat="json"
			hint="Saves data from the create custom window interface." {

		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('AddPost,AssetEditor,EditComment,ReleasePost');

		// Set the default response objects.
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {

			// Validate the data
			if (not len(arguments.buttonLabel)) {
				error = true;
				errorMessage = "<li>Button label is required but was not filled in</li>";
			}
			if (not len(arguments.windowTitle)) {
				error = true;
				errorMessage = "<li>Title is required but was not filled in</li>";
			}
			if (not len(arguments.windowHeight)) {
				error = true;
				errorMessage = "<li>Height is required but was not filled in</li>";
			}
			if (not len(arguments.windowWidth)) {
				error = true;
				errorMessage = "<li>Width is required but was not filled in</li>";
			}
			if (not len(arguments.cfincludePath) and not len(arguments.windowContent)) {
				error = true;
				errorMessage = "<li>Either a cfinclude or content must be filled out</li>";
			}
			// A template runs on the server, so choosing one needs Manage Settings (2026-12-16). A window that already has this one can still be saved.
			if (len(trim(arguments.cfincludePath)) and not authorizedCapability('EditServerSetting')) {
				local.savedPaths = val(arguments.customWindowId) gt 0 ? ormExecuteQuery("SELECT w.CfincludePath FROM CustomWindowContent w WHERE w.CustomWindowContentId = :id", { id: javaCast("int", val(arguments.customWindowId)) }) : [];
				if (not arrayLen(local.savedPaths) or compare(local.savedPaths[1] ?: "", arguments.cfincludePath) neq 0) {
					error = true;
					errorMessage = errorMessage & "<li>The Cfinclude Path can only be set by someone with Manage Settings. Leave it empty and use the content editor</li>";
				}
			}
			// So do scripts in what the window shows (2026-12-16).
			local.savedContent = "";
			if (val(arguments.customWindowId) gt 0) {
				local.savedWindow = entityLoadByPK("CustomWindowContent", javaCast("int", val(arguments.customWindowId)));
				if (not isNull(local.savedWindow)) { local.savedContent = (local.savedWindow.getContent() ?: "") & chr(10) & (local.savedWindow.getButtonLabel() ?: "") & chr(10) & (local.savedWindow.getWindowTitle() ?: ""); }
			}
			local.refusal = application.blog.users.postScriptRefusal(sessionActor(), local.savedContent, arguments.windowContent & chr(10) & arguments.buttonLabel & chr(10) & arguments.windowTitle);
			if (len(local.refusal)) {
				error = true;
				errorMessage = errorMessage & "<li>" & encodeForHtml(local.refusal) & "</li>";
			}
			/*
			if (len(arguments.cfincludePath) and not fileExists(expandPath(arguments.cfincludePath))) {
				error = true;
				errorMessage = "<li>Cfinclude not found. Please check your path or upload the ColdFusion template to the server in the proper directory.</li>";
			}
			*/

			if (not error) {

				// Remove special tags that we changed to bypass Global Script Protection- this removes any <attachScript tags and replaces them with <script as well as handling css and meta tags the same way.
				windowContent = StringUtilsObj.sanitizeStrForDb(arguments.windowContent);

				// Set the windowHeight and width along with the unit of measurement
				thisWindowHeight = arguments.windowHeight & arguments.unitMeasurement;
				thisWindowWidth = arguments.windowWidth & arguments.unitMeasurement;

				transaction {
					// Load the media ORM database object.
					if (len(arguments.customWindowId) and arguments.customWindowId gt 0) {
						CustomWindowObj = EntityLoadByPk("CustomWindowContent", arguments.customWindowId);
					} else {
						CustomWindowObj = entityNew("CustomWindowContent");
					}
					// Save the data
					if (len(arguments.postId)) {
						CustomWindowObj.setPostRef(arguments.postId);
					}
					CustomWindowObj.setButtonName(application.blog.makeAlias(windowTitle));
					CustomWindowObj.setButtonLabel(buttonLabel);
					CustomWindowObj.setWindowName(application.blog.makeAlias(windowTitle));
					CustomWindowObj.setWindowTitle(windowTitle);
					CustomWindowObj.setWindowHeight(thisWindowHeight);
					CustomWindowObj.setWindowWidth(thisWindowWidth);
					CustomWindowObj.setCfincludePath(arguments.cfincludePath);
					// The windowContent variable strips out any special tags that we are using to bypass Global Script Protection. In this case, we are stripping out the attachIframe tag that the bypassScriptProtection javascript function places to allow iframes to be sent over using Ajax
					CustomWindowObj.setContent(windowContent);
					CustomWindowObj.setActive(arguments.active);
					CustomWindowObj.setDate(application.blog.blogNow());
					// And finally, load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database.
					BlogDbObj = entityLoadByPk("Blog", 1);
					// Set the blog ref the Theme table
					CustomWindowObj.setBlogRef(BlogDbObj);
					// Save it.
					EntitySave(CustomWindowObj);
				}

				// Return the HTML for the button to the client.
				savecontent variable="customWindowButton" {
					writeOutput('<button id="customWindow#CustomWindowObj.getCustomWindowContentId()#" name="customWindow#CustomWindowObj.getCustomWindowContentId()#" class="k-button k-primary" onclick="javascript:createCustomInterfaceWindow(#CustomWindowObj.getCustomWindowContentId()#,#postId#);"><span class="fa-solid fa-up-right-from-square fa-2xs"></span> &nbsp;#buttonLabel#</button>');
				}
			} else {
				error = true;
				response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			} // cfif not error
		} else { // cfif application.Udf.isLoggedIn()
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";
		} // cfif application.Udf.isLoggedIn()

		// Prepare the default response objects
		if (error) {
			response[ "success" ] = false;
			// Set the error response
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		} else {
			// Return a success
			response[ "success" ] = true;
			// Send back the windowId
			response[ "customWindowId" ] = CustomWindowObj.getCustomWindowContentId();
			// Send back the postId
			response[ "postId" ] = arguments.postId;
			// Send the title alias, this will be the link
			response[ "titleAlias" ] = application.blog.makeAlias(windowTitle);
			// Send back our html
			response[ "buttonHtml" ] = customWindowButton;
		}

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;

	}

	// ******************************************************************************************************
	//	JSON Ld
	// ******************************************************************************************************

	remote function saveJsonLd(required any csrfToken = "", required any postId = "", required any jsonLd = "string" hint="Pass in the Json LD string") output="false" returnformat="json"
			hint="Updates the Post.JsonLd column in the database with a Json Ld string" {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		securePost(arguments.postId);

		if (application.Udf.isLoggedIn()) {

			// A script needs Manage Settings (2026-12-16).
			local.jsonLdPost = entityLoadByPK("Post", javaCast("int", val(arguments.postId)));
			if (not isNull(local.jsonLdPost)) { local.storedJsonLd = local.jsonLdPost.getJsonLd(); }
			local.refusal = application.blog.users.postScriptRefusal(sessionActor(), local.storedJsonLd ?: "", application.Udf.unpackFromBrowser(arguments.jsonLd), "json");
			if (len(local.refusal)) {
				local.refused = { "success": false, "errorMessage": "<ul><li>" & encodeForHtml(local.refusal) & "</li></ul>" };
				return application.serverProduct eq 'Lucee' ? local.refused : serializeJSON(local.refused);
			}

			// Update the Json Ld
			// Decoded first (2026-12-06): the JSON-LD window sends it as galaxie64: and base64 (bypassScriptProtection), and it was saved that way.
			success = application.blog.posts.saveJsonLd(postId = arguments.postId, jsonLd = application.Udf.unpackFromBrowser(arguments.jsonLd));

			return success;

		} // cfif application.Udf.isLoggedIn()

	}

	// ******************************************************************************************************
	//	Blog Options
	// ******************************************************************************************************

	remote function saveBlogOptions(
		required any csrfToken = "" hint="Pass in the csrfToken",
		required any blogOptionId = "",
		// The following args are checkboxes
		any useSsl = "",
		any serverRewriteRuleInPlace = "",
		any deferScriptsAndCss = "",
		any minimizeCode = "",
		any disableCache = "",
		any entriesPerBlogPage = "10",
		any kendoCommercial = "",
		any deferKendoCommercialOnPublicSite = "",
		any sendDiagnostics = "",
		any enableVisitorLog = "",
		any includeDisqus = "",
		any includeGsap = "",
		// The GreenSock library source radios sit inside this form but save themselves (saveSceneSettings), so this is accepted and not used (2026-10-21).
		any gsapLibrarySource = "",
		// Dropdowns
		any visitorLogMonths = "",
		any adminLogMonths = "",
		// Text boxes
		any jQueryCDNPath = "",
		any kendoFolderPath = "",
		any googleAnalyticsString = "",
		any analyticsConsentBanner = "" hint="Ask visitors before Google Analytics runs (2026-10-31); a checked box sends 1.",
		any analyticsConsentBannerOnForm = "" hint="1 when the box was on the form, so an unchecked box means off.",
		any addThisApiKey = "",
		any addThisToolboxString = "",
		any bingMapsApiKey = "",
		any azureMapsApiKey = "",
		any mapRequestsPerDay = "",
		any weatherRequestsPerDay = "",
		any placeSearchUrl = "",
		any placeSearchPosted = "" hint="1 when the two above were on the form (2026-12-26).",
		any disqusBlogIdentifier = "",
		any disqusApiKey = "",
		any disqusApiSecret = "",
		any disqusAuthTokenKey = "",
		any disqusAuthUrl = "",
		any disqusAuthTokenUrl = "",
		any defaultImageQuality = "0.8" hint="Site-wide default for the image-upload compression slider, 0.1-1.0.",
		any popularPostsMinPosts = "" hint="Blog posts needed before the home page shows Popular Blogs (2026-10-31); 0 shows it always. Saved as a setting, not a BlogOption column.",
		any videoMaxFileSizeMB = "100" hint="Rejects an enclosure video upload over this size (see uploadVideo).",
		any fallbackArtPosted = "" hint="11-03: the generated pictures' Shapes and Motion were on the form (blogOptions.cfm).",
		any fallbackArtShapes = "straight" hint="straight, or mixed (straight, round and two glows) - Image.cfc generateHeroArt.",
		any fallbackArtMotion = "" hint="Empty, drift, shift or breathe - Renderer.cfc getHeroFallbackHtml.",
		any fallbackArtSpeed = "" hint="Empty (normal), slow or fast.",
		any postHeroStyle = "classic" hint="5.0: classic, held, band or magazine - how a post's image, gradient or animated hero is shown on its own page.",
		any noImageFallbackMode = "generic" hint="What shows in place of noImage.jpg for a post with no enclosure - 'generic', 'generated', 'pool', or 'none'. See Renderer.cfc's getHeroFallbackHtml().",
		any heroCarouselImageCount = "1" hint="How many pool images the carousel shows per post when noImageFallbackMode='pool' and heroPoolDisplayMode='carousel'.",
		any heroPoolDisplayMode = "carousel" hint="'carousel' or 'single' - see BlogOption.cfc's HeroPoolDisplayMode.",
		any releasedPostEmailMode = "prompt" hint="'prompt' or 'auto' - see BlogOption.cfc's ReleasedPostEmailMode (Blog Options, Subscriber Email, 2026-10-12).",
		/* Payments (2026-10-14), see Payments.cfc. Only saved when the Payments panel was posted (paymentSettingsPosted). A
		blank secret keeps the saved one. */
		any paymentSettingsPosted = "",
		any paymentCurrency = "",
		any paymentTaxMode = "",
		any paymentTaxName = "",
		any paymentTaxRate = "",
		any paymentTestMode = "",
		any stripeTestPublishableKey = "",
		any stripeTestSecretKey = "",
		any stripeTestWebhookSecret = "",
		any stripeLivePublishableKey = "",
		any stripeLiveSecretKey = "",
		any stripeLiveWebhookSecret = "",
		any clearTestKeys = "",
		any clearLiveKeys = "",
		// Member accounts (2026-10-15), see Members.cfc. Only saved when the Member Accounts panel was posted.
		any errorEmailMode = "" hint="daily or immediate (2026-10-18, ErrorDigest.cfc)",
		any developerCopy = "" hint="1 when Send a copy to Galaxie Blog's developer is checked (2026-11-04); a checkbox that isn't checked isn't sent.",
		any errorDigestHour = "2",
		any memberSettingsPosted = "",
		// Live Updates (2026-11-07): only saved when its panel was posted; an unchecked box isn't sent.
		// Admin Home (2026-11-11): the three Up next spots, only saved when its panel was posted.
		// Search Engines (2026-11-11): IndexNow on or off; an unchecked box isn't sent.
		any indexNowPosted = "",
		any indexNow = "",
		// The home page in search results (2026-12-10; in Blog Options since 2026-12-11, owner): only saved when its part was posted. models/HomeSeo.cfc.
		any homeSeoPosted = "",
		any homeSeoTitle = "",
		any homeSeoDescription = "",
		any homeSeoJsonLd = "",
		any feedPostCount = "",
		any upNextPosted = "",
		any upNextCard1 = "",
		any upNextCard2 = "",
		any upNextCard3 = "",
		any liveUpdatesPosted = "",
		any visitorPathsPosted = "",
		any visitorPaths = "",
		any visitorPathsMaskDays = "0",
		any liveUpdates = "",
		any liveUpdatesSeconds = "30",
		any sharePosted = "",
		any sharePosts = "",
		any sharePages = "",
		any shareNetworks = "",
		any shareXHandle = "",
		any memberAccountsEnabled = "",
		any memberRememberDays = "30"
	) output="false" returnformat="json"
			hint="Updates the BlogOption table" {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {

			// Payments (2026-10-14): checked first, so a wrong key (eg. pasted into the wrong box) saves nothing at all.
			if (len(arguments.paymentSettingsPosted)) {
				local.paymentData = {
					currency: arguments.paymentCurrency, taxMode: arguments.paymentTaxMode, taxName: arguments.paymentTaxName, taxRate: arguments.paymentTaxRate,
					testMode: len(arguments.paymentTestMode) gt 0,
					stripeTestPublishableKey: arguments.stripeTestPublishableKey, stripeTestSecretKey: arguments.stripeTestSecretKey, stripeTestWebhookSecret: arguments.stripeTestWebhookSecret,
					stripeLivePublishableKey: arguments.stripeLivePublishableKey, stripeLiveSecretKey: arguments.stripeLiveSecretKey, stripeLiveWebhookSecret: arguments.stripeLiveWebhookSecret,
					clearTestKeys: len(arguments.clearTestKeys) gt 0, clearLiveKeys: len(arguments.clearLiveKeys) gt 0
				};
				local.paymentErrors = application.payments.validateSettings(local.paymentData);
				if (arrayLen(local.paymentErrors)) {
					return { "paymentErrors": local.paymentErrors };
				}
			}

			// Member accounts (2026-10-15): checked first too.
			if (len(arguments.memberSettingsPosted) and (not isNumeric(arguments.memberRememberDays) or int(arguments.memberRememberDays) lt 1 or int(arguments.memberRememberDays) gt 365)) {
				return { "paymentErrors": [ "Keep members signed in for 1 to 365 days." ] };
			}

			// The home page in search results (2026-12-10): checked and saved first, so a value that's too long or structured data that
			// isn't valid JSON stops the whole save, with the reason. HomeSeo.save saves all five or none.
			if (len(arguments.homeSeoPosted)) {
				local.homeSeoResult = application.blog.getHomeSeo().save(
					title = arguments.homeSeoTitle,
					description = arguments.homeSeoDescription,
					jsonLd = arguments.homeSeoJsonLd);
				if (not local.homeSeoResult.success) {
					return { "settingErrors": [ local.homeSeoResult.errorMessage ] };
				}
			}

			// Set the value of the checkboxes
			if (len(arguments.useSsl)) {
				useSsl = true;
			} else {
				useSsl = false;
			}

			if (len(arguments.serverRewriteRuleInPlace)) {
				serverRewriteRuleInPlace = true;
			} else {
				serverRewriteRuleInPlace = false;
			}

			if (len(arguments.deferScriptsAndCss)) {
				deferScriptsAndCss = true;
			} else {
				deferScriptsAndCss = false;
			}

			if (len(arguments.minimizeCode)) {
				minimizeCode = true;
			} else {
				minimizeCode = false;
			}

			if (len(arguments.disableCache)) {
				disableCache = true;
			} else {
				disableCache = false;
			}

			if (len(arguments.kendoCommercial)) {
				kendoCommercial = true;
			} else {
				kendoCommercial = false;
			}

			if (len(arguments.deferKendoCommercialOnPublicSite)) {
				deferKendoCommercialOnPublicSite = true;
			} else {
				deferKendoCommercialOnPublicSite = false;
			}

			if (len(arguments.sendDiagnostics)) {
				sendDiagnostics = true;
			} else {
				sendDiagnostics = false;
			}

			if (len(arguments.enableVisitorLog)) {
				enableVisitorLog = true;
			} else {
				enableVisitorLog = false;
			}

			if (len(arguments.includeDisqus)) {
				includeDisqus = true;
			} else {
				includeDisqus = false;
			}

			if (len(arguments.includeGsap)) {
				includeGsap = true;
			} else {
				includeGsap = false;
			}

			transaction {

				// Update the options
				OptionDbObj = EntityLoadByPk("BlogOption", arguments.blogOptionId);
				// Set the checkbox values.
				OptionDbObj.setUseSsl(useSsl);
				OptionDbObj.setServerRewriteRuleInPlace(serverRewriteRuleInPlace);
				OptionDbObj.setDeferScriptsAndCss(deferScriptsAndCss);
				OptionDbObj.setMinimizeCode(minimizeCode);
				OptionDbObj.setDisableCache(disableCache);
				OptionDbObj.setEntriesPerBlogPage(arguments.entriesPerBlogPage);
				OptionDbObj.setKendoCommercial(kendoCommercial);
				OptionDbObj.setDeferKendoCommercialOnPublicSite(deferKendoCommercialOnPublicSite);
				OptionDbObj.setSendDiagnostics(sendDiagnostics);
				OptionDbObj.setLogVisitors(enableVisitorLog);
				OptionDbObj.setIncludeDisqus(includeDisqus);
				OptionDbObj.setIncludeGsap(includeGsap);
				OptionDbObj.setUseSsl(useSsl);
				// These are strings coming from textboxes.
				OptionDbObj.setJQueryCDNPath(arguments.jQueryCDNPath);
				OptionDbObj.setKendoFolderPath(arguments.kendoFolderPath);
				OptionDbObj.setMonthsToRetainVisitorLog(arguments.visitorLogMonths);
				OptionDbObj.setMonthsToRetainAdminLog(arguments.adminLogMonths);
				OptionDbObj.setGoogleAnalyticsString(arguments.googleAnalyticsString);
				if (arguments.analyticsConsentBannerOnForm eq "1") {
					application.events.setSetting(0, "analyticsConsentBanner", arguments.analyticsConsentBanner eq "1" ? "1" : "0");
				}
				OptionDbObj.setAddThisApiKey(arguments.addThisApiKey);
				OptionDbObj.setAddThisToolboxString(arguments.addThisToolboxString);
				OptionDbObj.setAddThisApiKey(arguments.addThisApiKey);
				OptionDbObj.setAzureMapsApiKey(arguments.azureMapsApiKey);
				OptionDbObj.setBingMapsApiKey(arguments.bingMapsApiKey);
				OptionDbObj.setDisqusBlogIdentifier(arguments.disqusBlogIdentifier);
				OptionDbObj.setDisqusApiKey(arguments.disqusApiKey);
				OptionDbObj.setDisqusApiSecret(arguments.disqusApiSecret);
				OptionDbObj.setDisqusAuthTokenKey(arguments.disqusAuthTokenKey);
				OptionDbObj.setDisqusAuthUrl(arguments.disqusAuthUrl);
				OptionDbObj.setDisqusAuthTokenUrl(arguments.disqusAuthTokenUrl);
				OptionDbObj.setDefaultImageQuality(val(arguments.defaultImageQuality));
				// Popular Blogs threshold (2026-10-31): a setting (Events.cfc), and the kept post count is dropped so it applies at once.
				if (isNumeric(arguments.popularPostsMinPosts)) {
					application.events.setSetting(0, "popularPostsMinPosts", max(0, min(1000, int(arguments.popularPostsMinPosts))));
					structDelete(application, "galaxieBlogPostCount");
				}
				/* The generated pictures' shapes and motion (11-03): settings, like the Popular Blogs threshold. The page caches are flushed
				below; changed shapes are new picture files, so the old ones are simply no longer used. */
				if (len(arguments.fallbackArtPosted)) {
					application.events.setSetting(0, "fallbackArtShapes", arguments.fallbackArtShapes eq "mixed" ? "mixed" : "straight");
					application.events.setSetting(0, "fallbackArtMotion", listFind("drift,shift,breathe", arguments.fallbackArtMotion) ? arguments.fallbackArtMotion : "");
					application.events.setSetting(0, "fallbackArtSpeed", listFind("slow,fast", arguments.fallbackArtSpeed) ? arguments.fallbackArtSpeed : "");
				}
				OptionDbObj.setVideoMaxFileSizeMB(val(arguments.videoMaxFileSizeMB));
				OptionDbObj.setNoImageFallbackMode(arguments.noImageFallbackMode);
				// 5.0: how post heroes are shown (Renderer.cfc getPostHeroStyle). The post pages are cleared below.
				OptionDbObj.setPostHeroStyle(listFind("classic,held,band,magazine,parallax", arguments.postHeroStyle) ? arguments.postHeroStyle : "classic");
				OptionDbObj.setHeroCarouselImageCount(val(arguments.heroCarouselImageCount));
				OptionDbObj.setHeroPoolDisplayMode(arguments.heroPoolDisplayMode);
				OptionDbObj.setReleasedPostEmailMode(arguments.releasedPostEmailMode eq "auto" ? "auto" : "prompt");
				OptionDbObj.setDate(application.blog.blogNow());
				// Save it
				EntitySave(OptionDbObj);

			}
			/* The running site's copies (2026-10-20): GreenSock decides whether scenes move, and the Azure Maps key whether the map windows
			open, without waiting for the blog to restart. */
			application.includeGsap = includeGsap;
			application.azureMapsApiKey = trim(arguments.azureMapsApiKey);
			// Visitor Logging takes effect now, not after a reinit (2026-10-28).
			application.logVisitors = enableVisitorLog;

			/* 2026-09-26: same class of bug as saveBlogSettings() (see its own comment on this exact fix) - this
			function loads and saves its own separate BlogOption entity instance (OptionDbObj, local-scoped),
			distinct from application.BlogOptionDbObj, the app-scoped singleton nearly every other part of the app
			actually reads from (eg. getDefaultImageQuality(), getVideoMaxFileSizeMB() - both used directly by
			uploadImage()/uploadVideo()). Without this, saving Blog Options here would write correctly to the
			database but leave every one of these ~30 settings looking unchanged anywhere else in the app until
			something unrelated happened to reload the cache. Re-point the cached singleton at a fresh copy
			immediately after a successful save, same as saveBlogSettings() now does. */
			application.BlogOptionDbObj = EntityLoadByPk("BlogOption", arguments.blogOptionId);

			// Clear the header files as the parent site name may have been updated
			thisDirectory = application.baseUrl & '/cache/header';
			// This filter will match all posts that use the postId
			thisFileNameOrFilter = 'topMenu';
			// Delete the files
			application.blog.flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);

			/* Flush every card-level cache (curatedBlogPosts, popularPosts) and every individual post page -
			this form saves ~30 unrelated settings at once (including NoImageFallbackMode/HeroCarouselImageCount/
			HeroImagePoolCarouselRef), and switching, say, 'pool' to 'generated' left every previously-cached page
			still showing the old carousel until its own 24-hour timeout, since nothing here invalidated them. A
			broad flush of both folders is simpler and safer than detecting exactly which setting changed, and
			cheap in practice since Blog Options is saved rarely. */
			thisDirectory = application.baseUrl & '/cache/cards';
			application.blog.flushGalaxieCacheFiles(thisDirectory,'');
			thisDirectory = application.baseUrl & '/cache/posts';
			application.blog.flushGalaxieCacheFiles(thisDirectory,'');

			// Payments (2026-10-14): validated above.
			if (len(arguments.paymentSettingsPosted)) {
				application.payments.saveSettings(local.paymentData);
			}
			// Search Engines (2026-11-11): IndexNow (turning it on makes the key file).
			if (len(arguments.indexNowPosted)) {
				application.blog.getIndexNow().setOn(arguments.indexNow eq "1");
				// Posts in the feed (2026-11-19), in the same section.
				if (isNumeric(arguments.feedPostCount)) { application.blog.setFeedPostCount(arguments.feedPostCount); }
			}
			// Admin Home (2026-11-11): what goes in each Up next spot (AdminHome.cfc checks each choice).
			if (len(arguments.upNextPosted)) {
				application.blog.getAdminHome().saveUpNextOrder(arguments.upNextCard1, arguments.upNextCard2, arguments.upNextCard3);
			}
			// Map requests a day (2026-12-24): MapRequests.cfc. Not sent by a Blog Options window opened before the update.
			if (len(trim(arguments.mapRequestsPerDay))) {
				application.events.setSetting(0, "mapRequestsPerDay", application.blog.mapRequests.cleanDailyLimit(arguments.mapRequestsPerDay));
				structDelete(application, "galaxieMapDailyLimit");
			}
			// Journeys' weather and place search (2026-12-26): Weather.cfc and PlaceSearch.cfc check each value. The usual address is kept as
			// nothing, so a later Galaxie can change it.
			if (len(arguments.placeSearchPosted)) {
				application.events.setSetting(0, "weatherRequestsPerDay", application.blog.weather.cleanDailyLimit(arguments.weatherRequestsPerDay));
				local.placeSearchUrl = application.blog.placeSearch.cleanAddress(arguments.placeSearchUrl);
				application.events.setSetting(0, "placeSearchUrl", local.placeSearchUrl eq application.blog.placeSearch.cleanAddress("") ? "" : local.placeSearchUrl);
			}
			// Live Updates (2026-11-07): on or off, and how often pages check (10 seconds to 10 minutes).
			if (len(arguments.liveUpdatesPosted)) {
				application.events.setSetting(0, "liveUpdates", arguments.liveUpdates eq "1" ? "1" : "0");
				application.events.setSetting(0, "liveUpdatesSeconds", isNumeric(arguments.liveUpdatesSeconds) ? max(10, min(600, int(arguments.liveUpdatesSeconds))) : 30);
				structDelete(application, "galaxieLiveUpdates");
			}
			// Visitor paths (2026-12-20): on or off, and after how many days without a visit an IP address is masked (0 never).
			if (len(arguments.visitorPathsPosted)) {
				application.blog.getVisitorPaths().saveSettings(arguments.visitorPaths eq "1", isNumeric(arguments.visitorPathsMaskDays) ? int(arguments.visitorPathsMaskDays) : 0);
			}
			// Sharing (2026-11-23): the share buttons under posts (Sharing.cfc cleans each value).
			if (len(arguments.sharePosted)) {
				application.blog.sharing.saveSettings(arguments.sharePosts eq "1", arguments.sharePages eq "1", arguments.shareNetworks, arguments.shareXHandle);
			}
			// Member accounts (2026-10-15): validated above.
			if (len(arguments.memberSettingsPosted)) {
				application.members.saveSettings(len(arguments.memberAccountsEnabled) gt 0, int(arguments.memberRememberDays));
			}
			// Error emails (2026-10-18): a nightly summary or an email for each new error.
			if (len(arguments.errorEmailMode)) {
				application.blog.getErrorDigest().saveSettings(arguments.errorEmailMode, isNumeric(arguments.errorDigestHour) ? arguments.errorDigestHour : 2);
				// The developer copy is saved with the error email settings: they are always sent, so an unchecked box (not sent) means off.
				application.events.setSetting(0, "developerCopy", arguments.developerCopy eq "1" ? "1" : "0");
				structDelete(application, "galaxieDeveloperCopy");
			}

			// Return the Id
			return OptionDbObj.getBlogOptionId();

		} // cfif application.Udf.isLoggedIn()

	}

	// ******************************************************************************************************
	//	Blog Settings
	// ******************************************************************************************************

	/* Test buttons in Blog Settings (2026-10-23, owner: "there is no validation if you put in a wrong credential"). Both try the
	values typed in the window, before they are saved; a blank password means the saved one, as saveBlogSettings does. */
	remote function testStripeKeys(required string csrfToken = "", string mode = "test", string publishableKey = "", string secretKey = "") returnformat="json" output="false"
			hint="The Test button in Blog Options > Payments (2026-10-23): Payments.cfc testKeys with the keys typed for one mode (a blank secret key means the saved one). Returns { success, lines: [{ ok, text }] }." {
		var response = { "success": false, "lines": [] };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			response = application.payments.testKeys(mode = arguments.mode, publishableKey = left(arguments.publishableKey, 300), secretKey = left(arguments.secretKey, 300));
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function testMailSettings(required string csrfToken = "", string mailServer = "", string mailUserName = "", string mailPassword = "", string blogEmail = "" hint="The test goes to, and comes from, this address.") returnformat="json" output="false"
			hint="Sends a short test email with the mail settings typed in Blog Settings, straight away (not through the mail spool), so a wrong server, user name or password shows its real error. Returns { success, message }." {
		var response = { "success": false, "message": "" };
		var address = trim(arguments.blogEmail);
		var password = arguments.mailPassword;
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			if (not isValid("email", address)) {
				response[ "message" ] = "Enter the Blog Email Address first: the test email is sent to it.";
			} else {
				if (not len(password)) {
					password = isNull(application.BlogDbObj.getBlogMailServerPassword()) ? "" : application.BlogDbObj.getBlogMailServerPassword();
				}
				try {
					if (len(trim(arguments.mailServer))) {
						cfmail(to=address, from=address, subject="Test email from #application.BlogDbObj.getBlogTitle()#", type="text",
							server=trim(arguments.mailServer), username=trim(arguments.mailUserName), password=password,
							spoolenable="false", timeout="20") {
							writeOutput("This is a test email from your blog's Blog Settings window. Your mail settings work.");
						}
					} else {
						// No mail server: the server's own mail settings (ColdFusion or Lucee Administrator) are used, as for every email.
						cfmail(to=address, from=address, subject="Test email from #application.BlogDbObj.getBlogTitle()#", type="text",
							spoolenable="false", timeout="20") {
							writeOutput("This is a test email from your blog's Blog Settings window. Your mail settings work.");
						}
					}
					try { application.blog.getEmailLog().add(to = address, subject = "Test email from #application.BlogDbObj.getBlogTitle()#", status = "Sent", kind = "Test"); } catch (any cfcatch) {}
					response[ "success" ] = true;
					response[ "message" ] = "Success! The mail server accepted a test email to #address#. Check that inbox (and the spam folder) in a minute.";
					// Mail works (2026-10-27): the menu shows Contact from now on (blog.cfc mailIsSetUp).
					try {
						application.events.setSetting(0, "mailTestPassed", "1");
						structDelete(application, "galaxieMailIsSetUp");
						application.blog.flushGalaxieCache(type = "all");
					} catch (any cfcatch) {}
				} catch (any cfcatch) {
					response[ "message" ] = "The mail server didn't accept it: " & left(trim(reReplace(cfcatch.message & " " & (cfcatch.detail ?: ""), "<[^>]*>", "", "all")), 500);
					try { application.blog.getEmailLog().add(to = address, subject = "Test email from #application.BlogDbObj.getBlogTitle()#", status = "Failed", kind = "Test", errorMessage = cfcatch.message); } catch (any innerError) {}
				}
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function testDatabaseSettings(required string csrfToken = "", string dsn = "", string dsnUserName = "", string dsnPassword = "") returnformat="json" output="false"
			hint="Connects to the database with the datasource name, user name and password typed in Blog Settings. Returns { success, message }." {
		var response = { "success": false, "message": "" };
		var options = {};
		var password = arguments.dsnPassword;
		var product = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			if (not len(trim(arguments.dsn))) {
				response[ "message" ] = "Enter the datasource name (DSN) first.";
			} else {
				if (not len(password)) {
					password = isNull(application.BlogDbObj.getBlogDsnPassword()) ? "" : application.BlogDbObj.getBlogDsnPassword();
				}
				options.datasource = trim(arguments.dsn);
				if (len(trim(arguments.dsnUserName))) {
					options.username = trim(arguments.dsnUserName);
					options.password = password;
				}
				try {
					try { queryExecute("SELECT 1 AS ok", {}, options); } catch (any noFromError) { queryExecute("SELECT 1 AS ok FROM SYSIBM.SYSDUMMY1", {}, options); } // Derby and Db2 (2026-12-21)
					// Which database it reached, when the driver says (cfdbinfo).
					try {
						if (structKeyExists(options, "username")) {
							cfdbinfo(type="version", datasource=options.datasource, username=options.username, password=options.password, name="local.version");
						} else {
							cfdbinfo(type="version", datasource=options.datasource, name="local.version");
						}
						// SQL Server's version already starts with its name.
						product = findNoCase(local.version.DATABASE_PRODUCTNAME, local.version.DATABASE_VERSION) ? trim(local.version.DATABASE_VERSION) : trim(local.version.DATABASE_PRODUCTNAME & " " & local.version.DATABASE_VERSION);
						product = trim(listFirst(product, chr(10)));
					} catch (any cfcatch) {}
					response[ "success" ] = true;
					response[ "message" ] = "Success! Connected through the '#options.datasource#' datasource" & (len(product) ? " (" & product & ")." : ".");
				} catch (any cfcatch) {
					response[ "message" ] = "Could not connect: " & left(trim(reReplace(cfcatch.message & " " & (cfcatch.detail ?: ""), "<[^>]*>", "", "all")), 500);
				}
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveBlogSettings(
		required any csrfToken = "" hint="Pass in the csrfToken",
		any blogId = "1",
		// Blog meta data
		required any blogName = "",
		required any blogTitle = "",
		required any blogDescription = "",
		required any blogUrl = "",
		any isProd = "",
		any blogMetaKeywords = "",
		// Parent site
		any parentSiteName = "",
		any parentSiteLink = "",
		// Time zone
		required any blogTimeZone = "",
		required any serverTimeZone = "",
		required any serverTimeZoneOffset = "",
		// Database
		required any dsn = "",
		required any dsnUserName = "",
		required any dsnPassword = "",
		// Mail server
		required any mailServer = "",
		required any mailusername = "",
		required any mailpassword = "",
		required any failTo = "",
		required any blogEmail = "",
		any ccEmailAddress = "",
		// Unused arguments needed to prevent a new CF related bug introduced with CF2023 update 14.
		any blogTimeZoneValue = "",
		any serverTimeZoneValue = ""
	) output="false" returnformat="json"
			hint="Updates the BlogSetting table" {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {

			// The password fields in Blog Settings start empty (2026-10-14): a blank field keeps the saved password.
			local.keepIniDsnPassword = not len(arguments.dsnPassword);
			if (not len(arguments.dsnPassword)) {
				arguments.dsnPassword = isNull(application.BlogDbObj.getBlogDsnPassword()) ? "" : application.BlogDbObj.getBlogDsnPassword();
			}
			if (not len(arguments.mailPassword)) {
				arguments.mailPassword = isNull(application.BlogDbObj.getBlogMailServerPassword()) ? "" : application.BlogDbObj.getBlogMailServerPassword();
			}

			// Note: we need to store the database connection credentials in the blog.ini file as well. This is needed as the database will not immediately be up and running when the blog is installed and we are using the ini file to store the credentials when we can't get them from the database
			setProfileString(application.iniFile, "default", "dsn", arguments.dsn);
			setProfileString(application.iniFile, "default", "username", arguments.dsnUserName);
			if (not local.keepIniDsnPassword) {
				setProfileString(application.iniFile, "default", "password", arguments.dsnPassword);
			}
			// Allow users to change the URL in the ini file as well
			setProfileString(application.iniFile, "default", "blogUrl", arguments.blogUrl);

			// Handle checkboxes
			if (len(arguments.isProd)) {
				isProd = true;
			} else {
				isProd = false;
			}

			transaction {

				// Update the options
				BlogDbObj = EntityLoadByPk("Blog", arguments.blogId);
				// Set blog meta data
				// For now, the blog name is an alias. It is not used yet. Eventually we will allow multiple blogs.
				BlogDbObj.setBlogName(application.blog.makeAlias(arguments.blogName));
				BlogDbObj.setBlogTitle(arguments.blogTitle);
				BlogDbObj.setBlogDescription(arguments.blogDescription);
				BlogDbObj.setBlogUrl(arguments.blogUrl);
				BlogDbObj.setIsProd(isProd);
				// This is an optional field.
				BlogDbObj.setBlogMetaKeywords(arguments.blogMetaKeywords);
				// Parent site (optional)
				BlogDbObj.setBlogParentSiteName(arguments.parentSiteName);
				BlogDbObj.setBlogParentSiteUrl(arguments.parentSiteLink);
				// Time zone
				BlogDbObj.setBlogTimeZone(arguments.blogTimeZone);
				BlogDbObj.setBlogServerTimeZone(arguments.serverTimeZone);
				BlogDbObj.setBlogServerTimeZoneOffset(arguments.serverTimeZoneOffset);
				// DSN (this is also saved in the ini file. See logic above)
				BlogDbObj.setBlogDsn(arguments.dsn);
				BlogDbObj.setBlogDsnUserName(arguments.dsnUserName);
				BlogDbObj.setBlogDsnPassword(arguments.dsnPassword);
				// Mail server settings
				BlogDbObj.setBlogMailServer(arguments.mailServer);
				// The menu's Contact depends on it (blog.cfc mailIsSetUp, 2026-10-27).
				structDelete(application, "galaxieMailIsSetUp");
				BlogDbObj.setBlogMailServerUserName(arguments.mailUserName);
				BlogDbObj.setBlogMailServerPassword(arguments.mailPassword);
				BlogDbObj.setBlogEmailFailToAddress(arguments.failTo);
				BlogDbObj.setBlogEmail(arguments.blogEmail);
				BlogDbObj.setCCEmailAddress(arguments.ccEmailAddress);
				// Date
				BlogDbObj.setDate(application.blog.blogNow());
				// Save it
				EntitySave(BlogDbObj);

			}

			/* 2026-09-26: this function loads and saves its own separate Blog entity instance (BlogDbObj,
			local-scoped) - completely distinct from application.BlogDbObj, the app-scoped singleton created once
			at startup (Application.cfc) that every other check in the app actually reads from (eg.
			utils.cfc's "is the blog email set up" guard before sending mail). Without this, a fresh install's
			first save here would correctly write the new email/mail server settings to the database, but
			application.BlogDbObj would keep returning blank/stale values for them - as if the save had silently
			failed - until something else happened to reload it (an ordinary page load appeared to, in testing,
			but that's incidental ORM behavior, not something this function should rely on). Re-point the cached
			singleton at a fresh copy immediately after a successful save so it's never stale for any other
			request. */
			application.BlogDbObj = entityLoadByPK("Blog", arguments.blogId);
			// A development site doesn't tell the search engines anything (2026-11-18): IndexNow goes off with Is Production.
			if (not isProd) {
				application.blog.getIndexNow().setOn(false);
			}

			return BlogDbObj.getBlogId();

		} // cfif application.Udf.isLoggedIn()

	}

	// ******************************************************************************************************
	//	Update DB
	// ******************************************************************************************************

	private any function getDatabaseUpdater(boolean fresh=false) output="false"
			hint="Returns the DatabaseUpdater. Application.cfc creates it when the application starts, but the application may have been running when new files were uploaded, so create it here if it is not there yet. Pass fresh to make a new one from the files on the server: the one made when the application started has the old release's code, and an update script may call a method that only the new release has." {

		var updaterComponentPath = "";

		if (arguments.fresh or not isDefined("application.databaseUpdater")) {
			if (len(application.baseProxyUrl) gt 0) {
				updaterComponentPath = application.baseComponentPath & ".models.DatabaseUpdater";
			} else {
				updaterComponentPath = "models.DatabaseUpdater";
			}
			application.databaseUpdater = createObject("component", updaterComponentPath).init(application.rootDirectoryPath, application.blogIniPath);
		}

		return application.databaseUpdater;

	}

	remote function databaseUpdateProgress(required any csrfToken = "") returnformat="json" output="false"
			hint="How far the database update is (2026-12-20): { success, running, percent, next, label, detail }. update.cfm and Blog Updates ask every second for their progress bar." {
		var response = { "success": false, "running": false, "percent": 0, "next": 0, "label": "", "detail": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		structAppend(response, getDatabaseUpdater().progress(), true);
		response[ "success" ] = true;
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function runDatabaseUpdate(required any csrfToken) output="false" returnFormat="json"
			hint="Brings the database up to the version of the code that was uploaded. See DatabaseUpdater.cfc and the scripts in /installer/updates/. This is run from the Blog Updates window on the administrative site." {

		// Set the default response object.
		response = {};

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {
			response = getDatabaseUpdater(fresh=true).run();
			// The cached html was made by the old files and data, so clear it after a successful update (the same as the Refresh Site button).
			if (response.success) {
				try {
					application.blog.flushGalaxieCache(type='all');
				} catch (any cfcatch) {}
			}
		} else {
			response = { "success": false, "message": "You must be logged in to update the database.", "log": [] };
		}

		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function saveBlogOptionAnimation(required string csrfToken = "", required string blogOptionId = "0", required string animationEffect, string animationOptions = "") returnformat="json" output="false"
			hint="Saves the site-wide default animation effect (+ its JSON options) picked in
			heroAnimationEditor.cfm's Choose Animation popup, opened from Blog Options' 'Configure Animation
			Defaults' button. Deliberately its own small endpoint rather than a call to saveBlogOptions() - see
			blog.cfc's saveBlogOptionAnimation() for why reusing that ~30-argument form save here would be
			unsafe. 2026-10-03: renamed from saveBlogOptionVanta/vantaEffect/vantaOptions while still
			dev-only/unmigrated." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {
			try {
				application.blog.posts.saveBlogOptionAnimation(blogOptionId=val(arguments.blogOptionId), animationEffect=arguments.animationEffect, animationOptions=arguments.animationOptions);
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function sendHelloNow(required string csrfToken = "", string sayHello = "false", string addToCfblogs = "false") returnformat="json" output="false"
			hint="Blog Options' Say hello (2026-11-04, owner): the Site Wizard's two opt-ins for a blog that is already running - a blog that was updated never saw the wizard's last screen. Sends the note with Setup.cfc sendHello. Returns { success, message, sentOn }." {
		var response = { "success": false, "message": "", "sentOn": "" };
		var hello = isBoolean(arguments.sayHello) and arguments.sayHello;
		var cfblogs = isBoolean(arguments.addToCfblogs) and arguments.addToCfblogs;
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			if (not hello and not cfblogs) {
				response[ "message" ] = "Check Say hello, Add my blog to cfblogs.org, or both, then press Send.";
			} else if (not application.blog.isProductionSite()) {
				response[ "message" ] = "This is set up as a development site, so nothing was sent. Check Is Production in Blog Settings first, when this is the blog people will read.";
			} else if (cfblogs and not isValid("email", application.BlogDbObj.getBlogEmail() ?: "")) {
				response[ "message" ] = "To be added to cfblogs.org, enter the Blog Email Address in Blog Settings first: it is how you will hear back.";
			} else if (application.blog.getSetup().sendHello(addToCfblogs = cfblogs)) {
				response[ "success" ] = true;
				response[ "sentOn" ] = dateFormat(application.blog.blogNow(), "mmmm d, yyyy");
				response[ "message" ] = "Sent. Thank you!" & (cfblogs ? " You will get an email at " & application.BlogDbObj.getBlogEmail() & " when your blog is on cfblogs.org." : "");
			} else {
				response[ "message" ] = "It could not be sent: galaxieblog.org did not answer. Please try again later.";
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveSetup(
		required string csrfToken = "",
		required string step = "",
		string title = "",
		string description = "",
		string email = "",
		string timeZone = "",
		string themeAlias = "",
		string logo = "",
		string social = "",
		string hasName = "true",
		string themeName = "false" hint="The logo leaves the site name to the theme (2026-10-26; Setup.cfc saveLogo).",
		string sayHello = "false" hint="finish: tell Galaxie Blog's author this blog is running (2026-10-31; Setup.cfc sendHello). Only when the owner checks it.",
		string addToCfblogs = "false" hint="finish: also ask to be added to cfblogs.org (sends the feed and the owner's email).",
		string firstName = "",
		string lastName = "",
		string biography = "",
		string aboutSite = "",
		string facebookUrl = "",
		string linkedInUrl = "",
		string instagramUrl = "",
		string twitterUrl = "",
		string layout = "",
		string heroStyle = "classic",
		string welcomePost = "false",
		string aboutPage = "false",
		string contactForm = "false",
		string footer = "" hint="Site Wizard's footer: simple, blurb or none (2026-10-20).",
		string photo = "" hint="A new profile photo as a data URL.",
		string footerMode = "same" hint="The footer logo: same, upload or none (2026-10-21).",
		string footerLogo = "" hint="An uploaded footer logo as a data URL."
	) returnformat="json" output="false"
			hint="The Site Wizard (admin/setup.cfm, 5.0): saves one screen - step = site, testEmail, look, logo, about, home, starter or finish - through models/Setup.cfc. Only for someone who may change the blog's settings (EditServerSetting)." {

		var response = { "success": false, "errorMessage": "" };
		var setup = "";
		var result = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {
			setup = application.blog.getSetup();
			try {
				switch (arguments.step) {
					case "site": setup.saveSite(arguments.title, arguments.description, arguments.email, arguments.timeZone); break;
					case "testEmail": setup.sendTestEmail(arguments.email); break;
					case "look": setup.saveLook(arguments.themeAlias); break;
					case "logo":
						result = setup.saveLogo(arguments.logo, arguments.social, isBoolean(arguments.hasName) and arguments.hasName, arguments.footerMode, arguments.footerLogo,
							isBoolean(arguments.themeName) and arguments.themeName);
						response[ "logo" ] = result.logo;
						break;
					case "about":
						setup.saveAbout(arguments.firstName, arguments.lastName, arguments.biography, arguments.aboutSite,
							arguments.facebookUrl, arguments.linkedInUrl, arguments.instagramUrl, arguments.twitterUrl, arguments.photo);
						break;
					case "home": setup.saveHome(arguments.layout, arguments.heroStyle, arguments.footer); break;
					case "starter":
						setup.saveStarter(isBoolean(arguments.welcomePost) and arguments.welcomePost, isBoolean(arguments.aboutPage) and arguments.aboutPage, isBoolean(arguments.contactForm) and arguments.contactForm);
						// Their ids and addresses, for the next screen's previews and the Done screen's Edit links (2026-10-20).
						local.starterLinks = setup.starterLinks();
						response[ "welcomePostId" ] = local.starterLinks.welcomePostId; response[ "welcomeUrl" ] = local.starterLinks.welcomeUrl;
						response[ "aboutPageId" ] = local.starterLinks.aboutPageId; response[ "aboutUrl" ] = local.starterLinks.aboutUrl;
						break;
					case "finish":
						setup.finish();
						// Say hello / cfblogs (2026-10-31): only when checked, and never a reason for Done to fail.
						if ((isBoolean(arguments.sayHello) and arguments.sayHello) or (isBoolean(arguments.addToCfblogs) and arguments.addToCfblogs)) {
							try { setup.sendHello(addToCfblogs = isBoolean(arguments.addToCfblogs) and arguments.addToCfblogs); } catch (any cfcatch) {}
						}
						break;
					default: throw(type="GalaxieBlog.Setup", message="Unknown setup step.");
				}
				response[ "success" ] = true;
				response[ "stepsDone" ] = application.BlogOptionDbObj.getSetupStepsDone() ?: "";
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Setup" ? errorText(cfcatch.message) : "This step could not be saved: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function updateDb(any blogVersion = "", required any csrfToken) output="false" returnFormat="json"
			hint="Kept for the update instructions that come from the update site. The database is now updated by the scripts in /installer/updates/, in order, using the version that is saved in the database, so the arguments are not used." {

		return runDatabaseUpdate(csrfToken=arguments.csrfToken);

	}

}
