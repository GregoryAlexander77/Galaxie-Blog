<cfcomponent displayName="AdminHome" output="false" hint="The admin home's Up next row (5.0, 2026-10-20): what needs the owner now, most important first. Used by includes/templates/admin/index.cfm; blog.cfc getAdminHome().">

<!---
	Order (owner, 2026-10-20): finish setting up the site, bookings waiting for an OK, comments waiting, the update, new sign-ups
	and form answers, new errors, a recent draft, a post going out soon. New errors jump to the top when the site looks broken
	(one error 20 or more times in the last hour).

	Errors count only new KINDS since the person last opened the Error Log (owner): a message not seen before then. Opening the
	Error Log (window 59) records the time (markErrorsSeen).

	Each suggestion can be hidden with its x until something new happens: hide() keeps the suggestion's signature (its count and
	newest id), and it shows again once the signature changes. Per user, kept as settings in BlogEventSetting (Events.cfc
	getSetting / setSetting, post 0), like the ready-made forms were.
--->

<cffunction name="settingKey" access="private" returntype="string" output="false">
	<cfargument name="name" type="string" required="true">
	<cfreturn arguments.name & ":" & val(session.userId ?: 0)>
</cffunction>

<cffunction name="getHidden" access="private" returntype="struct" output="false">
	<cfset var raw = "">
	<cftry>
		<cfset raw = application.events.getSetting(0, settingKey("upNextHidden"), "{}")>
		<cfcatch type="any"><cfreturn {}></cfcatch>
	</cftry>
	<cfif isJSON(raw)>
		<cfset raw = deserializeJSON(raw)>
		<cfif isStruct(raw)><cfreturn raw></cfif>
	</cfif>
	<cfreturn {}>
</cffunction>

<!---
	Up next refreshes itself (5.0, owner 2026-10-28). The admin home asks once a minute, and when its tab comes back into view, for
	upNextSignature(): a short fingerprint of the Up next cards this person would see now. It is worked out with the same
	getSuggestions() that draws them (with the lists the page last used for them, kept in the session), and kept for a minute per
	person, so open admin tabs cost at most one round of those queries a minute. changed() - called when a comment is added and
	when a new kind of error is logged - forgets every kept fingerprint, so those show at the next check. When the fingerprint
	differs from the page's, the page redraws its Up next row (admin/index.cfm). Ready for more events in later versions.
	2026-11-04 (owner: "when I update the blog, the finish updating card should go away"): whether the database needs updating is
	worked out now, not taken from when the page was drawn; and the page also asks, with fresh, as soon as its last admin window
	closes, so what was just done there (an update, a post, a setting) shows at once instead of within a minute or two.
--->
<cffunction name="signatureOf" access="public" returntype="string" output="false" hint="The fingerprint of a list of Up next suggestions.">
	<cfargument name="suggestions" type="array" required="true">
	<cfset var parts = []>
	<cfset var s = {}>
	<cfloop array="#arguments.suggestions#" index="s">
		<cfset arrayAppend(parts, (s.kind ?: "") & "|" & (s.label ?: "") & "|" & (s.detail ?: "") & "|" & (s.signature ?: ""))>
	</cfloop>
	<cfreturn left(hash(arrayToList(parts, chr(10)), "MD5"), 12)>
</cffunction>

<cffunction name="goingOutDay" access="private" returntype="string" output="false" hint="today, tomorrow or the weekday a scheduled post goes out, by calendar date in the blog's time zone (dateDiff counted 24 hours, so an evening before a morning post said today, owner 2026-11-18).">
	<cfargument name="postDate" type="date" required="true">
	<cfargument name="blogTime" type="date" required="true">
	<cfset var days = dateDiff("d", createDate(year(arguments.blogTime), month(arguments.blogTime), day(arguments.blogTime)), createDate(year(arguments.postDate), month(arguments.postDate), day(arguments.postDate)))>
	<cfif days lte 0><cfreturn "today"></cfif>
	<cfif days eq 1><cfreturn "tomorrow"></cfif>
	<cfreturn dateFormat(arguments.postDate, "dddd")>
</cffunction>

<cffunction name="shortText" access="private" returntype="string" output="false" hint="Text cut to at most maxLength characters at the end of a word, with an ellipsis when it was cut (an Up next card cut a title mid-word, owner 2026-11-18).">
	<cfargument name="text" type="string" required="true">
	<cfargument name="maxLength" type="numeric" required="true">
	<cfset var cut = trim(arguments.text)>
	<cfif len(cut) lte arguments.maxLength><cfreturn cut></cfif>
	<cfset cut = left(cut, arguments.maxLength)>
	<cfif reFind(" [^ ]*$", cut) gt arguments.maxLength / 2>
		<cfset cut = left(cut, reFind(" [^ ]*$", cut) - 1)>
	</cfif>
	<cfreturn reReplace(cut, "[ ,.:;!?-]+$", "") & chr(8230)>
</cffunction>

<cffunction name="rememberSignature" access="public" returntype="string" output="false" hint="Called by the admin home as it draws Up next: keeps the lists it used and the fingerprint of what it drew, and returns the fingerprint.">
	<cfargument name="suggestions" type="array" required="true">
	<cfargument name="iconList" type="string" required="true">
	<cfargument name="linkList" type="string" required="true">
	<cfargument name="canSetUp" type="boolean" required="true">
	<cfargument name="updateNeeded" type="boolean" required="true">
	<cfset var sig = signatureOf(arguments.suggestions)>
	<cfset session.galaxieUpNextArgs = { iconList = arguments.iconList, linkList = arguments.linkList, canSetUp = arguments.canSetUp, updateNeeded = arguments.updateNeeded }>
	<cfset keepSignature(sig)>
	<cfreturn sig>
</cffunction>

<cffunction name="keepSignature" access="private" returntype="void" output="false">
	<cfargument name="sig" type="string" required="true">
	<cfif not structKeyExists(application, "galaxieUpNextSignatures")><cfset application.galaxieUpNextSignatures = {}></cfif>
	<cfset application.galaxieUpNextSignatures[settingKey("upNext")] = { sig = arguments.sig, made = now() }>
</cffunction>

