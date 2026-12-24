<!--- Wording (5.35), at the foot of the Languages window (languages.cfm): the owner's own words for every phrase readers see on the
pages and in emails, in any of the blog's languages, English included. Kept in the BlogText table (models/Wording.cfc), so an update,
which replaces the lang/ files, never changes them. Loaded and saved through api/Settings.cfc getWording and saveWording.
What the owner types is plain text: < and > are refused, and each phrase must keep its {names}. Uses lwLanguages from languages.cfm, where
the search box (#wordingSearch) is too, at the top of the window. --->
<cfscript>
	wdMain = application.blog.getMainLanguage();
	wdChoices = [];
	wdSeen = {};
	for (wdLanguage in lwLanguages) {
		wdCode = application.blog.getWording().storeCode(wdLanguage.code);
		if (not structKeyExists(wdSeen, wdCode)) {
			wdSeen[wdCode] = true;
			arrayAppend(wdChoices, { "code": wdCode, "name": wdLanguage.name });
		}
	}
	// A blog with no language rows yet still has its main language.
	wdMainCode = application.blog.getWording().storeCode(wdMain);
	if (not structKeyExists(wdSeen, wdMainCode)) {
		arrayPrepend(wdChoices, { "code": wdMainCode, "name": lwLanguageService.t("_language", {}, wdMainCode) });
	}
</cfscript>
<style>
	#wordingTable { width: 100%; border-collapse: collapse; margin-top: 8px; }
	#wordingTable th { text-align: left; padding: 6px; font-weight: normal; opacity: .8; }
	#wordingTable td { padding: 6px; vertical-align: top; }
	#wordingTable tbody tr.wdOdd td { background-image: linear-gradient(rgba(0,0,0,0.04), rgba(0,0,0,0.04)); }
	#wordingTable input.k-textbox { width: 100%; box-sizing: border-box; }
	#wordingTable .wdKey { display: block; font-size: 12px; opacity: .65; margin-top: 2px; word-break: break-all; }
	#wordingTable .wdForm { display: flex; gap: 6px; align-items: center; margin-bottom: 4px; }
	#wordingTable .wdForm label { flex: 0 0 4.5em; font-size: 12px; opacity: .75; }
	#wordingTable .wdForm input { flex: 1 1 auto; }
	#wordingTable .wdChanged { border-left: 3px solid #3f7fbf; }
	#wordingTable .wdError { color: #b3261e; font-size: 13px; display: block; margin: 0 0 6px 0; }
	#wordingTable tr.wdFound td { animation: wdFound 2.4s ease-out; }
	@keyframes wdFound { 0%, 40% { background-color: rgba(255,193,7,.45); } 100% { background-color: rgba(255,193,7,0); } }
	#wordingTable .wdGroup td { padding: 3px 0; }
	#wordingTable .wdGroupBar { display: flex; align-items: center; gap: 12px; }
	#wordingTable .wdGroup h3 { margin: 0; font-size: 1em; flex: 1 1 auto; min-width: 0; }
	#wordingTable .wdSee { flex: 0 0 4em; }
	#wordingTable .wdGroupBar h3:last-child { margin-right: calc(4em + 12px); }
	#wordingTable .wdGroup .k-button { display: flex; align-items: center; width: 100%; box-sizing: border-box; padding: 7px 10px; text-align: left; justify-content: flex-start; }
	#wordingTable .wdGroup b { font-size: 1.1em; font-weight: 700; }
	#wordingTable .wdGroup .wdCount { margin-left: 8px; opacity: .75; font-weight: normal; }
	#wordingTable .wdGroup .wdArrow { flex: 0 0 1.3em; }
	/* A phone: each phrase above its box. */
	@container (max-width: 520px) {
		#wordingTable, #wordingTable tbody, #wordingTable tr, #wordingTable td { display: block; }
		#wordingTable thead { display: none; }
		#wordingTable .wdGroup .wdSee { flex-basis: auto; white-space: nowrap; }
		#wordingTable .wdGroupBar h3:last-child { margin-right: 0; }
	}
	#wordingTable .wdWhere { display: block; font-size: 13px; margin-top: 3px; }
	#wordingTable .wdWhere.wdNote { opacity: .75; font-style: italic; }
	.wdSuggestion { line-height: 1.35; padding: 3px 0; white-space: normal; }
	.wdSuggestion small { display: block; font-size: 12px; opacity: .65; word-break: break-all; }
	.wdBar { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }
</style>
<div style="padding: 0 16px 16px 16px;">
	<h2 style="margin: 12px 0 4px 0; font-weight: bold;">Wording</h2>
	<p style="margin-top: 0;">Change any phrase your readers see, on the pages and in the emails they get, in any of your languages. The phrases are grouped by where readers see them. Your wording is kept with your blog, so updates don't change it. Leave a box empty, or press Original, to use Galaxie's wording again.</p>
	<div class="wdBar">
		<label for="wordingLanguage">Language:</label>
		<input id="wordingLanguage" style="width: 200px;">
		<label for="wordingShow">Show:</label>
		<input id="wordingShow" style="width: 220px;">
		<span id="wordingFound" role="status" hidden><span></span> <button type="button" class="k-button" id="wordingFoundClear">Show every phrase</button></span>
	</div>
	<span class="k-form-hint" style="display: block; margin: 6px 0 0 0;">Plain text only. Keep the names in braces, such as {name}: they're filled in when the phrase is shown.</span>
	<table id="wordingTable">
		<thead><tr><th style="width: 42%;">Galaxie's wording</th><th>Your wording</th><th style="width: 90px;"></th></tr></thead>
		<tbody id="wordingRows"><tr><td colspan="3">Loading...</td></tr></tbody>
	</table>
	<p>
		<button type="button" id="wordingSave" class="k-button k-primary">Save wording</button>
		<span id="wordingStatus" class="k-form-hint" style="display: inline; margin-left: 8px;"></span>
	</p>
</div>
<script>
$(function () {
	var choices = <cfoutput>#serializeJson(wdChoices)#</cfoutput>;
	var apiUrl = "<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc";
	var previewUrl = "<cfoutput>#application.baseUrl#</cfoutput>/admin/emailPreview.cfm";
	var token = "<cfoutput>#csrfToken#</cfoutput>";
	var formLabels = { text: "", zero: "None", one: "One", two: "Two", few: "A few", many: "Many", other: "Others" };
	var rows = [], errors = {}, body = $("#wordingRows"), status = $("#wordingStatus"), language = "";
	// Where readers see a phrase, by the first part of its key. A part that isn't here gets a group with its own name, so a new key always shows.
	var groupNames = {
		account: "My account", author: "People", person: "People", booking: "Bookings", location: "Bookings", calendar: "Dates and times", format: "Dates and times",
		cards: "Side bar and cards", pods: "Side bar and cards", comments: "Comments", commentForm: "Comments", editComment: "Comments", editor: "Comments",
		contact: "Contact and comment forms", form: "Contact and comment forms", documents: "Documents", download: "Download window", email: "Emails",
		events: "Events", rsvp: "Events", footer: "Footer", forms: "Web forms", header: "Menus", menu: "Menus", nav: "Menus", language: "Menus",
		js: "Messages", list: "Messages", visitor: "Messages", window: "Messages", member: "Sign-in", signin: "Sign-in", members: "Members only",
		notFound: "Page not found", code: "Posts and pages", home: "Posts and pages", media: "Posts and pages", pager: "Posts and pages", player: "Posts and pages",
		post: "Posts and pages", search: "Search", share: "Sharing", shop: "Shop", subscribe: "Subscribe"
	};
	// Where a group's See it link goes: a place that getWording gave an address for (models/Wording.cfc getPlaces). None for emails and messages.
	var groupPlaces = {
		"My account": "account", "People": "post", "Bookings": "bookings", "Dates and times": "post", "Side bar and cards": "home", "Comments": "comments",
		"Contact and comment forms": "contact", "Documents": "documents", "Download window": "home", "Events": "events", "Footer": "home", "Web forms": "forms", "Menus": "home",
		"Sign-in": "signin", "Page not found": "notFound", "Posts and pages": "post", "Search": "search", "Sharing": "share", "Shop": "shop", "Subscribe": "subscribe"
	};
	var places = {}, notes = {};
	// The few phrases whose own place isn't their group's.
	var keyPlaces = { "nav.home": "post", "nav.blog": "post", "post.continueReading": "home", "subscribe.podText": "home", "subscribe.feedsTitle": "home", "subscribe.everyPost": "home", "cards.relatedPages": "post", "cards.relatedPosts": "post" };
	function placeOf(name) { return Object.prototype.hasOwnProperty.call(groupPlaces, name) && pick(places, groupPlaces[name]) || ""; }
	// Under a phrase (step 2): See it opens the page with that phrase highlighted (?showText=, Application.cfc showTextRequest, only for
	// someone signed in who can open this window); a phrase that only shows at times has a note instead (lang/notes.json); an email's
	// phrase opens the email with sample values (admin/emailPreview.cfm, which never sends anything).
	function whereHtml(row) {
		var name = groupOf(row), address, note = Object.prototype.hasOwnProperty.call(notes, row.key) ? notes[row.key] : "", parts;
		if (row.file === "email") {
			return '<a class="wdWhere" target="_blank" rel="noopener" href="' + esc(previewUrl + "?key=" + encodeURIComponent(row.key) + "&lang=" + encodeURIComponent(language)) + '" aria-label="' + esc("Preview the email with \u201c" + textOf(row) + "\u201d (opens a new tab)") + '">Preview the email</a>';
		}
		if (note) { return '<span class="wdWhere wdNote">' + esc(note) + '</span>'; }
		address = Object.prototype.hasOwnProperty.call(keyPlaces, row.key) ? pick(places, keyPlaces[row.key]) || "" : placeOf(name);
		if (!address) { return ""; }
		parts = address.split("#");
		address = parts.shift();
		address += (address.indexOf("?") < 0 ? "?" : "&") + "showText=" + encodeURIComponent(row.key) + (parts.length ? "#" + parts.join("#") : "");
		return '<a class="wdWhere" target="_blank" rel="noopener" href="' + esc(address) + '" aria-label="' + esc("See \u201c" + textOf(row) + "\u201d on the page (opens a new tab)") + '">See it on the page</a>';
	}
	function groupOf(row) {
		var part = row.key.split(".")[0], words;
		if (row.file === "email") { return "Emails"; }
		if (Object.prototype.hasOwnProperty.call(groupNames, part)) { return groupNames[part]; }
		words = part.replace(/([a-z0-9])([A-Z])/g, "$1 $2").replace(/[_-]+/g, " ");
		return words.charAt(0).toUpperCase() + words.slice(1);
	}
	function textOf(row) { return row.forms.length ? String(row.forms[0].custom || row.forms[0].original) : row.key; }
	function compare(a, b) { return a.localeCompare(b, undefined, { sensitivity: "base", numeric: true }); }
	var open = {};
	function esc(text) { return $("<div>").text(text == null ? "" : String(text)).html().replace(/"/g, "&quot;"); }
	function pick(one, name) { return one[name] != null ? one[name] : one[name.toUpperCase()]; }
	function parse(response) { if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) { response = null; } } return response; }
	function normalize(list) {
		return $.map(list || [], function (row) {
			return { key: pick(row, "key"), file: pick(row, "file"), forms: $.map(pick(row, "forms") || [], function (f) {
				return { form: pick(f, "form"), original: pick(f, "original"), custom: pick(f, "custom") || "", english: !!pick(f, "english") };
			}) };
		});
	}
	var languageList = $("#wordingLanguage").kendoDropDownList({
		dataSource: $.map(choices, function (one) { return { text: one.name + " (" + one.code + ")", value: one.code }; }), dataTextField: "text", dataValueField: "value",
		change: function () {
			if (edits().length && !window.confirm("You have wording that isn't saved. Switch language anyway?")) { this.value(language); return; }
			load();
		}
	}).data("kendoDropDownList");
	var showList = $("#wordingShow").kendoDropDownList({
		dataSource: [{ text: "Every phrase", value: "" }, { text: "On the pages", value: "public" }, { text: "In emails", value: "email" }, { text: "Changed by you", value: "changed" }], dataTextField: "text", dataValueField: "value",
		change: function () { edits(); open = {}; draw(this.value() === "changed"); }
	}).data("kendoDropDownList");
	// The search at the top of the window: it suggests phrases by Galaxie's wording, the owner's and the key. Picking one goes to its box;
	// Enter without picking one lists every phrase with the words in it (listed), until the search is cleared.
	var listed = "";
	var search = $("#wordingSearch").kendoAutoComplete({
		dataSource: [], dataTextField: "text", filter: "contains", minLength: 2, highlightFirst: false, height: 340,
		placeholder: "Type a word or two of the phrase",
		noDataTemplate: "No phrase matches.",
		template: function (item) { return '<div class="wdSuggestion">' + kendo.htmlEncode(item.text) + '<small>' + kendo.htmlEncode(item.group) + ' &middot; <span class="wdSuggestionKey">' + kendo.htmlEncode(item.key) + '</span></small></div>'; },
		filtering: function (e) {
			var words = e.filter ? $.trim(e.filter.value) : "";
			e.preventDefault();
			this.dataSource.filter(words ? { logic: "or", filters: $.map(["text", "original", "key"], function (name) { return { field: name, operator: "contains", value: words, ignoreCase: true }; }) } : {});
		},
		select: function (e) { var item = e.dataItem; if (item) { setTimeout(function () { goTo(item.row, item.form); }, 60); } },
		change: function () { if (!$.trim(this.value()) && listed) { list(""); } }
	}).data("kendoAutoComplete");
	// Before Kendo's own keys. Enter takes the suggestion the arrow keys are on; with none, the list is filtered. Escape closes the
	// suggestions only: without this it reaches the window, which closes with whatever wasn't saved.
	$("#wordingSearch")[0].addEventListener("keydown", function (e) {
		if (e.key === "Escape" && search.popup.visible()) { e.preventDefault(); e.stopImmediatePropagation(); search.close(); return; }
		if (e.key !== "Enter" || (search.popup.visible() && search.ul.find(".k-state-focused").length)) { return; }
		e.preventDefault();
		e.stopImmediatePropagation();
		search.close();
		list($.trim(this.value));
		$("#wordingFound")[0].scrollIntoView({ block: "center" });
	}, true);
	function suggest() {
		var items = [];
		$.each(rows, function (i, row) {
			$.each(row.forms, function (j, f) { items.push({ text: f.custom || String(f.original), original: String(f.original), key: row.key, group: groupOf(row), row: i, form: j }); });
		});
		search.dataSource.filter({});
		search.dataSource.data(items);
	}
	function list(words) { edits(); listed = words; open = {}; draw(!!words); }
	function goTo(i, j) {
		if (!rows[i]) { return; }
		edits();
		if (listed || showList.value() && (showList.value() === "changed" ? !isChanged(rows[i]) : rows[i].file !== showList.value())) { listed = ""; showList.value(""); }
		open[groupOf(rows[i])] = true;
		draw();
		var input = $("#wd_" + i + "_" + j), tr = input.closest("tr");
		if (!input.length) { return; }
		input[0].scrollIntoView({ block: "center" });
		input[0].focus({ preventScroll: true });
		body.find(".wdFound").removeClass("wdFound");
		tr.addClass("wdFound");
		setTimeout(function () { tr.removeClass("wdFound"); }, 2500);
	}
	$("#wordingFoundClear").on("click", function () { search.value(""); list(""); });
	function isChanged(row) { var changed = false; $.each(row.forms, function (i, f) { if (f.custom) { changed = true; } }); return changed; }
	// The groups in alphabetical order, each a heading with its number of phrases; an open one has its phrases below it, in the order
	// of their text. openAll opens every group that has something to show: after a search, and for Changed by you.
	function draw(openAll) {
		var show = showList.value(), find = listed.toLowerCase(), html = "", shown = 0, groups = {}, names;
		$.each(rows, function (i, row) {
			if (show === "changed" ? !isChanged(row) : (show && row.file !== show)) { return; }
			if (find) {
				var text = row.key.toLowerCase();
				$.each(row.forms, function (j, f) { text += " " + String(f.original).toLowerCase() + " " + String(f.custom).toLowerCase(); });
				if (text.indexOf(find) < 0) { return; }
			}
			shown++;
			var name = groupOf(row);
			(groups[name] = groups[name] || []).push(i);
		});
		names = Object.keys(groups).sort(compare);
		$.each(names, function (n, name) {
			var changed = $.grep(groups[name], function (i) { return isChanged(rows[i]); }).length;
			$.each(groups[name], function (k, i) { $.each(rows[i].forms, function (j, f) { if (errors[rows[i].key + "|" + f.form]) { open[name] = true; } }); });
			if (openAll) { open[name] = true; }
			html += '<tr class="wdGroup"><td colspan="3"><div class="wdGroupBar"><h3><button type="button" class="k-button wdToggle" aria-expanded="' + !!open[name] + '" data-group="' + esc(name) + '"><span class="wdArrow" aria-hidden="true">' + (open[name] ? "&#9662;" : "&#9656;") + '</span><b>' + esc(name) + '</b><span class="wdCount">(' + groups[name].length + (changed ? ', ' + changed + ' changed' : '') + ')</span></button></h3>' + (placeOf(name) ? '<a class="wdSee" target="_blank" rel="noopener" href="' + esc(placeOf(name)) + '" aria-label="See it: ' + esc(name) + ' (opens in a new tab)" title="Opens the page in a new tab">See it</a>' : '') + '</div></td></tr>';
			if (!open[name]) { return; }
			groups[name].sort(function (a, b) { return compare(textOf(rows[a]), textOf(rows[b])) || compare(rows[a].key, rows[b].key); });
			$.each(groups[name], function (k, i) { html += rowHtml(i, k); });
		});
		body.html(html || '<tr><td colspan="3">No phrase matches.</td></tr>');
		$("#wordingFound").prop("hidden", !listed).children("span").text(shown + (shown === 1 ? " phrase" : " phrases") + " with \u201c" + listed + "\u201d.");
	}
	function rowHtml(i, position) {
			var row = rows[i], left = "", right = "";
			$.each(row.forms, function (j, f) {
				var id = "wd_" + i + "_" + j, error = errors[row.key + "|" + f.form];
				left += '<div>' + (formLabels[f.form] ? '<span style="opacity:.75; font-size: 12px;">' + esc(formLabels[f.form]) + ': </span>' : '') + esc(f.original) + (f.english ? ' <span class="k-form-hint" style="display:inline;">(English: no translation yet)</span>' : '') + '</div>';
				right += '<div class="wdForm">' + (formLabels[f.form] ? '<label for="' + id + '">' + esc(formLabels[f.form]) + '</label>' : '')
					+ '<input class="k-textbox wdInput' + ((f.draft != null ? f.draft : f.custom) ? ' wdChanged' : '') + '" id="' + id + '" data-row="' + i + '" data-form="' + j + '" value="' + esc(f.draft != null ? f.draft : f.custom) + '" placeholder="' + esc(f.original) + '" maxlength="1990"' + (formLabels[f.form] ? '' : ' aria-label="Your wording for ' + esc(row.key) + '"') + '></div>'
					+ (error ? '<span class="wdError">' + esc(error) + '</span>' : '');
			});
			return '<tr' + (position % 2 ? '' : ' class="wdOdd"') + '><td>' + left + '<span class="wdKey">' + esc(row.key) + '</span>' + whereHtml(row) + '</td><td>' + right + '</td><td><button type="button" class="k-button wdReset" data-row="' + i + '">Original</button></td></tr>';
	}
	function edits() {
		var list = [];
		body.find(".wdInput").each(function () {
			var input = $(this), row = rows[input.data("row")], f = row.forms[input.data("form")], value = $.trim(input.val());
			f.draft = value;
		});
		$.each(rows, function (i, row) {
			$.each(row.forms, function (j, f) {
				if (f.draft != null && f.draft !== f.custom) { list.push({ key: row.key, form: f.form, value: f.draft }); }
			});
		});
		return list;
	}
	function load() {
		var asked = language = languageList.value();
		errors = {};
		rows = [];
		places = {};
		suggest();
		body.html('<tr><td colspan="3">Loading...</td></tr>');
		jQuery.ajax({
			type: "post", url: apiUrl + "?method=getWording", dataType: "json", data: { csrfToken: token, language: language },
			success: function (response) {
				if (asked !== language) { return; } // Another language was picked meanwhile.
				response = parse(response);
				if (!response || !pick(response, "success")) { body.html('<tr><td colspan="3">' + esc((response && pick(response, "errorMessage")) || "The wording could not be loaded.") + '</td></tr>'); return; }
				rows = normalize(pick(response, "rows"));
				places = pick(response, "places") || {};
				notes = pick(response, "notes") || {};
				suggest();
				draw();
			},
			error: function () { body.html('<tr><td colspan="3">The wording could not be loaded. Check your connection and try again.</td></tr>'); }
		});
	}
	// Typing keeps what was typed when the list is filtered or redrawn.
	body.on("input", ".wdInput", function () { var input = $(this); rows[input.data("row")].forms[input.data("form")].draft = $.trim(input.val()); });
	body.on("click", ".wdToggle", function () {
		var name = String($(this).data("group"));
		edits();
		open[name] = !open[name];
		draw();
		body.find(".wdToggle").filter(function () { return $(this).data("group") === name; }).focus();
	});
	body.on("click", ".wdReset", function () {
		var row = rows[$(this).data("row")];
		$.each(row.forms, function (j, f) { f.draft = ""; });
		$(this).closest("tr").find(".wdInput").val("");
	});
	$("#wordingSave").on("click", function () {
		var list = edits();
		if (!list.length) { status.text("Nothing to save."); return; }
		status.text("Saving...");
		jQuery.ajax({
			type: "post", url: apiUrl + "?method=saveWording", dataType: "json", data: { csrfToken: token, language: language, changes: JSON.stringify(list) },
			success: function (response) {
				response = parse(response);
				errors = {};
				if (!response) { status.text("The wording could not be saved."); return; }
				$.each(pick(response, "errors") || [], function (i, e) { errors[pick(e, "key") + "|" + pick(e, "form")] = pick(e, "message"); });
				if (!pick(response, "success")) { status.text(pick(response, "errorMessage") || "The wording could not be saved."); draw(); return; }
				rows = normalize(pick(response, "rows"));
				suggest();
				draw();
				status.text("Saved. Readers see the new wording now.");
			},
			error: function () { status.text("The wording could not be saved. Check your connection and try again."); }
		});
	});
	load();
});
</script>
