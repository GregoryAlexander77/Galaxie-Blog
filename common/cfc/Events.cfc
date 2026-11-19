<cfcomponent displayName="Events" output="false" hint="Events (2026-10-15): a blog post with event details - when, where, cost, status - its event card, calendar links and RSVP (sign-ups through a form, counted in people, with cancel links). Created once as application.events in Application.cfc. Entity: BlogEvent (common/cfc/db/galaxieDb); where it happens is the shared LocationOptions (Locations.cfc) through LocationOptionLookup.PostRef. See doc/aiDraftArticles/eventsAndFormsDesign.cfm, Part 2.">

<!---
	Every write is inside a cftransaction: the application sets ormsettings.flushAtRequestEnd = false, so an entity change
	made outside a transaction (without ormFlush) would never reach the database.

	Times: the owner enters the event's wall-clock time in the event's time zone (an IANA name such as America/Los_Angeles).
	Those are stored as entered ('yyyy-mm-dd HH:mm'), and the UTC instants are worked out with java.time, so daylight saving
	time is always right (see the fixed-GMT-offset article).
--->

<cffunction name="init" access="public" returntype="any" output="false">
	<cfset variables.statuses = "scheduled,postponed,cancelled">
	<!--- People cards are made the first time they are needed (getPeople) and kept in the application. This runs on every application
	start and reinit, so let a new People.cfc load too - otherwise a changed People.cfc needed a server restart (found 10-16). --->
	<cfset structDelete(application, "people")>
	<cfreturn this>
</cffunction>

<cffunction name="getPeople" access="public" returntype="any" output="false"
		hint="People cards (common/cfc/People.cfc, 2026-10-16), created the first time they are needed - application.events.getPeople() works wherever the events do, without touching Application.cfc.">
	<cfif not structKeyExists(application, "people")>
		<cflock name="galaxiePeopleInit_#application.applicationName#" type="exclusive" timeout="30">
			<cfif not structKeyExists(application, "people")>
				<cfset application.people = createObject("component", reReplace(application.eventsComponentPath, "Events$", "People")).init()>
			</cfif>
		</cflock>
	</cfif>
	<cfreturn application.people>
</cffunction>

<!--- ********************************************************************************************************************
	Reading
********************************************************************************************************************* --->

<cffunction name="getEvent" access="public" returntype="struct" output="false"
		hint="The event on a post, or an empty struct: { eventId, postId, startLocal, endLocal, timeZone, startUtc, endUtc, allDay, status, organizerName, organizerUrl, cost, ticketUrl, locationIds, locations, webFormId, capacity, askPartySize, maxPartySize, rsvpClosesLocal, price (per person, 0 = free), refundHours }.">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var found = ormExecuteQuery("FROM BlogEvent WHERE BlogRef = :blogId AND PostRef = :postId", { blogId = javacast("int", application.BlogDbObj.getBlogId()), postId = javacast("int", arguments.postId) })>
	<cfset var e = "">
	<cfset var ev = {}>
	<cfset var id = "">
	<cfset var place = {}>
	<cfif not arrayLen(found)>
		<cfreturn {}>
	</cfif>
	<cfset e = found[1]>
	<cfset ev = {
		eventId: e.getEventId(),
		postId: arguments.postId,
		startLocal: valueOrEmpty(e.getStartLocal()),
		endLocal: valueOrEmpty(e.getEndLocal()),
		timeZone: valueOrEmpty(e.getTimeZone()),
		startUtc: valueOrEmpty(e.getStartUtc()),
		endUtc: valueOrEmpty(e.getEndUtc()),
		allDay: isTrue(e.getAllDay(), false),
		status: listFind(variables.statuses, valueOrEmpty(e.getStatus())) ? e.getStatus() : "scheduled",
		organizerName: valueOrEmpty(e.getOrganizerName()),
		organizerUrl: valueOrEmpty(e.getOrganizerUrl()),
		cost: valueOrEmpty(e.getCost()),
		ticketUrl: valueOrEmpty(e.getTicketUrl()),
		webFormId: val(valueOrEmpty(e.getWebFormRef())),
		capacity: val(valueOrEmpty(e.getCapacity())),
		askPartySize: isTrue(e.getAskPartySize(), false),
		maxPartySize: max(val(valueOrEmpty(e.getMaxPartySize())), 1),
		rsvpClosesLocal: valueOrEmpty(e.getRsvpClosesLocal()),
		price: val(valueOrEmpty(e.getPrice())),
		refundHours: len(valueOrEmpty(e.getRefundHours())) ? val(e.getRefundHours()) : 24,
		locationIds: getLocationIds(arguments.postId),
		locations: []
	}>
	<cfloop array="#ev.locationIds#" index="id">
		<cfset place = application.locations.getLocation(id)>
		<cfif not structIsEmpty(place)><cfset arrayAppend(ev.locations, place)></cfif>
	</cfloop>
	<cfreturn ev>
</cffunction>

<cffunction name="getEventsForAdmin" access="public" returntype="array" output="false"
		hint="Every event on this blog for the Events window (101): upcoming first (soonest first), then past ones (latest first). [{ postId, title, whenText, status, isPast, hasRsvp, people, capacity, signups }]">
	<cfset var rows = queryExecute("
		SELECT e.PostRef, e.StartUtc, e.EndUtc, e.Status, e.WebFormRef, e.Capacity, p.Title,
			(SELECT SUM(s.PartySize) FROM WebFormSubmission s WHERE s.EventRef = e.EventId AND s.Status = 'confirmed') AS People,
			(SELECT COUNT(*) FROM WebFormSubmission s WHERE s.EventRef = e.EventId AND s.Status = 'confirmed') AS Signups
		FROM BlogEvent e INNER JOIN Post p ON p.PostId = e.PostRef
		WHERE e.BlogRef = :blogId
		ORDER BY e.StartUtc",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } })>
	<cfset var upcoming = []>
	<cfset var past = []>
	<cfset var nowUtc = createObject("java", "java.time.Instant").now()>
	<cfset var item = {}>
	<cfset var ev = {}>
	<cfloop query="rows">
		<cfset ev = getEvent(rows.PostRef)>
		<cfif structIsEmpty(ev)><cfcontinue></cfif>
		<cfset item = {
			postId: rows.PostRef,
			title: rows.Title,
			whenText: whenText(ev),
			status: ev.status,
			isPast: (not nowUtc.isBefore(createObject("java", "java.time.Instant").parse(ev.endUtc))),
			hasRsvp: ev.webFormId gt 0,
			people: val(rows.People),
			capacity: val(rows.Capacity),
			signups: val(rows.Signups)
		}>
		<cfif item.isPast><cfset arrayPrepend(past, item)><cfelse><cfset arrayAppend(upcoming, item)></cfif>
	</cfloop>
	<cfloop array="#past#" index="item"><cfset arrayAppend(upcoming, item)></cfloop>
	<cfreturn upcoming>
</cffunction>

<cffunction name="getLocationIds" access="public" returntype="array" output="false" hint="The LocationOption ids an event offers, in order.">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var rows = queryExecute("SELECT LocationOptionRef FROM LocationOptionLookup WHERE PostRef = :postId AND BookingTypeRef = 0 ORDER BY SortOrder, LocationOptionLookupId",
		{ postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } })>
	<cfset var ids = []>
	<cfloop query="rows"><cfset arrayAppend(ids, rows.LocationOptionRef)></cfloop>
	<cfreturn ids>
</cffunction>

<cffunction name="getStatuses" access="public" returntype="array" output="false">
	<cfreturn [ { value: "scheduled", label: "Scheduled" }, { value: "postponed", label: "Postponed" }, { value: "cancelled", label: "Cancelled" } ]>
</cffunction>

<!--- ********************************************************************************************************************
	Saving
********************************************************************************************************************* --->

<cffunction name="saveEvent" access="public" returntype="struct" output="false"
		hint="Adds or updates the event on a post. Returns { success, errors[] }; nothing is saved when something is wrong.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="data" type="struct" required="true" hint="startDate, startTime, endDate, endTime (yyyy-mm-dd / HH:mm), allDay, timeZone, locationIds (list), status, organizerName, organizerUrl, cost, ticketUrl; RSVP: webFormId (0 = none), capacity (0 = no limit), askPartySize, maxPartySize, rsvpClosesDate and rsvpClosesTime (empty = when the event starts); price (per person, 0 = free) and refundHours.">
	<cfset var d = normalize(arguments.data)>
	<cfset var result = { success: false, errors: [] }>
	<cfset var startLocal = "">
	<cfset var endLocal = "">
	<cfset var startUtc = "">
	<cfset var endUtc = "">
	<cfset var found = []>
	<cfset var entity = "">
	<cfset var id = "">
	<cfset var order = 0>
	<cfset var lookup = "">
	<cfset var rsvpClosesLocal = "">
	<cfset var rsvpForm = {}>
	<cfset var rsvpField = "">
	<cfset var hasEmail = false>
	<cfset var post = entityLoadByPK("Post", javacast("int", arguments.postId))>

	<cfif isNull(post)>
		<cfset arrayAppend(result.errors, "The post wasn't found. Save the post first.")>
		<cfreturn result>
	</cfif>
	<!--- When --->
	<cfif not isLocalDate(d.startDate)><cfset arrayAppend(result.errors, "Choose the day the event starts.")></cfif>
	<cfif not len(d.endDate)><cfset d.endDate = d.startDate></cfif>
	<cfif not isLocalDate(d.endDate)><cfset arrayAppend(result.errors, "Choose the day the event ends.")></cfif>
	<cfif not d.allDay>
		<cfif not isTime24(d.startTime)><cfset arrayAppend(result.errors, "Choose the time the event starts.")></cfif>
		<cfif not isTime24(d.endTime)><cfset arrayAppend(result.errors, "Choose the time the event ends.")></cfif>
	</cfif>
	<cfif not isValidTimeZone(d.timeZone)><cfset arrayAppend(result.errors, "Choose the event's time zone from the list.")></cfif>
	<cfif not arrayLen(result.errors)>
		<cfset startLocal = d.startDate & " " & (d.allDay ? "00:00" : d.startTime)>
		<cfset endLocal = d.endDate & " " & (d.allDay ? "23:59" : d.endTime)>
		<cfif endLocal lte startLocal>
			<cfset arrayAppend(result.errors, "The event has to end after it starts.")>
		<cfelse>
			<cfset startUtc = localToUtc(startLocal, d.timeZone)>
			<cfset endUtc = localToUtc(endLocal, d.timeZone)>
		</cfif>
	</cfif>
	<!--- The rest --->
	<cfif not listFind(variables.statuses, d.status)><cfset arrayAppend(result.errors, "Choose the event's status.")></cfif>
	<cfif len(d.organizerName) gt 125><cfset arrayAppend(result.errors, "The organizer's name is too long.")></cfif>
	<!--- The organizer can be one of the People cards (2026-10-16): the link is then person:user:5 or person:guest:3, and the
	name is the card's own, so the card and the search engine data always show the current name. --->
	<cfif left(d.organizerUrl, 7) eq "person:">
		<cfset local.organizerCard = getPeople().getCard(mid(d.organizerUrl, 8, 50))>
		<cfif structIsEmpty(local.organizerCard)>
			<cfset arrayAppend(result.errors, "Choose who organizes the event.")>
		<cfelse>
			<cfset d.organizerName = local.organizerCard.name>
		</cfif>
	<cfelseif len(d.organizerUrl) and not isWebAddress(d.organizerUrl)>
		<cfset arrayAppend(result.errors, "The organizer's link has to start with http:// or https://.")>
	</cfif>
	<cfif len(d.cost) gt 125><cfset arrayAppend(result.errors, "The cost is too long; keep it short, eg. $20 or Free.")></cfif>
	<cfif len(d.ticketUrl) and not isWebAddress(d.ticketUrl)><cfset arrayAppend(result.errors, "The tickets link has to start with http:// or https://.")></cfif>
	<cfloop list="#d.locationIds#" index="id">
		<cfif not isValid("integer", id) or structIsEmpty(application.locations.getLocation(id))>
			<cfset arrayAppend(result.errors, "One of the locations no longer exists. Please choose again.")>
			<cfbreak>
		</cfif>
	</cfloop>
	<!--- RSVP --->
	<cfif d.webFormId gt 0>
		<cfset rsvpForm = application.webForms.getForm(webFormId = d.webFormId)>
		<cfif structIsEmpty(rsvpForm)>
			<cfset arrayAppend(result.errors, "The RSVP form no longer exists. Please choose again.")>
		<cfelse>
			<!--- The confirmation, the cancel link and the duplicate check all need the person's email address. --->
			<cfloop array="#rsvpForm.fields#" index="rsvpField">
				<cfif rsvpField.fieldType eq "email"><cfset hasEmail = true></cfif>
			</cfloop>
			<cfif not hasEmail>
				<cfset arrayAppend(result.errors, "The RSVP form needs an Email field, for the confirmation and the cancel link. Add one in Forms, or choose another form.")>
			</cfif>
		</cfif>
	</cfif>
	<cfif not isValid("integer", d.capacity) or d.capacity lt 0 or d.capacity gt 1000000><cfset arrayAppend(result.errors, "Capacity has to be a whole number of people (or empty for no limit).")></cfif>
	<cfif not isValid("integer", d.maxPartySize) or d.maxPartySize lt 1 or d.maxPartySize gt 50><cfset arrayAppend(result.errors, "The most people per sign-up has to be between 1 and 50.")></cfif>
	<!--- Paid sign-ups: a price per person, paid through Stripe when signing up. --->
	<cfif not reFind("^\d{1,7}(\.\d{1,2})?$", d.price)>
		<cfset arrayAppend(result.errors, "The price has to be an amount such as 20 or 12.50 (or empty for free).")>
	<cfelseif d.price gt 0>
		<cfif d.webFormId lte 0>
			<cfset arrayAppend(result.errors, "A price needs a sign-up form: people pay when they sign up.")>
		<cfelseif not application.payments.getStatus().ready>
			<cfset arrayAppend(result.errors, "To charge for sign-ups, set up Payments in Blog Options first.")>
		</cfif>
	</cfif>
	<cfif not isValid("integer", d.refundHours) or d.refundHours lt 0 or d.refundHours gt 8760><cfset arrayAppend(result.errors, "Refunds has to be a whole number of hours (0 for no refunds).")></cfif>
	<cfif len(d.rsvpClosesDate)>
		<cfif not isLocalDate(d.rsvpClosesDate) or not isTime24(d.rsvpClosesTime)>
			<cfset arrayAppend(result.errors, "Choose the day and time sign-ups close, or leave both empty.")>
		<cfelse>
			<cfset rsvpClosesLocal = d.rsvpClosesDate & " " & d.rsvpClosesTime>
			<cfif len(endLocal) and rsvpClosesLocal gt endLocal>
				<cfset arrayAppend(result.errors, "Sign-ups have to close before the event ends.")>
			</cfif>
		</cfif>
	</cfif>
	<cfif arrayLen(result.errors)>
		<cfreturn result>
	</cfif>

	<cftransaction>
		<cfset found = ormExecuteQuery("FROM BlogEvent WHERE BlogRef = :blogId AND PostRef = :postId", { blogId = javacast("int", application.BlogDbObj.getBlogId()), postId = javacast("int", arguments.postId) })>
		<cfif arrayLen(found)>
			<cfset entity = found[1]>
		<cfelse>
			<cfset entity = entityNew("BlogEvent")>
			<cfset entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()))>
			<cfset entity.setPostRef(javacast("int", arguments.postId))>
			<cfset entity.setCreated(now())>
			<cfset entity.setWebFormRef(javacast("int", 0))>
			<cfset entity.setCapacity(javacast("int", 0))>
			<cfset entity.setAskPartySize(false)>
			<cfset entity.setMaxPartySize(javacast("int", 1))>
			<cfset entity.setRsvpClosesLocal("")>
		</cfif>
		<cfset entity.setStartLocal(startLocal)>
		<cfset entity.setEndLocal(endLocal)>
		<cfset entity.setTimeZone(d.timeZone)>
		<cfset entity.setStartUtc(startUtc)>
		<cfset entity.setEndUtc(endUtc)>
		<cfset entity.setAllDay(d.allDay)>
		<cfset entity.setStatus(d.status)>
		<cfset entity.setOrganizerName(d.organizerName)>
		<cfset entity.setOrganizerUrl(d.organizerUrl)>
		<cfset entity.setCost(d.cost)>
		<cfset entity.setTicketUrl(d.ticketUrl)>
		<cfset entity.setWebFormRef(javacast("int", d.webFormId))>
		<cfset entity.setCapacity(javacast("int", d.capacity))>
		<cfset entity.setAskPartySize(d.askPartySize)>
		<cfset entity.setMaxPartySize(javacast("int", d.maxPartySize))>
		<cfset entity.setRsvpClosesLocal(rsvpClosesLocal)>
		<cfset entity.setPrice(javacast("bigdecimal", val(d.price)))>
		<cfset entity.setRefundHours(javacast("int", d.refundHours))>
		<cfset entity.setUpdated(now())>
		<cfset entitySave(entity)>
		<!--- Where: replace the event's locations, in the order given. --->
		<cfset queryExecute("DELETE FROM LocationOptionLookup WHERE PostRef = :postId AND BookingTypeRef = 0", { postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } })>
		<cfloop list="#d.locationIds#" index="id">
			<cfset order++>
			<cfset lookup = entityNew("LocationOptionLookup")>
			<cfset lookup.setLocationOptionRef(javacast("int", id))>
			<cfset lookup.setBookingTypeRef(javacast("int", 0))>
			<cfset lookup.setPostRef(javacast("int", arguments.postId))>
			<cfset lookup.setSortOrder(javacast("int", order))>
			<cfset lookup.setDate(now())>
			<cfset entitySave(lookup)>
		</cfloop>
	</cftransaction>
	<cfset result.success = true>
	<cfreturn result>
