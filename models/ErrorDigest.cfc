component displayName="ErrorDigest" output="false" hint="Error emails (2026-10-18): one summary email a night instead of one email per new error. Created on first use by blog.cfc getErrorDigest() (application.errorDigest). Settings are kept in BlogEventSetting under post 0 (Events.cfc getSetting/setSetting): errorEmailMode (daily | immediate), errorDigestHour (0-23, blog time), errorDigestLastSent, errorDigestLastId. Turning error emails off altogether is still Blog Options' Send Diagnostics checkbox. The summary is sent by the first page view after the summary time (see maybeSend) - not by a scheduled task, which ColdFusion's outbound network policy can silently block." {

	// 2026-11-21: converted from tags to script (no change in what it does).

	variables.burstWindowMinutes = 10;
	variables.burstThreshold = 100;
	variables.burstAlertEveryHours = 6;
	variables.maxRows = 25;
	// Messages that are almost always bots asking for things that don't exist. They are shown as one line at the end of the summary.
	variables.botPatterns = "File not found|could not be found|for CFSQLTYPE|is required but was not passed|Invalid characters|Invalid construct|The value .* cannot be converted to a number";

	//*****************************************************************************************************
	//		Settings
	//******************************************************************************************************

	public string function mode() output="false" hint="'daily' (default) or 'immediate'." {
		if (not structKeyExists(application, "errorEmailMode")) {
			application.errorEmailMode = setting("errorEmailMode", "daily");
			if (not listFind("daily,immediate", application.errorEmailMode)) {
				application.errorEmailMode = "daily";
			}
		}
		return application.errorEmailMode;
	}

	public numeric function digestHour() output="false" hint="The hour (0-23, the blog's time zone) after which the nightly summary is sent. Default 2 AM." {
		var hour = setting("errorDigestHour", "2");
		return (isNumeric(hour) and hour gte 0 and hour lte 23) ? int(hour) : 2;
	}

	public void function saveSettings(required string mode, required numeric hour) output="false" {
		application.events.setSetting(0, "errorEmailMode", listFind("daily,immediate", arguments.mode) ? arguments.mode : "daily");
		application.events.setSetting(0, "errorDigestHour", min(23, max(0, int(arguments.hour))));
		structDelete(application, "errorEmailMode");
		structDelete(application, "errorDigestNextCheck");
	}

	// The type of "default" is set in the comment below: Adobe ColdFusion reads "required string default" as an argument named "string" (default is a keyword there), and Lucee reads "required default type=""string""" as an argument named "type" (2026-11-21).
	/**
	 * @default.type string
	 */
	private string function setting(required string name, required default) output="false" {
		try {
			return application.events.getSetting(0, arguments.name, arguments.default);
		} catch (any cfcatch) {
			return arguments.default;
		}
	}

	//*****************************************************************************************************
	//		Called for every error
	//******************************************************************************************************

	public boolean function isBurst() output="false"
			hint="Counts every error, new or known. True once when there are more than burstThreshold errors within burstWindowMinutes (the site may be broken), and then not again for burstAlertEveryHours - so even with a daily summary, a real outage still sends one email right away." {
		var alert = false;
		lock name="galaxieErrorBurst_#application.applicationName#" type="exclusive" timeout="5" {
			if (not structKeyExists(application, "errorBurst") or dateDiff("n", application.errorBurst.started, now()) gte variables.burstWindowMinutes) {
				application.errorBurst = { started: now(), count: 0, lastAlert: structKeyExists(application, "errorBurst") ? application.errorBurst.lastAlert : "" };
			}
			application.errorBurst.count++;
			if (application.errorBurst.count gte variables.burstThreshold
				and (not isDate(application.errorBurst.lastAlert) or dateDiff("h", application.errorBurst.lastAlert, now()) gte variables.burstAlertEveryHours)) {
				application.errorBurst.lastAlert = now();
				alert = true;
			}
		}
		return alert;
	}

	public void function sendBurstAlert(required string errorMessage, required string errorUrl) output="false" {
		var body = "<p><b>" & variables.burstThreshold & " or more errors in the last " & variables.burstWindowMinutes & " minutes.</b> The site may be having a problem right now.</p>"
			& "<p>The latest one: " & encodeForHtml(arguments.errorMessage) & "<br>at " & encodeForHtml(arguments.errorUrl) & "</p>"
			& "<p>You'll get this at most once every " & variables.burstAlertEveryHours & " hours. The details will be in tonight's summary, and in the "
			& "<a href=""" & application.blogHostUrl & "/admin/"">Error Log</a>.</p>";
		sendEmail("Galaxie Blog: many errors right now", "Many errors right now", body);
	}

	//*****************************************************************************************************
	//		The nightly summary
	//******************************************************************************************************

	public void function maybeSend() output="false"
			hint="Called on every page view. Almost always returns at once (one date compare in memory). After the summary time, the first page view sends the summary in its own thread, so the visitor doesn't wait." {
		var nowBlog = "";
		var due = "";
		var lastSent = "";
		if (structKeyExists(application, "errorDigestNextCheck") and now() lt application.errorDigestNextCheck) {
			return;
		}
		// Look again in 5 minutes at the earliest, whatever happens below.
		application.errorDigestNextCheck = dateAdd("n", 5, now());
		if (mode() neq "daily" or not application.sendDiagnostics) {
			return;
		}
		nowBlog = application.blog.blogNow();
		due = createDateTime(year(nowBlog), month(nowBlog), day(nowBlog), digestHour(), 0, 0);
		lastSent = setting("errorDigestLastSent", "");
		if (nowBlog lt due or (isDate(lastSent) and parseDateTime(lastSent) gte due)) {
			return;
		}
		lock name="galaxieErrorDigest_#application.applicationName#" type="exclusive" timeout="1" throwontimeout="false" {
			// Someone else may have sent it while this request waited.
			lastSent = setting("errorDigestLastSent", "");
			if (isDate(lastSent) and parseDateTime(lastSent) gte due) {
				return;
			}
			// Mark it sent first, so a failure can't turn into an email on every page view.
			application.events.setSetting(0, "errorDigestLastSent", dateTimeFormat(nowBlog, "yyyy-mm-dd HH:nn:ss"));
		}
		thread action="run" name="galaxieErrorDigest_#createUUID()#" since="#lastSent#" {
			try {
				send(attributes.since);
			} catch (any cfcatch) {
				cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Error summary could not be sent: #cfcatch.message#");
			}
		}
	}

	public struct function send(string since="") output="false"
			hint="Builds and sends the summary of the errors since 'since' (blog time; default the last 24 hours). Returns { errors, distinct, sent }. Also used by Blog Options' 'Send a summary now'." {
		var nowBlog = application.blog.blogNow();
		var fromDate = isDate(arguments.since) ? parseDateTime(arguments.since) : dateAdd("h", -24, nowBlog);
		var lastId = val(setting("errorDigestLastId", "0"));
		var rows = "";
		var previous = "";
		var snapshot = {};
		var items = [];
		var bots = { count: 0, distinct: 0 };
		var item = "";
		var delta = 0;
		var total = 0;
		var newCount = 0;
		var maxId = lastId;
		var body = "";
		var shown = 0;
		var i = 0;
		var result = { errors: 0, distinct: 0, sent: false };

		ensureCountTable();
		rows = queryExecute("SELECT ErrorLogId, ErrorType, ErrorMessage, ErrorTemplate, ErrorLine, ErrorURL, NumErrors, #application.sqlDate# FROM ErrorLog WHERE #application.sqlDate# >= :since ORDER BY ErrorLogId",
			{ since = { value = fromDate, cfsqltype = "cf_sql_timestamp" } });
		if (rows.recordCount) {
			previous = queryExecute("SELECT ErrorLogRef, NumErrors FROM ErrorDigestCount WHERE ErrorLogRef >= :firstId", { firstId = { value = rows.ErrorLogId[1], cfsqltype = "cf_sql_integer" } });
			for (i = 1; i lte previous.recordCount; i++) {
				snapshot[previous.ErrorLogRef[i]] = previous.NumErrors[i];
			}
		}

		for (i = 1; i lte rows.recordCount; i++) {
			delta = val(rows.NumErrors[i]) - (structKeyExists(snapshot, rows.ErrorLogId[i]) ? snapshot[rows.ErrorLogId[i]] : 0);
			maxId = max(maxId, rows.ErrorLogId[i]);
			if (delta lte 0) {
				continue;
			}
			total += delta;
			// Bots: by the message, and (2026-11-04) Lucee's missing page errors (missinginclude), whose message the patterns miss.
			if (isBotError(rows.ErrorMessage[i], rows.ErrorType[i])) {
				bots.count += delta;
				bots.distinct++;
			} else {
				arrayAppend(items, {
					id: rows.ErrorLogId[i], isNew: rows.ErrorLogId[i] gt lastId, count: delta, total: val(rows.NumErrors[i]),
					message: rows.ErrorMessage[i], template: rows.ErrorTemplate[i], line: rows.ErrorLine[i], url: rows.ErrorURL[i], last: rows.Date[i]
				});
				if (rows.ErrorLogId[i] gt lastId) { newCount++; }
			}
		}

		// New errors first, then the most frequent.
		arraySort(items, function(a, b) {
			if (a.isNew neq b.isNew) { return a.isNew ? -1 : 1; }
			return b.count - a.count;
		});
		result.errors = total;
		result.distinct = arrayLen(items) + bots.distinct;

		if (total gt 0) {
			// The whitespace written here is the same as the tag version's cfsavecontent wrote.
			savecontent variable="body" {
				writeOutput("
			<p><b>#numberFormat(total)# error#total eq 1 ? '' : 's'#</b> (#result.distinct# different) since #dateTimeFormat(fromDate, 'mmm d, h:nn tt')#");
				if (newCount) { writeOutput(", <b>#newCount# new</b>"); }
				writeOutput(".</p>
			");
				if (arrayLen(items)) {
					writeOutput("
			<table cellpadding=""6"" cellspacing=""0"" border=""1"" style=""border-collapse: collapse; width: 100%; font-size: 14px;"">
				<tr><th align=""left"">Error</th><th align=""right"">Times</th><th align=""left"">Last</th></tr>
				");
					for (item in items) {
						writeOutput("
					");
						shown++;
						writeOutput("
					");
						if (shown gt variables.maxRows) { break; }
						writeOutput("
					<tr valign=""top"">
						<td>");
						if (item.isNew) { writeOutput("<b>NEW</b> - "); }
						writeOutput("#encodeForHtml(left(item.message, 300))#
							<br><small>#encodeForHtml(listLast(item.template, '\/'))#");
						if (len(item.line)) { writeOutput(" line #encodeForHtml(item.line)#"); }
						writeOutput(" - #encodeForHtml(left(item.url, 120))#</small></td>
						<td align=""right"">#numberFormat(item.count)#");
						if (item.total gt item.count) { writeOutput("<br><small>(#numberFormat(item.total)# in all)</small>"); }
						writeOutput("</td>
						<td>#isDate(item.last) ? dateTimeFormat(item.last, 'mmm d, h:nn tt') : ''#</td>
					</tr>
				");
					}
					writeOutput("
			</table>
			");
					if (arrayLen(items) gt variables.maxRows) { writeOutput("<p>And #arrayLen(items) - variables.maxRows# more.</p>"); }
					writeOutput("
			");
				}
				writeOutput("
			");
				if (bots.count) {
					writeOutput("
			<p>#numberFormat(bots.count)# more from #bots.distinct# kind#bots.distinct eq 1 ? '' : 's'# of request that look like bots probing for files and pages that don't exist (not found, bad values in the address). Usually nothing to do.</p>
			");
				}
				writeOutput("
			<p>All the details, with stack traces, are in the <a href=""#application.blogHostUrl#/admin/"">Error Log</a>. You get this summary once a night at most, and only when there were errors; change it in Blog Options.</p>
		");
			}
			result.sent = sendEmail("Galaxie Blog: #numberFormat(total)# error#total eq 1 ? '' : 's'#" & (newCount ? ", #newCount# new" : ""), "Errors since #dateTimeFormat(fromDate, 'mmm d')#", body, arrayLen(items) gt 0);
		}

		// Remember the counts, so the next summary only counts what happened after this one.
		for (i = 1; i lte rows.recordCount; i++) {
			queryExecute("DELETE FROM ErrorDigestCount WHERE ErrorLogRef = :id", { id = { value = rows.ErrorLogId[i], cfsqltype = "cf_sql_integer" } });
			queryExecute("INSERT INTO ErrorDigestCount (ErrorLogRef, NumErrors) VALUES (:id, :n)", { id = { value = rows.ErrorLogId[i], cfsqltype = "cf_sql_integer" }, n = { value = val(rows.NumErrors[i]), cfsqltype = "cf_sql_integer" } });
		}
		application.events.setSetting(0, "errorDigestLastId", maxId);
		return result;
	}

	//*****************************************************************************************************
	//		Helpers
	//******************************************************************************************************

	public boolean function isBotError(required string message, string type="") output="false" hint="Whether an error looks like a bot probing for files and pages that don't exist, or sending bad values (2026-11-04): the same test the summary uses to count them apart. Those never go to the developer." {
		return arguments.type eq "missinginclude" or reFindNoCase(variables.botPatterns, arguments.message) gt 0;
	}

	private boolean function sendEmail(
		required string subject,
		required string title,
		required string body,
		boolean toDeveloper=true hint="false: the owner only (a summary of nothing but bot probes)."
	) output="false" hint="Same recipients as the single error emails: the blog's email, and developerEmail from galaxie.ini.cfm when the owner ticked Send a copy to Galaxie Blog's developer (Blog Options, 2026-11-04)." {
		var recipients = "";
		var blogEmail = trim(application.BlogDbObj.getBlogEmail());
		var emailBody = "";
		// mail() stops the request when the blog email address has not been set up.
		if (not len(blogEmail)) {
			return false;
		}
		recipients = blogEmail;
		if (arguments.toDeveloper and application.blog.developerCopyOn()
			and len(trim(application.developerEmailAddress ?: "")) and not listFindNoCase(recipients, trim(application.developerEmailAddress))) {
			recipients = listAppend(recipients, trim(application.developerEmailAddress));
		}
		emailBody = createObject("component", application.rendererComponentPath).renderEmail(email = recipients, emailTitle = arguments.title, emailTitleLink = application.blogHostUrl & "/admin/", emailBody = arguments.body);
		createObject("component", application.utilsComponentPath).mail(to = recipients, subject = arguments.subject, body = emailBody);
		return true;
	}

	private void function ensureCountTable() output="false" hint="Creates the ErrorDigestCount table (each error's count at the last summary) the first time it is needed, once per application start." {
		var updater = "";
		if (structKeyExists(variables, "countTableReady")) {
			return;
		}
		updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
		// createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see People.cfc ensureTable).
		if (not len(application.databaseType ?: "")) {
			application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
		}
		updater.createTableIfMissing("ErrorDigestCount", {
			sqlServer: "CREATE TABLE ErrorDigestCount (ErrorLogRef INT NOT NULL PRIMARY KEY, NumErrors INT NOT NULL)",
			mySql: "CREATE TABLE ErrorDigestCount (ErrorLogRef INT NOT NULL PRIMARY KEY, NumErrors INT NOT NULL) DEFAULT CHARSET=utf8mb4",
			postgre: "CREATE TABLE ErrorDigestCount (ErrorLogRef INT NOT NULL PRIMARY KEY, NumErrors INT NOT NULL)"
		});
		variables.countTableReady = true;
	}

}
