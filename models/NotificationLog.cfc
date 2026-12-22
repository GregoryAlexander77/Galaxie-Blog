component displayName="NotificationLog" output="false" hint="The notification log (2026-11-16, owner: 'these can be very useful when debugging'): every notification the blog sent - when, to whom, what kind, the words the person saw, and what caused it. Written by blog.cfc adminActivity (admins) and Members.cfc tellMember and the member sign-ins (members); shown in the admin's Notification Log window (128) with Export to Excel. One table, made on first use like EmailLog.cfc; kept for 90 days. Used through blog.cfc getNotificationLog(). The words are the same as the ones the pages show (includes/templates/tailEndScripts.cfm for admins, assets/js/members.js for members): change both together." {

	// 2026-11-21: converted from tags to script (no change in what it does).

	variables.keepDays = 90;
	// The admin users and what they may get, read again at most every 10 minutes: a notification shouldn't cost a query per user.
	variables.adminCacheMinutes = 10;

	public void function addForAdmins(required struct data) output="false" hint="Records an admin notification (blog.cfc adminActivity). Never throws: a log that can't be written must not stop anything." {
		var words = "";
		var to = "";
		try {
			words = adminWords(arguments.data);
			to = adminsWhoGet(toString(arguments.data.kind ?: ""));
			write(
				audience = "Admins",
				sentTo = arrayToList(to, ", "),
				kind = toString(arguments.data.kind ?: ""),
				title = words[1],
				message = words[2],
				cause = causeOf(arguments.data),
				status = statusFor(arrayLen(to) ? "" : "No admin gets this kind (turned off in Notification Preferences, or their role can't open its window)")
			);
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Notification log not written: #cfcatch.message#");
		}
	}

	public void function addForMember(required string name, required string email, required struct data) output="false" hint="Records a member notification (Members.cfc tellMember, and the 'You're signed in' after a member signs in)." {
		var words = "";
		try {
			words = memberWords(arguments.data, arguments.name);
			write(
				audience = "Member",
				sentTo = trim(arguments.name & (len(trim(arguments.email)) ? " (" & trim(arguments.email) & ")" : "")),
				kind = toString(arguments.data.kind ?: ""),
				title = words[1],
				message = words[2],
				cause = toString(arguments.data.name ?: ""),
				status = statusFor("")
			);
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Notification log not written: #cfcatch.message#");
		}
	}

	public array function getRows() output="false" hint="The newest notifications first, at most 5,000 (everything kept is 90 days). Each row: NotificationLogId, Sent, Audience, SentTo, Kind, Title, Message, Cause, Status, Page." {
		var q = "";
		var rows = [];
		ensureTable();
		q = queryExecute("SELECT NotificationLogId, Sent, Audience, SentTo, Kind, Title, Message, Cause, Status, Page FROM NotificationLog WHERE BlogRef = :blogId ORDER BY Sent DESC, NotificationLogId DESC",
			{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" } }, { maxrows: 5000 });
		cfloop(query="q") {
			// Quoted keys keep their case on Adobe ColdFusion (the grids read them by name).
			arrayAppend(rows, {
				"NotificationLogId": q.NotificationLogId,
				"Sent": q.Sent,
				"Audience": toString(q.Audience),
				"SentTo": toString(q.SentTo),
				"Kind": kindLabel(toString(q.Kind)),
				"Title": toString(q.Title),
				"Message": toString(q.Message),
				"Cause": toString(q.Cause),
				"Status": toString(q.Status),
				"Page": toString(q.Page)
			});
		}
		return rows;
	}

	public struct function adminWordsFor(required struct data) output="false" hint="The title and message an admin notification shows: { title, message } (2026-11-23: the webhook events send them too). Never throws." {
		var words = [];
		try {
			words = adminWords(arguments.data);
			return { "title": toString(words[1]), "message": toString(words[2]) };
		} catch (any cfcatch) {
			return { "title": "", "message": "" };
		}
	}

	// The words: the same as tailEndScripts.cfm (admins) and members.js (members).
	private array function adminWords(required struct event) output="false" hint="[title, message]" {
		var e = arguments.event;
		var kind = toString(e.kind ?: "");
		var on = len(toString(e.postTitle ?: "")) ? " " & chr(8220) & e.postTitle & chr(8221) : "";
		var who = len(toString(e.name ?: "")) ? e.name : "Someone";
		var n = 0;
		var kinds = 0;
		switch (kind) {
			case "comment":
				var approved = isBoolean(e.approved ?: "") and e.approved;
				return [approved ? "New comment" : "New comment to approve", who & " commented on" & on & "." & (approved ? "" : " It's waiting for your approval.")];
			case "follow":
				return ["New follower", (len(toString(e.name ?: "")) ? e.name : (len(toString(e.email ?: "")) ? e.email : "Someone")) & " will get the new comments on" & on & "."];
			case "subscriber":
				return ["New subscriber", (len(toString(e.email ?: "")) ? e.email : "Someone") & " subscribed to " & (len(on) ? mid(on, 2, len(on)) : "the blog") & "."];
			case "postEmail":
				n = val(e.count ?: 0);
				return ["Post emailed", (len(on) ? mid(on, 2, len(on)) : "A post") & " was emailed to " & n & (n eq 1 ? " subscriber." : " subscribers.")];
			case "accessRequest":
				return ["Access requested", (len(toString(e.name ?: "")) ? e.name : (len(toString(e.email ?: "")) ? e.email : "A member")) & " asked to read" & on & ". Add them in Member Groups."];
			case "webhookFailing":
				return ["A webhook isn't getting through", "The webhook " & chr(8220) & (e.name ?: "") & chr(8221) & " to " & (e.host ?: "another service") & " has failed for a day. See Integrations."];
			case "pluginOff":
				return ["A plugin was turned off", "The plugin " & chr(8220) & (e.name ?: "") & chr(8221) & " failed when the blog started, so it was turned off. See Plugins."];
			case "pluginNotice":
				return [len(toString(e.title ?: "")) ? e.title : "A notice from a plugin", toString(e.message ?: "")];
			case "release":
				return [len(toString(e.title ?: "")) ? e.title : "Release approval", toString(e.message ?: "")];
			case "cfblogs":
				return ["On cfblogs", "Your post" & on & " is on cfblogs.org."];
			case "booking":
				var pending = isBoolean(e.pending ?: "") and e.pending;
				return [pending ? "New booking to approve" : "New booking", who & " booked " & (len(toString(e.what ?: "")) ? e.what : "a time") & (len(toString(e.when ?: "")) ? " for " & e.when : "") & "." & (pending ? " It's waiting for your approval." : "")];
			case "signup":
				n = val(e.count ?: 1);
				return ["Event sign-up", who & " signed up for" & on & (n gt 1 ? ", for " & n & " people." : ".")];
			case "order":
				n = val(e.count ?: 0);
				return ["New order", who & " ordered " & n & (n eq 1 ? " item" : " items") & (len(toString(e.total ?: "")) ? ", " & e.total : "") & "."];
			case "form":
				return ["Form message", "A new message" & (len(toString(e.what ?: "")) ? " from the " & e.what & " form" : "") & (len(toString(e.name ?: "")) ? " from " & e.name : "") & "."];
			case "errors":
				n = max(1, val(e.count ?: 1));
				kinds = max(1, val(e.kinds ?: 1));
				return [n eq 1 ? "An error" : n & " errors",
					(n gt 1 and kinds eq 1 ? "The same error " & n & " times: " : (n gt 1 ? kinds & " different errors. The newest: " : "")) & toString(e.latest ?: "") & " See the Error Log."];
		}
		return [kind, serializeJSON(e)];
	}

	private array function memberWords(required struct event, required string memberName) output="false" hint="[title, message]" {
		var e = arguments.event;
		var on = len(toString(e.postTitle ?: "")) ? " " & chr(8220) & e.postTitle & chr(8221) : "";
		var who = len(toString(e.name ?: "")) ? e.name : "Someone";
		switch (toString(e.kind ?: '')) {
			case "reply": return ["New reply", who & " replied to your comment on" & on & "."];
			case "newComment": return ["New comment", who & " commented on" & on & "."];
			case "approved": return ["Comment approved", "Your comment on" & on & " is on the page now."];
			case "bookingApproved": return ["Booking approved", "Your " & (len(toString(e.what ?: "")) ? e.what : "booking") & (len(toString(e.when ?: "")) ? " on " & e.when : "") & " was approved."];
			case "orderShipped": return ["Order shipped", "Your order is on its way."];
			case "signedIn": return ["You're signed in", "Signed in as " & arguments.memberName & "."];
		}
		return [toString(e.kind ?: ""), serializeJSON(e)];
	}

	private string function kindLabel(required string kind) output="false" hint="The kind in words, for the grid and the export." {
		var labels = { "comment": "Comment", "follow": "Follower", "subscriber": "Subscriber", "postEmail": "Post emailed", "cfblogs": "cfblogs",
			"booking": "Booking", "signup": "Event sign-up", "order": "Order", "form": "Form message", "errors": "Errors",
			"reply": "Reply", "newComment": "New comment", "approved": "Comment approved", "bookingApproved": "Booking approved",
			"orderShipped": "Order shipped", "signedIn": "Signed in", "accessRequest": "Access requested", "webhookFailing": "Webhook failing", "pluginOff": "Plugin turned off", "pluginNotice": "Plugin", "release": "Release approval" };
		return structKeyExists(labels, arguments.kind) ? labels[arguments.kind] : arguments.kind;
	}

	private string function causeOf(required struct e) output="false" hint="Who caused it, when the notification says: the visitor's name, else their email." {
		if (len(toString(arguments.e.name ?: ""))) { return arguments.e.name; }
		return toString(arguments.e.email ?: "");
	}

	private string function statusFor(required string problem) output="false" hint="Whether anyone could see it: only pages open at the time show a notification, and only with Live Updates on." {
		var live = { on: true };
		try { live = application.blog.visitors.getLiveUpdates(); } catch (any cfcatch) {}
		if (not (live.on ?: true)) { return "Not shown: Live Updates is off (Blog Options)"; }
		if (len(arguments.problem)) { return "Not shown: " & arguments.problem; }
		return "Sent to open pages";
	}

	private array function adminsWhoGet(required string kind) output="false" hint="The names of the active admin users who get this kind: their role may get it, and they haven't turned it off." {
		var settings = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.NotificationSettings" : "models.NotificationSettings").init();
		var kindStruct = "";
		var k = "";
		var admin = "";
		var names = [];
		for (k in settings.getKinds()) {
			if (k.key eq arguments.kind) { kindStruct = k; }
		}
		if (not isStruct(kindStruct)) { return names; }
		for (admin in adminUsers()) {
			if (settings.mayGet(kindStruct, admin.capabilities, admin.roles) and not arrayFindNoCase(settings.getOff(admin.userId), arguments.kind)) {
				arrayAppend(names, admin.name);
			}
		}
		return names;
	}

	private array function adminUsers() output="false" hint="[{ userId, name, roles, capabilities }] for the active users with a role, kept for a few minutes." {
		var q = "";
		var list = [];
		var roles = "";
		if (structKeyExists(variables, "adminCache") and dateDiff("n", variables.adminCache.read, now()) lt variables.adminCacheMinutes) {
			return variables.adminCache.users;
		}
		q = queryExecute("SELECT UserId, UserName, FullName, DisplayName FROM Users WHERE BlogRef = :blogId AND Active = :yes ORDER BY UserId",
			{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }, yes: { value: 1, cfsqltype: "cf_sql_bit" } });
		cfloop(query="q") {
			roles = application.blog.users.getUserBlogRoles(q.UserName, "roleList");
			if (len(roles)) {
				arrayAppend(list, {
					userId: q.UserId,
					name: len(trim(q.DisplayName)) ? trim(q.DisplayName) : (len(trim(q.FullName)) ? trim(q.FullName) : q.UserName),
					roles: roles,
					capabilities: application.blog.users.getCapabilitiesByRole(roles, "capabilityList")
				});
			}
		}
		variables.adminCache = { read: now(), users: list };
		return list;
	}

	private string function currentPage() output="false" hint="The address that caused it, without the query string (it can hold a sign-in token); a ProxyController call keeps its method." {
		var page = "";
		if (structKeyExists(cgi, "http_x_original_url") and len(cgi.http_x_original_url)) {
			page = cgi.http_x_original_url;
		} else if (structKeyExists(cgi, "request_uri") and len(cgi.request_uri)) {
			page = cgi.request_uri;
		} else {
			page = cgi.script_name & cgi.path_info;
		}
		page = listFirst(page, "?");
		if (structKeyExists(url, "method") and isSimpleValue(url.method)) {
			page = page & "?method=" & reReplace(url.method, "[^A-Za-z0-9_]", "", "all");
		} else if (structKeyExists(form, "method") and isSimpleValue(form.method)) {
			page = page & "?method=" & reReplace(form.method, "[^A-Za-z0-9_]", "", "all");
		}
		return page;
	}

	private void function write(
		required string audience,
		required string sentTo,
		required string kind,
		required string title,
		required string message,
		required string cause,
		required string status
	) output="false" {
		ensureTable();
		queryExecute("INSERT INTO NotificationLog (BlogRef, Sent, Audience, SentTo, Kind, Title, Message, Cause, Status, Page) VALUES (:blogId, :sent, :audience, :sentTo, :kind, :title, :message, :cause, :status, :page)", {
			blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
			// The blog's time zone, like the Email Log.
			sent: { value: application.blog.blogNow(), cfsqltype: "cf_sql_timestamp" },
			audience: { value: left(arguments.audience, 20), cfsqltype: "cf_sql_varchar" },
			sentTo: { value: left(arguments.sentTo, 1000), cfsqltype: "cf_sql_varchar" },
			kind: { value: left(arguments.kind, 40), cfsqltype: "cf_sql_varchar" },
			title: { value: left(arguments.title, 200), cfsqltype: "cf_sql_varchar" },
			message: { value: left(arguments.message, 1000), cfsqltype: "cf_sql_varchar" },
			cause: { value: left(arguments.cause, 200), cfsqltype: "cf_sql_varchar" },
			status: { value: left(arguments.status, 200), cfsqltype: "cf_sql_varchar" },
			page: { value: left(currentPage(), 500), cfsqltype: "cf_sql_varchar" }
		});
		pruneDaily();
	}

	// Rows older than 90 days go, at most once a day.
	private void function pruneDaily() output="false" {
		var today = dateFormat(application.blog.blogNow(), "yyyy-mm-dd");
		if ((variables.prunedOn ?: "") eq today) { return; }
		variables.prunedOn = today;
		queryExecute("DELETE FROM NotificationLog WHERE BlogRef = :blogId AND Sent < :cutoff", {
			blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
			cutoff: { value: dateAdd("d", -variables.keepDays, application.blog.blogNow()), cfsqltype: "cf_sql_timestamp" } });
	}

	private void function ensureTable() output="false" hint="Creates the NotificationLog table the first time it's needed, once per application start." {
		var updater = "";
		if (structKeyExists(variables, "tableReady")) {
			return;
		}
		lock name="galaxieNotificationLog_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(variables, "tableReady")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				// createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see AdminNotes.cfc).
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("NotificationLog", {
					sqlServer: "CREATE TABLE NotificationLog (NotificationLogId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Sent DATETIME NOT NULL, Audience NVARCHAR(20) NOT NULL, SentTo NVARCHAR(1000) NULL, Kind NVARCHAR(40) NULL, Title NVARCHAR(200) NULL, Message NVARCHAR(1000) NULL, Cause NVARCHAR(200) NULL, Status NVARCHAR(200) NULL, Page NVARCHAR(500) NULL)",
					mySql: "CREATE TABLE NotificationLog (NotificationLogId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Sent DATETIME NOT NULL, Audience VARCHAR(20) NOT NULL, SentTo VARCHAR(1000) NULL, Kind VARCHAR(40) NULL, Title VARCHAR(200) NULL, Message VARCHAR(1000) NULL, Cause VARCHAR(200) NULL, Status VARCHAR(200) NULL, Page VARCHAR(500) NULL, INDEX (Sent)) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE NotificationLog (NotificationLogId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Sent TIMESTAMP NOT NULL, Audience VARCHAR(20) NOT NULL, SentTo VARCHAR(1000) NULL, Kind VARCHAR(40) NULL, Title VARCHAR(200) NULL, Message VARCHAR(1000) NULL, Cause VARCHAR(200) NULL, Status VARCHAR(200) NULL, Page VARCHAR(500) NULL)"
				});
				variables.tableReady = true;
			}
		}
	}

}