<cffunction name="upNextSignature" access="public" returntype="string" output="false" hint="This person's Up next fingerprint now (kept for a minute), or empty before the admin home has been drawn in this session.">
	<cfargument name="fresh" type="boolean" required="false" default="false" hint="Work it out again now, not the one kept for a minute (an admin window was just closed).">
	<cfset var kept = "">
	<cfset var args = "">
	<cfset var sig = "">
	<cfif not structKeyExists(session, "galaxieUpNextArgs")><cfreturn ""></cfif>
	<cfif structKeyExists(application, "galaxieUpNextSignatures") and structKeyExists(application.galaxieUpNextSignatures, settingKey("upNext"))>
		<cfset kept = application.galaxieUpNextSignatures[settingKey("upNext")]>
		<cfif not arguments.fresh and dateDiff("s", kept.made, now()) lt 60><cfreturn kept.sig></cfif>
	</cfif>
	<cfset args = session.galaxieUpNextArgs>
	<!--- Update needed: as now (the same test as the admin home's Blog Updates icon), not as when the page was drawn. --->
	<cfset sig = signatureOf(getSuggestions(args.iconList, args.linkList, args.canSetUp,
		args.canSetUp and isDefined("application.dbBlogVersion") and val(application.dbBlogVersion) lt val(application.blog.getVersion())))>
	<cfset keepSignature(sig)>
	<cfreturn sig>
</cffunction>

<cffunction name="changed" access="public" returntype="void" output="false" hint="Something that Up next shows has happened (a comment, a new error): every kept fingerprint is worked out again at the next check.">
	<cfset application.galaxieUpNextSignatures = {}>
</cffunction>

<cffunction name="hide" access="public" returntype="void" output="false" hint="Hides one suggestion until its signature changes.">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="signature" type="string" required="true">
	<cfset var hidden = getHidden()>
	<cfset hidden[left(reReplace(arguments.kind, "[^A-Za-z]", "", "all"), 30)] = left(arguments.signature, 100)>
	<cfset application.events.setSetting(0, settingKey("upNextHidden"), serializeJSON(hidden))>
</cffunction>

<cffunction name="markErrorsSeen" access="public" returntype="void" output="false" hint="The Error Log was opened: errors before now are no longer new.">
	<cftry>
		<cfset application.events.setSetting(0, settingKey("errorsSeen"), dateTimeFormat(now(), "yyyy-mm-dd HH:nn:ss"))>
		<cfcatch type="any"></cfcatch>
	</cftry>
</cffunction>

<!--- New and changed bookings (owner, 2026-10-21): a booking that doesn't need the owner's OK never showed on the home, so Up next
also has "See 2 new bookings" and "1 booking changed" (cancelled or moved by the client from their manage link), until the
bookings list or calendar is opened. The owner's own changes aren't counted. --->
<cffunction name="markBookingsSeen" access="public" returntype="void" output="false" hint="The bookings list or calendar was opened: the bookings so far are no longer new.">
	<cftry>
		<cfset application.events.setSetting(0, settingKey("bookingsSeen"), dateTimeFormat(now(), "yyyy-mm-dd HH:nn:ss"))>
		<cfcatch type="any"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="noteBookingChange" access="public" returntype="void" output="false" hint="A client cancelled or moved a booking (ProxyController cancelManagedBooking / rescheduleManagedBooking). The last 15 are kept for the whole blog, as id:kind:time.">
	<cfargument name="bookingId" type="numeric" required="true">
	<cfargument name="kind" type="string" required="true" hint="cancelled or moved">
	<cfset var changes = []>
	<cftry>
		<cflock name="galaxieBookingChanges_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="10">
			<cfset changes = listToArray(application.events.getSetting(0, "bookingChanges", ""))>
			<cfset arrayAppend(changes, int(arguments.bookingId) & ":" & (arguments.kind eq "moved" ? "moved" : "cancelled") & ":" & dateTimeFormat(now(), "yyyymmddHHnnss"))>
			<cfloop condition="arrayLen(changes) gt 15"><cfset arrayDeleteAt(changes, 1)></cfloop>
			<cfset application.events.setSetting(0, "bookingChanges", arrayToList(changes))>
		</cflock>
		<cfcatch type="any"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="bookingWhen" access="private" returntype="string" output="false" hint="A booking's start (StartLocal, yyyy-mm-dd HH:mm in the blog's time) as Today 1:30 PM, Tomorrow 9:00 AM or Tue Oct 27, 10:00 AM.">
	<cfargument name="startLocal" type="string" required="true">
	<cfset var start = "">
	<cfset var today = dateFormat(application.blog.blogNow(), "yyyy-mm-dd")>
	<cfif not reFind("^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$", arguments.startLocal)><cfreturn arguments.startLocal></cfif>
	<cfset start = createDateTime(left(arguments.startLocal, 4), mid(arguments.startLocal, 6, 2), mid(arguments.startLocal, 9, 2), mid(arguments.startLocal, 12, 2), right(arguments.startLocal, 2), 0)>
	<cfif left(arguments.startLocal, 10) eq today>
		<cfreturn "Today " & timeFormat(start, "h:mm tt")>
	<cfelseif left(arguments.startLocal, 10) eq dateFormat(dateAdd("d", 1, today), "yyyy-mm-dd")>
		<cfreturn "Tomorrow " & timeFormat(start, "h:mm tt")>
	</cfif>
	<cfreturn dateFormat(start, "ddd mmm d") & ", " & timeFormat(start, "h:mm tt")>
</cffunction>

<cffunction name="getComingUp" access="public" returntype="struct" output="false"
		hint="The admin home's Coming up card (owner, 2026-10-21): the next bookings in the two weeks ahead, soonest first. { show: the blog has booking types, total, items: [{ bookingId, when, name, typeName, location, pending }] } - up to five.">
	<cfset var result = { show: false, total: 0, items: [] }>
	<cfset var blogId = application.BlogDbObj.getBlogId()>
	<cfset var nowTime = application.blog.blogNow()>
	<cfset var q = "">
	<cftry>
		<cfset q = queryExecute("SELECT COUNT(*) AS N FROM BookingType WHERE BlogRef = :blogId", { blogId = { value = blogId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn })>
		<cfif not val(q.N)><cfreturn result></cfif>
		<cfset result.show = true>
		<!--- StartLocal is text in the blog's time (yyyy-mm-dd HH:mm), so it compares as text. --->
		<cfset q = queryExecute("
			SELECT b.BookingId, b.Name, b.StartLocal, b.Status, t.Name AS TypeName, l.Label AS LocationLabel
			FROM Booking b LEFT JOIN BookingType t ON t.BookingTypeId = b.BookingTypeRef LEFT JOIN LocationOption l ON l.LocationOptionId = b.LocationOptionRef
			WHERE b.BlogRef = :blogId AND b.Status IN ('confirmed', 'pending') AND b.StartLocal >= :fromLocal AND b.StartLocal <= :toLocal
			ORDER BY b.StartLocal",
			{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" },
			  fromLocal = { value = dateTimeFormat(nowTime, "yyyy-mm-dd HH:nn"), cfsqltype = "cf_sql_varchar" },
			  toLocal = { value = dateFormat(dateAdd("d", 14, nowTime), "yyyy-mm-dd") & " 23:59", cfsqltype = "cf_sql_varchar" } }, { datasource = application.dsn })>
		<cfset result.total = q.recordCount>
		<cfloop query="q" endrow="5">
			<cfset arrayAppend(result.items, { bookingId: q.BookingId, when: bookingWhen(q.StartLocal), name: toString(q.Name), typeName: toString(q.TypeName),
				location: toString(q.LocationLabel), pending: q.Status eq "pending" })>
		</cfloop>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfreturn result>
</cffunction>

<!--- Up next order (owner 11-08, built 2026-11-11). The admin home's Up next row has three spots; Blog Options (Admin Home) picks what
goes in each: Create Post, Create Page, Edit Posts (the Posts grid) or a suggestion (getSuggestions, the next one not shown yet).
The owner's order is the default, so most people never need the setting. --->
<cffunction name="upNextChoices" access="public" returntype="array" output="false" hint="What a spot can show: [{ key, label }], in the order the dropdowns list them.">
	<cfreturn [
		{ key: "addPost", label: "Create Post" },
		{ key: "Posts", label: "Edit Posts" },
		{ key: "CreatePage", label: "Create Page" },
		{ key: "suggestion", label: "Suggestion" }
	]>
</cffunction>

<cffunction name="getUpNextOrder" access="public" returntype="array" output="false" hint="The three spots, as keys from upNextChoices(). Anything unexpected in the setting gives the default.">
	<cfset var defaultOrder = ["addPost", "Posts", "suggestion"]>
	<cfset var saved = application.events.getSetting(0, "upNextOrder", "")>
	<cfset var allowed = "addPost,Posts,CreatePage,suggestion">
	<cfset var item = "">
	<cfif listLen(saved) neq 3><cfreturn defaultOrder></cfif>
	<cfloop list="#saved#" index="item">
		<cfif not listFind(allowed, item)><cfreturn defaultOrder></cfif>
	</cfloop>
	<cfreturn listToArray(saved)>
</cffunction>

<cffunction name="saveUpNextOrder" access="public" returntype="void" output="false" hint="Saves the three spots; anything not a choice is saved as the default for that spot.">
	<cfargument name="first" type="string" required="true">
	<cfargument name="second" type="string" required="true">
	<cfargument name="third" type="string" required="true">
	<cfset var allowed = "addPost,Posts,CreatePage,suggestion">
	<cfset var order = [
		listFind(allowed, arguments.first) ? arguments.first : "addPost",
		listFind(allowed, arguments.second) ? arguments.second : "Posts",
		listFind(allowed, arguments.third) ? arguments.third : "suggestion"
	]>
	<cfset application.events.setSetting(0, "upNextOrder", arrayToList(order))>
</cffunction>

<cffunction name="getUpNextTiles" access="public" returntype="array" output="false"
		hint="The Up next row for this person: three tiles in the chosen order, each { suggestion } or { key } (an icon on the admin home). A spot that can't be filled as chosen (no suggestion left, a card this person can't use, or a card already showing) gets the first standard card not showing yet, so the row stays full.">
	<cfargument name="suggestions" type="array" required="true" hint="getSuggestions(), most important first.">
	<cfargument name="iconList" type="string" required="true" hint="The admin home's icons this person may open.">
	<cfset var tiles = []>
	<cfset var shown = "">
	<cfset var next = 0>
	<cfset var slot = "">
	<cfset var i = 0>
	<cfset var key = "">
	<cfset var suggestedComments = false>
	<cfloop array="#getUpNextOrder()#" index="slot">
		<cfif slot eq "suggestion">
			<cfset next = next + 1>
			<cfif arrayLen(arguments.suggestions) gte next>
				<cfset arrayAppend(tiles, { suggestion: arguments.suggestions[next] })>
				<cfif arguments.suggestions[next].kind eq "comments"><cfset suggestedComments = true></cfif>
			<cfelse>
				<cfset arrayAppend(tiles, { fill: true })>
			</cfif>
		<cfelseif listFindNoCase(arguments.iconList, slot) and not listFindNoCase(shown, slot)>
			<cfset arrayAppend(tiles, { key: slot })>
			<cfset shown = listAppend(shown, slot)>
		<cfelse>
			<cfset arrayAppend(tiles, { fill: true })>
		</cfif>
	</cfloop>
	<!--- The empty spots, in place: the standard cards not showing yet, then Comments (unless a suggestion is already about comments). --->
	<cfloop from="1" to="#arrayLen(tiles)#" index="i">
		<cfif structKeyExists(tiles[i], "fill")>
			<cfset tiles[i] = {}>
			<cfloop list="addPost,Posts,CreatePage,Comments" index="key">
				<cfif listFindNoCase(arguments.iconList, key) and not listFindNoCase(shown, key) and not (key eq "Comments" and suggestedComments)>
					<cfset tiles[i] = { key: key }>
					<cfset shown = listAppend(shown, key)>
					<cfbreak>
				</cfif>
			</cfloop>
		</cfif>
	</cfloop>
	<cfreturn arrayFilter(tiles, function (tile) { return not structIsEmpty(tile); })>
</cffunction>

<cffunction name="getSuggestions" access="public" returntype="array" output="false"
		hint="What needs this person now, most important first: [{ kind, label, detail, count, link, signature }]. iconList and linkList are the admin home's own lists of what they may open (and how), so nothing is suggested that they can't do.">
	<cfargument name="iconList" type="string" required="true">
	<cfargument name="linkList" type="string" required="true">
	<cfargument name="canSetUp" type="boolean" required="true">
	<cfargument name="updateNeeded" type="boolean" required="true">
	<cfset var list = []>
	<cfset var hidden = getHidden()>
	<cfset var blogId = application.BlogDbObj.getBlogId()>
	<cfset var q = "">
	<cfset var setup = "">
	<cfset var seen = "">
	<cfset var item = {}>
	<cfset var result = []>
	<cfset var broken = false>
	<!--- The admin home's own link for one of its icons (these lists are per request, so they're passed in, not kept). --->
	<cfset var iconNames = arguments.iconList>
	<cfset var iconLinks = arguments.linkList>
	<cfset var linkOf = function (icon) { var i = listFindNoCase(iconNames, icon); return i ? listGetAt(iconLinks, i) : "##"; }>

	<!--- 1. Finish setting up the site --->
	<cfif arguments.canSetUp>
		<cftry>
			<cfset setup = application.blog.getSetup()>
			<!--- Not on a blog updated from an older version (2026-10-24, owner): it is already set up, so the card only shows
			there once the owner has started the wizard themselves. --->
			<cfif not setup.isFinished() and (not setup.isUpgradedBlog() or setup.stepsDoneCount())>
				<cfset arrayAppend(list, { kind: "setup", label: "Finish setting up your site",
					detail: setup.stepsDoneCount() ? setup.stepsDoneCount() & " of 6 steps done" : "Your name, look, logo and a few pages",
					count: 0, link: application.baseUrl & "/admin/setup.cfm", signature: "setup" & setup.stepsDoneCount() })>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>

	<!--- 1b. A development site (Blog Settings, Is Production unchecked; 2026-11-18): easy to forget at launch, and the blog stays
	out of the search engines until it's checked. The x hides it on a site that really is for testing. --->
	<cfif listFindNoCase(arguments.iconList, "BlogSettings") and not application.blog.isProductionSite()>
		<cfset arrayAppend(list, { kind: "devSite", label: "This is a development site", detail: "Search engines won't list it. Check Is Production when it goes live",
			count: 0, link: linkOf("BlogSettings"), signature: "devSite" })>
	</cfif>

	<!--- 2. Bookings waiting for the owner's OK --->
	<cfif listFindNoCase(arguments.iconList, "Bookings")>
		<cftry>
			<cfset q = queryExecute("SELECT COUNT(*) AS N, MAX(BookingId) AS Newest FROM Booking WHERE BlogRef = :blogId AND Status = 'pending'",
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn })>
			<cfif val(q.N)>
				<cfset arrayAppend(list, { kind: "bookings", label: "Confirm " & q.N & (q.N eq 1 ? " booking" : " bookings"), detail: "Waiting for your OK",
					count: val(q.N), link: linkOf("Bookings"), signature: q.N & "-" & q.Newest })>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>

	<!--- 2b. New bookings, and bookings the client cancelled or moved, since the bookings were last opened (owner, 2026-10-21).
	A first look counts the last week. --->
	<cfif listFindNoCase(arguments.iconList, "Bookings")>
		<cftry>
			<cfset seen = application.events.getSetting(0, settingKey("bookingsSeen"), "")>
			<cfset seen = isDate(seen) ? parseDateTime(seen) : dateAdd("d", -7, now())>
			<cfset q = queryExecute("SELECT BookingId, Name, StartLocal FROM Booking WHERE BlogRef = :blogId AND Status = 'confirmed' AND Created >= :after ORDER BY BookingId DESC",
				<!--- seen is kept to the second and Created has milliseconds, so new means from the next whole second. --->
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" }, after = { value = dateAdd("s", 1, seen), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn })>
			<cfset item = { changed: {}, newest: "" }>
			<cfloop list="#application.events.getSetting(0, 'bookingChanges', '')#" index="local.change">
				<cfif listLen(local.change, ":") eq 3 and reFind("^\d{14}$", listLast(local.change, ":"))>
					<cfset local.at = listLast(local.change, ":")>
					<cfset local.at = createDateTime(left(local.at, 4), mid(local.at, 5, 2), mid(local.at, 7, 2), mid(local.at, 9, 2), mid(local.at, 11, 2), right(local.at, 2))>
					<cfif local.at gt seen>
						<cfset item.changed[listFirst(local.change, ":")] = listGetAt(local.change, 2, ":")>
						<cfset item.newest = local.change>
					</cfif>
				</cfif>
			</cfloop>
			<cfset local.changedCount = structCount(item.changed)>
			<cfif q.recordCount or local.changedCount>
				<cfif q.recordCount>
					<cfset local.label = "See " & q.recordCount & (q.recordCount eq 1 ? " new booking" : " new bookings")>
					<cfif local.changedCount>
						<cfset local.detail = "And " & local.changedCount & " changed by the client">
					<cfelseif q.recordCount eq 1>
						<cfset local.detail = shortText(q.Name, 30) & ", " & bookingWhen(q.StartLocal)>
					<cfelse>
						<cfset local.detail = "Since you last looked">
					</cfif>
				<cfelse>
					<cfset local.label = local.changedCount & (local.changedCount eq 1 ? " booking changed" : " bookings changed")>
					<cfset local.detail = "Cancelled or moved by the client">
				</cfif>
				<!--- Cancelled ones only show in the list's All view. --->
				<cfset arrayAppend(list, { kind: "newBookings", label: local.label, detail: local.detail, count: q.recordCount + local.changedCount,
					link: "javascript:createAdminInterfaceWindow(94, '" & (local.changedCount ? "all" : "upcoming") & "');",
					signature: val(q.BookingId) & "-" & local.changedCount & "-" & hash(item.newest, "MD5") })>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>

	<!--- 2c. Paid shop orders waiting to be shipped (2026-10-21). --->
	<cfif listFindNoCase(arguments.iconList, "Orders")>
		<cftry>
			<cfset local.toShip = application.shop.getAdminCounts().toShip>
			<cfif local.toShip>
				<cfset arrayAppend(list, { kind: "shipOrders", label: "Ship " & local.toShip & (local.toShip eq 1 ? " order" : " orders"), detail: "Paid and waiting to be shipped",
					count: local.toShip, link: "javascript:createAdminInterfaceWindow(113, 'toShip');", signature: "ship" & local.toShip })>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>

	<!--- 3. Comments waiting --->
	<cfif listFindNoCase(arguments.iconList, "Comments")>
		<cftry>
			<cfset q = queryExecute("SELECT COUNT(*) AS N, MAX(CommentId) AS Newest FROM Comment WHERE BlogRef = :blogId AND Approved = 0 AND (Remove = 0 OR Remove IS NULL) AND (Spam = 0 OR Spam IS NULL)",
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn })>
			<cfif val(q.N)>
				<cfset arrayAppend(list, { kind: "comments", label: "Approve " & q.N & (q.N eq 1 ? " comment" : " comments"), detail: "Readers are waiting",
					count: val(q.N), link: linkOf("Comments"), signature: q.N & "-" & q.Newest })>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>

	<!--- 4. The update --->
	<cfif arguments.updateNeeded and listFindNoCase(arguments.iconList, "BlogUpdate")>
		<cfset arrayAppend(list, { kind: "update", label: "Update to " & application.blog.getVersion(), detail: "Finish installing the new version",
			count: 0, link: linkOf("BlogUpdate"), signature: "update" & application.blog.getVersion() })>
	</cfif>

	<!--- 5. New sign-ups and form answers (this week). From one form, the tile opens that form's answers (window 85, owner
	10-20); from several, the Forms list, which shows each form's count. --->
	<cfif listFindNoCase(arguments.iconList, "Forms")>
		<cftry>
			<cfset q = queryExecute("
				SELECT f.WebFormId, f.Title, COUNT(*) AS N, MAX(s.WebFormSubmissionId) AS Newest
				FROM WebFormSubmission s JOIN WebForm f ON f.WebFormId = s.WebFormRef
				WHERE f.BlogRef = :blogId AND s.Created >= :weekAgo
				GROUP BY f.WebFormId, f.Title
				ORDER BY COUNT(*) DESC",
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" }, weekAgo = { value = dateAdd("d", -7, now()), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn })>
			<cfif q.recordCount>
				<cfset item = { total: 0, newest: 0 }>
				<cfloop query="q"><cfset item.total = item.total + val(q.N)><cfset item.newest = max(item.newest, val(q.Newest))></cfloop>
				<cfset arrayAppend(list, { kind: "signups", label: item.total eq 1 ? "One new contact" : item.total & " new contacts",
					detail: q.recordCount eq 1 ? shortText(q.Title, 50) & ", this week" : "In " & q.recordCount & " forms, this week",
					count: item.total, link: q.recordCount eq 1 ? "javascript:createAdminInterfaceWindow(85, " & q.WebFormId & ");" : linkOf("Forms"),
					signature: item.total & "-" & item.newest })>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>

	<!--- 6. New kinds of errors since the Error Log was last opened; at the top when one error keeps happening. --->
	<cfif listFindNoCase(arguments.iconList, "ErrorLog")>
		<cftry>
			<cfset seen = application.events.getSetting(0, settingKey("errorsSeen"), "")>
			<cfset seen = isDate(seen) ? parseDateTime(seen) : dateAdd("d", -1, now())>
			<cfset q = queryExecute("
				SELECT COUNT(DISTINCT e.ErrorMessage) AS N, MAX(e.ErrorLogId) AS Newest FROM ErrorLog e
				WHERE e.Date > :seen AND (e.Resolved = 0 OR e.Resolved IS NULL)
				AND NOT EXISTS (SELECT 1 FROM ErrorLog o WHERE o.ErrorMessage = e.ErrorMessage AND o.Date <= :seen AND o.Date > :since)",
				{ seen = { value = seen, cfsqltype = "cf_sql_timestamp" }, since = { value = dateAdd("d", -90, seen), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn })>
			<cfset broken = queryExecute("SELECT COUNT(*) AS N FROM ErrorLog WHERE Date > :hourAgo GROUP BY ErrorMessage HAVING COUNT(*) >= 20",
				{ hourAgo = { value = dateAdd("h", -1, now()), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn }).recordCount gt 0>
			<cfif val(q.N) or broken>
				<cfset item = { kind: "errors", label: broken ? "Your site may have a problem" : "Check " & q.N & (q.N eq 1 ? " new error" : " new kinds of errors"),
					detail: broken ? "The same error many times in the last hour" : "Since you last looked", count: val(q.N), link: linkOf("ErrorLog"), signature: q.N & "-" & q.Newest & (broken ? "-broken" : "") }>
				<cfset arrayAppend(list, item)>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>

	<!--- 7. A recent draft, and 8. a post going out soon --->
	<!--- Post dates are in the blog's time zone, so they are compared with the blog's clock, not the server's (a server on UTC
	made a scheduled post look overdue, so it showed as "Finish your draft"). --->
	<cfset var blogTime = application.blog.blogNow()>
	<cfif listFindNoCase(arguments.iconList, "Posts")>
		<cftry>
			<cfset q = queryExecute("
				SELECT PostId, Title, DatePosted, Date FROM Post
				WHERE BlogRef = :blogId AND (Released = 0 OR Released IS NULL) AND (Remove = 0 OR Remove IS NULL) AND Date >= :monthAgo
				ORDER BY Date DESC",
				{ blogId = { value = blogId, cfsqltype = "cf_sql_integer" }, monthAgo = { value = dateAdd("d", -30, blogTime), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn })>
			<cfloop query="q">
				<cfif isDate(q.DatePosted) and q.DatePosted gt blogTime>
					<cfif dateDiff("h", blogTime, q.DatePosted) lte 72 and not arrayLen(arrayFilter(list, function (x) { return x.kind eq "scheduled"; }))>
						<cfset arrayAppend(list, { kind: "scheduled", label: "Going out " & goingOutDay(q.DatePosted, blogTime), detail: shortText(q.Title, 60),
							count: 0, link: "javascript:createAdminInterfaceWindow(6," & q.PostId & ");", signature: q.PostId & "-" & dateTimeFormat(q.DatePosted, "yyyymmddHHnn") })>
					</cfif>
				<cfelseif not arrayLen(arrayFilter(list, function (x) { return x.kind eq "draft"; }))>
					<cfset arrayAppend(list, { kind: "draft", label: "Finish your draft", detail: shortText(q.Title, 60),
						count: 0, link: "javascript:createAdminInterfaceWindow(6," & q.PostId & ");", signature: "draft" & q.PostId })>
				</cfif>
			</cfloop>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>

	<!--- In the owner's order; an error that keeps happening first. --->
	<cfset arraySort(list, function (a, b) {
		var order = "setup,devSite,bookings,newBookings,shipOrders,comments,update,signups,errors,draft,scheduled";
		var rankA = (a.kind eq "errors" and a.signature contains "broken") ? 0 : listFind(order, a.kind);
		var rankB = (b.kind eq "errors" and b.signature contains "broken") ? 0 : listFind(order, b.kind);
		return rankA lt rankB ? -1 : (rankA gt rankB ? 1 : 0);
	})>

	<!--- Without the ones hidden until something new happens. --->
	<cfloop array="#list#" index="item">
		<cfif not (structKeyExists(hidden, item.kind) and hidden[item.kind] eq item.signature)>
			<cfset arrayAppend(result, item)>
		</cfif>
	</cfloop>
	<cfreturn result>
</cffunction>


<!---//*****************************************************************************************************
		Traffic (owner, 2026-10-20): the four cards on the admin home
//******************************************************************************************************--->

<cffunction name="getTraffic" access="public" returntype="struct" output="false"
		hint="The admin home's traffic cards, from the visitor log: people (not bots) this week and last week, a 30-day line, the bots this week, the five most-read posts this week, where people came from this week, and who is reading now (the last 15 minutes). Times are the blog's (VisitorLog.Date is blogNow()).
		2026-10-30 (GA stalls): the counts are kept for 15 minutes and worked out again in the background, one at a time, while the last ones are shown, so reloading the admin home never waits on them or starts the same big queries twice (they asked SQL Server for query memory that the public pages then waited on). Reading now is kept for a minute on its own.">
	<cfset var cacheKey = "galaxieAdminTraffic" & application.BlogDbObj.getBlogId()>
	<cfset var result = {}>
	<cfset var reading = {}>
	<cfif not structKeyExists(application, cacheKey)>
		<!--- Nothing kept yet (after a restart): the first request works it out, and anyone else waits for it rather than starting their own. --->
		<cflock name="#cacheKey#_build" type="exclusive" timeout="60" throwontimeout="false">
			<cfif not structKeyExists(application, cacheKey)>
				<cfset application[cacheKey] = { made = now(), data = buildTraffic() }>
			</cfif>
		</cflock>
	<cfelseif dateDiff("n", application[cacheKey].made, now()) gte 15 and dateDiff("n", application[cacheKey].refreshStarted ?: createDate(2000, 1, 1), now()) gte 5>
		<cfset application[cacheKey].refreshStarted = now()>
		<cfthread action="run" name="galaxieAdminTraffic_#createUUID()#" cacheKey="#cacheKey#">
			<cflock name="#attributes.cacheKey#_build" type="exclusive" timeout="1" throwontimeout="false">
				<cftry>
					<cfset application[attributes.cacheKey] = { made = now(), data = buildTraffic() }>
					<cfcatch type="any">
						<cflog file="galaxieBlogErrors" type="error" text="Admin traffic cards could not be worked out: #cfcatch.message#">
					</cfcatch>
				</cftry>
			</cflock>
		</cfthread>
	</cfif>
	<cfif structKeyExists(application, cacheKey)>
		<cfset result = structCopy(application[cacheKey].data)>
		<!--- How old the counts are, for the admin home's "updated" line. --->
		<cfset result[ "countsAgeMinutes" ] = max(0, dateDiff("n", application[cacheKey].made, now()))>
	<cfelse>
		<cfset result = { "peopleThisWeek": 0, "peopleLastWeek": 0, "botsThisWeek": 0, "days": [], "topPosts": [], "sources": { "search": 0, "social": 0, "sites": 0, "direct": 0 } }>
	</cfif>
	<cfset reading = getReadingNow()>
	<cfset result[ "nowCount" ] = reading.nowCount>
	<cfset result[ "now" ] = reading.now>
	<cfreturn result>
</cffunction>

<cffunction name="getReadingNow" access="public" returntype="struct" output="false"
		hint="Reading now on the admin home: people in the last 15 minutes, each with the newest page they opened (at most 8 listed). Kept for a minute.">
	<cfset var cacheKey = "galaxieAdminReadingNow" & application.BlogDbObj.getBlogId()>
	<cfset var nowTime = application.blog.blogNow()>
	<cfset var result = { "nowCount": 0, "now": [] }>
	<cfset var seen = {}>
	<cfset var q = "">
	<cfif structKeyExists(application, cacheKey) and dateDiff("s", application[cacheKey].made, now()) lt 60>
		<cfreturn application[cacheKey].data>
	</cfif>
	<cfset q = queryExecute("
		SELECT v.AnonymousUserRef, v.Date, p.Title, v.VisitingHomePage
		FROM VisitorLog v LEFT JOIN Post p ON p.PostId = v.PostRef LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
		WHERE v.Date >= :since AND (a.IsBot = 0 OR a.IsBot IS NULL)
		ORDER BY v.Date DESC",
		{ since = { value = dateAdd("n", -15, nowTime), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn, maxrows = 200 })>
	<cfloop query="q">
		<cfif not structKeyExists(seen, q.AnonymousUserRef)>
			<cfset seen[q.AnonymousUserRef] = true>
			<cfif arrayLen(result.now) lt 8>
				<cfset arrayAppend(result.now, { "page": len(toString(q.Title)) ? toString(q.Title) : "The home page", "minutesAgo": max(0, dateDiff("n", q.Date, nowTime)) })>
			</cfif>
		</cfif>
	</cfloop>
	<cfset result.nowCount = structCount(seen)>
	<cfset application[cacheKey] = { made = now(), data = result }>
	<cfreturn result>
</cffunction>

<cffunction name="buildTraffic" access="private" returntype="struct" output="false"
		hint="Works out getTraffic's counts (all but Reading now) from the visitor log. Not kept here: getTraffic keeps them.">
	<cfset var nowTime = application.blog.blogNow()>
	<cfset var result = {}>
	<cfset var q = "">
	<cfset var days = {}>
	<cfset var day = "">
	<cfset var i = 0>
	<cfset var sources = { "search": 0, "social": 0, "sites": 0, "direct": 0 }>
	<cfset var weekAgo = dateAdd("d", -7, nowTime)>
	<cfset var people = "(a.IsBot = 0 OR a.IsBot IS NULL)">
	<cfset result = { "peopleThisWeek": 0, "peopleLastWeek": 0, "botsThisWeek": 0, "days": [], "topPosts": [], "sources": sources }>

	<!--- This week and last week: each visitor counted once. --->
	<cfset q = queryExecute("
		SELECT
			COUNT(DISTINCT CASE WHEN v.Date >= :weekAgo AND #people# THEN v.AnonymousUserRef END) AS PeopleThisWeek,
			COUNT(DISTINCT CASE WHEN v.Date < :weekAgo AND #people# THEN v.AnonymousUserRef END) AS PeopleLastWeek,
			COUNT(DISTINCT CASE WHEN v.Date >= :weekAgo AND a.IsBot = 1 THEN v.AnonymousUserRef END) AS BotsThisWeek
		FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
		WHERE v.Date >= :twoWeeksAgo",
		{ weekAgo = { value = weekAgo, cfsqltype = "cf_sql_timestamp" }, twoWeeksAgo = { value = dateAdd("d", -14, nowTime), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn })>
	<cfset result.peopleThisWeek = val(q.PeopleThisWeek)>
	<cfset result.peopleLastWeek = val(q.PeopleLastWeek)>
	<cfset result.botsThisWeek = val(q.BotsThisWeek)>

	<!--- The last 30 days, a point a day (days with no visits are 0). --->
	<cfset q = queryExecute("
		SELECT CAST(v.Date AS DATE) AS VisitDay, COUNT(DISTINCT v.AnonymousUserRef) AS People
		FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
		WHERE v.Date >= :since AND #people#
		GROUP BY CAST(v.Date AS DATE)",
		{ since = { value = dateAdd("d", -29, dateFormat(nowTime, "yyyy-mm-dd")), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn })>
	<cfloop query="q"><cfset days[dateFormat(q.VisitDay, "yyyy-mm-dd")] = val(q.People)></cfloop>
	<cfloop from="29" to="0" step="-1" index="i">
		<cfset day = dateFormat(dateAdd("d", -i, nowTime), "yyyy-mm-dd")>
		<cfset arrayAppend(result.days, { "day": day, "people": days[day] ?: 0 })>
	</cfloop>

	<!--- (The Most read window, getMostRead below, lists them all.) The five most-read posts this week (people only). Counted by post id, and the titles joined after (2026-10-30): grouping on the title asked SQL Server for far more query memory. --->
	<cfset q = queryExecute("
		SELECT p.PostId, p.Title, g.ReadCount
		FROM (SELECT v.PostRef, COUNT(*) AS ReadCount
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE v.Date >= :weekAgo AND v.PostRef IS NOT NULL AND #people#
			GROUP BY v.PostRef) g
		JOIN Post p ON p.PostId = g.PostRef
		ORDER BY g.ReadCount DESC",
		{ weekAgo = { value = weekAgo, cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn, maxrows = 5 })>
	<cfloop query="q"><cfset arrayAppend(result.topPosts, { "postId": q.PostId, "title": toString(q.Title), "reads": val(q.ReadCount) })></cfloop>

	<!--- Where people came from this week: search engines, social media, other sites, or straight in (no referrer, and never from another
	site that week; going from page to page on this blog doesn't count, 2026-11-11).
	The same count as the Traffic Sources window's last 7 days (2026-10-25: each person once per type; it was once per referrer address). --->
	<cfset q = getTrafficSources(days = 7).types>
	<cfset sources = { "search": q["Search"], "social": q["Social"], "sites": q["Other site"], "direct": q["Straight in"] }>
	<cfset result.sources = sources>
	<cfreturn result>
</cffunction>

<!---//*****************************************************************************************************
		Traffic Sources (owner, 2026-10-25): the sites people came from, for the Traffic Sources window (117) and the visitor detail window
//******************************************************************************************************--->

<cffunction name="sourceHost" access="public" returntype="string" output="false"
		hint="The referring site's name from a referrer address (https://www.google.com/search?q=x is google.com). Empty for a direct visit or a page on this blog.">
	<cfargument name="referrer" required="true">
	<cfset var ownHost = reReplace(lCase(cgi.server_name), "^www\.", "")>
	<cfset var host = lCase(reReplace(reReplace(toString(arguments.referrer ?: ""), "^[a-z]+://", ""), "[/:?##].*$", ""))>
	<cfset host = reReplace(host, "^www\.", "")>
	<cfif not len(host) or host eq ownHost or right(host, len(ownHost) + 1) eq "." & ownHost or host eq "localhost" or host eq "127.0.0.1">
		<cfreturn "">
	</cfif>
	<cfreturn host>
</cffunction>

<cffunction name="isOwnReferrer" access="public" returntype="boolean" output="false"
		hint="True when the referrer is a page on this blog: the reader went from one page to another, which isn't where they came from (2026-11-11).">
	<cfargument name="referrer" required="true">
	<cfreturn len(trim(toString(arguments.referrer ?: ""))) gt 0 and not len(sourceHost(arguments.referrer))>
</cffunction>

<cffunction name="sourceType" access="public" returntype="string" output="false"
		hint="Search, Social, Other site, or Straight in (no site) for a sourceHost name. The admin home's Where they came from card counts the same way.">
	<cfargument name="host" type="string" required="true">
	<cfif not len(arguments.host)>
		<cfreturn "Straight in">
	<cfelseif reFind("(^|\.)(google|bing|duckduckgo|yahoo|baidu|yandex|ecosia|startpage|brave|qwant)\.", arguments.host)>
		<cfreturn "Search">
	<cfelseif reFind("(^|\.)(facebook|fb|t\.co|twitter|x\.com|linkedin|lnkd|reddit|instagram|pinterest|youtube|mastodon|threads|bsky)", arguments.host)>
		<cfreturn "Social">
	</cfif>
	<cfreturn "Other site">
</cffunction>

<cffunction name="getTrafficSources" access="public" returntype="struct" output="false"
		hint="The sites people came from, one row per site: its type, people (each visitor once), visits, first and last seen, the post it sent people to most, and its newest full address. Bots are left out. With an anonymousUserId it is that one visitor (bot or not, every day kept in the log). days 0 is everything still in the log. Returns { rows, types, days }, types being the people per type. Kept for five minutes (not the one-visitor version).">
	<cfargument name="days" type="numeric" required="false" default="30">
	<cfargument name="anonymousUserId" type="numeric" required="false" default="0">
	<cfset var nowTime = application.blog.blogNow()>
	<cfset var oneVisitor = arguments.anonymousUserId gt 0>
	<cfset var cacheKey = "galaxieTrafficSources" & application.BlogDbObj.getBlogId() & "_" & int(arguments.days)>
	<cfset var where = "v.Date >= :since AND (a.IsBot = 0 OR a.IsBot IS NULL)">
	<cfset var params = { since = { value = arguments.days gt 0 ? dateAdd("d", -int(arguments.days), nowTime) : createDate(1990, 1, 1), cfsqltype = "cf_sql_timestamp" } }>
	<cfset var sites = {}>
	<cfset var typePeople = { "Search": {}, "Social": {}, "Other site": {}, "Straight in": {} }>
	<cfset var types = {}>
	<cfset var rows = []>
	<cfset var site = {}>
	<cfset var result = {}>
	<cfset var host = "">
	<cfset var key = "">
	<cfset var post = "">
	<cfset var q = "">
	<!--- Straight in (2026-11-11, owner 11-10): a person counts as straight in only when none of their visits in the period came from
	another site. A reader who came from Google and then opened a second post was counted under Search and Straight in, because
	the second visit's referrer was this blog. Visits from this blog's own pages are now left out altogether. --->
	<cfset var outsidePeople = {}>
	<cfset var directPeople = {}>
	<cfset var person = "">
	<cfset var direct = {}>
	<cfif not oneVisitor and structKeyExists(application, cacheKey) and dateDiff("n", application[cacheKey].made, now()) lt 5>
		<cfreturn application[cacheKey].data>
	</cfif>
	<cfif oneVisitor>
		<cfset where = "v.AnonymousUserRef = :visitor">
		<cfset params = { visitor = { value = int(arguments.anonymousUserId), cfsqltype = "cf_sql_integer" } }>
	</cfif>

	<!--- Each address and visitor once, with their visits. The address becomes its site here, since the database keeps whole addresses. --->
	<!--- 2026-10-30: grouped by the referrer's id and the address joined after; grouping on the 500-character address asked SQL Server for far more query memory. --->
	<cfset q = queryExecute("
		SELECT h.HttpReferrer AS Referrer, g.Visitor, g.Visits, g.FirstVisit, g.LastVisit
		FROM (SELECT v.HttpReferrerRef, v.AnonymousUserRef AS Visitor, COUNT(*) AS Visits, MIN(v.Date) AS FirstVisit, MAX(v.Date) AS LastVisit
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE #where#
			GROUP BY v.HttpReferrerRef, v.AnonymousUserRef) g
		LEFT JOIN HttpReferrer h ON h.HttpReferrerId = g.HttpReferrerRef", params, { datasource = application.dsn })>
	<cfloop query="q">
		<cfif isOwnReferrer(q.Referrer)><cfcontinue></cfif>
		<cfset host = sourceHost(q.Referrer)>
		<cfset key = len(host) ? host : "(straight in)">
		<cfif len(host)>
			<cfset outsidePeople[toString(q.Visitor)] = true>
		<cfelse>
			<!--- Kept per person, so the straight in row can drop the people who also came from another site. --->
			<cfset person = toString(q.Visitor)>
			<cfif not structKeyExists(directPeople, person)>
				<cfset directPeople[person] = { visits: 0, first: q.FirstVisit, last: q.LastVisit }>
			</cfif>
			<cfset directPeople[person].visits = directPeople[person].visits + val(q.Visits)>
			<cfif dateCompare(q.FirstVisit, directPeople[person].first) lt 0><cfset directPeople[person].first = q.FirstVisit></cfif>
			<cfif dateCompare(q.LastVisit, directPeople[person].last) gt 0><cfset directPeople[person].last = q.LastVisit></cfif>
			<cfcontinue>
		</cfif>
		<cfif not structKeyExists(sites, key)>
			<cfset sites[key] = { "site": host, "type": sourceType(host), "people": {}, "visits": 0, "first": q.FirstVisit, "last": q.LastVisit, "address": "", "posts": {} }>
		</cfif>
		<cfset site = sites[key]>
		<cfset site.visits = site.visits + val(q.Visits)>
		<cfset site.people[toString(q.Visitor)] = true>
		<cfset typePeople[site.type][toString(q.Visitor)] = true>
		<cfif dateCompare(q.FirstVisit, site.first) lt 0><cfset site.first = q.FirstVisit></cfif>
		<cfif dateCompare(q.LastVisit, site.last) gte 0>
			<cfset site.last = q.LastVisit>
			<cfif len(host)><cfset site.address = toString(q.Referrer)></cfif>
		</cfif>
	</cfloop>
	<!--- The straight in row: only the people who never came from another site in the period. --->
	<cfloop collection="#directPeople#" item="person">
		<cfif not structKeyExists(outsidePeople, person)>
			<cfset direct = directPeople[person]>
			<cfif not structKeyExists(sites, "(straight in)")>
				<cfset sites["(straight in)"] = { "site": "", "type": "Straight in", "people": {}, "visits": 0, "first": direct.first, "last": direct.last, "address": "", "posts": {} }>
			</cfif>
			<cfset site = sites["(straight in)"]>
			<cfset site.visits = site.visits + direct.visits>
			<cfset site.people[person] = true>
			<cfset typePeople["Straight in"][person] = true>
			<cfif dateCompare(direct.first, site.first) lt 0><cfset site.first = direct.first></cfif>
			<cfif dateCompare(direct.last, site.last) gt 0><cfset site.last = direct.last></cfif>
		</cfif>
	</cfloop>

	<!--- Where each site sent people: the post (or the home page) it sent them to most. --->
	<cfset q = queryExecute("
		SELECT h.HttpReferrer AS Referrer, p.Title, g.Visits
		FROM (SELECT v.HttpReferrerRef, v.PostRef, COUNT(*) AS Visits
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE #where#
			GROUP BY v.HttpReferrerRef, v.PostRef) g
		LEFT JOIN HttpReferrer h ON h.HttpReferrerId = g.HttpReferrerRef LEFT JOIN Post p ON p.PostId = g.PostRef", params, { datasource = application.dsn })>
	<cfloop query="q">
		<cfif isOwnReferrer(q.Referrer)><cfcontinue></cfif>
		<cfset host = sourceHost(q.Referrer)>
		<cfset key = len(host) ? host : "(straight in)">
		<cfif structKeyExists(sites, key)>
			<cfset post = len(toString(q.Title)) ? toString(q.Title) : "The home page">
			<cfset sites[key].posts[post] = (sites[key].posts[post] ?: 0) + val(q.Visits)>
		</cfif>
	</cfloop>

	<cfloop collection="#sites#" item="key">
		<cfset site = sites[key]>
		<cfset post = "">
		<cfloop collection="#site.posts#" item="host">
			<cfif not len(post) or site.posts[host] gt site.posts[post]><cfset post = host></cfif>
		</cfloop>
		<!--- Quoted keys keep their case on Adobe ColdFusion; dates as yyyy-mm-dd so they sort. --->
		<cfset arrayAppend(rows, {
			"site": site.site,
			"type": site.type,
			"people": structCount(site.people),
			"visits": site.visits,
			"first": dateFormat(site.first, "yyyy-mm-dd"),
			"last": dateFormat(site.last, "yyyy-mm-dd"),
			"topPost": post,
			"address": site.address
		})>
	</cfloop>
	<cfset arraySort(rows, function (a, b) { return b.people neq a.people ? b.people - a.people : b.visits - a.visits; })>
	<cfloop collection="#typePeople#" item="key"><cfset types[key] = structCount(typePeople[key])></cfloop>

	<cfset result = { "rows": rows, "types": types, "days": int(arguments.days) }>
	<cfif not oneVisitor><cfset application[cacheKey] = { made = now(), data = result }></cfif>
	<cfreturn result>
</cffunction>

<cffunction name="getMostRead" access="public" returntype="array" output="false"
		hint="The Most read window (11-07, owner: the admin home's Most read card opens it): every post read in the last 7 days, most read first, with its reads in the last 7 and 30 days. People only, counted as the card counts them. [{ postId, title, isPage, week, month }].">
	<cfset var nowTime = application.blog.blogNow()>
	<cfset var result = []>
	<cfset var q = queryExecute("
		SELECT p.PostId, p.Title, p.IsPage, g.WeekCount, g.MonthCount
		FROM (SELECT v.PostRef,
				SUM(CASE WHEN v.Date >= :weekAgo THEN 1 ELSE 0 END) AS WeekCount,
				COUNT(*) AS MonthCount
			FROM VisitorLog v LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
			WHERE v.Date >= :monthAgo AND v.PostRef IS NOT NULL AND (a.IsBot = 0 OR a.IsBot IS NULL)
			GROUP BY v.PostRef) g
		JOIN Post p ON p.PostId = g.PostRef
		WHERE g.WeekCount > 0
		ORDER BY g.WeekCount DESC, g.MonthCount DESC",
		{ weekAgo = { value = dateAdd("d", -7, nowTime), cfsqltype = "cf_sql_timestamp" }, monthAgo = { value = dateAdd("d", -30, nowTime), cfsqltype = "cf_sql_timestamp" } },
		{ datasource = application.dsn, maxrows = 500 })>
	<cfloop query="q">
		<cfset arrayAppend(result, { "postId": q.PostId, "title": toString(q.Title), "isPage": q.IsPage eq 1, "week": val(q.WeekCount), "month": val(q.MonthCount) })>
	</cfloop>
	<cfreturn result>
</cffunction>

</cfcomponent>
