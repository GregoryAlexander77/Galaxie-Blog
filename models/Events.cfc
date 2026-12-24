component displayName="Events" output="false" hint="Events (2026-10-15): a blog post with event details - when, where, cost, status - its event card, calendar links and RSVP (sign-ups through a form, counted in people, with cancel links). Created once as application.events in Application.cfc. Entity: BlogEvent (models/entities); where it happens is the shared LocationOptions (Locations.cfc) through LocationOptionLookup.PostRef. See doc/aiDraftArticles/eventsAndFormsDesign.cfm, Part 2." {

// 2026-11-21: converted from tags to script (no change in what it does).
//
// Every write is inside a cftransaction: the application sets ormsettings.flushAtRequestEnd = false, so an entity change
// made outside a transaction (without ormFlush) would never reach the database.
//
// Times: the owner enters the event's wall-clock time in the event's time zone (an IANA name such as America/Los_Angeles).
// Those are stored as entered ('yyyy-mm-dd HH:mm'), and the UTC instants are worked out with java.time, so daylight saving
// time is always right (see the fixed-GMT-offset article).

public any function init() output="false" {
	variables.statuses = "scheduled,postponed,cancelled";
	// People cards are made the first time they are needed (getPeople) and kept in the application. This runs on every application
	// start and reinit, so let a new People.cfc load too - otherwise a changed People.cfc needed a server restart (found 10-16).
	structDelete(application, "people");
	return this;
}

public any function getPeople() output="false" hint="People cards (models/People.cfc, 2026-10-16), created the first time they are needed - application.events.getPeople() works wherever the events do, without touching Application.cfc." {
	if (not structKeyExists(application, "people")) {
		lock name="galaxiePeopleInit_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "people")) {
				application.people = createObject("component", reReplace(application.eventsComponentPath, "Events$", "People")).init();
			}
		}
	}
	return application.people;
}

// ********************************************************************************************************************
	// Reading
// *********************************************************************************************************************

public struct function getEvent(required numeric postId) output="false" hint="The event on a post, or an empty struct: { eventId, postId, startLocal, endLocal, timeZone, startUtc, endUtc, allDay, status, organizerName, organizerUrl, cost, ticketUrl, locationIds, locations, webFormId, capacity, askPartySize, maxPartySize, rsvpClosesLocal, price (per person, 0 = free), refundHours }." {
	var found = ormExecuteQuery("FROM BlogEvent WHERE BlogRef = :blogId AND PostRef = :postId", { blogId = javacast("int", application.BlogDbObj.getBlogId()), postId = javacast("int", arguments.postId) });
	var e = "";
	var ev = {};
	var id = "";
	var place = {};
	if (not arrayLen(found)) {
		return {};
	}
	e = found[1];
	ev = {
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
	};
	for (id in ev.locationIds) {
		place = application.locations.getLocation(id);
		if (not structIsEmpty(place)) {arrayAppend(ev.locations, place);}
	}
	return ev;
}

public array function getEventsForAdmin() output="false" hint="Every event on this blog for the Events window (101): upcoming first (soonest first), then past ones (latest first). [{ postId, title, whenText, status, isPast, hasRsvp, people, capacity, signups }]" {
	var rows = queryExecute("
		SELECT e.PostRef, e.StartUtc, e.EndUtc, e.Status, e.WebFormRef, e.Capacity, p.Title,
			(SELECT SUM(s.PartySize) FROM WebFormSubmission s WHERE s.EventRef = e.EventId AND s.Status = 'confirmed') AS People,
			(SELECT COUNT(*) FROM WebFormSubmission s WHERE s.EventRef = e.EventId AND s.Status = 'confirmed') AS Signups
		FROM BlogEvent e INNER JOIN Post p ON p.PostId = e.PostRef
		WHERE e.BlogRef = :blogId
		ORDER BY e.StartUtc",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	var upcoming = [];
	var past = [];
	var nowUtc = createObject("java", "java.time.Instant").now();
	var item = {};
	var ev = {};
	cfloop(query="rows") {
		ev = getEvent(rows.PostRef);
		if (structIsEmpty(ev)) {continue;}
		item = {
			postId: rows.PostRef,
			title: rows.Title,
			whenText: whenText(ev, application.blog.getAdminLanguage()),
			status: ev.status,
			isPast: (not nowUtc.isBefore(createObject("java", "java.time.Instant").parse(ev.endUtc))),
			hasRsvp: ev.webFormId gt 0,
			people: val(rows.People),
			capacity: val(rows.Capacity),
			signups: val(rows.Signups)
		};
		if (item.isPast) {arrayPrepend(past, item);} else {arrayAppend(upcoming, item);}
	}
	for (item in past) {arrayAppend(upcoming, item);}
	return upcoming;
}

public array function getLocationIds(required numeric postId) output="false" hint="The LocationOption ids an event offers, in order." {
	var rows = queryExecute("SELECT LocationOptionRef FROM LocationOptionLookup WHERE PostRef = :postId AND BookingTypeRef = 0 ORDER BY SortOrder, LocationOptionLookupId",
		{ postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } });
	var ids = [];
	cfloop(query="rows") {arrayAppend(ids, rows.LocationOptionRef);}
	return ids;
}

/* The language of what is written here (5.35): the page's, or another for an email that something else sends (Stripe's webhook,
the owner). inLanguage() sets it while its work runs, in the request, so visitors at the same time don't share it. (Not called language():
Lucee would find an argument of that name first, from inside a closure.) */
private string function eventLanguage() output="false" {
	return len(request.galaxieEventLanguage ?: "") ? request.galaxieEventLanguage : application.blog.getPageLanguage();
}

private string function said(required string key, struct values={}) output="false" hint="The text for a key (lang/<code>/public.json) in that language." {
	return application.blog.t(arguments.key, arguments.values, eventLanguage());
}

private string function written(required any moment, required string pattern) output="false" hint="A date and time for people, in that language. formatter() is for calendar files and addresses." {
	return application.blog.formatZoned(arguments.moment, arguments.pattern, eventLanguage());
}

private any function inLanguage(required string code, required any work) output="false" {
	var before = request.galaxieEventLanguage ?: "";
	request.galaxieEventLanguage = arguments.code;
	try {
		return arguments.work();
	} finally {
		request.galaxieEventLanguage = before;
	}
}

public array function getStatuses() output="false" {
	return [ { value: "scheduled", label: "Scheduled" }, { value: "postponed", label: "Postponed" }, { value: "cancelled", label: "Cancelled" } ];
}

// ********************************************************************************************************************
	// Saving
// *********************************************************************************************************************

public struct function saveEvent(required numeric postId, required struct data hint="startDate, startTime, endDate, endTime (yyyy-mm-dd / HH:mm), allDay, timeZone, locationIds (list), status, organizerName, organizerUrl, cost, ticketUrl; RSVP: webFormId (0 = none), capacity (0 = no limit), askPartySize, maxPartySize, rsvpClosesDate and rsvpClosesTime (empty = when the event starts); price (per person, 0 = free) and refundHours.") output="false" hint="Adds or updates the event on a post. Returns { success, errors[] }; nothing is saved when something is wrong." {
	var d = normalize(arguments.data);
	var result = { success: false, errors: [] };
	var startLocal = "";
	var endLocal = "";
	var startUtc = "";
	var endUtc = "";
	var found = [];
	var entity = "";
	var id = "";
	var order = 0;
	var lookup = "";
	var rsvpClosesLocal = "";
	var rsvpForm = {};
	var rsvpField = "";
	var hasEmail = false;
	var post = entityLoadByPK("Post", javacast("int", arguments.postId));

	if (isNull(post)) {
		arrayAppend(result.errors, "The post wasn't found. Save the post first.");
		return result;
	}
	// When
	if (not isLocalDate(d.startDate)) {arrayAppend(result.errors, "Choose the day the event starts.");}
	if (not len(d.endDate)) {d.endDate = d.startDate;}
	if (not isLocalDate(d.endDate)) {arrayAppend(result.errors, "Choose the day the event ends.");}
	if (not d.allDay) {
		if (not isTime24(d.startTime)) {arrayAppend(result.errors, "Choose the time the event starts.");}
		if (not isTime24(d.endTime)) {arrayAppend(result.errors, "Choose the time the event ends.");}
	}
	if (not isValidTimeZone(d.timeZone)) {arrayAppend(result.errors, "Choose the event's time zone from the list.");}
	if (not arrayLen(result.errors)) {
		startLocal = d.startDate & " " & (d.allDay ? "00:00" : d.startTime);
		endLocal = d.endDate & " " & (d.allDay ? "23:59" : d.endTime);
		if (endLocal lte startLocal) {
			arrayAppend(result.errors, "The event has to end after it starts.");
		} else {
			startUtc = localToUtc(startLocal, d.timeZone);
			endUtc = localToUtc(endLocal, d.timeZone);
		}
	}
	// The rest
	if (not listFind(variables.statuses, d.status)) {arrayAppend(result.errors, "Choose the event's status.");}
	if (len(d.organizerName) gt 125) {arrayAppend(result.errors, "The organizer's name is too long.");}
	// The organizer can be one of the People cards (2026-10-16): the link is then person:user:5 or person:guest:3, and the
	// name is the card's own, so the card and the search engine data always show the current name.
	if (left(d.organizerUrl, 7) eq "person:") {
		local.organizerCard = getPeople().getCard(mid(d.organizerUrl, 8, 50));
		if (structIsEmpty(local.organizerCard)) {
			arrayAppend(result.errors, "Choose who organizes the event.");
		} else {
			d.organizerName = local.organizerCard.name;
		}
	} else if (len(d.organizerUrl) and not isWebAddress(d.organizerUrl)) {
		arrayAppend(result.errors, "The organizer's link has to start with http:// or https://.");
	}
	if (len(d.cost) gt 125) {arrayAppend(result.errors, "The cost is too long; keep it short, eg. $20 or Free.");}
	if (len(d.ticketUrl) and not isWebAddress(d.ticketUrl)) {arrayAppend(result.errors, "The tickets link has to start with http:// or https://.");}
	for (id in listToArray(d.locationIds)) {
		if (not isValid("integer", id) or structIsEmpty(application.locations.getLocation(id))) {
			arrayAppend(result.errors, "One of the locations no longer exists. Please choose again.");
			break;
		}
	}
	// RSVP
	if (d.webFormId gt 0) {
		rsvpForm = application.webForms.getForm(webFormId = d.webFormId);
		if (structIsEmpty(rsvpForm)) {
			arrayAppend(result.errors, "The RSVP form no longer exists. Please choose again.");
		} else {
			// The confirmation, the cancel link and the duplicate check all need the person's email address.
			for (rsvpField in rsvpForm.fields) {
				if (rsvpField.fieldType eq "email") {hasEmail = true;}
			}
			if (not hasEmail) {
				arrayAppend(result.errors, "The RSVP form needs an Email field, for the confirmation and the cancel link. Add one in Forms, or choose another form.");
			}
		}
	}
	if (not isValid("integer", d.capacity) or d.capacity lt 0 or d.capacity gt 1000000) {arrayAppend(result.errors, "Capacity has to be a whole number of people (or empty for no limit).");}
	if (not isValid("integer", d.maxPartySize) or d.maxPartySize lt 1 or d.maxPartySize gt 50) {arrayAppend(result.errors, "The most people per sign-up has to be between 1 and 50.");}
	// Paid sign-ups: a price per person, paid through Stripe when signing up.
	if (not reFind("^\d{1,7}(\.\d{1,2})?$", d.price)) {
		arrayAppend(result.errors, "The price has to be an amount such as 20 or 12.50 (or empty for free).");
	} else if (d.price gt 0) {
		if (d.webFormId lte 0) {
			arrayAppend(result.errors, "A price needs a sign-up form: people pay when they sign up.");
		} else if (not application.payments.getStatus().ready) {
			arrayAppend(result.errors, "To charge for sign-ups, set up Payments in Blog Options first.");
		}
	}
	if (not isValid("integer", d.refundHours) or d.refundHours lt 0 or d.refundHours gt 8760) {arrayAppend(result.errors, "Refunds has to be a whole number of hours (0 for no refunds).");}
	if (len(d.rsvpClosesDate)) {
		if (not isLocalDate(d.rsvpClosesDate) or not isTime24(d.rsvpClosesTime)) {
			arrayAppend(result.errors, "Choose the day and time sign-ups close, or leave both empty.");
		} else {
			rsvpClosesLocal = d.rsvpClosesDate & " " & d.rsvpClosesTime;
			if (len(endLocal) and rsvpClosesLocal gt endLocal) {
				arrayAppend(result.errors, "Sign-ups have to close before the event ends.");
			}
		}
	}
	if (arrayLen(result.errors)) {
		return result;
	}

	transaction {
		found = ormExecuteQuery("FROM BlogEvent WHERE BlogRef = :blogId AND PostRef = :postId", { blogId = javacast("int", application.BlogDbObj.getBlogId()), postId = javacast("int", arguments.postId) });
		if (arrayLen(found)) {
			entity = found[1];
		} else {
			entity = entityNew("BlogEvent");
			entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
			entity.setPostRef(javacast("int", arguments.postId));
			entity.setCreated(now());
			entity.setWebFormRef(javacast("int", 0));
			entity.setCapacity(javacast("int", 0));
			entity.setAskPartySize(false);
			entity.setMaxPartySize(javacast("int", 1));
			entity.setRsvpClosesLocal("");
		}
		entity.setStartLocal(startLocal);
		entity.setEndLocal(endLocal);
		entity.setTimeZone(d.timeZone);
		entity.setStartUtc(startUtc);
		entity.setEndUtc(endUtc);
		entity.setAllDay(d.allDay);
		entity.setStatus(d.status);
		entity.setOrganizerName(d.organizerName);
		entity.setOrganizerUrl(d.organizerUrl);
		entity.setCost(d.cost);
		entity.setTicketUrl(d.ticketUrl);
		entity.setWebFormRef(javacast("int", d.webFormId));
		entity.setCapacity(javacast("int", d.capacity));
		entity.setAskPartySize(d.askPartySize);
		entity.setMaxPartySize(javacast("int", d.maxPartySize));
		entity.setRsvpClosesLocal(rsvpClosesLocal);
		entity.setPrice(javacast("bigdecimal", val(d.price)));
		entity.setRefundHours(javacast("int", d.refundHours));
		entity.setUpdated(now());
		entitySave(entity);
		// Where: replace the event's locations, in the order given.
		queryExecute("DELETE FROM LocationOptionLookup WHERE PostRef = :postId AND BookingTypeRef = 0", { postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } });
		for (id in listToArray(d.locationIds)) {
			order++;
			lookup = entityNew("LocationOptionLookup");
			lookup.setLocationOptionRef(javacast("int", id));
			lookup.setBookingTypeRef(javacast("int", 0));
			lookup.setPostRef(javacast("int", arguments.postId));
			lookup.setSortOrder(javacast("int", order));
			lookup.setDate(now());
			entitySave(lookup);
		}
	}
	result.success = true;
	return result;
}