</cffunction>

<cffunction name="deleteEvent" access="public" returntype="boolean" output="false" hint="Takes the event off a post (the post itself stays).">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } }>
	<!--- Who was signed up, so the member group it gave can go once the event is gone (step 7). --->
	<cfset local.eventGone = getEvent(arguments.postId)>
	<cftransaction>
		<cfset queryExecute("DELETE FROM LocationOptionLookup WHERE PostRef = :postId AND BookingTypeRef = 0", params)>
		<cfset queryExecute("DELETE FROM BlogEvent WHERE BlogRef = :blogId AND PostRef = :postId", params)>
	</cftransaction>
	<cfif val(local.eventGone.eventId ?: 0)><cfset syncEventMemberGroups(local.eventGone.eventId)></cfif>
	<cfreturn true>
</cffunction>

<cffunction name="isLocationUsed" access="public" returntype="boolean" output="false" hint="Whether any event offers a location (it can't be deleted while one does).">
	<cfargument name="locationOptionId" type="numeric" required="true">
	<cfreturn queryExecute("SELECT COUNT(*) AS n FROM LocationOptionLookup WHERE LocationOptionRef = :id AND PostRef > 0 AND BookingTypeRef = 0",
		{ id = { value = arguments.locationOptionId, cfsqltype = "cf_sql_integer" } }).n gt 0>
</cffunction>

<!--- ********************************************************************************************************************
	Private
********************************************************************************************************************* --->

<cffunction name="normalize" access="private" returntype="struct" output="false">
	<cfargument name="data" type="struct" required="true">
	<cfset var d = {}>
	<cfset var field = "">
	<cfset var ids = "">
	<cfset var id = "">
	<cfloop list="startDate,startTime,endDate,endTime,timeZone,status,organizerName,organizerUrl,cost,ticketUrl,locationIds,rsvpClosesDate,rsvpClosesTime" index="field">
		<cfset d[field] = structKeyExists(arguments.data, field) ? trim(arguments.data[field]) : "">
	</cfloop>
	<cfset d.allDay = structKeyExists(arguments.data, "allDay") and isBoolean(arguments.data.allDay) and arguments.data.allDay>
	<cfif not len(d.status)><cfset d.status = "scheduled"></cfif>
	<cfset d.webFormId = structKeyExists(arguments.data, "webFormId") and isValid("integer", arguments.data.webFormId) ? int(arguments.data.webFormId) : 0>
	<cfset d.capacity = structKeyExists(arguments.data, "capacity") and len(trim(arguments.data.capacity)) ? trim(arguments.data.capacity) : 0>
	<cfset d.askPartySize = structKeyExists(arguments.data, "askPartySize") and isBoolean(arguments.data.askPartySize) and arguments.data.askPartySize>
	<cfset d.maxPartySize = structKeyExists(arguments.data, "maxPartySize") and len(trim(arguments.data.maxPartySize)) ? trim(arguments.data.maxPartySize) : 1>
	<cfif not d.askPartySize><cfset d.maxPartySize = 1></cfif>
	<cfset d.price = structKeyExists(arguments.data, "price") and len(trim(arguments.data.price)) ? reReplace(trim(arguments.data.price), "[^0-9.]", "", "all") : "0">
	<cfif not len(d.price)><cfset d.price = "0"></cfif>
	<cfset d.refundHours = structKeyExists(arguments.data, "refundHours") and len(trim(arguments.data.refundHours)) ? trim(arguments.data.refundHours) : 24>
	<!--- Each location once, in the order given. --->
	<cfloop list="#d.locationIds#" index="id">
		<cfif not listFind(ids, trim(id))><cfset ids = listAppend(ids, trim(id))></cfif>
	</cfloop>
	<cfset d.locationIds = ids>
	<cfreturn d>
</cffunction>

<cffunction name="localToUtc" access="public" returntype="string" output="false" hint="'yyyy-mm-dd HH:mm' in a time zone as an ISO 8601 UTC instant, eg. 2026-11-05T02:00:00Z.">
	<cfargument name="localText" type="string" required="true">
	<cfargument name="zoneId" type="string" required="true">
	<cfset var formatter = createObject("java", "java.time.format.DateTimeFormatter").ofPattern("yyyy-MM-dd HH:mm")>
	<cfset var wallClock = createObject("java", "java.time.LocalDateTime").parse(arguments.localText, formatter)>
	<cfreturn wallClock.atZone(createObject("java", "java.time.ZoneId").of(arguments.zoneId)).toInstant().toString()>
</cffunction>

<cffunction name="isLocalDate" access="private" returntype="boolean" output="false">
	<cfargument name="text" type="string" required="true">
	<cfif not reFind("^\d{4}-\d{2}-\d{2}$", arguments.text)><cfreturn false></cfif>
	<cftry>
		<cfset createObject("java", "java.time.LocalDate").parse(arguments.text)>
		<cfreturn true>
		<cfcatch type="any"><cfreturn false></cfcatch>
	</cftry>
</cffunction>

<cffunction name="isTime24" access="private" returntype="boolean" output="false">
	<cfargument name="text" type="string" required="true">
	<cfreturn reFind("^([01]\d|2[0-3]):[0-5]\d$", arguments.text) gt 0>
</cffunction>

<cffunction name="isValidTimeZone" access="private" returntype="boolean" output="false">
	<cfargument name="zone" type="string" required="true">
	<cfif not len(arguments.zone) or not (reFind("^[A-Za-z]+(/[A-Za-z0-9_+\-]+)+$", arguments.zone) or arguments.zone eq "UTC")>
		<cfreturn false>
	</cfif>
	<cftry>
		<cfset createObject("java", "java.time.ZoneId").of(arguments.zone)>
		<cfreturn true>
		<cfcatch type="any"><cfreturn false></cfcatch>
	</cftry>
</cffunction>

<cffunction name="isWebAddress" access="private" returntype="boolean" output="false">
	<cfargument name="text" type="string" required="true">
	<cfreturn len(arguments.text) lte 500 and reFindNoCase("^https?://[^\s<>""']+$", arguments.text) gt 0>
</cffunction>

<cffunction name="valueOrEmpty" access="private" returntype="string" output="false">
	<cfargument name="value" required="false">
	<cfif isNull(arguments.value)><cfreturn ""></cfif>
	<cfreturn arguments.value>
</cffunction>

<cffunction name="isTrue" access="private" returntype="boolean" output="false">
	<cfargument name="value" required="false">
	<cfargument name="defaultValue" type="boolean" required="false" default="false">
	<cfif isNull(arguments.value) or not isBoolean(arguments.value)><cfreturn arguments.defaultValue></cfif>
	<cfreturn arguments.value>
</cffunction>

<!--- ********************************************************************************************************************
	RSVP (2026-10-15): a form attached to the event. Capacity counts people (a sign-up for 3 takes 3 places); empty capacity
	means no limit. Each sign-up is a WebFormSubmission with EventRef, PartySize and LocationOptionRef, saved as confirmed with
	a ManageToken for its cancel link. ProxyController's submitWebForm checks and saves inside the form's lock, so two people
	can't both take the last place. Cancelled sign-ups stay (shown as cancelled) and free their places. No waitlist.
********************************************************************************************************************* --->

<cffunction name="getRsvpState" access="public" returntype="struct" output="false"
		hint="Whether sign-ups are open right now: { open, message (why not, for the visitor), capacity (0 = no limit), taken (people), placesLeft (-1 = no limit), maxParty (the most one sign-up may bring) }.">
	<cfargument name="ev" type="struct" required="true">
	<cfset var state = { open: false, message: "", capacity: arguments.ev.capacity, taken: 0, placesLeft: -1, maxParty: 1, paid: false, priceText: "" }>
	<cfif arguments.ev.webFormId lte 0>
		<cfreturn state>
	</cfif>
	<!--- Paid (2026-10-15): only while Stripe is set up; otherwise sign-ups pause rather than go through unpaid. --->
	<cfif arguments.ev.price gt 0>
		<cfset state.paid = true>
		<cfset state.priceText = application.payments.formatMoney(arguments.ev.price) & " per person, paid online when you sign up." & (arguments.ev.refundHours gt 0 ? " Cancel at least " & refundWindowText(arguments.ev.refundHours) & " before the start for a full refund." : "")>
	</cfif>
	<cfset state.taken = getPlacesTaken(arguments.ev.eventId)>
	<cfif arguments.ev.capacity gt 0>
		<cfset state.placesLeft = max(arguments.ev.capacity - state.taken, 0)>
	</cfif>
	<cfif arguments.ev.status eq "cancelled">
		<cfset state.message = "This event is cancelled.">
	<cfelseif arguments.ev.status eq "postponed">
		<cfset state.message = "Sign-ups are paused while the event is postponed.">
	<cfelseif not createObject("java", "java.time.Instant").now().isBefore(createObject("java", "java.time.Instant").parse(getRsvpCloseUtc(arguments.ev)))>
		<cfset state.message = "Sign-ups are closed.">
	<cfelseif state.placesLeft eq 0>
		<cfset state.message = "This event is full.">
	<cfelseif state.paid and not application.payments.getStatus().ready>
		<cfset state.message = "Sign-ups are paused for the moment. Please check back soon.">
	<cfelse>
		<cfset state.open = true>
		<cfset state.maxParty = arguments.ev.askPartySize ? arguments.ev.maxPartySize : 1>
		<cfif state.placesLeft gt 0>
			<cfset state.maxParty = min(state.maxParty, state.placesLeft)>
		</cfif>
	</cfif>
	<cfreturn state>
</cffunction>

<cffunction name="getRsvpCloseUtc" access="public" returntype="string" output="false" hint="When sign-ups close: the owner's closing time, or 24 hours before the event starts (owner, 10-16; it was the start).">
	<cfargument name="ev" type="struct" required="true">
	<cfif len(arguments.ev.rsvpClosesLocal)>
		<cftry>
			<cfreturn localToUtc(arguments.ev.rsvpClosesLocal, arguments.ev.timeZone)>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>
	<cftry>
		<cfreturn createObject("java", "java.time.Instant").parse(arguments.ev.startUtc).minusSeconds(86400).toString()>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfreturn arguments.ev.startUtc>
</cffunction>

<cffunction name="getPlacesTaken" access="public" returntype="numeric" output="false" hint="The people counted by an event's confirmed sign-ups.">
	<cfargument name="eventId" type="numeric" required="true">
	<!--- Places held while someone is on the payment page count too, until the hold runs out. --->
	<cfset var rows = queryExecute("SELECT SUM(PartySize) AS People FROM WebFormSubmission WHERE EventRef = :id AND (Status = 'confirmed' OR (Status = 'held' AND HoldExpiresAt > :now))",
		{ id = { value = arguments.eventId, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } })>
	<cfreturn val(rows.People)>
</cffunction>

<cffunction name="isSignedUp" access="public" returntype="boolean" output="false" hint="Whether this email already has a place at the event (confirmed, or held while paying).">
	<cfargument name="eventId" type="numeric" required="true">
	<cfargument name="email" type="string" required="true">
	<cfreturn queryExecute("SELECT COUNT(*) AS n FROM WebFormSubmission WHERE EventRef = :id AND LOWER(Email) = :email AND (Status = 'confirmed' OR (Status = 'held' AND HoldExpiresAt > :now))",
		{ id = { value = arguments.eventId, cfsqltype = "cf_sql_integer" }, email = { value = lCase(trim(arguments.email)), cfsqltype = "cf_sql_varchar" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } }).n gt 0>
</cffunction>

<cffunction name="checkRsvp" access="public" returntype="struct" output="false"
		hint="Checks the event part of a sign-up (call inside the form's lock, right before saving): open, the party size, the way to attend, duplicates and the places left. Returns { valid, errors: { field: message }, message, partySize, locationOptionId }.">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="email" type="string" required="true">
	<cfargument name="partySize" required="false" default="1">
	<cfargument name="locationOptionId" required="false" default="0">
	<cfset var state = getRsvpState(arguments.ev)>
	<cfset var result = { valid: false, errors: {}, message: "", partySize: 1, locationOptionId: 0 }>
	<cfif not state.open>
		<cfset result.message = state.message>
		<cfreturn result>
	</cfif>
	<!--- How many --->
	<cfif arguments.ev.askPartySize>
		<cfif not isValid("integer", arguments.partySize) or arguments.partySize lt 1 or arguments.partySize gt arguments.ev.maxPartySize>
			<cfset result.errors[ "rsvpPartySize" ] = "Please choose how many people are coming.">
		<cfelse>
			<cfset result.partySize = int(arguments.partySize)>
		</cfif>
	</cfif>
	<!--- Which way they'll attend: asked only when the event offers more than one. --->
	<cfif arrayLen(arguments.ev.locationIds) eq 1>
		<cfset result.locationOptionId = arguments.ev.locationIds[1]>
	<cfelseif arrayLen(arguments.ev.locationIds) gt 1>
		<cfif isValid("integer", arguments.locationOptionId) and arrayFind(arguments.ev.locationIds, int(arguments.locationOptionId))>
			<cfset result.locationOptionId = int(arguments.locationOptionId)>
		<cfelse>
			<cfset result.errors[ "rsvpLocation" ] = "Please choose how you'll attend.">
		</cfif>
	</cfif>
	<cfif not structIsEmpty(result.errors)>
		<cfreturn result>
	</cfif>
	<cfif isSignedUp(arguments.ev.eventId, arguments.email)>
		<cfset result.message = "You're already signed up - use the link in your confirmation email to cancel." & (arguments.ev.price gt 0 ? " If you just left the payment page, please wait a few minutes and try again." : "")>
		<cfreturn result>
	</cfif>
	<cfif state.placesLeft gte 0 and result.partySize gt state.placesLeft>
		<cfset result.message = state.placesLeft eq 1 ? "Sorry, only 1 place is left." : "Sorry, only #state.placesLeft# places are left.">
		<cfreturn result>
	</cfif>
	<cfset result.valid = true>
	<cfreturn result>
</cffunction>

