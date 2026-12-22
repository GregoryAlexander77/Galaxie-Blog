/*
	Galaxie Blog bookings on the site (2026-10-14).

	A booking widget is placed in a post or page as <div class="galaxieBooking" data-booking="type-alias">[Booking: Name]</div>, or
	data-booking="*" for every booking type (the post editor's Insert > Booking). This script is downloaded only on pages that have
	one - see galaxieLoader.bookings in includes/templates/head.cfm and the check in includes/templates/tailEndScripts.cfm - and walks
	the visitor through: the booking type (grouped by category), the way to meet when there's a choice, a day on a calendar, a free
	time shown in the visitor's own time zone, then their details and the type's questions. The server (ProxyController.cfc's
	getBookingWidget, getBookingSlots, getBookingQuestions and submitBooking; models/Bookings.cfc) works out the free times and
	checks everything again when booking; nothing here is relied on for safety.

	Times: the server lists each free time as the blog's wall-clock time ("local", which it books by) and as a UTC instant ("utc").
	The visitor sees the UTC instant in their chosen time zone, so a day on the calendar is the visitor's day.
*/
var galaxieBookings = (function($) {

	var proxyUrl = "";

	// Layout only. Colors and fonts come from the Kendo theme's classes.
	function addStyles() {
		if ($("#galaxieBookingStyles").length) { return; }
		$("head").append($('<style id="galaxieBookingStyles"></style>').text(
			".galaxieBooking { margin: 1.5em 0; }" +
			".galaxieBookingCategory { margin: 0.25em 0; }" +
			".galaxieBookingType { padding: 0.25em 0; }" +
			// A type with a picture (2026-10-22): the picture on the left, like a shop product; above the text on a mobile.
			".galaxieBookingTypeWithPicture { display: flex; gap: 16px; align-items: flex-start; }" +
			".galaxieBookingPicture { width: 150px; height: 150px; object-fit: cover; border-radius: 6px; flex: none; }" +
			".galaxieBookingTypeBody { flex: 1 1 auto; min-width: 0; }" +
			"@media (max-width: 600px) { .galaxieBookingTypeWithPicture { flex-direction: column; } .galaxieBookingPicture { width: 100%; height: 200px; } }" +
			".galaxieBookingType h4 { margin: 0 0 0.25em 0; }" +
			".galaxieBookingMeta { margin-bottom: 0.4em; }" +
			".galaxieBookingStep { margin: 1em 0; }" +
			".galaxieBookingBack { background: none; border: 0; padding: 0; font: inherit; color: inherit; text-decoration: underline; cursor: pointer; }" +
			".galaxieBookingCalendarRow { display: flex; flex-wrap: wrap; gap: 1.5em; align-items: flex-start; }" +
			// .k-widget too (2026-10-17): the theme's .k-widget.k-calendar { width: 90% } loads later and won, so the calendar
			// stretched across the page with its days on the left.
			".galaxieBookingCalendarRow .k-widget.k-calendar, .galaxieBookingCalendarRow .k-calendar { width: auto; display: inline-block; max-width: 100%; }" +
			".galaxieBookingTimes { flex: 1 1 14em; min-width: 12em; }" +
			// "No free times this month" above the calendar, over the site's thin divider (#e2e2e2 on a light theme) (owner, 2026-10-17).
			".galaxieBookingNotice { padding-bottom: 10px; border-bottom: 1px solid rgba(128,128,128,0.3); }" +
			".galaxieBookingTimes .k-button { margin: 0 0.4em 0.4em 0; min-width: 6.5em; }" +
			".galaxieBookingField { margin: 0 0 1em 0; }" +
			".galaxieFormRows .galaxieBookingStatus:not(:empty) { margin: 0; padding: 12px 14px; border-top: 1px solid rgba(128,128,128,0.35); }" +
			// Rows with alternating colors and a line between them, like the administrative site (2026-12-04, owner).
			".galaxieFormRows { border: 1px solid rgba(128,128,128,0.35); border-radius: 8px; overflow: hidden; }" +
			".galaxieFormRows .galaxieFormRow { margin: 0; padding: 12px 14px; }" +
			".galaxieFormRows .galaxieFormRow.galaxieFormLine { border-top: 1px solid rgba(128,128,128,0.35); }" +
			".galaxieFormRows .galaxieFormRowAlt { background-image: linear-gradient(rgba(128,128,128,0.1), rgba(128,128,128,0.1)); }" +
			".galaxieBookingField > label { display: block; margin-bottom: 0.3em; }" +
			".galaxieBookingField .k-textbox, .galaxieBookingField textarea, .galaxieBookingField .k-dropdown, .galaxieBookingField .k-datepicker { width: 100%; max-width: 40em; box-sizing: border-box; }" +
			".galaxieBookingError { display: block; position: static; margin-top: 0.3em; }" +
			".galaxieBookingError[hidden] { display: none; }" +
			".galaxieBookingHp { position: absolute; left: -10000px; top: auto; width: 1px; height: 1px; overflow: hidden; }" +
			".galaxieBookingCaptchaImage img { display: block; margin-bottom: 0.5em; max-width: 100%; }" +
			".galaxieWebFormField { margin: 0 0 1em 0; }" +
			".galaxieWebFormField > label { display: block; margin-bottom: 0.3em; }" +
			".galaxieWebFormGroup { border: 0; margin: 0; padding: 0; }" +
			".galaxieWebFormChoice { margin: 0.25em 0; }" +
			".galaxieWebFormField .k-textbox, .galaxieWebFormField textarea { width: 100%; max-width: 40em; box-sizing: border-box; }" +
			".galaxieWebFormError { display: block; position: static; margin-top: 0.3em; }" +
			".galaxieWebFormError[hidden] { display: none; }"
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
	// The same, ready to put in HTML or an attribute.
	function txh(key, values, english) { return $("<div></div>").text(tx(key, values, english)).html().replace(/"/g, "&quot;"); }
	// The page's language, or empty on an English page, where dates and times are written as they always were.
	function pageLanguage() {
		var code = document.documentElement.lang || "en";
		return /^en(-|$)/i.test(code) ? "" : code;
	}
	// English pages keep the visitor's own region ([]) and the 12-hour clock; another language's page its own way.
	function dateLocale() { return pageLanguage() || []; }
	function clock(options) { if (!pageLanguage()) { options.hour12 = true; } return options; }
	function escapeHtml(value) {
		return $("<div/>").text(value === null || value === undefined ? "" : String(value)).html();
	}

	// The visitor's own time zone, and the list to choose from (modern browsers list every zone).
	function browserTimeZone() {
		try { return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC"; } catch (e) { return "UTC"; }
	}
	function timeZoneList(blogZone) {
		var zones = [];
		try { if (Intl.supportedValuesOf) { zones = Intl.supportedValuesOf("timeZone"); } } catch (e) { zones = []; }
		$.each([browserTimeZone(), blogZone, "UTC"], function(i, zone) { if (zone && zones.indexOf(zone) < 0) { zones.unshift(zone); } });
		return zones;
	}
	// yyyy-mm-dd of an instant in a time zone.
	function dayKey(date, zone) {
		var parts = {};
		$.each(new Intl.DateTimeFormat("en-US", { timeZone: zone, year: "numeric", month: "2-digit", day: "2-digit" }).formatToParts(date), function(i, p) { parts[p.type] = p.value; });
		return parts.year + "-" + parts.month + "-" + parts.day;
	}
	// Times are always 12-hour, 1:00 PM (owner, 2026-10-21), whatever the browser's region.
	function formatTime(utc, zone) {
		return new Date(utc).toLocaleTimeString(dateLocale(), clock({ timeZone: zone, hour: "numeric", minute: "2-digit" }));
	}
	function formatWhen(utc, zone) {
		return new Date(utc).toLocaleString(dateLocale(), clock({ timeZone: zone, weekday: "long", month: "long", day: "numeric", year: "numeric", hour: "numeric", minute: "2-digit" }));
	}
	function pad(n) { return (n < 10 ? "0" : "") + n; }
	function dateText(date) { return date.getFullYear() + "-" + pad(date.getMonth() + 1) + "-" + pad(date.getDate()); }
	function formatPrice(type) {
		if (!type.price || Number(type.price) <= 0) { return tx("booking.free", {}, "Free"); }
		// priceText is formatted on the server in the blog's currency (Blog Settings > Payments), eg. $99.00.
		var price = type.priceText || Number(type.price).toFixed(2);
		return (type.isGroup && type.pricingUnit === "perPerson" ? tx("booking.perPerson", { price: price }, "{price} per person") : price) + (type.paymentNote ? " · " + type.paymentNote : "");
	}
	function formatLength(minutes) {
		minutes = Number(minutes);
		if (minutes < 60) { return tx("booking.minutes", { count: minutes }, { one: "{count} minute", other: "{count} minutes" }); }
		var hours = Math.floor(minutes / 60), rest = minutes % 60;
		return tx("booking.hours", { count: hours }, { one: "{count} hour", other: "{count} hours" }) + (rest ? " " + tx("booking.minutes", { count: rest }, { one: "{count} minute", other: "{count} minutes" }) : "");
	}

	function init(options) {
		proxyUrl = ((options && options.baseUrl) || "") + "/api";
		addStyles();
		$(".galaxieBooking[data-booking]").each(function() {
			var box = $(this);
			if (box.data("galaxieBookingLoaded")) { return; }
			box.data("galaxieBookingLoaded", true);
			load(box);
		});
	}

	function load(box) {
		$.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=getBookingWidget", data: { alias: box.attr("data-booking") }, dataType: "json", cache: false })
			.done(function(response) {
				if (!response || response.success !== true || !response.types.length) {
					box.empty().attr("hidden", "hidden");
					return;
				}
				var state = {
					box: box,
					types: response.types,
					token: response.token,
					captcha: response.captcha === true,
					blogZone: response.timeZone,
					zone: browserTimeZone(),
					type: null,
					location: null,
					slots: {},
					fetched: {},
					slot: null
				};
				box.removeAttr("hidden");
				if (state.types.length === 1) { chooseType(state, state.types[0]); } else { showTypes(state); }
			})
			.fail(function() { box.empty().attr("hidden", "hidden"); });
	}

	// Step 1: the booking types, under their categories. Each category is its own rounded card, white and gray in turn, like the
	// admin home's cards (galaxieBlocks in blogContentCss.cfm, owner 2026-10-22).
	function showTypes(state) {
		var blocks = $('<div class="galaxieBlocks"></div>').appendTo(state.box.empty());
		var box = null;
		var lastCategory = null;
		$.each(state.types, function(i, type) {
			if (box === null || type.category !== lastCategory) {
				lastCategory = type.category;
				box = $('<div class="galaxieBlock"></div>').addClass(blocks.children().length % 2 ? "k-alt" : "k-content").appendTo(blocks);
				if (type.category) { box.append($('<h3 class="galaxieBookingCategory"></h3>').text(type.category)); }
			}
			var card = $('<div class="galaxieBookingType"></div>');
			var text = card;
			if (type.imageUrl) {
				card.addClass("galaxieBookingTypeWithPicture").append($('<img class="galaxieBookingPicture" alt="">').attr("src", type.imageUrl));
				text = $('<div class="galaxieBookingTypeBody"></div>').appendTo(card);
			}
			text.append($("<h4></h4>").text(type.name));
			text.append($('<div class="galaxieBookingMeta"></div>').text(formatLength(type.durationMinutes) + " · " + formatPrice(type)));
			if (type.description) { text.append($("<p></p>").html(escapeHtml(type.description).replace(/\n/g, "<br/>"))); }
			text.append($('<button type="button" class="k-button k-primary"></button>').text(tx("booking.book", {}, "Book")).on("click", function() { chooseType(state, type); }));
			box.append(card);
		});
	}

	// Step 2: where to meet, when the type offers more than one way.
	function chooseType(state, type) {
		state.type = type;
		state.location = null;
		state.slots = {};
		state.fetched = {};
		state.slot = null;
		var box = state.box.empty();
		if (state.types.length > 1) {
			box.append($('<button type="button" class="galaxieBookingBack"></button>').text("← " + tx("booking.allBookings", {}, "All bookings")).on("click", function() { showTypes(state); }));
		}
		box.append($("<h3></h3>").text(type.name));
		box.append($('<div class="galaxieBookingMeta"></div>').text(formatLength(type.durationMinutes) + " · " + formatPrice(type)));
		if (type.locations.length === 1) {
			state.location = type.locations[0];
			box.append($('<p class="galaxieBookingWhere"></p>').text(state.location.label));
			showCalendar(state);
			return;
		}
		var step = $('<fieldset class="galaxieBookingStep galaxieWebFormGroup"><legend></legend></fieldset>');
		step.find("legend").text(tx("booking.howMeet", {}, "How would you like to meet?"));
		$.each(type.locations, function(i, location) {
			var id = "galaxieBookingLocation_" + type.alias + "_" + location.locationOptionId;
			var radio = $('<input type="radio" class="k-radio" name="galaxieBookingLocation">').attr("id", id).val(location.locationOptionId);
			radio.on("change", function() {
				state.location = location;
				state.slots = {};
				state.fetched = {};
				state.slot = null;
				showCalendar(state);
			});
			step.append($('<div class="galaxieWebFormChoice"></div>').append(radio).append(" ").append($("<label></label>").attr("for", id).text(location.label)));
		});
		box.append(step);
		box.append('<div class="galaxieBookingWhen"></div>');
	}

	// Step 3: a calendar of the days with free times, and the times of the chosen day.
	function showCalendar(state) {
		// state.whenBox, state.fetchSlots and state.onPick let the visitor's own booking page reuse this to pick a new time.
		var when = state.whenBox || state.box.find(".galaxieBookingWhen");
		if (!when.length) { when = $('<div class="galaxieBookingWhen"></div>').appendTo(state.box); }
		when.empty();
		var zoneRow = $('<div class="galaxieBookingStep"></div>').append('<label>' + txh("booking.timesShownIn", {}, "Times are shown in:") + ' </label>');
		var zoneInput = $("<input>").appendTo(zoneRow);
		when.append(zoneRow);
		// Shown when the month on the calendar has no free times (updateNotice).
		var notice = $('<div class="galaxieBookingNotice galaxieBookingStep" role="status"></div>').hide().appendTo(when);
		var row = $('<div class="galaxieBookingCalendarRow galaxieBookingStep"></div>').appendTo(when);
		var calendarDiv = $("<div></div>").appendTo(row);
		var times = $('<div class="galaxieBookingTimes" aria-live="polite"></div>').appendTo(row);
		times.text(tx("booking.chooseDay", {}, "Choose a day."));
		when.append('<div class="galaxieBookingDetails"></div>');

		zoneInput.kendoDropDownList({
			// Shown as "America/Los Angeles": the underscore in the zone name is only for computers (2026-10-16).
			dataSource: $.map(timeZoneList(state.blogZone), function(zone) { return { text: zone.replace(/_/g, " "), value: zone }; }),
			dataTextField: "text",
			dataValueField: "value",
			value: state.zone,
			filter: "contains",
			change: function() {
				state.zone = this.value();
				state.slot = null;
				when.find(".galaxieBookingDetails").empty();
				refreshCalendar();
				times.text(tx("booking.chooseDay", {}, "Choose a day."));
				updateNotice();
			}
		});

		var refreshing = false;
		var calendar = calendarDiv.kendoCalendar({
			min: new Date(),
			// No "today" link: today usually can't be booked (the minimum notice).
			footer: false,
			disableDates: function(date) { return !hasDay(date); },
			change: function() { showTimes(this.value()); },
			navigate: function() { if (!refreshing) { fetchMonth(this.current()); updateNotice(this.current()); } }
		}).data("kendoCalendar");

		// The visitor's calendar days, from the free times in their time zone.
		function hasDay(date) {
			return !!byDay()[dateText(date)];
		}
		function byDay() {
			var days = {};
			$.each(state.slots, function(local, slot) {
				var key = dayKey(new Date(slot.utc), state.zone);
				(days[key] = days[key] || []).push(slot);
			});
			return days;
		}
		// "No free times this month" above the calendar, once the month's times have loaded and none of its days has any.
		function monthText(date) { return dateText(new Date(date.getFullYear(), date.getMonth(), 1)).slice(0, 7); }
		// current: the month shown. Kendo also navigates while the calendar is being built, before calendar is set.
		function updateNotice(current) {
			if (!current && !calendar) { return; }
			var month = monthText(current || calendar.current());
			var loaded = state.loadedMonths && state.loadedMonths[month];
			var hasFree = false;
			$.each(byDay(), function(day) { if (day.slice(0, 7) === month) { hasFree = true; return false; } });
			if (loaded && !hasFree) {
				notice.text(tx("booking.noTimesMonth", {}, "No free times this month. Try the next month.")).show();
				times.empty();
			} else {
				notice.hide();
				if (!times.children().length && !$.trim(times.text())) { times.text(tx("booking.chooseDay", {}, "Choose a day.")); }
			}
		}
		function refreshCalendar() {
			refreshing = true;
			calendar.navigate(calendar.current(), "month");
			refreshing = false;
		}
		// The free times for the month shown, with a day either side so time zones far from the blog's are covered.
		function fetchMonth(current) {
			var first = new Date(current.getFullYear(), current.getMonth(), 1);
			var last = new Date(current.getFullYear(), current.getMonth() + 1, 0);
			first.setDate(first.getDate() - 1);
			last.setDate(last.getDate() + 1);
			var key = dateText(first);
			if (state.fetched[key]) { return; }
			state.fetched[key] = true;
			(state.fetchSlots ? state.fetchSlots(dateText(first), dateText(last)) : $.ajax({
				type: "post", url: proxyUrl + "/Bookings.cfc?method=getBookingSlots", dataType: "json", cache: false,
				data: { alias: state.type.alias, locationOptionId: state.location.locationOptionId, fromDate: dateText(first), toDate: dateText(last) }
			})).done(function(response) {
				if (response && response.success) {
					$.each(response.slots, function(i, slot) { state.slots[slot.local] = slot; });
					refreshCalendar();
					state.loadedMonths = state.loadedMonths || {};
					state.loadedMonths[monthText(current)] = true;
					updateNotice();
				}
			});
		}
		function showTimes(date) {
			state.slot = null;
			when.find(".galaxieBookingDetails").empty();
			times.empty();
			var list = (byDay()[dateText(date)] || []).sort(function(a, b) { return a.utc < b.utc ? -1 : 1; });
			if (!list.length) { times.text(tx("booking.noTimesDay", {}, "No free times on this day.")); return; }
			times.append($("<p></p>").text(date.toLocaleDateString(dateLocale(), { weekday: "long", month: "long", day: "numeric" })));
			$.each(list, function(i, slot) {
				var label = formatTime(slot.utc, state.zone) + (state.type.isGroup ? " (" + tx("booking.placesLeft", { count: slot.spotsLeft }, { one: "{count} place left", other: "{count} places left" }) + ")" : "");
				times.append($('<button type="button" class="k-button"></button>').text(label).on("click", function() {
					times.find(".k-button").removeClass("k-primary").attr("aria-pressed", "false");
					$(this).addClass("k-primary").attr("aria-pressed", "true");
					state.slot = slot;
					if (state.onPick) { state.onPick(slot); } else { showDetails(state); }
				}));
			});
		}
		fetchMonth(new Date());
	}

	// Step 4: the visitor's details and the type's questions.
	// The same rows as the forms (webForms.js): the first one plain, the next one tinted, and so on, the booking type's questions too.
	function colorRows(form) {
		form.addClass("galaxieFormRows").find("> .galaxieBookingSummary, > .galaxieBookingField, > .galaxieBookingQuestions > .galaxieWebFormField, > .galaxieBookingActions").each(function(i) {
			$(this).addClass("galaxieFormRow").toggleClass("galaxieFormLine", i > 0).toggleClass("galaxieFormRowAlt", i % 2 === 1);
		});
	}

	function showDetails(state) {
		var box = state.box.find(".galaxieBookingDetails").empty();
		var form = $('<form class="galaxieBookingForm galaxieBookingStep" novalidate="novalidate"></form>').appendTo(box);
		var prefix = "galaxieBooking_" + state.type.alias + "_";
		form.append($('<p class="galaxieBookingSummary"></p>').html("<b>" + escapeHtml(formatWhen(state.slot.utc, state.zone)) + "</b><br/>" + escapeHtml(state.type.name) + " · " + escapeHtml(state.location.label)));
		function field(name, label, input, required) {
			var div = $('<div class="galaxieBookingField"></div>').attr("data-field", name);
			input.attr("id", prefix + name).attr("name", name);
			if (required) { input.attr("required", "required").attr("aria-required", "true"); }
			div.append($("<label></label>").attr("for", prefix + name).text(label + (required ? " *" : ""))).append(input);
			div.append('<div class="galaxieBookingError k-widget k-tooltip k-tooltip-validation k-invalid-msg" role="alert" hidden="hidden"></div>');
			return div;
		}
		form.append(field("name", tx("booking.yourName", {}, "Your name"), $('<input type="text" class="k-textbox" maxlength="255" autocomplete="name" data-member-fill="name">'), true));
		form.append(field("email", tx("booking.email", {}, "Email address"), $('<input type="email" class="k-textbox" maxlength="255" autocomplete="email" data-member-fill="email">'), true));
		if (state.location.needsPhone) {
			form.append(field("phone", tx("booking.phone", {}, "Phone number to call you on"), $('<input type="tel" class="k-textbox" maxlength="50" autocomplete="tel" data-member-fill="phone">'), true));
		}
		if (state.type.isGroup) {
			var most = Math.min(state.slot.spotsLeft, state.type.groupSize);
			var select = $("<select></select>");
			for (var n = 1; n <= most; n++) { select.append($("<option></option>").val(n).text(n)); }
			form.append(field("partySize", tx("booking.howMany", {}, "How many people"), select, true));
			select.kendoDropDownList();
		}
		var questions = $('<div class="galaxieBookingQuestions"></div>').appendTo(form);
		if (state.type.hasQuestions) {
			$.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=getBookingQuestions", data: { alias: state.type.alias }, dataType: "json", cache: false })
				.done(function(response) {
					if (response && response.html) {
						questions.html(response.html);
						colorRows(form);
						questions.find("select").each(function() { $(this).kendoDropDownList({ optionLabel: false }); });
						questions.find("input.galaxieWebFormDate").each(function() { $(this).kendoDatePicker({ format: "yyyy-MM-dd" }); });
					}
				});
		}
		// Spam protection: a field people never see, and the captcha when the blog uses it.
		form.append('<div class="galaxieBookingHp" aria-hidden="true"><label>' + txh("booking.leaveEmpty", {}, "Leave this empty") + ' <input type="text" name="website" tabindex="-1" autocomplete="off"></label></div>');
		if (state.captcha) {
			var captcha = field("captchaText", tx("booking.captchaLabel", {}, "Enter the text in the image"), $('<input type="text" class="k-textbox" autocomplete="off">'), true);
			captcha.find("label").after('<div class="galaxieBookingCaptchaImage"></div>');
			form.append(captcha);
			loadCaptcha(form);
		}
		form.append($('<div class="galaxieBookingActions"></div>').append($('<button type="submit" class="k-button k-primary"></button>').text(state.type.paysOnline ? tx("booking.continuePayment", {}, "Continue to payment") : (state.type.price > 0 ? tx("booking.book", {}, "Book") : tx("booking.bookNow", {}, "Book now")))));
		form.append('<div class="galaxieBookingStatus" role="status" aria-live="polite"></div>');
		colorRows(form);
		form.on("submit", function(e) { e.preventDefault(); send(state, form); });
		form.find("input[name=name]").focus();
	}

	function loadCaptcha(form) {
		$.ajax({ type: "post", url: proxyUrl + "/Comments.cfc?method=getCaptchaAsJson", dataType: "json", cache: false }).done(function(response) {
			var row = $.isArray(response) ? response[0] : response;
			var url = row && (row.captchaImageUrl || row.CAPTCHAIMAGEURL);
			if (url) {
				form.find(".galaxieBookingCaptchaImage").empty().append($('<img>').attr("alt", tx("booking.captchaAlt", {}, "Captcha: the text to type")).attr("src", url + "&reload=" + new Date().getTime()));
			}
		});
	}

	// The intake answers, as Forms collects them (see assets/js/webForms.js).
	function collectAnswers(form) {
		var values = {};
		form.find(".galaxieBookingQuestions .galaxieWebFormField[data-field]").each(function() {
			var fieldDiv = $(this), name = fieldDiv.attr("data-field"), type = fieldDiv.attr("data-type");
			if (type === "checkboxes") {
				values[name] = fieldDiv.find("input:checked").map(function() { return this.value; }).get().join(",");
			} else if (type === "radio") {
				values[name] = fieldDiv.find("input:checked").val() || "";
			} else if (type === "consent") {
				values[name] = fieldDiv.find("input").is(":checked") ? "yes" : "";
			} else {
				values[name] = $.trim(fieldDiv.find("input, textarea, select").filter("[name='" + name + "']").val() || "");
			}
		});
		return values;
	}

	function send(state, form) {
		form.find(".galaxieBookingError, .galaxieWebFormError").attr("hidden", "hidden").text("");
		form.find(".galaxieBookingStatus").text("");
		// A quick check of the visitor's own details first (the server checks everything again).
		var missing = null;
		form.find(".galaxieBookingField[data-field]").each(function() {
			var input = $(this).find("input[required], select[required]").first();
			if (input.length && !$.trim(input.val() || "").length) {
				$(this).find(".galaxieBookingError").text(tx("booking.required", {}, "This field is required.")).removeAttr("hidden");
				if (!missing) { missing = input; }
			}
		});
		if (missing) {
			form.find(".galaxieBookingStatus").text(tx("booking.checkDetails", {}, "Please check the highlighted details."));
			missing.focus();
			return;
		}
		var button = form.find("button[type=submit]").prop("disabled", true);
		$.ajax({
			type: "post", url: proxyUrl + "/Bookings.cfc?method=submitBooking", dataType: "json", cache: false,
			data: {
				alias: state.type.alias,
				locationOptionId: state.location.locationOptionId,
				startLocal: state.slot.local,
				partySize: form.find("select[name=partySize]").val() || 1,
				name: $.trim(form.find("input[name=name]").val()),
				email: $.trim(form.find("input[name=email]").val()),
				phone: $.trim(form.find("input[name=phone]").val() || ""),
				visitorTimeZone: state.zone,
				valuesJson: JSON.stringify(collectAnswers(form)),
				token: state.token,
				captchaText: $.trim(form.find("input[name=captchaText]").val() || ""),
				website: form.find("input[name=website]").val(),
				postId: state.box.closest("[data-postid]").attr("data-postid") || 0,
				returnUrl: window.location.href.split("#")[0].split("?")[0]
			}
		}).done(function(response) {
			// Paid online (2026-10-15): on to Stripe's payment page; the time is held meanwhile.
			if (response && response.success === true && response.checkoutUrl) {
				form.find(".galaxieBookingStatus").text(tx("booking.toPayment", {}, "Taking you to the secure payment page..."));
				window.location.href = response.checkoutUrl;
				return;
			}
			if (response && response.success === true) {
				showConfirmation(state, response);
				return;
			}
			button.prop("disabled", false);
			var first = null;
			$.each((response && response.errors) || {}, function(name, text) {
				var target = form.find("[data-field='" + name + "']").first();
				target.find(".galaxieBookingError, .galaxieWebFormError").first().text(text).removeAttr("hidden");
				if (!first) { first = target; }
			});
			form.find(".galaxieBookingStatus").text((response && response.message) || tx("booking.checkDetails", {}, "Please check the highlighted details."));
			if (first) { first.find("input, textarea, select").first().focus(); }
			if (response && response.errors && response.errors.captchaText) {
				form.find("input[name=captchaText]").val("");
				loadCaptcha(form);
			}
			// The time was just taken: show the free times again.
			if (response && response.taken === true) {
				state.fetched = {};
				state.slots = {};
				showCalendar(state);
			}
		}).fail(function() {
			button.prop("disabled", false);
			form.find(".galaxieBookingStatus").text(tx("booking.notSent", {}, "The booking could not be sent. Please try again in a moment."));
		});
	}

	// Step 5: the confirmation, with the details for the chosen way to meet.
	function showConfirmation(state, response) {
		var box = state.box.empty();
		var done = $('<div class="galaxieBookingConfirmation" role="status" tabindex="-1"></div>').appendTo(box);
		done.append($("<h3></h3>").text(response.status === "pending" ? tx("booking.requestIn", {}, "Thank you - your request is in") : tx("booking.booked", {}, "You're booked")));
		done.append($("<p></p>").html("<b>" + escapeHtml(state.type.name) + "</b><br/>" + escapeHtml(formatWhen(response.startUtc || state.slot.utc, state.zone)) + " (" + escapeHtml(state.zone.replace(/_/g, " ")) + ")"));
		if (response.status === "pending") {
			done.append($("<p></p>").text(tx("booking.held", {}, "This time is held for you. You'll hear back once it's confirmed.")));
		}
		done.append($("<p></p>").text(response.locationLabel));
		done.append(response.detailsHtml || "");
		done.focus();
	}

	// The visitor's own booking, from the "Cancel or change this booking" link in their emails (?manageBooking=<token>), in a
	// window over whatever page the link opens. The token is their key; the server checks everything.
	function manage(token, options) {
		proxyUrl = ((options && options.baseUrl) || "") + "/api";
		addStyles();
		var box = $('<div class="galaxieBookingManage"></div>').appendTo("body");
		var dialog = box.kendoWindow({ title: tx("booking.yourBooking", {}, "Your booking"), modal: true, width: Math.min(640, $(window).width() - 30), visible: false, close: function() { this.destroy(); } }).data("kendoWindow");
		$.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=getManagedBooking", data: { token: token }, dataType: "json", cache: false })
			.done(function(booking) {
				if (!booking || booking.success !== true) {
					box.html("<p>" + txh("booking.notFound", {}, "We couldn't find this booking. The link may be incomplete - please use the link in your most recent email.") + "</p>");
				} else {
					showManaged(box, token, booking);
				}
				dialog.center().open();
			});
	}

	function showManaged(box, token, booking) {
		var zone = booking.visitorTimeZone || browserTimeZone();
		var statusText = { pending: tx("booking.statusPending", {}, "Waiting for approval"), confirmed: tx("booking.statusConfirmed", {}, "Confirmed"), cancelled: tx("booking.statusCancelled", {}, "Cancelled"), completed: tx("booking.statusCompleted", {}, "Completed"), noShow: tx("booking.statusMissed", {}, "Missed") };
		box.empty();
		box.append($("<h3></h3>").text(booking.typeName));
		box.append($("<p></p>").html("<b>" + escapeHtml(formatWhen(booking.startUtc, zone)) + "</b> (" + escapeHtml(zone.replace(/_/g, " ")) + ")<br/>" + escapeHtml(booking.locationLabel) + "<br/>" + escapeHtml(statusText[booking.status] || booking.status)));
		box.append(booking.detailsHtml || "");
		var actions = $('<div class="galaxieBookingStep"></div>').appendTo(box);
		var status = $('<div class="galaxieBookingStatus" role="status" aria-live="polite"></div>').appendTo(box);
		if (!booking.canChange) {
			actions.text(booking.status === "cancelled" ? tx("booking.isCancelled", {}, "This booking is cancelled.") : tx("booking.cantChange", {}, "This booking can't be changed any more."));
			return;
		}
		$('<button type="button" class="k-button k-primary"></button>').text(tx("booking.changeTime", {}, "Change the time")).appendTo(actions).on("click", function() {
			actions.hide();
			var state = {
				box: box, whenBox: $('<div class="galaxieBookingWhen"></div>').appendTo(box), zone: zone, blogZone: booking.blogTimeZone,
				type: { alias: booking.alias, isGroup: false }, location: { locationOptionId: booking.locationOptionId },
				slots: {}, fetched: {}, slot: null,
				fetchSlots: function(fromDate, toDate) {
					return $.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=getManagedBookingSlots", data: { token: token, fromDate: fromDate, toDate: toDate }, dataType: "json", cache: false });
				},
				onPick: function(slot) {
					var confirmBox = state.whenBox.find(".galaxieBookingDetails").empty();
					confirmBox.append($("<p></p>").html(txh("booking.moveTo", { when: "{when}" }, "Move to {when}?").replace("{when}", function() { return "<b>" + escapeHtml(formatWhen(slot.utc, state.zone)) + "</b>"; })));
					$('<button type="button" class="k-button k-primary"></button>').text(tx("booking.yesMove", {}, "Yes, move my booking")).appendTo(confirmBox).on("click", function() {
						var button = $(this).prop("disabled", true);
						$.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=rescheduleManagedBooking", data: { token: token, startLocal: slot.local }, dataType: "json", cache: false })
							.done(function(response) {
								if (response && response.success) {
									booking.startUtc = response.startUtc;
									showManaged(box, token, booking);
									box.find(".galaxieBookingStatus").text(tx("booking.moved", {}, "Your booking was moved. We've emailed you the new time."));
								} else {
									button.prop("disabled", false);
									confirmBox.append($("<p></p>").text((response && response.message) || tx("booking.notMoved", {}, "The booking could not be moved.")));
								}
							});
					});
				}
			};
			showCalendar(state);
		});
		actions.append(" ");
		$('<button type="button" class="k-button"></button>').text(tx("booking.cancelThis", {}, "Cancel this booking")).appendTo(actions).on("click", function() {
			var button = $(this);
			if (!button.data("asked")) {
				button.data("asked", true).text(tx("booking.yesCancel", {}, "Yes, cancel it"));
				status.text(tx("booking.clickAgain", {}, "Click again to cancel your booking.") + (booking.refundNote ? " " + booking.refundNote : ""));
				return;
			}
			button.prop("disabled", true);
			$.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=cancelManagedBooking", data: { token: token }, dataType: "json", cache: false })
				.done(function(response) {
					if (response && response.success) {
						booking.status = "cancelled";
						booking.canChange = false;
						booking.detailsHtml = "";
						showManaged(box, token, booking);
						box.find(".galaxieBookingStatus").text(tx("booking.cancelledNow", {}, "Your booking is cancelled.") + " " + (response.message ? response.message + " " : "") + tx("booking.emailedNote", {}, "We've emailed you a note."));
					} else {
						button.prop("disabled", false);
						status.text((response && response.message) || tx("booking.notCancelled", {}, "The booking could not be cancelled."));
					}
				});
		});
	}

	// Back from Stripe's payment page (2026-10-15). ?bookingCheckout=<session> after paying: the payment webhook confirms the
	// booking, usually within seconds, so this waits a little for it. ?bookingCancelled=<token> when they went back without
	// paying: the held time is released at once.
	function checkoutReturn(params, options) {
		proxyUrl = ((options && options.baseUrl) || "") + "/api";
		addStyles();
		if (window.history && window.history.replaceState) {
			window.history.replaceState(null, "", window.location.pathname + window.location.hash);
		}
		var box = $('<div class="galaxieBookingManage" role="status" aria-live="polite"></div>').appendTo("body");
		var dialog = box.kendoWindow({ title: tx("booking.yourBooking", {}, "Your booking"), modal: true, width: Math.min(560, $(window).width() - 30), visible: false, close: function() { this.destroy(); } }).data("kendoWindow");
		if (params.cancelled) {
			$.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=cancelBookingCheckout", data: { token: params.cancelled }, dataType: "json", cache: false })
				.always(function() {
					box.html("<h3>" + txh("booking.paymentCancelled", {}, "Payment cancelled") + "</h3><p>" + txh("booking.notBooked", {}, "The time wasn't booked, so it's free again. You're welcome to choose a time whenever you're ready.") + "</p>");
					dialog.center().open();
				});
			return;
		}
		box.html("<p>" + txh("booking.checkingPayment", {}, "Checking your payment...") + "</p>");
		dialog.center().open();
		var tries = 0;
		(function check() {
			tries++;
			$.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=getBookingCheckoutResult", data: { sessionId: params.session }, dataType: "json", cache: false })
				.done(function(result) {
					if (result && result.success && result.paid) {
						var zone = browserTimeZone();
						box.empty();
						if (result.purpose === "balance") {
							box.append($("<h3></h3>").text(tx("booking.paidInFull", {}, "Thank you - you're paid in full")));
							box.append($("<p></p>").html("<b>" + escapeHtml(result.typeName) + "</b><br/>" + escapeHtml(formatWhen(result.startUtc, zone)) + " (" + escapeHtml(zone.replace(/_/g, " ")) + ")"));
							box.append($("<p></p>").text(tx("booking.receiptComing", {}, "A receipt is on its way by email.")));
							dialog.center();
							return;
						}
						box.append($("<h3></h3>").text(result.status === "pending" ? tx("booking.requestIn", {}, "Thank you - your request is in") : tx("booking.booked", {}, "You're booked")));
						box.append($("<p></p>").html("<b>" + escapeHtml(result.typeName) + "</b><br/>" + escapeHtml(formatWhen(result.startUtc, zone)) + " (" + escapeHtml(zone.replace(/_/g, " ")) + ")"));
						if (result.status === "pending") {
							box.append($("<p></p>").text(tx("booking.paidHeld", {}, "Your payment went through and the time is held for you. You'll hear back once it's confirmed.")));
						}
						box.append($("<p></p>").text(result.locationLabel));
						box.append(result.detailsHtml || "");
						box.append($("<p></p>").text(tx("booking.confirmationComing", {}, "A confirmation email is on its way.")));
						dialog.center();
					} else if (tries < 10) {
						setTimeout(check, 2000);
					} else {
						box.html("<h3>" + txh("booking.thanks", {}, "Thank you") + "</h3><p>" + txh("booking.beingConfirmed", {}, "Your payment is being confirmed. Your confirmation email is on its way; if it hasn't arrived in a few minutes, please check your spam folder.") + "</p>");
						dialog.center();
					}
				})
				.fail(function() {
					box.html("<h3>" + txh("booking.thanks", {}, "Thank you") + "</h3><p>" + txh("booking.confirmationOnWay", {}, "Your confirmation email is on its way.") + "</p>");
				});
		})();
	}

	// The "Pay the rest online" link in a client's email (?payBalance=<token>, 2026-10-15): straight on to Stripe's payment page.
	function payBalance(token, options) {
		proxyUrl = ((options && options.baseUrl) || "") + "/api";
		addStyles();
		if (window.history && window.history.replaceState) {
			window.history.replaceState(null, "", window.location.pathname + window.location.hash);
		}
		var box = $('<div class="galaxieBookingManage" role="status" aria-live="polite"><p>' + txh("booking.toPayment", {}, "Taking you to the secure payment page...") + '</p></div>').appendTo("body");
		var dialog = box.kendoWindow({ title: tx("booking.yourBooking", {}, "Your booking"), modal: true, width: Math.min(560, $(window).width() - 30), visible: false, close: function() { this.destroy(); } }).data("kendoWindow");
		dialog.center().open();
		$.ajax({ type: "post", url: proxyUrl + "/Bookings.cfc?method=startBalanceCheckout", data: { token: token }, dataType: "json", cache: false })
			.done(function(response) {
				if (response && response.success && response.checkoutUrl) {
					window.location.href = response.checkoutUrl;
					return;
				}
				box.html($("<p></p>").text((response && response.message) || tx("booking.paymentPageFailed", {}, "The payment page couldn't be opened. Please try again in a moment.")));
				dialog.center();
			})
			.fail(function() {
				box.html("<p>" + txh("booking.paymentPageFailed", {}, "The payment page couldn't be opened. Please try again in a moment.") + "</p>");
			});
	}

	return { init: init, manage: manage, checkoutReturn: checkoutReturn, payBalance: payBalance };

})(jQuery);
