<cfsetting enablecfoutputonly="true" showdebugoutput="false">
<!---
	Stripe webhook (2026-10-15). Stripe sends a signed message here when a checkout is paid or expires. The address goes in the
	Stripe dashboard (Developers > Webhooks) with the events checkout.session.completed, checkout.session.expired and
	charge.refunded; Blog Options > Payments shows it. For local testing: stripe listen --forward-to <this address>.

	This is the only place a booking or a paid event sign-up (2026-10-15) is marked as paid (a shop order, 2026-10-20, is also
	confirmed when the buyer comes back and the blog asks Stripe itself: Shop.cfc confirmFromStripe). The message is checked with the signing secret (Payments.cfc
	verifyStripeSignature), recorded by its event id so a repeated delivery is acted on once (PaymentWebhookLog), and answered
	quickly: anything but a 2xx makes Stripe send it again later.
--->
<cfscript>
	if (cgi.request_method neq "POST") {
		cfheader(statuscode="405");
		abort;
	}
	webhookRequest = getHTTPRequestData();
	webhookPayload = isBinary(webhookRequest.content) ? charsetEncode(webhookRequest.content, "utf-8") : toString(webhookRequest.content);
	webhookSignature = structKeyExists(webhookRequest.headers, "Stripe-Signature") ? webhookRequest.headers["Stripe-Signature"] : "";
	webhookCheck = application.payments.verifyStripeSignature(webhookPayload, webhookSignature);
</cfscript>

<cfif not webhookCheck.valid>
	<!--- Not from Stripe (or the wrong signing secret is saved). Recorded without trusting anything in it. --->
	<cfscript>
		application.payments.logWebhookEvent("", "unverified", false, "Rejected: " & webhookCheck.reason);
		cfheader(statuscode="400");
	</cfscript>
	<cfoutput>invalid signature</cfoutput>
	<cfabort>
</cfif>