public boolean function deleteEvent(required numeric postId) output="false" hint="Takes the event off a post (the post itself stays)." {
	var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } };
	// Who was signed up, so the member group it gave can go once the event is gone (step 7).
	local.eventGone = getEvent(arguments.postId);
	transaction {
		queryExecute("DELETE FROM LocationOptionLookup WHERE PostRef = :postId AND BookingTypeRef = 0", params);
		queryExecute("DELETE FROM BlogEvent WHERE BlogRef = :blogId AND PostRef = :postId", params);
	}
	if (val(local.eventGone.eventId ?: 0)) {syncEventMemberGroups(local.eventGone.eventId);}
	return true;
}

public boolean function isLocationUsed(required numeric locationOptionId) output="false" hint="Whether any event offers a location (it can't be deleted while one does)." {
	return queryExecute("SELECT COUNT(*) AS n FROM LocationOptionLookup WHERE LocationOptionRef = :id AND PostRef > 0 AND BookingTypeRef = 0",
		{ id = { value = arguments.locationOptionId, cfsqltype = "cf_sql_integer" } }).n gt 0;
}

// ********************************************************************************************************************
	// Private
// *********************************************************************************************************************

private struct function normalize(required struct data) output="false" {
	var d = {};
	var field = "";
	var ids = "";
	var id = "";
	for (field in listToArray("startDate,startTime,endDate,endTime,timeZone,status,organizerName,organizerUrl,cost,ticketUrl,locationIds,rsvpClosesDate,rsvpClosesTime")) {
		d[field] = structKeyExists(arguments.data, field) ? trim(arguments.data[field]) : "";
	}
	d.allDay = structKeyExists(arguments.data, "allDay") and isBoolean(arguments.data.allDay) and arguments.data.allDay;
	if (not len(d.status)) {d.status = "scheduled";}
	d.webFormId = structKeyExists(arguments.data, "webFormId") and isValid("integer", arguments.data.webFormId) ? int(arguments.data.webFormId) : 0;
	d.capacity = structKeyExists(arguments.data, "capacity") and len(trim(arguments.data.capacity)) ? trim(arguments.data.capacity) : 0;
	d.askPartySize = structKeyExists(arguments.data, "askPartySize") and isBoolean(arguments.data.askPartySize) and arguments.data.askPartySize;
	d.maxPartySize = structKeyExists(arguments.data, "maxPartySize") and len(trim(arguments.data.maxPartySize)) ? trim(arguments.data.maxPartySize) : 1;
	if (not d.askPartySize) {d.maxPartySize = 1;}
	d.price = structKeyExists(arguments.data, "price") and len(trim(arguments.data.price)) ? reReplace(trim(arguments.data.price), "[^0-9.]", "", "all") : "0";
	if (not len(d.price)) {d.price = "0";}
	d.refundHours = structKeyExists(arguments.data, "refundHours") and len(trim(arguments.data.refundHours)) ? trim(arguments.data.refundHours) : 24;
	// Each location once, in the order given.
	for (id in listToArray(d.locationIds)) {
		if (not listFind(ids, trim(id))) {ids = listAppend(ids, trim(id));}
	}
	d.locationIds = ids;
	return d;
}

public string function localToUtc(required string localText, required string zoneId) output="false" hint="'yyyy-mm-dd HH:mm' in a time zone as an ISO 8601 UTC instant, eg. 2026-11-05T02:00:00Z." {
	var formatter = createObject("java", "java.time.format.DateTimeFormatter").ofPattern("yyyy-MM-dd HH:mm");
	var wallClock = createObject("java", "java.time.LocalDateTime").parse(arguments.localText, formatter);
	return wallClock.atZone(createObject("java", "java.time.ZoneId").of(arguments.zoneId)).toInstant().toString();
}

private boolean function isLocalDate(required string text) output="false" {
	if (not reFind("^\d{4}-\d{2}-\d{2}$", arguments.text)) {return false;}
	try {
		createObject("java", "java.time.LocalDate").parse(arguments.text);
		return true;
	} catch (any cfcatch) {return false;}
}

private boolean function isTime24(required string text) output="false" {
	return reFind("^([01]\d|2[0-3]):[0-5]\d$", arguments.text) gt 0;
}

private boolean function isValidTimeZone(required string zone) output="false" {
	if (not len(arguments.zone) or not (reFind("^[A-Za-z]+(/[A-Za-z0-9_+\-]+)+$", arguments.zone) or arguments.zone eq "UTC")) {
		return false;
	}
	try {
		createObject("java", "java.time.ZoneId").of(arguments.zone);
		return true;
	} catch (any cfcatch) {return false;}
}

private boolean function isWebAddress(required string text) output="false" {
	return len(arguments.text) lte 500 and reFindNoCase("^https?://[^\s<>""']+$", arguments.text) gt 0;
}

private string function valueOrEmpty(value) output="false" {
	if (isNull(arguments.value)) {return "";}
	return arguments.value;
}

private boolean function isTrue(value, boolean defaultValue="false") output="false" {
	if (isNull(arguments.value) or not isBoolean(arguments.value)) {return arguments.defaultValue;}
	return arguments.value;
}

// ********************************************************************************************************************
	// RSVP (2026-10-15): a form attached to the event. Capacity counts people (a sign-up for 3 takes 3 places); empty capacity
	// means no limit. Each sign-up is a WebFormSubmission with EventRef, PartySize and LocationOptionRef, saved as confirmed with
	// a ManageToken for its cancel link. ProxyController's submitWebForm checks and saves inside the form's lock, so two people
	// can't both take the last place. Cancelled sign-ups stay (shown as cancelled) and free their places. No waitlist.
// *********************************************************************************************************************

public struct function getRsvpState(required struct ev, string language="" hint="For the messages; empty is the page's.") output="false" hint="Whether sign-ups are open right now: { open, message (why not, for the visitor), capacity (0 = no limit), taken (people), placesLeft (-1 = no limit), maxParty (the most one sign-up may bring) }." {
	var state = { open: false, message: "", capacity: arguments.ev.capacity, taken: 0, placesLeft: -1, maxParty: 1, paid: false, priceText: "" };
	var about = arguments.ev;
	if (len(arguments.language)) {
		return inLanguage(arguments.language, function() { return getRsvpState(about); });
	}
	if (arguments.ev.webFormId lte 0) {
		return state;
	}
	// Paid (2026-10-15): only while Stripe is set up; otherwise sign-ups pause rather than go through unpaid.
	if (arguments.ev.price gt 0) {
		state.paid = true;
		state.priceText = said("events.priceOnline", { price: application.payments.formatMoney(arguments.ev.price) }) & (arguments.ev.refundHours gt 0 ? " " & said("events.refundRule", { time: refundWindowText(arguments.ev.refundHours) }) : "");
	}
	state.taken = getPlacesTaken(arguments.ev.eventId);
	if (arguments.ev.capacity gt 0) {
		state.placesLeft = max(arguments.ev.capacity - state.taken, 0);
	}
	if (arguments.ev.status eq "cancelled") {
		state.message = said("events.isCancelled");
	} else if (arguments.ev.status eq "postponed") {
		state.message = said("events.paused");
	} else if (not createObject("java", "java.time.Instant").now().isBefore(createObject("java", "java.time.Instant").parse(getRsvpCloseUtc(arguments.ev)))) {
		state.message = said("forms.closed");
	} else if (state.placesLeft eq 0) {
		state.message = said("events.full");
	} else if (state.paid and not application.payments.getStatus().ready) {
		state.message = said("events.pausedNow");
	} else {
		state.open = true;
		state.maxParty = arguments.ev.askPartySize ? arguments.ev.maxPartySize : 1;
		if (state.placesLeft gt 0) {
			state.maxParty = min(state.maxParty, state.placesLeft);
		}
	}
	return state;
}

public string function getRsvpCloseUtc(required struct ev) output="false" hint="When sign-ups close: the owner's closing time, or 24 hours before the event starts (owner, 10-16; it was the start)." {
	if (len(arguments.ev.rsvpClosesLocal)) {
		try {
			return localToUtc(arguments.ev.rsvpClosesLocal, arguments.ev.timeZone);
		} catch (any cfcatch) {}
	}
	try {
		return createObject("java", "java.time.Instant").parse(arguments.ev.startUtc).minusSeconds(86400).toString();
	} catch (any cfcatch) {}
	return arguments.ev.startUtc;
}