<cffunction name="renderRsvpExtrasHtml" access="public" returntype="string" output="false"
		hint="The event's own questions, shown after the RSVP form's fields: how many people (when asked) and how they'll attend (when there's more than one way). Marked up like the form's fields; webForms.js sends them as rsvpPartySize and rsvpLocation.">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="state" type="struct" required="true">
	<cfargument name="idPrefix" type="string" required="true">
	<cfset var html = "">
	<cfset var n = 0>
	<cfset var place = "">
	<cfset var errorDiv = "">
	<cfif arguments.ev.askPartySize and arguments.state.maxParty gt 1>
		<cfset errorDiv = '<div class="galaxieWebFormError k-widget k-tooltip k-tooltip-validation k-invalid-msg" id="' & arguments.idPrefix & 'rsvpPartySize_error" role="alert" hidden="hidden"></div>'>
		<cfset html = html & '<div class="galaxieWebFormField" data-field="rsvpPartySize"><label for="' & arguments.idPrefix & 'rsvpPartySize">How many people are coming, including you? *</label><select id="' & arguments.idPrefix & 'rsvpPartySize" name="rsvpPartySize" style="width: 120px;" aria-describedby="' & arguments.idPrefix & 'rsvpPartySize_error">'>
		<cfloop from="1" to="#arguments.state.maxParty#" index="n">
			<cfset html = html & '<option value="' & n & '">' & n & '</option>'>
		</cfloop>
		<cfset html = html & '</select>' & errorDiv & '</div>'>
	</cfif>
	<cfif arrayLen(arguments.ev.locations) gt 1>
		<cfset html = html & '<div class="galaxieWebFormField" data-field="rsvpLocation" role="radiogroup" aria-labelledby="' & arguments.idPrefix & 'rsvpLocation_label"><div class="galaxieWebFormLabel" id="' & arguments.idPrefix & 'rsvpLocation_label">How will you attend? *</div>'>
		<cfloop array="#arguments.ev.locations#" index="place">
			<cfset html = html & '<div class="galaxieWebFormChoice"><input type="radio" class="k-radio" name="rsvpLocation" id="' & arguments.idPrefix & 'rsvpLocation' & place.locationOptionId & '" value="' & place.locationOptionId & '"> <label class="k-radio-label" for="' & arguments.idPrefix & 'rsvpLocation' & place.locationOptionId & '">' & encodeForHtml(place.label) & '</label></div>'>
		</cfloop>
		<cfset html = html & '<div class="galaxieWebFormError k-widget k-tooltip k-tooltip-validation k-invalid-msg" id="' & arguments.idPrefix & 'rsvpLocation_error" role="alert" hidden="hidden"></div></div>'>
	</cfif>
	<cfreturn html>
</cffunction>

<cffunction name="placesText" access="public" returntype="string" output="false" hint="eg. '12 of 40 places left', or '' with no limit.">
	<cfargument name="state" type="struct" required="true">
	<cfif arguments.state.placesLeft lt 0>
		<cfreturn "">
	</cfif>
	<cfreturn arguments.state.placesLeft & " of " & arguments.state.capacity & (arguments.state.capacity eq 1 ? " place" : " places") & " left">
</cffunction>

<cffunction name="getPostInfo" access="public" returntype="struct" output="false" hint="{ title, url } of the event's post (pending and removed posts too).">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var post = application.blog.getPostByPostId(postId = arguments.postId, showPendingPosts = true, showRemovedPosts = true)>
	<cfif not isArray(post) or not arrayLen(post)>
		<cfreturn { title: "", url: application.blogHostUrl }>
	</cfif>
	<cfreturn { title: post[1]["Title"], url: application.blog.makeLink(isPage = post[1]["IsPage"], postAlias = post[1]["PostAlias"], datePosted = post[1]["DatePosted"]) }>
</cffunction>

<cffunction name="getRsvp" access="public" returntype="struct" output="false"
		hint="One sign-up with its event, by id or by the token in its cancel link; empty when not found. { submissionId, eventId, postId, name, email, partySize, location (struct or empty), status (confirmed, cancelled, held while paying, expired), created, cancelledAt, manageToken, manageUrl, canCancel, paymentStatus, amountTotal, amountPaid, refundOnCancel, ev, title, postUrl, values }.">
	<cfargument name="submissionId" required="false" default="0">
	<cfargument name="token" type="string" required="false" default="">
	<cfset var rows = "">
	<cfset var sql = "SELECT s.WebFormSubmissionId, s.EventRef, s.Name, s.Email, s.PartySize, s.LocationOptionRef, s.Status, s.Created, s.CancelledAt, s.ManageToken, s.ValuesJson, s.PaymentStatus, s.AmountTotal, s.AmountPaid, s.HoldExpiresAt, e.PostRef
		FROM WebFormSubmission s INNER JOIN BlogEvent e ON e.EventId = s.EventRef
		WHERE e.BlogRef = :blogId AND s.EventRef > 0 AND ">
	<cfset var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }>
	<cfset var r = {}>
	<cfset var info = {}>
	<cfif reFind("^[a-f0-9]{64}$", arguments.token)>
		<cfset params.token = { value = arguments.token, cfsqltype = "cf_sql_varchar" }>
		<cfset rows = queryExecute(sql & "s.ManageToken = :token", params)>
	<cfelseif isValid("integer", arguments.submissionId) and arguments.submissionId gt 0>
		<cfset params.id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" }>
		<cfset rows = queryExecute(sql & "s.WebFormSubmissionId = :id", params)>
	<cfelse>
		<cfreturn {}>
	</cfif>
	<cfif not rows.recordCount>
		<cfreturn {}>
	</cfif>
	<cfset r = {
		submissionId: rows.WebFormSubmissionId,
		eventId: rows.EventRef,
		postId: rows.PostRef,
		name: valueOrEmpty(rows.Name),
		email: valueOrEmpty(rows.Email),
		partySize: max(val(rows.PartySize), 1),
		location: val(rows.LocationOptionRef) gt 0 ? application.locations.getLocation(rows.LocationOptionRef) : {},
		status: valueOrEmpty(rows.Status),
		created: rows.Created,
		cancelledAt: isNull(rows.CancelledAt) ? "" : rows.CancelledAt,
		manageToken: valueOrEmpty(rows.ManageToken),
		paymentStatus: len(valueOrEmpty(rows.PaymentStatus)) ? rows.PaymentStatus : "none",
		amountTotal: val(valueOrEmpty(rows.AmountTotal)),
		amountPaid: val(valueOrEmpty(rows.AmountPaid)),
		values: len(rows.ValuesJson) and isJSON(rows.ValuesJson) ? deserializeJSON(rows.ValuesJson) : {}
	}>
	<cfset r.manageUrl = application.blogHostUrl & "/?manageRsvp=" & r.manageToken>
	<cfset r.ev = getEvent(r.postId)>
	<cfset info = getPostInfo(r.postId)>
	<cfset r.title = info.title>
	<cfset r.postUrl = info.url>
	<!--- A cancel link stops working once the event has started. --->
	<cfset r.canCancel = r.status eq "confirmed" and not structIsEmpty(r.ev) and createObject("java", "java.time.Instant").now().isBefore(createObject("java", "java.time.Instant").parse(r.ev.startUtc))>
	<cfset r.refundOnCancel = r.canCancel ? getRefundOnCancel(r) : 0>
	<cfreturn r>
</cffunction>

<!--- ********************************************************************************************************************
	Paid sign-ups (2026-10-15), through the blog owner's Stripe account (Payments.cfc). The sign-up is saved as held, which
	takes its places for as long as the payment page stays open (variables.holdMinutes); the verified payment webhook
	(common/services/stripeWebhook.cfm) confirms it and sends the emails - never the browser. Going back from Stripe, or the
	checkout expiring, releases it. Cancelling refunds what was paid when it's at least the event's RefundHours before the start;
	the owner cancelling always refunds.
********************************************************************************************************************* --->

<cffunction name="getHoldMinutes" access="public" returntype="numeric" output="false" hint="How long a place is held while someone pays: a little longer than Stripe's payment page stays open (31 minutes).">
	<cfreturn 34>
</cffunction>

<cffunction name="confirmPaidRsvp" access="public" returntype="boolean" output="false"
		hint="Called for a verified payment webhook: confirms a held sign-up. Returns true when it changed, so a repeated webhook does nothing.">
	<cfargument name="submissionId" type="numeric" required="true">
	<cfargument name="amountPaid" required="true">
	<cfset var done = false>
	<cftransaction>
		<cfset done = queryExecute("SELECT COUNT(*) AS n FROM WebFormSubmission WHERE WebFormSubmissionId = :id AND EventRef > 0 AND Status IN ('held', 'expired')",
			{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } }).n gt 0>
		<cfif done>
			<cfset queryExecute("UPDATE WebFormSubmission SET Status = 'confirmed', PaymentStatus = 'paid', AmountPaid = :paid WHERE WebFormSubmissionId = :id",
				{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" }, paid = { value = val(arguments.amountPaid), cfsqltype = "cf_sql_decimal", scale = 2 } })>
		</cfif>
	</cftransaction>
	<!--- Admin notifications (2026-11-16): a sign-up held for payment is now confirmed. --->
	<cfif done>
		<cftry>
			<cfset local.row = queryExecute("SELECT EventRef, Name, PartySize FROM WebFormSubmission WHERE WebFormSubmissionId = :id", { id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } })>
			<cfset application.webForms.tellAdminsSignup(val(local.row.EventRef), local.row.Name ?: "", val(local.row.PartySize))>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>
	<!--- Paid: the sign-up now counts for its event's member group (step 7). --->
	<cfif done><cftry><cfset syncMemberGroups(getRsvp(submissionId = arguments.submissionId).email ?: "")><cfcatch type="any"></cfcatch></cftry></cfif>
	<cfreturn done>
</cffunction>

<cffunction name="expireHeldRsvp" access="public" returntype="boolean" output="false" hint="Releases a sign-up held for payment (they went back, or the checkout expired). Returns true when it was held.">
	<cfargument name="submissionId" type="numeric" required="true">
	<cfset var done = false>
	<cftransaction>
		<cfset done = queryExecute("SELECT COUNT(*) AS n FROM WebFormSubmission WHERE WebFormSubmissionId = :id AND EventRef > 0 AND Status = 'held'",
			{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } }).n gt 0>
		<cfif done>
			<cfset queryExecute("UPDATE WebFormSubmission SET Status = 'expired', PaymentStatus = 'expired' WHERE WebFormSubmissionId = :id",
				{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } })>
		</cfif>
	</cftransaction>
	<cfreturn done>
</cffunction>

