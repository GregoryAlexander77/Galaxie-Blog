<cfcomponent displayName="Bookings" extends="ApiBase" output="false" hint="Bookings: booking types, hours and exceptions, locations, the booking widget, managing and paying for bookings. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	<!--- ********************************************************************************************************************
		Bookings: locations (2026-10-14). Where bookings happen - in person, online or phone - managed by application.locations
		(models/Locations.cfc) from the Locations window (88) and the location editor (89). Same capability as Forms: the
		bookings that use these hold visitors' personal details.
	********************************************************************************************************************* --->

	<cffunction name="getLocationsForGrid" access="remote" returnformat="json" output="false"
			hint="The Locations grid (window 88), Kendo or jsGrid.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="no" default="kendo" hint="Either kendo or jsGrid">
		<!--- Not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. --->
		<cfargument name="label" required="no" default="">
		<cfargument name="kindLabel" required="no" default="">
		<cfargument name="details" required="no" default="">
		<cfargument name="status" required="no" default="">

		<cfset var data = []>
		<cfset var thisLocation = "">
		<cfset var kindLabels = { "inPerson": "In person", "online": "Online", "phone": "Phone" }>
		<cfset var jsonString = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfif application.serverProduct eq 'Lucee'><cfreturn "Invalid token"><cfelse><cfreturn serializeJSON("Invalid token")></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfloop array="#application.locations.getLocations()#" index="thisLocation">
			<cfset arrayAppend(data, [
				"LocationOptionId": thisLocation.locationOptionId,
				"Label": thisLocation.label,
				"KindLabel": kindLabels[thisLocation.kind],
				"Details": application.locations.getSummary(thisLocation),
				"SortOrder": thisLocation.sortOrder,
				"Status": thisLocation.active ? "Active" : "Not active"
			])>
		</cfloop>

		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfif arguments.gridType eq 'jsGrid'>
				<cfinvokeargument name="includeDataHandle" value="true">
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">
			</cfif>
		</cfinvoke>
		<cfreturn jsonString>
	</cffunction>

	<cffunction name="saveLocation" access="remote" returnformat="json" output="false"
			hint="Saves a location from the location editor (window 89).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="locationJson" type="string" default="{}" required="false" hint="JSON: locationOptionId, kind, label, venueName, address, onlineLinkMode, onlineUrl, phoneDirection, phoneNumber, instructions, active, sortOrder.">

		<cfset var response = { "success": false, "errorMessage": "", "locationOptionId": 0 }>
		<cfset var locationData = "">
		<cfset var saveResult = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset locationData = deserializeJson(arguments.locationJson)>
				<cfif not isStruct(locationData)>
					<cfset locationData = {}>
				</cfif>
				<cfset saveResult = application.locations.saveLocation(locationData)>
				<cfset response[ "success" ] = saveResult.success>
				<cfset response[ "locationOptionId" ] = saveResult.locationOptionId>
				<!--- The event posts showing this location have it in their cached pages (2026-10-19). --->
				<cfif saveResult.success and val(saveResult.locationOptionId)>
					<cfset application.events.flushEventPosts(application.events.getPostIdsForLocation(val(saveResult.locationOptionId)))>
				</cfif>
				<cfset response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>")>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The location could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteLocation" access="remote" returnformat="json" output="false"
			hint="Deletes a location (Locations window 88).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="locationOptionId" default="0" required="true">

		<cfset var response = { "success": false, "errorMessage": "" }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.locationOptionId)>
			<cftry>
				<!--- A location a booking type still offers can't be deleted (2026-10-14): uncheck it there, or make it inactive. --->
				<cfset local.usedBy = application.bookings.getTypesUsingLocation(val(arguments.locationOptionId))>
				<cfif arrayLen(local.usedBy)>
					<cfset response[ "errorMessage" ] = "This location is offered by " & encodeForHtml(arrayToList(local.usedBy, ", ")) & ". Uncheck it in those booking types first, or edit the location and uncheck Active to stop offering it.">
				<!--- ...or an event (2026-10-15). --->
				<cfelseif application.events.isLocationUsed(val(arguments.locationOptionId))>
					<cfset response[ "errorMessage" ] = "An event uses this location. Choose another location in that event first, or edit the location and uncheck Active to stop offering it.">
				<cfelse>
					<cfset response[ "success" ] = application.locations.deleteLocation(val(arguments.locationOptionId))>
					<cfif not response.success>
						<cfset response[ "errorMessage" ] = "That location no longer exists.">
					<cfelse>
						<!--- Its own hours and days off go with it. --->
						<cfset application.bookings.deleteLocationSchedule(val(arguments.locationOptionId))>
					</cfif>
				</cfif>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The location could not be deleted: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- ********************************************************************************************************************
		Bookings on the site (2026-10-14): the booking widget placed in a post or page (assets/js/bookings.js). Public, like the
		Forms methods: getBookingWidget hands out a one-time token kept in the visitor's session, getBookingSlots lists free times,
		getBookingQuestions the type's intake questions, and submitBooking checks everything again (token, time, hidden field,
		rate limit, captcha, answers) and books the time inside one lock, so two visitors can't take the same time.
	********************************************************************************************************************* --->

	<cffunction name="saveBookingPage" access="remote" returnformat="json" output="false"
			hint="Makes a page a booking page, or changes what it offers (2026-10-17, the Booking page window, 104). Returns { success, errorMessage, label }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="offer" type="string" required="false" default="">
		<cfset var response = { "success": false, "errorMessage": "", "label": "" }>
		<cfset var result = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and arguments.postId gt 0>
			<cfset result = application.bookings.setPageOffer(val(arguments.postId), arguments.offer)>
			<cfset response[ "success" ] = result.success>
			<cfset response[ "errorMessage" ] = arrayToList(result.errors, " ")>
			<cfif result.success>
				<cfset response[ "label" ] = application.bookings.offerLabel(trim(arguments.offer))>
				<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="removeBookingPage" access="remote" returnformat="json" output="false"
			hint="Makes a booking page an ordinary page again: the booking form comes off, the page stays (2026-10-17). Returns { success }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and arguments.postId gt 0>
			<cfset application.bookings.removePage(val(arguments.postId))>
			<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getBookingWidget" access="remote" returnformat="json" output="false"
			hint="The booking types for a booking widget (one type by alias, or all of them for *), as visitors see them, with a token for sending.">
		<cfargument name="alias" type="string" required="false" default="*">

		<cfset var response = { "success": false, "types": [], "token": "", "captcha": false, "timeZone": "" }>
		<cfset var typeAlias = trim(arguments.alias) eq "*" ? "" : left(trim(arguments.alias), 100)>
		<cfset var token = "">
		<cfset var key = "">

		<cfset response[ "types" ] = application.bookings.getPublicTypes(typeAlias)>
		<cfset response[ "timeZone" ] = application.blog.getBlogTimeZoneId()>
		<cfif arrayLen(response.types) and len(response.timeZone)>
			<cfset token = lCase(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"))>
			<cflock scope="session" type="exclusive" timeout="10">
				<cfif not structKeyExists(session, "bookingTokens") or not isStruct(session.bookingTokens)>
					<cfset session.bookingTokens = {}>
				</cfif>
				<cfloop collection="#session.bookingTokens#" item="key">
					<cfif dateDiff("h", session.bookingTokens[key], now()) gte 6>
						<cfset structDelete(session.bookingTokens, key)>
					</cfif>
				</cfloop>
				<cfif structCount(session.bookingTokens) gte 20>
					<cfset session.bookingTokens = {}>
				</cfif>
				<cfset session.bookingTokens[token] = now()>
			</cflock>
			<cfset response[ "token" ] = token>
			<cfset response[ "captcha" ] = captchaRequired()>
			<cfset response[ "success" ] = true>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getBookingSlots" access="remote" returnformat="json" output="false"
			hint="The free times of a booking type at a location between two dates (yyyy-mm-dd, the blog's time zone; at most about two months).">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="locationOptionId" required="false" default="0">
		<cfargument name="fromDate" type="string" required="false" default="">
		<cfargument name="toDate" type="string" required="false" default="">

		<cfset var response = { "success": false, "slots": [] }>
		<cfset var bookingType = application.bookings.getBookingType(alias = left(trim(arguments.alias), 100))>

		<cfif not structIsEmpty(bookingType) and bookingType.active and isNumeric(arguments.locationOptionId)>
			<cfset response[ "slots" ] = application.bookings.getSlots(bookingType, val(arguments.locationOptionId), left(trim(arguments.fromDate), 10), left(trim(arguments.toDate), 10))>
			<cfset response[ "success" ] = true>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getBookingQuestions" access="remote" returnformat="json" output="false"
			hint="The HTML of a booking type's intake questions (its form's fields, encoded by WebForms.cfc), or nothing when it asks none.">
		<cfargument name="alias" type="string" required="false" default="">

		<cfset var response = { "success": true, "html": "" }>
		<cfset var bookingType = application.bookings.getBookingType(alias = left(trim(arguments.alias), 100))>
		<cfset var webForm = "">

		<cfif not structIsEmpty(bookingType) and bookingType.active and bookingType.webFormId gt 0>
			<cfset webForm = application.webForms.getForm(webFormId = bookingType.webFormId)>
			<cfif not structIsEmpty(webForm)>
				<cfset response[ "html" ] = application.webForms.renderFieldsHtml(webForm.fields, "booking" & bookingType.bookingTypeId & "_", application.webForms.getChoiceCounts(webForm))>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="submitBooking" access="remote" returnformat="json" output="false"
			hint="Books a time from the booking widget. Everything is checked again here; nothing from the browser is trusted.">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="locationOptionId" required="false" default="0">
		<cfargument name="startLocal" type="string" required="false" default="">
		<cfargument name="partySize" required="false" default="1">
		<cfargument name="name" type="string" required="false" default="">
		<cfargument name="email" type="string" required="false" default="">
		<cfargument name="phone" type="string" required="false" default="">
		<cfargument name="visitorTimeZone" type="string" required="false" default="">
		<cfargument name="valuesJson" type="string" required="false" default="{}" hint="The intake answers, keyed by field name.">
		<cfargument name="token" type="string" required="false" default="">
		<cfargument name="captchaText" type="string" required="false" default="">
		<cfargument name="website" type="string" required="false" default="" hint="The hidden field only bots fill in.">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="returnUrl" type="string" required="false" default="" hint="The page the visitor books from; they come back to it from the payment page.">

		<cfset var response = { "success": false, "errors": {}, "message": "", "status": "", "detailsHtml": "", "locationLabel": "", "startUtc": "", "checkoutUrl": "" }>
		<cfset var checkout = "">
		<cfset var backTo = "">
		<cfset var bookingType = application.bookings.getBookingType(alias = left(trim(arguments.alias), 100))>
		<cfset var issued = "">
		<cfset var ip = cgi.remote_addr>
		<cfset var recent = []>
		<cfset var stamp = "">
		<cfset var key = "">
		<cfset var sent = {}>
		<cfset var intakeValues = {}>
		<cfset var checked = "">
		<cfset var webForm = {}>
		<cfset var booked = "">
		<cfset var meetLocation = "">

		<cfif structIsEmpty(bookingType) or not bookingType.active>
			<cfset response[ "message" ] = "This can't be booked any more.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<!--- The token: issued to this visitor's session by getBookingWidget, at least 3 seconds ago, used once. --->
		<cflock scope="session" type="exclusive" timeout="10">
			<cfif structKeyExists(session, "bookingTokens") and isStruct(session.bookingTokens) and structKeyExists(session.bookingTokens, arguments.token)>
				<cfset issued = session.bookingTokens[arguments.token]>
			</cfif>
		</cflock>
		<cfif not isDate(issued) or dateDiff("h", issued, now()) gte 6>
			<cfset response[ "message" ] = "This page has been open for a long time, or the booking was already sent. Please reload the page and try again.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif dateDiff("s", issued, now()) lt 3>
			<cfset response[ "message" ] = "That was very quick - please check the details and send them again.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<!--- The hidden field: answer as if it worked, book nothing. --->
		<cfif len(trim(arguments.website))>
			<cfset forgetBookingToken(arguments.token)>
			<cfset response[ "success" ] = true>
			<cfset response[ "status" ] = "confirmed">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<!--- At most 10 sends an hour from one address, shared with Forms. --->
		<cflock name="galaxieWebFormRateLimit" type="exclusive" timeout="10">
			<cfif not structKeyExists(application, "webFormRateLimit") or not isStruct(application.webFormRateLimit)>
				<cfset application.webFormRateLimit = {}>
			</cfif>
			<cfloop collection="#application.webFormRateLimit#" item="key">
				<cfset recent = []>
				<cfloop array="#application.webFormRateLimit[key]#" index="stamp">
					<cfif dateDiff("n", stamp, now()) lt 60><cfset arrayAppend(recent, stamp)></cfif>
				</cfloop>
				<cfif arrayLen(recent)><cfset application.webFormRateLimit[key] = recent><cfelse><cfset structDelete(application.webFormRateLimit, key)></cfif>
			</cfloop>
			<cfset recent = structKeyExists(application.webFormRateLimit, ip) ? application.webFormRateLimit[ip] : []>
			<cfif arrayLen(recent) gte 10>
				<cfset response[ "message" ] = "Too many bookings and forms have been sent from your connection in the last hour. Please try again later.">
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
		</cflock>

		<!--- The captcha (not for a signed-in user), as on the comment form. --->
		<cfif captchaRequired()>
			<cfif not structKeyExists(session, "captchaText") or not len(session.captchaText) or not len(trim(arguments.captchaText)) or trim(arguments.captchaText) neq session.captchaText>
				<cfset response[ "errors" ][ "captchaText" ] = "The text from the image did not match. Please try again.">
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
		</cfif>

		<!--- The intake answers, checked against the type's form. --->
		<cfif bookingType.webFormId gt 0>
			<cfset webForm = application.webForms.getForm(webFormId = bookingType.webFormId)>
			<cfif not structIsEmpty(webForm)>
				<cftry>
					<cfset sent = deserializeJSON(arguments.valuesJson)>
					<cfcatch type="any"><cfset sent = {}></cfcatch>
				</cftry>
				<cfif not isStruct(sent)><cfset sent = {}></cfif>
				<cfset checked = application.webForms.validateSubmission(webForm, sent, application.webForms.getChoiceCounts(webForm))>
				<cfif not checked.valid>
					<cfset response[ "errors" ] = checked.errors>
					<!--- Point out the visitor's own details too, so every problem shows at once. --->
					<cfif not len(trim(arguments.name))><cfset response[ "errors" ][ "name" ] = "Please enter your name."></cfif>
					<cfif not isValid("email", trim(arguments.email))><cfset response[ "errors" ][ "email" ] = "Please enter a valid email address."></cfif>
					<cfset response[ "message" ] = "Please check the highlighted details.">
					<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
				</cfif>
				<cfset intakeValues = checked.values>
			</cfif>
		</cfif>

		<!--- One lock for the whole blog's bookings: the owner is one person, so any booking can take time from any other. --->
		<cflock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20">
			<cfset booked = application.bookings.createBooking(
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
			)>
		</cflock>
		<cfif not booked.success>
			<cfset response[ "errors" ] = booked.errors>
			<cfset response[ "message" ] = len(booked.message) ? booked.message : "Please check the highlighted details.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<!--- Booked: spend the token and the captcha word, count it, and send back what the confirmation shows. --->
		<cfset forgetBookingToken(arguments.token)>
		<cfif structKeyExists(session, "captchaText")><cfset structDelete(session, "captchaText")></cfif>
		<cflock name="galaxieWebFormRateLimit" type="exclusive" timeout="10">
			<cfif not structKeyExists(application.webFormRateLimit, ip)><cfset application.webFormRateLimit[ip] = []></cfif>
			<cfset arrayAppend(application.webFormRateLimit[ip], now())>
		</cflock>
		<!--- Paid online (2026-10-15): send the visitor to Stripe's payment page. The time stays held until the payment webhook
		confirms it (api/stripeWebhook.cfm), which also sends the emails; nothing is confirmed from the browser. --->
		<cfif structKeyExists(booked, "paymentRequired") and booked.paymentRequired>
			<cfset backTo = listFirst(trim(arguments.returnUrl), "?##")>
			<cfif not len(backTo) or left(backTo, len(application.blogHostUrl)) neq application.blogHostUrl or reFind("[\s<>""']", backTo)>
				<cfset backTo = application.blogHostUrl & "/">
			</cfif>
			<cfset checkout = application.payments.createBookingCheckout(
				bookingId = booked.bookingId,
				purpose = booked.paymentPurpose,
				itemName = bookingType.name & (booked.paymentPurpose eq "deposit" ? " (deposit)" : ""),
				itemDescription = application.bookings.formatInZone(entityLoadByPK("Booking", booked.bookingId).getStartUtc(), application.blog.getBlogTimeZoneId()),
				amount = booked.amountDueNow,
				currencyCode = application.payments.getCurrency(),
				email = trim(arguments.email),
				successUrl = backTo & "?bookingCheckout={CHECKOUT_SESSION_ID}",
				cancelUrl = backTo & "?bookingCancelled=" & booked.manageToken
			)>
			<cfif not checkout.success>
				<cfset application.bookings.expireHeldBooking(booked.bookingId)>
				<cfset response[ "message" ] = checkout.message>
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
			<cfset response[ "success" ] = true>
			<cfset response[ "status" ] = "held">
			<cfset response[ "checkoutUrl" ] = checkout.url>
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<cfset meetLocation = application.locations.getLocation(val(arguments.locationOptionId))>
		<cfset response[ "success" ] = true>
		<cfset response[ "status" ] = booked.status>
		<cfset response[ "locationLabel" ] = meetLocation.label>
		<cfset response[ "detailsHtml" ] = application.locations.getDetailsHtml(meetLocation)>
		<cfset response[ "startUtc" ] = entityLoadByPK("Booking", booked.bookingId).getStartUtc()>
		<!--- The confirmation (or request) to the visitor and the notice to the owner. --->
		<cfset application.bookings.sendBookingEmails(booked.bookingId, "booked")>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- ********************************************************************************************************************
		Bookings: the visitor's own booking (2026-10-14), from the "Cancel or change this booking" link in their emails
		(?manageBooking=<token>, shown by assets/js/bookings.js). The long random token is the visitor's key; nothing else about
		them is needed, and nothing about other bookings is ever returned.
	********************************************************************************************************************* --->

	<cffunction name="getBookingsForCalendar" access="remote" returnformat="json" output="false"
			hint="The bookings between two dates for the admin calendar (window 96, 2026-10-15).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="fromDate" type="string" default="" required="false">
		<cfargument name="toDate" type="string" default="" required="false">
		<cfset var response = { "bookings": [] }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and reFind("^\d{4}-\d{2}-\d{2}$", arguments.fromDate) and reFind("^\d{4}-\d{2}-\d{2}$", arguments.toDate)>
			<cfset response[ "bookings" ] = application.bookings.getBookingsForCalendar(arguments.fromDate, arguments.toDate)>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>


	<cffunction name="newBookingsFeedAddress" access="remote" returnformat="json" output="false"
			hint="Makes a new secret address for the owner's bookings calendar feed (2026-10-15); the old one stops working.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfset var response = { "feedUrl": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfset application.bookings.newFeedKey()>
			<cfset response[ "feedUrl" ] = application.bookings.getFeedUrl()>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="startBalanceCheckout" access="remote" returnformat="json" output="false"
			hint="From the 'Pay the rest online' link in a client's email (2026-10-15): opens Stripe's payment page for what's still owed.">
		<cfargument name="token" type="string" required="false" default="">
		<cfset var response = { "success": false, "checkoutUrl": "", "message": "" }>
		<cfset var b = {}>
		<cfset var checkout = "">
		<cfif reFind("^[a-f0-9]{64}$", arguments.token)>
			<cfset b = application.bookings.getBooking(manageToken = arguments.token)>
		</cfif>
		<cfif structIsEmpty(b)>
			<cfset response[ "message" ] = "We couldn't find this booking. Please use the link in your most recent email.">
		<cfelseif b.balanceDue lte 0 or b.paymentStatus eq "paid">
			<cfset response[ "message" ] = "Thank you - this booking is already paid in full.">
		<cfelseif not application.bookings.canPayBalanceOnline(b)>
			<cfset response[ "message" ] = "This booking can't be paid online. Please pay at your session.">
		<cfelse>
			<cfset checkout = application.payments.createBookingCheckout(
				bookingId = b.bookingId,
				purpose = "balance",
				itemName = b.bookingType.name & " (the rest)",
				itemDescription = application.bookings.formatInZone(b.startUtc, b.timeZone),
				amount = b.balanceDue,
				currencyCode = len(b.currency) ? b.currency : application.payments.getCurrency(),
				email = b.email,
				successUrl = application.blogHostUrl & "/?bookingCheckout={CHECKOUT_SESSION_ID}",
				cancelUrl = application.blogHostUrl & "/?manageBooking=" & b.manageToken,
				expiresInMinutes = 1440
			)>
			<cfset response[ "success" ] = checkout.success>
			<cfset response[ "checkoutUrl" ] = checkout.url>
			<cfset response[ "message" ] = checkout.message>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="markBookingBalancePaid" access="remote" returnformat="json" output="false"
			hint="The owner records that what was left was paid at the session (window 95) (2026-10-15).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="bookingId" default="0" required="true">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.bookingId)>
			<cfset response[ "success" ] = application.bookings.applyBalancePayment(val(arguments.bookingId))>
			<cfif not response.success><cfset response[ "errorMessage" ] = "Nothing is owed on this booking."></cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="refundBookingPayment" access="remote" returnformat="json" output="false"
			hint="The owner refunds a booking's online payment, all or part, from the booking window (95) (2026-10-15).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="bookingId" default="0" required="true">
		<cfargument name="amount" default="0" required="false">
		<cfset var response = { "success": false, "errorMessage": "", "refunded": 0 }>
		<cfset var refund = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.bookingId) and isNumeric(arguments.amount)>
			<cfset refund = application.payments.refundBooking(val(arguments.bookingId), val(arguments.amount))>
			<cfif refund.success>
				<cfset application.bookings.refreshPaymentStatus(val(arguments.bookingId))>
			</cfif>
			<cfset response[ "success" ] = refund.success>
			<cfset response[ "refunded" ] = refund.refunded>
			<cfset response[ "errorMessage" ] = refund.message>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getBookingCheckoutResult" access="remote" returnformat="json" output="false"
			hint="When a visitor comes back from Stripe's payment page (2026-10-15): whether the payment webhook has confirmed their booking yet. Read only; the webhook is what confirms.">
		<cfargument name="sessionId" type="string" required="false" default="">
		<cfset var response = { "success": false, "paid": false, "purpose": "", "status": "", "typeName": "", "startUtc": "", "locationLabel": "", "detailsHtml": "" }>
		<cfset var payment = application.payments.getPaymentBySession(trim(arguments.sessionId))>
		<cfset var b = {}>
		<cfif not structIsEmpty(payment) and payment.bookingId gt 0>
			<cfset b = application.bookings.getBooking(bookingId = payment.bookingId)>
		</cfif>
		<cfif not structIsEmpty(b)>
			<cfset response[ "success" ] = true>
			<cfset response[ "status" ] = b.status>
			<!--- This payment, not the booking: the booking already shows the deposit as paid while the rest is on its way. --->
			<cfset response[ "paid" ] = listFind("paid,partlyRefunded,refunded", application.payments.getPaymentBySession(trim(arguments.sessionId)).status) gt 0>
			<cfset response[ "purpose" ] = payment.purpose>
			<cfset response[ "typeName" ] = structIsEmpty(b.bookingType) ? "" : b.bookingType.name>
			<cfset response[ "startUtc" ] = b.startUtc>
			<cfif response.paid and not structIsEmpty(b.location)>
				<cfset response[ "locationLabel" ] = b.location.label>
				<cfset response[ "detailsHtml" ] = application.locations.getDetailsHtml(b.location)>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="cancelBookingCheckout" access="remote" returnformat="json" output="false"
			hint="The visitor came back from Stripe without paying (2026-10-15): closes the payment page and releases the held time at once.">
		<cfargument name="token" type="string" required="false" default="">
		<cfset var response = { "success": false }>
		<cfset var b = {}>
		<cfset var sessionId = "">
		<cfif reFind("^[a-f0-9]{64}$", arguments.token)>
			<cfset b = application.bookings.getBooking(manageToken = arguments.token)>
		</cfif>
		<cfif not structIsEmpty(b) and b.status eq "held">
			<cfset sessionId = application.payments.getOpenSessionForBooking(b.bookingId)>
			<cfif len(sessionId)>
				<cfset application.payments.expireCheckout(sessionId)>
				<cfset application.payments.setPaymentStatus(sessionId, "cancelled")>
			</cfif>
			<cfset application.bookings.expireHeldBooking(b.bookingId)>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getManagedBooking" access="remote" returnformat="json" output="false"
			hint="The visitor's booking for their manage link.">
		<cfargument name="token" type="string" required="false" default="">

		<cfset var response = { "success": false }>
		<cfset var b = application.bookings.getBooking(manageToken = left(trim(arguments.token), 64))>

		<cfif not structIsEmpty(b) and not structIsEmpty(b.bookingType)>
			<cfset response = {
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
			}>
			<!--- What cancelling would give back (2026-10-15). --->
			<cfif b.amountPaid gt 0 and application.bookings.canChange(b)>
				<cfset local.refundNow = application.bookings.getRefundOnCancel(b)>
				<cfif local.refundNow gt 0>
					<cfset response[ "refundNote" ] = "If you cancel now, " & application.payments.formatMoney(local.refundNow, b.currency) & " will be refunded to your card.">
				<cfelseif b.bookingType.refundHours gt 0>
					<cfset response[ "refundNote" ] = "Cancelling less than " & b.bookingType.refundHours & " hours before isn't refunded automatically.">
				<cfelse>
					<cfset response[ "refundNote" ] = "Cancelling isn't refunded automatically.">
				</cfif>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="cancelManagedBooking" access="remote" returnformat="json" output="false"
			hint="Cancels the visitor's booking from their manage link, frees the time, and emails both sides.">
		<cfargument name="token" type="string" required="false" default="">

		<cfset var response = { "success": false, "message": "" }>
		<cfset var b = application.bookings.getBooking(manageToken = left(trim(arguments.token), 64))>

		<cfif structIsEmpty(b) or not application.bookings.canChange(b)>
			<cfset response[ "message" ] = "This booking can't be cancelled any more.">
		<cfelse>
			<!--- Worked out before cancelling, while the booking still counts as upcoming (2026-10-15). --->
			<cfset local.refundNow = application.bookings.getRefundOnCancel(b)>
			<cflock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20">
				<cfset response[ "success" ] = application.bookings.setStatus(b.bookingId, "cancelled")>
			</cflock>
			<cfif response.success>
				<cfif local.refundNow gt 0>
					<cfset local.refund = application.payments.refundBooking(b.bookingId)>
					<cfif local.refund.success>
						<cfset application.bookings.refreshPaymentStatus(b.bookingId)>
						<cfset response[ "message" ] = application.payments.formatMoney(local.refund.refunded, b.currency) & " is being refunded to your card.">
					<cfelse>
						<cfset response[ "message" ] = "Your refund couldn't be made automatically; the owner has been told and will sort it out.">
					</cfif>
				</cfif>
				<cfset application.bookings.sendBookingEmails(b.bookingId, "cancelledByVisitor")>
				<!--- For the admin home's Up next row (5.0): the client changed a booking. --->
				<cfset application.blog.getAdminHome().noteBookingChange(b.bookingId, "cancelled")>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="rescheduleManagedBooking" access="remote" returnformat="json" output="false"
			hint="Moves the visitor's booking to another free time from their manage link, and emails both sides.">
		<cfargument name="token" type="string" required="false" default="">
		<cfargument name="startLocal" type="string" required="false" default="">

		<cfset var response = { "success": false, "message": "", "startUtc": "" }>
		<cfset var b = application.bookings.getBooking(manageToken = left(trim(arguments.token), 64))>
		<cfset var moved = "">

		<cfif structIsEmpty(b)>
			<cfset response[ "message" ] = "This booking can't be changed any more.">
		<cfelse>
			<cflock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20">
				<cfset moved = application.bookings.rescheduleBooking(b.bookingId, left(trim(arguments.startLocal), 16))>
			</cflock>
			<cfset response[ "success" ] = moved.success>
			<cfset response[ "message" ] = moved.message>
			<cfif moved.success>
				<cfset response[ "startUtc" ] = application.bookings.getBooking(bookingId = b.bookingId).startUtc>
				<cfset application.bookings.sendBookingEmails(b.bookingId, "rescheduled")>
				<cfset application.blog.getAdminHome().noteBookingChange(b.bookingId, "moved")>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getManagedBookingSlots" access="remote" returnformat="json" output="false"
			hint="Free times to move the visitor's booking to (their own booking's time counts as free).">
		<cfargument name="token" type="string" required="false" default="">
		<cfargument name="fromDate" type="string" required="false" default="">
		<cfargument name="toDate" type="string" required="false" default="">

		<cfset var response = { "success": false, "slots": [] }>
		<cfset var b = application.bookings.getBooking(manageToken = left(trim(arguments.token), 64))>

		<cfif not structIsEmpty(b) and not structIsEmpty(b.bookingType) and application.bookings.canChange(b)>
			<cfset response[ "slots" ] = application.bookings.getSlots(b.bookingType, b.locationOptionId, left(trim(arguments.fromDate), 10), left(trim(arguments.toDate), 10), b.bookingId)>
			<cfset response[ "success" ] = true>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- ********************************************************************************************************************
		Bookings: the owner's list (2026-10-14) - the Bookings list (window 94) and one booking (window 95).
	********************************************************************************************************************* --->

	<cffunction name="getBookingsForGrid" access="remote" returnformat="json" output="false"
			hint="The Bookings grid (window 94), Kendo or jsGrid: upcoming, past or all.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="no" default="kendo" hint="Either kendo or jsGrid">
		<cfargument name="range" required="no" default="upcoming">
		<!--- Not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. --->
		<cfargument name="when" required="no" default="">
		<cfargument name="typeName" required="no" default="">
		<cfargument name="clientName" required="no" default="">
		<cfargument name="statusLabel" required="no" default="">

		<cfset var data = []>
		<cfset var thisBooking = "">
		<cfset var statusText = { "pending": "Waiting for approval", "confirmed": "Confirmed", "cancelled": "Cancelled", "completed": "Completed", "noShow": "No-show", "held": "Waiting for payment", "expired": "Not paid - time released" }>
		<cfset var jsonString = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfif application.serverProduct eq 'Lucee'><cfreturn "Invalid token"><cfelse><cfreturn serializeJSON("Invalid token")></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfloop array="#application.bookings.getBookingsForList(listFind('upcoming,past,all', arguments.range) ? arguments.range : 'upcoming')#" index="thisBooking">
			<cfset arrayAppend(data, [
				"BookingId": thisBooking.bookingId,
				"When": thisBooking.startLocal & " - " & right(thisBooking.endLocal, 5),
				"TypeName": thisBooking.typeName,
				"LocationLabel": thisBooking.locationLabel,
				"ClientName": thisBooking.name & (thisBooking.partySize gt 1 ? " (+" & (thisBooking.partySize - 1) & ")" : ""),
				"Email": thisBooking.email,
				"Status": thisBooking.status,
				"StatusLabel": structKeyExists(statusText, thisBooking.status) ? statusText[thisBooking.status] : thisBooking.status
			])>
		</cfloop>

		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfif arguments.gridType eq 'jsGrid'>
				<cfinvokeargument name="includeDataHandle" value="true">
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">
			</cfif>
		</cfinvoke>
		<cfreturn jsonString>
	</cffunction>

	<cffunction name="setBookingStatus" access="remote" returnformat="json" output="false"
			hint="The owner approves, cancels, or marks a booking completed or no-show (window 95). Approving and cancelling email the visitor.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="bookingId" default="0" required="true">
		<cfargument name="status" type="string" default="" required="true">
		<cfargument name="message" type="string" default="" required="false" hint="An optional note to the visitor when cancelling.">
		<cfargument name="refund" type="string" default="" required="false" hint="true: refund what was paid online when cancelling.">

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var b = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.bookingId)>
			<cfset b = application.bookings.getBooking(bookingId = val(arguments.bookingId))>
			<cfif structIsEmpty(b)>
				<cfset response[ "errorMessage" ] = "That booking no longer exists.">
			<cfelse>
				<cflock name="galaxieBookings_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="20">
					<cfset response[ "success" ] = application.bookings.setStatus(b.bookingId, arguments.status)>
				</cflock>
				<cfif response.success and arguments.status eq "confirmed" and b.status eq "pending">
					<cfset application.bookings.sendBookingEmails(b.bookingId, "approved")>
					<!--- Member notifications (2026-11-16): the person who booked, if they are a member. --->
					<cfif structKeyExists(application, "members")>
						<cfset local.when = b.startLocal>
						<cfif isDate(local.when)><cfset local.when = dateFormat(local.when, "mmm d") & ", " & timeFormat(local.when, "h:mm tt")></cfif>
						<cfset application.members.tellMember(b.email, { "kind": "bookingApproved", "what": isStruct(b.bookingType) ? (b.bookingType.name ?: "") : toString(b.bookingType), "when": local.when })>
					</cfif>
				<cfelseif response.success and arguments.status eq "cancelled" and listFind("confirmed,pending", b.status)>
					<cfif arguments.refund eq "true">
						<cfset local.refund = application.payments.refundBooking(b.bookingId)>
						<cfif local.refund.success>
							<cfset application.bookings.refreshPaymentStatus(b.bookingId)>
						<cfelseif len(local.refund.message) and local.refund.message neq "There's nothing left to refund.">
							<cfset response[ "errorMessage" ] = "The booking is cancelled, but the refund didn't go through: " & local.refund.message>
						</cfif>
					</cfif>
					<cfset application.bookings.sendBookingEmails(b.bookingId, "cancelledByOwner", left(arguments.message, 2000))>
				</cfif>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveBookingNotes" access="remote" returnformat="json" output="false"
			hint="The owner's private notes on a booking (window 95).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="bookingId" default="0" required="true">
		<cfargument name="notes" type="string" default="" required="false">

		<cfset var response = { "success": false }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.bookingId)>
			<cfset response[ "success" ] = application.bookings.saveNotes(val(arguments.bookingId), arguments.notes)>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="forgetBookingToken" access="private" returntype="void" output="false">
		<cfargument name="token" type="string" required="true">
		<cflock scope="session" type="exclusive" timeout="10">
			<cfif structKeyExists(session, "bookingTokens") and isStruct(session.bookingTokens)>
				<cfset structDelete(session.bookingTokens, arguments.token)>
			</cfif>
		</cflock>
	</cffunction>

	<!--- ********************************************************************************************************************
		Bookings: booking types and the owner's hours (2026-10-14), managed by application.bookings (models/Bookings.cfc) from
		the Booking types window (90), the booking type editor (91) and Hours (92).
	********************************************************************************************************************* --->

	<cffunction name="getBookingTypesForGrid" access="remote" returnformat="json" output="false"
			hint="The Booking types grid (window 90), Kendo or jsGrid.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="no" default="kendo" hint="Either kendo or jsGrid">
		<!--- Not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. --->
		<cfargument name="name" required="no" default="">
		<cfargument name="category" required="no" default="">
		<cfargument name="locations" required="no" default="">
		<cfargument name="status" required="no" default="">

		<cfset var data = []>
		<cfset var thisType = "">
		<cfset var locationNames = {}>
		<cfset var thisLocation = "">
		<cfset var names = []>
		<cfset var locationId = "">
		<cfset var jsonString = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfif application.serverProduct eq 'Lucee'><cfreturn "Invalid token"><cfelse><cfreturn serializeJSON("Invalid token")></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfloop array="#application.locations.getLocations()#" index="thisLocation">
			<cfset locationNames[thisLocation.locationOptionId] = thisLocation.label>
		</cfloop>
		<cfloop array="#application.bookings.getBookingTypes()#" index="thisType">
			<cfset names = []>
			<cfloop array="#thisType.locationIds#" index="locationId">
				<cfif structKeyExists(locationNames, locationId)><cfset arrayAppend(names, locationNames[locationId])></cfif>
			</cfloop>
			<cfset arrayAppend(data, [
				"BookingTypeId": thisType.bookingTypeId,
				"Name": thisType.name,
				"Category": thisType.category,
				"Length": thisType.durationMinutes & " min" & (thisType.bookingMode eq "group" ? " (group of " & thisType.groupSize & ")" : ""),
				"Price": thisType.price gt 0 ? application.payments.formatMoney(thisType.price) : "Free",
				"Locations": arrayToList(names, ", "),
				"SortOrder": thisType.sortOrder,
				"Status": thisType.active ? "Active" : "Not active"
			])>
		</cfloop>

		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfif arguments.gridType eq 'jsGrid'>
				<cfinvokeargument name="includeDataHandle" value="true">
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">
			</cfif>
		</cfinvoke>
		<cfreturn jsonString>
	</cffunction>

	<cffunction name="saveBookingType" access="remote" returnformat="json" output="false"
			hint="Saves a booking type from the booking type editor (window 91).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="bookingTypeJson" type="string" default="{}" required="false">

		<cfset var response = { "success": false, "errorMessage": "", "bookingTypeId": 0 }>
		<cfset var typeData = "">
		<cfset var saveResult = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset typeData = deserializeJson(arguments.bookingTypeJson)>
				<cfif not isStruct(typeData)><cfset typeData = {}></cfif>
				<cfset saveResult = application.bookings.saveBookingType(typeData)>
				<cfset response[ "success" ] = saveResult.success>
				<cfset response[ "bookingTypeId" ] = saveResult.bookingTypeId>
				<cfset response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>")>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The booking type could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteBookingType" access="remote" returnformat="json" output="false"
			hint="Deletes a booking type (Booking types window 90).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="bookingTypeId" default="0" required="true">

		<cfset var response = { "success": false, "errorMessage": "" }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.bookingTypeId)>
			<cftry>
				<!--- "deleted", or "off" when people booked it (switched off instead, so their bookings keep it; 2026-11-20). --->
				<cfset local.deleteResult = application.bookings.deleteBookingType(val(arguments.bookingTypeId))>
				<cfset response[ "success" ] = len(local.deleteResult) gt 0>
				<cfset response[ "switchedOff" ] = local.deleteResult eq "off">
				<cfif not response.success>
					<cfset response[ "errorMessage" ] = "That booking type no longer exists.">
				</cfif>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The booking type could not be deleted: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveBookingHours" access="remote" returnformat="json" output="false"
			hint="Saves the weekly hours of the general schedule or one location (Hours window 92).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="locationOptionId" default="0" required="false">
		<cfargument name="own" default="true" required="false">
		<cfargument name="daysJson" type="string" default="[]" required="false" hint="JSON: 7 arrays (Sunday first) of { start, end }.">

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var days = "">
		<cfset var saveResult = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset days = deserializeJson(arguments.daysJson)>
				<cfif not isArray(days)><cfset days = []></cfif>
				<cfloop condition="arrayLen(days) lt 7"><cfset arrayAppend(days, [])></cfloop>
				<cfset saveResult = application.bookings.saveHours(isNumeric(arguments.locationOptionId) ? val(arguments.locationOptionId) : 0, isBoolean(arguments.own) and arguments.own, days)>
				<cfset response[ "success" ] = saveResult.success>
				<cfset response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>")>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The hours could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveAvailabilityException" access="remote" returnformat="json" output="false"
			hint="Adds a day off or a day with different hours (Hours window 92).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="exceptionJson" type="string" default="{}" required="false">

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var exceptionData = "">
		<cfset var saveResult = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset exceptionData = deserializeJson(arguments.exceptionJson)>
				<cfif not isStruct(exceptionData)><cfset exceptionData = {}></cfif>
				<cfset saveResult = application.bookings.saveException(exceptionData)>
				<cfset response[ "success" ] = saveResult.success>
				<cfset response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>")>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The day could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteAvailabilityException" access="remote" returnformat="json" output="false"
			hint="Removes a day off or changed day (Hours window 92).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="availabilityExceptionId" default="0" required="true">

		<cfset var response = { "success": false, "errorMessage": "" }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.availabilityExceptionId)>
			<cfset response[ "success" ] = application.bookings.deleteException(val(arguments.availabilityExceptionId))>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

</cfcomponent>
	