public numeric function getPlacesTaken(required numeric eventId) output="false" hint="The people counted by an event's confirmed sign-ups." {
	// Places held while someone is on the payment page count too, until the hold runs out.
	var rows = queryExecute("SELECT SUM(PartySize) AS People FROM WebFormSubmission WHERE EventRef = :id AND (Status = 'confirmed' OR (Status = 'held' AND HoldExpiresAt > :now))",
		{ id = { value = arguments.eventId, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
	return val(rows.People);
}

public boolean function isSignedUp(required numeric eventId, required string email) output="false" hint="Whether this email already has a place at the event (confirmed, or held while paying)." {
	return queryExecute("SELECT COUNT(*) AS n FROM WebFormSubmission WHERE EventRef = :id AND LOWER(Email) = :email AND (Status = 'confirmed' OR (Status = 'held' AND HoldExpiresAt > :now))",
		{ id = { value = arguments.eventId, cfsqltype = "cf_sql_integer" }, email = { value = lCase(trim(arguments.email)), cfsqltype = "cf_sql_varchar" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } }).n gt 0;
}

public struct function checkRsvp(required struct ev, required string email, partySize="1", locationOptionId="0") output="false" hint="Checks the event part of a sign-up (call inside the form's lock, right before saving): open, the party size, the way to attend, duplicates and the places left. Returns { valid, errors: { field: message }, message, partySize, locationOptionId }." {
	var state = getRsvpState(arguments.ev);
	var result = { valid: false, errors: {}, message: "", partySize: 1, locationOptionId: 0 };
	if (not state.open) {
		result.message = state.message;
		return result;
	}
	// How many
	if (arguments.ev.askPartySize) {
		if (not isValid("integer", arguments.partySize) or arguments.partySize lt 1 or arguments.partySize gt arguments.ev.maxPartySize) {
			result.errors[ "rsvpPartySize" ] = said("events.error.howMany");
		} else {
			result.partySize = int(arguments.partySize);
		}
	}
	// Which way they'll attend: asked only when the event offers more than one.
	if (arrayLen(arguments.ev.locationIds) eq 1) {
		result.locationOptionId = arguments.ev.locationIds[1];
	} else if (arrayLen(arguments.ev.locationIds) gt 1) {
		if (isValid("integer", arguments.locationOptionId) and arrayFind(arguments.ev.locationIds, int(arguments.locationOptionId))) {
			result.locationOptionId = int(arguments.locationOptionId);
		} else {
			result.errors[ "rsvpLocation" ] = said("events.error.howAttend");
		}
	}
	if (not structIsEmpty(result.errors)) {
		return result;
	}
	if (isSignedUp(arguments.ev.eventId, arguments.email)) {
		result.message = said("events.error.already") & (arguments.ev.price gt 0 ? " " & said("events.error.alreadyPaying") : "");
		return result;
	}
	if (state.placesLeft gte 0 and result.partySize gt state.placesLeft) {
		result.message = said("events.error.onlyLeft", { count: state.placesLeft });
		return result;
	}
	result.valid = true;
	return result;
}

public string function renderRsvpExtrasHtml(required struct ev, required struct state, required string idPrefix) output="false" hint="The event's own questions, shown after the RSVP form's fields: how many people (when asked) and how they'll attend (when there's more than one way). Marked up like the form's fields; webForms.js sends them as rsvpPartySize and rsvpLocation." {
	var html = "";
	var n = 0;
	var place = "";
	var errorDiv = "";
	if (arguments.ev.askPartySize and arguments.state.maxParty gt 1) {
		errorDiv = '<div class="galaxieWebFormError k-widget k-tooltip k-tooltip-validation k-invalid-msg" id="' & arguments.idPrefix & 'rsvpPartySize_error" role="alert" hidden="hidden"></div>';
		html = html & '<div class="galaxieWebFormField" data-field="rsvpPartySize"><label for="' & arguments.idPrefix & 'rsvpPartySize">' & encodeForHtml(said("events.howMany")) & ' *</label><select id="' & arguments.idPrefix & 'rsvpPartySize" name="rsvpPartySize" style="width: 120px;" aria-describedby="' & arguments.idPrefix & 'rsvpPartySize_error">';
		for (n = 1; n <= arguments.state.maxParty; n++) {
			html = html & '<option value="' & n & '">' & n & '</option>';
		}
		html = html & '</select>' & errorDiv & '</div>';
	}
	if (arrayLen(arguments.ev.locations) gt 1) {
		html = html & '<div class="galaxieWebFormField" data-field="rsvpLocation" role="radiogroup" aria-labelledby="' & arguments.idPrefix & 'rsvpLocation_label"><div class="galaxieWebFormLabel" id="' & arguments.idPrefix & 'rsvpLocation_label">' & encodeForHtml(said("events.howAttend")) & ' *</div>';
		for (place in arguments.ev.locations) {
			html = html & '<div class="galaxieWebFormChoice"><input type="radio" class="k-radio" name="rsvpLocation" id="' & arguments.idPrefix & 'rsvpLocation' & place.locationOptionId & '" value="' & place.locationOptionId & '"> <label class="k-radio-label" for="' & arguments.idPrefix & 'rsvpLocation' & place.locationOptionId & '">' & encodeForHtml(place.label) & '</label></div>';
		}
		html = html & '<div class="galaxieWebFormError k-widget k-tooltip k-tooltip-validation k-invalid-msg" id="' & arguments.idPrefix & 'rsvpLocation_error" role="alert" hidden="hidden"></div></div>';
	}
	return html;
}

public string function placesText(required struct state) output="false" hint="eg. '12 of 40 places left', or '' with no limit." {
	if (arguments.state.placesLeft lt 0) {
		return "";
	}
	return said("events.placesLeft", { left: arguments.state.placesLeft, count: arguments.state.capacity });
}

private string function postLink(required numeric postId, required struct post) output="false" hint="The post's own address. With more than one language it is looked up with the post's language (/fr/...), whatever language the page or the email around it is in." {
	return application.blog.hasExtraLanguages() ? application.blog.makeLink(postId = arguments.postId) : application.blog.makeLink(isPage = arguments.post["IsPage"], postAlias = arguments.post["PostAlias"], datePosted = arguments.post["DatePosted"]);
}

public struct function getPostInfo(required numeric postId) output="false" hint="{ title, url } of the event's post (pending and removed posts too)." {
	var post = application.blog.posts.getPostByPostId(postId = arguments.postId, showPendingPosts = true, showRemovedPosts = true);
	if (not isArray(post) or not arrayLen(post)) {
		return { title: "", url: application.blogHostUrl };
	}
	return { title: post[1]["Title"], url: postLink(arguments.postId, post[1]) };
}

public struct function getRsvp(submissionId="0", string token="") output="false" hint="One sign-up with its event, by id or by the token in its cancel link; empty when not found. { submissionId, eventId, postId, name, email, partySize, location (struct or empty), status (confirmed, cancelled, held while paying, expired), created, cancelledAt, manageToken, manageUrl, canCancel, paymentStatus, amountTotal, amountPaid, refundOnCancel, ev, title, postUrl, values }." {
	var rows = "";
	var sql = "SELECT s.WebFormSubmissionId, s.EventRef, s.Name, s.Email, s.PartySize, s.LocationOptionRef, s.Status, s.Created, s.CancelledAt, s.ManageToken, s.ValuesJson, s.PaymentStatus, s.AmountTotal, s.AmountPaid, s.HoldExpiresAt, e.PostRef
		FROM WebFormSubmission s INNER JOIN BlogEvent e ON e.EventId = s.EventRef
		WHERE e.BlogRef = :blogId AND s.EventRef > 0 AND ";
	var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } };
	var r = {};
	var info = {};
	if (reFind("^[a-f0-9]{64}$", arguments.token)) {
		params.token = { value = arguments.token, cfsqltype = "cf_sql_varchar" };
		rows = queryExecute(sql & "s.ManageToken = :token", params);
	} else if (isValid("integer", arguments.submissionId) and arguments.submissionId gt 0) {
		params.id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" };
		rows = queryExecute(sql & "s.WebFormSubmissionId = :id", params);
	} else {
		return {};
	}
	if (not rows.recordCount) {
		return {};
	}
	r = {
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
	};
	r.manageUrl = application.blog.getVisitorLink("manageRsvp=" & r.manageToken, application.blog.visitorLanguage("rsvp", r.submissionId));
	r.ev = getEvent(r.postId);
	info = getPostInfo(r.postId);
	r.title = info.title;
	r.postUrl = info.url;
	// A cancel link stops working once the event has started.
	r.canCancel = r.status eq "confirmed" and not structIsEmpty(r.ev) and createObject("java", "java.time.Instant").now().isBefore(createObject("java", "java.time.Instant").parse(r.ev.startUtc));
	r.refundOnCancel = r.canCancel ? getRefundOnCancel(r) : 0;
	return r;
}

// ********************************************************************************************************************
	// Paid sign-ups (2026-10-15), through the blog owner's Stripe account (Payments.cfc). The sign-up is saved as held, which
	// takes its places for as long as the payment page stays open (variables.holdMinutes); the verified payment webhook
	// (api/stripeWebhook.cfm) confirms it and sends the emails - never the browser. Going back from Stripe, or the
	// checkout expiring, releases it. Cancelling refunds what was paid when it's at least the event's RefundHours before the start;
	// the owner cancelling always refunds.
// *********************************************************************************************************************

public numeric function getHoldMinutes() output="false" hint="How long a place is held while someone pays: a little longer than Stripe's payment page stays open (31 minutes)." {
	return 34;
}

public boolean function confirmPaidRsvp(required numeric submissionId, required amountPaid) output="false" hint="Called for a verified payment webhook: confirms a held sign-up. Returns true when it changed, so a repeated webhook does nothing." {
	var done = false;
	transaction {
		done = queryExecute("SELECT COUNT(*) AS n FROM WebFormSubmission WHERE WebFormSubmissionId = :id AND EventRef > 0 AND Status IN ('held', 'expired')",
			{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } }).n gt 0;
		if (done) {
			queryExecute("UPDATE WebFormSubmission SET Status = 'confirmed', PaymentStatus = 'paid', AmountPaid = :paid WHERE WebFormSubmissionId = :id",
				{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" }, paid = { value = val(arguments.amountPaid), cfsqltype = "cf_sql_decimal", scale = 2 } });
		}
	}
	// Admin notifications (2026-11-16): a sign-up held for payment is now confirmed.
	if (done) {
		try {
			local.row = queryExecute("SELECT EventRef, Name, PartySize FROM WebFormSubmission WHERE WebFormSubmissionId = :id", { id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } });
			application.webForms.tellAdminsSignup(val(local.row.EventRef), local.row.Name ?: "", val(local.row.PartySize));
		} catch (any cfcatch) {}
	}
	// Paid: the sign-up now counts for its event's member group (step 7).
	if (done) {try {syncMemberGroups(getRsvp(submissionId = arguments.submissionId).email ?: "");} catch (any cfcatch) {}}
	return done;
}

public boolean function expireHeldRsvp(required numeric submissionId) output="false" hint="Releases a sign-up held for payment (they went back, or the checkout expired). Returns true when it was held." {
	var done = false;
	transaction {
		done = queryExecute("SELECT COUNT(*) AS n FROM WebFormSubmission WHERE WebFormSubmissionId = :id AND EventRef > 0 AND Status = 'held'",
			{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } }).n gt 0;
		if (done) {
			queryExecute("UPDATE WebFormSubmission SET Status = 'expired', PaymentStatus = 'expired' WHERE WebFormSubmissionId = :id",
				{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } });
		}
	}
	return done;
}