<cffunction name="refreshRsvpPaymentStatus" access="public" returntype="void" output="false" hint="Sets a sign-up's PaymentStatus from its payments after a refund: refunded or partlyRefunded.">
	<cfargument name="submissionId" type="numeric" required="true">
	<cfset var totals = application.payments.getRsvpPaymentTotals(arguments.submissionId)>
	<cfif totals.refunded lte 0>
		<cfreturn>
	</cfif>
	<cftransaction>
		<cfset queryExecute("UPDATE WebFormSubmission SET PaymentStatus = :status WHERE WebFormSubmissionId = :id",
			{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" }, status = { value = totals.refunded gte totals.paid ? "refunded" : "partlyRefunded", cfsqltype = "cf_sql_varchar" } })>
	</cftransaction>
</cffunction>

<cffunction name="getRefundOnCancel" access="public" returntype="numeric" output="false"
		hint="What the person gets back if they cancel now: everything paid online when it's at least the event's RefundHours before the start, otherwise 0.">
	<cfargument name="rsvp" type="struct" required="true">
	<cfset var totals = "">
	<cfif structIsEmpty(arguments.rsvp.ev) or arguments.rsvp.ev.refundHours lte 0 or arguments.rsvp.amountPaid lte 0>
		<cfreturn 0>
	</cfif>
	<cfif createObject("java", "java.time.Instant").parse(arguments.rsvp.ev.startUtc).minusSeconds(javacast("long", arguments.rsvp.ev.refundHours * 3600)).isBefore(createObject("java", "java.time.Instant").now())>
		<cfreturn 0>
	</cfif>
	<cfset totals = application.payments.getRsvpPaymentTotals(arguments.rsvp.submissionId)>
	<cfreturn totals.refundable>
</cffunction>

<cffunction name="refundWindowText" access="public" returntype="string" output="false" hint="eg. '24 hours', '2 days'.">
	<cfargument name="hours" type="numeric" required="true">
	<cfif arguments.hours gte 48 and arguments.hours mod 24 eq 0>
		<cfreturn (arguments.hours / 24) & " days">
	</cfif>
	<cfreturn arguments.hours & (arguments.hours eq 1 ? " hour" : " hours")>
</cffunction>

<cffunction name="sendRsvpEmails" access="public" returntype="void" output="false"
		hint="The emails for a sign-up: 'confirmed' (to the person, with the calendar file), 'ownerNew' (a paid sign-up, to the form's notify addresses, once paid), 'cancelledByPerson' (to the person and the owner), 'cancelledByOwner' (to the person) or 'eventCancelled' (to the person, from Cancel all and refund). refunded is shown when money went back. A mail problem is logged and never undoes the sign-up.">
	<cfargument name="rsvp" type="struct" required="true" hint="From getRsvp().">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="refunded" required="false" default="0">
	<cfset var r = arguments.rsvp>
	<cfset var renderer = createObject("component", application.rendererComponentPath)>
	<cfset var utils = createObject("component", application.utilsComponentPath)>
	<cfset var owner = application.BlogDbObj.getBlogEmail()>
	<cfset var webForm = application.webForms.getForm(webFormId = r.ev.webFormId)>
	<cfset var recipients = (not structIsEmpty(webForm) and len(webForm.notifyEmails)) ? webForm.notifyEmails : owner>
	<cfset var emailBody = "">
	<cfset var details = "">
	<cfset var recipient = "">
	<cfset var field = "">
	<cfset var refundLine = val(arguments.refunded) gt 0 ? '<p>Refunded: ' & encodeForHtml(application.payments.formatMoney(arguments.refunded)) & '. It usually reaches your card within 5-10 days.</p>' : "">
	<cftry>
		<cfif listFind("confirmed,cancelledByPerson,cancelledByOwner,eventCancelled", arguments.kind) and isValid("email", r.email)>
			<cfset emailBody = renderer.renderEmail(
				email = r.email,
				emailTitle = arguments.kind eq "confirmed" ? "You have a place" : (arguments.kind eq "eventCancelled" ? "This event is cancelled" : "Your place is cancelled"),
				emailDesc = r.title,
				emailBody = rsvpEmailHtml(r, arguments.kind neq "confirmed", arguments.kind eq "cancelledByPerson") & (arguments.kind eq "cancelledByOwner" ? "<p>The organizer cancelled this sign-up. If you think that's a mistake, please reply to this email.</p>" : "") & (arguments.kind eq "eventCancelled" ? "<p>The event is cancelled, so your place is cancelled too. We're sorry for the change of plans.</p>" : "") & refundLine & (arguments.kind eq "confirmed" and structKeyExists(application, "members") ? application.members.invitationHtml(r.email) : ""),
				callToActionText = "See the event",
				callToActionLink = r.postUrl
			)>
			<cfif arguments.kind eq "confirmed">
				<cfset utils.mail(to = r.email, cc = "", subject = "You have a place: #r.title#", body = emailBody, attachmentName = "event.ics", attachmentContent = buildIcs(eventForRsvp(r), r.title, r.postUrl), attachmentType = "text/calendar")>
			<cfelse>
				<cfset utils.mail(to = r.email, cc = "", subject = (arguments.kind eq "eventCancelled" ? "Event cancelled: " : "Cancelled: ") & r.title, body = emailBody)>
			</cfif>
		</cfif>
		<!--- The owner: a new paid sign-up (free ones come with the form's own notification), and cancellations by the person. --->
		<cfif arguments.kind eq "ownerNew" or arguments.kind eq "cancelledByPerson">
			<cfif arguments.kind eq "ownerNew">
				<cfset details = '<table cellpadding="5" cellspacing="5" border="0" align="left">'>
				<cfif not structIsEmpty(webForm)>
					<cfloop array="#webForm.fields#" index="field">
						<cfset details = details & '<tr><td align="right" valign="top">' & encodeForHtml(field.label) & ':</td><td align="left">' & encodeForHtml(structKeyExists(r.values, field.fieldName) ? r.values[field.fieldName] : "") & '</td></tr>'>
					</cfloop>
				</cfif>
				<cfset details = details & '<tr><td align="right">People:</td><td align="left">' & r.partySize & '</td></tr>'>
				<cfif not structIsEmpty(r.location)><cfset details = details & '<tr><td align="right">How:</td><td align="left">' & encodeForHtml(r.location.label) & '</td></tr>'></cfif>
				<cfset details = details & '<tr><td align="right">Paid:</td><td align="left">' & encodeForHtml(application.payments.formatMoney(r.amountPaid)) & '</td></tr>'>
				<cfset details = details & '<tr><td align="right">Places taken:</td><td align="left">' & getPlacesTaken(r.eventId) & (r.ev.capacity gt 0 ? " of " & r.ev.capacity : "") & '</td></tr></table>'>
			<cfelse>
				<cfset details = "<p>" & encodeForHtml(len(r.name) ? r.name : r.email) & " (" & encodeForHtml(r.email) & ") cancelled their place" & (r.partySize gt 1 ? " for " & r.partySize & " people" : "") & " at " & encodeForHtml(r.title) & ". The places are free again.</p>" & (val(arguments.refunded) gt 0 ? "<p>Refunded to them: " & encodeForHtml(application.payments.formatMoney(arguments.refunded)) & "</p>" : "")>
			</cfif>
			<cfset emailBody = renderer.renderEmail(
				email = listFirst(recipients),
				emailTitle = arguments.kind eq "ownerNew" ? "New paid sign-up" : "Sign-up cancelled",
				emailDesc = r.title,
				emailBody = details,
				callToActionText = "",
				callToActionLink = ""
			)>
			<cfloop list="#recipients#" index="recipient">
				<cfif isValid("email", trim(recipient))>
					<cfset utils.mail(to = trim(recipient), subject = (arguments.kind eq "ownerNew" ? "New sign-up: " : "Sign-up cancelled: ") & r.title, body = emailBody)>
				</cfif>
			</cfloop>
		</cfif>
		<cfcatch type="any">
			<cflog file="galaxieBlogErrors" type="error" text="Event RSVP #r.submissionId# (#arguments.kind#): the email could not be sent: #cfcatch.message#">
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="cancelRsvp" access="public" returntype="boolean" output="false" hint="Marks a confirmed sign-up cancelled; it stays in the list and its places are free again.">
	<cfargument name="submissionId" type="numeric" required="true">
	<cfset var done = false>
	<cftransaction>
		<cfset done = queryExecute("SELECT COUNT(*) AS n FROM WebFormSubmission WHERE WebFormSubmissionId = :id AND EventRef > 0 AND Status = 'confirmed'",
			{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } }).n gt 0>
		<cfif done>
			<cfset queryExecute("UPDATE WebFormSubmission SET Status = 'cancelled', CancelledAt = :now WHERE WebFormSubmissionId = :id",
				{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } })>
		</cfif>
	</cftransaction>
	<!--- Cancelled: the member group it gave goes, unless something else still gives it (step 7). --->
	<cfif done><cftry><cfset syncMemberGroups(getRsvp(submissionId = arguments.submissionId).email ?: "")><cfcatch type="any"></cfcatch></cftry></cfif>
	<cfreturn done>
</cffunction>

<cffunction name="getRsvps" access="public" returntype="array" output="false" hint="An event's sign-ups for the owner, confirmed first, then cancelled; each oldest first.">
	<cfargument name="eventId" type="numeric" required="true">
	<cfset var rows = queryExecute("
		SELECT s.WebFormSubmissionId, s.Name, s.Email, s.PartySize, s.LocationOptionRef, s.Status, s.Created, s.CancelledAt, s.ValuesJson, s.PaymentStatus, s.AmountPaid, s.HoldExpiresAt
		FROM WebFormSubmission s INNER JOIN BlogEvent e ON e.EventId = s.EventRef
		WHERE s.EventRef = :id AND e.BlogRef = :blogId
		ORDER BY CASE WHEN s.Status = 'confirmed' THEN 0 ELSE 1 END, s.Created, s.WebFormSubmissionId",
		{ id = { value = arguments.eventId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } })>
	<cfset var list = []>
	<cfset var place = {}>
	<cfloop query="rows">
		<cfset place = val(rows.LocationOptionRef) gt 0 ? application.locations.getLocation(rows.LocationOptionRef) : {}>
		<cfset arrayAppend(list, {
			submissionId: rows.WebFormSubmissionId,
			name: valueOrEmpty(rows.Name),
			email: valueOrEmpty(rows.Email),
			partySize: max(val(rows.PartySize), 1),
			locationLabel: structIsEmpty(place) ? "" : place.label,
			status: valueOrEmpty(rows.Status),
			created: rows.Created,
			cancelledAt: isNull(rows.CancelledAt) ? "" : rows.CancelledAt,
			paymentStatus: len(valueOrEmpty(rows.PaymentStatus)) ? rows.PaymentStatus : "none",
			amountPaid: val(valueOrEmpty(rows.AmountPaid)),
			<!--- held = on the payment page now; expired = left without paying (or the hold ran out). --->
			paying: valueOrEmpty(rows.Status) eq "held" and isDate(rows.HoldExpiresAt) and rows.HoldExpiresAt gt now(),
			values: len(rows.ValuesJson) and isJSON(rows.ValuesJson) ? deserializeJSON(rows.ValuesJson) : {}
		})>
	</cfloop>
	<cfreturn list>
</cffunction>

<cffunction name="getRsvpsCsv" access="public" returntype="string" output="false" hint="An event's sign-ups as CSV: the form's fields, then people, how they'll attend, status and dates.">
	<cfargument name="ev" type="struct" required="true">
	<cfset var webForm = application.webForms.getForm(webFormId = arguments.ev.webFormId)>
	<cfset var fields = structIsEmpty(webForm) ? [] : webForm.fields>
	<cfset var field = "">
	<cfset var r = "">
	<cfset var cells = []>
	<cfset var CRLF = chr(13) & chr(10)>
	<cfset var csv = "">
	<cfloop array="#fields#" index="field"><cfset arrayAppend(cells, csvCell(field.label))></cfloop>
	<cfset arrayAppend(cells, "People,How,Status,Paid,Payment,Signed up,Cancelled")>
	<cfset csv = arrayToList(cells, ",") & CRLF>
	<cfloop array="#getRsvps(arguments.ev.eventId)#" index="r">
		<cfset cells = []>
		<cfloop array="#fields#" index="field">
			<cfset arrayAppend(cells, csvCell(structKeyExists(r.values, field.fieldName) ? r.values[field.fieldName] : ""))>
		</cfloop>
		<cfset arrayAppend(cells, r.partySize)>
		<cfset arrayAppend(cells, csvCell(r.locationLabel))>
		<cfset arrayAppend(cells, csvCell(r.status eq "held" and not r.paying ? "expired" : r.status))>
		<cfset arrayAppend(cells, r.amountPaid gt 0 ? numberFormat(r.amountPaid, "0.00") : "")>
		<cfset arrayAppend(cells, csvCell(r.paymentStatus eq "none" ? "" : r.paymentStatus))>
		<cfset arrayAppend(cells, isDate(r.created) ? dateTimeFormat(r.created, "yyyy-mm-dd HH:nn") : "")>
		<cfset arrayAppend(cells, isDate(r.cancelledAt) ? dateTimeFormat(r.cancelledAt, "yyyy-mm-dd HH:nn") : "")>
		<cfset csv = csv & arrayToList(cells, ",") & CRLF>
	</cfloop>
	<cfreturn csv>
</cffunction>

<cffunction name="rsvpEmailHtml" access="public" returntype="string" output="false"
		hint="The body of the email confirming a place (or its cancellation): the event, when, the way they chose to attend with its details, how many people, Add to Google Calendar, and the cancel link. Every value is encoded here.">
	<cfargument name="rsvp" type="struct" required="true" hint="From getRsvp().">
	<cfargument name="cancelled" type="boolean" required="false" default="false">
	<cfargument name="byPerson" type="boolean" required="false" default="true" hint="Cancelled by the person themselves (thanks them), or by the organizer.">
	<cfset var r = arguments.rsvp>
	<cfset var html = "">
	<cfset html = '<p><b>' & encodeForHtml(r.title) & '</b><br/>' & encodeForHtml(whenText(r.ev)) & '</p>'>
	<cfif arguments.cancelled>
		<cfset html = html & '<p>Your place is cancelled' & (r.partySize gt 1 ? ' (' & r.partySize & ' people)' : '') & '.' & (arguments.byPerson ? ' Thank you for letting us know.' : '') & '</p>'>
		<cfreturn html>
	</cfif>
	<cfset html = html & '<p>You have a place' & (r.partySize gt 1 ? ' for ' & r.partySize & ' people' : '') & '.' & (r.amountPaid gt 0 ? ' Paid: ' & encodeForHtml(application.payments.formatMoney(r.amountPaid)) & '.' : '') & '</p>'>
	<cfif not structIsEmpty(r.location)>
		<cfset html = html & '<p><b>' & encodeForHtml(r.location.label) & '</b></p>' & application.locations.getDetailsHtml(r.location)>
	<cfelseif arrayLen(r.ev.locations)>
		<cfset html = html & application.locations.getDetailsHtml(r.ev.locations[1])>
	</cfif>
	<cfset html = html & '<p><a href="' & encodeForHtmlAttribute(googleCalendarUrl(eventForRsvp(r), r.title, r.postUrl)) & '">Add to Google Calendar</a> - or open the attached calendar file (.ics) to add it to Outlook or Apple Calendar.</p>'>
	<cfset html = html & '<p>Can''t come after all? <a href="' & encodeForHtmlAttribute(r.manageUrl) & '">Cancel your place</a>, so someone else can have it.' & (r.amountPaid gt 0 ? (r.ev.refundHours gt 0 ? ' Cancel at least ' & refundWindowText(r.ev.refundHours) & ' before the start for a full refund.' : ' Payments aren''t refunded.') : '') & '</p>'>
	<cfreturn html>
</cffunction>

<cffunction name="eventForRsvp" access="public" returntype="struct" output="false" hint="The event as this person will attend it: only the way they chose, for their calendar link and .ics file.">
	<cfargument name="rsvp" type="struct" required="true">
	<cfset var ev = duplicate(arguments.rsvp.ev)>
	<cfif not structIsEmpty(arguments.rsvp.location)>
		<cfset ev.locations = [ arguments.rsvp.location ]>
	</cfif>
	<cfreturn ev>
</cffunction>

<cffunction name="csvCell" access="private" returntype="string" output="false">
	<cfargument name="value" required="true">
	<cfset var text = isSimpleValue(arguments.value) ? toString(arguments.value) : "">
	<!--- A cell starting with = + - @ would run as a formula in a spreadsheet. --->
	<cfif reFind("^[=+\-@]", text)><cfset text = "'" & text></cfif>
	<cfreturn '"' & replace(text, '"', '""', "all") & '"'>
</cffunction>

<!--- ********************************************************************************************************************
	Around the site (2026-10-15): the Upcoming Events pod (includes/templates/content/pods/upcomingEvents.cfm, a content
	template that Themes can switch off), the Events page (/events, includes/templates/eventListContentHtml.cfm), the public
	calendar feed (common/services/eventsFeed.cfm) and the event summary at the top of the subscriber email (Renderer.cfc).
	Only events on released posts are shown. The pod and the page are cached (cache/events, cleared by flushListings when an
	event changes, and after an hour so finished events move to Past).
********************************************************************************************************************* --->

<cffunction name="getPublicEvents" access="public" returntype="array" output="false"
		hint="Events visitors can see (released, not removed posts): upcoming (not ended yet, soonest first) or past (latest first). [{ postId, title, url, ev, isOver }]">
	<cfargument name="which" type="string" required="false" default="upcoming" hint="upcoming or past">
	<cfargument name="limit" type="numeric" required="false" default="0" hint="0 = all.">
	<cfset var rows = queryExecute("
		SELECT e.PostRef, e.EndUtc, p.Title, p.IsPage, p.PostAlias, p.DatePosted
		FROM BlogEvent e INNER JOIN Post p ON p.PostId = e.PostRef
		WHERE e.BlogRef = :blogId AND p.Released = 1 AND p.Remove = 0
		ORDER BY e.StartUtc", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } })>
	<cfset var list = []>
	<cfset var nowInstant = createObject("java", "java.time.Instant").now()>
	<cfset var isOver = false>
	<cfset var ev = {}>
	<cfset var reversed = []>
	<cfset var n = 0>
	<cfloop query="rows">
		<cftry>
			<cfset isOver = not nowInstant.isBefore(createObject("java", "java.time.Instant").parse(rows.EndUtc))>
			<cfcatch type="any"><cfcontinue></cfcatch>
		</cftry>
		<cfif (arguments.which eq "past") neq isOver>
			<cfcontinue>
		</cfif>
		<cfset ev = getEvent(rows.PostRef)>
		<cfif structIsEmpty(ev)><cfcontinue></cfif>
		<cfset arrayAppend(list, {
			postId: rows.PostRef,
			title: rows.Title,
			url: application.blog.makeLink(isPage = rows.IsPage, postAlias = rows.PostAlias, datePosted = rows.DatePosted),
			ev: ev,
			isOver: isOver
		})>
	</cfloop>
	<cfif arguments.which eq "past">
		<!--- Latest first. --->
		<cfset reversed = []>
		<cfloop from="#arrayLen(list)#" to="1" step="-1" index="n"><cfset arrayAppend(reversed, list[n])></cfloop>
		<cfset list = reversed>
	</cfif>
	<cfif arguments.limit gt 0 and arrayLen(list) gt arguments.limit>
		<cfset list = arraySlice(list, 1, arguments.limit)>
	</cfif>
	<cfreturn list>
</cffunction>

<cffunction name="getEventsPageUrl" access="public" returntype="string" output="false" hint="The Events page, eg. https://example.com/events (a Page or Page Collection with the alias 'events' wins, so link to it the same way).">
	<cfreturn application.blogHostUrl & (application.serverRewriteRuleInPlace ? "" : "/index.cfm") & "/events">
</cffunction>

<cffunction name="getFeedUrl" access="public" returntype="string" output="false" hint="The public calendar feed (iCal) of this blog's events.">
	<cfreturn application.blogHostUrl & "/common/services/eventsFeed.cfm">
</cffunction>

<cffunction name="ensurePodTemplate" access="public" returntype="void" output="false"
		hint="Makes sure the Upcoming Events pod has its ContentTemplate row (so Themes can switch it off). Run by the 4.9 update and, once per application start, by the sidebar; new installs get it the same way. Safe to run more than once.">
	<cfset var found = 0>
	<cfif structKeyExists(variables, "podTemplateChecked") and variables.podTemplateChecked>
		<cfreturn>
	</cfif>
	<!--- Only once per application start, also when it fails: the sidebar calls this on every page, and a failure that is
	retried every time turns into thousands of database errors (2,157 in three days on a live blog, 2026-10-18). --->
	<cfset variables.podTemplateChecked = true>
	<cftry>
		<cfset found = queryExecute("SELECT COUNT(*) AS Found FROM ContentTemplate WHERE ContentTemplateName = :name", { name = { value = "upcomingEventsPod", cfsqltype = "varchar" } }).Found>
		<cfif val(found) eq 0>
			<cfset addContentTemplateRow("upcomingEventsPod", "The upcoming events pod", "includes/templates/sideBar.cfm", "includes/layers/sideBar.cfm", 2)>
		</cfif>
		<cfcatch type="any">
			<cflog file="galaxieBlogErrors" type="error" text="Events: the Upcoming Events pod template could not be added: #cfcatch.message#">
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="addContentTemplateRow" access="public" returntype="void" output="false"
		hint="Adds a ContentTemplate row with plain SQL (2026-10-18). Not with entitySave: on blogs whose ContentTemplateId does not number itself (older SQL Server installs, where the installer gave every row its id), the ORM insert fails with 'Cannot insert the value NULL into column ContentTemplateId', and the failed entity stays in the ORM session. So: insert without an id first, and when the database refuses, give the row the next id.">
	<cfargument name="name" type="string" required="true">
	<cfargument name="description" type="string" required="true">
	<cfargument name="parentTemplatePath" type="string" required="true">
	<cfargument name="templatePath" type="string" required="true">
	<cfargument name="templateTypeId" type="numeric" required="true">
	<cfset var typeFound = queryExecute("SELECT COUNT(*) AS Found FROM ContentTemplateType WHERE ContentTemplateTypeId = :id", { id = { value = arguments.templateTypeId, cfsqltype = "integer" } })>
	<cfset var params = {
		typeRef = { value = arguments.templateTypeId, cfsqltype = "integer", null = (typeFound.Found eq 0) },
		parentPath = { value = arguments.parentTemplatePath, cfsqltype = "varchar" },
		name = { value = arguments.name, cfsqltype = "varchar" },
		description = { value = arguments.description, cfsqltype = "varchar" },
		path = { value = arguments.templatePath, cfsqltype = "varchar" },
		yes = { value = 1, cfsqltype = "bit" },
		no = { value = 0, cfsqltype = "bit" },
		now = { value = now(), cfsqltype = "timestamp" }
	}>
	<cfset var columns = "ContentTemplateTypeRef, ParentTemplatePath, ContentTemplateName, ContentTemplateDesc, ContentTemplatePath, ContentTemplateUrl, EnableContentTemplate, CustomOutput, Cache, Active, Date">
	<cfset var values = ":typeRef, :parentPath, :name, :description, :path, '', :yes, :no, :yes, :yes, :now">
	<cfset var nextId = "">
	<cftry>
		<cfset queryExecute("INSERT INTO ContentTemplate (#columns#) VALUES (#values#)", params)>
		<cfcatch type="database">
			<!--- The id does not number itself here: use the next one. --->
			<cfset nextId = queryExecute("SELECT COALESCE(MAX(ContentTemplateId), 0) + 1 AS NextId FROM ContentTemplate").NextId>
			<cfset params.id = { value = nextId, cfsqltype = "integer" }>
			<cfset queryExecute("INSERT INTO ContentTemplate (ContentTemplateId, #columns#) VALUES (:id, #values#)", params)>
		</cfcatch>
	</cftry>
</cffunction>

<!--- Which event posts show a location, a person (as host) or a form (for sign-ups) (2026-10-19, for 5.0): the cached page of
each shows that location, name or Sign up button, so editing one of them has to clear those pages. --->
<cffunction name="getPostIdsForLocation" access="public" returntype="array" output="false">
	<cfargument name="locationOptionId" type="numeric" required="true">
	<cfreturn postIdList(queryExecute("SELECT PostRef FROM LocationOptionLookup WHERE LocationOptionRef = :id AND PostRef > 0 AND BookingTypeRef = 0",
		{ id = { value = arguments.locationOptionId, cfsqltype = "cf_sql_integer" } }))>
</cffunction>

<cffunction name="getPostIdsForPerson" access="public" returntype="array" output="false" hint="The ref is a person card's, eg. guest:3 or user:5.">
	<cfargument name="ref" type="string" required="true">
	<cfreturn postIdList(queryExecute("SELECT PostRef FROM BlogEvent WHERE BlogRef = :blogId AND OrganizerUrl = :url",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, url = { value = "person:" & arguments.ref, cfsqltype = "cf_sql_varchar" } }))>
</cffunction>

<cffunction name="getPostIdsForForm" access="public" returntype="array" output="false">
	<cfargument name="webFormId" type="numeric" required="true">
	<cfreturn postIdList(queryExecute("SELECT PostRef FROM BlogEvent WHERE BlogRef = :blogId AND WebFormRef = :id",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, id = { value = arguments.webFormId, cfsqltype = "cf_sql_integer" } }))>
