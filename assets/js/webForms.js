/*
	Galaxie Blog forms on the site (2026-10-13).

	A form is placed in a post or page as <div class="galaxieWebForm" data-webform="its-alias">[Form: Title]</div> (the post
	editor's Form button inserts it). This script is downloaded only on pages that have one - see galaxieLoader.webForms in
	includes/templates/head.cfm and the check in includes/templates/tailEndScripts.cfm - and:
	- asks the server for the form (ProxyController.cfc's getWebFormForPage), which also hands out a one-time token;
	- turns its dropdowns and dates into Kendo widgets, and shows the captcha when the form uses it;
	- sends it (submitWebForm) and shows the confirmation, or the problems next to the fields.
	An event's RSVP (2026-10-15) is the same form inside the event card, with data-event-post="<postId>": the server adds "How
	many people?" and "How will you attend?", says how many places are left, or answers only why sign-ups are closed. The cancel
	link in the confirmation email (?manageRsvp=<token>) opens manageRsvp() on whatever page it lands. A paid event sends the
	person to Stripe's payment page; coming back (?rsvpCheckout=<session> or ?rsvpCancelled=<token>) opens rsvpCheckoutReturn().
	The form is fetched after the page has loaded, because the page itself is cached and served the same to every visitor.
	The server checks everything again; nothing here is relied on for safety.
*/
var galaxieWebForms = (function($) {

	var baseUrl = "";
	var proxyUrl = "";

	// Layout only - spacing, widths, and hiding the bots' field. Colors and fonts come from the Kendo theme's classes.
	function addStyles() {
		if ($("#galaxieWebFormStyles").length) { return; }
		$("head").append($('<style id="galaxieWebFormStyles"></style>').text(
			".galaxieWebForm { margin: 1.5em 0; }" +
			".galaxieWebFormField { margin: 0 0 1em 0; }" +
			".galaxieWebFormField > label { display: block; margin-bottom: 0.3em; }" +
			".galaxieWebFormField .k-textbox, .galaxieWebFormField textarea, .galaxieWebFormField .k-dropdown, .galaxieWebFormField .k-datepicker { width: 100%; max-width: 40em; box-sizing: border-box; }" +
			".galaxieWebFormGroup { border: 0; margin: 0; padding: 0; }" +
			".galaxieWebFormGroup legend { padding: 0; margin-bottom: 0.3em; }" +
			".galaxieWebFormChoice { margin: 0.25em 0; }" +
			".galaxieWebFormField.galaxieWebFormChoice > label { display: inline; margin: 0 0 0 0.4em; }" +
			".galaxieWebFormHelp { margin-top: 0.25em; }" +
			".galaxieWebFormError { display: block; position: static; margin-top: 0.3em; }" +
			".galaxieWebFormError[hidden] { display: none; }" +
			".galaxieWebFormCaptchaImage img { display: block; margin-bottom: 0.5em; max-width: 100%; }" +
			".galaxieWebFormHp { position: absolute; left: -10000px; top: auto; width: 1px; height: 1px; overflow: hidden; }" +
			".galaxieWebFormStatus { margin-top: 0.75em; }" +
			".galaxieFormRows .galaxieWebFormStatus:not(:empty) { margin: 0; padding: 12px 14px; border-top: 1px solid rgba(128,128,128,0.35); }" +
			".galaxieFormRows .galaxieWebFormStatus:empty { margin: 0; }" +
			// Rows with alternating colors and a line between them, like the administrative site (2026-12-04, owner).
			".galaxieFormRows { border: 1px solid rgba(128,128,128,0.35); border-radius: 8px; overflow: hidden; }" +
			".galaxieFormRows .galaxieFormRow { margin: 0; padding: 12px 14px; }" +
			".galaxieFormRows .galaxieFormRow.galaxieFormLine { border-top: 1px solid rgba(128,128,128,0.35); }" +
			".galaxieFormRows .galaxieFormRowAlt { background-image: linear-gradient(rgba(128,128,128,0.1), rgba(128,128,128,0.1)); }" +
			".galaxieEventPlaces, .galaxieEventPrice { margin: 0 0 0.75em 0; }" +
			// The public sign-up list. On a phone each row becomes a small card, with the column name before each value.
			".galaxieWebFormList { margin: 1.5em 0; }" +
			".galaxieWebFormListTools { margin: 0.5em 0; }" +
			".galaxieWebFormListSearch { width: 100%; max-width: 20em; box-sizing: border-box; }" +
			".galaxieWebFormListCount { margin-left: 0.5em; }" +
			".galaxieWebFormListTable { width: 100%; border-collapse: collapse; }" +
			".galaxieWebFormListTable th, .galaxieWebFormListTable td { text-align: left; padding: 0.4em 0.6em; vertical-align: top; }" +
			// Rows white and gray in turn with a line between them, like the other lists (galaxieBlocks, 2026-10-22).
			".galaxieWebFormListTable tbody tr { border-top: 1px solid rgba(128,128,128,0.4); }" +
			".galaxieWebFormListTable tbody tr.galaxieWebFormListAlt { background-image: linear-gradient(rgba(128,128,128,0.08), rgba(128,128,128,0.08)); }" +
			".galaxieWebFormListSort { background: none; border: 0; padding: 0; font: inherit; color: inherit; cursor: pointer; }" +
			"@media (max-width: 600px) {" +
				".galaxieWebFormListTable thead { display: none; }" +
				".galaxieWebFormListTable tr { display: block; padding: 0.5em 0; }" +
				".galaxieWebFormListTable td { display: block; padding: 0.15em 0; }" +
				".galaxieWebFormListTable td:empty { display: none; }" +
				".galaxieWebFormListTable td::before { content: attr(data-label) ': '; font-weight: bold; }" +
			"}"
		));
	}

	// The page's words (window.galaxieT, lang/<code>/public.json), with the English kept here for a page without them. A text that
	// depends on a count is { one, other }.
	function tx(key, values, english) {
		values = values || {};
		if (window.galaxieT && window.galaxieText && window.galaxieText[key] != null) { return window.galaxieT(key, values); }
		if (typeof english === "object") { english = values.count === 1 ? english.one : english.other; }
		return String(english).replace(/\{(\w+)\}/g, function(all, name) { return values[name] != null ? values[name] : all; });
	}
	function init(options) {
		baseUrl = (options && options.baseUrl) || "";
		proxyUrl = baseUrl + "/api";
		addStyles();
		$(".galaxieWebForm[data-webform]").each(function() {
			var placeholder = $(this);
			if (placeholder.data("galaxieWebFormLoaded")) { return; }
			placeholder.data("galaxieWebFormLoaded", true);
			loadForm(placeholder);
		});
		$(".galaxieWebFormList[data-webform]").each(function() {
			var placeholder = $(this);
			if (placeholder.data("galaxieWebFormLoaded")) { return; }
			placeholder.data("galaxieWebFormLoaded", true);
			loadList(placeholder);
		});
	}

	// A form's public sign-up list (WebForms.cfc's renderPublicListHtml), fetched after the page loads like the form, so the
	// cached page never shows an old list. A form whose list isn't public shows nothing.
	function loadList(placeholder) {
		$.ajax({
			type: "post",
			url: proxyUrl + "/Forms.cfc?method=getWebFormListForPage",
			data: { alias: placeholder.attr("data-webform") },
			dataType: "json",
			cache: false
		}).done(function(response) {
			if (!response || response.success !== true || !response.html) {
				placeholder.empty().attr("hidden", "hidden");
				return;
			}
			placeholder.html(response.html).removeAttr("hidden");
			setUpList(placeholder);
		}).fail(function() {
			placeholder.empty().attr("hidden", "hidden");
		});
	}

	// Lists of the same form on this page, reloaded after someone signs up so they see their own row.
	function reloadLists(alias) {
		$(".galaxieWebFormList").filter(function() { return $(this).attr("data-webform") === alias; }).each(function() {
			loadList($(this));
		});
	}

	function setUpList(placeholder) {
		var table = placeholder.find(".galaxieWebFormListTable");
		var rows = table.find("tbody tr");
		var count = placeholder.find(".galaxieWebFormListCount");
		var total = rows.length;
		var allText = count.text();
		function stripe() {
			table.find("tbody tr").filter(function() { return this.style.display !== "none"; }).each(function(i) { $(this).toggleClass("galaxieWebFormListAlt", i % 2 === 1); });
		}
		stripe();
		placeholder.find(".galaxieWebFormListSearch").on("input", function() {
			var text = $.trim($(this).val()).toLowerCase();
			var shown = 0;
			rows.each(function() {
				var match = !text.length || $(this).text().toLowerCase().indexOf(text) >= 0;
				$(this).toggle(match);
				if (match) { shown++; }
			});
			count.text(text.length ? tx("forms.shownOf", { shown: shown, total: total }, "{shown} of {total}") : allText);
			stripe();
		});
		// Click a heading to sort by it; click again to reverse. Numbers sort as numbers.
		placeholder.find(".galaxieWebFormListSort").each(function(column) {
			$(this).on("click", function() {
				var ascending = $(this).attr("data-sort") !== "asc";
				placeholder.find(".galaxieWebFormListSort").removeAttr("data-sort").closest("th").removeAttr("aria-sort");
				$(this).attr("data-sort", ascending ? "asc" : "desc").closest("th").attr("aria-sort", ascending ? "ascending" : "descending");
				var sorted = rows.get().sort(function(a, b) {
					var x = $.trim($(a).children().eq(column).text()), y = $.trim($(b).children().eq(column).text());
					var result = ($.isNumeric(x) && $.isNumeric(y)) ? x - y : x.localeCompare(y, undefined, { sensitivity: "base" });
					return ascending ? result : -result;
				});
				table.find("tbody").append(sorted);
				stripe();
			});
		});
	}

	function loadForm(placeholder) {
		$.ajax({
			type: "post",
			url: proxyUrl + "/Forms.cfc?method=getWebFormForPage",
			data: { alias: placeholder.attr("data-webform"), eventPostId: placeholder.attr("data-event-post") || 0 },
			dataType: "json",
			cache: false
		}).done(function(response) {
			if (!response || response.success !== true) {
				// An inactive or deleted form shows nothing in its place.
				placeholder.empty().attr("hidden", "hidden");
				return;
			}
			// A form that needs a sign-in (2026-11-19): why, and a Sign in button. Once they've signed in, the form loads again.
			if (response.signIn === true) {
				var signInBox = $('<div class="galaxieWebFormSignIn"></div>').append($("<p></p>").text(response.message || tx("forms.signInFirst", {}, "Please sign in first.")));
				var signInButton = $('<button type="button" class="k-button k-primary"></button>').text(tx("forms.signIn", {}, "Sign in"));
				signInButton.on("click", function() {
					galaxieLoader.members(function() { galaxieMembers.openSignIn(); });
				});
				placeholder.empty().removeAttr("hidden").append(signInBox.append(signInButton));
				$(document).one("galaxieMemberChanged", function() { loadForm(placeholder); });
				return;
			}
			// An event whose sign-ups aren't open: only why (full, closed, postponed).
			if (response.closed === true) {
				placeholder.empty().removeAttr("hidden").append($('<p class="galaxieEventRsvpClosed"></p>').append($("<strong></strong>").text(response.message || tx("forms.closed", {}, "Sign-ups are closed."))));
				return;
			}
			placeholder.html(response.html).removeAttr("hidden");
			if (response.placesText) {
				placeholder.prepend($('<p class="galaxieEventPlaces"></p>').text(response.placesText));
			}
			// A paid event: the price and the refund rule, above the form.
			if (response.priceText) {
				placeholder.prepend($('<p class="galaxieEventPrice"></p>').text(response.priceText));
			}
			var form = placeholder.find("form.galaxieWebFormForm");
			form.data("token", response.token);
			// Signed in (a form that needs it): their name to start with, and their account's email address, which can't be changed.
			if (response.signedInAs) {
				form.prepend($('<p class="galaxieWebFormSignedInAs"></p>').text(tx("forms.signedInAs", { name: response.signedInAs }, "Signed in as {name}.")));
			}
			$.each(response.prefill || {}, function(name, value) {
				form.find(":input").filter(function() { return this.name === name; }).each(function() { if (!$(this).val()) { $(this).val(value); } });
			});
			$.each(response.lockedFields || [], function(i, name) {
				form.find(":input").filter(function() { return this.name === name; }).prop("readonly", true);
			});
			colorRows(form);
			setUpWidgets(form);
			if (response.captcha === true) { loadCaptcha(form); }
			form.on("submit", function(e) {
				e.preventDefault();
				send(form, placeholder);
			});
		}).fail(function() {
			placeholder.empty().attr("hidden", "hidden");
		});
	}

	// Every row the form ends up with, whatever was added to it: the first one plain, the next one tinted, and so on.
	function colorRows(form) {
		form.addClass("galaxieFormRows").children().not(".galaxieWebFormHp, .galaxieWebFormStatus").each(function(i) {
			$(this).addClass("galaxieFormRow").toggleClass("galaxieFormLine", i > 0).toggleClass("galaxieFormRowAlt", i % 2 === 1);
		});
	}

	function setUpWidgets(form) {
		if ($.fn.kendoDropDownList) {
			form.find("select").each(function() {
				var select = $(this);
				// A choice that is full (see choice limits in WebForms.cfc) comes as a disabled option, which Kendo's list doesn't
				// know about: it is shown greyed out and can't be picked.
				var full = select.find("option:disabled").map(function() { return this.value; }).get();
				// The items are passed in, as Kendo (2020) leaves disabled options out when it reads them from the select.
				var items = select.find("option").map(function() { return { text: $(this).text(), value: this.value }; }).get();
				select.kendoDropDownList({
					dataSource: items,
					dataTextField: "text",
					dataValueField: "value",
					// Searchable, like the dropdowns in the admin site: typing narrows the list.
					filter: "contains",
					optionLabel: false,
					template: function(item) {
						var text = $("<div/>").text(item.text).html();
						return full.indexOf(item.value) >= 0 ? '<span class="k-state-disabled">' + text + '</span>' : text;
					},
					select: function(e) {
						if (e.dataItem && full.indexOf(e.dataItem.value) >= 0) { e.preventDefault(); }
					}
				});
			});
		}
		if ($.fn.kendoDatePicker) {
			form.find("input.galaxieWebFormDate").each(function() {
				$(this).kendoDatePicker({ format: "yyyy-MM-dd" });
			});
		}
	}

	// The same captcha as the comment form: the server keeps the word in the visitor's session and returns its image.
	function loadCaptcha(form) {
		$.ajax({
			type: "post",
			url: proxyUrl + "/Comments.cfc?method=getCaptchaAsJson",
			dataType: "json",
			cache: false
		}).done(function(response) {
			var row = $.isArray(response) ? response[0] : response;
			var url = row && (row.captchaImageUrl || row.CAPTCHAIMAGEURL);
			if (url) {
				form.find(".galaxieWebFormCaptchaImage").empty().append($('<img>').attr("alt", tx("booking.captchaAlt", {}, "Captcha: the text to type")).attr("src", url + "&reload=" + new Date().getTime()));
			}
		});
	}

	function collectValues(form) {
		var values = {};
		form.find(".galaxieWebFormField[data-field]").each(function() {
			var field = $(this);
			var name = field.attr("data-field");
			var type = field.attr("data-type");
			if (!type) { return; } // the captcha, sent separately
			if (type === "checkboxes") {
				values[name] = field.find("input:checked").map(function() { return this.value; }).get().join(",");
			} else if (type === "radio") {
				values[name] = field.find("input:checked").val() || "";
			} else if (type === "consent") {
				values[name] = field.find("input").is(":checked") ? "yes" : "";
			} else {
				values[name] = $.trim(field.find("input, textarea, select").filter("[name='" + name + "']").val() || "");
			}
		});
		return values;
	}

	function clearProblems(form) {
		form.find(".galaxieWebFormError").attr("hidden", "hidden").text("");
		form.find("[aria-invalid]").removeAttr("aria-invalid");
		form.find(".galaxieWebFormStatus").text("");
	}

	function showProblems(form, errors, message) {
		var first = null;
		$.each(errors || {}, function(name, text) {
			var field = form.find(".galaxieWebFormField[data-field='" + name + "']");
			field.find(".galaxieWebFormError").text(text).removeAttr("hidden");
			field.find("input, textarea, select").attr("aria-invalid", "true");
			if (!first) { first = field; }
		});
		form.find(".galaxieWebFormStatus").text(message || (first ? tx("forms.checkFields", {}, "Please check the highlighted fields.") : ""));
		if (first) { first.find("input, textarea, select").first().focus(); }
	}

	function send(form, placeholder) {
		clearProblems(form);
		var button = form.find("button[type='submit']");
		button.prop("disabled", true);
		$.ajax({
			type: "post",
			url: proxyUrl + "/Forms.cfc?method=submitWebForm",
			data: {
				alias: form.attr("data-alias"),
				token: form.data("token"),
				valuesJson: JSON.stringify(collectValues(form)),
				captchaText: $.trim(form.find("input[name='captchaText']").val() || ""),
				website: form.find("input[name='website']").val(),
				subscribeToBlog: form.find("input[name='subscribeToBlog']").is(":checked") ? "yes" : "",
				postId: placeholder.closest("[data-postid]").attr("data-postid") || 0,
				// An event RSVP's own questions.
				eventPostId: placeholder.attr("data-event-post") || 0,
				rsvpPartySize: form.find("select[name='rsvpPartySize']").val() || 1,
				rsvpLocation: form.find("input[name='rsvpLocation']:checked").val() || 0
			},
			dataType: "json",
			cache: false
		}).done(function(response) {
			if (response && response.success === true) {
				// A paid event: on to Stripe's payment page; the place is confirmed when the payment arrives.
				if (response.checkoutUrl) {
					form.find(".galaxieWebFormStatus").text(response.confirmationMessage || tx("forms.toPayment", {}, "Taking you to the payment page..."));
					window.location.href = response.checkoutUrl;
					return;
				}
				reloadLists(form.attr("data-alias"));
				if (response.confirmationUrl) {
					window.location.href = response.confirmationUrl;
					return;
				}
				var confirmation = $('<p class="galaxieWebFormConfirmation" role="status" tabindex="-1"></p>').text(response.confirmationMessage || tx("forms.sent", {}, "Thank you. Your form was sent."));
				placeholder.find(".galaxieEventPlaces").remove();
				form.replaceWith(confirmation);
				confirmation.focus();
				return;
			}
			button.prop("disabled", false);
			if (response && response.placesText) {
				placeholder.find(".galaxieEventPlaces").text(response.placesText);
			}
			showProblems(form, response && response.errors, response && response.message);
			// A wrong captcha word gets a new image to try again with.
			if (response && response.errors && response.errors.captchaText) {
				form.find("input[name='captchaText']").val("");
				loadCaptcha(form);
			}
		}).fail(function() {
			button.prop("disabled", false);
			form.find(".galaxieWebFormStatus").text(tx("forms.notSent", {}, "The form could not be sent. Please try again in a moment."));
		});
	}

	// The cancel link in an RSVP confirmation email: shows the sign-up and a button to cancel it, in a window over the page.
	function manageRsvp(token, options) {
		baseUrl = (options && options.baseUrl) || baseUrl;
		proxyUrl = baseUrl + "/api";
		var box = $('<div class="galaxieRsvpManage"></div>').appendTo("body");
		var dialog = box.kendoWindow({ title: tx("rsvp.yourPlace", {}, "Your place"), modal: true, width: Math.min(560, $(window).width() - 30), visible: false, close: function() { this.destroy(); } }).data("kendoWindow");
		$.ajax({ type: "post", url: proxyUrl + "/Events.cfc?method=getManagedRsvp", data: { token: token }, dataType: "json", cache: false })
			.done(function(rsvp) {
				if (!rsvp || rsvp.success !== true) {
					box.append($("<p></p>").text(tx("rsvp.notFound", {}, "We couldn't find this sign-up. The link may be incomplete - please use the link in your confirmation email.")));
				} else {
					box.append($("<h4></h4>").append($("<a></a>").attr("href", rsvp.postUrl).text(rsvp.title)));
					var details = $("<p></p>").appendTo(box);
					details.append($("<b></b>").text(rsvp.when));
					details.append("<br/>").append(document.createTextNode(tx("rsvp.people", { count: Number(rsvp.partySize) || 1 }, { one: "{count} person", other: "{count} people" })));
					if (rsvp.how) { details.append("<br/>").append(document.createTextNode(rsvp.how)); }
					if (rsvp.paid) { details.append("<br/>").append(document.createTextNode(tx("rsvp.paid", { amount: rsvp.paid }, "Paid: {amount}"))); }
					var status = $('<p role="status" aria-live="polite"></p>').appendTo(box);
					if (rsvp.status === "cancelled") {
						status.text(tx("rsvp.isCancelled", {}, "This place is cancelled."));
					} else if (!rsvp.canCancel) {
						status.text(tx("rsvp.started", {}, "The event has started, so this can't be cancelled any more."));
					} else {
						status.text(tx("rsvp.cantCome", {}, "Can't come after all? Cancelling frees your place for someone else.") + (rsvp.refundNote ? " " + rsvp.refundNote : ""));
						$('<button type="button" class="k-button k-primary"></button>').text(tx("rsvp.cancelMine", {}, "Cancel my place")).appendTo(box).on("click", function() {
							var button = $(this);
							var go = function () { cancelPlace(button); };
							// Asks first (owner 11-02). galaxieConfirm is in blogJsContent.cfm; the browser's own box if it isn't there.
							if (typeof window.galaxieConfirm === "function") { window.galaxieConfirm(tx("rsvp.cancelAsk", {}, "Cancel your place?"), tx("rsvp.goesToOther", {}, "Your place goes to someone else."), go); }
							else if (window.confirm(tx("rsvp.cancelAsk", {}, "Cancel your place?") + " " + tx("rsvp.goesToOther", {}, "Your place goes to someone else."))) { go(); }
						});
						var cancelPlace = function(button) {
							button.prop("disabled", true);
							$.ajax({ type: "post", url: proxyUrl + "/Events.cfc?method=cancelManagedRsvp", data: { token: token }, dataType: "json", cache: false })
								.done(function(response) {
									if (response && response.success === true) {
										button.remove();
										status.text(tx("rsvp.cancelledNow", {}, "Your place is cancelled. We've emailed you to confirm.") + (response.refunded ? " " + tx("rsvp.refunded", { amount: response.refunded }, "Refunded: {amount}.") : ""));
									} else {
										button.prop("disabled", false);
										status.text((response && response.message) || tx("rsvp.notCancelled", {}, "Your place could not be cancelled. Please try again."));
									}
								})
								.fail(function() {
									button.prop("disabled", false);
									status.text(tx("rsvp.notCancelledMoment", {}, "Your place could not be cancelled. Please try again in a moment."));
								});
						};
					}
				}
				dialog.center().open();
			});
	}

	// The event sign-up forms on the page, fetched again (the places left change when a place is released or paid for).
	function reloadEventForms() {
		$(".galaxieWebForm[data-event-post]").each(function() { loadForm($(this)); });
	}

	// Back from Stripe's payment page for a paid event. The verified webhook confirms the place; this only waits for it.
	function rsvpCheckoutReturn(params, options) {
		baseUrl = (options && options.baseUrl) || baseUrl;
		proxyUrl = baseUrl + "/api";
		if (window.history && window.history.replaceState) {
			window.history.replaceState(null, "", window.location.pathname + window.location.hash);
		}
		var box = $('<div class="galaxieRsvpManage" role="status" aria-live="polite"></div>').appendTo("body");
		var dialog = box.kendoWindow({ title: tx("rsvp.yourPlace", {}, "Your place"), modal: true, width: Math.min(560, $(window).width() - 30), visible: false, close: function() { this.destroy(); } }).data("kendoWindow");
		if (params.cancelled) {
			$.ajax({ type: "post", url: proxyUrl + "/Events.cfc?method=cancelRsvpCheckout", data: { token: params.cancelled }, dataType: "json", cache: false })
				.always(function() {
					reloadEventForms();
					box.empty().append($("<h4></h4>").text(tx("booking.paymentCancelled", {}, "Payment cancelled"))).append($("<p></p>").text(tx("rsvp.notSignedUp", {}, "You weren't signed up and nothing was charged, so the places are free again. You're welcome to sign up whenever you're ready.")));
					dialog.center().open();
				});
			return;
		}
		box.append($("<p></p>").text(tx("booking.checkingPayment", {}, "Checking your payment...")));
		dialog.center().open();
		var tries = 0;
		(function check() {
			tries++;
			$.ajax({ type: "post", url: proxyUrl + "/Events.cfc?method=getRsvpCheckoutResult", data: { sessionId: params.session }, dataType: "json", cache: false })
				.done(function(result) {
					if (result && result.success && result.paid) {
						box.empty();
						box.append($("<h4></h4>").text(tx("rsvp.havePlace", {}, "You have a place")));
						var details = $("<p></p>").appendTo(box);
						details.append($("<b></b>").text(result.title)).append("<br/>").append(document.createTextNode(result.when));
						details.append("<br/>").append(document.createTextNode(tx("rsvp.people", { count: Number(result.partySize) || 1 }, { one: "{count} person", other: "{count} people" })));
						if (result.how) { details.append("<br/>").append(document.createTextNode(result.how)); }
						box.append($("<p></p>").text(tx("rsvp.paymentDone", {}, "Thank you - your payment went through. A confirmation with a calendar file and a link to cancel is on its way by email.")));
						reloadEventForms();
						dialog.center();
					} else if (tries < 10) {
						setTimeout(check, 2000);
					} else {
						box.empty().append($("<h4></h4>").text(tx("booking.thanks", {}, "Thank you"))).append($("<p></p>").text(tx("booking.beingConfirmed", {}, "Your payment is being confirmed. Your confirmation email is on its way; if it hasn't arrived in a few minutes, please check your spam folder.")));
						dialog.center();
					}
				});
		})();
	}

	return { init: init, manageRsvp: manageRsvp, rsvpCheckoutReturn: rsvpCheckoutReturn };

})(jQuery);
