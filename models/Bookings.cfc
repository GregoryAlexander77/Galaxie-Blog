component displayName="Bookings" output="false" hint="Appointments visitors book with the blog owner (2026-10-14): booking types, the owner's weekly hours and days off - and, in the next steps, the bookings themselves. Created once as application.bookings in Application.cfc. Entities: BookingType, LocationOptionLookup, AvailabilityRule and AvailabilityException (models/entities); locations are in Locations.cfc. See doc/aiDraftArticles/eventsAndFormsDesign.cfm, Part 3." {

// 2026-11-21: converted from tags to script (no change in what it does).
//
// Every write is inside a cftransaction: the application sets ormsettings.flushAtRequestEnd = false, so an entity change made
// outside a transaction (without ormFlush) would never reach the database.
//
// Times: the owner's hours are wall-clock times ("09:00") in the blog's time zone (Blog Settings, blog.cfc's getBlogTimeZoneId),
// and days off are "yyyy-mm-dd" strings in that zone. Nothing stores a number of hours, so daylight saving changes never move them.

public any function init() output="false" {
	// Minutes a time is held while the visitor pays (Stripe's shortest checkout is 30 minutes).
	variables.holdMinutes = 31;
	variables.dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
	return this;
}

public array function getDayNames() output="false" {
	return duplicate(variables.dayNames);
}

//  ********************************************************************************************************************
// 	Booking types
// *********************************************************************************************************************

public array function getBookingTypes(boolean activeOnly="false") output="false" hint="This blog's booking types by category, order and name, each as getBookingType() returns it." {
	var types = [];
	var entity = "";
	var found = ormExecuteQuery("FROM BookingType WHERE BlogRef = :blogId ORDER BY Category, SortOrder, Name", { blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	for (entity in found) {
		if (not arguments.activeOnly or isTrue(entity.getActive(), true)) {
			arrayAppend(types, toStruct(entity));
		}
	}
	return types;
}

public struct function getBookingType(bookingTypeId="", string alias="") output="false" hint="One booking type of this blog, by id or alias, with its location ids in order. Empty struct when there is none." {
	var found = [];
	if (isNumeric(arguments.bookingTypeId) and arguments.bookingTypeId gt 0) {
		found = ormExecuteQuery("FROM BookingType WHERE BookingTypeId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.bookingTypeId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	} else if (len(trim(arguments.alias))) {
		found = ormExecuteQuery("FROM BookingType WHERE Alias = :alias AND BlogRef = :blogId", { alias = trim(arguments.alias), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	}
	return arrayLen(found) ? toStruct(found[1]) : {};
}

public array function getCategories() output="false" hint="The categories already used by this blog's booking types, for the editor's list." {
	var categories = [];
	var rows = queryExecute("SELECT DISTINCT Category FROM BookingType WHERE BlogRef = :blogId AND Category IS NOT NULL AND Category #application.sqlNotBlank# ORDER BY Category",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		arrayAppend(categories, rows.Category);
	}
	return categories;
}

private void function syncMemberGroups(required string email) output="false" hint="The member groups this person's bookings give (MemberGroups.cfc syncBookingGroups, step 7)." {
	if (structKeyExists(application, "memberGroups")) {
		try {application.memberGroups.syncBookingGroups(arguments.email);} catch (any cfcatch) {}
	}
}

private struct function toStruct(required entity) output="false" {
	var e = arguments.entity;
	var bookingType = {
		bookingTypeId: e.getBookingTypeId(),
		name: valueOrEmpty(e.getName()),
		alias: valueOrEmpty(e.getAlias()),
		category: valueOrEmpty(e.getCategory()),
		description: valueOrEmpty(e.getDescription()),
		memberGroupAccess: valueOrEmpty(e.getMemberGroupAccess()),
		imageUrl: valueOrEmpty(e.getImageUrl()),
		durationMinutes: intOr(e.getDurationMinutes(), 60),
		startIntervalMinutes: intOr(e.getStartIntervalMinutes(), 30),
		bufferBeforeMinutes: intOr(e.getBufferBeforeMinutes(), 0),
		bufferAfterMinutes: intOr(e.getBufferAfterMinutes(), 0),
		bookingMode: valueOrEmpty(e.getBookingMode()) eq "group" ? "group" : "oneOnOne",
		groupSize: intOr(e.getGroupSize(), 1),
		price: isNull(e.getPrice()) ? 0 : val(e.getPrice()),
		pricingUnit: valueOrEmpty(e.getPricingUnit()) eq "perPerson" ? "perPerson" : "perBooking",
		paymentOption: len(valueOrEmpty(e.getPaymentOption())) ? e.getPaymentOption() : "free",
		depositAmount: isNull(e.getDepositAmount()) ? 0 : val(e.getDepositAmount()),
		depositIsPercent: isTrue(e.getDepositIsPercent()),
		balanceCollection: valueOrEmpty(e.getBalanceCollection()) eq "online" ? "online" : "inPerson",
		refundHours: intOr(e.getRefundHours(), 24),
		webFormId: intOr(e.getWebFormRef(), 0),
		minNoticeHours: intOr(e.getMinNoticeHours(), 24),
		maxDaysAhead: intOr(e.getMaxDaysAhead(), 60),
		dailyLimit: intOr(e.getDailyLimit(), 0),
		requiresApproval: isTrue(e.getRequiresApproval()),
		reminderHours: intOr(e.getReminderHours(), 24),
		active: isTrue(e.getActive(), true),
		sortOrder: intOr(e.getSortOrder(), 0),
		locationIds: []
	};
	var rows = queryExecute("SELECT LocationOptionRef FROM LocationOptionLookup WHERE BookingTypeRef = :id ORDER BY SortOrder, LocationOptionLookupId",
		{ id = { value = bookingType.bookingTypeId, cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		arrayAppend(bookingType.locationIds, rows.LocationOptionRef);
	}
	return bookingType;
}

public struct function saveBookingType(required struct data) output="false" hint="Creates or updates a booking type and the locations it offers. Returns { success, bookingTypeId, errors[] }; nothing is saved when something is wrong." {
	var result = { success: false, bookingTypeId: 0, errors: [] };
	var d = arguments.data;
	var name = left(trim(structKeyExists(d, "name") ? d.name : ""), 125);
	var isNew = not (structKeyExists(d, "bookingTypeId") and isNumeric(d.bookingTypeId) and d.bookingTypeId gt 0);
	var duration = wholeNumber(d, "durationMinutes", 60);
	var startInterval = wholeNumber(d, "startIntervalMinutes", 30);
	var bookingMode = structKeyExists(d, "bookingMode") and d.bookingMode eq "group" ? "group" : "oneOnOne";
	var groupSize = bookingMode eq "group" ? wholeNumber(d, "groupSize", 2) : 1;
	var price = structKeyExists(d, "price") and isNumeric(d.price) ? round(d.price * 100) / 100 : 0;
	var locationIds = [];
	var activeLocationIds = {};
	var thisLocation = "";
	var locationId = "";
	var webFormId = wholeNumber(d, "webFormId", 0);
	var entity = "";
	var existing = [];
	var lookup = "";
	var position = 0;

	// Only this blog's locations are kept.
	for (thisLocation in application.locations.getLocations()) {
		activeLocationIds[thisLocation.locationOptionId] = true;
	}
	if (structKeyExists(d, "locationIds") and isArray(d.locationIds)) {
		for (locationId in d.locationIds) {
			if (isNumeric(locationId) and structKeyExists(activeLocationIds, int(locationId)) and not arrayFind(locationIds, int(locationId))) {
				arrayAppend(locationIds, int(locationId));
			}
		}
	}

	// Check everything first.
	if (not len(name)) {arrayAppend(result.errors, "The booking type needs a name.");}
	if (duration lt 5 or duration gt 1440) {arrayAppend(result.errors, "The length must be between 5 minutes and 24 hours.");}
	if (not listFind("0,5,10,15,20,30,45,60,90,120", startInterval)) {arrayAppend(result.errors, "Choose how often start times are offered.");}
	if (bookingMode eq "group" and (groupSize lt 2 or groupSize gt 1000)) {arrayAppend(result.errors, "A group needs room for 2 to 1000 people.");}
	if (price lt 0) {arrayAppend(result.errors, "The price can't be negative.");}
	// How it's paid (2026-10-15): full or deposit online when booking (Stripe), or at the session. Free types are "free".
	local.paymentOption = price gt 0 and structKeyExists(d, "paymentOption") and listFind("full,deposit,atSession", d.paymentOption) ? d.paymentOption : (price gt 0 ? "full" : "free");
	local.depositIsPercent = structKeyExists(d, "depositIsPercent") and isBoolean(d.depositIsPercent) and d.depositIsPercent;
	local.depositAmount = structKeyExists(d, "depositAmount") and isNumeric(d.depositAmount) ? round(d.depositAmount * 100) / 100 : 0;
	local.balanceCollection = structKeyExists(d, "balanceCollection") and d.balanceCollection eq "online" ? "online" : "inPerson";
	local.refundHours = min(wholeNumber(d, "refundHours", 24), 8760);
	if (local.paymentOption eq "deposit") {
		if (local.depositAmount lte 0) {
			arrayAppend(result.errors, "Enter the deposit.");
		} else if (local.depositIsPercent and local.depositAmount gte 100) {
			arrayAppend(result.errors, "A deposit is less than 100% - choose ""Paid online in full"" instead.");
		} else if (not local.depositIsPercent and local.depositAmount gte price) {
			arrayAppend(result.errors, "The deposit must be less than the price - or choose ""Paid online in full"".");
		}
	}
	if (not arrayLen(locationIds)) {arrayAppend(result.errors, "Choose at least one location - where or how you meet.");}
	if (webFormId gt 0 and structIsEmpty(application.webForms.getForm(webFormId = webFormId))) {arrayAppend(result.errors, "That intake form no longer exists.");}
	if (not isNew) {
		existing = ormExecuteQuery("FROM BookingType WHERE BookingTypeId = :id AND BlogRef = :blogId", { id = javacast("int", d.bookingTypeId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
		if (not arrayLen(existing)) {arrayAppend(result.errors, "That booking type no longer exists.");}
	}
	if (arrayLen(result.errors)) {
		return result;
	}

	transaction {
		if (isNew) {
			entity = entityNew("BookingType");
			entity.setBlogRef(application.BlogDbObj.getBlogId());
			// The alias is made once, from the name, and stays when the name changes, so posts that use it keep working.
			entity.setAlias(makeUniqueAlias(name));
			entity.setCreated(now());
		} else {
			entity = existing[1];
		}
		entity.setName(name);
		entity.setCategory(left(trim(structKeyExists(d, "category") ? d.category : ""), 100));
		entity.setDescription(left(trim(replace(structKeyExists(d, "description") ? d.description : "", chr(13), "", "all")), 4000));
		// The picture: only one uploaded to this blog's /images/bookings/ (uploadShopProductImage with folder bookings), or none.
		entity.setImageUrl(structKeyExists(d, "imageUrl") and isSimpleValue(d.imageUrl) and reFind("^" & application.baseUrl & "/images/bookings/[a-z0-9]+\.(jpg|jpeg|png|webp|gif)$", d.imageUrl) ? d.imageUrl : "");
		entity.setDurationMinutes(duration);
		entity.setStartIntervalMinutes(startInterval);
		entity.setBufferBeforeMinutes(min(wholeNumber(d, "bufferBeforeMinutes", 0), 480));
		entity.setBufferAfterMinutes(min(wholeNumber(d, "bufferAfterMinutes", 0), 480));
		entity.setBookingMode(bookingMode);
		entity.setGroupSize(groupSize);
		entity.setPrice(javacast("bigdecimal", price));
		entity.setPricingUnit(bookingMode eq "group" and structKeyExists(d, "pricingUnit") and d.pricingUnit eq "perPerson" ? "perPerson" : "perBooking");
		entity.setPaymentOption(local.paymentOption);
		entity.setDepositAmount(javacast("bigdecimal", local.paymentOption eq "deposit" ? local.depositAmount : 0));
		entity.setDepositIsPercent(local.paymentOption eq "deposit" and local.depositIsPercent);
		entity.setBalanceCollection(local.balanceCollection);
		entity.setRefundHours(local.refundHours);
		entity.setWebFormRef(webFormId);
		entity.setMinNoticeHours(min(wholeNumber(d, "minNoticeHours", 24), 8760));
		entity.setMaxDaysAhead(max(1, min(wholeNumber(d, "maxDaysAhead", 60), 730)));
		entity.setDailyLimit(min(wholeNumber(d, "dailyLimit", 0), 1000));
		entity.setRequiresApproval(isTrue(structKeyExists(d, "requiresApproval") ? d.requiresApproval : false));
		entity.setReminderHours(min(wholeNumber(d, "reminderHours", 24), 336));
		entity.setActive(isTrue(structKeyExists(d, "active") ? d.active : true, true));
		entity.setSortOrder(wholeNumber(d, "sortOrder", 0));
		// The member group booking it gives (step 7): only a group that's there.
		local.groupAccessBefore = valueOrEmpty(entity.getMemberGroupAccess());
		entity.setMemberGroupAccess(structKeyExists(application, "memberGroups") ? application.memberGroups.groupAccessValue(d.memberGroupId ?: 0, d.memberGroupUntil ?: "always") : "");
		entity.setDate(now());
		entitySave(entity);

		// The locations it offers, in the order given.
		local.deleteLookups = ormExecuteQuery("
			DELETE FROM LocationOptionLookup WHERE BookingTypeRef = :bookingTypeId
		", { bookingTypeId = javacast("int", entity.getBookingTypeId()) });
		for (locationId in locationIds) {
			position = position + 1;
			lookup = entityNew("LocationOptionLookup");
			lookup.setLocationOptionRef(locationId);
			lookup.setBookingTypeRef(entity.getBookingTypeId());
			lookup.setPostRef(0);
			lookup.setSortOrder(position);
			lookup.setDate(now());
			entitySave(lookup);
		}
	}

	if (entity.getReminderHours() gt 0) {
		ensureReminderTask();
	}
	// Its group changed: everyone who booked it gets the new one, and loses the old.
	if (valueOrEmpty(entity.getMemberGroupAccess()) neq (local.groupAccessBefore ?: "") and structKeyExists(application, "memberGroups")) {
		local.typeEmails = queryExecute("SELECT DISTINCT Email FROM Booking WHERE BlogRef = :blogId AND BookingTypeRef = :typeId",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, typeId = { value = entity.getBookingTypeId(), cfsqltype = "cf_sql_integer" } });
		application.memberGroups.syncEmails(listToArray(valueList(local.typeEmails.Email, chr(9)), chr(9)));
	}
	result.success = true;
	result.bookingTypeId = entity.getBookingTypeId();
	return result;
}

public string function deleteBookingType(required numeric bookingTypeId) output="false" hint="Deletes a booking type and its location choices, and returns ""deleted"". A type that people booked is switched off instead (Active unchecked, 2026-11-20, owner) and returns ""off"": bookings point at their type by number, so deleting it would leave them with no type. Returns """" when there's no such type." {
	var found = ormExecuteQuery("FROM BookingType WHERE BookingTypeId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.bookingTypeId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	var booked = "";
	if (not arrayLen(found)) {
		return "";
	}
	booked = queryExecute("SELECT COUNT(*) AS Total FROM Booking WHERE BlogRef = :blogId AND BookingTypeRef = :typeId",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, typeId = { value = arguments.bookingTypeId, cfsqltype = "cf_sql_integer" } });
	if (val(booked.Total)) {
		found[1].setActive(false);
		entitySave(found[1]);
		ormFlush();
		return "off";
	}
	transaction {
		local.deleteLookups = ormExecuteQuery("
			DELETE FROM LocationOptionLookup WHERE BookingTypeRef = :bookingTypeId
		", { bookingTypeId = javacast("int", arguments.bookingTypeId) });
		entityDelete(found[1]);
	}
	return "deleted";
}

public array function getTypesUsingLocation(required numeric locationOptionId) output="false" hint="The names of the booking types that offer a location - a location in use can't be deleted (it can be made inactive)." {
	var names = [];
	var rows = queryExecute("
		SELECT t.Name FROM LocationOptionLookup l INNER JOIN BookingType t ON t.BookingTypeId = l.BookingTypeRef
		WHERE l.LocationOptionRef = :id AND t.BlogRef = :blogId ORDER BY t.Name
	", { id = { value = arguments.locationOptionId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		arrayAppend(names, rows.Name);
	}
	return names;
}

//  ********************************************************************************************************************
// 	The owner's hours
// *********************************************************************************************************************

public struct function getHours(numeric locationOptionId="0") output="false" hint="The weekly hours for the general schedule (locationOptionId 0) or one location: { own: has its own hours, days: [ 7 arrays of { start, end } ], Sunday first }. A location without its own hours shows the general hours, with own = false." {
	var hours = { own: false, days: [[], [], [], [], [], [], []] };
	var rows = readRules(arguments.locationOptionId);
	if (arguments.locationOptionId gt 0 and rows.recordCount) {
		hours.own = true;
	} else if (arguments.locationOptionId gt 0) {
		rows = readRules(0);
	}
	cfloop(query="rows") {
		if (rows.DayOfWeek gte 1 and rows.DayOfWeek lte 7) {
			arrayAppend(hours.days[rows.DayOfWeek], { "start": rows.StartTime, "end": rows.EndTime });
		}
	}
	return hours;
}

private query function readRules(required numeric locationOptionId) output="false" {
	return queryExecute("
		SELECT DayOfWeek, StartTime, EndTime FROM AvailabilityRule
		WHERE BlogRef = :blogId AND LocationOptionRef = :locationId AND BookingTypeRef = 0
		ORDER BY DayOfWeek, StartTime
	", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, locationId = { value = arguments.locationOptionId, cfsqltype = "cf_sql_integer" } });
}

public struct function saveHours(required numeric locationOptionId, required boolean own, required array days hint="7 arrays (Sunday first) of { start, end } in HH:mm.") output="false" hint="Replaces the weekly hours of the general schedule (0) or one location. own = false for a location removes its own hours, so it follows the general ones again. Returns { success, errors[] }." {
	var result = { success: false, errors: [] };
	var ranges = [];
	var day = 0;
	var range = "";
	var previousEnd = "";
	var rule = "";

	if (arguments.locationOptionId gt 0 and structIsEmpty(application.locations.getLocation(arguments.locationOptionId))) {
		arrayAppend(result.errors, "That location no longer exists.");
		return result;
	}
	// Check every range: valid times, start before end, and no overlaps within a day.
	if (arguments.own or arguments.locationOptionId eq 0) {
		for (day = 1; day <= 7; day++) {
			previousEnd = "";
			ranges = arrayLen(arguments.days) gte day and isArray(arguments.days[day]) ? arguments.days[day] : [];
			ranges = sortRanges(ranges);
			for (range in ranges) {
				if (not isTime24(range.start) or not isTime24(range.end)) {
					arrayAppend(result.errors, variables.dayNames[day] & ": enter times like 09:00 or 17:30.");
				} else if (range.end lte range.start) {
					arrayAppend(result.errors, variables.dayNames[day] & ": " & range.start & " to " & range.end & " ends before it starts.");
				} else if (len(previousEnd) and range.start lt previousEnd) {
					arrayAppend(result.errors, variables.dayNames[day] & ": the times overlap.");
				}
				previousEnd = range.end;
			}
			arguments.days[day] = ranges;
		}
	}
	if (arrayLen(result.errors)) {
		return result;
	}

	transaction {
		local.deleteRules = ormExecuteQuery("
			DELETE FROM AvailabilityRule
			WHERE BlogRef = :blogId
			AND LocationOptionRef = :locationOptionId
			AND BookingTypeRef = 0
		", { blogId = javacast("int", application.BlogDbObj.getBlogId()), locationOptionId = javacast("int", arguments.locationOptionId) });
		if (arguments.own or arguments.locationOptionId eq 0) {
			for (day = 1; day <= 7; day++) {
				for (range in arguments.days[day]) {
					rule = entityNew("AvailabilityRule");
					rule.setBlogRef(application.BlogDbObj.getBlogId());
					rule.setBookingTypeRef(0);
					rule.setLocationOptionRef(arguments.locationOptionId);
					rule.setDayOfWeek(day);
					rule.setStartTime(range.start);
					rule.setEndTime(range.end);
					rule.setDate(now());
					entitySave(rule);
				}
			}
		}
	}
	result.success = true;
	return result;
}

private array function sortRanges(required array ranges) output="false" hint="The well-formed { start, end } ranges of one day, earliest first." {
	var keys = [];
	var kept = [];
	var range = "";
	var key = "";
	// "HH:mm|HH:mm" sorts as text in time order.
	for (range in arguments.ranges) {
		if (isStruct(range) and structKeyExists(range, "start") and structKeyExists(range, "end") and isSimpleValue(range.start) and isSimpleValue(range.end)) {
			arrayAppend(keys, trim(range.start) & "|" & trim(range.end));
		}
	}
	arraySort(keys, "text");
	for (key in keys) {
		arrayAppend(kept, { "start": listFirst(key, "|"), "end": listLast(key, "|") });
	}
	return kept;
}

//  ********************************************************************************************************************
// 	Days off and changed hours
// *********************************************************************************************************************

public array function getExceptions() output="false" hint="Days off and days with different hours, from today on (in the blog's time zone), earliest first: [{ availabilityExceptionId, date, locationOptionId, closed, start, end, note }]." {
	var exceptions = [];
	var rows = queryExecute("
		SELECT AvailabilityExceptionId, ExceptionDate, LocationOptionRef, Closed, Kind, StartTime, EndTime, Note
		FROM AvailabilityException
		WHERE BlogRef = :blogId AND ExceptionDate >= :today
		ORDER BY ExceptionDate, LocationOptionRef
	", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, today = { value = dateFormat(application.blog.blogNow(), "yyyy-mm-dd"), cfsqltype = "cf_sql_varchar" } });
	cfloop(query="rows") {
		arrayAppend(exceptions, {
			"availabilityExceptionId": rows.AvailabilityExceptionId,
			"date": rows.ExceptionDate,
			"locationOptionId": val(rows.LocationOptionRef),
			"closed": isTrue(rows.Closed, true),
			"kind": exceptionKind(rows.Kind, rows.Closed),
			"start": valueOrEmpty(rows.StartTime),
			"end": valueOrEmpty(rows.EndTime),
			"note": valueOrEmpty(rows.Note)
		});
	}
	return exceptions;
}

public struct function saveException(required struct data hint="date (yyyy-mm-dd), locationOptionId (0 = all), closed, start, end, note.") output="false" hint="Adds a day off or a day with different hours. Returns { success, errors[] }." {
	var result = { success: false, errors: [] };
	var d = arguments.data;
	var exceptionDate = structKeyExists(d, "date") ? trim(d.date) : "";
	var closed = isTrue(structKeyExists(d, "closed") ? d.closed : true, true);
	// closed, hours or busy (2026-10-15); older callers only send closed.
	var kind = structKeyExists(d, "kind") and listFind("closed,hours,busy", d.kind) ? d.kind : (closed ? "closed" : "hours");
	var startTime = structKeyExists(d, "start") ? trim(d.start) : "";
	var endTime = structKeyExists(d, "end") ? trim(d.end) : "";
	var locationOptionId = wholeNumber(d, "locationOptionId", 0);
	var entity = "";
	if (not reFind("^\d{4}-\d{2}-\d{2}$", exceptionDate) or not isDate(exceptionDate)) {
		arrayAppend(result.errors, "Choose the date.");
	} else if (exceptionDate lt dateFormat(application.blog.blogNow(), "yyyy-mm-dd")) {
		arrayAppend(result.errors, "That date has already passed.");
	}
	closed = kind eq "closed";
	if (not closed and (not isTime24(startTime) or not isTime24(endTime) or endTime lte startTime)) {
		arrayAppend(result.errors, kind eq "busy" ? "Enter when you're busy, like 14:00 to 16:00." : "Enter the hours for that day, like 09:00 to 12:00.");
	}
	if (locationOptionId gt 0 and structIsEmpty(application.locations.getLocation(locationOptionId))) {
		arrayAppend(result.errors, "That location no longer exists.");
	}
	if (arrayLen(result.errors)) {
		return result;
	}
	transaction {
		entity = entityNew("AvailabilityException");
		entity.setBlogRef(application.BlogDbObj.getBlogId());
		entity.setBookingTypeRef(0);
		entity.setLocationOptionRef(locationOptionId);
		entity.setExceptionDate(exceptionDate);
		entity.setClosed(closed);
		entity.setKind(kind);
		entity.setStartTime(closed ? "" : startTime);
		entity.setEndTime(closed ? "" : endTime);
		entity.setNote(left(trim(structKeyExists(d, "note") ? d.note : ""), 255));
		entity.setDate(now());
		entitySave(entity);
	}
	result.success = true;
	return result;
}

public boolean function deleteException(required numeric availabilityExceptionId) output="false" {
	var found = ormExecuteQuery("FROM AvailabilityException WHERE AvailabilityExceptionId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.availabilityExceptionId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (not arrayLen(found)) {
		return false;
	}
	transaction {
		entityDelete(found[1]);
	}
	return true;
}

public void function deleteLocationSchedule(required numeric locationOptionId) output="false" hint="Removes a location's own hours and days off, when the location is deleted." {
	transaction {
		local.deleteRules = ormExecuteQuery("
			DELETE FROM AvailabilityRule WHERE LocationOptionRef = :locationOptionId
			AND BlogRef = :blogId
		", { locationOptionId = javacast("int", arguments.locationOptionId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
		local.deleteExceptions = ormExecuteQuery("
			DELETE FROM AvailabilityException WHERE LocationOptionRef = :locationOptionId
			AND BlogRef = :blogId
		", { locationOptionId = javacast("int", arguments.locationOptionId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	}
}

//  ********************************************************************************************************************
// 	What visitors see: the booking types, the free times, and booking one (2026-10-14)
//
// 	How free times are worked out (getSlots), all in the blog's time zone, in minutes from midnight:
// 	1. The day's hours: a day off (for every location, or this one) closes it; a day with different hours replaces the weekly
// 	   hours (this location's change first, then one for every location); otherwise the location's own weekly hours, or the
// 	   general ones.
// 	2. Start times every StartIntervalMinutes from the start of each range (or back to back), where the whole booking fits.
// 	3. Not sooner than MinNoticeHours from now, nor more than MaxDaysAhead days away; no more than DailyLimit of this type a day.
// 	4. Not overlapping another booking - of any type, at any location, since the owner is one person - each with its gaps
// 	   before and after. A group type shares its own session: the places left are GroupSize less the people already booked.
// 	A place held for payment counts until its hold expires (the Stripe step).
// *********************************************************************************************************************

public array function getPublicTypes(string alias="") output="false" hint="The active booking types (all, the one with this alias, or one category as category:Name) with their active locations, as visitors see them. Nothing private is included. Types without an active location are left out." {
	// One category (2026-10-17, booking pages): category:Name.
	var wantCategory = left(arguments.alias, 9) eq "category:" ? mid(arguments.alias, 10, 200) : "";
	var types = [];
	var bookingType = "";
	var locations = {};
	var thisLocation = "";
	var locationId = "";
	var offered = [];
	for (thisLocation in application.locations.getLocations(activeOnly = true)) {
		locations[thisLocation.locationOptionId] = thisLocation;
	}
	for (bookingType in getBookingTypes(activeOnly = true)) {
		if (len(wantCategory) ? bookingType.category eq wantCategory : (not len(arguments.alias) or bookingType.alias eq arguments.alias)) {
			offered = [];
			for (locationId in bookingType.locationIds) {
				if (structKeyExists(locations, locationId)) {
					arrayAppend(offered, {
						"locationOptionId": locationId,
						"label": locations[locationId].label,
						"kind": locations[locationId].kind,
						"needsPhone": locations[locationId].kind eq "phone" and locations[locationId].phoneDirection eq "weCall"
					});
				}
			}
			if (arrayLen(offered)) {
				arrayAppend(types, {
					"alias": bookingType.alias,
					"name": bookingType.name,
					"category": bookingType.category,
					"description": bookingType.description,
					"imageUrl": bookingType.imageUrl,
					"durationMinutes": bookingType.durationMinutes,
					"price": bookingType.price,
					"priceText": bookingType.price gt 0 ? application.payments.formatMoney(bookingType.price) : application.blog.t("booking.free"),
					"paysOnline": getPaymentPlan(bookingType, bookingType.price).online,
					"paymentNote": getPaymentNote(bookingType),
					"pricingUnit": bookingType.pricingUnit,
					"isGroup": bookingType.bookingMode eq "group",
					"groupSize": bookingType.groupSize,
					"locations": offered,
					"hasQuestions": bookingType.webFormId gt 0
				});
			}
		}
	}
	return types;
}

public array function getSlots(required struct bookingType hint="As getBookingType() returns it.", required numeric locationOptionId, required string fromDate, required string toDate, numeric excludeBookingId="0" hint="A booking to leave out, so it can be moved (rescheduling).") output="false" hint="The times a booking type can be booked at a location between two dates (inclusive, 'yyyy-mm-dd' in the blog's time zone): [{ local: 'yyyy-mm-dd HH:mm', utc: ISO 8601, spotsLeft }], earliest first. See the notes above." {
	var t = arguments.bookingType;
	var slots = [];
	var zoneId = application.blog.getBlogTimeZoneId();
	var blogNow = application.blog.blogNow();
	var earliest = dateTimeFormat(dateAdd("n", t.minNoticeHours * 60, blogNow), "yyyy-mm-dd HH:nn");
	var lastDate = dateFormat(dateAdd("d", t.maxDaysAhead, blogNow), "yyyy-mm-dd");
	var fromText = arguments.fromDate;
	var toText = arguments.toDate lt lastDate ? arguments.toDate : lastDate;
	var weekly = getHours(arguments.locationOptionId).days;
	var exceptions = getExceptionsBetween(fromText, toText);
	var booked = getActiveBookingsBetween(fromText, toText, arguments.excludeBookingId);
	var currentDay = "";
	var dateText = "";
	var ranges = [];
	var range = "";
	var step = t.startIntervalMinutes gt 0 ? t.startIntervalMinutes : t.durationMinutes;
	var start = 0;
	var finish = 0;
	var localText = "";
	var b = "";
	var conflict = false;
	var seatsTaken = 0;
	var typeCountToday = 0;
	var capacity = t.bookingMode eq "group" ? t.groupSize : 1;

	if (not len(zoneId) or not isValidDate(fromText) or not isValidDate(toText) or toText lt fromText) {
		return slots;
	}
	// Never more than 62 days in one call.
	if (dateDiff("d", parseDate(fromText), parseDate(toText)) gt 62) {
		toText = dateFormat(dateAdd("d", 62, parseDate(fromText)), "yyyy-mm-dd");
	}

	currentDay = parseDate(fromText);
	while (dateFormat(currentDay, 'yyyy-mm-dd') lte toText) {
		dateText = dateFormat(currentDay, "yyyy-mm-dd");
		ranges = getDayRanges(dateText, dayOfWeek(currentDay), arguments.locationOptionId, weekly, exceptions);
		// The daily limit for this type.
		typeCountToday = 0;
		for (b in booked) {
			if (left(b.startLocal, 10) eq dateText and b.bookingTypeId eq t.bookingTypeId) {
				typeCountToday = typeCountToday + 1;
			}
		}
		if (t.dailyLimit gt 0 and typeCountToday gte t.dailyLimit) {
			ranges = [];
		}
		for (range in ranges) {
			start = range.start;
			while (start + t.durationMinutes lte range.end) {
				finish = start + t.durationMinutes;
				localText = dateText & " " & minutesToTime(start);
				if (localText gte earliest) {
					conflict = false;
					seatsTaken = 0;
					for (b in booked) {
						if (left(b.startLocal, 10) eq dateText) {
							if (t.bookingMode eq "group" and b.bookingTypeId eq t.bookingTypeId and b.locationOptionId eq arguments.locationOptionId and b.startMinutes eq start) {
								// The same group session: share its places.
								seatsTaken = seatsTaken + b.partySize;
							} else if ((start - t.bufferBeforeMinutes) lt (b.endMinutes + b.bufferAfterMinutes) and (b.startMinutes - b.bufferBeforeMinutes) lt (finish + t.bufferAfterMinutes)) {
								conflict = true;
								break;
							}
						}
					}
					if (not conflict and seatsTaken lt capacity) {
						arrayAppend(slots, { "local": localText, "utc": toUtc(dateText, start, zoneId), "spotsLeft": capacity - seatsTaken });
					}
				}
				start = start + step;
			}
		}
		currentDay = dateAdd("d", 1, currentDay);
	}
	return slots;
}

private array function getDayRanges(required string dateText, required numeric dayOfWeek, required numeric locationOptionId, required array weekly, required array exceptions) output="false" hint="One day's open ranges for a location, in minutes from midnight, after days off and changed hours: [{ start, end }]." {
	var ranges = [];
	var e = "";
	var forLocation = "";
	var forAll = "";
	var range = "";
	var busy = [];
	for (e in arguments.exceptions) {
		if (e.date eq arguments.dateText and (e.locationOptionId eq 0 or e.locationOptionId eq arguments.locationOptionId)) {
			if (e.closed) {
				return [];
			}
			if (structKeyExists(e, "kind") and e.kind eq "busy") {
				arrayAppend(busy, { start: timeToMinutes(e.start), end: timeToMinutes(e.end) });
				continue;
			}
			if (e.locationOptionId eq arguments.locationOptionId) {forLocation = e;} else {forAll = e;}
		}
	}
	if (isStruct(forLocation)) {
		ranges = [{ start: timeToMinutes(forLocation.start), end: timeToMinutes(forLocation.end) }];
	} else if (isStruct(forAll)) {
		ranges = [{ start: timeToMinutes(forAll.start), end: timeToMinutes(forAll.end) }];
	} else {
		for (range in arguments.weekly[arguments.dayOfWeek]) {
			arrayAppend(ranges, { start: timeToMinutes(range.start), end: timeToMinutes(range.end) });
		}
	}
	return removeBusyTimes(ranges, busy);
}

private array function removeBusyTimes(required array ranges, required array busy) output="false" hint="Open ranges with the busy ones cut out (2026-10-15), eg. 9-17 less 14-16 is 9-14 and 16-17. Minutes from midnight." {
	var open = arguments.ranges;
	var cut = "";
	var range = "";
	var pieces = [];
	for (cut in arguments.busy) {
		pieces = [];
		for (range in open) {
			if (cut.end lte range.start or cut.start gte range.end) {
				arrayAppend(pieces, range);
			} else {
				if (cut.start gt range.start) {arrayAppend(pieces, { start: range.start, end: cut.start });}
				if (cut.end lt range.end) {arrayAppend(pieces, { start: cut.end, end: range.end });}
			}
		}
		open = pieces;
	}
	return open;
}

private string function exceptionKind(kind="", closed="true") output="false" hint="closed, hours or busy; older rows have no Kind and follow Closed." {
	if (listFind("closed,hours,busy", valueOrEmpty(arguments.kind))) {
		return arguments.kind;
	}
	return isTrue(arguments.closed, true) ? "closed" : "hours";
}

private array function getExceptionsBetween(required string fromDate, required string toDate) output="false" {
	var exceptions = [];
	var rows = queryExecute("
		SELECT ExceptionDate, LocationOptionRef, Closed, Kind, StartTime, EndTime FROM AvailabilityException
		WHERE BlogRef = :blogId AND ExceptionDate >= :fromDate AND ExceptionDate <= :toDate
	", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, fromDate = { value = arguments.fromDate, cfsqltype = "cf_sql_varchar" }, toDate = { value = arguments.toDate, cfsqltype = "cf_sql_varchar" } });
	cfloop(query="rows") {
		arrayAppend(exceptions, { date: rows.ExceptionDate, locationOptionId: val(rows.LocationOptionRef), closed: isTrue(rows.Closed, true), kind: exceptionKind(rows.Kind, rows.Closed), start: valueOrEmpty(rows.StartTime), end: valueOrEmpty(rows.EndTime) });
	}
	return exceptions;
}

private array function getActiveBookingsBetween(required string fromDate, required string toDate, numeric excludeBookingId="0") output="false" hint="The bookings that take up time between two dates: confirmed, waiting for approval, or held for payment until the hold expires." {
	var booked = [];
	var rows = queryExecute("
		SELECT BookingId, BookingTypeRef, LocationOptionRef, StartLocal, EndLocal, PartySize, BufferBeforeMinutes, BufferAfterMinutes, Status, HoldExpiresAt
		FROM Booking
		WHERE BlogRef = :blogId AND StartLocal >= :fromLocal AND StartLocal <= :toLocal AND Status IN ('confirmed', 'pending', 'held')
	", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, fromLocal = { value = arguments.fromDate & " 00:00", cfsqltype = "cf_sql_varchar" }, toLocal = { value = arguments.toDate & " 23:59", cfsqltype = "cf_sql_varchar" } });
	cfloop(query="rows") {
		// A hold for payment that has run out no longer counts.
		if (not (isDate(rows.HoldExpiresAt) and rows.HoldExpiresAt lt now()) and rows.BookingId neq arguments.excludeBookingId) {
			arrayAppend(booked, {
				bookingTypeId: val(rows.BookingTypeRef),
				locationOptionId: val(rows.LocationOptionRef),
				startLocal: rows.StartLocal,
				startMinutes: timeToMinutes(right(rows.StartLocal, 5)),
				endMinutes: left(rows.EndLocal, 10) eq left(rows.StartLocal, 10) ? timeToMinutes(right(rows.EndLocal, 5)) : 1440,
				partySize: max(val(rows.PartySize), 1),
				bufferBeforeMinutes: val(rows.BufferBeforeMinutes),
				bufferAfterMinutes: val(rows.BufferAfterMinutes)
			});
		}
	}
	return booked;
}

public struct function createBooking(required struct bookingType hint="As getBookingType() returns it.", required numeric locationOptionId, required string startLocal hint="yyyy-mm-dd HH:mm in the blog's time zone.", required numeric partySize, required string name, required string email, required string phone, string visitorTimeZone="", struct intakeValues={} hint="Checked answers (WebForms.validateSubmission's values), when the type asks questions.", numeric postId="0") output="false" hint="Books a time, after checking it is still free. The caller holds a lock around this (ProxyController's submitBooking), so two visitors can't take the same time. Returns { success, errors: { field: message }, message, bookingId, status }." {
	var t = arguments.bookingType;
	var result = { success: false, errors: {}, message: "", bookingId: 0, status: "" };
	var meetLocation = application.locations.getLocation(arguments.locationOptionId);
	var slots = [];
	var slot = "";
	var found = "";
	var party = t.bookingMode eq "group" ? max(int(arguments.partySize), 1) : 1;
	var startMinutes = 0;
	var amount = 0;
	var submissionId = 0;
	var entity = "";
	var zoneId = application.blog.getBlogTimeZoneId();
	var plan = "";

	if (not arrayFind(t.locationIds, arguments.locationOptionId) or structIsEmpty(meetLocation) or not meetLocation.active) {
		result.message = application.blog.t("booking.error.whereAgain");
		return result;
	}
	if (not reFind("^\d{4}-\d{2}-\d{2} ([01]\d|2[0-3]):[0-5]\d$", arguments.startLocal)) {
		result.message = application.blog.t("booking.error.timeAgain");
		return result;
	}
	if (not len(trim(arguments.name))) {result.errors["name"] = application.blog.t("booking.error.name");}
	if (not isValid("email", trim(arguments.email))) {result.errors["email"] = application.blog.t("booking.error.email");}
	if (meetLocation.kind eq "phone" and meetLocation.phoneDirection eq "weCall" and not reFind("^[0-9+().\-\s]{5,50}$", trim(arguments.phone))) {
		result.errors["phone"] = application.blog.t("booking.error.phoneNeeded");
	} else if (len(trim(arguments.phone)) and not reFind("^[0-9+().\-\s]{5,50}$", trim(arguments.phone))) {
		result.errors["phone"] = application.blog.t("booking.error.phone");
	}
	if (t.bookingMode eq "group" and (party lt 1 or party gt t.groupSize)) {
		result.errors["partySize"] = application.blog.t("booking.error.people");
	}
	if (not structIsEmpty(result.errors)) {
		return result;
	}

	// Is the time still free, with room for everyone?
	slots = getSlots(t, arguments.locationOptionId, left(arguments.startLocal, 10), left(arguments.startLocal, 10));
	for (slot in slots) {
		if (slot.local eq arguments.startLocal) {found = slot;break;}
	}
	if (not isStruct(found)) {
		result.message = application.blog.t("booking.error.taken");
		// The page then shows the free times again, whatever the language of the message.
		result.taken = true;
		return result;
	}
	if (found.spotsLeft lt party) {
		result.message = application.blog.t("booking.error.placesLeft", { count: found.spotsLeft });
		return result;
	}

	startMinutes = timeToMinutes(right(arguments.startLocal, 5));
	amount = t.price * (t.pricingUnit eq "perPerson" ? party : 1);
	// Paid online (2026-10-15): the time is held while the visitor pays on Stripe, and confirmed by the payment webhook.
	plan = getPaymentPlan(t, amount);
	// The intake answers are kept as a submission of the type's form, so they show under Forms > Submissions too.
	if (t.webFormId gt 0 and not structIsEmpty(arguments.intakeValues)) {
		submissionId = application.webForms.saveSubmission(application.webForms.getForm(webFormId = t.webFormId), arguments.intakeValues, arguments.postId, {}, false);
	}
	transaction {
		entity = entityNew("Booking");
		entity.setBlogRef(application.BlogDbObj.getBlogId());
		entity.setBookingTypeRef(t.bookingTypeId);
		entity.setLocationOptionRef(arguments.locationOptionId);
		entity.setStartLocal(arguments.startLocal);
		entity.setEndLocal(left(arguments.startLocal, 10) & " " & minutesToTime(min(startMinutes + t.durationMinutes, 1439)));
		entity.setTimeZone(zoneId);
		entity.setStartUtc(found.utc);
		entity.setVisitorTimeZone(left(reReplace(arguments.visitorTimeZone, "[^A-Za-z0-9_/+\-]", "", "all"), 64));
		entity.setBufferBeforeMinutes(t.bufferBeforeMinutes);
		entity.setBufferAfterMinutes(t.bufferAfterMinutes);
		entity.setPartySize(party);
		entity.setName(left(trim(arguments.name), 255));
		entity.setEmail(left(trim(arguments.email), 255));
		entity.setPhone(left(trim(arguments.phone), 50));
		entity.setWebFormSubmissionRef(submissionId);
		if (plan.online) {
			// Held for the visitor while they pay; released if no payment arrives (see expireHeldBooking).
			entity.setStatus("held");
			entity.setPaymentStatus("pending");
			entity.setPaymentChoice(plan.purpose);
			entity.setHoldExpiresAt(dateAdd("n", variables.holdMinutes + 3, now()));
		} else {
			entity.setStatus(t.requiresApproval ? "pending" : "confirmed");
			// No online payment: a price is paid outside the blog.
			entity.setPaymentStatus("none");
			entity.setPaymentChoice(amount gt 0 ? "full" : "");
		}
		entity.setAmountTotal(javacast("bigdecimal", amount));
		entity.setAmountPaid(javacast("bigdecimal", 0));
		entity.setBalanceDue(javacast("bigdecimal", amount));
		entity.setCurrency(application.payments.getCurrency());
		entity.setManageToken(lCase(hash(createUUID() & rand("SHA1PRNG") & getTickCount(), "SHA-256")));
		entity.setNotes("");
		entity.setPostRef(arguments.postId);
		entity.setReminderSent(false);
		entity.setCreated(now());
		entity.setDate(now());
		entitySave(entity);
	}
	if (t.reminderHours gt 0) {
		ensureReminderTask();
	}
	result.success = true;
	result.bookingId = entity.getBookingId();
	result.status = entity.getStatus();
	result.paymentRequired = plan.online;
	result.paymentPurpose = plan.purpose;
	result.amountDueNow = plan.dueNow;
	result.manageToken = entity.getManageToken();
	// Admin notifications (2026-11-16, owner): a new booking. One held for payment is told when the payment confirms it.
	if (entity.getStatus() neq "held") {
		tellAdmins(entity, t);
	}
	// A booking confirmed at once (no approval, not paid online) gives its member group now (step 7).
	if (result.success ?: false) {syncMemberGroups(arguments.email);}
	return result;
}

private void function tellAdmins(required any entity, required struct bookingType) output="false" hint="A new booking as an admin notification (blog.cfc adminActivity, 2026-11-16): who, which type, when, and whether it waits for approval. Never stops the booking." {
	var when = "";
	try {
		when = valueOrEmpty(arguments.entity.getStartLocal());
		if (isDate(when)) {when = dateFormat(when, "mmm d") & ", " & timeFormat(when, "h:mm tt");}
		application.blog.visitors.adminActivity({ "kind": "booking", "name": left(valueOrEmpty(arguments.entity.getName()), 80),
			"what": left(arguments.bookingType.name ?: "", 120), "when": when, "pending": arguments.entity.getStatus() eq "pending" });
	} catch (any cfcatch) {}
}

//  ********************************************************************************************************************
// 	Paying online (2026-10-15). A priced booking type is paid on Stripe when Blog Options > Payments has the keys for the
// 	current mode; otherwise the price is shown and paid outside the blog, as before.
// *********************************************************************************************************************

public struct function getPaymentPlan(required struct bookingType, required any amount hint="The full price for this booking.") output="false" hint="What a booking costs now: { online, purpose (full or deposit), dueNow }. online is false for free types, or when Stripe isn't set up." {
	var t = arguments.bookingType;
	var plan = { online: false, purpose: "", dueNow: 0 };
	var deposit = 0;
	if (val(arguments.amount) lte 0 or not listFind("full,deposit,visitorChooses", t.paymentOption) or not application.payments.getStatus().ready) {
		return plan;
	}
	plan.online = true;
	plan.purpose = "full";
	plan.dueNow = val(arguments.amount);
	if (t.paymentOption eq "deposit") {
		deposit = t.depositIsPercent ? round(val(arguments.amount) * t.depositAmount) / 100 : t.depositAmount;
		if (deposit gt 0 and deposit lt val(arguments.amount)) {
			plan.purpose = "deposit";
			plan.dueNow = deposit;
		}
	}
	return plan;
}

public numeric function getRefundOnCancel(required struct booking) output="false" hint="What a client gets back if they cancel now: everything paid online when it's at least the type's RefundHours before the start, otherwise 0." {
	var b = arguments.booking;
	var totals = "";
	var startInstant = "";
	if (structIsEmpty(b.bookingType) or b.bookingType.refundHours lte 0 or not len(b.startUtc)) {
		return 0;
	}
	totals = application.payments.getPaymentTotals(b.bookingId);
	if (totals.refundable lte 0) {
		return 0;
	}
	try {
		startInstant = createObject("java", "java.time.Instant").parse(b.startUtc);
		if (startInstant.minusSeconds(javacast("long", b.bookingType.refundHours * 3600)).isBefore(createObject("java", "java.time.Instant").now())) {
			return 0;
		}
	} catch (any cfcatch) {return 0;}
	return totals.refundable;
}

public void function refreshPaymentStatus(required numeric bookingId) output="false" hint="Sets a booking's PaymentStatus from its payments after a refund: refunded or partlyRefunded." {
	var totals = application.payments.getPaymentTotals(arguments.bookingId);
	var entity = entityLoadByPK("Booking", javacast("int", arguments.bookingId));
	if (isNull(entity) or totals.refunded lte 0) {
		return;
	}
	transaction {
		entity.setPaymentStatus(totals.refunded gte totals.paid ? "refunded" : "partlyRefunded");
		entity.setDate(now());
		entitySave(entity);
	}
}

public boolean function canPayBalanceOnline(required struct booking) output="false" hint="Whether the client can pay what's left online: a deposit booking, confirmed, its type set to collect the rest online, and Stripe set up." {
	var b = arguments.booking;
	return b.balanceDue gt 0 and b.paymentStatus eq "depositPaid" and b.status eq "confirmed"
		and not structIsEmpty(b.bookingType) and b.bookingType.balanceCollection eq "online" and application.payments.getStatus().ready;
}

public string function getPayBalanceUrl(required struct booking, string language="") output="false" hint="The client's link to pay what's left (it opens Stripe's payment page for the balance)." {
	return application.blog.getVisitorLink("payBalance=" & arguments.booking.manageToken, arguments.language);
}

public boolean function applyBalancePayment(required numeric bookingId, any amount="0" hint="0 = whatever is still owed.") output="false" hint="Records what's left as paid: online (a verified webhook) or in person (the owner). Returns true when there was something owing." {
	var entity = entityLoadByPK("Booking", javacast("int", arguments.bookingId));
	var owed = 0;
	var paid = 0;
	if (isNull(entity) or valueOrEmpty(entity.getBlogRef()) neq application.BlogDbObj.getBlogId()) {
		return false;
	}
	owed = val(valueOrEmpty(entity.getBalanceDue()));
	if (owed lte 0) {
		return false;
	}
	paid = val(arguments.amount) gt 0 ? min(val(arguments.amount), owed) : owed;
	transaction {
		entity.setAmountPaid(javacast("bigdecimal", val(valueOrEmpty(entity.getAmountPaid())) + paid));
		entity.setBalanceDue(javacast("bigdecimal", round((owed - paid) * 100) / 100));
		if (owed - paid lte 0) {
			entity.setPaymentStatus("paid");
		}
		entity.setDate(now());
		entitySave(entity);
	}
	return true;
}

public string function getPaymentNote(required struct bookingType) output="false" hint="What clients read next to the price: eg. '$25.00 deposit when booking' or 'Paid at the session'. Empty for full online payment and free types." {
	var plan = getPaymentPlan(arguments.bookingType, arguments.bookingType.price);
	if (plan.online and plan.purpose eq "deposit") {
		return application.blog.t("booking.error.deposit", { price: application.payments.formatMoney(plan.dueNow) });
	}
	if (arguments.bookingType.price gt 0 and not plan.online) {
		return application.blog.t("booking.error.atSession");
	}
	return "";
}

public struct function confirmPaidBooking(required numeric bookingId, required amountPaid) output="false" hint="Called for a verified payment webhook: confirms a held booking (or sends it for approval). Returns { changed, status }. A booking that isn't held is left alone, so a repeated webhook does nothing." {
	var result = { changed: false, status: "" };
	var entity = "";
	var t = "";
	var paid = 0;
	lock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20" {
		entity = entityLoadByPK("Booking", javacast("int", arguments.bookingId));
		if (isNull(entity) or valueOrEmpty(entity.getBlogRef()) neq application.BlogDbObj.getBlogId()) {
			return result;
		}
		result.status = valueOrEmpty(entity.getStatus());
		if (not listFind("held,expired", result.status)) {
			return result;
		}
		t = getBookingType(bookingTypeId = val(entity.getBookingTypeRef()));
		paid = val(arguments.amountPaid);
		transaction {
			entity.setStatus(not structIsEmpty(t) and t.requiresApproval ? "pending" : "confirmed");
			entity.setPaymentStatus(entity.getPaymentChoice() eq "deposit" ? "depositPaid" : "paid");
			entity.setAmountPaid(javacast("bigdecimal", paid));
			entity.setBalanceDue(javacast("bigdecimal", max(val(valueOrEmpty(entity.getAmountTotal())) - paid, 0)));
			entity.setDate(now());
			entitySave(entity);
		}
		result.changed = true;
		result.status = entity.getStatus();
	}
	// Admin notifications: a booking held for payment is now booked.
	if (result.changed) {
		tellAdmins(entity, structIsEmpty(t) ? { name: "" } : t);
	}
	// Paid online: now it counts for its member group (step 7).
	if (result.success ?: false) {
		try {syncMemberGroups(getBooking(arguments.bookingId).email);} catch (any cfcatch) {}
	}
	return result;
}

public boolean function expireHeldBooking(required numeric bookingId) output="false" hint="Releases a booking that was held for payment (the visitor went back, or the checkout expired). Returns true when it was held." {
	var entity = entityLoadByPK("Booking", javacast("int", arguments.bookingId));
	if (isNull(entity) or valueOrEmpty(entity.getStatus()) neq "held" or valueOrEmpty(entity.getBlogRef()) neq application.BlogDbObj.getBlogId()) {
		return false;
	}
	transaction {
		entity.setStatus("expired");
		entity.setPaymentStatus("expired");
		entity.setDate(now());
		entitySave(entity);
	}
	return true;
}

//  ********************************************************************************************************************
// 	Managing bookings (2026-10-14): reading them for the admin list and the visitor's own page, changing their status,
// 	moving them, and the emails. The visitor's link ("Cancel or change this booking") is the blog's address with
// 	?manageBooking=<ManageToken>; assets/js/bookings.js shows their booking there.
// *********************************************************************************************************************

public struct function getBooking(bookingId="0", string manageToken="") output="false" hint="One booking of this blog, by id or by its manage token, with its type, location and intake answers. Empty struct when there is none." {
	var found = [];
	var e = "";
	var b = {};
	var answers = [];
	var webForm = "";
	var values = {};
	var field = "";
	var submission = "";
	if (isNumeric(arguments.bookingId) and arguments.bookingId gt 0) {
		found = ormExecuteQuery("FROM Booking WHERE BookingId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.bookingId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	} else if (reFind("^[a-f0-9]{64}$", arguments.manageToken)) {
		found = ormExecuteQuery("FROM Booking WHERE ManageToken = :token AND BlogRef = :blogId", { token = arguments.manageToken, blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	}
	if (not arrayLen(found)) {
		return b;
	}
	e = found[1];
	b = {
		bookingId: e.getBookingId(),
		bookingTypeId: intOr(e.getBookingTypeRef(), 0),
		locationOptionId: intOr(e.getLocationOptionRef(), 0),
		startLocal: valueOrEmpty(e.getStartLocal()),
		endLocal: valueOrEmpty(e.getEndLocal()),
		timeZone: valueOrEmpty(e.getTimeZone()),
		startUtc: valueOrEmpty(e.getStartUtc()),
		visitorTimeZone: valueOrEmpty(e.getVisitorTimeZone()),
		partySize: intOr(e.getPartySize(), 1),
		name: valueOrEmpty(e.getName()),
		email: valueOrEmpty(e.getEmail()),
		phone: valueOrEmpty(e.getPhone()),
		status: valueOrEmpty(e.getStatus()),
		paymentStatus: valueOrEmpty(e.getPaymentStatus()),
		amountTotal: isNull(e.getAmountTotal()) ? 0 : val(e.getAmountTotal()),
		balanceDue: isNull(e.getBalanceDue()) ? 0 : val(e.getBalanceDue()),
		amountPaid: isNull(e.getAmountPaid()) ? 0 : val(e.getAmountPaid()),
		amountRefunded: application.payments.getPaymentTotals(e.getBookingId()).refunded,
		paymentChoice: valueOrEmpty(e.getPaymentChoice()),
		currency: valueOrEmpty(e.getCurrency()),
		manageToken: valueOrEmpty(e.getManageToken()),
		notes: valueOrEmpty(e.getNotes()),
		postId: intOr(e.getPostRef(), 0),
		reminderSent: isTrue(e.getReminderSent()),
		created: e.getCreated(),
		bookingType: getBookingType(bookingTypeId = intOr(e.getBookingTypeRef(), 0)),
		location: application.locations.getLocation(intOr(e.getLocationOptionRef(), 0)),
		answers: []
	};
	// The intake answers, under their questions, in the form's order.
	if (intOr(e.getWebFormSubmissionRef(), 0) gt 0 and not structIsEmpty(b.bookingType) and b.bookingType.webFormId gt 0) {
		submission = queryExecute("SELECT ValuesJson FROM WebFormSubmission WHERE WebFormSubmissionId = :id", { id = { value = e.getWebFormSubmissionRef(), cfsqltype = "cf_sql_integer" } });
		webForm = application.webForms.getForm(webFormId = b.bookingType.webFormId);
		if (submission.recordCount and not structIsEmpty(webForm)) {
			try {
				values = deserializeJSON(submission.ValuesJson);
			} catch (any cfcatch) {values = {};}
			for (field in webForm.fields) {
				if (isStruct(values) and structKeyExists(values, field.fieldName) and isSimpleValue(values[field.fieldName]) and len(values[field.fieldName])) {
					arrayAppend(b.answers, { "label": field.label, "value": values[field.fieldName] });
				}
			}
		}
	}
	return b;
}

public array function getBookingsForCalendar(required string fromDate hint="yyyy-mm-dd", required string toDate hint="yyyy-mm-dd") output="false" hint="The bookings that take up time between two dates, for the admin calendar (2026-10-15): [{ bookingId, startLocal, endLocal, time, name, typeName, locationLabel, status }]." {
	var list = [];
	var rows = queryExecute("SELECT b.BookingId, b.StartLocal, b.EndLocal, b.Name, b.Status, t.Name AS TypeName, l.Label AS LocationLabel
		FROM Booking b LEFT JOIN BookingType t ON t.BookingTypeId = b.BookingTypeRef LEFT JOIN LocationOption l ON l.LocationOptionId = b.LocationOptionRef
		WHERE b.BlogRef = :blogId AND b.StartLocal >= :fromLocal AND b.StartLocal <= :toLocal AND b.Status IN ('confirmed', 'pending', 'held', 'completed', 'noShow')
			AND NOT (b.Status = 'held' AND b.HoldExpiresAt < :now)
		ORDER BY b.StartLocal",
		{ now = { value = now(), cfsqltype = "cf_sql_timestamp" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, fromLocal = { value = arguments.fromDate & " 00:00", cfsqltype = "cf_sql_varchar" }, toLocal = { value = arguments.toDate & " 23:59", cfsqltype = "cf_sql_varchar" } });
	cfloop(query="rows") {
		arrayAppend(list, {
			"bookingId": rows.BookingId,
			"startLocal": rows.StartLocal,
			"endLocal": rows.EndLocal,
			"time": timeFormat(createTime(val(mid(rows.StartLocal, 12, 2)), val(right(rows.StartLocal, 2)), 0), "h:mm tt"),
			"name": valueOrEmpty(rows.Name),
			"typeName": valueOrEmpty(rows.TypeName),
			"locationLabel": valueOrEmpty(rows.LocationLabel),
			"status": valueOrEmpty(rows.Status)
		});
	}
	return list;
}

public array function getBookingsForList(string range="upcoming") output="false" hint="This blog's bookings for the admin list: upcoming (from today, earliest first), past (latest first) or all." {
	var list = [];
	var today = dateFormat(application.blog.blogNow(), "yyyy-mm-dd") & " 00:00";
	var sql = "SELECT b.BookingId, b.StartLocal, b.EndLocal, b.Name, b.Email, b.Phone, b.PartySize, b.Status, b.AmountTotal, b.BalanceDue, t.Name AS TypeName, l.Label AS LocationLabel
		FROM Booking b LEFT JOIN BookingType t ON t.BookingTypeId = b.BookingTypeRef LEFT JOIN LocationOption l ON l.LocationOptionId = b.LocationOptionRef
		WHERE b.BlogRef = :blogId";
	var rows = "";
	if (arguments.range eq "past") {
		sql = sql & " AND b.StartLocal < :today ORDER BY b.StartLocal DESC";
	} else if (arguments.range eq "all") {
		sql = sql & " AND (b.StartLocal >= :today OR b.StartLocal < :today) ORDER BY b.StartLocal DESC";
	} else {
		sql = sql & " AND b.StartLocal >= :today ORDER BY b.StartLocal";
	}
	rows = queryExecute(sql, { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, today = { value = today, cfsqltype = "cf_sql_varchar" } });
	cfloop(query="rows") {
		arrayAppend(list, {
			bookingId: rows.BookingId, startLocal: rows.StartLocal, endLocal: rows.EndLocal, name: rows.Name, email: rows.Email,
			phone: valueOrEmpty(rows.Phone), partySize: val(rows.PartySize), status: rows.Status,
			amountTotal: val(rows.AmountTotal), balanceDue: val(rows.BalanceDue),
			typeName: valueOrEmpty(rows.TypeName), locationLabel: valueOrEmpty(rows.LocationLabel)
		});
	}
	return list;
}

public boolean function setStatus(required numeric bookingId, required string status) output="false" hint="Changes a booking's status: confirmed (approve), cancelled, completed or noShow. A cancelled booking frees its time." {
	var found = ormExecuteQuery("FROM Booking WHERE BookingId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.bookingId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (not arrayLen(found) or not listFind("confirmed,cancelled,completed,noShow", arguments.status)) {
		return false;
	}
	transaction {
		found[1].setStatus(arguments.status);
		found[1].setDate(now());
		entitySave(found[1]);
	}
	// Approved, cancelled, completed: the member groups it gives follow (step 7).
	syncMemberGroups(valueOrEmpty(found[1].getEmail()));
	return true;
}

public boolean function saveNotes(required numeric bookingId, required string notes) output="false" hint="The owner's private notes on a booking." {
	var found = ormExecuteQuery("FROM Booking WHERE BookingId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.bookingId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (not arrayLen(found)) {
		return false;
	}
	transaction {
		found[1].setNotes(left(trim(replace(arguments.notes, chr(13), "", "all")), 2000));
		entitySave(found[1]);
	}
	return true;
}

public boolean function canChange(required struct booking) output="false" hint="Whether the visitor can still cancel or move a booking: it is confirmed or waiting for approval, and hasn't started." {
	return listFind("confirmed,pending", arguments.booking.status) and arguments.booking.startLocal gt dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd HH:nn");
}

public struct function rescheduleBooking(required numeric bookingId, required string startLocal) output="false" hint="Moves a booking to another free time of the same type and way to meet. The caller holds the bookings lock. Returns { success, message }." {
	var result = { success: false, message: "" };
	var b = getBooking(bookingId = arguments.bookingId);
	var slot = "";
	var found = "";
	var entity = "";
	var startMinutes = 0;
	if (structIsEmpty(b) or structIsEmpty(b.bookingType) or not canChange(b)) {
		result.message = application.blog.t("booking.cantChange");
		return result;
	}
	if (not reFind("^\d{4}-\d{2}-\d{2} ([01]\d|2[0-3]):[0-5]\d$", arguments.startLocal)) {
		result.message = application.blog.t("booking.error.timeAgain");
		return result;
	}
	for (slot in getSlots(b.bookingType, b.locationOptionId, left(arguments.startLocal, 10), left(arguments.startLocal, 10), b.bookingId)) {
		if (slot.local eq arguments.startLocal) {found = slot;break;}
	}
	if (not isStruct(found) or found.spotsLeft lt b.partySize) {
		result.message = application.blog.t("booking.error.taken");
		return result;
	}
	startMinutes = timeToMinutes(right(arguments.startLocal, 5));
	transaction {
		entity = entityLoadByPK("Booking", b.bookingId);
		entity.setStartLocal(arguments.startLocal);
		entity.setEndLocal(left(arguments.startLocal, 10) & " " & minutesToTime(min(startMinutes + b.bookingType.durationMinutes, 1439)));
		entity.setStartUtc(found.utc);
		entity.setTimeZone(application.blog.getBlogTimeZoneId());
		entity.setReminderSent(false);
		entity.setDate(now());
		entitySave(entity);
	}
	result.success = true;
	// Moved: access that runs to its end moves with it (step 7).
	if (result.success ?: false) {
		try {syncMemberGroups(getBooking(arguments.bookingId).email);} catch (any cfcatch) {}
	}
	return result;
}

//  ********************************************************************************************************************
// 	Emails (2026-10-14). The visitor sees times in their own time zone (the one they booked in), the owner in the blog's.
// *********************************************************************************************************************

public void function sendBookingEmails(required numeric bookingId, required string event, string ownerMessage="" hint="A note from the owner to the visitor, eg. why it was cancelled.") output="false" hint="Sends the emails for something that happened to a booking. event: booked, approved, cancelledByVisitor, cancelledByOwner, rescheduled or reminder. Mail errors are logged, never shown to the visitor." {
	var b = getBooking(bookingId = arguments.bookingId);
	var ownerAddress = application.BlogDbObj.getBlogEmail();
	var blogTitle = application.BlogDbObj.getBlogTitle();
	var typeName = "";
	var visitorSubject = "";
	var visitorIntro = "";
	// The visitor's emails are in the language they booked in (5.35), the owner's in the admin's.
	var language = application.blog.visitorLanguage("booking", arguments.bookingId);
	var visitorType = "";
	var said = function(required string key, struct values={}) { return application.blog.t(arguments.key, arguments.values, language); };
	var ownerSubject = "";
	var ownerIntro = "";
	var showManageLink = false;
	// A calendar (.ics) file (2026-10-15): "add", "cancel" or none, for each side.
	var visitorCalendar = "";
	var ownerCalendar = "";
	if (structIsEmpty(b)) {
		return;
	}
	typeName = structIsEmpty(b.bookingType) ? "Booking" : b.bookingType.name;
	visitorType = structIsEmpty(b.bookingType) ? said("booking.booking") : b.bookingType.name;
	switch (arguments.event) {
		case "booked":
			if (b.status eq "pending") {
				visitorSubject = said("email.bookingRequestSubject", { booking: visitorType });
				visitorIntro = said("email.bookingRequest");
				ownerSubject = "Booking request to approve: " & typeName & " with " & b.name;
				ownerIntro = "A new booking is waiting for your approval. Approve or cancel it under Bookings in the admin site.";
			} else {
				visitorSubject = said("email.bookingConfirmedSubject", { booking: visitorType });
				visitorIntro = said("email.bookingConfirmed");
				ownerSubject = "New booking: " & typeName & " with " & b.name;
				ownerIntro = "You have a new booking.";
			}
			showManageLink = true;
			visitorCalendar = "add";
			ownerCalendar = "add";
		break;
		case "approved":
			visitorSubject = said("email.bookingConfirmedSubject", { booking: visitorType });
			visitorIntro = said("email.bookingApproved");
			showManageLink = true;
			visitorCalendar = "add";
		break;
		case "cancelledByVisitor":
			visitorSubject = said("email.bookingCancelledSubject", { booking: visitorType });
			visitorIntro = said("email.bookingCancelled");
			ownerSubject = "Booking cancelled: " & typeName & " with " & b.name;
			ownerIntro = b.name & " cancelled this booking. The time is free again.";
			visitorCalendar = "cancel";
			ownerCalendar = "cancel";
		break;
		case "cancelledByOwner":
			visitorSubject = said("email.bookingCancelledSubject", { booking: visitorType });
			visitorIntro = said("email.bookingCancelledByOwner");
			visitorCalendar = "cancel";
		break;
		case "rescheduled":
			visitorSubject = said("email.bookingMovedSubject", { booking: visitorType });
			visitorIntro = said("email.bookingMoved");
			ownerSubject = "Booking moved: " & typeName & " with " & b.name;
			ownerIntro = b.name & " moved this booking to the time below.";
			showManageLink = true;
			visitorCalendar = "add";
			ownerCalendar = "add";
		break;
		case "balancePaid":
			visitorSubject = said("email.bookingPaidSubject", { booking: visitorType });
			visitorIntro = said("email.bookingPaid");
			ownerSubject = "Paid in full: " & typeName & " with " & b.name;
			ownerIntro = b.name & " paid the rest online.";
			showManageLink = true;
		break;
		case "reminder":
			visitorSubject = said("email.bookingReminderSubject", { booking: visitorType });
			visitorIntro = said("email.bookingReminder");
			showManageLink = true;
		break;
		default:
			return;
	}
	// Each email on its own, so a problem with the visitor's address never stops the owner hearing about the booking.
	try {
		if (len(visitorSubject) and isValid("email", b.email)) {
			// New and approved bookings invite them to create an account (Members.cfc invitationHtml, 2026-10-17).
			sendOneEmail(b.email, visitorSubject & " - " & blogTitle, visitorSubject, visitorIntro, bookingDetailsHtml(b, false, arguments.ownerMessage, language) & (showManageLink and canPayBalanceOnline(b) ? '<p style="clear: both;"><a href="' & encodeForHtmlAttribute(getPayBalanceUrl(b, language)) & '">' & encodeForHtml(said("email.bookingPayRest", { amount: application.payments.formatMoney(b.balanceDue, b.currency) })) & '</a></p>' : "") & (listFind("booked,approved", arguments.event) and structKeyExists(application, "members") ? application.members.invitationHtml(b.email, language) : ""), showManageLink ? getManageUrl(b, language) : "", false, len(visitorCalendar) ? buildIcs(b, false, visitorCalendar eq "cancel", language) : "", language);
		}
	} catch (any cfcatch) {
		cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Booking #arguments.bookingId# (#arguments.event#): the email to the visitor could not be sent: #cfcatch.message#");
	}
	try {
		if (len(ownerSubject) and isValid("email", ownerAddress)) {
			sendOneEmail(ownerAddress, ownerSubject, ownerSubject, ownerIntro, bookingDetailsHtml(b, true, ""), "", true, len(ownerCalendar) ? buildIcs(b, true, ownerCalendar eq "cancel") : "");
		}
	} catch (any cfcatch) {
		cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Booking #arguments.bookingId# (#arguments.event#): the email to the owner could not be sent: #cfcatch.message#");
	}
}

private void function sendOneEmail(required string to, required string subject, required string title, required string intro, required string detailsHtml, required string manageUrl, required boolean toOwner, string icsContent="", string language="" hint="The visitor's; empty for the owner's email.") output="false" {
	var renderer = createObject("component", application.rendererComponentPath);
	var utils = createObject("component", application.utilsComponentPath);
	var emailBody = renderer.renderEmail(
		email = arguments.to,
		emailTitle = arguments.title,
		emailDesc = arguments.intro,
		emailBody = arguments.detailsHtml,
		callToActionText = len(arguments.manageUrl) ? application.blog.t("email.bookingChange", {}, arguments.language) : "",
		callToActionLink = arguments.manageUrl,
		language = arguments.language
	);
	// Not copied to the blog's CC address: a visitor's email is theirs, and the owner gets their own notice.
	utils.mail(to = arguments.to, subject = arguments.subject, body = emailBody, cc = "", attachmentName = len(arguments.icsContent) ? "booking.ics" : "", attachmentContent = arguments.icsContent, attachmentType = "text/calendar; charset=utf-8");
}

public string function buildIcs(required struct booking, boolean forOwner="false", boolean cancelled="false", string language="") output="false" hint="A booking as an iCalendar (.ics) file (2026-10-15). The UID stays the same for the booking, and SEQUENCE grows each time, so a moved or cancelled booking updates the calendar entry already there instead of adding another." {
	var event = buildIcsEvent(arguments.booking, arguments.forOwner, arguments.cancelled, arguments.language);
	if (not arrayLen(event)) {
		return "";
	}
	return icsCalendar(event, "");
}

private string function icsCalendar(required array eventLines, required string calendarName) output="false" hint="VEVENT lines wrapped in a VCALENDAR, folded, with CRLF line ends." {
	var CRLF = chr(13) & chr(10);
	var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Galaxie Blog//Bookings//EN", "CALSCALE:GREGORIAN", "METHOD:PUBLISH"];
	var line = "";
	var result = "";
	if (len(arguments.calendarName)) {
		arrayAppend(lines, "X-WR-CALNAME:" & icsText(arguments.calendarName));
		// Ask calendar apps to check again every hour (many check less often anyway).
		arrayAppend(lines, "REFRESH-INTERVAL;VALUE=DURATION:PT1H");
		arrayAppend(lines, "X-PUBLISHED-TTL:PT1H");
	}
	for (line in arguments.eventLines) {arrayAppend(lines, line);}
	arrayAppend(lines, "END:VCALENDAR");
	for (line in lines) {
		result = result & icsFold(line) & CRLF;
	}
	return result;
}

//  ********************************************************************************************************************
// 	The private bookings feed (2026-10-15): a secret calendar address the owner subscribes to in Google Calendar, Outlook or
// 	Apple Calendar (api/bookingsFeed.cfm?key=...). The key is kept in galaxie.ini.cfm ([bookings] feedKey); making a
// 	new one stops the old address working.
// *********************************************************************************************************************

public string function getFeedKey() output="false" hint="The feed's secret key, made on first use." {
	var key = getProfileString(application.blogIniPath, "bookings", "feedKey");
	if (not reFind("^[a-f0-9]{64}$", key)) {
		key = newFeedKey();
	}
	return key;
}

public string function newFeedKey() output="false" hint="Makes a new secret key; the old feed address stops working." {
	var key = lCase(hash(createUUID() & rand("SHA1PRNG") & getTickCount(), "SHA-256"));
	setProfileString(application.blogIniPath, "bookings", "feedKey", key);
	if (getProfileString(application.blogIniPath, "bookings", "feedKey") neq key) {
		throw(message="The feed address couldn't be saved: galaxie.ini.cfm can't be written.");
	}
	return key;
}

public string function getFeedUrl() output="false" {
	return application.blogHostUrl & "/api/bookingsFeed.cfm?key=" & getFeedKey();
}

public string function buildFeed() output="false" hint="The owner's bookings as one calendar: from 30 days ago on, confirmed ones and (as tentative) ones waiting for approval." {
	var events = [];
	var line = "";
	var b = "";
	var since = dateFormat(dateAdd("d", -30, application.blog.blogNow()), "yyyy-mm-dd") & " 00:00";
	var rows = queryExecute("SELECT BookingId FROM Booking WHERE BlogRef = :blogId AND StartLocal >= :since AND Status IN ('confirmed', 'pending', 'completed', 'noShow') ORDER BY StartLocal",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, since = { value = since, cfsqltype = "cf_sql_varchar" } });
	cfloop(query="rows") {
		b = getBooking(bookingId = rows.BookingId);
		if (not structIsEmpty(b)) {
			for (line in buildIcsEvent(b, true, false)) {arrayAppend(events, line);}
		}
	}
	return icsCalendar(events, "Bookings - " & application.BlogDbObj.getBlogTitle());
}

public array function buildIcsEvent(required struct booking, boolean forOwner="false", boolean cancelled="false", string language="" hint="The visitor's; empty is the page's.") output="false" hint="One booking as iCalendar VEVENT lines (2026-10-15), for an email's .ics file or the bookings feed. The UID stays the same for the booking, and SEQUENCE grows each time, so a moved or cancelled booking updates the calendar entry already there instead of adding another." {
	var b = arguments.booking;
	var utcFormat = createObject("java", "java.time.format.DateTimeFormatter").ofPattern("yyyyMMdd'T'HHmmss'Z'").withZone(createObject("java", "java.time.ZoneOffset").UTC);
	var startInstant = "";
	var minutes = structIsEmpty(b.bookingType) ? 60 : b.bookingType.durationMinutes;
	var typeName = structIsEmpty(b.bookingType) ? (arguments.forOwner ? "Booking" : application.blog.t("booking.booking", {}, arguments.language)) : b.bookingType.name;
	var place = "";
	var details = [];
	var lines = [];
	try {
		startInstant = createObject("java", "java.time.Instant").parse(b.startUtc);
	} catch (any cfcatch) {return [];}
	if (not structIsEmpty(b.location)) {
		if (b.location.kind eq "online") {
			place = b.location.onlineLinkMode eq "fixed" and len(b.location.onlineUrl) ? b.location.onlineUrl : b.location.label;
		} else if (b.location.kind eq "phone") {
			place = b.location.label & (b.location.phoneDirection eq "youCall" and len(b.location.phoneNumber) ? " - " & b.location.phoneNumber : "");
		} else {
			place = trim(b.location.venueName & (len(b.location.venueName) and len(b.location.address) ? ", " : "") & reReplace(b.location.address, "[\r\n]+", ", ", "all"));
			if (not len(place)) {place = b.location.label;}
		}
		if (len(b.location.instructions)) {arrayAppend(details, b.location.instructions);}
	}
	if (arguments.forOwner) {
		arrayAppend(details, "Client: " & b.name & " <" & b.email & ">" & (len(b.phone) ? ", " & b.phone : ""));
		if (b.partySize gt 1) {arrayAppend(details, "People: " & b.partySize);}
	} else {
		arrayAppend(details, application.blog.t("email.label", { label: application.blog.t("email.bookingChange", {}, arguments.language) }, arguments.language) & " " & getManageUrl(b, arguments.language));
	}
	arrayAppend(lines, "BEGIN:VEVENT");
	arrayAppend(lines, "UID:booking-" & b.bookingId & "-" & application.BlogDbObj.getBlogId() & "@" & reReplace(application.blogHostUrl, "^https?://([^/:]+).*$", "\1"));
	// Seconds since 2020 always grow, so each email's copy replaces the one before.
	arrayAppend(lines, "SEQUENCE:" & int(dateDiff("s", createDateTime(2020, 1, 1, 0, 0, 0), now())));
	arrayAppend(lines, "DTSTAMP:" & utcFormat.format(createObject("java", "java.time.Instant").now()));
	arrayAppend(lines, "DTSTART:" & utcFormat.format(startInstant));
	arrayAppend(lines, "DTEND:" & utcFormat.format(startInstant.plusSeconds(javacast("long", minutes * 60))));
	arrayAppend(lines, "SUMMARY:" & icsText(arguments.forOwner ? typeName & " - " & b.name : typeName & " - " & application.BlogDbObj.getBlogTitle()));
	if (len(place)) {arrayAppend(lines, "LOCATION:" & icsText(place));}
	if (arrayLen(details)) {arrayAppend(lines, "DESCRIPTION:" & icsText(arrayToList(details, chr(10))));}
	arrayAppend(lines, "STATUS:" & (arguments.cancelled ? "CANCELLED" : (b.status eq "pending" ? "TENTATIVE" : "CONFIRMED")));
	arrayAppend(lines, "END:VEVENT");
	return lines;
}

private string function icsText(required string text) output="false" hint="Text escaped for an iCalendar value." {
	var s = replace(arguments.text, "\", "\\", "all");
	s = replace(s, ";", "\;", "all");
	s = replace(s, ",", "\,", "all");
	s = replace(replace(replace(s, chr(13) & chr(10), chr(10), "all"), chr(13), chr(10), "all"), chr(10), "\n", "all");
	return s;
}

private string function icsFold(required string line) output="false" hint="An iCalendar line folded at 74 characters (lines continue with a space)." {
	var folded = "";
	var rest = arguments.line;
	while (len(rest) gt 74) {
		folded = folded & left(rest, 74) & chr(13) & chr(10) & " ";
		rest = mid(rest, 75, len(rest));
	}
	return folded & rest;
}

public string function getManageUrl(required struct booking, string language="") output="false" hint="The visitor's private link to their booking, where they can cancel or move it." {
	return application.blog.getVisitorLink("manageBooking=" & arguments.booking.manageToken, arguments.language);
}

public string function bookingDetailsHtml(required struct booking, required boolean forOwner, string message="", string language="" hint="The visitor's; empty is the page's. The owner's is always the admin's.") output="false" hint="The details of a booking as HTML for an email or the admin: what, when, where (with the location's details for the visitor), and for the owner the client's details and answers. Every value is encoded here." {
	var b = arguments.booking;
	var zone = arguments.forOwner or not len(b.visitorTimeZone) ? b.timeZone : b.visitorTimeZone;
	var html = "";
	var answer = "";
	var statusText = { "pending": "Waiting for approval", "confirmed": "Confirmed", "cancelled": "Cancelled", "completed": "Completed", "noShow": "No-show", "held": "Waiting for payment", "expired": "Not paid - time released" };
	var said = arguments.forOwner ? application.blog.getAdminLanguage() : (len(arguments.language) ? arguments.language : application.blog.getPageLanguage());
	if (not arguments.forOwner) {
		statusText = { "pending": application.blog.t("booking.statusPending", {}, said), "confirmed": application.blog.t("booking.statusConfirmed", {}, said), "cancelled": application.blog.t("booking.statusCancelled", {}, said), "completed": application.blog.t("booking.statusCompleted", {}, said), "noShow": application.blog.t("booking.statusMissed", {}, said), "held": application.blog.t("booking.error.statusHeld", {}, said), "expired": application.blog.t("booking.error.statusExpired", {}, said) };
	}
	if (len(trim(arguments.message))) {
		html = html & "<p>" & encodeLines(arguments.message) & "</p>";
	}
	html = html & '<table cellpadding="5" cellspacing="5" border="0" align="left">';
	html = html & detailRow("email.what", structIsEmpty(b.bookingType) ? application.blog.t("booking.booking", {}, said) : b.bookingType.name & " (" & application.blog.t("booking.minutes", { count: b.bookingType.durationMinutes }, said) & ")", said);
	html = html & detailRow("email.when", formatInZone(b.startUtc, zone, said), said);
	if (arguments.forOwner and len(b.visitorTimeZone) and b.visitorTimeZone neq b.timeZone) {
		html = html & ownerRow("Their time", formatInZone(b.startUtc, b.visitorTimeZone, said));
	}
	html = html & detailRow("email.where", structIsEmpty(b.location) ? "" : b.location.label, said);
	if (b.partySize gt 1) {html = html & detailRow("email.people", b.partySize, said);}
	if (b.amountTotal gt 0) {html = html & detailRow("email.price", application.payments.formatMoney(b.amountTotal, b.currency), said);}
	if (b.amountPaid gt 0) {
		html = html & detailRow("email.paid", application.payments.formatMoney(b.amountPaid, b.currency), said);
		if (b.balanceDue gt 0 and not listFind("cancelled,expired", b.status)) {html = html & detailRow("email.stillToPay", application.payments.formatMoney(b.balanceDue, b.currency), said);}
		if (b.amountRefunded gt 0) {html = html & detailRow("email.refunded", application.payments.formatMoney(b.amountRefunded, b.currency), said);}
	}
	html = html & detailRow("email.status", structKeyExists(statusText, b.status) ? statusText[b.status] : b.status, said);
	if (arguments.forOwner) {
		html = html & ownerRow("Name", b.name);
		html = html & ownerRow("Email", b.email);
		if (len(b.phone)) {html = html & ownerRow("Phone", b.phone);}
		for (answer in b.answers) {
			html = html & ownerRow(answer.label, answer.value);
		}
	}
	html = html & "</table>";
	// The visitor gets the details for their way to meet: the address and a map link, the meeting link, or the phone arrangement.
	if (not arguments.forOwner and not structIsEmpty(b.location) and listFind("confirmed,pending", b.status)) {
		html = html & '<div style="clear: both;"></div>' & application.locations.getDetailsHtml(b.location, said);
	}
	return html;
}

private string function detailRow(required string key hint="The label's, eg. email.when.", required string value, required string language) output="false" {
	return '<tr><td align="right" valign="top">' & encodeForHtml(application.blog.t("email.label", { label: application.blog.t(arguments.key, {}, arguments.language) }, arguments.language)) & '</td><td align="left">' & encodeLines(arguments.value) & '</td></tr>';
}

private string function ownerRow(required string label, required string value) output="false" hint="A row only the owner sees, in English like the rest of the admin." {
	return '<tr><td align="right" valign="top">' & encodeForHtml(arguments.label) & ':</td><td align="left">' & encodeLines(arguments.value) & '</td></tr>';
}

public string function formatInZone(required string utc, required string zoneId, string language="" hint="Empty is the page's.") output="false" hint="A UTC instant (ISO 8601) as eg. 'Tuesday, October 20, 2026 at 10:00 AM (America/Los_Angeles)'." {
	var formatter = "";
	try {
		if (not application.blog.isEnglish(arguments.language)) {
			local.there = createObject("java", "java.time.Instant").parse(arguments.utc).atZone(createObject("java", "java.time.ZoneId").of(arguments.zoneId));
			local.there = createDateTime(local.there.getYear(), local.there.getMonthValue(), local.there.getDayOfMonth(), local.there.getHour(), local.there.getMinute(), 0);
			return application.blog.t("format.dateAtTime", { date: application.blog.formatPageDate(local.there, "full", arguments.language), time: application.blog.formatPageTime(local.there, arguments.language) }, arguments.language) & " (" & replace(arguments.zoneId, "_", " ", "all") & ")";
		}
		formatter = createObject("java", "java.time.format.DateTimeFormatter").ofPattern("EEEE, MMMM d, yyyy 'at' h:mm a", createObject("java", "java.util.Locale").ENGLISH);
		return createObject("java", "java.time.Instant").parse(arguments.utc).atZone(createObject("java", "java.time.ZoneId").of(arguments.zoneId)).format(formatter) & " (" & replace(arguments.zoneId, "_", " ", "all") & ")";
	} catch (any cfcatch) {
		return arguments.utc;
	}
}

private string function encodeLines(required string text) output="false" hint="Encodes text for HTML and keeps its line breaks (Adobe ColdFusion's encodeForHtml makes a newline &##xa;, Lucee's leaves it)." {
	return replace(replaceNoCase(encodeForHtml(replace(arguments.text, chr(13), "", "all")), "&##xa;", chr(10), "all"), chr(10), "<br/>", "all");
}

//  ********************************************************************************************************************
// 	Reminders (2026-10-14): one recurring task per blog (cfschedule, like scheduled posts) calls
// 	/api/bookingReminders.cfm every 15 minutes, which sends the reminders that are due.
// *********************************************************************************************************************

public numeric function sendDueReminders() output="false" hint="Emails a reminder for each confirmed booking whose reminder time (its type's ReminderHours before the start) has come and hasn't passed the start. Returns how many were sent." {
	var sent = 0;
	var nowInstant = createObject("java", "java.time.Instant").now();
	var rows = queryExecute("
		SELECT b.BookingId, b.StartUtc, t.ReminderHours FROM Booking b INNER JOIN BookingType t ON t.BookingTypeId = b.BookingTypeRef
		WHERE b.BlogRef = :blogId AND b.Status = 'confirmed' AND (b.ReminderSent IS NULL OR b.ReminderSent = #application.sqlFalse#) AND t.ReminderHours > 0
	", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	var startInstant = "";
	var entity = "";
	var stale = queryExecute("SELECT BookingId FROM Booking WHERE BlogRef = :blogId AND Status = 'held' AND HoldExpiresAt < :now", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
	// Holds for payment that ran out (2026-10-15). They already stopped counting as taken; this records it.
	cfloop(query="stale") {
		expireHeldBooking(stale.BookingId);
	}
	cfloop(query="rows") {
		try {
			startInstant = createObject("java", "java.time.Instant").parse(rows.StartUtc);
			if (startInstant.isAfter(nowInstant) and not startInstant.minusSeconds(javacast("long", rows.ReminderHours * 3600)).isAfter(nowInstant)) {
				// Marked first, so a slow mail server can't make the next run send it twice.
				transaction {
					entity = entityLoadByPK("Booking", rows.BookingId);
					entity.setReminderSent(true);
					entitySave(entity);
				}
				sendBookingEmails(rows.BookingId, "reminder");
				sent = sent + 1;
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Booking reminder #rows.BookingId#: #cfcatch.message#");
		}
	}
	return sent;
}

public string function getReminderTaskName() output="false" {
	return "galaxieBookingReminders" & application.BlogDbObj.getBlogId();
}

public void function ensureReminderTask() output="false" hint="Creates the recurring reminder task if this server doesn't have it yet. Called when booking types are saved and bookings are made; costs one task listing." {
	var tasks = "";
	var name = getReminderTaskName();
	try {
		cfschedule(action="list", result="tasks");
		local.existing = queryExecute("
			SELECT Task FROM tasks WHERE Task = :name
		", { name = { value = name, cfsqltype = "cf_sql_varchar" } }, { dbtype = "query" });
		if (not local.existing.recordCount) {
			cfschedule(action="update", task=name, operation="HTTPRequest", startDate=dateFormat(now()), startTime=timeFormat(now()), url="#application.blogHostUrl#/api/bookingReminders.cfm", interval="900");
		}
	} catch (any cfcatch) {
		cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "The booking reminder task could not be created: #cfcatch.message#");
	}
}

public string function toUtc(required string dateText, required numeric minutes, required string zoneId) output="false" hint="A wall-clock time on a date in a time zone, as an ISO 8601 UTC instant (java.time handles daylight saving; a time skipped by the clocks going forward moves to the next valid time)." {
	var localDateTime = createObject("java", "java.time.LocalDateTime").parse(arguments.dateText & "T" & minutesToTime(arguments.minutes));
	return localDateTime.atZone(createObject("java", "java.time.ZoneId").of(arguments.zoneId)).toInstant().toString();
}

private numeric function timeToMinutes(required string value hint="HH:mm") output="false" {
	if (not reFind("^\d{1,2}:\d{2}$", arguments.value)) {return 0;}
	return val(listFirst(arguments.value, ":")) * 60 + val(listLast(arguments.value, ":"));
}

private string function minutesToTime(required numeric minutes) output="false" {
	return numberFormat(int(arguments.minutes / 60), "00") & ":" & numberFormat(arguments.minutes mod 60, "00");
}

private date function parseDate(required string value) output="false" hint="'yyyy-mm-dd' as a date, without any time zone." {
	return createDate(val(listGetAt(arguments.value, 1, "-")), val(listGetAt(arguments.value, 2, "-")), val(listGetAt(arguments.value, 3, "-")));
}

private boolean function isValidDate(required string value) output="false" {
	return reFind("^\d{4}-\d{2}-\d{2}$", arguments.value) and isDate(arguments.value);
}

//  ********************************************************************************************************************
// 	Helpers
// *********************************************************************************************************************

private string function makeUniqueAlias(required string name) output="false" hint="A URL-safe alias from the name, unique among this blog's booking types (eg. consultation, consultation-2)." {
	var base = left(reReplace(reReplace(lCase(trim(arguments.name)), "[^a-z0-9]+", "-", "all"), "^-+|-+$", "", "all"), 90);
	var alias = "";
	var suffix = 1;
	if (not len(base)) {base = "booking";}
	alias = base;
	while (aliasIsTaken(alias)) {
		suffix = suffix + 1;
		alias = base & "-" & suffix;
	}
	return alias;
}

private boolean function aliasIsTaken(required string alias) output="false" {
	return arrayLen(ormExecuteQuery("FROM BookingType WHERE Alias = :alias AND BlogRef = :blogId", { alias = arguments.alias, blogId = javacast("int", application.BlogDbObj.getBlogId()) })) gt 0;
}

private boolean function isTime24(required string value) output="false" hint="HH:mm, 00:00 to 24:00." {
	return reFind("^([01]\d|2[0-3]):[0-5]\d$", arguments.value) or arguments.value eq "24:00";
}

private numeric function wholeNumber(required struct data, required string key, required numeric defaultValue) output="false" hint="A whole number of at least 0 from the data, or the default." {
	if (structKeyExists(arguments.data, arguments.key) and isNumeric(arguments.data[arguments.key]) and arguments.data[arguments.key] gte 0) {
		return int(arguments.data[arguments.key]);
	}
	return arguments.defaultValue;
}

private numeric function intOr(value, required numeric defaultValue) output="false" {
	if (isNull(arguments.value) or not isNumeric(arguments.value)) {
		return arguments.defaultValue;
	}
	return int(arguments.value);
}

private string function valueOrEmpty(value) output="false" {
	if (isNull(arguments.value)) {
		return "";
	}
	return arguments.value;
}

private boolean function isTrue(value, boolean defaultValue="false") output="false" {
	if (isNull(arguments.value) or not isBoolean(arguments.value)) {
		return arguments.defaultValue;
	}
	return arguments.value;
}

//  ********************************************************************************************************************
// 	Booking pages (2026-10-17, owner): a booking is a page subtype, not a post - a booking stays available, so it belongs on a
// 	page (on the menu, no date, not in the RSS feed), as on Squarespace (a Scheduling block on a page). A booking page is a Page
// 	with an offer: every booking type (*), one category (category:Name) or one booking type (its alias). The page's text shows
// 	first, then the booking widget (assets/js/bookings.js). The offer is the page's own setting 'bookingOffer' in
// 	BlogEventSetting (Events.cfc getSetting / setSetting). Made from New post > Booking, or a page's Post Type in the post
// 	editor; set up in the Booking page window (104, admin/adminInterface/bookingPageDetail.cfm). Blog posts can't hold a
// 	booking widget; ordinary pages still can, through the editor's Insert Booking.
// *********************************************************************************************************************

public string function getPageOffer(required numeric postId) output="false" hint="What a booking page offers (*, category:Name or a booking type's alias), or '' when the page isn't a booking page." {
	return application.events.getSetting(arguments.postId, "bookingOffer", "");
}

public struct function setPageOffer(required numeric postId, required string offer) output="false" hint="Makes a page a booking page, or changes what it offers. Returns { success, errors[] }." {
	var result = { success: false, errors: [] };
	var cleanOffer = trim(arguments.offer);
	if (not isValidOffer(cleanOffer)) {
		arrayAppend(result.errors, "Choose what the page offers.");
		return result;
	}
	application.events.setSetting(arguments.postId, "bookingOffer", cleanOffer);
	result.success = true;
	return result;
}

public void function removePage(required numeric postId) output="false" hint="Makes a booking page an ordinary page again (its text stays)." {
	application.events.deleteSetting(arguments.postId, "bookingOffer");
}

private boolean function isValidOffer(required string offer) output="false" {
	var choice = "";
	for (choice in getOfferChoices()) {
		if (choice.value eq arguments.offer) {return true;}
	}
	return false;
}

public array function getOfferChoices() output="false" hint="What a booking page can offer, for the Booking page window: every booking type, each category, each active booking type. [{ value, text }]" {
	var choices = [ { "value": "*", "text": "All booking types (visitors choose)" } ];
	var categories = [];
	var bookingType = "";
	var activeTypes = getBookingTypes(activeOnly = true);
	for (bookingType in activeTypes) {
		if (len(bookingType.category) and not arrayFindNoCase(categories, bookingType.category)) {
			arrayAppend(categories, bookingType.category);
		}
	}
	for (local.category in categories) {
		arrayAppend(choices, { "value": "category:" & local.category, "text": "Category: " & local.category });
	}
	for (bookingType in activeTypes) {
		arrayAppend(choices, { "value": bookingType.alias, "text": (len(bookingType.category) ? bookingType.category & ": " : "") & bookingType.name });
	}
	return choices;
}

public string function offerLabel(required string offer) output="false" hint="A booking page's offer in words, eg. 'All booking types', 'Category: Pets', 'Pets: Pets at the office'." {
	var choice = "";
	if (arguments.offer eq "*") {return "All booking types";}
	for (choice in getOfferChoices()) {
		if (choice.value eq arguments.offer) {return choice.text;}
	}
	return len(arguments.offer) ? "A booking type that isn't active any more" : "";
}

public array function getBookingPages() output="false" hint="This blog's booking pages, for the Bookings window: [{ postId, title, url, released, offer, label }]." {
	var pages = [];
	var rows = "";
	try {
		rows = queryExecute("
			SELECT s.PostRef, s.SettingValue, p.Title, p.PostAlias, p.DatePosted, p.Released
			FROM BlogEventSetting s INNER JOIN Post p ON p.PostId = s.PostRef
			WHERE s.BlogRef = :blogId AND s.SettingName = 'bookingOffer' AND p.Remove = #application.sqlFalse#
			ORDER BY p.Title", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	} catch (any cfcatch) {
		// No settings table yet (it is made the first time a setting is saved): no booking pages.
		return pages;
	}
	cfloop(query="rows") {
		if (len(rows.SettingValue)) {
			arrayAppend(pages, {
				postId: rows.PostRef,
				title: rows.Title,
				url: application.blog.makeLink(isPage = true, postAlias = rows.PostAlias, datePosted = rows.DatePosted),
				released: isBoolean(rows.Released) and rows.Released,
				offer: rows.SettingValue,
				label: offerLabel(rows.SettingValue)
			});
		}
	}
	return pages;
}

public string function renderPageWidgetHtml(required numeric postId) output="false" hint="The booking widget under a booking page's text, or '' for any other page. assets/js/bookings.js fills it in." {
	var offer = "";
	try {
		offer = getPageOffer(arguments.postId);
	} catch (any cfcatch) {return "";}
	if (not len(offer)) {
		return "";
	}
	return '<div class="galaxieBooking galaxieBookingPage" data-booking="' & encodeForHtmlAttribute(offer) & '"></div>';
}

}
