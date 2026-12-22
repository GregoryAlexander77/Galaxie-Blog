component displayName="Bookings" extends="ApiBase" output="false" hint="Bookings: booking types, hours and exceptions, locations, the booking widget, managing and paying for bookings. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	/* ********************************************************************************************************************
		Bookings: locations (2026-10-14). Where bookings happen - in person, online or phone - managed by application.locations
		(models/Locations.cfc) from the Locations window (88) and the location editor (89). Same capability as Forms: the
		bookings that use these hold visitors' personal details.
	********************************************************************************************************************* */

	/* label, kindLabel, details and status: not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. */
	remote function getLocationsForGrid(
		required string csrfToken = "",
		gridType = "kendo" hint="Either kendo or jsGrid",
		label = "",
		kindLabel = "",
		details = "",
		status = ""
	) returnformat="json" output="false" hint="The Locations grid (window 88), Kendo or jsGrid." {

		var data = [];
		var thisLocation = "";
		var kindLabels = { "inPerson": "In person", "online": "Online", "phone": "Phone" };
		var jsonString = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			if (application.serverProduct eq 'Lucee') { return "Invalid token"; } else { return serializeJSON("Invalid token"); }
		}
		secureFunction('EditServerSetting');

		for (thisLocation in application.locations.getLocations()) {
			arrayAppend(data, [
				"LocationOptionId": thisLocation.locationOptionId,
				"Label": thisLocation.label,
				"KindLabel": kindLabels[thisLocation.kind],
				"Details": application.locations.getSummary(thisLocation),
				"SortOrder": thisLocation.sortOrder,
				"Status": thisLocation.active ? "Active" : "Not active"
			]);
		}

		if (arguments.gridType eq 'jsGrid') {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data");
			}
		} else {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "");
			}
		}
		return jsonString;
	}

	remote function saveLocation(
		required string csrfToken = "",
		string locationJson = "{}" hint="JSON: locationOptionId, kind, label, venueName, address, onlineLinkMode, onlineUrl, phoneDirection, phoneNumber, instructions, active, sortOrder."
	) returnformat="json" output="false" hint="Saves a location from the location editor (window 89)." {

		var response = { "success": false, "errorMessage": "", "locationOptionId": 0 };
		var locationData = "";
		var saveResult = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {
			try {
				locationData = deserializeJson(arguments.locationJson);
				if (not isStruct(locationData)) {
					locationData = {};
				}
				saveResult = application.locations.saveLocation(locationData);
				response[ "success" ] = saveResult.success;
				response[ "locationOptionId" ] = saveResult.locationOptionId;
				// The event posts showing this location have it in their cached pages (2026-10-19).
				if (saveResult.success and val(saveResult.locationOptionId)) {
					application.events.flushEventPosts(application.events.getPostIdsForLocation(val(saveResult.locationOptionId)));
				}
				response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>");
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The location could not be saved: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteLocation(
		required string csrfToken = "",
		required locationOptionId = "0"
	) returnformat="json" output="false" hint="Deletes a location (Locations window 88)." {

		var response = { "success": false, "errorMessage": "" };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.locationOptionId)) {
			try {
				// A location a booking type still offers can't be deleted (2026-10-14): uncheck it there, or make it inactive.
				local.usedBy = application.bookings.getTypesUsingLocation(val(arguments.locationOptionId));
				if (arrayLen(local.usedBy)) {
					response[ "errorMessage" ] = "This location is offered by " & encodeForHtml(arrayToList(local.usedBy, ", ")) & ". Uncheck it in those booking types first, or edit the location and uncheck Active to stop offering it.";
				// ...or an event (2026-10-15).
				} else if (application.events.isLocationUsed(val(arguments.locationOptionId))) {
					response[ "errorMessage" ] = "An event uses this location. Choose another location in that event first, or edit the location and uncheck Active to stop offering it.";
				} else {
					response[ "success" ] = application.locations.deleteLocation(val(arguments.locationOptionId));
					if (not response.success) {
						response[ "errorMessage" ] = "That location no longer exists.";
					} else {
						// Its own hours and days off go with it.
						application.bookings.deleteLocationSchedule(val(arguments.locationOptionId));
					}
				}
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The location could not be deleted: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* ********************************************************************************************************************
		Bookings on the site (2026-10-14): the booking widget placed in a post or page (assets/js/bookings.js). Public, like the
		Forms methods: getBookingWidget hands out a one-time token kept in the visitor's session, getBookingSlots lists free times,
		getBookingQuestions the type's intake questions, and submitBooking checks everything again (token, time, hidden field,
		rate limit, captcha, answers) and books the time inside one lock, so two visitors can't take the same time.
	********************************************************************************************************************* */

	remote function saveBookingPage(
		required string csrfToken = "",
		postId = "0",
		string offer = ""
	) returnformat="json" output="false" hint="Makes a page a booking page, or changes what it offers (2026-10-17, the Booking page window, 104). Returns { success, errorMessage, label }." {
		var response = { "success": false, "errorMessage": "", "label": "" };
		var result = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and arguments.postId gt 0) {
			result = application.bookings.setPageOffer(val(arguments.postId), arguments.offer);
			response[ "success" ] = result.success;
			response[ "errorMessage" ] = arrayToList(result.errors, " ");
			if (result.success) {
				response[ "label" ] = application.bookings.offerLabel(trim(arguments.offer));
				application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function removeBookingPage(
		required string csrfToken = "",
		postId = "0"
	) returnformat="json" output="false" hint="Makes a booking page an ordinary page again: the booking form comes off, the page stays (2026-10-17). Returns { success }." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and arguments.postId gt 0) {
			application.bookings.removePage(val(arguments.postId));
			application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getBookingWidget(
		string alias = "*"
	) returnformat="json" output="false" hint="The booking types for a booking widget (one type by alias, or all of them for *), as visitors see them, with a token for sending." {

		var response = { "success": false, "types": [], "token": "", "captcha": false, "timeZone": "" };
		var typeAlias = trim(arguments.alias) eq "*" ? "" : left(trim(arguments.alias), 100);
		var token = "";
		var key = "";

		response[ "types" ] = application.bookings.getPublicTypes(typeAlias);
		response[ "timeZone" ] = application.blog.getBlogTimeZoneId();
		if (arrayLen(response.types) and len(response.timeZone)) {
			token = lCase(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"));
			lock scope="session" type="exclusive" timeout="10" {
				if (not structKeyExists(session, "bookingTokens") or not isStruct(session.bookingTokens)) {
					session.bookingTokens = {};
				}
				cfloop(collection = session.bookingTokens, item = "key") {
					if (dateDiff("h", session.bookingTokens[key], now()) gte 6) {
						structDelete(session.bookingTokens, key);
					}
				}
				if (structCount(session.bookingTokens) gte 20) {
					session.bookingTokens = {};
				}
				session.bookingTokens[token] = now();
			}
			response[ "token" ] = token;
			response[ "captcha" ] = captchaRequired();
			response[ "success" ] = true;
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getBookingSlots(
		string alias = "",
		locationOptionId = "0",
		string fromDate = "",
		string toDate = ""
	) returnformat="json" output="false" hint="The free times of a booking type at a location between two dates (yyyy-mm-dd, the blog's time zone; at most about two months)." {

		var response = { "success": false, "slots": [] };
		var bookingType = application.bookings.getBookingType(alias = left(trim(arguments.alias), 100));

		if (not structIsEmpty(bookingType) and bookingType.active and isNumeric(arguments.locationOptionId)) {
			response[ "slots" ] = application.bookings.getSlots(bookingType, val(arguments.locationOptionId), left(trim(arguments.fromDate), 10), left(trim(arguments.toDate), 10));
			response[ "success" ] = true;
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getBookingQuestions(
		string alias = ""
	) returnformat="json" output="false" hint="The HTML of a booking type's intake questions (its form's fields, encoded by WebForms.cfc), or nothing when it asks none." {

		var response = { "success": true, "html": "" };
		var bookingType = application.bookings.getBookingType(alias = left(trim(arguments.alias), 100));
		var webForm = "";

		if (not structIsEmpty(bookingType) and bookingType.active and bookingType.webFormId gt 0) {
			webForm = application.webForms.getForm(webFormId = bookingType.webFormId);
			if (not structIsEmpty(webForm)) {
				response[ "html" ] = application.webForms.renderFieldsHtml(webForm.fields, "booking" & bookingType.bookingTypeId & "_", application.webForms.getChoiceCounts(webForm));
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function submitBooking(
		string alias = "",
		locationOptionId = "0",
		string startLocal = "",
		partySize = "1",
		string name = "",
		string email = "",
		string phone = "",
		string visitorTimeZone = "",
		string valuesJson = "{}" hint="The intake answers, keyed by field name.",
		string token = "",
		string captchaText = "",
		string website = "" hint="The hidden field only bots fill in.",
		postId = "0",
		string returnUrl = "" hint="The page the visitor books from; they come back to it from the payment page."
	) returnformat="json" output="false" hint="Books a time from the booking widget. Everything is checked again here; nothing from the browser is trusted." {

		var response = { "success": false, "errors": {}, "message": "", "status": "", "detailsHtml": "", "locationLabel": "", "startUtc": "", "checkoutUrl": "" };
		var checkout = "";
		var backTo = "";
		var bookingType = application.bookings.getBookingType(alias = left(trim(arguments.alias), 100));
		var issued = "";
		var ip = cgi.remote_addr;
		var recent = [];
		var stamp = "";
		var key = "";
		var sent = {};
		var intakeValues = {};
		var checked = "";
		var webForm = {};
		var booked = "";
		var meetLocation = "";

		if (structIsEmpty(bookingType) or not bookingType.active) {
			response[ "message" ] = application.blog.t("booking.error.notBookable");
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		// The token: issued to this visitor's session by getBookingWidget, at least 3 seconds ago, used once.
		lock scope="session" type="exclusive" timeout="10" {
			if (structKeyExists(session, "bookingTokens") and isStruct(session.bookingTokens) and structKeyExists(session.bookingTokens, arguments.token)) {
				issued = session.bookingTokens[arguments.token];
			}
		}
		if (not isDate(issued) or dateDiff("h", issued, now()) gte 6) {
			response[ "message" ] = application.blog.t("booking.error.openLong");
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (dateDiff("s", issued, now()) lt 3) {
			response[ "message" ] = application.blog.t("booking.error.quick");
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		// The hidden field: answer as if it worked, book nothing.
		if (len(trim(arguments.website))) {
			forgetBookingToken(arguments.token);
			response[ "success" ] = true;
			response[ "status" ] = "confirmed";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		// At most 10 sends an hour from one address, shared with Forms.
		lock name="galaxieWebFormRateLimit" type="exclusive" timeout="10" {
			if (not structKeyExists(application, "webFormRateLimit") or not isStruct(application.webFormRateLimit)) {
				application.webFormRateLimit = {};
			}
			cfloop(collection = application.webFormRateLimit, item = "key") {
				recent = [];
				for (stamp in application.webFormRateLimit[key]) {
					if (dateDiff("n", stamp, now()) lt 60) { arrayAppend(recent, stamp); }
				}
				if (arrayLen(recent)) { application.webFormRateLimit[key] = recent; } else { structDelete(application.webFormRateLimit, key); }
			}
			recent = structKeyExists(application.webFormRateLimit, ip) ? application.webFormRateLimit[ip] : [];
			if (arrayLen(recent) gte 10) {
				response[ "message" ] = application.blog.t("booking.error.tooMany");
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
		}

		// The captcha (not for a signed-in user), as on the comment form.
		if (captchaRequired()) {
			if (not structKeyExists(session, "captchaText") or not len(session.captchaText) or not len(trim(arguments.captchaText)) or trim(arguments.captchaText) neq session.captchaText) {
				response[ "errors" ][ "captchaText" ] = application.blog.t("booking.error.captcha");
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
		}

		// The intake answers, checked against the type's form.
		if (bookingType.webFormId gt 0) {
			webForm = application.webForms.getForm(webFormId = bookingType.webFormId);
			if (not structIsEmpty(webForm)) {
				try {
					sent = deserializeJSON(arguments.valuesJson);
				} catch (any cfcatch) { sent = {}; }
				if (not isStruct(sent)) { sent = {}; }
				checked = application.webForms.validateSubmission(webForm, sent, application.webForms.getChoiceCounts(webForm));
				if (not checked.valid) {
					response[ "errors" ] = checked.errors;
					// Point out the visitor's own details too, so every problem shows at once.
					if (not len(trim(arguments.name))) { response[ "errors" ][ "name" ] = application.blog.t("booking.error.name"); }
					if (not isValid("email", trim(arguments.email))) { response[ "errors" ][ "email" ] = application.blog.t("booking.error.email"); }
					response[ "message" ] = application.blog.t("booking.checkDetails");
					if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
				}
				intakeValues = checked.values;
			}
		}

		// One lock for the whole blog's bookings: the owner is one person, so any booking can take time from any other.
		lock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20" {
			booked = application.bookings.createBooking(
				bookingType = bookingType,
				locationOptionId = isNumeric(arguments.locationOptionId) ? val(arguments.locationOptionId) : 0,
				startLocal = left(trim(arguments.startLocal), 16),
				partySize = isNumeric(arguments.partySize) ? val(arguments.partySize) : 1,
				name = left(trim(arguments.name), 255),
				email = left(trim(arguments.email), 255),
				phone = left(trim(arguments.phone), 50),
				visitorTimeZone = arguments.visitorTimeZone,
				intakeValues = intakeValues,
				postId = isNumeric(arguments.postId) ? val(arguments.postId) : 0
			);
		}
		if (not booked.success) {
			response[ "taken" ] = booked.taken ?: false;
			response[ "errors" ] = booked.errors;
			response[ "message" ] = len(booked.message) ? booked.message : application.blog.t("booking.checkDetails");
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		// Booked: spend the token and the captcha word, count it, and send back what the confirmation shows.
		// Their emails, now and later, are in the language they booked in.
		application.blog.rememberLanguage("booking", booked.bookingId);
		forgetBookingToken(arguments.token);
		if (structKeyExists(session, "captchaText")) { structDelete(session, "captchaText"); }
		lock name="galaxieWebFormRateLimit" type="exclusive" timeout="10" {
			if (not structKeyExists(application.webFormRateLimit, ip)) { application.webFormRateLimit[ip] = []; }
			arrayAppend(application.webFormRateLimit[ip], now());
		}
		/* Paid online (2026-10-15): send the visitor to Stripe's payment page. The time stays held until the payment webhook
		confirms it (api/stripeWebhook.cfm), which also sends the emails; nothing is confirmed from the browser. */
		if (structKeyExists(booked, "paymentRequired") and booked.paymentRequired) {
			backTo = listFirst(trim(arguments.returnUrl), "?##");
			if (not len(backTo) or left(backTo, len(application.blogHostUrl)) neq application.blogHostUrl or reFind("[\s<>""']", backTo)) {
				backTo = application.blogHostUrl & "/";
			}
			checkout = application.payments.createBookingCheckout(
				bookingId = booked.bookingId,
				purpose = booked.paymentPurpose,
				itemName = booked.paymentPurpose eq "deposit" ? application.blog.t("booking.error.itemDeposit", { booking: bookingType.name }) : bookingType.name,
				itemDescription = application.bookings.formatInZone(entityLoadByPK("Booking", booked.bookingId).getStartUtc(), application.blog.getBlogTimeZoneId()),
				amount = booked.amountDueNow,
				currencyCode = application.payments.getCurrency(),
				email = trim(arguments.email),
				successUrl = backTo & "?bookingCheckout={CHECKOUT_SESSION_ID}",
				cancelUrl = backTo & "?bookingCancelled=" & booked.manageToken
			);
			if (not checkout.success) {
				application.bookings.expireHeldBooking(booked.bookingId);
				response[ "message" ] = checkout.message;
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
			response[ "success" ] = true;
			response[ "status" ] = "held";
			response[ "checkoutUrl" ] = checkout.url;
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		meetLocation = application.locations.getLocation(val(arguments.locationOptionId));
		response[ "success" ] = true;
		response[ "status" ] = booked.status;
		response[ "locationLabel" ] = meetLocation.label;
		response[ "detailsHtml" ] = application.locations.getDetailsHtml(meetLocation);
		response[ "startUtc" ] = entityLoadByPK("Booking", booked.bookingId).getStartUtc();
		// The confirmation (or request) to the visitor and the notice to the owner.
		application.bookings.sendBookingEmails(booked.bookingId, "booked");

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* ********************************************************************************************************************
		Bookings: the visitor's own booking (2026-10-14), from the "Cancel or change this booking" link in their emails
		(?manageBooking=<token>, shown by assets/js/bookings.js). The long random token is the visitor's key; nothing else about
		them is needed, and nothing about other bookings is ever returned.
	********************************************************************************************************************* */

	remote function getBookingsForCalendar(
		required string csrfToken = "",
		string fromDate = "",
		string toDate = ""
	) returnformat="json" output="false" hint="The bookings between two dates for the admin calendar (window 96, 2026-10-15)." {
		var response = { "bookings": [] };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and reFind("^\d{4}-\d{2}-\d{2}$", arguments.fromDate) and reFind("^\d{4}-\d{2}-\d{2}$", arguments.toDate)) {
			response[ "bookings" ] = application.bookings.getBookingsForCalendar(arguments.fromDate, arguments.toDate);
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}


	remote function newBookingsFeedAddress(
		required string csrfToken = ""
	) returnformat="json" output="false" hint="Makes a new secret address for the owner's bookings calendar feed (2026-10-15); the old one stops working." {
		var response = { "feedUrl": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			application.bookings.newFeedKey();
			response[ "feedUrl" ] = application.bookings.getFeedUrl();
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function startBalanceCheckout(
		string token = ""
	) returnformat="json" output="false" hint="From the 'Pay the rest online' link in a client's email (2026-10-15): opens Stripe's payment page for what's still owed." {
		var response = { "success": false, "checkoutUrl": "", "message": "" };
		var b = {};
		var checkout = "";
		if (reFind("^[a-f0-9]{64}$", arguments.token)) {
			b = application.bookings.getBooking(manageToken = arguments.token);
		}
		if (structIsEmpty(b)) {
			response[ "message" ] = application.blog.t("booking.error.findNot");
		} else if (b.balanceDue lte 0 or b.paymentStatus eq "paid") {
			response[ "message" ] = application.blog.t("booking.error.alreadyPaid");
		} else if (not application.bookings.canPayBalanceOnline(b)) {
			response[ "message" ] = application.blog.t("booking.error.payAtSession");
		} else {
			checkout = application.payments.createBookingCheckout(
				bookingId = b.bookingId,
				purpose = "balance",
				itemName = application.blog.t("booking.error.itemRest", { booking: b.bookingType.name }),
				itemDescription = application.bookings.formatInZone(b.startUtc, b.timeZone),
				amount = b.balanceDue,
				currencyCode = len(b.currency) ? b.currency : application.payments.getCurrency(),
				email = b.email,
				successUrl = application.blog.getVisitorLink("bookingCheckout={CHECKOUT_SESSION_ID}"),
				cancelUrl = application.bookings.getManageUrl(b),
				expiresInMinutes = 1440
			);
			response[ "success" ] = checkout.success;
			response[ "checkoutUrl" ] = checkout.url;
			response[ "message" ] = checkout.message;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function markBookingBalancePaid(
		required string csrfToken = "",
		required bookingId = "0"
	) returnformat="json" output="false" hint="The owner records that what was left was paid at the session (window 95) (2026-10-15)." {
		var response = { "success": false, "errorMessage": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.bookingId)) {
			response[ "success" ] = application.bookings.applyBalancePayment(val(arguments.bookingId));
			if (not response.success) { response[ "errorMessage" ] = "Nothing is owed on this booking."; }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function refundBookingPayment(
		required string csrfToken = "",
		required bookingId = "0",
		amount = "0"
	) returnformat="json" output="false" hint="The owner refunds a booking's online payment, all or part, from the booking window (95) (2026-10-15)." {
		var response = { "success": false, "errorMessage": "", "refunded": 0 };
		var refund = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.bookingId) and isNumeric(arguments.amount)) {
			refund = application.payments.refundBooking(val(arguments.bookingId), val(arguments.amount));
			if (refund.success) {
				application.bookings.refreshPaymentStatus(val(arguments.bookingId));
			}
			response[ "success" ] = refund.success;
			response[ "refunded" ] = refund.refunded;
			response[ "errorMessage" ] = errorText(refund.message);
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getBookingCheckoutResult(
		string sessionId = ""
	) returnformat="json" output="false" hint="When a visitor comes back from Stripe's payment page (2026-10-15): whether the payment webhook has confirmed their booking yet. Read only; the webhook is what confirms." {
		var response = { "success": false, "paid": false, "purpose": "", "status": "", "typeName": "", "startUtc": "", "locationLabel": "", "detailsHtml": "" };
		var payment = application.payments.getPaymentBySession(trim(arguments.sessionId));
		var b = {};
		if (not structIsEmpty(payment) and payment.bookingId gt 0) {
			b = application.bookings.getBooking(bookingId = payment.bookingId);
		}
		if (not structIsEmpty(b)) {
			response[ "success" ] = true;
			response[ "status" ] = b.status;
			// This payment, not the booking: the booking already shows the deposit as paid while the rest is on its way.
			response[ "paid" ] = listFind("paid,partlyRefunded,refunded", application.payments.getPaymentBySession(trim(arguments.sessionId)).status) gt 0;
			response[ "purpose" ] = payment.purpose;
			response[ "typeName" ] = structIsEmpty(b.bookingType) ? "" : b.bookingType.name;
			response[ "startUtc" ] = b.startUtc;
			if (response.paid and not structIsEmpty(b.location)) {
				response[ "locationLabel" ] = b.location.label;
				response[ "detailsHtml" ] = application.locations.getDetailsHtml(b.location);
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function cancelBookingCheckout(
		string token = ""
	) returnformat="json" output="false" hint="The visitor came back from Stripe without paying (2026-10-15): closes the payment page and releases the held time at once." {
		var response = { "success": false };
		var b = {};
		var sessionId = "";
		if (reFind("^[a-f0-9]{64}$", arguments.token)) {
			b = application.bookings.getBooking(manageToken = arguments.token);
		}
		if (not structIsEmpty(b) and b.status eq "held") {
			sessionId = application.payments.getOpenSessionForBooking(b.bookingId);
			if (len(sessionId)) {
				application.payments.expireCheckout(sessionId);
				application.payments.setPaymentStatus(sessionId, "cancelled");
			}
			application.bookings.expireHeldBooking(b.bookingId);
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getManagedBooking(
		string token = ""
	) returnformat="json" output="false" hint="The visitor's booking for their manage link." {

		var response = { "success": false };
		var b = application.bookings.getBooking(manageToken = left(trim(arguments.token), 64));

		if (not structIsEmpty(b) and not structIsEmpty(b.bookingType)) {
			response = {
				"success": true,
				"typeName": b.bookingType.name,
				"alias": b.bookingType.alias,
				"durationMinutes": b.bookingType.durationMinutes,
				"locationOptionId": b.locationOptionId,
				"locationLabel": structIsEmpty(b.location) ? "" : b.location.label,
				"detailsHtml": structIsEmpty(b.location) or not listFind("confirmed,pending", b.status) ? "" : application.locations.getDetailsHtml(b.location),
				"startUtc": b.startUtc,
				"status": b.status,
				"visitorTimeZone": b.visitorTimeZone,
				"blogTimeZone": b.timeZone,
				"partySize": b.partySize,
				"canChange": application.bookings.canChange(b),
				"refundNote": ""
			};
			// What cancelling would give back (2026-10-15).
			if (b.amountPaid gt 0 and application.bookings.canChange(b)) {
				local.refundNow = application.bookings.getRefundOnCancel(b);
				if (local.refundNow gt 0) {
					response[ "refundNote" ] = application.blog.t("booking.error.refundNow", { amount: application.payments.formatMoney(local.refundNow, b.currency) });
				} else if (b.bookingType.refundHours gt 0) {
					response[ "refundNote" ] = application.blog.t("booking.error.refundLate", { count: b.bookingType.refundHours });
				} else {
					response[ "refundNote" ] = application.blog.t("booking.error.refundNever");
				}
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function cancelManagedBooking(
		string token = ""
	) returnformat="json" output="false" hint="Cancels the visitor's booking from their manage link, frees the time, and emails both sides." {

		var response = { "success": false, "message": "" };
		var b = application.bookings.getBooking(manageToken = left(trim(arguments.token), 64));

		if (structIsEmpty(b) or not application.bookings.canChange(b)) {
			response[ "message" ] = application.blog.t("booking.error.cantCancel");
		} else {
			// Worked out before cancelling, while the booking still counts as upcoming (2026-10-15).
			local.refundNow = application.bookings.getRefundOnCancel(b);
			lock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20" {
				response[ "success" ] = application.bookings.setStatus(b.bookingId, "cancelled");
			}
			if (response.success) {
				if (local.refundNow gt 0) {
					local.refund = application.payments.refundBooking(b.bookingId);
					if (local.refund.success) {
						application.bookings.refreshPaymentStatus(b.bookingId);
						response[ "message" ] = application.blog.t("booking.error.refunding", { amount: application.payments.formatMoney(local.refund.refunded, b.currency) });
					} else {
						response[ "message" ] = application.blog.t("booking.error.refundFailed");
					}
				}
				application.bookings.sendBookingEmails(b.bookingId, "cancelledByVisitor");
				// For the admin home's Up next row (5.0): the client changed a booking.
				application.blog.getAdminHome().noteBookingChange(b.bookingId, "cancelled");
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function rescheduleManagedBooking(
		string token = "",
		string startLocal = ""
	) returnformat="json" output="false" hint="Moves the visitor's booking to another free time from their manage link, and emails both sides." {

		var response = { "success": false, "message": "", "startUtc": "" };
		var b = application.bookings.getBooking(manageToken = left(trim(arguments.token), 64));
		var moved = "";

		if (structIsEmpty(b)) {
			response[ "message" ] = application.blog.t("booking.cantChange");
		} else {
			lock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20" {
				moved = application.bookings.rescheduleBooking(b.bookingId, left(trim(arguments.startLocal), 16));
			}
			response[ "success" ] = moved.success;
			response[ "message" ] = moved.message;
			if (moved.success) {
				response[ "startUtc" ] = application.bookings.getBooking(bookingId = b.bookingId).startUtc;
				application.bookings.sendBookingEmails(b.bookingId, "rescheduled");
				application.blog.getAdminHome().noteBookingChange(b.bookingId, "moved");
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getManagedBookingSlots(
		string token = "",
		string fromDate = "",
		string toDate = ""
	) returnformat="json" output="false" hint="Free times to move the visitor's booking to (their own booking's time counts as free)." {

		var response = { "success": false, "slots": [] };
		var b = application.bookings.getBooking(manageToken = left(trim(arguments.token), 64));

		if (not structIsEmpty(b) and not structIsEmpty(b.bookingType) and application.bookings.canChange(b)) {
			response[ "slots" ] = application.bookings.getSlots(b.bookingType, b.locationOptionId, left(trim(arguments.fromDate), 10), left(trim(arguments.toDate), 10), b.bookingId);
			response[ "success" ] = true;
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* ********************************************************************************************************************
		Bookings: the owner's list (2026-10-14) - the Bookings list (window 94) and one booking (window 95).
	********************************************************************************************************************* */

	/* when, typeName, clientName and statusLabel: not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. */
	remote function getBookingsForGrid(
		required string csrfToken = "",
		gridType = "kendo" hint="Either kendo or jsGrid",
		range = "upcoming",
		when = "",
		typeName = "",
		clientName = "",
		statusLabel = ""
	) returnformat="json" output="false" hint="The Bookings grid (window 94), Kendo or jsGrid: upcoming, past or all." {

		var data = [];
		var thisBooking = "";
		var statusText = { "pending": "Waiting for approval", "confirmed": "Confirmed", "cancelled": "Cancelled", "completed": "Completed", "noShow": "No-show", "held": "Waiting for payment", "expired": "Not paid - time released" };
		var jsonString = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			if (application.serverProduct eq 'Lucee') { return "Invalid token"; } else { return serializeJSON("Invalid token"); }
		}
		secureFunction('EditServerSetting');

		for (thisBooking in application.bookings.getBookingsForList(listFind('upcoming,past,all', arguments.range) ? arguments.range : 'upcoming')) {
			arrayAppend(data, [
				"BookingId": thisBooking.bookingId,
				"When": thisBooking.startLocal & " - " & right(thisBooking.endLocal, 5),
				"TypeName": thisBooking.typeName,
				"LocationLabel": thisBooking.locationLabel,
				"ClientName": thisBooking.name & (thisBooking.partySize gt 1 ? " (+" & (thisBooking.partySize - 1) & ")" : ""),
				"Email": thisBooking.email,
				"Status": thisBooking.status,
				"StatusLabel": structKeyExists(statusText, thisBooking.status) ? statusText[thisBooking.status] : thisBooking.status
			]);
		}

		if (arguments.gridType eq 'jsGrid') {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data");
			}
		} else {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "");
			}
		}
		return jsonString;
	}

	remote function setBookingStatus(
		required string csrfToken = "",
		required bookingId = "0",
		required string status = "",
		string message = "" hint="An optional note to the visitor when cancelling.",
		string refund = "" hint="true: refund what was paid online when cancelling."
	) returnformat="json" output="false" hint="The owner approves, cancels, or marks a booking completed or no-show (window 95). Approving and cancelling email the visitor." {

		var response = { "success": false, "errorMessage": "" };
		var b = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.bookingId)) {
			b = application.bookings.getBooking(bookingId = val(arguments.bookingId));
			if (structIsEmpty(b)) {
				response[ "errorMessage" ] = "That booking no longer exists.";
			} else {
				lock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20" {
					response[ "success" ] = application.bookings.setStatus(b.bookingId, arguments.status);
				}
				if (response.success and arguments.status eq "confirmed" and b.status eq "pending") {
					application.bookings.sendBookingEmails(b.bookingId, "approved");
					// Member notifications (2026-11-16): the person who booked, if they are a member.
					if (structKeyExists(application, "members")) {
						local.when = b.startLocal;
						// In the language they booked in.
						local.language = application.blog.visitorLanguage("booking", b.bookingId);
						if (isDate(local.when)) { local.when = application.blog.formatVisitorDate(local.when, "mmm d", "monthDay", local.language) & ", " & (application.blog.isEnglish(local.language) ? timeFormat(local.when, "h:mm tt") : application.blog.formatPageTime(local.when, local.language)); }
						application.members.tellMember(b.email, { "kind": "bookingApproved", "what": isStruct(b.bookingType) ? (b.bookingType.name ?: "") : toString(b.bookingType), "when": local.when });
					}
				} else if (response.success and arguments.status eq "cancelled" and listFind("confirmed,pending", b.status)) {
					if (arguments.refund eq "true") {
						local.refund = application.payments.refundBooking(b.bookingId);
						if (local.refund.success) {
							application.bookings.refreshPaymentStatus(b.bookingId);
						} else if (len(local.refund.message) and local.refund.message neq "There's nothing left to refund.") {
							response[ "errorMessage" ] = "The booking is cancelled, but the refund didn't go through: " & errorText(local.refund.message);
						}
					}
					application.bookings.sendBookingEmails(b.bookingId, "cancelledByOwner", left(arguments.message, 2000));
				}
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveBookingNotes(
		required string csrfToken = "",
		required bookingId = "0",
		string notes = ""
	) returnformat="json" output="false" hint="The owner's private notes on a booking (window 95)." {

		var response = { "success": false };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.bookingId)) {
			response[ "success" ] = application.bookings.saveNotes(val(arguments.bookingId), arguments.notes);
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	private void function forgetBookingToken(
		required string token
	) output="false" {
		lock scope="session" type="exclusive" timeout="10" {
			if (structKeyExists(session, "bookingTokens") and isStruct(session.bookingTokens)) {
				structDelete(session.bookingTokens, arguments.token);
			}
		}
	}

	/* ********************************************************************************************************************
		Bookings: booking types and the owner's hours (2026-10-14), managed by application.bookings (models/Bookings.cfc) from
		the Booking types window (90), the booking type editor (91) and Hours (92).
	********************************************************************************************************************* */

	/* name, category, locations and status: not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. */
	remote function getBookingTypesForGrid(
		required string csrfToken = "",
		gridType = "kendo" hint="Either kendo or jsGrid",
		name = "",
		category = "",
		locations = "",
		status = ""
	) returnformat="json" output="false" hint="The Booking types grid (window 90), Kendo or jsGrid." {

		var data = [];
		var thisType = "";
		var locationNames = {};
		var thisLocation = "";
		var names = [];
		var locationId = "";
		var jsonString = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			if (application.serverProduct eq 'Lucee') { return "Invalid token"; } else { return serializeJSON("Invalid token"); }
		}
		secureFunction('EditServerSetting');

		for (thisLocation in application.locations.getLocations()) {
			locationNames[thisLocation.locationOptionId] = thisLocation.label;
		}
		for (thisType in application.bookings.getBookingTypes()) {
			names = [];
			for (locationId in thisType.locationIds) {
				if (structKeyExists(locationNames, locationId)) { arrayAppend(names, locationNames[locationId]); }
			}
			arrayAppend(data, [
				"BookingTypeId": thisType.bookingTypeId,
				"Name": thisType.name,
				"Category": thisType.category,
				"Length": thisType.durationMinutes & " min" & (thisType.bookingMode eq "group" ? " (group of " & thisType.groupSize & ")" : ""),
				"Price": thisType.price gt 0 ? application.payments.formatMoney(thisType.price) : "Free",
				"Locations": arrayToList(names, ", "),
				"SortOrder": thisType.sortOrder,
				"Status": thisType.active ? "Active" : "Not active"
			]);
		}

		if (arguments.gridType eq 'jsGrid') {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data");
			}
		} else {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "");
			}
		}
		return jsonString;
	}

	remote function saveBookingType(
		required string csrfToken = "",
		string bookingTypeJson = "{}"
	) returnformat="json" output="false" hint="Saves a booking type from the booking type editor (window 91)." {

		var response = { "success": false, "errorMessage": "", "bookingTypeId": 0 };
		var typeData = "";
		var saveResult = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {
			try {
				typeData = deserializeJson(arguments.bookingTypeJson);
				if (not isStruct(typeData)) { typeData = {}; }
				saveResult = application.bookings.saveBookingType(typeData);
				response[ "success" ] = saveResult.success;
				response[ "bookingTypeId" ] = saveResult.bookingTypeId;
				response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>");
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The booking type could not be saved: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteBookingType(
		required string csrfToken = "",
		required bookingTypeId = "0"
	) returnformat="json" output="false" hint="Deletes a booking type (Booking types window 90)." {

		var response = { "success": false, "errorMessage": "" };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.bookingTypeId)) {
			try {
				// "deleted", or "off" when people booked it (switched off instead, so their bookings keep it; 2026-11-20).
				local.deleteResult = application.bookings.deleteBookingType(val(arguments.bookingTypeId));
				response[ "success" ] = len(local.deleteResult) gt 0;
				response[ "switchedOff" ] = local.deleteResult eq "off";
				if (not response.success) {
					response[ "errorMessage" ] = "That booking type no longer exists.";
				}
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The booking type could not be deleted: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveBookingHours(
		required string csrfToken = "",
		locationOptionId = "0",
		own = "true",
		string daysJson = "[]" hint="JSON: 7 arrays (Sunday first) of { start, end }."
	) returnformat="json" output="false" hint="Saves the weekly hours of the general schedule or one location (Hours window 92)." {

		var response = { "success": false, "errorMessage": "" };
		var days = "";
		var saveResult = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {
			try {
				days = deserializeJson(arguments.daysJson);
				if (not isArray(days)) { days = []; }
				while (arrayLen(days) lt 7) { arrayAppend(days, []); }
				saveResult = application.bookings.saveHours(isNumeric(arguments.locationOptionId) ? val(arguments.locationOptionId) : 0, isBoolean(arguments.own) and arguments.own, days);
				response[ "success" ] = saveResult.success;
				response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>");
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The hours could not be saved: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveAvailabilityException(
		required string csrfToken = "",
		string exceptionJson = "{}"
	) returnformat="json" output="false" hint="Adds a day off or a day with different hours (Hours window 92)." {

		var response = { "success": false, "errorMessage": "" };
		var exceptionData = "";
		var saveResult = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {
			try {
				exceptionData = deserializeJson(arguments.exceptionJson);
				if (not isStruct(exceptionData)) { exceptionData = {}; }
				saveResult = application.bookings.saveException(exceptionData);
				response[ "success" ] = saveResult.success;
				response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>");
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The day could not be saved: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteAvailabilityException(
		required string csrfToken = "",
		required availabilityExceptionId = "0"
	) returnformat="json" output="false" hint="Removes a day off or changed day (Hours window 92)." {

		var response = { "success": false, "errorMessage": "" };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.availabilityExceptionId)) {
			response[ "success" ] = application.bookings.deleteException(val(arguments.availabilityExceptionId));
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

}
