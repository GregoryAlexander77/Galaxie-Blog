<cfcomponent displayName="NotificationLog" output="false" hint="The notification log (2026-11-16, owner: 'these can be very useful when debugging'): every notification the blog sent - when, to whom, what kind, the words the person saw, and what caused it. Written by blog.cfc adminActivity (admins) and Members.cfc tellMember and the member sign-ins (members); shown in the admin's Notification Log window (128) with Export to Excel. One table, made on first use like EmailLog.cfc; kept for 90 days. Used through blog.cfc getNotificationLog(). The words are the same as the ones the pages show (includes/templates/tailEndScripts.cfm for admins, common/js/members.js for members): change both together.">

<cfset variables.keepDays = 90>
<!--- The admin users and what they may get, read again at most every 10 minutes: a notification shouldn't cost a query per user. --->
<cfset variables.adminCacheMinutes = 10>

<cffunction name="addForAdmins" access="public" returntype="void" output="false" hint="Records an admin notification (blog.cfc adminActivity). Never throws: a log that can't be written must not stop anything.">
	<cfargument name="data" type="struct" required="true">
	<cfset var words = "">
	<cfset var to = "">
	<cftry>
		<cfset words = adminWords(arguments.data)>
		<cfset to = adminsWhoGet(toString(arguments.data.kind ?: ""))>
		<cfset write(
			audience = "Admins",
			sentTo = arrayToList(to, ", "),
			kind = toString(arguments.data.kind ?: ""),
			title = words[1],
			message = words[2],
			cause = causeOf(arguments.data),
			status = statusFor(arrayLen(to) ? "" : "No admin gets this kind (turned off in Notification Preferences, or their role can't open its window)")
		)>
		<cfcatch type="any">
			<cflog file="galaxieBlogErrors" type="warning" text="Notification log not written: #cfcatch.message#">
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="addForMember" access="public" returntype="void" output="false" hint="Records a member notification (Members.cfc tellMember, and the 'You're signed in' after a member signs in).">
	<cfargument name="name" type="string" required="true">
	<cfargument name="email" type="string" required="true">
	<cfargument name="data" type="struct" required="true">
	<cfset var words = "">
	<cftry>
		<cfset words = memberWords(arguments.data, arguments.name)>
		<cfset write(
			audience = "Member",
			sentTo = trim(arguments.name & (len(trim(arguments.email)) ? " (" & trim(arguments.email) & ")" : "")),
			kind = toString(arguments.data.kind ?: ""),
			title = words[1],
			message = words[2],
			cause = toString(arguments.data.name ?: ""),
			status = statusFor("")
		)>
		<cfcatch type="any">
			<cflog file="galaxieBlogErrors" type="warning" text="Notification log not written: #cfcatch.message#">
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="getRows" access="public" returntype="array" output="false" hint="The newest notifications first, at most 5,000 (everything kept is 90 days). Each row: NotificationLogId, Sent, Audience, SentTo, Kind, Title, Message, Cause, Status, Page.">
	<cfset var q = "">
	<cfset var rows = []>
	<cfset ensureTable()>
	<cfset q = queryExecute("SELECT NotificationLogId, Sent, Audience, SentTo, Kind, Title, Message, Cause, Status, Page FROM NotificationLog WHERE BlogRef = :blogId ORDER BY Sent DESC, NotificationLogId DESC",
		{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" } }, { maxrows: 5000 })>
	<cfloop query="q">
		<!--- Quoted keys keep their case on Adobe ColdFusion (the grids read them by name). --->
		<cfset arrayAppend(rows, {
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
		})>
	</cfloop>
	<cfreturn rows>
</cffunction>

<!--- The words: the same as tailEndScripts.cfm (admins) and members.js (members). --->
<cffunction name="adminWords" access="private" returntype="array" output="false" hint="[title, message]">
	<cfargument name="event" type="struct" required="true">
	<cfset var e = arguments.event>
	<cfset var kind = toString(e.kind ?: "")>
	<cfset var on = len(toString(e.postTitle ?: "")) ? " " & chr(8220) & e.postTitle & chr(8221) : "">
	<cfset var who = len(toString(e.name ?: "")) ? e.name : "Someone">
	<cfset var n = 0>
	<cfset var kinds = 0>
	<cfswitch expression="#kind#">
		<cfcase value="comment">
			<cfset var approved = isBoolean(e.approved ?: "") and e.approved>
			<cfreturn [approved ? "New comment" : "New comment to approve", who & " commented on" & on & "." & (approved ? "" : " It's waiting for your approval.")]>
		</cfcase>
		<cfcase value="follow">
			<cfreturn ["New follower", (len(toString(e.name ?: "")) ? e.name : (len(toString(e.email ?: "")) ? e.email : "Someone")) & " will get the new comments on" & on & "."]>
		</cfcase>
		<cfcase value="subscriber">
			<cfreturn ["New subscriber", (len(toString(e.email ?: "")) ? e.email : "Someone") & " subscribed to " & (len(on) ? mid(on, 2, len(on)) : "the blog") & "."]>
		</cfcase>
		<cfcase value="postEmail">
			<cfset n = val(e.count ?: 0)>
			<cfreturn ["Post emailed", (len(on) ? mid(on, 2, len(on)) : "A post") & " was emailed to " & n & (n eq 1 ? " subscriber." : " subscribers.")]>
		</cfcase>
		<cfcase value="accessRequest">
			<cfreturn ["Access requested", (len(toString(e.name ?: "")) ? e.name : (len(toString(e.email ?: "")) ? e.email : "A member")) & " asked to read" & on & ". Add them in Member Groups."]>
		</cfcase>
		<cfcase value="cfblogs">
			<cfreturn ["On cfblogs", "Your post" & on & " is on cfblogs.org."]>
		</cfcase>
		<cfcase value="booking">
			<cfset var pending = isBoolean(e.pending ?: "") and e.pending>
			<cfreturn [pending ? "New booking to approve" : "New booking", who & " booked " & (len(toString(e.what ?: "")) ? e.what : "a time") & (len(toString(e.when ?: "")) ? " for " & e.when : "") & "." & (pending ? " It's waiting for your approval." : "")]>
		</cfcase>
		<cfcase value="signup">
			<cfset n = val(e.count ?: 1)>
			<cfreturn ["Event sign-up", who & " signed up for" & on & (n gt 1 ? ", for " & n & " people." : ".")]>
		</cfcase>
		<cfcase value="order">
			<cfset n = val(e.count ?: 0)>
			<cfreturn ["New order", who & " ordered " & n & (n eq 1 ? " item" : " items") & (len(toString(e.total ?: "")) ? ", " & e.total : "") & "."]>
		</cfcase>
		<cfcase value="form">
			<cfreturn ["Form message", "A new message" & (len(toString(e.what ?: "")) ? " from the " & e.what & " form" : "") & (len(toString(e.name ?: "")) ? " from " & e.name : "") & "."]>
		</cfcase>
		<cfcase value="errors">
			<cfset n = max(1, val(e.count ?: 1))>
			<cfset kinds = max(1, val(e.kinds ?: 1))>
			<cfreturn [n eq 1 ? "An error" : n & " errors",
				(n gt 1 and kinds eq 1 ? "The same error " & n & " times: " : (n gt 1 ? kinds & " different errors. The newest: " : "")) & toString(e.latest ?: "") & " See the Error Log."]>
		</cfcase>
	</cfswitch>
	<cfreturn [kind, serializeJSON(e)]>
</cffunction>

<cffunction name="memberWords" access="private" returntype="array" output="false" hint="[title, message]">
	<cfargument name="event" type="struct" required="true">
	<cfargument name="memberName" type="string" required="true">
	<cfset var e = arguments.event>
	<cfset var on = len(toString(e.postTitle ?: "")) ? " " & chr(8220) & e.postTitle & chr(8221) : "">
	<cfset var who = len(toString(e.name ?: "")) ? e.name : "Someone">
	<cfswitch expression="#toString(e.kind ?: '')#">
		<cfcase value="reply"><cfreturn ["New reply", who & " replied to your comment on" & on & "."]></cfcase>
		<cfcase value="newComment"><cfreturn ["New comment", who & " commented on" & on & "."]></cfcase>
		<cfcase value="approved"><cfreturn ["Comment approved", "Your comment on" & on & " is on the page now."]></cfcase>
		<cfcase value="bookingApproved"><cfreturn ["Booking approved", "Your " & (len(toString(e.what ?: "")) ? e.what : "booking") & (len(toString(e.when ?: "")) ? " on " & e.when : "") & " was approved."]></cfcase>
		<cfcase value="orderShipped"><cfreturn ["Order shipped", "Your order is on its way."]></cfcase>
		<cfcase value="signedIn"><cfreturn ["You're signed in", "Signed in as " & arguments.memberName & "."]></cfcase>
	</cfswitch>
	<cfreturn [toString(e.kind ?: ""), serializeJSON(e)]>
</cffunction>

<cffunction name="kindLabel" access="private" returntype="string" output="false" hint="The kind in words, for the grid and the export.">
	<cfargument name="kind" type="string" required="true">
	<cfset var labels = { "comment": "Comment", "follow": "Follower", "subscriber": "Subscriber", "postEmail": "Post emailed", "cfblogs": "cfblogs",
		"booking": "Booking", "signup": "Event sign-up", "order": "Order", "form": "Form message", "errors": "Errors",
		"reply": "Reply", "newComment": "New comment", "approved": "Comment approved", "bookingApproved": "Booking approved",
		"orderShipped": "Order shipped", "signedIn": "Signed in", "accessRequest": "Access requested" }>
	<cfreturn structKeyExists(labels, arguments.kind) ? labels[arguments.kind] : arguments.kind>
</cffunction>

<cffunction name="causeOf" access="private" returntype="string" output="false" hint="Who caused it, when the notification says: the visitor's name, else their email.">
	<cfargument name="e" type="struct" required="true">
	<cfif len(toString(arguments.e.name ?: ""))><cfreturn arguments.e.name></cfif>
	<cfreturn toString(arguments.e.email ?: "")>
</cffunction>

<cffunction name="statusFor" access="private" returntype="string" output="false" hint="Whether anyone could see it: only pages open at the time show a notification, and only with Live Updates on.">
	<cfargument name="problem" type="string" required="true">
	<cfset var live = { on: true }>
	<cftry><cfset live = application.blog.getLiveUpdates()><cfcatch type="any"></cfcatch></cftry>
	<cfif not (live.on ?: true)><cfreturn "Not shown: Live Updates is off (Blog Options)"></cfif>
	<cfif len(arguments.problem)><cfreturn "Not shown: " & arguments.problem></cfif>
	<cfreturn "Sent to open pages">
</cffunction>

<cffunction name="adminsWhoGet" access="private" returntype="array" output="false" hint="The names of the active admin users who get this kind: their role may get it, and they haven't turned it off.">
	<cfargument name="kind" type="string" required="true">
	<cfset var settings = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.NotificationSettings" : "common.cfc.NotificationSettings").init()>
	<cfset var kindStruct = "">
	<cfset var k = "">
	<cfset var admin = "">
	<cfset var names = []>
	<cfloop array="#settings.getKinds()#" index="k">
		<cfif k.key eq arguments.kind><cfset kindStruct = k></cfif>
	</cfloop>
	<cfif not isStruct(kindStruct)><cfreturn names></cfif>
	<cfloop array="#adminUsers()#" index="admin">
		<cfif settings.mayGet(kindStruct, admin.capabilities, admin.roles) and not arrayFindNoCase(settings.getOff(admin.userId), arguments.kind)>
			<cfset arrayAppend(names, admin.name)>
		</cfif>
	</cfloop>
	<cfreturn names>
</cffunction>

<cffunction name="adminUsers" access="private" returntype="array" output="false" hint="[{ userId, name, roles, capabilities }] for the active users with a role, kept for a few minutes.">
	<cfset var q = "">
	<cfset var list = []>
	<cfset var roles = "">
	<cfif structKeyExists(variables, "adminCache") and dateDiff("n", variables.adminCache.read, now()) lt variables.adminCacheMinutes>
		<cfreturn variables.adminCache.users>
	</cfif>
	<cfset q = queryExecute("SELECT UserId, UserName, FullName, DisplayName FROM Users WHERE BlogRef = :blogId AND Active = :yes ORDER BY UserId",
		{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }, yes: { value: 1, cfsqltype: "cf_sql_bit" } })>
	<cfloop query="q">
		<cfset roles = application.blog.getUserBlogRoles(q.UserName, "roleList")>
		<cfif len(roles)>
			<cfset arrayAppend(list, {
				userId: q.UserId,
				name: len(trim(q.DisplayName)) ? trim(q.DisplayName) : (len(trim(q.FullName)) ? trim(q.FullName) : q.UserName),
				roles: roles,
				capabilities: application.blog.getCapabilitiesByRole(roles, "capabilityList")
			})>
		</cfif>
	</cfloop>
	<cfset variables.adminCache = { read: now(), users: list }>
	<cfreturn list>
</cffunction>

<cffunction name="currentPage" access="private" returntype="string" output="false" hint="The address that caused it, without the query string (it can hold a sign-in token); a ProxyController call keeps its method.">
	<cfset var page = "">
	<cfif structKeyExists(cgi, "http_x_original_url") and len(cgi.http_x_original_url)>
		<cfset page = cgi.http_x_original_url>
	<cfelseif structKeyExists(cgi, "request_uri") and len(cgi.request_uri)>
		<cfset page = cgi.request_uri>
	<cfelse>
		<cfset page = cgi.script_name & cgi.path_info>
	</cfif>
	<cfset page = listFirst(page, "?")>
	<cfif structKeyExists(url, "method") and isSimpleValue(url.method)>
		<cfset page = page & "?method=" & reReplace(url.method, "[^A-Za-z0-9_]", "", "all")>
	<cfelseif structKeyExists(form, "method") and isSimpleValue(form.method)>
		<cfset page = page & "?method=" & reReplace(form.method, "[^A-Za-z0-9_]", "", "all")>
	</cfif>
	<cfreturn page>
</cffunction>

<cffunction name="write" access="private" returntype="void" output="false">
	<cfargument name="audience" type="string" required="true">
	<cfargument name="sentTo" type="string" required="true">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="title" type="string" required="true">
	<cfargument name="message" type="string" required="true">
	<cfargument name="cause" type="string" required="true">
	<cfargument name="status" type="string" required="true">
	<cfset ensureTable()>
	<cfset queryExecute("INSERT INTO NotificationLog (BlogRef, Sent, Audience, SentTo, Kind, Title, Message, Cause, Status, Page) VALUES (:blogId, :sent, :audience, :sentTo, :kind, :title, :message, :cause, :status, :page)", {
		blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
		<!--- The blog's time zone, like the Email Log. --->
		sent: { value: application.blog.blogNow(), cfsqltype: "cf_sql_timestamp" },
		audience: { value: left(arguments.audience, 20), cfsqltype: "cf_sql_varchar" },
		sentTo: { value: left(arguments.sentTo, 1000), cfsqltype: "cf_sql_varchar" },
		kind: { value: left(arguments.kind, 40), cfsqltype: "cf_sql_varchar" },
		title: { value: left(arguments.title, 200), cfsqltype: "cf_sql_varchar" },
		message: { value: left(arguments.message, 1000), cfsqltype: "cf_sql_varchar" },
		cause: { value: left(arguments.cause, 200), cfsqltype: "cf_sql_varchar" },
		status: { value: left(arguments.status, 200), cfsqltype: "cf_sql_varchar" },
		page: { value: left(currentPage(), 500), cfsqltype: "cf_sql_varchar" }
	})>
	<cfset pruneDaily()>
</cffunction>

<!--- Rows older than 90 days go, at most once a day. --->
<cffunction name="pruneDaily" access="private" returntype="void" output="false">
	<cfset var today = dateFormat(application.blog.blogNow(), "yyyy-mm-dd")>
	<cfif (variables.prunedOn ?: "") eq today><cfreturn></cfif>
	<cfset variables.prunedOn = today>
	<cfset queryExecute("DELETE FROM NotificationLog WHERE BlogRef = :blogId AND Sent < :cutoff", {
		blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
		cutoff: { value: dateAdd("d", -variables.keepDays, application.blog.blogNow()), cfsqltype: "cf_sql_timestamp" } })>
</cffunction>

<cffunction name="ensureTable" access="private" returntype="void" output="false" hint="Creates the NotificationLog table the first time it's needed, once per application start.">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "tableReady")>
		<cfreturn>
	</cfif>
	<cflock name="galaxieNotificationLog_#application.applicationName#" type="exclusive" timeout="30">
		<cfif not structKeyExists(variables, "tableReady")>
			<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
			<!--- createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see AdminNotes.cfc). --->
			<cfif not len(application.databaseType ?: "")>
				<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
			</cfif>
			<cfset updater.createTableIfMissing("NotificationLog", {
				sqlServer: "CREATE TABLE NotificationLog (NotificationLogId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Sent DATETIME NOT NULL, Audience NVARCHAR(20) NOT NULL, SentTo NVARCHAR(1000) NULL, Kind NVARCHAR(40) NULL, Title NVARCHAR(200) NULL, Message NVARCHAR(1000) NULL, Cause NVARCHAR(200) NULL, Status NVARCHAR(200) NULL, Page NVARCHAR(500) NULL)",
				mySql: "CREATE TABLE NotificationLog (NotificationLogId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Sent DATETIME NOT NULL, Audience VARCHAR(20) NOT NULL, SentTo VARCHAR(1000) NULL, Kind VARCHAR(40) NULL, Title VARCHAR(200) NULL, Message VARCHAR(1000) NULL, Cause VARCHAR(200) NULL, Status VARCHAR(200) NULL, Page VARCHAR(500) NULL, INDEX (Sent)) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE NotificationLog (NotificationLogId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Sent TIMESTAMP NOT NULL, Audience VARCHAR(20) NOT NULL, SentTo VARCHAR(1000) NULL, Kind VARCHAR(40) NULL, Title VARCHAR(200) NULL, Message VARCHAR(1000) NULL, Cause VARCHAR(200) NULL, Status VARCHAR(200) NULL, Page VARCHAR(500) NULL)"
			})>
			<cfset variables.tableReady = true>
		</cfif>
	</cflock>
</cffunction>

</cfcomponent>
