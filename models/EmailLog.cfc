/*
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayName="EmailLog" output="false" hint="The email sent log (5.0.x, 2026-10-31, owner): what the blog sent - when, to whom, what kind, the subject, and whether it went to the mail server or failed. Never the message itself, so never a sign-in link. Written by org/camden/blog/utils.cfc mail() for every email; shown in the admin's Email Log window (118). One table, made on first use like AdminNotes.cfc; kept for 90 days. Used through blog.cfc getEmailLog()." {

// What sent it: the function that called utils.cfc mail(), in words. A function not listed here shows its own name.
variables.kinds = {
	"sendPostEmailToSubscribers": "New post",
	"addComment": "Comment",
	"saveComment": "Comment",
	"postCommentSubscribe": "Comment or contact",
	"updateCommentViaJsGrid": "Comment approved",
	"updateCommentViaKendoGrid": "Comment approved",
	"sendCommentReplyEmail": "Comment reply",
	"subscribe": "Subscription",
	"emailWebFormSubmission": "Form",
	"sendRsvpEmails": "Event sign-up",
	"sendSignInEmail": "Member sign-in link",
	"sendMessage": "Message",
	"saveUser": "New user",
	"saveErrorLog": "Error",
	"sendEmail": "Error summary",
	"sendTestEmail": "Test",
	"sendSettingsTestEmail": "Test"
};
// A sendOneEmail is a booking's or an order's, told apart by the component.
variables.kindsByTemplate = { "Bookings.cfc": "Booking", "Shop.cfc": "Shop order", "newBlogHello.cfm": "New blog note" };
variables.keepDays = 90;

public void function add(required string to, required string subject, required string status hint="Sent or Failed.", string kind="" hint="Empty: worked out from the function that sent it.", string errorMessage="") output="false" hint="Records one email. Never throws: a log that can't be written must not stop the email." {
	try {
		ensureTable();
		queryExecute("INSERT INTO EmailLog (BlogRef, Sent, ToAddress, Subject, Kind, Status, ErrorMessage) VALUES (:blogId, :sent, :toAddress, :subject, :kind, :status, :errorMessage)", {
			blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
			/* The blog's time zone (2026-11-11), like the visitor, error and admin logs: now() is the server's clock, which on
			a server set to UTC showed an email sent at 3:33 PM Pacific as 11:33 PM. */
			sent: { value: application.blog.blogNow(), cfsqltype: "cf_sql_timestamp" },
			toAddress: { value: left(trim(arguments.to), 500), cfsqltype: "cf_sql_varchar" },
			subject: { value: left(trim(arguments.subject), 300), cfsqltype: "cf_sql_varchar" },
			kind: { value: left(len(arguments.kind) ? arguments.kind : kindOfCaller(), 60), cfsqltype: "cf_sql_varchar" },
			status: { value: left(arguments.status, 20), cfsqltype: "cf_sql_varchar" },
			errorMessage: { value: left(arguments.errorMessage, 500), cfsqltype: "cf_sql_varchar" }
		});
		pruneDaily();
	} catch (any cfcatch) {
		cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Email log not written: #cfcatch.message#");
	}
}

public array function getRows() output="false" hint="The newest emails first, at most 5,000 (everything kept is 90 days). Each row: EmailLogId, Sent, ToAddress, Kind, Subject, Status, ErrorMessage." {
	var q = "";
	var rows = [];
	ensureTable();
	q = queryExecute("SELECT EmailLogId, Sent, ToAddress, Kind, Subject, Status, ErrorMessage FROM EmailLog WHERE BlogRef = :blogId ORDER BY Sent DESC, EmailLogId DESC",
		{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" } }, { maxrows: 5000 });
	cfloop(query="q") {
		// Quoted keys keep their case on Adobe ColdFusion (the grids read them by name).
		arrayAppend(rows, {
			"EmailLogId": q.EmailLogId,
			"Sent": q.Sent,
			"ToAddress": toString(q.ToAddress),
			"Kind": toString(q.Kind),
			"Subject": toString(q.Subject),
			"Status": toString(q.Status),
			"ErrorMessage": toString(q.ErrorMessage)
		});
	}
	return rows;
}

// What called utils.cfc mail(): the first function on the call stack that isn't mail() itself.
private string function kindOfCaller() output="false" {
	var frame = "";
	var template = "";
	var functionName = "";
	try {
		for (frame in callStackGet()) {
			template = getFileFromPath(frame.template ?: "");
			functionName = frame.function ?: "";
			if (template eq "EmailLog.cfc" or (template eq "utils.cfc" and functionName eq "mail")) { continue; }
			if (structKeyExists(variables.kindsByTemplate, template)) { return variables.kindsByTemplate[template]; }
			if (structKeyExists(variables.kinds, functionName)) { return variables.kinds[functionName]; }
			return len(functionName) ? functionName : reReplaceNoCase(template, "\.cf[cm]$", "");
		}
	} catch (any cfcatch) {
	}
	return "";
}

// Rows older than 90 days go, at most once a day.
private void function pruneDaily() output="false" {
	var today = dateFormat(application.blog.blogNow(), "yyyy-mm-dd");
	if ((variables.prunedOn ?: "") eq today) { return; }
	variables.prunedOn = today;
	queryExecute("DELETE FROM EmailLog WHERE BlogRef = :blogId AND Sent < :cutoff", {
		blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
		cutoff: { value: dateAdd("d", -variables.keepDays, application.blog.blogNow()), cfsqltype: "cf_sql_timestamp" } });
}

private void function ensureTable() output="false" hint="Creates the EmailLog table the first time it's needed, once per application start." {
	var updater = "";
	if (structKeyExists(variables, "tableReady")) {
		return;
	}
	lock name="galaxieEmailLog_#application.applicationName#" type="exclusive" timeout="30" {
		if (not structKeyExists(variables, "tableReady")) {
			updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
			// createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see AdminNotes.cfc).
			if (not len(application.databaseType ?: "")) {
				application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
			}
			updater.createTableIfMissing("EmailLog", {
				sqlServer: "CREATE TABLE EmailLog (EmailLogId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Sent DATETIME NOT NULL, ToAddress NVARCHAR(500) NULL, Subject NVARCHAR(300) NULL, Kind NVARCHAR(60) NULL, Status NVARCHAR(20) NOT NULL, ErrorMessage NVARCHAR(500) NULL)",
				mySql: "CREATE TABLE EmailLog (EmailLogId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Sent DATETIME NOT NULL, ToAddress VARCHAR(500) NULL, Subject VARCHAR(300) NULL, Kind VARCHAR(60) NULL, Status VARCHAR(20) NOT NULL, ErrorMessage VARCHAR(500) NULL, INDEX (Sent)) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE EmailLog (EmailLogId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Sent TIMESTAMP NOT NULL, ToAddress VARCHAR(500) NULL, Subject VARCHAR(300) NULL, Kind VARCHAR(60) NULL, Status VARCHAR(20) NOT NULL, ErrorMessage VARCHAR(500) NULL)"
			});
			variables.tableReady = true;
		}
	}
}

}