<cftry>
	<cfscript>
		webhookEvent = deserializeJSON(webhookPayload);
		webhookEventId = structKeyExists(webhookEvent, "id") ? webhookEvent.id : "";
		webhookType = structKeyExists(webhookEvent, "type") ? webhookEvent.type : "";
		webhookTestMode = not (structKeyExists(webhookEvent, "livemode") and isBoolean(webhookEvent.livemode) and webhookEvent.livemode);
	</cfscript>

	<cfif len(webhookEventId) and application.payments.webhookEventSeen(webhookEventId)>
		<cfoutput>already handled</cfoutput>
		<cfabort>
	</cfif>

	<cfscript>
		webhookObject = webhookEvent.data.object;
		webhookResult = "ignored";
		switch (webhookType) {
			case "checkout.session.completed":
			case "checkout.session.async_payment_succeeded":
				webhookPayment = application.payments.getPaymentBySession(webhookObject.id);
				if (structIsEmpty(webhookPayment)) {
					webhookResult = "no payment recorded for this checkout";
				} else if (not (structKeyExists(webhookObject, "payment_status") and webhookObject.payment_status eq "paid")) {
					webhookResult = "not paid yet (" & (structKeyExists(webhookObject, "payment_status") ? webhookObject.payment_status : "") & ")";
				} else if (webhookPayment.purpose eq "balance") {
					// The rest of a deposit booking (2026-10-15).
					if (webhookPayment.status eq "pending") {
						application.payments.setPaymentStatus(
						sessionId = webhookObject.id,
						status = "paid",
						amountPaid = application.payments.fromMinorUnits(webhookObject.amount_total, webhookObject.currency),
						providerPaymentId = structKeyExists(webhookObject, "payment_intent") and isSimpleValue(webhookObject.payment_intent) ? webhookObject.payment_intent : ""
					);
						if (application.bookings.applyBalancePayment(webhookPayment.bookingId, webhookPayment.amount)) {
							application.bookings.sendBookingEmails(webhookPayment.bookingId, "balancePaid");
						}
						webhookResult = "booking " & webhookPayment.bookingId & " balance paid";
					} else {
						webhookResult = "balance payment already recorded";
					}
				} else {
					application.payments.setPaymentStatus(
					sessionId = webhookObject.id,
					status = "paid",
					amountPaid = application.payments.fromMinorUnits(webhookObject.amount_total, webhookObject.currency),
					providerPaymentId = structKeyExists(webhookObject, "payment_intent") and isSimpleValue(webhookObject.payment_intent) ? webhookObject.payment_intent : ""
				);
					if (webhookPayment.bookingId gt 0) {
						// The booking is credited with what it cost before tax; the Payment row keeps what Stripe actually took.
						webhookConfirmed = application.bookings.confirmPaidBooking(webhookPayment.bookingId, webhookPayment.amount);
						if (webhookConfirmed.changed) {
							application.bookings.sendBookingEmails(webhookPayment.bookingId, "booked");
							webhookResult = "booking " & webhookPayment.bookingId & " paid, now " & webhookConfirmed.status;
						} else {
							webhookResult = "booking " & webhookPayment.bookingId & " paid; it was already " & webhookConfirmed.status;
						}
					} else if (webhookPayment.submissionId gt 0) {
						// A paid event sign-up: confirm the held places, then the person's confirmation and the owner's notice.
						if (application.events.confirmPaidRsvp(webhookPayment.submissionId, application.payments.fromMinorUnits(webhookObject.amount_total, webhookObject.currency))) {
							webhookRsvp = application.events.getRsvp(submissionId = webhookPayment.submissionId);
							if (not structIsEmpty(webhookRsvp)) {
								application.events.sendRsvpEmails(webhookRsvp, "confirmed");
								application.events.sendRsvpEmails(webhookRsvp, "ownerNew");
								application.blog.flushGalaxieCache(type = "post", postId = webhookRsvp.postId);
							}
							webhookResult = "event sign-up " & webhookPayment.submissionId & " paid, now confirmed";
						} else {
							webhookResult = "event sign-up " & webhookPayment.submissionId & " paid; it was already confirmed or cancelled";
						}
					} else if (webhookPayment.shopOrderId gt 0) {
						// A shop order (2026-10-20): paid, the shipping address and amounts kept, stock taken off, download links made, emails sent.
						if (application.shop.confirmPaidOrder(webhookPayment.shopOrderId, webhookObject)) {
							webhookResult = "shop order " & webhookPayment.shopOrderId & " paid";
						} else {
							webhookResult = "shop order " & webhookPayment.shopOrderId & " paid; it was already confirmed";
						}
					}
				}
				break;
			case "charge.refunded":
				// Any refund, including ones made in the Stripe dashboard. amount_refunded is the charge's total so far.
				if (structKeyExists(webhookObject, "payment_intent") and isSimpleValue(webhookObject.payment_intent) and len(webhookObject.payment_intent)) {
					webhookBookingId = application.payments.applyRefundFromWebhook(webhookObject.payment_intent, application.payments.fromMinorUnits(webhookObject.amount_refunded, webhookObject.currency));
					webhookRefs = application.payments.getRefsByPaymentIntent(webhookObject.payment_intent);
					if (webhookBookingId gt 0) {
						application.bookings.refreshPaymentStatus(webhookBookingId);
						webhookResult = "booking " & webhookBookingId & " refund recorded";
					} else if (webhookRefs.submissionId gt 0) {
						application.events.refreshRsvpPaymentStatus(webhookRefs.submissionId);
						webhookResult = "event sign-up " & webhookRefs.submissionId & " refund recorded";
					} else if (webhookRefs.shopOrderId gt 0) {
						application.shop.applyRefund(webhookRefs.shopOrderId);
						webhookResult = "shop order " & webhookRefs.shopOrderId & " refund recorded";
					} else {
						webhookResult = "refund for a payment this blog didn't take";
					}
				}
				break;
			case "checkout.session.expired":
				webhookPayment = application.payments.getPaymentBySession(webhookObject.id);
				if (not structIsEmpty(webhookPayment) and webhookPayment.status eq "pending") {
					application.payments.setPaymentStatus(sessionId = webhookObject.id, status = "expired");
					if (webhookPayment.bookingId gt 0 and application.bookings.expireHeldBooking(webhookPayment.bookingId)) {
						webhookResult = "booking " & webhookPayment.bookingId & " released (checkout expired)";
					} else if (webhookPayment.submissionId gt 0 and application.events.expireHeldRsvp(webhookPayment.submissionId)) {
						webhookResult = "event sign-up " & webhookPayment.submissionId & " released (checkout expired)";
					} else if (webhookPayment.shopOrderId gt 0) {
						application.shop.expireOrder(webhookPayment.shopOrderId);
						webhookResult = "shop order " & webhookPayment.shopOrderId & " closed (checkout expired)";
					} else {
						webhookResult = "checkout expired";
					}
				}
				break;
		}
		application.payments.logWebhookEvent(webhookEventId, webhookType, true, webhookResult, webhookTestMode);
	</cfscript>
	<cfoutput>ok</cfoutput>

	<cfcatch type="any">
		<!--- Stripe tries again later when it doesn't get a 2xx. --->
		<cfscript>
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Stripe webhook: #cfcatch.message#");
			cfheader(statuscode="500");
		</cfscript>
		<cfoutput>error</cfoutput>
	</cfcatch>
</cftry>