</cffunction>

<cffunction name="postIdList" access="private" returntype="array" output="false">
	<cfargument name="rows" type="query" required="true">
	<cfset var ids = []>
	<cfloop query="arguments.rows"><cfif val(arguments.rows.PostRef)><cfset arrayAppend(ids, arguments.rows.PostRef)></cfif></cfloop>
	<cfreturn ids>
</cffunction>

<cffunction name="flushEventPosts" access="public" returntype="void" output="false" hint="Clears the cached pages of these event posts, and the Events page and Upcoming Events pod.">
	<cfargument name="postIds" type="array" required="true">
	<cfset var postId = "">
	<cfloop array="#arguments.postIds#" index="postId">
		<cftry>
			<cfset application.blog.flushGalaxieCache(type = "post", postId = postId)>
			<cfcatch type="any"><!--- A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. ---></cfcatch>
		</cftry>
	</cfloop>
	<cfset flushListings()>
</cffunction>

<cffunction name="flushListings" access="public" returntype="void" output="false" hint="Clears the cached Upcoming Events pod and Events page, so they show an event's changes at once.">
	<cftry>
		<cfset application.blog.flushGalaxieCacheFiles(application.baseUrl & "/cache/events", ".cfm")>
		<cfcatch type="any"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="shortWhenText" access="public" returntype="string" output="false" hint="eg. 'Sat, Oct 17, 7:00 PM PDT' or 'Oct 17 - 18 (all day)'.">
	<cfargument name="ev" type="struct" required="true">
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<cfset var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone)>
	<cfif arguments.ev.allDay>
		<cfif s.toLocalDate().equals(e.toLocalDate())>
			<cfreturn s.format(formatter("EEE, MMM d")) & " (all day)">
		</cfif>
		<cfreturn s.format(formatter("MMM d")) & " - " & e.format(formatter("MMM d")) & " (all day)">
	</cfif>
	<cfreturn s.format(formatter("EEE, MMM d, h:mm a z"))>
</cffunction>

<cffunction name="dateBlockHtml" access="private" returntype="string" output="false">
	<cfargument name="ev" type="struct" required="true">
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<!--- The placard carries the date for screen readers too, as the text beside it may give only the weekday and time. --->
	<cfreturn '<div class="galaxieEventDate k-header" role="img" aria-label="' & encodeForHtmlAttribute(s.format(formatter("EEEE, MMMM d, yyyy"))) & '"><span class="galaxieEventMonth" aria-hidden="true">' & encodeForHtml(uCase(s.format(formatter("MMM")))) & '</span><span class="galaxieEventDay" aria-hidden="true">' & encodeForHtml(s.format(formatter("d"))) & '</span></div>'>
</cffunction>

<cffunction name="statusNote" access="private" returntype="string" output="false">
	<cfargument name="ev" type="struct" required="true">
	<cfif arguments.ev.status eq "cancelled"><cfreturn "Cancelled"></cfif>
	<cfif arguments.ev.status eq "postponed"><cfreturn "Postponed"></cfif>
	<cfreturn "">
</cffunction>

<cffunction name="renderPodHtml" access="public" returntype="string" output="false" hint="The Upcoming Events pod: the next few events, and links to all events and the calendar feed. Empty when there are none.">
	<cfargument name="limit" type="numeric" required="false" default="5">
	<cfset var list = getPublicEvents("upcoming", arguments.limit)>
	<cfset var item = {}>
	<cfset var html = "">
	<cfset var note = "">
	<cfif not arrayLen(list)>
		<cfreturn "">
	</cfif>
	<cfset html = '<ul class="galaxieEventPodList">'>
	<cfloop array="#list#" index="item">
		<cfset note = statusNote(item.ev)>
		<cfset html = html & '<li class="galaxieEventPodItem">' & dateBlockHtml(item.ev) & '<div class="galaxieEventPodText"><a href="' & encodeForHtmlAttribute(item.url) & '">' & encodeForHtml(item.title) & '</a><br/><span class="galaxieEventPodWhen">' & encodeForHtml(placardWhenText(item.ev, true)) & '</span>' & (len(note) ? ' <strong>' & note & '</strong>' : '') & '</div></li>'>
	</cfloop>
	<cfset html = html & '</ul><p class="galaxieEventPodLinks"><a href="' & encodeForHtmlAttribute(getEventsPageUrl()) & '">All events</a></p>'>
	<cfreturn html>
</cffunction>

<cffunction name="renderEventsPageHtml" access="public" returntype="string" output="false"
		hint="The Events page (/events): a month calendar of the event days, the upcoming events, the recent past ones, and subscribing to the calendar feed. The calendar and 'your time' are drawn in the browser.">
	<cfset var upcoming = getPublicEvents("upcoming")>
	<cfset var past = getPublicEvents("past", 10)>
	<cfset var html = createObject("java", "java.lang.StringBuilder").init()>
	<cfset var item = {}>
	<cfset var days = []>
	<cfset var feed = getFeedUrl()>
	<cfset var webcal = reReplace(feed, "^https?://", "webcal://")>
	<!--- The blog page's thin dividers - topContent headings, a bottomContent foot (owner, 10-16) - without a post's box around the
	page (owner, 10-17: the box made it look crowded). The lines come from .galaxieEventsPage in blogContentCss.cfm. --->
	<cfset html.append('<div class="galaxieEventsPage"><h1 class="topContent">Events</h1>')>
	<cfset local.feedHtml = ('<p class="galaxieEventsFeed bottomContent">Add every event to your own calendar: <a href="' & encodeForHtmlAttribute(webcal) & '">Subscribe in your calendar app</a> &middot; <a href="' & encodeForHtmlAttribute("https://calendar.google.com/calendar/render?cid=" & encodeForUrl(webcal)) & '" rel="noopener" target="_blank">Add to Google Calendar</a>. New events show up there by themselves.</p>')>
	<!--- The month calendar: event days are highlighted; picking one jumps to its events. --->
	<cfloop array="#upcoming#" index="item">
		<cfset arrayAppend(days, zoned(item.ev.startUtc, item.ev.timeZone).toLocalDate().toString())>
	</cfloop>
	<cfloop array="#past#" index="item">
		<cfset arrayAppend(days, zoned(item.ev.startUtc, item.ev.timeZone).toLocalDate().toString())>
	</cfloop>
	<cfset html.append('<div id="galaxieEventsCalendar" class="galaxieEventsCalendar" data-days="' & encodeForHtmlAttribute(serializeJson(days)) & '"></div>')>
	<cfset html.append('<h2 class="topContent galaxieEventsHeading">Coming up</h2>')>
	<!--- The events alternate k-content / k-alt so each one stands apart (owner, 10-16); each list starts on k-content. --->
	<cfset var itemIndex = 0>
	<cfif arrayLen(upcoming)>
		<cfloop array="#upcoming#" index="item"><cfset itemIndex++><cfset html.append(listItemHtml(item, itemIndex))></cfloop>
	<cfelse>
		<cfset html.append('<p>No events are planned right now. Subscribe above to hear about the next one.</p>')>
	</cfif>
	<cfif arrayLen(past)>
		<cfset html.append('<h2 class="topContent galaxieEventsHeading">Past events</h2>')>
		<cfset itemIndex = 0>
		<cfloop array="#past#" index="item"><cfset itemIndex++><cfset html.append(listItemHtml(item, itemIndex))></cfloop>
	</cfif>
	<cfset html.append(local.feedHtml & '</div>')>
	<cfset html.append(eventsPageScript())>
	<cfreturn html.toString()>
</cffunction>

<cffunction name="listItemHtml" access="private" returntype="string" output="false" hint="One event on the Events page.">
	<cfargument name="item" type="struct" required="true">
	<cfargument name="position" type="numeric" required="false" default="1" hint="1-based place in its list: odd is k-content, even is k-alt.">
	<cfset var ev = arguments.item.ev>
	<cfset var place = "">
	<cfset var ways = []>
	<cfset var note = statusNote(ev)>
	<cfset var html = "">
	<cfloop array="#ev.locations#" index="place"><cfset arrayAppend(ways, place.label)></cfloop>
	<cfset html = '<div class="galaxieEventCard galaxieEventsItem ' & (arguments.position mod 2 ? 'k-content' : 'k-alt') & (arguments.item.isOver ? ' galaxieEventIsOver' : '') & '" data-day="' & zoned(ev.startUtc, ev.timeZone).toLocalDate().toString() & '" data-start-utc="' & encodeForHtmlAttribute(ev.startUtc) & '" data-end-utc="' & encodeForHtmlAttribute(ev.endUtc) & '" data-zone="' & encodeForHtmlAttribute(ev.timeZone) & '" data-all-day="' & (ev.allDay ? "true" : "false") & '">'>
	<cfset html = html & dateBlockHtml(ev) & '<div class="galaxieEventBody">'>
	<cfset html = html & '<h3 class="galaxieEventsItemTitle"><a href="' & encodeForHtmlAttribute(arguments.item.url) & '">' & encodeForHtml(arguments.item.title) & '</a></h3>'>
	<cfif len(note)><cfset html = html & '<p class="galaxieEventStatus"><strong>' & note & '</strong></p>'></cfif>
	<cfset html = html & '<p class="galaxieEventWhen">' & encodeForHtml(placardWhenText(ev)) & '<span class="galaxieEventYourTime"></span></p>'>
	<cfif arrayLen(ways)><cfset html = html & '<p>' & encodeForHtml(arrayToList(ways, " or ")) & '</p>'></cfif>
	<cfif ev.price gt 0>
		<cfset html = html & '<p>' & encodeForHtml(application.payments.formatMoney(ev.price)) & ' per person</p>'>
	<cfelseif len(ev.cost)>
		<cfset html = html & '<p>' & encodeForHtml(ev.cost) & '</p>'>
	</cfif>
	<cfif not arguments.item.isOver and ev.status neq "cancelled">
		<cfset html = html & '<p><a class="k-button" href="' & encodeForHtmlAttribute(arguments.item.url) & '">' & (ev.webFormId gt 0 ? "Details and sign-up" : "Details") & '</a></p>'>
	</cfif>
	<cfreturn html & '</div></div>'>
</cffunction>

<cffunction name="eventsPageScript" access="private" returntype="string" output="false"
		hint="The Events page's month calendar (Kendo Calendar, event days marked; picking one scrolls to its events) and each event's time in the visitor's own zone. The page is cached, so this runs in the browser.">
	<cfsavecontent variable="local.script"><script>
	$(function() {
		var box = $("#galaxieEventsCalendar");
		var days = [];
		try { days = JSON.parse(box.attr("data-days") || "[]"); } catch (e) {}
		function dayKey(d) { return kendo.toString(d, "yyyy-MM-dd"); }
		window.galaxieEventDays = days;
		if ($.fn.kendoCalendar && days.length) {
			box.kendoCalendar({
				value: null,
				<!--- A Kendo template (this Kendo version takes a string, not a function). This script isn't inside cfoutput, so its # signs are Kendo's. --->
				month: {
					content: "#= $.inArray(kendo.toString(data.date, 'yyyy-MM-dd'), window.galaxieEventDays || []) >= 0 ? '<span class=\"galaxieEventsDayMark\">' + data.value + '</span>' : data.value #"
				},
				change: function() {
					var hit = $('.galaxieEventsItem[data-day="' + dayKey(this.value()) + '"]').first();
					if (hit.length) {
						$("html, body").animate({ scrollTop: hit.offset().top - 80 }, 300);
						hit.addClass("galaxieEventsPicked");
						setTimeout(function() { hit.removeClass("galaxieEventsPicked"); }, 2000);
					}
				}
			});
		} else {
			box.remove();
		}
		var mine = "";
		try { mine = Intl.DateTimeFormat().resolvedOptions().timeZone; } catch (e) {}
		$(".galaxieEventsItem").each(function() {
			var c = $(this);
			if (c.attr("data-all-day") === "true" || !mine || mine === c.attr("data-zone")) { return; }
			try {
				var t = new Intl.DateTimeFormat(undefined, { weekday: "short", month: "short", day: "numeric", hour: "numeric", minute: "2-digit", timeZoneName: "short" }).format(new Date(c.attr("data-start-utc")));
				c.find(".galaxieEventYourTime").text(" (your time: " + t + ")");
			} catch (e) {}
		});
	});
	</script></cfsavecontent>
	<cfreturn local.script>
</cffunction>

