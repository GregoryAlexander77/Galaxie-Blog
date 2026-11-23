component displayName="Events" extends="ApiBase" output="false" hint="Events and their sign-ups (RSVPs), including paid sign-ups. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {



	/* ****************************************************************************************************************
		Events (2026-10-15): a post with event details. See models/Events.cfc and admin/adminInterface/eventDetail.cfm.
	***************************************************************************************************************** */

	remote function saveEvent(
		required string csrfToken="",
		postId="0",
		string startDate="",
		string startTime="",
		string endDate="",
		string endTime="",
		allDay="false",
		string timeZone="",
		string locationIds="",
		string status="scheduled",
		string organizerName="",
		string organizerUrl="",
		string cost="",
		string ticketUrl="",
		webFormId="0" hint="The RSVP form (0 = no RSVP).",
		string capacity="",
		askPartySize="false",
		string maxPartySize="1",
		string rsvpClosesDate="",
		string rsvpClosesTime="",
		string price="" hint="Per person; empty or 0 = free.",
		string refundHours="24",
		// The member group signing up gives (2026-11-19, members-only step 7).
		memberGroupId="0",
		string memberGroupUntil="always"
	) returnformat="json" output="false" hint="Adds or updates the event on a post (admin)." {
		var result = {};
		var response = { "success": false, "errors": [] };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId)) {
			result = application.events.saveEvent(val(arguments.postId), {
				startDate: arguments.startDate, startTime: arguments.startTime, endDate: arguments.endDate, endTime: arguments.endTime,
				allDay: isBoolean(arguments.allDay) and arguments.allDay, timeZone: arguments.timeZone, locationIds: arguments.locationIds,
				status: arguments.status, organizerName: arguments.organizerName, organizerUrl: arguments.organizerUrl,
				cost: arguments.cost, ticketUrl: arguments.ticketUrl,
				webFormId: arguments.webFormId, capacity: arguments.capacity, askPartySize: isBoolean(arguments.askPartySize) and arguments.askPartySize,
				maxPartySize: arguments.maxPartySize, rsvpClosesDate: arguments.rsvpClosesDate, rsvpClosesTime: arguments.rsvpClosesTime,
				price: arguments.price, refundHours: arguments.refundHours
			});
			response = { "success": result.success, "errors": result.errors, "signupsLeft": 0 };
			// A cancelled event that still has people signed up: the window offers Cancel all and refund.
			if (result.success and arguments.status eq "cancelled") {
				response[ "signupsLeft" ] = application.events.getRsvpState(application.events.getEvent(val(arguments.postId))).taken;
			}
			// The post shows the event, so its cached page has to be made again.
			if (result.success) {
				// Its member group (step 7): everyone signed up gets the new one, and loses the old, when it changes.
				if (structKeyExists(application, "memberGroups")) {
					local.groupBefore = application.events.getSetting(val(arguments.postId), "memberGroupAccess");
					local.groupNow = application.memberGroups.groupAccessValue(arguments.memberGroupId, arguments.memberGroupUntil);
					if (local.groupNow neq local.groupBefore) {
						application.events.setSetting(val(arguments.postId), "memberGroupAccess", local.groupNow);
						application.events.syncEventMemberGroups(val(application.events.getEvent(val(arguments.postId)).eventId ?: 0));
					}
				}
				application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
				// And the Upcoming Events pod and the Events page.
				application.events.flushListings();
				// The post editor shows a one-line summary beside its Event type (2026-10-16).
				response[ "when" ] = application.events.shortWhenText(application.events.getEvent(val(arguments.postId)));
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function adminAddRsvp(
		required string csrfToken="",
		postId="0",
		string name="",
		string email="",
		partySize="1",
		locationOptionId="0",
		sendEmail="true"
	) returnformat="json" output="false"
			hint="Adds a sign-up for someone who signed up by phone, by email or in person (2026-10-16, the sign-ups window, 100). Confirmed straight away with no payment, even after sign-ups close or when the event is full - the owner decides. Optionally emails them the usual confirmation (with the calendar file and the cancel link). Returns { success, errorMessage }." {
		var response = { "success": false, "errorMessage": "" };
		var ev = {};
		var webForm = {};
		var values = {};
		var field = "";
		var gotEmail = false;
		var gotName = false;
		var people = 1;
		var placeId = 0;
		var submissionId = 0;
		var rsvp = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (not application.Udf.isLoggedIn()) {
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		ev = isValid("integer", arguments.postId) ? application.events.getEvent(val(arguments.postId)) : {};
		if (not structIsEmpty(ev) and ev.webFormId gt 0) {
			webForm = application.webForms.getForm(webFormId = ev.webFormId);
		}
		if (structIsEmpty(ev)) {
			response[ "errorMessage" ] = "This post isn't an event any more.";
		} else if (structIsEmpty(webForm)) {
			response[ "errorMessage" ] = "Choose a sign-up form for the event first (the Event window, Sign-ups).";
		} else if (not len(trim(arguments.name))) {
			response[ "errorMessage" ] = "Enter their name.";
		} else if (not isValid("email", trim(arguments.email))) {
			response[ "errorMessage" ] = "Enter a valid email address.";
		} else if (application.events.isSignedUp(ev.eventId, trim(arguments.email))) {
			response[ "errorMessage" ] = "That email address already has a place.";
		}
		if (len(response.errorMessage)) {
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// The name and email go into the form's own first name and email fields, as if they had filled it in.
		for (field in webForm.fields) {
			if (not gotEmail and field.fieldType eq "email") {
				values[field.fieldName] = trim(arguments.email);
				gotEmail = true;
			} else if (not gotName and field.fieldType eq "text" and findNoCase("name", field.label)) {
				values[field.fieldName] = trim(arguments.name);
				gotName = true;
			}
		}
		if (ev.askPartySize and isValid("integer", arguments.partySize) and arguments.partySize gte 1) {
			people = min(int(arguments.partySize), 99);
		}
		if (arrayLen(ev.locationIds) eq 1) {
			placeId = ev.locationIds[1];
		} else if (isValid("integer", arguments.locationOptionId) and arrayFind(ev.locationIds, int(arguments.locationOptionId))) {
			placeId = int(arguments.locationOptionId);
		}
		submissionId = application.webForms.saveSubmission(webForm, values, val(arguments.postId), { eventId: ev.eventId, partySize: people, locationOptionId: placeId, amountTotal: 0 });
		if (isBoolean(arguments.sendEmail) and arguments.sendEmail) {
			rsvp = application.events.getRsvp(submissionId = submissionId);
			if (not structIsEmpty(rsvp)) { application.events.sendRsvpEmails(rsvp, "confirmed"); }
		}
		response[ "success" ] = true;
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getEventSignupForm(
		required string csrfToken=""
	) returnformat="json" output="false"
			hint="The blog's own event sign-up form, made the first time it's asked for (Events.cfc getSignupFormId), for the event window's Use the sign-up form button (2026-10-16). Returns { success, webFormId, title }." {
		var response = { "success": false, "webFormId": 0, "title": "" };
		var signupForm = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn()) {
			response[ "webFormId" ] = application.events.getSignupFormId();
			if (response.webFormId gt 0) {
				signupForm = application.webForms.getForm(webFormId = response.webFormId);
				response[ "title" ] = structKeyExists(signupForm, "title") ? signupForm.title : "Sign up";
				response[ "success" ] = true;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getEventCardPreview(
		required string csrfToken="",
		postId="0"
	) returnformat="json" output="false"
			hint="The event card exactly as visitors see it at the top of the post (Events.cfc renderCard, the same call blogContentHtml.cfm makes), for the post editor's preview (2026-10-16). Empty when the post isn't an event." {
		var response = { "success": false, "html": "" };
		var getPost = [];
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId)) {
			getPost = application.blog.posts.getPostByPostId(postId = val(arguments.postId), showPages = true, showBlogPosts = true, showPendingPosts = true, showRemovedPosts = true);
			if (arrayLen(getPost)) {
				response[ "html" ] = application.events.renderCard(postId = val(arguments.postId), title = getPost[1]["Title"], postUrl = application.blog.makeLink(isPage = getPost[1]["IsPage"], postAlias = getPost[1]["PostAlias"], datePosted = getPost[1]["DatePosted"]), preview = true);
				response[ "success" ] = true;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteEvent(
		required string csrfToken="",
		postId="0",
		checkOnly="false"
	) returnformat="json" output="false"
			hint="Takes the event off a post (admin). Refused while someone has paid for a place that hasn't been refunded - they must be cancelled and refunded first (Cancel all and refund in the sign-ups window). With checkOnly, only reports the sign-ups, so the editor can ask first." {
		var response = { "success": false, "signups": 0, "paid": 0, "errorMessage": "" };
		var theEvent = {};
		var thisRsvp = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId)) {
			// Who is still signed up, and who has paid for their place.
			theEvent = application.events.getEvent(val(arguments.postId));
			if (not structIsEmpty(theEvent)) {
				for (thisRsvp in application.events.getRsvps(theEvent.eventId)) {
					// confirmed, or held = on the payment page now; cancelled and expired don't count.
					if (listFindNoCase("confirmed,held", thisRsvp.status)) {
						response[ "signups" ]++;
						if (val(thisRsvp.amountPaid) gt 0 and thisRsvp.paymentStatus neq "refunded") {
							response[ "paid" ]++;
						}
					}
				}
			}
			if (isBoolean(arguments.checkOnly) and arguments.checkOnly) {
				response[ "success" ] = true;
			} else if (response.paid gt 0) {
				response[ "errorMessage" ] = response.paid & (response.paid eq 1 ? " person has" : " people have") & " paid for a place. Cancel and refund them first (Event sign-ups, Cancel all and refund), then remove the event.";
			} else {
				response[ "success" ] = application.events.deleteEvent(val(arguments.postId));
				application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
				application.events.flushListings();
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* ***************************************************************************************************************
		Event RSVPs (2026-10-15). Signing up goes through submitWebForm (with eventPostId). The cancel link in the confirmation
		email (?manageRsvp=<ManageToken>, assets/js/webForms.js) uses getManagedRsvp and cancelManagedRsvp - the token is the
		key, so no login. The owner's list is window 100 (admin/adminInterface/eventRsvps.cfm).
	***************************************************************************************************************** */

	remote function getRsvpCheckoutResult(
		string sessionId=""
	) returnformat="json" output="false"
			hint="When someone comes back from Stripe's payment page for an event (2026-10-15): whether the payment webhook has confirmed their place yet. Read only; the webhook is what confirms." {
		var response = { "success": false, "paid": false, "title": "", "when": "", "partySize": 0, "how": "" };
		var payment = application.payments.getPaymentBySession(trim(arguments.sessionId));
		var rsvp = {};
		if (not structIsEmpty(payment) and payment.submissionId gt 0) {
			rsvp = application.events.getRsvp(submissionId = payment.submissionId);
		}
		if (not structIsEmpty(rsvp) and not structIsEmpty(rsvp.ev)) {
			response = {
				"success": true,
				"paid": rsvp.status eq "confirmed" and listFind("paid,partlyRefunded,refunded", payment.status) gt 0,
				"title": rsvp.title,
				"when": application.events.whenText(rsvp.ev),
				"partySize": rsvp.partySize,
				"how": structIsEmpty(rsvp.location) ? "" : rsvp.location.label
			};
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function cancelRsvpCheckout(
		string token=""
	) returnformat="json" output="false"
			hint="They came back from Stripe without paying: closes the payment page and frees the held places at once." {
		var response = { "success": false };
		var rsvp = application.events.getRsvp(token = trim(arguments.token));
		var sessionId = "";
		if (not structIsEmpty(rsvp) and rsvp.status eq "held") {
			sessionId = application.payments.getOpenSessionForRsvp(rsvp.submissionId);
			if (len(sessionId)) {
				application.payments.expireCheckout(sessionId);
				application.payments.setPaymentStatus(sessionId, "cancelled");
			}
			application.events.expireHeldRsvp(rsvp.submissionId);
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getManagedRsvp(
		string token=""
	) returnformat="json" output="false" hint="A sign-up, by the token in its cancel link." {
		var response = { "success": false };
		var rsvp = application.events.getRsvp(token = trim(arguments.token));
		if (not structIsEmpty(rsvp) and not structIsEmpty(rsvp.ev)) {
			response = {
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
			};
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function cancelManagedRsvp(
		string token=""
	) returnformat="json" output="false" hint="Cancels a sign-up from its cancel link, frees its places and tells the owner." {
		var response = { "success": false, "message": "" };
		var rsvp = {};
		var refunded = 0;
		var refund = {};
		if (cgi.request_method neq "POST") {
			response[ "message" ] = "Please use the button to cancel.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		rsvp = application.events.getRsvp(token = trim(arguments.token));
		if (structIsEmpty(rsvp)) {
			response[ "message" ] = "We couldn't find this sign-up.";
		} else if (rsvp.status eq "cancelled") {
			response[ "success" ] = true;
		} else if (not rsvp.canCancel) {
			response[ "message" ] = "The event has started, so this can't be cancelled any more.";
		} else {
			// Inside the event form's lock, like signing up, so the freed places are counted correctly.
			lock name="galaxieWebForm_#rsvp.ev.webFormId#" type="exclusive" timeout="20" {
				application.events.cancelRsvp(rsvp.submissionId);
			}
			// Paid: refunded when it's early enough (the event's refund hours). A refund problem is logged; the place is still cancelled.
			if (rsvp.refundOnCancel gt 0) {
				refund = application.payments.refundRsvp(rsvp.submissionId, rsvp.refundOnCancel);
				refunded = refund.refunded;
				if (refunded gt 0) { application.events.refreshRsvpPaymentStatus(rsvp.submissionId); }
			}
			application.events.sendRsvpEmails(rsvp, "cancelledByPerson", refunded);
			response[ "success" ] = true;
			response[ "refunded" ] = refunded gt 0 ? application.payments.formatMoney(refunded) : "";
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function adminCancelRsvp(
		required string csrfToken="",
		submissionId="0",
		refund="true" hint="Refund what they paid online (an organizer cancelling normally does)."
	) returnformat="json" output="false" hint="The owner cancels a sign-up (window 100); the person is told by email." {
		var response = { "success": false, "refunded": 0 };
		var rsvp = {};
		var refunded = 0;
		var refundResult = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.submissionId)) {
			rsvp = application.events.getRsvp(submissionId = val(arguments.submissionId));
			if (not structIsEmpty(rsvp) and rsvp.status eq "confirmed") {
				lock name="galaxieWebForm_#rsvp.ev.webFormId#" type="exclusive" timeout="20" {
					response[ "success" ] = application.events.cancelRsvp(rsvp.submissionId);
				}
				if (response.success and rsvp.amountPaid gt 0 and isBoolean(arguments.refund) and arguments.refund) {
					refundResult = application.payments.refundRsvp(rsvp.submissionId);
					refunded = refundResult.refunded;
					response[ "refunded" ] = refunded;
					if (refunded gt 0) { application.events.refreshRsvpPaymentStatus(rsvp.submissionId); }
				}
				if (response.success) { application.events.sendRsvpEmails(rsvp, "cancelledByOwner", refunded); }
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function adminCancelAllRsvps(
		required string csrfToken="",
		postId="0"
	) returnformat="json" output="false"
			hint="Cancel all and refund (window 100 and the Event window, 2026-10-15): cancels every confirmed sign-up of an event, refunds what each paid online in full, and emails each person; sign-ups still on the payment page are closed too. Returns { success, cancelled, refunded (formatted), refundProblems }." {
		var response = { "success": false, "cancelled": 0, "refunded": "", "refundProblems": 0 };
		var ev = {};
		var item = {};
		var rsvp = {};
		var refundResult = {};
		var refundedTotal = 0;
		var refundedOne = 0;
		var sessionId = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId)) {
			// Each refund is a call to Stripe, so a big event takes a while.
			setting requesttimeout="600";
			ev = application.events.getEvent(val(arguments.postId));
			if (not structIsEmpty(ev)) {
				for (item in application.events.getRsvps(ev.eventId)) {
					if (item.status eq "confirmed") {
						rsvp = application.events.getRsvp(submissionId = item.submissionId);
						refundedOne = 0;
						lock name="galaxieWebForm_#ev.webFormId#" type="exclusive" timeout="20" {
							application.events.cancelRsvp(item.submissionId);
						}
						if (rsvp.amountPaid gt 0) {
							refundResult = application.payments.refundRsvp(item.submissionId);
							refundedOne = refundResult.refunded;
							if (refundedOne gt 0) {
								application.events.refreshRsvpPaymentStatus(item.submissionId);
							} else if (application.payments.getRsvpPaymentTotals(item.submissionId).refundable gt 0) {
								// Cancelled anyway; the owner can refund this one in Stripe. Logged by Payments.cfc.
								response[ "refundProblems" ]++;
							}
						}
						refundedTotal = refundedTotal + refundedOne;
						application.events.sendRsvpEmails(rsvp, ev.status eq "cancelled" ? "eventCancelled" : "cancelledByOwner", refundedOne);
						response[ "cancelled" ]++;
					} else if (item.status eq "held" and item.paying) {
						// On the payment page right now: close it, so nobody pays for a place that's gone.
						sessionId = application.payments.getOpenSessionForRsvp(item.submissionId);
						if (len(sessionId)) {
							application.payments.expireCheckout(sessionId);
							application.payments.setPaymentStatus(sessionId, "cancelled");
						}
						application.events.expireHeldRsvp(item.submissionId);
					}
				}
				response[ "success" ] = true;
				response[ "refunded" ] = refundedTotal gt 0 ? application.payments.formatMoney(refundedTotal) : "";
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote void function exportEventRsvps(
		required string csrfToken="",
		required postId="0"
	) output="true" hint="Downloads an event's sign-ups as a CSV file (window 100)." {
		var ev = {};
		var fileName = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			cfcontent(type="text/plain", reset="true"); writeOutput("Invalid token"); abort;
		}
		secureFunction('EditPost,ReleasePost');
		if (not application.Udf.isLoggedIn() or not isValid("integer", arguments.postId)) {
			cfheader(statuscode="403");
			cfcontent(type="text/plain", reset="true"); writeOutput("Access denied"); abort;
		}
		ev = application.events.getEvent(val(arguments.postId));
		if (structIsEmpty(ev)) {
			cfheader(statuscode="404");
			cfcontent(type="text/plain", reset="true"); writeOutput("That event no longer exists."); abort;
		}
		fileName = "event-" & val(arguments.postId) & "-signups-" & dateFormat(now(), "yyyy-mm-dd") & ".csv";
		cfheader(name="Content-Disposition", value="attachment; filename=#fileName#");
		// The byte order mark makes Excel open the file as UTF-8.
		cfcontent(type="text/csv; charset=utf-8", reset="true"); writeOutput(chr(65279) & application.events.getRsvpsCsv(ev)); abort;
	}

}