public void function refreshRsvpPaymentStatus(required numeric submissionId) output="false" hint="Sets a sign-up's PaymentStatus from its payments after a refund: refunded or partlyRefunded." {
	var totals = application.payments.getRsvpPaymentTotals(arguments.submissionId);
	if (totals.refunded lte 0) {
		return;
	}
	transaction {
		queryExecute("UPDATE WebFormSubmission SET PaymentStatus = :status WHERE WebFormSubmissionId = :id",
			{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" }, status = { value = totals.refunded gte totals.paid ? "refunded" : "partlyRefunded", cfsqltype = "cf_sql_varchar" } });
	}
}

public numeric function getRefundOnCancel(required struct rsvp) output="false" hint="What the person gets back if they cancel now: everything paid online when it's at least the event's RefundHours before the start, otherwise 0." {
	var totals = "";
	if (structIsEmpty(arguments.rsvp.ev) or arguments.rsvp.ev.refundHours lte 0 or arguments.rsvp.amountPaid lte 0) {
		return 0;
	}
	if (createObject("java", "java.time.Instant").parse(arguments.rsvp.ev.startUtc).minusSeconds(javacast("long", arguments.rsvp.ev.refundHours * 3600)).isBefore(createObject("java", "java.time.Instant").now())) {
		return 0;
	}
	totals = application.payments.getRsvpPaymentTotals(arguments.rsvp.submissionId);
	return totals.refundable;
}

public string function refundWindowText(required numeric hours) output="false" hint="eg. '24 hours', '2 days'." {
	if (arguments.hours gte 48 and arguments.hours mod 24 eq 0) {
		return said("events.days", { count: arguments.hours / 24 });
	}
	return said("booking.hours", { count: arguments.hours });
}

public void function sendRsvpEmails(required struct rsvp hint="From getRsvp().", required string kind, refunded="0") output="false" hint="The emails for a sign-up: 'confirmed' (to the person, with the calendar file), 'ownerNew' (a paid sign-up, to the form's notify addresses, once paid), 'cancelledByPerson' (to the person and the owner), 'cancelledByOwner' (to the person) or 'eventCancelled' (to the person, from Cancel all and refund). refunded is shown when money went back. A mail problem is logged and never undoes the sign-up." {
	var r = arguments.rsvp;
	var renderer = createObject("component", application.rendererComponentPath);
	var utils = createObject("component", application.utilsComponentPath);
	var owner = application.BlogDbObj.getBlogEmail();
	var webForm = application.webForms.getForm(webFormId = r.ev.webFormId);
	var recipients = (not structIsEmpty(webForm) and len(webForm.notifyEmails)) ? webForm.notifyEmails : owner;
	var emailBody = "";
	var details = "";
	var recipient = "";
	var field = "";
	var refundLine = "";
	// The person's email is in the language they signed up in (5.35), the owner's in the admin's.
	var language = application.blog.visitorLanguage("rsvp", r.submissionId);
	var before = request.galaxieEventLanguage ?: "";
	try {
		request.galaxieEventLanguage = language;
		if (val(arguments.refunded) gt 0) {
			refundLine = '<p>' & encodeForHtml(said("email.rsvpRefunded", { amount: application.payments.formatMoney(arguments.refunded) })) & '</p>';
		}
		if (listFind("confirmed,cancelledByPerson,cancelledByOwner,eventCancelled", arguments.kind) and isValid("email", r.email)) {
			emailBody = renderer.renderEmail(
				email = r.email,
				emailTitle = said(arguments.kind eq "confirmed" ? "email.rsvpHaveTitle" : (arguments.kind eq "eventCancelled" ? "email.rsvpEventCancelledTitle" : "email.rsvpCancelledTitle")),
				emailDesc = r.title,
				emailBody = rsvpEmailHtml(r, arguments.kind neq "confirmed", arguments.kind eq "cancelledByPerson") & (arguments.kind eq "cancelledByOwner" ? "<p>" & encodeForHtml(said("email.rsvpByOrganizer")) & "</p>" : "") & (arguments.kind eq "eventCancelled" ? "<p>" & encodeForHtml(said("email.rsvpEventOff")) & "</p>" : "") & refundLine & (arguments.kind eq "confirmed" and structKeyExists(application, "members") ? application.members.invitationHtml(r.email, language) : ""),
				callToActionText = said("email.rsvpSeeEvent"),
				callToActionLink = r.postUrl,
				language = language
			);
			if (arguments.kind eq "confirmed") {
				utils.mail(to = r.email, cc = "", subject = said("email.rsvpHaveSubject", { event: r.title }), body = emailBody, attachmentName = "event.ics", attachmentContent = buildIcs(eventForRsvp(r), r.title, r.postUrl), attachmentType = "text/calendar");
			} else {
				utils.mail(to = r.email, cc = "", subject = said(arguments.kind eq "eventCancelled" ? "email.rsvpEventCancelledSubject" : "email.rsvpCancelledSubject", { event: r.title }), body = emailBody);
			}
		}
		// The owner: a new paid sign-up (free ones come with the form's own notification), and cancellations by the person.
		request.galaxieEventLanguage = application.blog.getAdminLanguage();
		if (arguments.kind eq "ownerNew" or arguments.kind eq "cancelledByPerson") {
			if (arguments.kind eq "ownerNew") {
				details = '<table cellpadding="5" cellspacing="5" border="0" align="left">';
				if (not structIsEmpty(webForm)) {
					for (field in webForm.fields) {
						details = details & '<tr><td align="right" valign="top">' & encodeForHtml(field.label) & ':</td><td align="left">' & encodeForHtml(structKeyExists(r.values, field.fieldName) ? r.values[field.fieldName] : "") & '</td></tr>';
					}
				}
				details = details & '<tr><td align="right">People:</td><td align="left">' & r.partySize & '</td></tr>';
				if (not structIsEmpty(r.location)) {details = details & '<tr><td align="right">How:</td><td align="left">' & encodeForHtml(r.location.label) & '</td></tr>';}
				details = details & '<tr><td align="right">Paid:</td><td align="left">' & encodeForHtml(application.payments.formatMoney(r.amountPaid)) & '</td></tr>';
				details = details & '<tr><td align="right">Places taken:</td><td align="left">' & getPlacesTaken(r.eventId) & (r.ev.capacity gt 0 ? " of " & r.ev.capacity : "") & '</td></tr></table>';
			} else {
				details = "<p>" & encodeForHtml(len(r.name) ? r.name : r.email) & " (" & encodeForHtml(r.email) & ") cancelled their place" & (r.partySize gt 1 ? " for " & r.partySize & " people" : "") & " at " & encodeForHtml(r.title) & ". The places are free again.</p>" & (val(arguments.refunded) gt 0 ? "<p>Refunded to them: " & encodeForHtml(application.payments.formatMoney(arguments.refunded)) & "</p>" : "");
			}
			emailBody = renderer.renderEmail(
				email = listFirst(recipients),
				emailTitle = arguments.kind eq "ownerNew" ? "New paid sign-up" : "Sign-up cancelled",
				emailDesc = r.title,
				emailBody = details,
				callToActionText = "",
				callToActionLink = ""
			);
			for (recipient in listToArray(recipients)) {
				if (isValid("email", trim(recipient))) {
					utils.mail(to = trim(recipient), subject = (arguments.kind eq "ownerNew" ? "New sign-up: " : "Sign-up cancelled: ") & r.title, body = emailBody);
				}
			}
		}
	} catch (any cfcatch) {
		cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Event RSVP #r.submissionId# (#arguments.kind#): the email could not be sent: #cfcatch.message#");
	} finally {
		request.galaxieEventLanguage = before;
	}
}

public boolean function cancelRsvp(required numeric submissionId) output="false" hint="Marks a confirmed sign-up cancelled; it stays in the list and its places are free again." {
	var done = false;
	transaction {
		done = queryExecute("SELECT COUNT(*) AS n FROM WebFormSubmission WHERE WebFormSubmissionId = :id AND EventRef > 0 AND Status = 'confirmed'",
			{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" } }).n gt 0;
		if (done) {
			queryExecute("UPDATE WebFormSubmission SET Status = 'cancelled', CancelledAt = :now WHERE WebFormSubmissionId = :id",
				{ id = { value = arguments.submissionId, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
		}
	}
	// Cancelled: the member group it gave goes, unless something else still gives it (step 7).
	if (done) {try {syncMemberGroups(getRsvp(submissionId = arguments.submissionId).email ?: "");} catch (any cfcatch) {}}
	return done;
}

public array function getRsvps(required numeric eventId) output="false" hint="An event's sign-ups for the owner, confirmed first, then cancelled; each oldest first." {
	var rows = queryExecute("
		SELECT s.WebFormSubmissionId, s.Name, s.Email, s.PartySize, s.LocationOptionRef, s.Status, s.Created, s.CancelledAt, s.ValuesJson, s.PaymentStatus, s.AmountPaid, s.HoldExpiresAt
		FROM WebFormSubmission s INNER JOIN BlogEvent e ON e.EventId = s.EventRef
		WHERE s.EventRef = :id AND e.BlogRef = :blogId
		ORDER BY CASE WHEN s.Status = 'confirmed' THEN 0 ELSE 1 END, s.Created, s.WebFormSubmissionId",
		{ id = { value = arguments.eventId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	var list = [];
	var place = {};
	cfloop(query="rows") {
		place = val(rows.LocationOptionRef) gt 0 ? application.locations.getLocation(rows.LocationOptionRef) : {};
		arrayAppend(list, {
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
			// held = on the payment page now; expired = left without paying (or the hold ran out).
			paying: valueOrEmpty(rows.Status) eq "held" and isDate(rows.HoldExpiresAt) and rows.HoldExpiresAt gt now(),
			values: len(rows.ValuesJson) and isJSON(rows.ValuesJson) ? deserializeJSON(rows.ValuesJson) : {}
		});
	}
	return list;
}

public string function getRsvpsCsv(required struct ev) output="false" hint="An event's sign-ups as CSV: the form's fields, then people, how they'll attend, status and dates." {
	var webForm = application.webForms.getForm(webFormId = arguments.ev.webFormId);
	var fields = structIsEmpty(webForm) ? [] : webForm.fields;
	var field = "";
	var r = "";
	var cells = [];
	var CRLF = chr(13) & chr(10);
	var csv = "";
	for (field in fields) {arrayAppend(cells, csvCell(field.label));}
	arrayAppend(cells, "People,How,Status,Paid,Payment,Signed up,Cancelled");
	csv = arrayToList(cells, ",") & CRLF;
	for (r in getRsvps(arguments.ev.eventId)) {
		cells = [];
		for (field in fields) {
			arrayAppend(cells, csvCell(structKeyExists(r.values, field.fieldName) ? r.values[field.fieldName] : ""));
		}
		arrayAppend(cells, r.partySize);
		arrayAppend(cells, csvCell(r.locationLabel));
		arrayAppend(cells, csvCell(r.status eq "held" and not r.paying ? "expired" : r.status));
		arrayAppend(cells, r.amountPaid gt 0 ? numberFormat(r.amountPaid, "0.00") : "");
		arrayAppend(cells, csvCell(r.paymentStatus eq "none" ? "" : r.paymentStatus));
		arrayAppend(cells, isDate(r.created) ? dateTimeFormat(r.created, "yyyy-mm-dd HH:nn") : "");
		arrayAppend(cells, isDate(r.cancelledAt) ? dateTimeFormat(r.cancelledAt, "yyyy-mm-dd HH:nn") : "");
		csv = csv & arrayToList(cells, ",") & CRLF;
	}
	return csv;
}

public string function rsvpEmailHtml(required struct rsvp hint="From getRsvp().", boolean cancelled="false", boolean byPerson="true" hint="Cancelled by the person themselves (thanks them), or by the organizer.") output="false" hint="The body of the email confirming a place (or its cancellation): the event, when, the way they chose to attend with its details, how many people, Add to Google Calendar, and the cancel link. Every value is encoded here." {
	var r = arguments.rsvp;
	var html = "";
	html = '<p><b>' & encodeForHtml(r.title) & '</b><br/>' & encodeForHtml(whenText(r.ev)) & '</p>';
	if (arguments.cancelled) {
		html = html & '<p>' & encodeForHtml(said("email.rsvpCancelled", { count: r.partySize })) & (arguments.byPerson ? ' ' & encodeForHtml(said("email.rsvpThanks")) : '') & '</p>';
		return html;
	}
	html = html & '<p>' & encodeForHtml(said("email.rsvpHave", { count: r.partySize })) & (r.amountPaid gt 0 ? ' ' & encodeForHtml(said("email.rsvpPaid", { amount: application.payments.formatMoney(r.amountPaid) })) : '') & '</p>';
	if (not structIsEmpty(r.location)) {
		html = html & '<p><b>' & encodeForHtml(r.location.label) & '</b></p>' & application.locations.getDetailsHtml(r.location, eventLanguage());
	} else if (arrayLen(r.ev.locations)) {
		html = html & application.locations.getDetailsHtml(r.ev.locations[1], eventLanguage());
	}
	html = html & '<p>' & replace(encodeForHtml(said("email.rsvpCalendar")), encodeForHtml("{link}"), '<a href="' & encodeForHtmlAttribute(googleCalendarUrl(eventForRsvp(r), r.title, r.postUrl)) & '">' & encodeForHtml(said("events.googleCalendar")) & '</a>') & '</p>';
	html = html & '<p>' & replace(encodeForHtml(said("email.rsvpCancelHow")), encodeForHtml("{link}"), '<a href="' & encodeForHtmlAttribute(r.manageUrl) & '">' & encodeForHtml(said("email.rsvpCancelLink")) & '</a>') & (r.amountPaid gt 0 ? ' ' & (r.ev.refundHours gt 0 ? encodeForHtml(said("events.refundRule", { time: refundWindowText(r.ev.refundHours) })) : encodeForHtml(said("email.rsvpNoRefund"))) : '') & '</p>';
	return html;
}

public struct function eventForRsvp(required struct rsvp) output="false" hint="The event as this person will attend it: only the way they chose, for their calendar link and .ics file." {
	var ev = duplicate(arguments.rsvp.ev);
	if (not structIsEmpty(arguments.rsvp.location)) {
		ev.locations = [ arguments.rsvp.location ];
	}
	return ev;
}

private string function csvCell(required value) output="false" {
	var text = isSimpleValue(arguments.value) ? toString(arguments.value) : "";
	// A cell starting with = + - @ would run as a formula in a spreadsheet.
	if (reFind("^[=+\-@]", text)) {text = "'" & text;}
	return '"' & replace(text, '"', '""', "all") & '"';
}

// ********************************************************************************************************************
	// Around the site (2026-10-15): the Upcoming Events pod (includes/templates/content/pods/upcomingEvents.cfm, a content
	// template that Themes can switch off), the Events page (/events, includes/templates/eventListContentHtml.cfm), the public
	// calendar feed (api/eventsFeed.cfm) and the event summary at the top of the subscriber email (Renderer.cfc).
	// Only events on released posts are shown. The pod and the page are cached (cache/events, cleared by flushListings when an
	// event changes, and after an hour so finished events move to Past).
// *********************************************************************************************************************

public array function getPublicEvents(string which="upcoming" hint="upcoming or past", numeric limit="0" hint="0 = all.") output="false" hint="Events visitors can see (released, not removed posts): upcoming (not ended yet, soonest first) or past (latest first). [{ postId, title, url, ev, isOver }]" {
	/* With more than one language (5.35): the page's own events, and on another language's page the main language's too, unless one
	of the page's events is its translation. Each links to its own post. */
	// A language that isn't shown yet counts: its events stay out of the main language's list.
	var several = application.blog.hasExtraLanguages();
	var pageCode = several ? application.blog.getPageLanguageCode() : "";
	var translated = {};
	var isMain = true;
	var rows = queryExecute("
		SELECT e.PostRef, e.EndUtc, p.Title, p.IsPage, p.PostAlias, p.DatePosted#several ? ", p.Language, p.TranslationGroup" : ""#
		FROM BlogEvent e INNER JOIN Post p ON p.PostId = e.PostRef
		WHERE e.BlogRef = :blogId AND p.Released = #application.sqlTrue# AND p.Remove = #application.sqlFalse#
		ORDER BY e.StartUtc", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	var list = [];
	var nowInstant = createObject("java", "java.time.Instant").now();
	var isOver = false;
	var ev = {};
	var reversed = [];
	var n = 0;
	if (len(pageCode)) {
		cfloop(query="rows") {
			if ((rows.Language ?: "") eq pageCode and len(rows.TranslationGroup ?: "")) {
				translated[rows.TranslationGroup] = true;
			}
		}
	}
	cfloop(query="rows") {
		if (several) {
			isMain = application.blog.getTranslations().isMainCode(rows.Language ?: "");
			if (len(pageCode) ? ((rows.Language ?: "") neq pageCode and (not isMain or (len(rows.TranslationGroup ?: "") and structKeyExists(translated, rows.TranslationGroup)))) : not isMain) {
				continue;
			}
		}
		try {
			isOver = not nowInstant.isBefore(createObject("java", "java.time.Instant").parse(rows.EndUtc));
		} catch (any cfcatch) {continue;}
		if ((arguments.which eq "past") neq isOver) {
			continue;
		}
		ev = getEvent(rows.PostRef);
		if (structIsEmpty(ev)) {continue;}
		arrayAppend(list, {
			postId: rows.PostRef,
			title: rows.Title,
			url: application.blog.makeLink(isPage = rows.IsPage, postAlias = rows.PostAlias, datePosted = rows.DatePosted, language = several ? (isMain ? "main" : rows.Language) : ""),
			ev: ev,
			isOver: isOver
		});
	}
	if (arguments.which eq "past") {
		// Latest first.
		reversed = [];
		for (n = arrayLen(list); n >= 1; n--) {arrayAppend(reversed, list[n]);}
		list = reversed;
	}
	if (arguments.limit gt 0 and arrayLen(list) gt arguments.limit) {
		list = arraySlice(list, 1, arguments.limit);
	}
	return list;
}

public string function getEventsPageUrl() output="false" hint="The Events page, eg. https://example.com/events (a Page or Page Collection with the alias 'events' wins, so link to it the same way)." {
	return application.blog.addLanguagePrefix(application.blogHostUrl & (application.serverRewriteRuleInPlace ? "" : "/index.cfm") & "/events");
}

public string function getFeedUrl() output="false" hint="The public calendar feed (iCal) of this blog's events." {
	return application.blogHostUrl & "/api/eventsFeed.cfm";
}

public void function ensurePodTemplate() output="false" hint="Makes sure the Upcoming Events pod has its ContentTemplate row (so Themes can switch it off). Run by the 4.9 update and, once per application start, by the sidebar; new installs get it the same way. Safe to run more than once." {
	var found = 0;
	if (structKeyExists(variables, "podTemplateChecked") and variables.podTemplateChecked) {
		return;
	}
	// Only once per application start, also when it fails: the sidebar calls this on every page, and a failure that is
	// retried every time turns into thousands of database errors (2,157 in three days on a live blog, 2026-10-18).
	variables.podTemplateChecked = true;
	try {
		found = queryExecute("SELECT COUNT(*) AS FoundRows FROM ContentTemplate WHERE ContentTemplateName = :name", { name = { value = "upcomingEventsPod", cfsqltype = "varchar" } }).FoundRows;
		if (val(found) eq 0) {
			addContentTemplateRow("upcomingEventsPod", "The upcoming events pod", "includes/templates/sideBar.cfm", "includes/layers/sideBar.cfm", 2);
		}
	} catch (any cfcatch) {
		cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Events: the Upcoming Events pod template could not be added: #cfcatch.message#");
	}
}

public void function addContentTemplateRow(required string name, required string description, required string parentTemplatePath, required string templatePath, required numeric templateTypeId) output="false" hint="Adds a ContentTemplate row with plain SQL (2026-10-18). Not with entitySave: on blogs whose ContentTemplateId does not number itself (older SQL Server installs, where the installer gave every row its id), the ORM insert fails with 'Cannot insert the value NULL into column ContentTemplateId', and the failed entity stays in the ORM session. So: insert without an id first, and when the database refuses, give the row the next id." {
	var typeFound = queryExecute("SELECT COUNT(*) AS FoundRows FROM ContentTemplateType WHERE ContentTemplateTypeId = :id", { id = { value = arguments.templateTypeId, cfsqltype = "integer" } });
	var params = {
		typeRef = { value = arguments.templateTypeId, cfsqltype = "integer", null = (typeFound.FoundRows eq 0) },
		parentPath = { value = arguments.parentTemplatePath, cfsqltype = "varchar" },
		name = { value = arguments.name, cfsqltype = "varchar" },
		description = { value = arguments.description, cfsqltype = "varchar" },
		path = { value = arguments.templatePath, cfsqltype = "varchar" },
		yes = { value = 1, cfsqltype = "bit" },
		no = { value = 0, cfsqltype = "bit" },
		now = { value = now(), cfsqltype = "timestamp" }
	};
	var columns = "ContentTemplateTypeRef, ParentTemplatePath, ContentTemplateName, ContentTemplateDesc, ContentTemplatePath, ContentTemplateUrl, EnableContentTemplate, CustomOutput, Cache, Active, #application.sqlDate#";
	var values = ":typeRef, :parentPath, :name, :description, :path, '', :yes, :no, :yes, :yes, :now";
	var nextId = "";
	try {
		queryExecute("INSERT INTO ContentTemplate (#columns#) VALUES (#values#)", params);
	} catch (database cfcatch) {
		// The id does not number itself here: use the next one.
		nextId = queryExecute("SELECT COALESCE(MAX(ContentTemplateId), 0) + 1 AS NextId FROM ContentTemplate").NextId;
		params.id = { value = nextId, cfsqltype = "integer" };
		queryExecute("INSERT INTO ContentTemplate (ContentTemplateId, #columns#) VALUES (:id, #values#)", params);
	}
}

// Which event posts show a location, a person (as host) or a form (for sign-ups) (2026-10-19, for 5.0): the cached page of
// each shows that location, name or Sign up button, so editing one of them has to clear those pages.
public array function getPostIdsForLocation(required numeric locationOptionId) output="false" {
	return postIdList(queryExecute("SELECT PostRef FROM LocationOptionLookup WHERE LocationOptionRef = :id AND PostRef > 0 AND BookingTypeRef = 0",
		{ id = { value = arguments.locationOptionId, cfsqltype = "cf_sql_integer" } }));
}

public array function getPostIdsForPerson(required string ref) output="false" hint="The ref is a person card's, eg. guest:3 or user:5." {
	return postIdList(queryExecute("SELECT PostRef FROM BlogEvent WHERE BlogRef = :blogId AND OrganizerUrl = :url",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, url = { value = "person:" & arguments.ref, cfsqltype = "cf_sql_varchar" } }));
}

public array function getPostIdsForForm(required numeric webFormId) output="false" {
	return postIdList(queryExecute("SELECT PostRef FROM BlogEvent WHERE BlogRef = :blogId AND WebFormRef = :id",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, id = { value = arguments.webFormId, cfsqltype = "cf_sql_integer" } }));
}

private array function postIdList(required query rows) output="false" {
	var ids = [];
	cfloop(query="arguments.rows") {if (val(arguments.rows.PostRef)) {arrayAppend(ids, arguments.rows.PostRef);}}
	return ids;
}

public void function flushEventPosts(required array postIds) output="false" hint="Clears the cached pages of these event posts, and the Events page and Upcoming Events pod." {
	var postId = "";
	for (postId in arguments.postIds) {
		try {
			application.blog.flushGalaxieCache(type = "post", postId = postId);
		} catch (any cfcatch) {/* A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. */}
	}
	flushListings();
}

public void function flushListings() output="false" hint="Clears the cached Upcoming Events pod and Events page, so they show an event's changes at once." {
	try {
		application.blog.flushGalaxieCacheFiles(application.baseUrl & "/cache/events", ".cfm");
	} catch (any cfcatch) {}
}

public string function shortWhenText(required struct ev, string language="" hint="Empty is the page's.") output="false" hint="eg. 'Sat, Oct 17, 7:00 PM PDT' or 'Oct 17 - 18 (all day)'." {
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone);
	var about = arguments.ev;
	if (len(arguments.language)) {
		return inLanguage(arguments.language, function() { return shortWhenText(about); });
	}
	if (arguments.ev.allDay) {
		if (s.toLocalDate().equals(e.toLocalDate())) {
			return said("events.whenAllDay", { when: written(s, "EEE, MMM d") });
		}
		return said("events.whenAllDay", { when: written(s, "MMM d") & " - " & written(e, "MMM d") });
	}
	return written(s, "EEE, MMM d, h:mm a z");
}

private string function dateBlockHtml(required struct ev) output="false" {
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	// The placard carries the date for screen readers too, as the text beside it may give only the weekday and time.
	return '<div class="galaxieEventDate k-header" role="img" aria-label="' & encodeForHtmlAttribute(written(s, "EEEE, MMMM d, yyyy")) & '"><span class="galaxieEventMonth" aria-hidden="true">' & encodeForHtml(uCase(written(s, "MMM"))) & '</span><span class="galaxieEventDay" aria-hidden="true">' & encodeForHtml(s.format(formatter("d"))) & '</span></div>';
}

private string function statusNote(required struct ev) output="false" {
	if (arguments.ev.status eq "cancelled") {return said("events.cancelled");}
	if (arguments.ev.status eq "postponed") {return said("events.postponed");}
	return "";
}

public string function renderPodHtml(numeric limit="5") output="false" hint="The Upcoming Events pod: the next few events, and links to all events and the calendar feed. Empty when there are none." {
	var list = getPublicEvents("upcoming", arguments.limit);
	var item = {};
	var html = "";
	var note = "";
	if (not arrayLen(list)) {
		return "";
	}
	html = '<ul class="galaxieEventPodList">';
	for (item in list) {
		note = statusNote(item.ev);
		html = html & '<li class="galaxieEventPodItem">' & dateBlockHtml(item.ev) & '<div class="galaxieEventPodText"><a href="' & encodeForHtmlAttribute(item.url) & '">' & encodeForHtml(item.title) & '</a><br/><span class="galaxieEventPodWhen">' & encodeForHtml(placardWhenText(item.ev, true)) & '</span>' & (len(note) ? ' <strong>' & encodeForHtml(note) & '</strong>' : '') & '</div></li>';
	}
	html = html & '</ul><p class="galaxieEventPodLinks"><a href="' & encodeForHtmlAttribute(getEventsPageUrl()) & '">' & encodeForHtml(said("events.all")) & '</a></p>';
	return html;
}

public string function renderEventsPageHtml() output="false" hint="The Events page (/events): a month calendar of the event days, the upcoming events, the recent past ones, and subscribing to the calendar feed. The calendar and 'your time' are drawn in the browser." {
	var upcoming = getPublicEvents("upcoming");
	var past = getPublicEvents("past", 10);
	var html = createObject("java", "java.lang.StringBuilder").init();
	var item = {};
	var days = [];
	var feed = getFeedUrl();
	var webcal = reReplace(feed, "^https?://", "webcal://");
	// The blog page's thin dividers - topContent headings, a bottomContent foot (owner, 10-16) - without a post's box around the
	// page (owner, 10-17: the box made it look crowded). The lines come from .galaxieEventsPage in blogContentCss.cfm.
	html.append('<div class="galaxieEventsPage"><h1 class="topContent">' & encodeForHtml(said("events.title")) & '</h1>');
	local.feedHtml = '<p class="galaxieEventsFeed bottomContent">' & replace(replace(encodeForHtml(said("events.feed")), encodeForHtml("{subscribe}"), '<a href="' & encodeForHtmlAttribute(webcal) & '">' & encodeForHtml(said("events.subscribe")) & '</a>'), encodeForHtml("{google}"), '<a href="' & encodeForHtmlAttribute("https://calendar.google.com/calendar/render?cid=" & encodeForUrl(webcal)) & '" rel="noopener" target="_blank">' & encodeForHtml(said("events.googleCalendar")) & '</a>') & '</p>';
	// The month calendar: event days are highlighted; picking one jumps to its events.
	for (item in upcoming) {
		arrayAppend(days, zoned(item.ev.startUtc, item.ev.timeZone).toLocalDate().toString());
	}
	for (item in past) {
		arrayAppend(days, zoned(item.ev.startUtc, item.ev.timeZone).toLocalDate().toString());
	}
	html.append('<div id="galaxieEventsCalendar" class="galaxieEventsCalendar" data-days="' & encodeForHtmlAttribute(serializeJson(days)) & '"></div>');
	html.append('<h2 class="topContent galaxieEventsHeading">' & encodeForHtml(said("events.comingUp")) & '</h2>');
	// The events alternate k-content / k-alt so each one stands apart (owner, 10-16); each list starts on k-content.
	var itemIndex = 0;
	if (arrayLen(upcoming)) {
		for (item in upcoming) {itemIndex++;html.append(listItemHtml(item, itemIndex));}
	} else {
		html.append('<p>' & encodeForHtml(said("events.nonePlanned")) & '</p>');
	}
	if (arrayLen(past)) {
		html.append('<h2 class="topContent galaxieEventsHeading">' & encodeForHtml(said("events.past")) & '</h2>');
		itemIndex = 0;
		for (item in past) {itemIndex++;html.append(listItemHtml(item, itemIndex));}
	}
	html.append(local.feedHtml & '</div>');
	html.append(eventsPageScript());
	return html.toString();
}

private string function listItemHtml(required struct item, numeric position="1" hint="1-based place in its list: odd is k-content, even is k-alt.") output="false" hint="One event on the Events page." {
	var ev = arguments.item.ev;
	var place = "";
	var ways = [];
	var note = statusNote(ev);
	var html = "";
	for (place in ev.locations) {arrayAppend(ways, place.label);}
	html = '<div class="galaxieEventCard galaxieEventsItem ' & (arguments.position mod 2 ? 'k-content' : 'k-alt') & (arguments.item.isOver ? ' galaxieEventIsOver' : '') & '" data-day="' & zoned(ev.startUtc, ev.timeZone).toLocalDate().toString() & '" data-start-utc="' & encodeForHtmlAttribute(ev.startUtc) & '" data-end-utc="' & encodeForHtmlAttribute(ev.endUtc) & '" data-zone="' & encodeForHtmlAttribute(ev.timeZone) & '" data-all-day="' & (ev.allDay ? "true" : "false") & '">';
	html = html & dateBlockHtml(ev) & '<div class="galaxieEventBody">';
	html = html & '<h3 class="galaxieEventsItemTitle"><a href="' & encodeForHtmlAttribute(arguments.item.url) & '">' & encodeForHtml(arguments.item.title) & '</a></h3>';
	if (len(note)) {html = html & '<p class="galaxieEventStatus"><strong>' & encodeForHtml(note) & '</strong></p>';}
	html = html & '<p class="galaxieEventWhen">' & encodeForHtml(placardWhenText(ev)) & '<span class="galaxieEventYourTime"></span></p>';
	if (arrayLen(ways)) {html = html & '<p>' & encodeForHtml(arrayToList(ways, " " & said("events.or") & " ")) & '</p>';}
	if (ev.price gt 0) {
		html = html & '<p>' & encodeForHtml(said("events.perPerson", { price: application.payments.formatMoney(ev.price) })) & '</p>';
	} else if (len(ev.cost)) {
		html = html & '<p>' & encodeForHtml(ev.cost) & '</p>';
	}
	if (not arguments.item.isOver and ev.status neq "cancelled") {
		html = html & '<p><a class="k-button" href="' & encodeForHtmlAttribute(arguments.item.url) & '">' & encodeForHtml(said(ev.webFormId gt 0 ? "events.detailsSignUp" : "events.details")) & '</a></p>';
	}
	return html & '</div></div>';
}

private string function eventsPageScript() output="false" hint="The Events page's month calendar (Kendo Calendar, event days marked; picking one scrolls to its events) and each event's time in the visitor's own zone. The page is cached, so this runs in the browser." {
	// The script is put together line by line with chr(13) & chr(10), so it is written with the same CRLF line breaks as before on
	// Adobe ColdFusion too (Adobe drops the CR from a line break typed inside a script string).
	// A Kendo template (this Kendo version takes a string, not a function). The # signs in it are Kendo's, doubled here as ## in the
	// string. (The tag version had this note as a CFML comment inside the script, so the line it sat on is left as its tabs only.)
	local.crlf = chr(13) & chr(10);
	savecontent variable="local.script" {
		writeOutput('<script>' & local.crlf
			& '	$(function() {' & local.crlf
			& '		var box = $("##galaxieEventsCalendar");' & local.crlf
			& '		var days = [];' & local.crlf
			& '		try { days = JSON.parse(box.attr("data-days") || "[]"); } catch (e) {}' & local.crlf
			& '		function dayKey(d) { return kendo.toString(d, "yyyy-MM-dd"); }' & local.crlf
			& '		window.galaxieEventDays = days;' & local.crlf
			& '		if ($.fn.kendoCalendar && days.length) {' & local.crlf
			& '			box.kendoCalendar({' & local.crlf
			& '				value: null,' & local.crlf
			& '				' & local.crlf
			& '				month: {' & local.crlf
			& '					content: "##= $.inArray(kendo.toString(data.date, ''yyyy-MM-dd''), window.galaxieEventDays || []) >= 0 ? ''<span class=\"galaxieEventsDayMark\">'' + data.value + ''</span>'' : data.value ##"' & local.crlf
			& '				},' & local.crlf
			& '				change: function() {' & local.crlf
			& '					var hit = $(''.galaxieEventsItem[data-day="'' + dayKey(this.value()) + ''"]'').first();' & local.crlf
			& '					if (hit.length) {' & local.crlf
			& '						$("html, body").animate({ scrollTop: hit.offset().top - 80 }, 300);' & local.crlf
			& '						hit.addClass("galaxieEventsPicked");' & local.crlf
			& '						setTimeout(function() { hit.removeClass("galaxieEventsPicked"); }, 2000);' & local.crlf
			& '					}' & local.crlf
			& '				}' & local.crlf
			& '			});' & local.crlf
			& '		} else {' & local.crlf
			& '			box.remove();' & local.crlf
			& '		}' & local.crlf
			& '		var mine = "";' & local.crlf
			& '		try { mine = Intl.DateTimeFormat().resolvedOptions().timeZone; } catch (e) {}' & local.crlf
			& '		$(".galaxieEventsItem").each(function() {' & local.crlf
			& '			var c = $(this);' & local.crlf
			& '			if (c.attr("data-all-day") === "true" || !mine || mine === c.attr("data-zone")) { return; }' & local.crlf
			& '			try {' & local.crlf
			& '				var t = new Intl.DateTimeFormat(' & scriptLocale() & ', { weekday: "short", month: "short", day: "numeric", hour: "numeric", minute: "2-digit", timeZoneName: "short" }).format(new Date(c.attr("data-start-utc")));' & local.crlf
			& '				c.find(".galaxieEventYourTime").text(" " + ' & serializeJSON(said("events.yourTimeShort")) & '.replace("{time}", t));' & local.crlf
			& '			} catch (e) {}' & local.crlf
			& '		});' & local.crlf
			& '	});' & local.crlf
			& '	</script>');
	}
	return local.script;
}

public string function buildFeed() output="false" hint="The public calendar feed: this blog's events from the last 90 days on, as one iCalendar file that Google, Outlook and Apple Calendar subscribe to. Each event keeps its UID, so changes update the subscribed copy." {
	var CRLF = chr(13) & chr(10);
	var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Galaxie Blog//Events//EN", "CALSCALE:GREGORIAN", "METHOD:PUBLISH",
		"X-WR-CALNAME:" & icsText(application.blog.t("events.feedName", { blog: application.BlogDbObj.getBlogTitle() }, application.blog.getMainLanguage())),
		"REFRESH-INTERVAL;VALUE=DURATION:PT6H", "X-PUBLISHED-TTL:PT6H"];
	var item = {};
	var line = "";
	var result = "";
	var cutoff = createObject("java", "java.time.Instant").now().minusSeconds(javacast("long", 90 * 86400));
	var past = getPublicEvents("past");
	for (item in past) {
		if (createObject("java", "java.time.Instant").parse(item.ev.endUtc).isAfter(cutoff)) {
			for (line in veventLines(item.ev, item.title, item.url)) {arrayAppend(lines, line);}
		}
	}
	for (item in getPublicEvents('upcoming')) {
		for (line in veventLines(item.ev, item.title, item.url)) {arrayAppend(lines, line);}
	}
	arrayAppend(lines, "END:VCALENDAR");
	for (line in lines) {
		result = result & icsFold(line) & CRLF;
	}
	return result;
}

public string function renderEmailSummary(required numeric postId, required string title, required string postUrl) output="false" hint="The event at the top of the subscriber email for a post that is an event: when, where, cost, and links to sign up or add it to a calendar. Empty for other posts. Plain markup that mail programs show well." {
	var ev = {};
	var place = "";
	var ways = [];
	var html = "";
	try {
		ev = getEvent(arguments.postId);
	} catch (any cfcatch) {return "";}
	if (structIsEmpty(ev)) {
		return "";
	}
	for (place in ev.locations) {arrayAppend(ways, place.kind eq "inPerson" and len(place.venueName) ? place.venueName : place.label);}
	html = '<table cellpadding="8" cellspacing="0" border="0" width="100%" style="border: 1px solid ##dddddd; margin-bottom: 16px;"><tr><td>';
	if (ev.status eq "cancelled") {
		html = html & '<p><b>' & encodeForHtml(said("events.isCancelled")) & '</b></p>';
	} else if (ev.status eq "postponed") {
		html = html & '<p><b>' & encodeForHtml(said("events.isPostponed")) & '</b> ' & encodeForHtml(said("events.newDetails")) & '</p>';
	}
	html = html & '<p><b>' & encodeForHtml(whenText(ev)) & '</b>';
	if (arrayLen(ways)) {html = html & '<br/>' & encodeForHtml(arrayToList(ways, " " & said("events.or") & " "));}
	if (ev.price gt 0) {
		html = html & '<br/>' & encodeForHtml(said("events.perPerson", { price: application.payments.formatMoney(ev.price) }));
	} else if (len(ev.cost)) {
		html = html & '<br/>' & encodeForHtml(ev.cost);
	}
	html = html & '</p>';
	if (ev.status neq "cancelled") {
		html = html & '<p>' & (ev.webFormId gt 0 ? '<a href="' & encodeForHtmlAttribute(arguments.postUrl) & '">' & encodeForHtml(said("events.signUpOnSite")) & '</a> &middot; ' : '') & '<a href="' & encodeForHtmlAttribute(googleCalendarUrl(ev, arguments.title, arguments.postUrl)) & '">' & encodeForHtml(said("events.googleCalendar")) & '</a> &middot; <a href="' & encodeForHtmlAttribute(application.blogHostUrl & "/api/eventIcs.cfm?postId=" & arguments.postId) & '">' & encodeForHtml(said("events.downloadOutlook")) & '</a></p>';
	}
	return html & '</td></tr></table>';
}

private array function veventLines(required struct ev, required string title, required string postUrl) output="false" hint="One event's VEVENT lines, for a single .ics file or the feed." {
	var lines = ["BEGIN:VEVENT"];
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone);
	arrayAppend(lines, "UID:event-" & arguments.ev.eventId & "-" & application.BlogDbObj.getBlogId() & "@" & reReplace(application.blogHostUrl, "^https?://([^/:]+).*$", "\1"));
	arrayAppend(lines, "SEQUENCE:" & int(dateDiff("s", createDateTime(2020, 1, 1, 0, 0, 0), now())));
	arrayAppend(lines, "DTSTAMP:" & utcStamp(createObject("java", "java.time.Instant").now().toString()));
	if (arguments.ev.allDay) {
		arrayAppend(lines, "DTSTART;VALUE=DATE:" & s.format(formatter("yyyyMMdd")));
		arrayAppend(lines, "DTEND;VALUE=DATE:" & e.plusDays(1).format(formatter("yyyyMMdd")));
	} else {
		arrayAppend(lines, "DTSTART:" & utcStamp(arguments.ev.startUtc));
		arrayAppend(lines, "DTEND:" & utcStamp(arguments.ev.endUtc));
	}
	arrayAppend(lines, "SUMMARY:" & icsText(arguments.title));
	if (len(locationText(arguments.ev))) {arrayAppend(lines, "LOCATION:" & icsText(locationText(arguments.ev)));}
	arrayAppend(lines, "DESCRIPTION:" & icsText(arguments.postUrl));
	arrayAppend(lines, "URL:" & arguments.postUrl);
	arrayAppend(lines, "STATUS:" & (arguments.ev.status eq "cancelled" ? "CANCELLED" : (arguments.ev.status eq "postponed" ? "TENTATIVE" : "CONFIRMED")));
	arrayAppend(lines, "END:VEVENT");
	return lines;
}

// ********************************************************************************************************************
	// The event card, calendar links and Google's event data (2026-10-15)
// *********************************************************************************************************************

public string function renderCard(required numeric postId, required string title, required string postUrl, string heroKind="" hint="What the post's hero is (Renderer.cfc renderEnclosure, request.galaxieHeroKind). With a hero, a small script moves the card from above it to just below it.", boolean preview="false" hint="The post editor's preview (ProxyController getEventCardPreview): the sign-up form can't load there, so a note says where it will be.") output="false" hint="The event card on the post (2026-10-16 layout, after Meetup's, owner's pick): a rounded card under the post's hero, one row per detail with an icon - status, when (with the visitor's own time and the calendar buttons), each way to attend, the host, the price with Sign up - then the sign-up form. Plus schema.org Event JSON-LD. The page is cached, so 'has it ended' and the visitor's own time are worked out in the browser (cardScript). Every value is encoded here." {
	var ev = {};
	var html = createObject("java", "java.lang.StringBuilder").init();
	var place = "";
	var placeIcon = "";
	var rsvpForm = {};
	var priceText = "";
	var hasRsvp = false;
	var organizerHtml = "";
	var organizerCard = {};
	// Every post page calls this, so it must never break one: before the updater has made the BlogEvent table there is simply no card.
	try {
		ev = getEvent(arguments.postId);
	} catch (any cfcatch) {return "";}
	if (structIsEmpty(ev)) {
		return "";
	}
	if (ev.webFormId gt 0 and ev.status neq "cancelled") {
		rsvpForm = application.webForms.getForm(webFormId = ev.webFormId);
		hasRsvp = not structIsEmpty(rsvpForm) and rsvpForm.active;
	}

	html.append('<div id="galaxieEventCard" class="galaxieEventCard galaxieEventInfo k-content" data-postid="' & arguments.postId & '"' & eventDataAttributes(ev) & ' data-status="' & ev.status & '"' & ((not len(arguments.heroKind) or arguments.heroKind eq "none") ? '' : ' data-after-hero="true"') & '>');
	// Status
	if (ev.status eq "cancelled") {
		html.append(rowHtml("fa-solid fa-circle-exclamation", '<p class="galaxieEventRowTitle">' & encodeForHtml(said("events.isCancelled")) & '</p>', "galaxieEventStatus"));
	} else if (ev.status eq "postponed") {
		html.append(rowHtml("fa-solid fa-circle-exclamation", '<p class="galaxieEventRowTitle">' & encodeForHtml(said("events.isPostponed")) & '</p><p class="galaxieEventRowNote">' & encodeForHtml(said("events.newDetails")) & '</p>', "galaxieEventStatus"));
	}
	html.append('<div class="galaxieEventRow galaxieEventEnded" hidden><i class="fa-regular fa-calendar-xmark" aria-hidden="true"></i><div class="galaxieEventRowBody"><p class="galaxieEventRowTitle">' & encodeForHtml(said("events.hasEnded")) & '</p></div></div>');
	// When, with the visitor's own time and the calendar buttons
	local.whenBody = '<p class="galaxieEventRowTitle galaxieEventWhen">' & encodeForHtml(infoWhenText(ev)) & '</p><p class="galaxieEventRowNote galaxieEventYourTime"></p>';
	if (ev.status neq "cancelled") {
		local.whenBody = local.whenBody & '<p class="galaxieEventButtons"><a class="k-button galaxieEventCalendarButton" href="' & encodeForHtmlAttribute(googleCalendarUrl(ev, arguments.title, arguments.postUrl)) & '" rel="noopener" target="_blank">' & encodeForHtml(said("events.googleCalendar")) & '</a> <a class="k-button galaxieEventCalendarButton" href="' & encodeForHtmlAttribute(application.baseUrl & "/api/eventIcs.cfm?postId=" & arguments.postId) & '">' & encodeForHtml(said("events.downloadIcs")) & '</a></p>';
	}
	html.append(rowHtml("fa-regular fa-calendar", local.whenBody));
	// Each way to attend
	for (place in ev.locations) {
		placeIcon = place.kind eq "online" ? "fa-solid fa-video" : (place.kind eq "phone" ? "fa-solid fa-phone" : "fa-solid fa-location-dot");
		html.append(rowHtml(placeIcon, locationHtml(place), "galaxieEventPlace"));
	}
	if (arrayLen(ev.locations) gt 1) {
		html.append('<p class="galaxieEventChoice">' & encodeForHtml(said("events.choice")) & '</p>');
	}
	// The host
	if (left(ev.organizerUrl, 7) eq "person:") {
		// One of the People cards (2026-10-16): the name opens the author card (picture, biography, links and a contact form).
		// Without JavaScript the link goes to their posts, or their website.
		organizerCard = getPeople().getCard(mid(ev.organizerUrl, 8, 50));
		if (not structIsEmpty(organizerCard)) {
			organizerHtml = '<a href="' & encodeForHtmlAttribute(len(organizerCard.postsUrl) ? organizerCard.postsUrl : (len(organizerCard.website) ? organizerCard.website : "##")) & '" class="galaxiePersonLink" data-person="' & encodeForHtmlAttribute(organizerCard.ref) & '">' & encodeForHtml(organizerCard.name) & '</a>';
		}
	} else if (len(ev.organizerName)) {
		organizerHtml = len(ev.organizerUrl) ? '<a href="' & encodeForHtmlAttribute(ev.organizerUrl) & '" rel="noopener">' & encodeForHtml(ev.organizerName) & '</a>' : encodeForHtml(ev.organizerName);
	}
	if (len(organizerHtml)) {
		html.append(rowHtml("fa-solid fa-user", '<p class="galaxieEventRowTitle galaxieEventOrganizer">' & replace(encodeForHtml(said("events.hostedBy")), encodeForHtml("{name}"), organizerHtml) & '</p>'));
	}
	// The price and Sign up (or the outside tickets page). A price paid online wins over the Cost text, which is for events that aren't paid here.
	if (ev.price gt 0) {
		priceText = said("events.perPerson", { price: application.payments.formatMoney(ev.price) });
	} else if (len(ev.cost)) {
		priceText = ev.cost;
	} else if (hasRsvp and not len(ev.ticketUrl)) {
		// Sign-ups here, nothing to pay (owner, 10-16): say so, rather than a row with only a button.
		priceText = said("events.free");
	}
	if (len(priceText) or hasRsvp or (len(ev.ticketUrl) and ev.status neq "cancelled")) {
		local.priceBody = len(priceText) ? '<p class="galaxieEventRowTitle galaxieEventCost">' & encodeForHtml(priceText) & '</p>' : '';
		if (ev.status neq "cancelled" and (hasRsvp or len(ev.ticketUrl))) {
			local.priceBody = local.priceBody & '<p class="galaxieEventButtons galaxieEventSignupButtons">';
			if (hasRsvp) {local.priceBody = local.priceBody & '<a class="k-button k-primary" href="##galaxieEventRsvp">' & encodeForHtml(said("events.signUp")) & '</a> ';}
			if (len(ev.ticketUrl)) {local.priceBody = local.priceBody & '<a class="k-button' & (hasRsvp ? '' : ' k-primary') & '" href="' & encodeForHtmlAttribute(ev.ticketUrl) & '" rel="noopener" target="_blank">' & encodeForHtml(said("events.tickets")) & '</a>';}
			local.priceBody = local.priceBody & '</p>';
		}
		html.append(rowHtml("fa-solid fa-ticket", local.priceBody));
	}
	// The RSVP: webForms.js loads the form (with the places left, worked out fresh, as the page is cached) or says why sign-ups are closed.
	if (hasRsvp) {
		// The form's own title, unless it would only repeat the Sign up button (the blog's own sign-up form is called "Sign up").
		local.rsvpHeading = (not len(trim(rsvpForm.title)) or listFindNoCase("Sign up,Signup,Sign-up", trim(rsvpForm.title))) ? said("events.yourDetails") : rsvpForm.title;
		html.append('<div id="galaxieEventRsvp" class="galaxieEventRsvp"><h4 class="galaxieEventRsvpHeading">' & encodeForHtml(local.rsvpHeading) & '</h4>' & (arguments.preview ? '<p class="k-form-hint">' & encodeForHtml(said("events.formHere")) & '</p>' : '') & '<div class="galaxieWebForm" data-webform="' & encodeForHtmlAttribute(rsvpForm.alias) & '" data-event-post="' & arguments.postId & '"></div></div>');
	}
	html.append('</div>');
	// With a hero, the card goes just below it (the card is written before the post, the hero is the post's first element).
	html.append('<script>(function(){var card=document.getElementById("galaxieEventCard");if(!card||!card.getAttribute("data-after-hero")){return;}var hero=card.nextElementSibling;while(hero&&/^(SCRIPT|STYLE|LINK|BR)$/.test(hero.tagName)){hero=hero.nextElementSibling;}function move(){if(hero&&hero.parentNode){hero.parentNode.insertBefore(card,hero.nextSibling);}}if(hero){move();}else{document.addEventListener("DOMContentLoaded",function(){hero=card.nextElementSibling;while(hero&&/^(SCRIPT|STYLE|LINK|BR)$/.test(hero.tagName)){hero=hero.nextElementSibling;}move();});}})();</script>');
	html.append(cardScript());
	html.append('<script type="application/ld+json">' & replace(serializeJson(jsonLd(ev, arguments.title, arguments.postUrl)), "</", "<\/", "all") & '</script>');
	return html.toString();
}

private string function rowHtml(required string icon, required string body, string rowClass="") output="false" hint="One row of the event card: an icon, then its text." {
	return '<div class="galaxieEventRow' & (len(arguments.rowClass) ? ' ' & arguments.rowClass : '') & '"><i class="' & arguments.icon & '" aria-hidden="true"></i><div class="galaxieEventRowBody">' & arguments.body & '</div></div>';
}

public string function infoWhenText(required struct ev) output="false" hint="The when line of the event card: eg. 'Saturday, Oct 17 · 7:00 PM to 9:00 PM PDT', 'Saturday, Oct 17 · All day', or 'Saturday, Oct 17, 7:00 PM to Sunday, Oct 18, 9:00 AM PDT'. The year is added when it isn't this year." {
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone);
	var day = s.getYear() eq year(now()) ? "EEEE, MMM d" : "EEEE, MMM d, yyyy";
	var endDay = e.getYear() eq year(now()) ? "EEEE, MMM d" : "EEEE, MMM d, yyyy";
	var sameDay = s.toLocalDate().equals(e.toLocalDate());
	if (arguments.ev.allDay) {
		if (sameDay) {return written(s, day) & " " & chr(183) & " " & said("events.allDay");}
		return said("events.fromTo", { from: written(s, day), to: written(e, endDay) }) & " " & chr(183) & " " & said("events.allDay");
	}
	if (sameDay) {
		if (s.equals(e)) {return written(s, day) & " " & chr(183) & " " & written(s, "h:mm a z");}
		return written(s, day) & " " & chr(183) & " " & said("events.fromTo", { from: written(s, "h:mm a"), to: written(e, "h:mm a z") });
	}
	return said("events.fromTo", { from: written(s, day & ", h:mm a"), to: written(e, endDay & ", h:mm a z") });
}

public string function placardWhenText(required struct ev, boolean short="false" hint="Short day names (Sat), for small places.") output="false" hint="The when text beside a date placard (2026-10-16, owner: the placard already shows the month and day, so the text gives the weekday and time, as other event sites do): eg. 'Saturday, 7:00 PM - 9:00 PM PDT', 'Saturday, all day', 'All day, through Sunday, November 15'. An event in another year than this one gets the full date (the placard has no year)." {
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone);
	var sameDay = s.toLocalDate().equals(e.toLocalDate());
	var day = arguments.short ? "EEE" : "EEEE";
	var date = arguments.short ? "EEE, MMM d" : "EEEE, MMMM d";
	if (s.getYear() neq year(now())) {
		return arguments.short ? shortWhenText(arguments.ev) : whenText(arguments.ev);
	}
	if (arguments.ev.allDay) {
		if (sameDay) {
			return said("events.dayAllDay", { day: written(s, day) });
		}
		return said("events.allDayThrough", { day: written(e, date) });
	}
	if (sameDay) {
		if (s.equals(e)) {
			return written(s, day & ", h:mm a z");
		}
		return written(s, day & ", h:mm a") & " - " & written(e, "h:mm a z");
	}
	return written(s, day & ", h:mm a") & " - " & written(e, date & ", h:mm a z");
}

public string function whenText(required struct ev, string language="" hint="Empty is the page's.") output="false" hint="eg. 'Saturday, October 17, 2026, 7:00 PM - 9:00 PM PDT', or 'Saturday, October 17 - Sunday, October 18, 2026 (all day)'." {
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone);
	var sameDay = s.toLocalDate().equals(e.toLocalDate());
	var about = arguments.ev;
	if (len(arguments.language)) {
		return inLanguage(arguments.language, function() { return whenText(about); });
	}
	if (arguments.ev.allDay) {
		if (sameDay) {
			return said("events.whenAllDay", { when: written(s, "EEEE, MMMM d, yyyy") });
		}
		return said("events.whenAllDay", { when: written(s, "EEEE, MMMM d") & " - " & written(e, "EEEE, MMMM d, yyyy") });
	}
	if (sameDay) {
		return written(s, "EEEE, MMMM d, yyyy, h:mm a") & " - " & written(e, "h:mm a z");
	}
	return written(s, "EEEE, MMMM d, h:mm a") & " - " & written(e, "EEEE, MMMM d, yyyy, h:mm a z");
}

public string function googleCalendarUrl(required struct ev, required string title, required string postUrl) output="false" hint="A link that opens Google Calendar's new event page with this event filled in." {
	var dates = "";
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	var e = zoned(arguments.ev.endUtc, arguments.ev.timeZone);
	if (arguments.ev.allDay) {
		// All day: dates only, and the end is the day after the last day.
		dates = s.format(formatter("yyyyMMdd")) & "/" & e.plusDays(1).format(formatter("yyyyMMdd"));
	} else {
		dates = utcStamp(arguments.ev.startUtc) & "/" & utcStamp(arguments.ev.endUtc);
	}
	return "https://calendar.google.com/calendar/render?action=TEMPLATE&text=" & encodeForUrl(arguments.title)
		& "&dates=" & dates & "&ctz=" & encodeForUrl(arguments.ev.timeZone)
		& "&details=" & encodeForUrl(arguments.postUrl)
		& "&location=" & encodeForUrl(locationText(arguments.ev));
}

public string function buildIcs(required struct ev, required string title, required string postUrl) output="false" hint="The event as a calendar file (.ics). The UID stays the same, so adding it again updates the entry instead of making a second one; SEQUENCE grows each time." {
	var CRLF = chr(13) & chr(10);
	var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Galaxie Blog//Events//EN", "CALSCALE:GREGORIAN", "METHOD:PUBLISH"];
	var line = "";
	var result = "";
	for (line in veventLines(arguments.ev, arguments.title, arguments.postUrl)) {arrayAppend(lines, line);}
	arrayAppend(lines, "END:VCALENDAR");
	for (line in lines) {
		result = result & icsFold(line) & CRLF;
	}
	return result;
}

public struct function jsonLd(required struct ev, required string title, required string postUrl) output="false" hint="schema.org Event data, so search engines can show the post as an event." {
	var data = { "@context": "https://schema.org", "@type": "Event", "name": arguments.title, "url": arguments.postUrl };
	var places = [];
	var place = "";
	var hasPhysical = false;
	var hasOnline = false;
	var isoFormat = arguments.ev.allDay ? "yyyy-MM-dd" : "yyyy-MM-dd'T'HH:mmXXX";
	data[ "startDate" ] = zoned(arguments.ev.startUtc, arguments.ev.timeZone).format(formatter(isoFormat));
	data[ "endDate" ] = zoned(arguments.ev.endUtc, arguments.ev.timeZone).format(formatter(isoFormat));
	data[ "eventStatus" ] = arguments.ev.status eq "cancelled" ? "https://schema.org/EventCancelled" : (arguments.ev.status eq "postponed" ? "https://schema.org/EventPostponed" : "https://schema.org/EventScheduled");
	for (place in arguments.ev.locations) {
		if (place.kind eq "online") {
			hasOnline = true;
			arrayAppend(places, { "@type": "VirtualLocation", "url": place.onlineLinkMode eq "fixed" and len(place.onlineUrl) ? place.onlineUrl : arguments.postUrl });
		} else if (place.kind eq "inPerson") {
			hasPhysical = true;
			arrayAppend(places, { "@type": "Place", "name": len(place.venueName) ? place.venueName : place.label, "address": reReplace(place.address, "\s*\n\s*", ", ", "all") });
		}
	}
	data[ "eventAttendanceMode" ] = hasPhysical and hasOnline ? "https://schema.org/MixedEventAttendanceMode" : (hasOnline ? "https://schema.org/OnlineEventAttendanceMode" : "https://schema.org/OfflineEventAttendanceMode");
	if (arrayLen(places) eq 1) {
		data[ "location" ] = places[1];
	} else if (arrayLen(places)) {
		data[ "location" ] = places;
	}
	if (left(arguments.ev.organizerUrl, 7) eq "person:") {
		local.organizerCard = getPeople().getCard(mid(arguments.ev.organizerUrl, 8, 50));
		if (not structIsEmpty(local.organizerCard)) {
			data[ "organizer" ] = { "@type": "Person", "name": local.organizerCard.name };
			if (len(local.organizerCard.postsUrl)) {data.organizer[ "url" ] = local.organizerCard.postsUrl;} else if (len(local.organizerCard.website)) {data.organizer[ "url" ] = local.organizerCard.website;}
		}
	} else if (len(arguments.ev.organizerName)) {
		data[ "organizer" ] = { "@type": "Organization", "name": arguments.ev.organizerName };
		if (len(arguments.ev.organizerUrl)) {data.organizer[ "url" ] = arguments.ev.organizerUrl;}
	}
	if (len(arguments.ev.ticketUrl)) {
		data[ "offers" ] = { "@type": "Offer", "url": arguments.ev.ticketUrl };
	} else if (arguments.ev.price gt 0) {
		data[ "offers" ] = { "@type": "Offer", "url": arguments.postUrl, "price": numberFormat(arguments.ev.price, "0.00"), "priceCurrency": application.payments.getCurrency() };
	}
	return data;
}

private string function locationHtml(required struct place) output="false" hint="One way to attend, for the event card. Every value is encoded here." {
	var l = arguments.place;
	var html = "";
	var mapUrl = application.locations.getMapUrl(l);
	switch (l.kind) {
		case "online":
			if (l.onlineLinkMode eq "fixed" and len(l.onlineUrl)) {
				html = '<p>' & replace(encodeForHtml(said("location.online")), encodeForHtml("{link}"), '<a href="' & encodeForHtmlAttribute(l.onlineUrl) & '" rel="noopener" target="_blank">' & encodeForHtml(said("events.joinOnline")) & '</a>') & '</p>';
			} else {
				html = "<p>" & encodeForHtml(said("events.onlineBefore")) & "</p>";
			}
		break;
		case "phone":
			if (l.phoneDirection eq "youCall" and len(l.phoneNumber)) {
				html = '<p>' & replace(encodeForHtml(said("events.byPhoneNumber")), encodeForHtml("{phone}"), '<a href="tel:' & encodeForHtmlAttribute(reReplace(l.phoneNumber, "[^0-9+]", "", "all")) & '">' & encodeForHtml(l.phoneNumber) & '</a>') & '</p>';
			} else {
				html = "<p>" & encodeForHtml(said("events.byPhone")) & "</p>";
			}
		break;
		default:
			html = "<p>" & (len(l.venueName) ? encodeForHtml(l.venueName) & "<br>" : "") & replace(encodeForHtml(reReplace(l.address, "\r", "", "all")), "&##xa;", "<br>", "all") & (len(mapUrl) ? ' <a href="' & encodeForHtmlAttribute(mapUrl) & '" rel="noopener" target="_blank">' & encodeForHtml(said("location.maps")) & '</a>' : "") & "</p>";
			// Lucee's encodeForHtml leaves newlines as they are.
			html = replace(html, chr(10), "<br>", "all");
	}
	if (len(l.instructions)) {
		html = html & '<p class="galaxieEventInstructions">' & replace(replace(encodeForHtml(reReplace(l.instructions, "\r", "", "all")), "&##xa;", "<br>", "all"), chr(10), "<br>", "all") & "</p>";
	}
	return html;
}

private string function locationText(required struct ev) output="false" hint="Where, as plain text for a calendar entry." {
	var parts = [];
	var place = "";
	for (place in arguments.ev.locations) {
		if (place.kind eq "inPerson") {
			arrayAppend(parts, trim((len(place.venueName) ? place.venueName & ", " : "") & reReplace(place.address, "\s*\n\s*", ", ", "all")));
		} else if (place.kind eq "online") {
			arrayAppend(parts, place.onlineLinkMode eq "fixed" and len(place.onlineUrl) ? place.onlineUrl : said("events.online"));
		} else {
			arrayAppend(parts, said("events.byPhoneWord") & (place.phoneDirection eq "youCall" and len(place.phoneNumber) ? " " & place.phoneNumber : ""));
		}
	}
	return arrayToList(parts, " / ");
}

// ********************************************************************************************************************
	// Post cards (2026-10-16): an event post's card in the card listings (renderKendoCardGrid.cfm, popularPosts.cfm and the
	// curated homepage's cardGridSection.cfm) shows the event under its title (when, where, price and sign-up), and, when the
	// post has no picture of its own, a date tile in place of the no-image fallback: a small calendar page on the post's
	// generated art (owner's pick of two designs, 10-16). 'Ended' and the visitor's own time are worked out in the browser by
	// cardScript, since the listings are cached.
// *********************************************************************************************************************

public struct function getCardEvents(required array postIds) output="false" hint="The events on a page of post cards, in one query: { postId: event (getEvent) }, only for the posts that have one." {
	var events = {};
	var ids = [];
	var id = "";
	var rows = "";
	var ev = {};
	for (id in arguments.postIds) {
		if (isNumeric(id) and id gt 0) {arrayAppend(ids, int(id));}
	}
	// Off switch (2026-10-27, blog.cfc isOff): the cards show as before events.
	if (not arrayLen(ids) or application.blog.isOff("cardEvents")) {
		return events;
	}
	try {
		rows = queryExecute("SELECT PostRef FROM BlogEvent WHERE BlogRef = :blogId AND PostRef IN (:postIds)", {
			blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
			postIds = { value = arrayToList(ids), cfsqltype = "cf_sql_integer", list = true }
		});
		cfloop(query="rows") {
			ev = getEvent(rows.PostRef);
			if (not structIsEmpty(ev) and len(ev.startUtc) and len(ev.endUtc) and len(ev.timeZone)) {
				events[rows.PostRef] = ev;
			}
		}
	} catch (any cfcatch) {
		// A blog without the events table yet (before the 4.9 update) shows its cards as before.
	}
	return events;
}

public string function renderDateTileHtml(required struct ev, boolean large="false" hint="The large tile at the top of the event's own page, when it has no picture (2026-10-17): the hero's shape, a bigger calendar page.") output="false" hint="The date tile that takes the place of the no-image picture on an event post's card: a calendar page (month, day, and the day and time) on the post's generated art (design A). Same box as the card pictures (3:2, at most 210px tall)." {
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	var note = statusNote(arguments.ev);
	var artUrl = "";
	var timeLine = "";
	var tileClass = arguments.large ? "galaxieEventTile galaxieEventTileLarge" : "galaxieEventTile";
	// Behind the calendar page: always the post's own generated art (owner, 10-16: design A, whatever the no-picture choice
	// in Blog Options is - it briefly followed that choice, which put the page on a plain header color). The theme's header
	// colour only if the art can't be made.
	try {
		if (not structKeyExists(variables, "imageObj")) {
			variables.imageObj = createObject("component", application.imageComponentPath);
		}
		artUrl = variables.imageObj.generateHeroArt(arguments.ev.postId);
	} catch (any cfcatch) {}
	if (not len(artUrl)) {tileClass = tileClass & " k-header";}
	return '<div class="' & tileClass & '"' & eventDataAttributes(arguments.ev) & (len(artUrl) ? ' style="--galaxie-tile-art: url(''' & encodeForHtmlAttribute(artUrl) & ''');"' : '') & ' role="img" aria-label="' & encodeForHtmlAttribute(shortWhenText(arguments.ev)) & '">'
		& sheetHtml(arguments.ev) & '</div>' & cardScript();
}

public string function renderSheetOverlayHtml(required struct ev) output="false" hint="The same calendar page, centred over a card's own picture or gradient (2026-10-16, owner: on the cards, the calendar sits in the middle of the event's picture; the post's own page keeps the picture and the event card apart). The card template wraps its picture in a galaxieEventOnPicture box and puts this inside it. Also over a video, map or carousel (owner, 10-16, to try): clicks go through it to their controls." {
	return '<div class="galaxieEventSheetOverlay"' & eventDataAttributes(arguments.ev) & ' role="img" aria-label="' & encodeForHtmlAttribute(shortWhenText(arguments.ev)) & '">' & sheetHtml(arguments.ev) & '</div>' & cardScript();
}

private string function sheetHtml(required struct ev) output="false" hint="The calendar page itself: the month bar, the day, and the weekday and time (or Postponed / Cancelled); Ended once it is over." {
	var s = zoned(arguments.ev.startUtc, arguments.ev.timeZone);
	var note = statusNote(arguments.ev);
	var timeLine = "";
	if (len(note)) {
		timeLine = encodeForHtml(note);
	} else if (arguments.ev.allDay) {
		timeLine = written(s, "EEE") & " &middot; " & encodeForHtml(said("events.allDay"));
	} else {
		timeLine = written(s, "EEE h:mm a");
	}
	return '<div class="galaxieEventSheet" aria-hidden="true"><span class="galaxieEventSheetMonth">' & encodeForHtml(written(s, "MMM")) & '</span>'
		& '<span class="galaxieEventSheetDay">' & encodeForHtml(s.format(formatter("d"))) & '</span>'
		& '<span class="galaxieEventSheetTime">' & timeLine & '</span><span class="galaxieEventEnded" hidden>' & encodeForHtml(said("events.ended")) & '</span></div>';
}

public string function renderCardStripHtml(required struct ev, boolean compact="false" hint="Only the when line and a Postponed or Cancelled note, for the small Popular and Related cards.", boolean hasTile="false" hint="The card shows the date tile, so the when line gives the weekday and time, not the date again.") output="false" hint="The event under a post card's title: when (and the visitor's own time), a Postponed or Cancelled note, where, and the price and sign-up. Once the event is over it says Ended and drops the sign-up." {
	var note = statusNote(ev);
	var ways = [];
	var place = "";
	var priceText = "";
	var html = '<div class="galaxieEventStrip"' & eventDataAttributes(ev) & '>';
	for (place in ev.locations) {arrayAppend(ways, place.label);}
	html = html & '<p><i class="fa-regular fa-calendar" aria-hidden="true"></i><strong class="galaxieEventEnded" hidden>' & encodeForHtml(said("events.endedLabel")) & '</strong> ' & encodeForHtml(arguments.hasTile ? placardWhenText(ev, true) : shortWhenText(ev)) & '<span class="galaxieEventYourTime"></span></p>';
	if (len(note)) {
		html = html & '<p><i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i><strong>' & encodeForHtml(note) & '</strong></p>';
	}
	if (arguments.compact) {
		return html & '</div>' & cardScript();
	}
	if (arrayLen(ways)) {
		html = html & '<p><i class="fa-solid fa-location-dot" aria-hidden="true"></i>' & encodeForHtml(arrayToList(ways, " " & said("events.or") & " ")) & '</p>';
	}
	if (ev.price gt 0) {
		priceText = said("events.perPerson", { price: application.payments.formatMoney(ev.price) });
	} else if (len(ev.cost)) {
		priceText = ev.cost;
	}
	if (ev.status neq "cancelled" and (len(priceText) or ev.webFormId gt 0)) {
		html = html & '<p class="galaxieEventStripSignup"><i class="fa-solid fa-ticket" aria-hidden="true"></i>' & encodeForHtml(priceText) & (len(priceText) and ev.webFormId gt 0 ? ' &middot; ' : '') & (ev.webFormId gt 0 ? encodeForHtml(said("events.signUp")) : '') & '</p>';
	}
	return html & '</div>' & cardScript();
}

private string function eventDataAttributes(required struct ev) output="false" hint="The data- attributes cardScript reads." {
	return ' data-start-utc="' & encodeForHtmlAttribute(arguments.ev.startUtc) & '" data-end-utc="' & encodeForHtmlAttribute(arguments.ev.endUtc) & '" data-zone="' & encodeForHtmlAttribute(arguments.ev.timeZone) & '" data-all-day="' & (arguments.ev.allDay ? "true" : "false") & '"';
}

// An event's own settings (2026-10-16), in BlogEventSetting: a raw-SQL name/value table made on first use, so a setting
	// can be added without an ORM or database update.
public numeric function getSignupFormId() output="false" hint="The blog's own event sign-up form (2026-10-16, owner: a generic sign-up form the admin can edit): made the first time from the 'Event sign-up' starter (Name, Email address, Notes), then kept - its id is a blog-wide setting (post 0 in BlogEventSetting). Made again if it was deleted. Returns 0 when it can't be made." {
	var formId = val(getSetting(0, "signupFormId", "0"));
	var starter = {};
	var result = {};
	if (formId gt 0 and not structIsEmpty(application.webForms.getForm(webFormId = formId))) {
		return formId;
	}
	for (starter in application.webForms.getStarterTemplates()) {
		if (starter.key eq "eventSignup") {
			starter["webFormId"] = 0;
			starter["active"] = true;
			result = application.webForms.saveForm(starter);
			if (result.success) {
				setSetting(0, "signupFormId", result.webFormId);
				return result.webFormId;
			}
		}
	}
	return 0;
}

public void function deleteSetting(required numeric postId, required string name) output="false" hint="Removes one of an event's (or page's) own settings (BlogEventSetting)." {
	ensureSettingTable();
	queryExecute("DELETE FROM BlogEventSetting WHERE BlogRef = :blogId AND PostRef = :postId AND SettingName = :name", {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
		name = { value = arguments.name, cfsqltype = "cf_sql_varchar" }
	});
}

public void function syncMemberGroups(required string email) output="false" hint="The member groups this person's sign-ups give (MemberGroups.cfc syncBookingGroups, step 7)." {
	if (structKeyExists(application, "memberGroups")) {
		try {application.memberGroups.syncBookingGroups(arguments.email);} catch (any cfcatch) {}
	}
}

public void function syncEventMemberGroups(required numeric eventId) output="false" hint="Everyone signed up for an event, after its member group changed or it was taken off its post (step 7)." {
	var rows = "";
	if (not structKeyExists(application, "memberGroups")) {return;}
	try {
		rows = queryExecute("SELECT DISTINCT Email FROM WebFormSubmission WHERE EventRef = :eventId", { eventId = { value = arguments.eventId, cfsqltype = "cf_sql_integer" } });
		application.memberGroups.syncEmails(listToArray(valueList(rows.Email, chr(9)), chr(9)));
	} catch (any cfcatch) {}
}

/**
 * @default.type string
 */
public string function getSetting(required numeric postId, required string name, default="") output="false" hint="One of an event's own settings (BlogEventSetting), or the default." {
	var found = "";
	try {
		ensureSettingTable();
		found = queryExecute("SELECT SettingValue FROM BlogEventSetting WHERE BlogRef = :blogId AND PostRef = :postId AND SettingName = :name", {
			blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
			postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
			name = { value = arguments.name, cfsqltype = "cf_sql_varchar" }
		});
		if (found.recordCount) {return found.SettingValue;}
	} catch (any cfcatch) {}
	return arguments.default;
}

public void function setSetting(required numeric postId, required string name, required string value) output="false" hint="Saves one of an event's own settings (BlogEventSetting)." {
	var params = {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
		name = { value = arguments.name, cfsqltype = "cf_sql_varchar" },
		value = { value = left(arguments.value, 500), cfsqltype = "cf_sql_varchar" }
	};
	ensureSettingTable();
	transaction {
		queryExecute("DELETE FROM BlogEventSetting WHERE BlogRef = :blogId AND PostRef = :postId AND SettingName = :name", params);
		queryExecute("INSERT INTO BlogEventSetting (BlogRef, PostRef, SettingName, SettingValue) VALUES (:blogId, :postId, :name, :value)", params);
	}
}

private void function ensureSettingTable() output="false" hint="Creates the BlogEventSetting table the first time it is needed (DatabaseUpdater.createTableIfMissing), once per application start." {
	var updaterPath = "";
	var updater = "";
	if (structKeyExists(variables, "settingTableChecked")) {
		return;
	}
	lock name="galaxieEventSettingTable_#application.applicationName#" type="exclusive" timeout="30" {
		if (not structKeyExists(variables, "settingTableChecked")) {
			updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
			updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
			// createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see People.cfc ensureTable).
			if (not len(application.databaseType ?: "")) {
				application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
			}
			updater.createTableIfMissing("BlogEventSetting", {
				sqlServer: "CREATE TABLE BlogEventSetting (BlogEventSettingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, SettingName NVARCHAR(50) NOT NULL, SettingValue NVARCHAR(500) NULL)",
				mySql: "CREATE TABLE BlogEventSetting (BlogEventSettingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, SettingName VARCHAR(50) NOT NULL, SettingValue VARCHAR(500) NULL) DEFAULT CHARSET=utf8mb4",
				postgre: "CREATE TABLE BlogEventSetting (BlogEventSettingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, PostRef INT NOT NULL, SettingName VARCHAR(50) NOT NULL, SettingValue VARCHAR(500) NULL)"
			});
			variables.settingTableChecked = true;
		}
	}
}

private string function cardScript() output="false" hint="The card's own small script, worked out in the visitor's browser (the page is cached): 'This event has ended', and the time in the visitor's own time zone when it isn't the event's. Written once per page." {
	return '<script>(function(){if(window.galaxieEventCards){return;}window.galaxieEventCards=true;function run(){var cards=document.querySelectorAll(".galaxieEventCard,.galaxieEventStrip,.galaxieEventTile,.galaxieEventSheetOverlay");for(var i=0;i<cards.length;i++){var c=cards[i];var end=new Date(c.getAttribute("data-end-utc"));if(!isNaN(end)&&end<new Date()){var ended=c.querySelector(".galaxieEventEnded");if(ended){ended.hidden=false;}c.classList.add("galaxieEventIsOver");}if(c.getAttribute("data-all-day")==="true"){continue;}try{var mine=Intl.DateTimeFormat().resolvedOptions().timeZone;if(mine&&mine!==c.getAttribute("data-zone")){var start=new Date(c.getAttribute("data-start-utc"));var text=new Intl.DateTimeFormat(' & scriptLocale() & ',{weekday:"short",month:"short",day:"numeric",hour:"numeric",minute:"2-digit",timeZoneName:"short"}).format(start);var span=c.querySelector(".galaxieEventYourTime");if(span){span.textContent=span.tagName==="P"?' & serializeJSON(said("events.yourTime")) & '.replace("{time}",text):" "+' & serializeJSON(said("events.yourTimeShort")) & '.replace("{time}",text);}}}catch(e){}}}if(document.readyState==="loading"){document.addEventListener("DOMContentLoaded",run);}else{run();}})();</script>';
}

private string function scriptLocale() output="false" hint="For Intl in the page's scripts: undefined (the visitor's own region) in English, as it was, and the page's language otherwise." {
	return application.blog.isEnglish(eventLanguage()) ? "undefined" : serializeJSON(eventLanguage());
}

private any function zoned(required string utc, required string zoneId) output="false" hint="A UTC instant in the event's time zone (java ZonedDateTime)." {
	return createObject("java", "java.time.Instant").parse(arguments.utc).atZone(createObject("java", "java.time.ZoneId").of(arguments.zoneId));
}

private any function formatter(required string pattern) output="false" {
	return createObject("java", "java.time.format.DateTimeFormatter").ofPattern(arguments.pattern, createObject("java", "java.util.Locale").ENGLISH);
}

private string function utcStamp(required string utc) output="false" hint="An ISO instant as 20261018T020000Z." {
	return createObject("java", "java.time.Instant").parse(arguments.utc).atZone(createObject("java", "java.time.ZoneOffset").UTC).format(formatter("yyyyMMdd'T'HHmmss'Z'"));
}

private string function icsText(required string text) output="false" {
	var s = replace(arguments.text, "\", "\\", "all");
	s = replace(s, ";", "\;", "all");
	s = replace(s, ",", "\,", "all");
	s = replace(replace(s, chr(13), "", "all"), chr(10), "\n", "all");
	return s;
}

private string function icsFold(required string line) output="false" {
	var folded = "";
	var rest = arguments.line;
	while (len(rest) gt 74) {
		folded = folded & mid(rest, 1, 74) & chr(13) & chr(10) & " ";
		rest = mid(rest, 75, len(rest));
	}
	return folded & rest;
}

}