<cffunction name="buildFeed" access="public" returntype="string" output="false"
		hint="The public calendar feed: this blog's events from the last 90 days on, as one iCalendar file that Google, Outlook and Apple Calendar subscribe to. Each event keeps its UID, so changes update the subscribed copy.">
	<cfset var CRLF = chr(13) & chr(10)>
	<cfset var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Galaxie Blog//Events//EN", "CALSCALE:GREGORIAN", "METHOD:PUBLISH",
		"X-WR-CALNAME:" & icsText(application.BlogDbObj.getBlogTitle() & " events"),
		"REFRESH-INTERVAL;VALUE=DURATION:PT6H", "X-PUBLISHED-TTL:PT6H"]>
	<cfset var item = {}>
	<cfset var line = "">
	<cfset var result = "">
	<cfset var cutoff = createObject("java", "java.time.Instant").now().minusSeconds(javacast("long", 90 * 86400))>
	<cfset var past = getPublicEvents("past")>
	<cfloop array="#past#" index="item">
		<cfif createObject("java", "java.time.Instant").parse(item.ev.endUtc).isAfter(cutoff)>
			<cfloop array="#veventLines(item.ev, item.title, item.url)#" index="line"><cfset arrayAppend(lines, line)></cfloop>
		</cfif>
	</cfloop>
	<cfloop array="#getPublicEvents('upcoming')#" index="item">
		<cfloop array="#veventLines(item.ev, item.title, item.url)#" index="line"><cfset arrayAppend(lines, line)></cfloop>
	</cfloop>
	<cfset arrayAppend(lines, "END:VCALENDAR")>
	<cfloop array="#lines#" index="line">
		<cfset result = result & icsFold(line) & CRLF>
	</cfloop>
	<cfreturn result>
</cffunction>

<cffunction name="renderEmailSummary" access="public" returntype="string" output="false"
		hint="The event at the top of the subscriber email for a post that is an event: when, where, cost, and links to sign up or add it to a calendar. Empty for other posts. Plain markup that mail programs show well.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="title" type="string" required="true">
	<cfargument name="postUrl" type="string" required="true">
	<cfset var ev = {}>
	<cfset var place = "">
	<cfset var ways = []>
	<cfset var html = "">
	<cftry>
		<cfset ev = getEvent(arguments.postId)>
		<cfcatch type="any"><cfreturn ""></cfcatch>
	</cftry>
	<cfif structIsEmpty(ev)>
		<cfreturn "">
	</cfif>
	<cfloop array="#ev.locations#" index="place"><cfset arrayAppend(ways, place.kind eq "inPerson" and len(place.venueName) ? place.venueName : place.label)></cfloop>
	<cfset html = '<table cellpadding="8" cellspacing="0" border="0" width="100%" style="border: 1px solid ##dddddd; margin-bottom: 16px;"><tr><td>'>
	<cfif ev.status eq "cancelled">
		<cfset html = html & '<p><b>This event is cancelled.</b></p>'>
	<cfelseif ev.status eq "postponed">
		<cfset html = html & '<p><b>This event is postponed.</b> New details will follow.</p>'>
	</cfif>
	<cfset html = html & '<p><b>' & encodeForHtml(whenText(ev)) & '</b>'>
	<cfif arrayLen(ways)><cfset html = html & '<br/>' & encodeForHtml(arrayToList(ways, " or "))></cfif>
	<cfif ev.price gt 0>
		<cfset html = html & '<br/>' & encodeForHtml(application.payments.formatMoney(ev.price)) & ' per person'>
	<cfelseif len(ev.cost)>
		<cfset html = html & '<br/>' & encodeForHtml(ev.cost)>
	</cfif>
	<cfset html = html & '</p>'>
	<cfif ev.status neq "cancelled">
		<cfset html = html & '<p>' & (ev.webFormId gt 0 ? '<a href="' & encodeForHtmlAttribute(arguments.postUrl) & '">Sign up on the website</a> &middot; ' : '') & '<a href="' & encodeForHtmlAttribute(googleCalendarUrl(ev, arguments.title, arguments.postUrl)) & '">Add to Google Calendar</a> &middot; <a href="' & encodeForHtmlAttribute(application.blogHostUrl & "/common/services/eventIcs.cfm?postId=" & arguments.postId) & '">Download for Outlook or Apple Calendar</a></p>'>
	</cfif>
	<cfreturn html & '</td></tr></table>'>
</cffunction>

<cffunction name="veventLines" access="private" returntype="array" output="false" hint="One event's VEVENT lines, for a single .ics file or the feed.">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="title" type="string" required="true">
	<cfargument name="postUrl" type="string" required="true">
	<cfset var lines = ["BEGIN:VEVENT"]>
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<cfset var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone)>
	<cfset arrayAppend(lines, "UID:event-" & arguments.ev.eventId & "-" & application.BlogDbObj.getBlogId() & "@" & reReplace(application.blogHostUrl, "^https?://([^/:]+).*$", "\1"))>
	<cfset arrayAppend(lines, "SEQUENCE:" & int(dateDiff("s", createDateTime(2020, 1, 1, 0, 0, 0), now())))>
	<cfset arrayAppend(lines, "DTSTAMP:" & utcStamp(createObject("java", "java.time.Instant").now().toString()))>
	<cfif arguments.ev.allDay>
		<cfset arrayAppend(lines, "DTSTART;VALUE=DATE:" & s.format(formatter("yyyyMMdd")))>
		<cfset arrayAppend(lines, "DTEND;VALUE=DATE:" & e.plusDays(1).format(formatter("yyyyMMdd")))>
	<cfelse>
		<cfset arrayAppend(lines, "DTSTART:" & utcStamp(arguments.ev.startUtc))>
		<cfset arrayAppend(lines, "DTEND:" & utcStamp(arguments.ev.endUtc))>
	</cfif>
	<cfset arrayAppend(lines, "SUMMARY:" & icsText(arguments.title))>
	<cfif len(locationText(arguments.ev))><cfset arrayAppend(lines, "LOCATION:" & icsText(locationText(arguments.ev)))></cfif>
	<cfset arrayAppend(lines, "DESCRIPTION:" & icsText(arguments.postUrl))>
	<cfset arrayAppend(lines, "URL:" & arguments.postUrl)>
	<cfset arrayAppend(lines, "STATUS:" & (arguments.ev.status eq "cancelled" ? "CANCELLED" : (arguments.ev.status eq "postponed" ? "TENTATIVE" : "CONFIRMED")))>
	<cfset arrayAppend(lines, "END:VEVENT")>
	<cfreturn lines>
</cffunction>

<!--- ********************************************************************************************************************
	The event card, calendar links and Google's event data (2026-10-15)
********************************************************************************************************************* --->

<cffunction name="renderCard" access="public" returntype="string" output="false"
		hint="The event card on the post (2026-10-16 layout, after Meetup's, owner's pick): a rounded card under the post's hero, one row per detail with an icon - status, when (with the visitor's own time and the calendar buttons), each way to attend, the host, the price with Sign up - then the sign-up form. Plus schema.org Event JSON-LD. The page is cached, so 'has it ended' and the visitor's own time are worked out in the browser (cardScript). Every value is encoded here.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="title" type="string" required="true">
	<cfargument name="postUrl" type="string" required="true">
	<cfargument name="heroKind" type="string" required="false" default="" hint="What the post's hero is (Renderer.cfc renderEnclosure, request.galaxieHeroKind). With a hero, a small script moves the card from above it to just below it.">
	<cfargument name="preview" type="boolean" required="false" default="false" hint="The post editor's preview (ProxyController getEventCardPreview): the sign-up form can't load there, so a note says where it will be.">
	<cfset var ev = {}>
	<cfset var html = createObject("java", "java.lang.StringBuilder").init()>
	<cfset var place = "">
	<cfset var placeIcon = "">
	<cfset var rsvpForm = {}>
	<cfset var priceText = "">
	<cfset var hasRsvp = false>
	<cfset var organizerHtml = "">
	<cfset var organizerCard = {}>
	<!--- Every post page calls this, so it must never break one: before the updater has made the BlogEvent table there is simply no card. --->
	<cftry>
		<cfset ev = getEvent(arguments.postId)>
		<cfcatch type="any"><cfreturn ""></cfcatch>
	</cftry>
	<cfif structIsEmpty(ev)>
		<cfreturn "">
	</cfif>
	<cfif ev.webFormId gt 0 and ev.status neq "cancelled">
		<cfset rsvpForm = application.webForms.getForm(webFormId = ev.webFormId)>
		<cfset hasRsvp = not structIsEmpty(rsvpForm) and rsvpForm.active>
	</cfif>

	<cfset html.append('<div id="galaxieEventCard" class="galaxieEventCard galaxieEventInfo k-content" data-postid="' & arguments.postId & '"' & eventDataAttributes(ev) & ' data-status="' & ev.status & '"' & ((not len(arguments.heroKind) or arguments.heroKind eq "none") ? '' : ' data-after-hero="true"') & '>')>
	<!--- Status --->
	<cfif ev.status eq "cancelled">
		<cfset html.append(rowHtml("fa-solid fa-circle-exclamation", '<p class="galaxieEventRowTitle">This event is cancelled.</p>', "galaxieEventStatus"))>
	<cfelseif ev.status eq "postponed">
		<cfset html.append(rowHtml("fa-solid fa-circle-exclamation", '<p class="galaxieEventRowTitle">This event is postponed.</p><p class="galaxieEventRowNote">New details will follow.</p>', "galaxieEventStatus"))>
	</cfif>
	<cfset html.append('<div class="galaxieEventRow galaxieEventEnded" hidden><i class="fa-regular fa-calendar-xmark" aria-hidden="true"></i><div class="galaxieEventRowBody"><p class="galaxieEventRowTitle">This event has ended.</p></div></div>')>
	<!--- When, with the visitor's own time and the calendar buttons --->
	<cfset local.whenBody = '<p class="galaxieEventRowTitle galaxieEventWhen">' & encodeForHtml(infoWhenText(ev)) & '</p><p class="galaxieEventRowNote galaxieEventYourTime"></p>'>
	<cfif ev.status neq "cancelled">
		<cfset local.whenBody = local.whenBody & '<p class="galaxieEventButtons"><a class="k-button galaxieEventCalendarButton" href="' & encodeForHtmlAttribute(googleCalendarUrl(ev, arguments.title, arguments.postUrl)) & '" rel="noopener" target="_blank">Add to Google Calendar</a> <a class="k-button galaxieEventCalendarButton" href="' & encodeForHtmlAttribute(application.baseUrl & "/common/services/eventIcs.cfm?postId=" & arguments.postId) & '">Download .ics</a></p>'>
	</cfif>
	<cfset html.append(rowHtml("fa-regular fa-calendar", local.whenBody))>
	<!--- Each way to attend --->
	<cfloop array="#ev.locations#" index="place">
		<cfset placeIcon = place.kind eq "online" ? "fa-solid fa-video" : (place.kind eq "phone" ? "fa-solid fa-phone" : "fa-solid fa-location-dot")>
		<cfset html.append(rowHtml(placeIcon, locationHtml(place), "galaxieEventPlace"))>
	</cfloop>
	<cfif arrayLen(ev.locations) gt 1>
		<cfset html.append('<p class="galaxieEventChoice">Come whichever way suits you.</p>')>
	</cfif>
	<!--- The host --->
	<cfif left(ev.organizerUrl, 7) eq "person:">
		<!--- One of the People cards (2026-10-16): the name opens the author card (picture, biography, links and a contact form).
		Without JavaScript the link goes to their posts, or their website. --->
		<cfset organizerCard = getPeople().getCard(mid(ev.organizerUrl, 8, 50))>
		<cfif not structIsEmpty(organizerCard)>
			<cfset organizerHtml = '<a href="' & encodeForHtmlAttribute(len(organizerCard.postsUrl) ? organizerCard.postsUrl : (len(organizerCard.website) ? organizerCard.website : "##")) & '" class="galaxiePersonLink" data-person="' & encodeForHtmlAttribute(organizerCard.ref) & '">' & encodeForHtml(organizerCard.name) & '</a>'>
		</cfif>
	<cfelseif len(ev.organizerName)>
		<cfset organizerHtml = len(ev.organizerUrl) ? '<a href="' & encodeForHtmlAttribute(ev.organizerUrl) & '" rel="noopener">' & encodeForHtml(ev.organizerName) & '</a>' : encodeForHtml(ev.organizerName)>
	</cfif>
	<cfif len(organizerHtml)>
		<cfset html.append(rowHtml("fa-solid fa-user", '<p class="galaxieEventRowTitle galaxieEventOrganizer">Hosted by ' & organizerHtml & '</p>'))>
	</cfif>
	<!--- The price and Sign up (or the outside tickets page). A price paid online wins over the Cost text, which is for events that aren't paid here. --->
	<cfif ev.price gt 0>
		<cfset priceText = application.payments.formatMoney(ev.price) & " per person">
	<cfelseif len(ev.cost)>
		<cfset priceText = ev.cost>
	<cfelseif hasRsvp and not len(ev.ticketUrl)>
		<!--- Sign-ups here, nothing to pay (owner, 10-16): say so, rather than a row with only a button. --->
		<cfset priceText = "Free">
	</cfif>
	<cfif len(priceText) or hasRsvp or (len(ev.ticketUrl) and ev.status neq "cancelled")>
		<cfset local.priceBody = len(priceText) ? '<p class="galaxieEventRowTitle galaxieEventCost">' & encodeForHtml(priceText) & '</p>' : ''>
		<cfif ev.status neq "cancelled" and (hasRsvp or len(ev.ticketUrl))>
			<cfset local.priceBody = local.priceBody & '<p class="galaxieEventButtons galaxieEventSignupButtons">'>
			<cfif hasRsvp><cfset local.priceBody = local.priceBody & '<a class="k-button k-primary" href="##galaxieEventRsvp">Sign up</a> '></cfif>
			<cfif len(ev.ticketUrl)><cfset local.priceBody = local.priceBody & '<a class="k-button' & (hasRsvp ? '' : ' k-primary') & '" href="' & encodeForHtmlAttribute(ev.ticketUrl) & '" rel="noopener" target="_blank">Tickets</a>'></cfif>
			<cfset local.priceBody = local.priceBody & '</p>'>
		</cfif>
		<cfset html.append(rowHtml("fa-solid fa-ticket", local.priceBody))>
	</cfif>
	<!--- The RSVP: webForms.js loads the form (with the places left, worked out fresh, as the page is cached) or says why sign-ups are closed. --->
	<cfif hasRsvp>
		<!--- The form's own title, unless it would only repeat the Sign up button (the blog's own sign-up form is called "Sign up"). --->
		<cfset local.rsvpHeading = (not len(trim(rsvpForm.title)) or listFindNoCase("Sign up,Signup,Sign-up", trim(rsvpForm.title))) ? "Your details" : rsvpForm.title>
		<cfset html.append('<div id="galaxieEventRsvp" class="galaxieEventRsvp"><h4 class="galaxieEventRsvpHeading">' & encodeForHtml(local.rsvpHeading) & '</h4>' & (arguments.preview ? '<p class="k-form-hint">The sign-up form appears here on the post.</p>' : '') & '<div class="galaxieWebForm" data-webform="' & encodeForHtmlAttribute(rsvpForm.alias) & '" data-event-post="' & arguments.postId & '"></div></div>')>
	</cfif>
	<cfset html.append('</div>')>
	<!--- With a hero, the card goes just below it (the card is written before the post, the hero is the post's first element). --->
	<cfset html.append('<script>(function(){var card=document.getElementById("galaxieEventCard");if(!card||!card.getAttribute("data-after-hero")){return;}var hero=card.nextElementSibling;while(hero&&/^(SCRIPT|STYLE|LINK|BR)$/.test(hero.tagName)){hero=hero.nextElementSibling;}function move(){if(hero&&hero.parentNode){hero.parentNode.insertBefore(card,hero.nextSibling);}}if(hero){move();}else{document.addEventListener("DOMContentLoaded",function(){hero=card.nextElementSibling;while(hero&&/^(SCRIPT|STYLE|LINK|BR)$/.test(hero.tagName)){hero=hero.nextElementSibling;}move();});}})();</script>')>
	<cfset html.append(cardScript())>
	<cfset html.append('<script type="application/ld+json">' & replace(serializeJson(jsonLd(ev, arguments.title, arguments.postUrl)), "</", "<\/", "all") & '</script>')>
	<cfreturn html.toString()>
</cffunction>

<cffunction name="rowHtml" access="private" returntype="string" output="false" hint="One row of the event card: an icon, then its text.">
	<cfargument name="icon" type="string" required="true">
	<cfargument name="body" type="string" required="true">
	<cfargument name="rowClass" type="string" required="false" default="">
	<cfreturn '<div class="galaxieEventRow' & (len(arguments.rowClass) ? ' ' & arguments.rowClass : '') & '"><i class="' & arguments.icon & '" aria-hidden="true"></i><div class="galaxieEventRowBody">' & arguments.body & '</div></div>'>
</cffunction>

<cffunction name="infoWhenText" access="public" returntype="string" output="false" hint="The when line of the event card: eg. 'Saturday, Oct 17 · 7:00 PM to 9:00 PM PDT', 'Saturday, Oct 17 · All day', or 'Saturday, Oct 17, 7:00 PM to Sunday, Oct 18, 9:00 AM PDT'. The year is added when it isn't this year.">
	<cfargument name="ev" type="struct" required="true">
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<cfset var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone)>
	<cfset var day = s.getYear() eq year(now()) ? "EEEE, MMM d" : "EEEE, MMM d, yyyy">
	<cfset var endDay = e.getYear() eq year(now()) ? "EEEE, MMM d" : "EEEE, MMM d, yyyy">
	<cfset var sameDay = s.toLocalDate().equals(e.toLocalDate())>
	<cfif arguments.ev.allDay>
		<cfif sameDay><cfreturn s.format(formatter(day)) & " " & chr(183) & " All day"></cfif>
		<cfreturn s.format(formatter(day)) & " to " & e.format(formatter(endDay)) & " " & chr(183) & " All day">
	</cfif>
	<cfif sameDay>
		<cfif s.equals(e)><cfreturn s.format(formatter(day)) & " " & chr(183) & " " & s.format(formatter("h:mm a z"))></cfif>
		<cfreturn s.format(formatter(day)) & " " & chr(183) & " " & s.format(formatter("h:mm a")) & " to " & e.format(formatter("h:mm a z"))>
	</cfif>
	<cfreturn s.format(formatter(day & ", h:mm a")) & " to " & e.format(formatter(endDay & ", h:mm a z"))>
