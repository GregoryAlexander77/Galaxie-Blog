component displayName="EmailPreview" output="false" hint="The Preview links of the Wording editor (Languages window, 5.35): each email readers get, written with sample values in one of the blog's languages. It only makes the text. Nothing in here sends anything, and nothing is read from or saved to an order, a booking, a comment or a sign-up. Used by admin/emailPreview.cfm." {

	public string function getKind(required string key) output="false" hint="Which email a phrase (email.signInTitle) is in, or empty when none of them has it." {
		var name = listLast(arguments.key, ".");
		if (left(arguments.key, 6) neq "email.") {return "";}
		if (reFind("^finishSignIn", name)) {return "finishSignIn";}
		if (reFind("^(signIn|about$|contact$)", name)) {return "signIn";}
		if (reFind("^subscription", name)) {return "subscription";}
		if (reFind("^(commentAdded|commentSubject)", name)) {return "comment";}
		if (name eq "someone") {return "replyNoName";}
		if (reFind("^reply", name)) {return "reply";}
		if (reFind("^orderShipped", name)) {return "orderShipped";}
		if (name eq "orderReady" or reFind("^orderDownloads", name)) {return "orderDownload";}
		if (reFind("^order", name)) {return "order";}
		if (reFind("(OnSite|OnSiteAny)$", name) or listFind("viewOnWeb,unsubscribe", name)) {return "post";}
		if (reFind("^createAccount", name)) {return "bookingConfirmed";}
		if (listFind("what,when,where,people,price,paid,stillToPay,status,label,bookingPayRest", name)) {return "bookingConfirmed";}
		if (name eq "refunded") {return "bookingCancelled";}
		if (reFind("^booking", name)) {
			if (name eq "bookingChange") {return "bookingConfirmed";}
			name = reReplace(name, "Subject$", "");
			return listFind("bookingRequest,bookingConfirmed,bookingApproved,bookingCancelled,bookingCancelledByOwner,bookingMoved,bookingPaid,bookingReminder", name) ? name : "";
		}
		if (reFind("^rsvp", name)) {
			if (reFind("^rsvpEvent(Cancelled|Off)", name)) {return "rsvpEventCancelled";}
			if (name eq "rsvpByOrganizer") {return "rsvpCancelledByOwner";}
			if (listFind("rsvpCancelledTitle,rsvpCancelledSubject,rsvpCancelled,rsvpThanks,rsvpRefunded", name)) {return "rsvpCancelled";}
			return "rsvpConfirmed";
		}
		return "";
	}

	public struct function getPreview(required string key, required string language hint="One of the blog's languages.") output="false" hint="{ subject, html }: the email with the phrase in it, or an empty struct when no email has it." {
		var kind = getKind(arguments.key);
		if (not len(kind)) {return {};}
		if (listFind("signIn,finishSignIn,subscription", kind)) {return account(kind, arguments.language);}
		if (listFind("comment,reply,replyNoName", kind)) {return comment(kind, arguments.language);}
		if (left(kind, 5) eq "order") {return order(kind, arguments.language);}
		if (left(kind, 7) eq "booking") {return booking(kind, arguments.language);}
		if (left(kind, 4) eq "rsvp") {return rsvp(kind, arguments.language, arguments.key);}
		return post(arguments.language);
	}

	// ********************************************************************************************
	//	The emails. Each is put together as the code that sends it does, which the comment names.
	// ********************************************************************************************

	private struct function account(required string kind, required string code) output="false" hint="Members.cfc sendSignInEmail and sendAccountLinkEmail, ApiBase.cfc and Comments.cfc (confirm a subscription)." {
		var blogTitle = application.BlogDbObj.getBlogTitle();
		var minutes = 15;
		if (arguments.kind eq "subscription") {
			return made(
				subject = said("subscriptionSubject", {}, arguments.code),
				title = said("subscriptionTitle", { blog: blogTitle }, arguments.code),
				intro = said("subscriptionDesc", { blog: blogTitle }, arguments.code),
				body = encodeForHtml(said("subscriptionBody", {}, arguments.code)),
				button = said("subscriptionButton", {}, arguments.code),
				code = arguments.code
			);
		}
		if (arguments.kind eq "finishSignIn") {
			return made(
				subject = said("finishSignInTitle", { blog: blogTitle }, arguments.code),
				title = said("finishSignInTitle", { blog: blogTitle }, arguments.code),
				intro = said("finishSignInDesc", { provider: "Google", minutes: minutes }, arguments.code),
				body = "<p>" & encodeForHtml(said("finishSignInIgnore", { provider: "Google" }, arguments.code)) & "</p>",
				button = said("finishSignInButton", {}, arguments.code),
				code = arguments.code
			);
		}
		return made(
			subject = said("signInSubject", { blog: blogTitle }, arguments.code),
			title = said("signInTitle", { blog: blogTitle }, arguments.code),
			intro = said("signInDesc", { minutes: minutes }, arguments.code),
			body = "<p>" & encodeForHtml(said("signInIgnore", {}, arguments.code)) & "</p>",
			button = said("signInButton", {}, arguments.code),
			code = arguments.code
		);
	}

	private struct function comment(required string kind, required string code) output="false" hint="services/Comments.cfc (a reply) and Renderer.cfc renderCommentEmailToPostSubscribers (a comment on a post they follow)." {
		var postTitle = "A walk along the coast";
		var name = arguments.kind eq "replyNoName" ? said("someone", {}, arguments.code) : "Sam Taylor";
		var text = "Thank you, this helped a lot.";
		if (arguments.kind eq "comment") {
			return made(
				subject = said("commentSubject", { blog: application.BlogDbObj.getBlogTitle() }, arguments.code),
				title = said("commentAddedTitle", { post: postTitle }, arguments.code),
				intro = said("commentAddedDesc", { name: name }, arguments.code),
				body = "<p>" & encodeForHtml(name) & "</p><p>" & text & "</p>",
				button = said("viewOnWeb", {}, arguments.code),
				unsubscribe = true,
				code = arguments.code
			);
		}
		return made(
			subject = said("replySubject", { name: name, post: postTitle }, arguments.code),
			title = said("replyTitle", { name: name }, arguments.code),
			intro = postTitle,
			body = "<p>" & withLink(said("replyIntro", { name: name }, arguments.code), encodeForHtml(postTitle)) & '</p><blockquote style="margin: 0 0 1em 0; padding: 8px 14px; border-left: 4px solid ##cccccc;">' & text & '</blockquote><p><a href="##">' & encodeForHtml(said("replyJoin", {}, arguments.code)) & "</a></p>",
			button = said("replyButton", {}, arguments.code),
			code = arguments.code
		);
	}

	private struct function order(required string kind, required string code) output="false" hint="Shop.cfc sendOrderEmails and sendShippedEmail, with the shop's own table and address." {
		var ships = arguments.kind neq "orderDownload";
		var one = {
			items: [{ name: ships ? "Enamel mug" : "Trail map (PDF)", quantity: ships ? 2 : 1, lineTotalText: application.shop.money(ships ? 28 : 9) }],
			needsShipping: ships, shipping: ships ? 6 : 0, tax: 0, discount: 0, total: ships ? 34 : 9, currency: "",
			downloads: ships ? [] : [{ name: "Trail map (PDF)", url: "##", expires: application.blog.formatPageDate(dateAdd("d", 30, now()), "long", arguments.code) }],
			address: ships ? ["Sam Taylor", "12 Sample Street", "Springfield 12345"] : []
		};
		var number = application.shop.orderNumber(1);
		one.itemsHtml = application.shop.itemsTable(one, arguments.code);
		if (arguments.kind eq "orderShipped") {
			return made(
				subject = said("orderShippedSubject", { number: number }, arguments.code),
				title = said("orderShippedTitle", {}, arguments.code),
				intro = said("orderShipped", {}, arguments.code),
				body = application.shop.orderEmailHtml(one, false, arguments.code),
				code = arguments.code
			);
		}
		return made(
			subject = said("orderSubject", { number: number }, arguments.code),
			title = said("orderTitle", {}, arguments.code),
			intro = said(ships ? "orderWillShip" : "orderReady", {}, arguments.code),
			body = application.shop.orderEmailHtml(one, true, arguments.code),
			code = arguments.code
		);
	}

	private struct function booking(required string kind, required string code) output="false" hint="Bookings.cfc sendEmails, with its own table of details." {
		var typeName = "Photo walk";
		var off = left(arguments.kind, 16) eq "bookingCancelled";
		var paid = arguments.kind eq "bookingPaid";
		var one = {
			visitorTimeZone: "", timeZone: zoneId(), startUtc: sampleUtc(18), status: off ? "cancelled" : (arguments.kind eq "bookingRequest" ? "pending" : "confirmed"),
			bookingType: { name: typeName, durationMinutes: 60 }, location: sampleLocation(), partySize: 2, currency: "",
			amountTotal: 80, amountPaid: paid ? 80 : 20, balanceDue: paid ? 0 : 60, amountRefunded: off ? 20 : 0
		};
		// A booking the owner approves has the confirmed email's subject.
		var subject = said((arguments.kind eq "bookingApproved" ? "bookingConfirmed" : reReplace(arguments.kind, "ByOwner$", "")) & "Subject", { booking: typeName }, arguments.code);
		var body = application.bookings.bookingDetailsHtml(one, false, "", arguments.code);
		if (not off and not paid) {
			body = body & '<p style="clear: both;"><a href="##">' & encodeForHtml(said("bookingPayRest", { amount: application.payments.formatMoney(60) }, arguments.code)) & "</a></p>";
		}
		if (listFind("bookingRequest,bookingConfirmed,bookingApproved", arguments.kind)) {
			body = body & application.members.invitationLine("sam@example.com", arguments.code);
		}
		return made(
			subject = subject & " - " & application.BlogDbObj.getBlogTitle(),
			title = subject,
			intro = said(arguments.kind, {}, arguments.code),
			body = body,
			button = off ? "" : said("bookingChange", {}, arguments.code),
			code = arguments.code
		);
	}

	private struct function rsvp(required string kind, required string code, required string key) output="false" hint="Events.cfc sendRsvpEmails, with its own body." {
		var title = "Open garden day";
		var before = request.galaxieEventLanguage ?: "";
		var confirmed = arguments.kind eq "rsvpConfirmed";
		var eventOff = arguments.kind eq "rsvpEventCancelled";
		var body = "";
		var one = {
			title: title, partySize: 2, amountPaid: 30, location: {}, manageUrl: "##", postUrl: application.blogHostUrl & "/",
			// Without refunds for the phrase that says so.
			ev: { postId: 0, eventId: 0, startUtc: sampleUtc(18), endUtc: sampleUtc(20), timeZone: zoneId(), allDay: false, locations: [sampleLocation()], refundHours: arguments.key eq "email.rsvpNoRefund" ? 0 : 48 }
		};
		try {
			// The language Events.cfc writes in.
			request.galaxieEventLanguage = arguments.code;
			body = application.events.rsvpEmailHtml(one, not confirmed, arguments.kind eq "rsvpCancelled");
		} finally {
			request.galaxieEventLanguage = before;
		}
		if (arguments.kind eq "rsvpCancelledByOwner") {body = body & "<p>" & encodeForHtml(said("rsvpByOrganizer", {}, arguments.code)) & "</p>";}
		if (eventOff) {body = body & "<p>" & encodeForHtml(said("rsvpEventOff", {}, arguments.code)) & "</p>";}
		if (confirmed) {
			body = body & application.members.invitationLine("sam@example.com", arguments.code);
		} else {
			body = body & "<p>" & encodeForHtml(said("rsvpRefunded", { amount: application.payments.formatMoney(30) }, arguments.code)) & "</p>";
		}
		return made(
			subject = said(confirmed ? "rsvpHaveSubject" : (eventOff ? "rsvpEventCancelledSubject" : "rsvpCancelledSubject"), { event: title }, arguments.code),
			title = said(confirmed ? "rsvpHaveTitle" : (eventOff ? "rsvpEventCancelledTitle" : "rsvpCancelledTitle"), {}, arguments.code),
			intro = title,
			body = body,
			button = said("rsvpSeeEvent", {}, arguments.code),
			code = arguments.code
		);
	}

	private struct function post(required string code) output="false" hint="Renderer.cfc renderPostEmailToSubscribers. What can't be used in an email (a form, a shop card) becomes a link: one of each is here (WebForms.cfc replacePlaceholders)." {
		var title = "A walk along the coast";
		var body = "<p>The first lines of the post are here.</p>";
		var block = "";
		for (block in [["Scene", "The coast"], ["Scene", ""], ["Booking", "Photo walk"], ["Booking", "All bookings"], ["Product", "Enamel mug"], ["Product", "All products"], ["WebForm", "Ask a question"], ["WebForm", ""], ["WebFormList", "Who is coming"], ["WebFormList", ""], ["Documents", ""]]) {
			body = body & '<div class="galaxie' & block[1] & '">' & block[2] & "</div>";
		}
		return made(
			subject = title,
			title = title,
			intro = "What we saw on the way, and where to stop for lunch.",
			body = application.webForms.replacePlaceholders(body, application.blogHostUrl & "/", arguments.code),
			button = said("viewOnWeb", {}, arguments.code),
			unsubscribe = true,
			code = arguments.code
		);
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	private struct function made(required string subject, required string title, string intro = "", string body = "", string button = "", boolean unsubscribe = false, required string code) output="false" {
		return {
			"subject": arguments.subject,
			"html": createObject("component", application.rendererComponentPath).renderEmail(
				email = "sam@example.com",
				emailTitle = arguments.title,
				emailDesc = arguments.intro,
				emailBody = arguments.body,
				callToActionText = arguments.button,
				callToActionLink = "##",
				unSubscribeLink = arguments.unsubscribe ? "##" : "",
				language = arguments.code
			)
		};
	}

	private string function said(required string name, required struct values, required string code) output="false" {
		return application.blog.t("email." & arguments.name, arguments.values, arguments.code);
	}

	private string function withLink(required string text, required string linkText hint="Already HTML encoded.") output="false" {
		return replace(encodeForHtml(arguments.text), encodeForHtml("{link}"), '<a href="##">' & arguments.linkText & "</a>");
	}

	private struct function sampleLocation() output="false" {
		return { label: "Harbour cafe", kind: "inPerson", venueName: "Harbour cafe", address: "1 Quay Road" & chr(10) & "Springfield", instructions: "", onlineLinkMode: "", onlineUrl: "", phoneDirection: "", phoneNumber: "" };
	}

	private string function zoneId() output="false" hint="The blog's time zone. A blog without one saved has UTC here." {
		var zone = application.blog.getBlogTimeZoneId();
		return len(zone) ? zone : "UTC";
	}

	private string function sampleUtc(required numeric hourOfDay) output="false" hint="Two weeks from today, as bookings and events keep a moment." {
		return dateFormat(dateAdd("d", 14, now()), "yyyy-mm-dd") & "T" & numberFormat(arguments.hourOfDay, "00") & ":00:00Z";
	}
}
