<!--- Wording (5.35), at the foot of the Languages window (languages.cfm): the owner's own words for every phrase readers see on the
pages and in emails, in any of the blog's languages, English included. Kept in the BlogText table (models/Wording.cfc), so an update,
which replaces the lang/ files, never changes them. Loaded and saved through api/Settings.cfc getWording and saveWording.
What the owner types is plain text: < and > are refused, and each phrase must keep its {names}. Uses lwLanguages from languages.cfm. --->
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
	#wordingTable tbody tr:nth-child(odd) td { background-image: linear-gradient(rgba(0,0,0,0.04), rgba(0,0,0,0.04)); }
	#wordingTable input.k-textbox { width: 100%; box-sizing: border-box; }
	#wordingTable .wdKey { display: block; font-size: 12px; opacity: .65; margin-top: 2px; word-break: break-all; }
	#wordingTable .wdForm { display: flex; gap: 6px; align-items: center; margin-bottom: 4px; }
	#wordingTable .wdForm label { flex: 0 0 4.5em; font-size: 12px; opacity: .75; }
	#wordingTable .wdForm input { flex: 1 1 auto; }
	#wordingTable .wdChanged { border-left: 3px solid #3f7fbf; }
	#wordingTable .wdError { color: #b3261e; font-size: 13px; display: block; margin: 0 0 6px 0; }
	.wdBar { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }
</style>
<div style="padding: 0 16px 16px 16px;">
	<h3 style="margin: 18px 0 4px 0; font-weight: normal;">Wording</h3>
	<p style="margin-top: 0;">Change any phrase your readers see, on the pages and in the emails they get, in any of your languages. Your wording is kept with your blog, so updates don't change it. Leave a box empty, or press Original, to use Galaxie's wording again.</p>
	<div class="wdBar">
		<label for="wordingLanguage">Language:</label>
		<select id="wordingLanguage" class="k-textbox" style="min-width: 160px;"></select>
		<label for="wordingShow">Show:</label>
		<select id="wordingShow" class="k-textbox">
			<option value="">Every phrase</option>
			<option value="public">On the pages</option>
			<option value="email">In emails</option>
			<option value="changed">Changed by you</option>
		</select>
		<input id="wordingSearch" class="k-textbox" type="search" placeholder="Find a phrase" aria-label="Find a phrase" style="min-width: 200px;">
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
	var token = "<cfoutput>#csrfToken#</cfoutput>";
	var formLabels = { text: "", zero: "None", one: "One", two: "Two", few: "A few", many: "Many", other: "Others" };
	var rows = [], errors = {}, body = $("#wordingRows"), status = $("#wordingStatus"), language = "";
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
	var options = "";
	$.each(choices, function (i, one) { options += '<option value="' + esc(one.code) + '">' + esc(one.name) + ' (' + esc(one.code) + ')</option>'; });
	$("#wordingLanguage").html(options);
	function isChanged(row) { var changed = false; $.each(row.forms, function (i, f) { if (f.custom) { changed = true; } }); return changed; }
	function draw() {
		var show = $("#wordingShow").val(), find = $.trim($("#wordingSearch").val()).toLowerCase(), html = "", shown = 0;
		$.each(rows, function (i, row) {
			if (show === "changed" ? !isChanged(row) : (show && row.file !== show)) { return; }
			if (find) {
				var text = row.key.toLowerCase();
				$.each(row.forms, function (j, f) { text += " " + String(f.original).toLowerCase() + " " + String(f.custom).toLowerCase(); });
				if (text.indexOf(find) < 0) { return; }
			}
			shown++;
			var left = "", right = "";
			$.each(row.forms, function (j, f) {
				var id = "wd_" + i + "_" + j, error = errors[row.key + "|" + f.form];
				left += '<div>' + (formLabels[f.form] ? '<span style="opacity:.75; font-size: 12px;">' + esc(formLabels[f.form]) + ': </span>' : '') + esc(f.original) + (f.english ? ' <span class="k-form-hint" style="display:inline;">(English: no translation yet)</span>' : '') + '</div>';
				right += '<div class="wdForm">' + (formLabels[f.form] ? '<label for="' + id + '">' + esc(formLabels[f.form]) + '</label>' : '')
					+ '<input class="k-textbox wdInput' + ((f.draft != null ? f.draft : f.custom) ? ' wdChanged' : '') + '" id="' + id + '" data-row="' + i + '" data-form="' + j + '" value="' + esc(f.draft != null ? f.draft : f.custom) + '" placeholder="' + esc(f.original) + '" maxlength="1990"' + (formLabels[f.form] ? '' : ' aria-label="Your wording for ' + esc(row.key) + '"') + '></div>'
					+ (error ? '<span class="wdError">' + esc(error) + '</span>' : '');
			});
			html += '<tr><td>' + left + '<span class="wdKey">' + esc(row.key) + '</span></td><td>' + right + '</td><td><button type="button" class="k-button wdReset" data-row="' + i + '">Original</button></td></tr>';
		});
		body.html(html || '<tr><td colspan="3">No phrase matches.</td></tr>');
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
		language = $("#wordingLanguage").val();
		errors = {};
		body.html('<tr><td colspan="3">Loading...</td></tr>');
		jQuery.ajax({
			type: "post", url: apiUrl + "?method=getWording", dataType: "json", data: { csrfToken: token, language: language },
			success: function (response) {
				response = parse(response);
				if (!response || !pick(response, "success")) { body.html('<tr><td colspan="3">' + esc((response && pick(response, "errorMessage")) || "The wording could not be loaded.") + '</td></tr>'); return; }
				rows = normalize(pick(response, "rows"));
				draw();
			},
			error: function () { body.html('<tr><td colspan="3">The wording could not be loaded. Check your connection and try again.</td></tr>'); }
		});
	}
	// Typing keeps what was typed when the list is filtered or redrawn.
	body.on("input", ".wdInput", function () { var input = $(this); rows[input.data("row")].forms[input.data("form")].draft = $.trim(input.val()); });
	body.on("click", ".wdReset", function () {
		var row = rows[$(this).data("row")];
		$.each(row.forms, function (j, f) { f.draft = ""; });
		$(this).closest("tr").find(".wdInput").val("");
	});
	$("#wordingShow").on("change", function () { edits(); draw(); });
	$("#wordingSearch").on("input", function () { edits(); draw(); });
	$("#wordingLanguage").on("change", function () {
		if (edits().length && !window.confirm("You have wording that isn't saved. Switch language anyway?")) { $(this).val(language); return; }
		load();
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
				draw();
				status.text("Saved. Readers see the new wording now.");
			},
			error: function () { status.text("The wording could not be saved. Check your connection and try again."); }
		});
	});
	load();
});
</script>