</cffunction>

<cffunction name="placardWhenText" access="public" returntype="string" output="false"
		hint="The when text beside a date placard (2026-10-16, owner: the placard already shows the month and day, so the text gives the weekday and time, as other event sites do): eg. 'Saturday, 7:00 PM - 9:00 PM PDT', 'Saturday, all day', 'All day, through Sunday, November 15'. An event in another year than this one gets the full date (the placard has no year).">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="short" type="boolean" required="false" default="false" hint="Short day names (Sat), for small places.">
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<cfset var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone)>
	<cfset var sameDay = s.toLocalDate().equals(e.toLocalDate())>
	<cfset var day = arguments.short ? "EEE" : "EEEE">
	<cfset var date = arguments.short ? "EEE, MMM d" : "EEEE, MMMM d">
	<cfif s.getYear() neq year(now())>
		<cfreturn arguments.short ? shortWhenText(arguments.ev) : whenText(arguments.ev)>
	</cfif>
	<cfif arguments.ev.allDay>
		<cfif sameDay>
			<cfreturn s.format(formatter(day)) & ", all day">
		</cfif>
		<cfreturn "All day, through " & e.format(formatter(date))>
	</cfif>
	<cfif sameDay>
		<cfif s.equals(e)>
			<cfreturn s.format(formatter(day & ", h:mm a z"))>
		</cfif>
		<cfreturn s.format(formatter(day & ", h:mm a")) & " - " & e.format(formatter("h:mm a z"))>
	</cfif>
	<cfreturn s.format(formatter(day & ", h:mm a")) & " - " & e.format(formatter(date & ", h:mm a z"))>
</cffunction>

<cffunction name="whenText" access="public" returntype="string" output="false" hint="eg. 'Saturday, October 17, 2026, 7:00 PM - 9:00 PM PDT', or 'Saturday, October 17 - Sunday, October 18, 2026 (all day)'.">
	<cfargument name="ev" type="struct" required="true">
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<cfset var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone)>
	<cfset var sameDay = s.toLocalDate().equals(e.toLocalDate())>
	<cfif arguments.ev.allDay>
		<cfif sameDay>
			<cfreturn s.format(formatter("EEEE, MMMM d, yyyy")) & " (all day)">
		</cfif>
		<cfreturn s.format(formatter("EEEE, MMMM d")) & " - " & e.format(formatter("EEEE, MMMM d, yyyy")) & " (all day)">
	</cfif>
	<cfif sameDay>
		<cfreturn s.format(formatter("EEEE, MMMM d, yyyy, h:mm a")) & " - " & e.format(formatter("h:mm a z"))>
	</cfif>
	<cfreturn s.format(formatter("EEEE, MMMM d, h:mm a")) & " - " & e.format(formatter("EEEE, MMMM d, yyyy, h:mm a z"))>
</cffunction>

<cffunction name="googleCalendarUrl" access="public" returntype="string" output="false" hint="A link that opens Google Calendar's new event page with this event filled in.">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="title" type="string" required="true">
	<cfargument name="postUrl" type="string" required="true">
	<cfset var dates = "">
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<cfset var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone)>
	<cfif arguments.ev.allDay>
		<!--- All day: dates only, and the end is the day after the last day. --->
		<cfset dates = s.format(formatter("yyyyMMdd")) & "/" & e.plusDays(1).format(formatter("yyyyMMdd"))>
	<cfelse>
		<cfset dates = utcStamp(arguments.ev.startUtc) & "/" & utcStamp(arguments.ev.endUtc)>
	</cfif>
	<cfreturn "https://calendar.google.com/calendar/render?action=TEMPLATE&text=" & encodeForUrl(arguments.title)
		& "&dates=" & dates & "&ctz=" & encodeForUrl(arguments.ev.timeZone)
		& "&details=" & encodeForUrl(arguments.postUrl)
		& "&location=" & encodeForUrl(locationText(arguments.ev))>
</cffunction>

<cffunction name="buildIcs" access="public" returntype="string" output="false"
		hint="The event as a calendar file (.ics). The UID stays the same, so adding it again updates the entry instead of making a second one; SEQUENCE grows each time.">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="title" type="string" required="true">
	<cfargument name="postUrl" type="string" required="true">
	<cfset var CRLF = chr(13) & chr(10)>
	<cfset var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Galaxie Blog//Events//EN", "CALSCALE:GREGORIAN", "METHOD:PUBLISH"]>
	<cfset var line = "">
	<cfset var result = "">
	<cfloop array="#veventLines(arguments.ev, arguments.title, arguments.postUrl)#" index="line"><cfset arrayAppend(lines, line)></cfloop>
	<cfset arrayAppend(lines, "END:VCALENDAR")>
	<cfloop array="#lines#" index="line">
		<cfset result = result & icsFold(line) & CRLF>
	</cfloop>
	<cfreturn result>
</cffunction>

<cffunction name="jsonLd" access="public" returntype="struct" output="false" hint="schema.org Event data, so search engines can show the post as an event.">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="title" type="string" required="true">
	<cfargument name="postUrl" type="string" required="true">
	<cfset var data = { "@context": "https://schema.org", "@type": "Event", "name": arguments.title, "url": arguments.postUrl }>
	<cfset var places = []>
	<cfset var place = "">
	<cfset var hasPhysical = false>
	<cfset var hasOnline = false>
	<cfset var isoFormat = arguments.ev.allDay ? "yyyy-MM-dd" : "yyyy-MM-dd'T'HH:mmXXX">
	<cfset data[ "startDate" ] = zoned(arguments.ev.startUtc, arguments.ev.timeZone).format(formatter(isoFormat))>
	<cfset data[ "endDate" ] = zoned(arguments.ev.endUtc, arguments.ev.timeZone).format(formatter(isoFormat))>
	<cfset data[ "eventStatus" ] = arguments.ev.status eq "cancelled" ? "https://schema.org/EventCancelled" : (arguments.ev.status eq "postponed" ? "https://schema.org/EventPostponed" : "https://schema.org/EventScheduled")>
	<cfloop array="#arguments.ev.locations#" index="place">
		<cfif place.kind eq "online">
			<cfset hasOnline = true>
			<cfset arrayAppend(places, { "@type": "VirtualLocation", "url": place.onlineLinkMode eq "fixed" and len(place.onlineUrl) ? place.onlineUrl : arguments.postUrl })>
		<cfelseif place.kind eq "inPerson">
			<cfset hasPhysical = true>
			<cfset arrayAppend(places, { "@type": "Place", "name": len(place.venueName) ? place.venueName : place.label, "address": reReplace(place.address, "\s*\n\s*", ", ", "all") })>
		</cfif>
	</cfloop>
	<cfset data[ "eventAttendanceMode" ] = hasPhysical and hasOnline ? "https://schema.org/MixedEventAttendanceMode" : (hasOnline ? "https://schema.org/OnlineEventAttendanceMode" : "https://schema.org/OfflineEventAttendanceMode")>
	<cfif arrayLen(places) eq 1>
		<cfset data[ "location" ] = places[1]>
	<cfelseif arrayLen(places)>
		<cfset data[ "location" ] = places>
	</cfif>
	<cfif left(arguments.ev.organizerUrl, 7) eq "person:">
		<cfset local.organizerCard = getPeople().getCard(mid(arguments.ev.organizerUrl, 8, 50))>
		<cfif not structIsEmpty(local.organizerCard)>
			<cfset data[ "organizer" ] = { "@type": "Person", "name": local.organizerCard.name }>
			<cfif len(local.organizerCard.postsUrl)><cfset data.organizer[ "url" ] = local.organizerCard.postsUrl><cfelseif len(local.organizerCard.website)><cfset data.organizer[ "url" ] = local.organizerCard.website></cfif>
		</cfif>
	<cfelseif len(arguments.ev.organizerName)>
		<cfset data[ "organizer" ] = { "@type": "Organization", "name": arguments.ev.organizerName }>
		<cfif len(arguments.ev.organizerUrl)><cfset data.organizer[ "url" ] = arguments.ev.organizerUrl></cfif>
	</cfif>
	<cfif len(arguments.ev.ticketUrl)>
		<cfset data[ "offers" ] = { "@type": "Offer", "url": arguments.ev.ticketUrl }>
	<cfelseif arguments.ev.price gt 0>
		<cfset data[ "offers" ] = { "@type": "Offer", "url": arguments.postUrl, "price": numberFormat(arguments.ev.price, "0.00"), "priceCurrency": application.payments.getCurrency() }>
	</cfif>
	<cfreturn data>
</cffunction>

<cffunction name="locationHtml" access="private" returntype="string" output="false" hint="One way to attend, for the event card. Every value is encoded here.">
	<cfargument name="place" type="struct" required="true">
	<cfset var l = arguments.place>
	<cfset var html = "">
	<cfset var mapUrl = application.locations.getMapUrl(l)>
	<cfswitch expression="#l.kind#">
		<cfcase value="online">
			<cfif l.onlineLinkMode eq "fixed" and len(l.onlineUrl)>
				<cfset html = '<p>Online: <a href="' & encodeForHtmlAttribute(l.onlineUrl) & '" rel="noopener" target="_blank">Join online</a></p>'>
			<cfelse>
				<cfset html = "<p>Online. The link is sent before the event.</p>">
			</cfif>
		</cfcase>
		<cfcase value="phone">
			<cfif l.phoneDirection eq "youCall" and len(l.phoneNumber)>
				<cfset html = '<p>By phone: <a href="tel:' & encodeForHtmlAttribute(reReplace(l.phoneNumber, "[^0-9+]", "", "all")) & '">' & encodeForHtml(l.phoneNumber) & '</a></p>'>
			<cfelse>
				<cfset html = "<p>By phone.</p>">
			</cfif>
		</cfcase>
		<cfdefaultcase>
			<cfset html = "<p>" & (len(l.venueName) ? encodeForHtml(l.venueName) & "<br>" : "") & replace(encodeForHtml(reReplace(l.address, "\r", "", "all")), "&##xa;", "<br>", "all") & (len(mapUrl) ? ' <a href="' & encodeForHtmlAttribute(mapUrl) & '" rel="noopener" target="_blank">Open in maps</a>' : "") & "</p>">
			<!--- Lucee's encodeForHtml leaves newlines as they are. --->
			<cfset html = replace(html, chr(10), "<br>", "all")>
		</cfdefaultcase>
	</cfswitch>
	<cfif len(l.instructions)>
		<cfset html = html & '<p class="galaxieEventInstructions">' & replace(replace(encodeForHtml(reReplace(l.instructions, "\r", "", "all")), "&##xa;", "<br>", "all"), chr(10), "<br>", "all") & "</p>">
	</cfif>
	<cfreturn html>
</cffunction>

<cffunction name="locationText" access="private" returntype="string" output="false" hint="Where, as plain text for a calendar entry.">
	<cfargument name="ev" type="struct" required="true">
	<cfset var parts = []>
	<cfset var place = "">
	<cfloop array="#arguments.ev.locations#" index="place">
		<cfif place.kind eq "inPerson">
			<cfset arrayAppend(parts, trim((len(place.venueName) ? place.venueName & ", " : "") & reReplace(place.address, "\s*\n\s*", ", ", "all")))>
		<cfelseif place.kind eq "online">
			<cfset arrayAppend(parts, place.onlineLinkMode eq "fixed" and len(place.onlineUrl) ? place.onlineUrl : "Online")>
		<cfelse>
			<cfset arrayAppend(parts, "By phone" & (place.phoneDirection eq "youCall" and len(place.phoneNumber) ? " " & place.phoneNumber : ""))>
		</cfif>
	</cfloop>
	<cfreturn arrayToList(parts, " / ")>
</cffunction>

