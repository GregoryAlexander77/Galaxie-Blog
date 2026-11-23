<cfcomponent displayName="Events" extends="ApiBase" output="false" hint="Events and their sign-ups (RSVPs), including paid sign-ups. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	
	<!--- ****************************************************************************************************************
		Events (2026-10-15): a post with event details. See models/Events.cfc and admin/adminInterface/eventDetail.cfm.
	***************************************************************************************************************** --->

	<cffunction name="saveEvent" access="remote" returnformat="json" output="false" hint="Adds or updates the event on a post (admin).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="startDate" type="string" required="false" default="">
		<cfargument name="startTime" type="string" required="false" default="">
		<cfargument name="endDate" type="string" required="false" default="">
		<cfargument name="endTime" type="string" required="false" default="">
		<cfargument name="allDay" required="false" default="false">
		<cfargument name="timeZone" type="string" required="false" default="">
		<cfargument name="locationIds" type="string" required="false" default="">
		<cfargument name="status" type="string" required="false" default="scheduled">
		<cfargument name="organizerName" type="string" required="false" default="">
		<cfargument name="organizerUrl" type="string" required="false" default="">
		<cfargument name="cost" type="string" required="false" default="">
		<cfargument name="ticketUrl" type="string" required="false" default="">
		<cfargument name="webFormId" required="false" default="0" hint="The RSVP form (0 = no RSVP).">
		<cfargument name="capacity" type="string" required="false" default="">
		<cfargument name="askPartySize" required="false" default="false">
		<cfargument name="maxPartySize" type="string" required="false" default="1">
		<cfargument name="rsvpClosesDate" type="string" required="false" default="">
		<cfargument name="rsvpClosesTime" type="string" required="false" default="">
		<cfargument name="price" type="string" required="false" default="" hint="Per person; empty or 0 = free.">
		<cfargument name="refundHours" type="string" required="false" default="24">
		<!--- The member group signing up gives (2026-11-19, members-only step 7). --->
		<cfargument name="memberGroupId" required="false" default="0">
		<cfargument name="memberGroupUntil" type="string" required="false" default="always">
		<cfset var result = {}>
		<cfset var response = { "success": false, "errors": [] }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId)>
			<cfset result = application.events.saveEvent(val(arguments.postId), {
				startDate: arguments.startDate, startTime: arguments.startTime, endDate: arguments.endDate, endTime: arguments.endTime,
				allDay: isBoolean(arguments.allDay) and arguments.allDay, timeZone: arguments.timeZone, locationIds: arguments.locationIds,
				status: arguments.status, organizerName: arguments.organizerName, organizerUrl: arguments.organizerUrl,
				cost: arguments.cost, ticketUrl: arguments.ticketUrl,
				webFormId: arguments.webFormId, capacity: arguments.capacity, askPartySize: isBoolean(arguments.askPartySize) and arguments.askPartySize,
				maxPartySize: arguments.maxPartySize, rsvpClosesDate: arguments.rsvpClosesDate, rsvpClosesTime: arguments.rsvpClosesTime,
				price: arguments.price, refundHours: arguments.refundHours
			})>
			<cfset response = { "success": result.success, "errors": result.errors, "signupsLeft": 0 }>
			<!--- A cancelled event that still has people signed up: the window offers Cancel all and refund. --->
			<cfif result.success and arguments.status eq "cancelled">
				<cfset response[ "signupsLeft" ] = application.events.getRsvpState(application.events.getEvent(val(arguments.postId))).taken>
			</cfif>
			<!--- The post shows the event, so its cached page has to be made again. --->
			<cfif result.success>
				<!--- Its member group (step 7): everyone signed up gets the new one, and loses the old, when it changes. --->
				<cfif structKeyExists(application, "memberGroups")>
					<cfset local.groupBefore = application.events.getSetting(val(arguments.postId), "memberGroupAccess")>
					<cfset local.groupNow = application.memberGroups.groupAccessValue(arguments.memberGroupId, arguments.memberGroupUntil)>
					<cfif local.groupNow neq local.groupBefore>
						<cfset application.events.setSetting(val(arguments.postId), "memberGroupAccess", local.groupNow)>
						<cfset application.events.syncEventMemberGroups(val(application.events.getEvent(val(arguments.postId)).eventId ?: 0))>
					</cfif>
				</cfif>
				<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
				<!--- And the Upcoming Events pod and the Events page. --->
				<cfset application.events.flushListings()>
				<!--- The post editor shows a one-line summary beside its Event type (2026-10-16). --->
				<cfset response[ "when" ] = application.events.shortWhenText(application.events.getEvent(val(arguments.postId)))>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="adminAddRsvp" access="remote" returnformat="json" output="false"
			hint="Adds a sign-up for someone who signed up by phone, by email or in person (2026-10-16, the sign-ups window, 100). Confirmed straight away with no payment, even after sign-ups close or when the event is full - the owner decides. Optionally emails them the usual confirmation (with the calendar file and the cancel link). Returns { success, errorMessage }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="name" type="string" required="false" default="">
		<cfargument name="email" type="string" required="false" default="">
		<cfargument name="partySize" required="false" default="1">
		<cfargument name="locationOptionId" required="false" default="0">
		<cfargument name="sendEmail" required="false" default="true">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var ev = {}>
		<cfset var webForm = {}>
		<cfset var values = {}>
		<cfset var field = "">
		<cfset var gotEmail = false>
		<cfset var gotName = false>
		<cfset var people = 1>
		<cfset var placeId = 0>
		<cfset var submissionId = 0>
		<cfset var rsvp = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif not application.Udf.isLoggedIn()>
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset ev = isValid("integer", arguments.postId) ? application.events.getEvent(val(arguments.postId)) : {}>
		<cfif not structIsEmpty(ev) and ev.webFormId gt 0>
			<cfset webForm = application.webForms.getForm(webFormId = ev.webFormId)>
		</cfif>
		<cfif structIsEmpty(ev)>
			<cfset response[ "errorMessage" ] = "This post isn't an event any more.">
		<cfelseif structIsEmpty(webForm)>
			<cfset response[ "errorMessage" ] = "Choose a sign-up form for the event first (the Event window, Sign-ups).">
		<cfelseif not len(trim(arguments.name))>
			<cfset response[ "errorMessage" ] = "Enter their name.">
		<cfelseif not isValid("email", trim(arguments.email))>
			<cfset response[ "errorMessage" ] = "Enter a valid email address.">
		<cfelseif application.events.isSignedUp(ev.eventId, trim(arguments.email))>
			<cfset response[ "errorMessage" ] = "That email address already has a place.">
		</cfif>
		<cfif len(response.errorMessage)>
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<!--- The name and email go into the form's own first name and email fields, as if they had filled it in. --->
		<cfloop array="#webForm.fields#" index="field">
			<cfif not gotEmail and field.fieldType eq "email">
				<cfset values[field.fieldName] = trim(arguments.email)>
				<cfset gotEmail = true>
			<cfelseif not gotName and field.fieldType eq "text" and findNoCase("name", field.label)>
				<cfset values[field.fieldName] = trim(arguments.name)>
				<cfset gotName = true>
			</cfif>
		</cfloop>
		<cfif ev.askPartySize and isValid("integer", arguments.partySize) and arguments.partySize gte 1>
			<cfset people = min(int(arguments.partySize), 99)>
		</cfif>
		<cfif arrayLen(ev.locationIds) eq 1>
			<cfset placeId = ev.locationIds[1]>
		<cfelseif isValid("integer", arguments.locationOptionId) and arrayFind(ev.locationIds, int(arguments.locationOptionId))>
			<cfset placeId = int(arguments.locationOptionId)>
		</cfif>
		<cfset submissionId = application.webForms.saveSubmission(webForm, values, val(arguments.postId), { eventId: ev.eventId, partySize: people, locationOptionId: placeId, amountTotal: 0 })>
		<cfif isBoolean(arguments.sendEmail) and arguments.sendEmail>
			<cfset rsvp = application.events.getRsvp(submissionId = submissionId)>
			<cfif not structIsEmpty(rsvp)><cfset application.events.sendRsvpEmails(rsvp, "confirmed")></cfif>
		</cfif>
		<cfset response[ "success" ] = true>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getEventSignupForm" access="remote" returnformat="json" output="false"
			hint="The blog's own event sign-up form, made the first time it's asked for (Events.cfc getSignupFormId), for the event window's Use the sign-up form button (2026-10-16). Returns { success, webFormId, title }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfset var response = { "success": false, "webFormId": 0, "title": "" }>
		<cfset var signupForm = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "webFormId" ] = application.events.getSignupFormId()>
			<cfif response.webFormId gt 0>
				<cfset signupForm = application.webForms.getForm(webFormId = response.webFormId)>
				<cfset response[ "title" ] = structKeyExists(signupForm, "title") ? signupForm.title : "Sign up">
				<cfset response[ "success" ] = true>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getEventCardPreview" access="remote" returnformat="json" output="false"
			hint="The event card exactly as visitors see it at the top of the post (Events.cfc renderCard, the same call blogContentHtml.cfm makes), for the post editor's preview (2026-10-16). Empty when the post isn't an event.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfset var response = { "success": false, "html": "" }>
		<cfset var getPost = []>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId)>
			<cfset getPost = application.blog.posts.getPostByPostId(postId = val(arguments.postId), showPages = true, showBlogPosts = true, showPendingPosts = true, showRemovedPosts = true)>
			<cfif arrayLen(getPost)>
				<cfset response[ "html" ] = application.events.renderCard(postId = val(arguments.postId), title = getPost[1]["Title"], postUrl = application.blog.makeLink(isPage = getPost[1]["IsPage"], postAlias = getPost[1]["PostAlias"], datePosted = getPost[1]["DatePosted"]), preview = true)>
				<cfset response[ "success" ] = true>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteEvent" access="remote" returnformat="json" output="false"
			hint="Takes the event off a post (admin). Refused while someone has paid for a place that hasn't been refunded - they must be cancelled and refunded first (Cancel all and refund in the sign-ups window). With checkOnly, only reports the sign-ups, so the editor can ask first.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="checkOnly" required="false" default="false">
		<cfset var response = { "success": false, "signups": 0, "paid": 0, "errorMessage": "" }>
		<cfset var theEvent = {}>
		<cfset var thisRsvp = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId)>
			<!--- Who is still signed up, and who has paid for their place. --->
			<cfset theEvent = application.events.getEvent(val(arguments.postId))>
			<cfif not structIsEmpty(theEvent)>
				<cfloop array="#application.events.getRsvps(theEvent.eventId)#" index="thisRsvp">
					<!--- confirmed, or held = on the payment page now; cancelled and expired don't count. --->
					<cfif listFindNoCase("confirmed,held", thisRsvp.status)>
						<cfset response[ "signups" ]++>
						<cfif val(thisRsvp.amountPaid) gt 0 and thisRsvp.paymentStatus neq "refunded">
							<cfset response[ "paid" ]++>
						</cfif>
					</cfif>
				</cfloop>
			</cfif>
			<cfif isBoolean(arguments.checkOnly) and arguments.checkOnly>
				<cfset response[ "success" ] = true>
			<cfelseif response.paid gt 0>
				<cfset response[ "errorMessage" ] = response.paid & (response.paid eq 1 ? " person has" : " people have") & " paid for a place. Cancel and refund them first (Event sign-ups, Cancel all and refund), then remove the event.">
			<cfelse>
				<cfset response[ "success" ] = application.events.deleteEvent(val(arguments.postId))>
				<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
				<cfset application.events.flushListings()>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- ***************************************************************************************************************
		Event RSVPs (2026-10-15). Signing up goes through submitWebForm (with eventPostId). The cancel link in the confirmation
		email (?manageRsvp=<ManageToken>, assets/js/webForms.js) uses getManagedRsvp and cancelManagedRsvp - the token is the
		key, so no login. The owner's list is window 100 (admin/adminInterface/eventRsvps.cfm).
	***************************************************************************************************************** --->

	<cffunction name="getRsvpCheckoutResult" access="remote" returnformat="json" output="false"
			hint="When someone comes back from Stripe's payment page for an event (2026-10-15): whether the payment webhook has confirmed their place yet. Read only; the webhook is what confirms.">
		<cfargument name="sessionId" type="string" required="false" default="">
		<cfset var response = { "success": false, "paid": false, "title": "", "when": "", "partySize": 0, "how": "" }>
		<cfset var payment = application.payments.getPaymentBySession(trim(arguments.sessionId))>
		<cfset var rsvp = {}>
		<cfif not structIsEmpty(payment) and payment.submissionId gt 0>
			<cfset rsvp = application.events.getRsvp(submissionId = payment.submissionId)>
		</cfif>
		<cfif not structIsEmpty(rsvp) and not structIsEmpty(rsvp.ev)>
			<cfset response = {
				"success": true,
				"paid": rsvp.status eq "confirmed" and listFind("paid,partlyRefunded,refunded", payment.status) gt 0,
				"title": rsvp.title,
				"when": application.events.whenText(rsvp.ev),
				"partySize": rsvp.partySize,
				"how": structIsEmpty(rsvp.location) ? "" : rsvp.location.label
			}>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="cancelRsvpCheckout" access="remote" returnformat="json" output="false"
			hint="They came back from Stripe without paying: closes the payment page and frees the held places at once.">
		<cfargument name="token" type="string" required="false" default="">
		<cfset var response = { "success": false }>
		<cfset var rsvp = application.events.getRsvp(token = trim(arguments.token))>
		<cfset var sessionId = "">
		<cfif not structIsEmpty(rsvp) and rsvp.status eq "held">
			<cfset sessionId = application.payments.getOpenSessionForRsvp(rsvp.submissionId)>
			<cfif len(sessionId)>
				<cfset application.payments.expireCheckout(sessionId)>
				<cfset application.payments.setPaymentStatus(sessionId, "cancelled")>
			</cfif>
			<cfset application.events.expireHeldRsvp(rsvp.submissionId)>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getManagedRsvp" access="remote" returnformat="json" output="false" hint="A sign-up, by the token in its cancel link.">
		<cfargument name="token" type="string" required="false" default="">
		<cfset var response = { "success": false }>
		<cfset var rsvp = application.events.getRsvp(token = trim(arguments.token))>
		<cfif not structIsEmpty(rsvp) and not structIsEmpty(rsvp.ev)>
			<cfset response = {
				"success": true,
				"title": rsvp.title,
				"postUrl": rsvp.postUrl,
				"when": application.events.whenText(rsvp.ev),
				"partySize": rsvp.partySize,
				"how": structIsEmpty(rsvp.location) ? "" : rsvp.location.label,
				"status": rsvp.status,
				"canCancel": rsvp.canCancel,
				"paid": rsvp.amountPaid gt 0 ? application.payments.formatMoney(rsvp.amountPaid) : "",
				"refundNote": rsvp.amountPaid gt 0 and rsvp.canCancel ? (rsvp.refundOnCancel gt 0 ? "If you cancel now, " & application.payments.formatMoney(rsvp.refundOnCancel) & " is refunded to your card." : "It's too close to the start for a refund, so cancelling now doesn't refund your payment.") : ""
			}>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="cancelManagedRsvp" access="remote" returnformat="json" output="false" hint="Cancels a sign-up from its cancel link, frees its places and tells the owner.">
		<cfargument name="token" type="string" required="false" default="">
		<cfset var response = { "success": false, "message": "" }>
		<cfset var rsvp = {}>
		<cfset var refunded = 0>
		<cfset var refund = {}>
		<cfif cgi.request_method neq "POST">
			<cfset response[ "message" ] = "Please use the button to cancel.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset rsvp = application.events.getRsvp(token = trim(arguments.token))>
		<cfif structIsEmpty(rsvp)>
			<cfset response[ "message" ] = "We couldn't find this sign-up.">
		<cfelseif rsvp.status eq "cancelled">
			<cfset response[ "success" ] = true>
		<cfelseif not rsvp.canCancel>
			<cfset response[ "message" ] = "The event has started, so this can't be cancelled any more.">
		<cfelse>
			<!--- Inside the event form's lock, like signing up, so the freed places are counted correctly. --->
			<cflock name="galaxieWebForm_#rsvp.ev.webFormId#" type="exclusive" timeout="20">
				<cfset application.events.cancelRsvp(rsvp.submissionId)>
			</cflock>
			<!--- Paid: refunded when it's early enough (the event's refund hours). A refund problem is logged; the place is still cancelled. --->
			<cfif rsvp.refundOnCancel gt 0>
				<cfset refund = application.payments.refundRsvp(rsvp.submissionId, rsvp.refundOnCancel)>
				<cfset refunded = refund.refunded>
				<cfif refunded gt 0><cfset application.events.refreshRsvpPaymentStatus(rsvp.submissionId)></cfif>
			</cfif>
			<cfset application.events.sendRsvpEmails(rsvp, "cancelledByPerson", refunded)>
			<cfset response[ "success" ] = true>
			<cfset response[ "refunded" ] = refunded gt 0 ? application.payments.formatMoney(refunded) : "">
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="adminCancelRsvp" access="remote" returnformat="json" output="false" hint="The owner cancels a sign-up (window 100); the person is told by email.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="submissionId" required="false" default="0">
		<cfargument name="refund" required="false" default="true" hint="Refund what they paid online (an organizer cancelling normally does).">
		<cfset var response = { "success": false, "refunded": 0 }>
		<cfset var rsvp = {}>
		<cfset var refunded = 0>
		<cfset var refundResult = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.submissionId)>
			<cfset rsvp = application.events.getRsvp(submissionId = val(arguments.submissionId))>
			<cfif not structIsEmpty(rsvp) and rsvp.status eq "confirmed">
				<cflock name="galaxieWebForm_#rsvp.ev.webFormId#" type="exclusive" timeout="20">
					<cfset response[ "success" ] = application.events.cancelRsvp(rsvp.submissionId)>
				</cflock>
				<cfif response.success and rsvp.amountPaid gt 0 and isBoolean(arguments.refund) and arguments.refund>
					<cfset refundResult = application.payments.refundRsvp(rsvp.submissionId)>
					<cfset refunded = refundResult.refunded>
					<cfset response[ "refunded" ] = refunded>
					<cfif refunded gt 0><cfset application.events.refreshRsvpPaymentStatus(rsvp.submissionId)></cfif>
				</cfif>
				<cfif response.success><cfset application.events.sendRsvpEmails(rsvp, "cancelledByOwner", refunded)></cfif>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="adminCancelAllRsvps" access="remote" returnformat="json" output="false"
			hint="Cancel all and refund (window 100 and the Event window, 2026-10-15): cancels every confirmed sign-up of an event, refunds what each paid online in full, and emails each person; sign-ups still on the payment page are closed too. Returns { success, cancelled, refunded (formatted), refundProblems }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfset var response = { "success": false, "cancelled": 0, "refunded": "", "refundProblems": 0 }>
		<cfset var ev = {}>
		<cfset var item = {}>
		<cfset var rsvp = {}>
		<cfset var refundResult = {}>
		<cfset var refundedTotal = 0>
		<cfset var refundedOne = 0>
		<cfset var sessionId = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId)>
			<!--- Each refund is a call to Stripe, so a big event takes a while. --->
			<cfsetting requesttimeout="600">
			<cfset ev = application.events.getEvent(val(arguments.postId))>
			<cfif not structIsEmpty(ev)>
				<cfloop array="#application.events.getRsvps(ev.eventId)#" index="item">
					<cfif item.status eq "confirmed">
						<cfset rsvp = application.events.getRsvp(submissionId = item.submissionId)>
						<cfset refundedOne = 0>
						<cflock name="galaxieWebForm_#ev.webFormId#" type="exclusive" timeout="20">
							<cfset application.events.cancelRsvp(item.submissionId)>
						</cflock>
						<cfif rsvp.amountPaid gt 0>
							<cfset refundResult = application.payments.refundRsvp(item.submissionId)>
							<cfset refundedOne = refundResult.refunded>
							<cfif refundedOne gt 0>
								<cfset application.events.refreshRsvpPaymentStatus(item.submissionId)>
							<cfelseif application.payments.getRsvpPaymentTotals(item.submissionId).refundable gt 0>
								<!--- Cancelled anyway; the owner can refund this one in Stripe. Logged by Payments.cfc. --->
								<cfset response[ "refundProblems" ]++>
							</cfif>
						</cfif>
						<cfset refundedTotal = refundedTotal + refundedOne>
						<cfset application.events.sendRsvpEmails(rsvp, ev.status eq "cancelled" ? "eventCancelled" : "cancelledByOwner", refundedOne)>
						<cfset response[ "cancelled" ]++>
					<cfelseif item.status eq "held" and item.paying>
						<!--- On the payment page right now: close it, so nobody pays for a place that's gone. --->
						<cfset sessionId = application.payments.getOpenSessionForRsvp(item.submissionId)>
						<cfif len(sessionId)>
							<cfset application.payments.expireCheckout(sessionId)>
							<cfset application.payments.setPaymentStatus(sessionId, "cancelled")>
						</cfif>
						<cfset application.events.expireHeldRsvp(item.submissionId)>
					</cfif>
				</cfloop>
				<cfset response[ "success" ] = true>
				<cfset response[ "refunded" ] = refundedTotal gt 0 ? application.payments.formatMoney(refundedTotal) : "">
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="exportEventRsvps" access="remote" returntype="void" output="true" hint="Downloads an event's sign-ups as a CSV file (window 100).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfset var ev = {}>
		<cfset var fileName = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfcontent type="text/plain" reset="true"><cfoutput>Invalid token</cfoutput><cfabort>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif not application.Udf.isLoggedIn() or not isValid("integer", arguments.postId)>
			<cfheader statuscode="403">
			<cfcontent type="text/plain" reset="true"><cfoutput>Access denied</cfoutput><cfabort>
		</cfif>
		<cfset ev = application.events.getEvent(val(arguments.postId))>
		<cfif structIsEmpty(ev)>
			<cfheader statuscode="404">
			<cfcontent type="text/plain" reset="true"><cfoutput>That event no longer exists.</cfoutput><cfabort>
		</cfif>
		<cfset fileName = "event-" & val(arguments.postId) & "-signups-" & dateFormat(now(), "yyyy-mm-dd") & ".csv">
		<cfheader name="Content-Disposition" value="attachment; filename=#fileName#">
		<!--- The byte order mark makes Excel open the file as UTF-8. --->
		<cfcontent type="text/csv; charset=utf-8" reset="true"><cfoutput>#chr(65279)##application.events.getRsvpsCsv(ev)#</cfoutput><cfabort>
	</cffunction>

</cfcomponent>
	