<!--- ********************************************************************************************************************
	Post cards (2026-10-16): an event post's card in the card listings (renderKendoCardGrid.cfm, popularPosts.cfm and the
	curated homepage's cardGridSection.cfm) shows the event under its title (when, where, price and sign-up), and, when the
	post has no picture of its own, a date tile in place of the no-image fallback: a small calendar page on the post's
	generated art (owner's pick of two designs, 10-16). 'Ended' and the visitor's own time are worked out in the browser by
	cardScript, since the listings are cached.
********************************************************************************************************************* --->

<cffunction name="getCardEvents" access="public" returntype="struct" output="false"
		hint="The events on a page of post cards, in one query: { postId: event (getEvent) }, only for the posts that have one.">
	<cfargument name="postIds" type="array" required="true">
	<cfset var events = {}>
	<cfset var ids = []>
	<cfset var id = "">
	<cfset var rows = "">
	<cfset var ev = {}>
	<cfloop array="#arguments.postIds#" index="id">
		<cfif isNumeric(id) and id gt 0><cfset arrayAppend(ids, int(id))></cfif>
	</cfloop>
	<!--- Off switch (2026-10-27, blog.cfc isOff): the cards show as before events. --->
	<cfif not arrayLen(ids) or application.blog.isOff("cardEvents")>
		<cfreturn events>
	</cfif>
	<cftry>
		<cfset rows = queryExecute("SELECT PostRef FROM BlogEvent WHERE BlogRef = :blogId AND PostRef IN (:postIds)", {
			blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
			postIds = { value = arrayToList(ids), cfsqltype = "cf_sql_integer", list = true }
		})>
		<cfloop query="rows">
			<cfset ev = getEvent(rows.PostRef)>
			<cfif not structIsEmpty(ev) and len(ev.startUtc) and len(ev.endUtc) and len(ev.timeZone)>
				<cfset events[rows.PostRef] = ev>
			</cfif>
		</cfloop>
		<cfcatch type="any">
			<!--- A blog without the events table yet (before the 4.9 update) shows its cards as before. --->
		</cfcatch>
	</cftry>
	<cfreturn events>
</cffunction>

<cffunction name="renderDateTileHtml" access="public" returntype="string" output="false"
		hint="The date tile that takes the place of the no-image picture on an event post's card: a calendar page (month, day, and the day and time) on the post's generated art (design A). Same box as the card pictures (3:2, at most 210px tall).">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="large" type="boolean" required="false" default="false" hint="The large tile at the top of the event's own page, when it has no picture (2026-10-17): the hero's shape, a bigger calendar page.">
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<cfset var note = statusNote(arguments.ev)>
	<cfset var artUrl = "">
	<cfset var timeLine = "">
	<cfset var tileClass = arguments.large ? "galaxieEventTile galaxieEventTileLarge" : "galaxieEventTile">
	<!--- Behind the calendar page: always the post's own generated art (owner, 10-16: design A, whatever the no-picture choice
	in Blog Options is - it briefly followed that choice, which put the page on a plain header color). The theme's header
	colour only if the art can't be made. --->
	<cftry>
		<cfif not structKeyExists(variables, "imageObj")>
			<cfset variables.imageObj = createObject("component", application.imageComponentPath)>
		</cfif>
		<cfset artUrl = variables.imageObj.generateHeroArt(arguments.ev.postId)>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfif not len(artUrl)><cfset tileClass = tileClass & " k-header"></cfif>
	<cfreturn '<div class="' & tileClass & '"' & eventDataAttributes(arguments.ev) & (len(artUrl) ? ' style="--galaxie-tile-art: url(''' & encodeForHtmlAttribute(artUrl) & ''');"' : '') & ' role="img" aria-label="' & encodeForHtmlAttribute(shortWhenText(arguments.ev)) & '">'
		& sheetHtml(arguments.ev) & '</div>' & cardScript()>
</cffunction>

<cffunction name="renderSheetOverlayHtml" access="public" returntype="string" output="false"
		hint="The same calendar page, centred over a card's own picture or gradient (2026-10-16, owner: on the cards, the calendar sits in the middle of the event's picture; the post's own page keeps the picture and the event card apart). The card template wraps its picture in a galaxieEventOnPicture box and puts this inside it. Also over a video, map or carousel (owner, 10-16, to try): clicks go through it to their controls.">
	<cfargument name="ev" type="struct" required="true">
	<cfreturn '<div class="galaxieEventSheetOverlay"' & eventDataAttributes(arguments.ev) & ' role="img" aria-label="' & encodeForHtmlAttribute(shortWhenText(arguments.ev)) & '">' & sheetHtml(arguments.ev) & '</div>' & cardScript()>
</cffunction>

<cffunction name="sheetHtml" access="private" returntype="string" output="false" hint="The calendar page itself: the month bar, the day, and the weekday and time (or Postponed / Cancelled); Ended once it is over.">
	<cfargument name="ev" type="struct" required="true">
	<cfset var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone)>
	<cfset var note = statusNote(arguments.ev)>
	<cfset var timeLine = "">
	<cfif len(note)>
		<cfset timeLine = note>
	<cfelseif arguments.ev.allDay>
		<cfset timeLine = s.format(formatter("EEE")) & " &middot; All day">
	<cfelse>
		<cfset timeLine = s.format(formatter("EEE h:mm a"))>
	</cfif>
	<cfreturn '<div class="galaxieEventSheet" aria-hidden="true"><span class="galaxieEventSheetMonth">' & encodeForHtml(s.format(formatter("MMM"))) & '</span>'
		& '<span class="galaxieEventSheetDay">' & encodeForHtml(s.format(formatter("d"))) & '</span>'
		& '<span class="galaxieEventSheetTime">' & timeLine & '</span><span class="galaxieEventEnded" hidden>Ended</span></div>'>
</cffunction>

<cffunction name="renderCardStripHtml" access="public" returntype="string" output="false"
		hint="The event under a post card's title: when (and the visitor's own time), a Postponed or Cancelled note, where, and the price and sign-up. Once the event is over it says Ended and drops the sign-up.">
	<cfargument name="ev" type="struct" required="true">
	<cfargument name="compact" type="boolean" required="false" default="false" hint="Only the when line and a Postponed or Cancelled note, for the small Popular and Related cards.">
	<cfargument name="hasTile" type="boolean" required="false" default="false" hint="The card shows the date tile, so the when line gives the weekday and time, not the date again.">
	<cfset var note = statusNote(ev)>
	<cfset var ways = []>
	<cfset var place = "">
	<cfset var priceText = "">
	<cfset var html = '<div class="galaxieEventStrip"' & eventDataAttributes(ev) & '>'>
	<cfloop array="#ev.locations#" index="place"><cfset arrayAppend(ways, place.label)></cfloop>
	<cfset html = html & '<p><i class="fa-regular fa-calendar" aria-hidden="true"></i><strong class="galaxieEventEnded" hidden>Ended:</strong> ' & encodeForHtml(arguments.hasTile ? placardWhenText(ev, true) : shortWhenText(ev)) & '<span class="galaxieEventYourTime"></span></p>'>
	<cfif len(note)>
		<cfset html = html & '<p><i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i><strong>' & note & '</strong></p>'>
	</cfif>
	<cfif arguments.compact>
		<cfreturn html & '</div>' & cardScript()>
	</cfif>
	<cfif arrayLen(ways)>
		<cfset html = html & '<p><i class="fa-solid fa-location-dot" aria-hidden="true"></i>' & encodeForHtml(arrayToList(ways, " or ")) & '</p>'>
	</cfif>
	<cfif ev.price gt 0>
		<cfset priceText = application.payments.formatMoney(ev.price) & " per person">
	<cfelseif len(ev.cost)>
		<cfset priceText = ev.cost>
	</cfif>
	<cfif ev.status neq "cancelled" and (len(priceText) or ev.webFormId gt 0)>
		<cfset html = html & '<p class="galaxieEventStripSignup"><i class="fa-solid fa-ticket" aria-hidden="true"></i>' & encodeForHtml(priceText) & (len(priceText) and ev.webFormId gt 0 ? ' &middot; ' : '') & (ev.webFormId gt 0 ? 'Sign up' : '') & '</p>'>
	</cfif>
	<cfreturn html & '</div>' & cardScript()>
</cffunction>

<cffunction name="eventDataAttributes" access="private" returntype="string" output="false" hint="The data- attributes cardScript reads.">
	<cfargument name="ev" type="struct" required="true">
	<cfreturn ' data-start-utc="' & encodeForHtmlAttribute(arguments.ev.startUtc) & '" data-end-utc="' & encodeForHtmlAttribute(arguments.ev.endUtc) & '" data-zone="' & encodeForHtmlAttribute(arguments.ev.timeZone) & '" data-all-day="' & (arguments.ev.allDay ? "true" : "false") & '"'>
</cffunction>

<!--- An event's own settings (2026-10-16), in BlogEventSetting: a raw-SQL name/value table made on first use, so a setting
	can be added without an ORM or database update. --->
<cffunction name="getSignupFormId" access="public" returntype="numeric" output="false"
		hint="The blog's own event sign-up form (2026-10-16, owner: a generic sign-up form the admin can edit): made the first time from the 'Event sign-up' starter (Name, Email address, Notes), then kept - its id is a blog-wide setting (post 0 in BlogEventSetting). Made again if it was deleted. Returns 0 when it can't be made.">
	<cfset var formId = val(getSetting(0, "signupFormId", "0"))>
	<cfset var starter = {}>
	<cfset var result = {}>
	<cfif formId gt 0 and not structIsEmpty(application.webForms.getForm(webFormId = formId))>
		<cfreturn formId>
	</cfif>
	<cfloop array="#application.webForms.getStarterTemplates()#" index="starter">
		<cfif starter.key eq "eventSignup">
			<cfset starter["webFormId"] = 0>
			<cfset starter["active"] = true>
			<cfset result = application.webForms.saveForm(starter)>
			<cfif result.success>
				<cfset setSetting(0, "signupFormId", result.webFormId)>
				<cfreturn result.webFormId>
			</cfif>
		</cfif>
	</cfloop>
	<cfreturn 0>
</cffunction>

<cffunction name="deleteSetting" access="public" returntype="void" output="false" hint="Removes one of an event's (or page's) own settings (BlogEventSetting).">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="name" type="string" required="true">
	<cfset ensureSettingTable()>
	<cfset queryExecute("DELETE FROM BlogEventSetting WHERE BlogRef = :blogId AND PostRef = :postId AND SettingName = :name", {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
		name = { value = arguments.name, cfsqltype = "cf_sql_varchar" }
	})>
</cffunction>

<cffunction name="syncMemberGroups" access="public" returntype="void" output="false" hint="The member groups this person's sign-ups give (MemberGroups.cfc syncBookingGroups, step 7).">
	<cfargument name="email" type="string" required="true">
	<cfif structKeyExists(application, "memberGroups")>
		<cftry><cfset application.memberGroups.syncBookingGroups(arguments.email)><cfcatch type="any"></cfcatch></cftry>
	</cfif>
</cffunction>

<cffunction name="syncEventMemberGroups" access="public" returntype="void" output="false" hint="Everyone signed up for an event, after its member group changed or it was taken off its post (step 7).">
	<cfargument name="eventId" type="numeric" required="true">
	<cfset var rows = "">
	<cfif not structKeyExists(application, "memberGroups")><cfreturn></cfif>
	<cftry>
		<cfset rows = queryExecute("SELECT DISTINCT Email FROM WebFormSubmission WHERE EventRef = :eventId", { eventId = { value = arguments.eventId, cfsqltype = "cf_sql_integer" } })>
		<cfset application.memberGroups.syncEmails(listToArray(valueList(rows.Email, chr(9)), chr(9)))>
		<cfcatch type="any"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="getSetting" access="public" returntype="string" output="false" hint="One of an event's own settings (BlogEventSetting), or the default.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="name" type="string" required="true">
	<cfargument name="default" type="string" required="false" default="">
	<cfset var found = "">
	<cftry>
		<cfset ensureSettingTable()>
		<cfset found = queryExecute("SELECT SettingValue FROM BlogEventSetting WHERE BlogRef = :blogId AND PostRef = :postId AND SettingName = :name", {
			blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
			postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
			name = { value = arguments.name, cfsqltype = "cf_sql_varchar" }
		})>
		<cfif found.recordCount><cfreturn found.SettingValue></cfif>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfreturn arguments.default>
</cffunction>

<cffunction name="setSetting" access="public" returntype="void" output="false" hint="Saves one of an event's own settings (BlogEventSetting).">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="name" type="string" required="true">
	<cfargument name="value" type="string" required="true">
	<cfset var params = {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
		name = { value = arguments.name, cfsqltype = "cf_sql_varchar" },
		value = { value = left(arguments.value, 500), cfsqltype = "cf_sql_varchar" }
	}>
	<cfset ensureSettingTable()>
	<cftransaction>
		<cfset queryExecute("DELETE FROM BlogEventSetting WHERE BlogRef = :blogId AND PostRef = :postId AND SettingName = :name", params)>
		<cfset queryExecute("INSERT INTO BlogEventSetting (BlogRef, PostRef, SettingName, SettingValue) VALUES (:blogId, :postId, :name, :value)", params)>
	</cftransaction>
</cffunction>

<cffunction name="ensureSettingTable" access="private" returntype="void" output="false" hint="Creates the BlogEventSetting table the first time it is needed (DatabaseUpdater.createTableIfMissing), once per application start.">
	<cfset var updaterPath = "">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "settingTableChecked")>
		<cfreturn>
	</cfif>
	<cflock name="galaxieEventSettingTable_#application.applicationName#" type="exclusive" timeout="30">
		<cfif not structKeyExists(variables, "settingTableChecked")>
			<cfset updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater">
			<cfset updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath)>
			<!--- createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see People.cfc ensureTable). --->
			<cfif not len(application.databaseType ?: "")>
				<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
			</cfif>
			<cfset updater.createTableIfMissing("BlogEventSetting", {
				sqlServer: "CREATE TABLE BlogEventSetting (BlogEventSettingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, SettingName NVARCHAR(50) NOT NULL, SettingValue NVARCHAR(500) NULL)",
				mySql: "CREATE TABLE BlogEventSetting (BlogEventSettingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, SettingName VARCHAR(50) NOT NULL, SettingValue VARCHAR(500) NULL) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE BlogEventSetting (BlogEventSettingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, SettingName VARCHAR(50) NOT NULL, SettingValue VARCHAR(500) NULL)"
			})>
			<cfset variables.settingTableChecked = true>
		</cfif>
	</cflock>
</cffunction>

<cffunction name="cardScript" access="private" returntype="string" output="false"
		hint="The card's own small script, worked out in the visitor's browser (the page is cached): 'This event has ended', and the time in the visitor's own time zone when it isn't the event's. Written once per page.">
	<cfreturn '<script>(function(){if(window.galaxieEventCards){return;}window.galaxieEventCards=true;function run(){var cards=document.querySelectorAll(".galaxieEventCard,.galaxieEventStrip,.galaxieEventTile,.galaxieEventSheetOverlay");for(var i=0;i<cards.length;i++){var c=cards[i];var end=new Date(c.getAttribute("data-end-utc"));if(!isNaN(end)&&end<new Date()){var ended=c.querySelector(".galaxieEventEnded");if(ended){ended.hidden=false;}c.classList.add("galaxieEventIsOver");}if(c.getAttribute("data-all-day")==="true"){continue;}try{var mine=Intl.DateTimeFormat().resolvedOptions().timeZone;if(mine&&mine!==c.getAttribute("data-zone")){var start=new Date(c.getAttribute("data-start-utc"));var text=new Intl.DateTimeFormat(undefined,{weekday:"short",month:"short",day:"numeric",hour:"numeric",minute:"2-digit",timeZoneName:"short"}).format(start);var span=c.querySelector(".galaxieEventYourTime");if(span){span.textContent=span.tagName==="P"?"Your time: "+text:" (your time: "+text+")";}}}catch(e){}}}if(document.readyState==="loading"){document.addEventListener("DOMContentLoaded",run);}else{run();}})();</script>'>
</cffunction>

<cffunction name="zoned" access="private" returntype="any" output="false" hint="A UTC instant in the event's time zone (java ZonedDateTime).">
	<cfargument name="utc" type="string" required="true">
	<cfargument name="zoneId" type="string" required="true">
	<cfreturn createObject("java", "java.time.Instant").parse(arguments.utc).atZone(createObject("java", "java.time.ZoneId").of(arguments.zoneId))>
</cffunction>

<cffunction name="formatter" access="private" returntype="any" output="false">
	<cfargument name="pattern" type="string" required="true">
	<cfreturn createObject("java", "java.time.format.DateTimeFormatter").ofPattern(arguments.pattern, createObject("java", "java.util.Locale").ENGLISH)>
</cffunction>

<cffunction name="utcStamp" access="private" returntype="string" output="false" hint="An ISO instant as 20261018T020000Z.">
	<cfargument name="utc" type="string" required="true">
	<cfreturn createObject("java", "java.time.Instant").parse(arguments.utc).atZone(createObject("java", "java.time.ZoneOffset").UTC).format(formatter("yyyyMMdd'T'HHmmss'Z'"))>
</cffunction>

<cffunction name="icsText" access="private" returntype="string" output="false">
	<cfargument name="text" type="string" required="true">
	<cfset var s = replace(arguments.text, "\", "\\", "all")>
	<cfset s = replace(s, ";", "\;", "all")>
	<cfset s = replace(s, ",", "\,", "all")>
	<cfset s = replace(replace(s, chr(13), "", "all"), chr(10), "\n", "all")>
	<cfreturn s>
</cffunction>

<cffunction name="icsFold" access="private" returntype="string" output="false">
	<cfargument name="line" type="string" required="true">
	<cfset var folded = "">
	<cfset var rest = arguments.line>
	<cfloop condition="len(rest) gt 74">
		<cfset folded = folded & mid(rest, 1, 74) & chr(13) & chr(10) & " ">
		<cfset rest = mid(rest, 75, len(rest))>
	</cfloop>
	<cfreturn folded & rest>
</cffunction>

</cfcomponent>
