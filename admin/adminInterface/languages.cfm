<!--- Languages (window 160, 5.35, multi-language step 4): the languages the blog offers its readers. Edit Server Settings.
The main language's pages keep their addresses; each other language's pages are under its code (/fr/...), with a switcher at the top of
the page and hreflang links for search engines. A language can be set up and kept hidden (Active off) while its posts are translated.
Saved by api/Settings.cfc saveLanguages into the BlogLanguage table (models/Translations.cfc). --->
<cfscript>
	lwTranslations = application.blog.getTranslations();
	lwLanguages = lwTranslations.getLanguages(false);
	lwLanguageService = application.blog.getLanguage();
	// The languages Galaxie has reader text for (lang/<code>/), with how much of it is translated.
	lwShipped = [];
	for (lwCode in lwLanguageService.getLanguages()) {
		arrayAppend(lwShipped, { code: lwCode, name: lwLanguageService.t("_language", {}, lwCode), coverage: lwLanguageService.getCoverage(lwCode), direction: lwLanguageService.getDirection(lwCode) });
	}
	lwRows = [];
	for (lwLanguage in lwLanguages) {
		arrayAppend(lwRows, { "code": lwLanguage.code, "name": lwLanguage.name, "locale": lwLanguage.locale eq lwLanguage.code ? "" : lwLanguage.locale, "direction": lwLanguage.direction, "isMain": lwLanguage.isMain, "active": lwLanguage.active });
	}
	lwShippedJson = [];
	for (lwOne in lwShipped) {
		arrayAppend(lwShippedJson, { "code": lwOne.code, "name": lwOne.name, "coverage": lwOne.coverage, "direction": lwOne.direction });
	}
</cfscript>
<style>
	#languagesTable { width: 100%; border-collapse: collapse; }
	#languagesTable th { text-align: left; padding: 6px; font-weight: normal; opacity: .8; }
	#languagesTable td { padding: 4px 6px; vertical-align: middle; }
	#languagesTable input.k-textbox { width: 100%; box-sizing: border-box; }
	#languagesTable .lwOdd td { background-image: linear-gradient(rgba(0,0,0,0.04), rgba(0,0,0,0.04)); }
	/* The text boxes and the Kendo dropdown on one line, with one height, whatever the Kendo theme gives each of them. The note about
	the reader text is in a row of its own below. */
	#languagesTable .lwRow td { padding-top: 8px; }
	#languagesTable .lwRow input.k-textbox { height: 34px; margin: 0; }
	#languagesTable .lwRow .k-dropdown { width: 100%; height: 34px; vertical-align: middle; }
	#languagesTable .lwRow .k-dropdown-wrap { height: 34px; box-sizing: border-box; display: flex; align-items: center; }
	#languagesTable .lwRow .k-dropdown-wrap .k-input { height: auto; min-height: 0; line-height: 1.4; padding-top: 0; padding-bottom: 0; flex: 1 1 auto; }
	#languagesTable .lwRow .k-dropdown-wrap .k-select { height: 100%; min-height: 0; line-height: 32px; padding-top: 0; padding-bottom: 0; }
	#languagesTable .lwNote td { padding: 0 6px 8px 6px; }
	#languagesTable .lwNote .k-form-hint { display: block; margin: 0; }
	#languagesTable .lwLabel { display: none; }
	.languagesSearch { position: relative; flex: 0 1 460px; min-width: 0; }
	.languagesSearch .k-autocomplete { width: 100%; }
	.languagesSearch input { width: 100%; box-sizing: border-box; padding-left: 34px !important; }
	.languagesSearch svg { position: absolute; left: 11px; top: 50%; transform: translateY(-50%); opacity: .75; pointer-events: none; z-index: 2; }
	.languagesBar { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin: 1em 0; }
	/* A narrow window or a phone: each language is a small block, with its labels, instead of a line of the table. */
	#languagesWindowBody { container-type: inline-size; }
	@container (max-width: 760px) {
		#languagesTable, #languagesTable tbody { display: block; }
		#languagesTable thead { display: none; }
		#languagesTable .lwRow { display: grid; grid-template-columns: 1fr 1fr; }
		#languagesTable .lwRow td { display: block; min-width: 0; }
		#languagesTable .lwRow .lwTools { grid-column: 1 / -1; }
		#languagesTable .lwLabel { display: block; opacity: .8; margin-bottom: 2px; }
		#languagesTable .lwCheck .lwLabel { display: inline; margin-right: 6px; }
		#languagesTable .lwNote, #languagesTable .lwNote td { display: block; }
	}
	.languagesHint { display: block; margin: 4px 0 10px 0; }
</style>
<div id="languagesWindowBody">
<div class="k-alt" style="padding: 12px 16px;">
	<!--- The one search of this window: the phrases of the language picked under Wording. Its script is in wording.cfm. --->
	<div class="languagesBar" style="margin-top: 0;">
		<label for="wordingSearch">Find a phrase:</label>
		<!--- The magnifying glass inside the box, as in the search on the administration's home page. --->
		<span class="languagesSearch"><svg aria-hidden="true" focusable="false" viewBox="0 0 24 24" width="18" height="18"><circle cx="10.5" cy="10.5" r="6.5" fill="none" stroke="currentColor" stroke-width="2.2"/><line x1="15.5" y1="15.5" x2="21" y2="21" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/></svg><input id="wordingSearch" type="text"></span>
	</div>
	<span class="k-form-hint languagesHint">Pick a phrase to go to it under Wording, or press Enter to list every phrase that has what you typed in it.</span>
	<p>The languages your readers can choose. Pages in your main language keep their addresses; the others are under their code, such as <code>/fr/</code>, with a language switcher at the top of each page. In Edit Post, each post then shows its translations, and a button to start one.</p>
	<table id="languagesTable">
		<thead>
			<tr><th style="width: 12%;">Code</th><th style="width: 23%;">Name</th><th style="width: 13%;">Dates like</th><th style="width: 17%;">Writing</th><th style="width: 7%;">Main</th><th style="width: 7%;">Shown</th><th style="width: 21%;"></th></tr>
		</thead>
		<tbody id="languagesRows"></tbody>
	</table>
	<div class="languagesBar">
		<label for="languagesAdd">Add a language:</label>
		<input id="languagesAdd" style="width: 300px; max-width: 100%;">
		<button type="button" id="languagesAddButton" class="k-button">Add</button>
	</div>
	<span class="k-form-hint languagesHint">Codes are BCP 47 tags: fr, de, es, pt-BR. "Dates like" is the Java locale for dates and numbers, such as fr_FR; left empty, the code decides. A language without reader text in Galaxie shows menus and buttons in English until a translator adds it (lang folder); you can also write your own below, under Wording. Changing the main language changes your addresses, so do it only on a new blog.</span>
	<p>
		<button type="button" id="languagesSave" class="k-button k-primary">Save</button>
		<span id="languagesStatus" class="k-form-hint" style="display: inline; margin-left: 8px;"></span>
	</p>
</div>
<script>
$(function () {
	var rows = <cfoutput>#serializeJson(lwRows)#</cfoutput>;
	var shipped = <cfoutput>#serializeJson(lwShippedJson)#</cfoutput>;
	var body = $("#languagesRows"), status = $("#languagesStatus");
	function esc(text) { return $("<div>").text(text == null ? "" : String(text)).html().replace(/"/g, "&quot;"); }
	var directions = [{ text: "Left to right", value: "ltr" }, { text: "Right to left", value: "rtl" }];
	var addList = $("#languagesAdd").kendoDropDownList({ dataSource: [], dataTextField: "text", dataValueField: "value" }).data("kendoDropDownList");
	function coverageOf(code) {
		for (var i = 0; i < shipped.length; i++) {
			if (shipped[i].code.toLowerCase() === String(code).toLowerCase() || shipped[i].code.toLowerCase() === String(code).toLowerCase().split("-")[0]) { return shipped[i].coverage; }
		}
		return -1;
	}
	function draw() {
		var html = "";
		// The dropdowns of the rows that are about to go, with their popups.
		body.find("input.lwDirection").each(function () { var list = $(this).data("kendoDropDownList"); if (list) { list.destroy(); } });
		$.each(rows, function (i, row) {
			var coverage = coverageOf(row.code);
			html += '<tr class="lwRow' + (i % 2 ? '' : ' lwOdd') + '" data-index="' + i + '">'
				+ '<td><span class="lwLabel">Code</span><input class="k-textbox lwCode" value="' + esc(row.code) + '" maxlength="20" aria-label="Code"></td>'
				+ '<td><span class="lwLabel">Name</span><input class="k-textbox lwName" value="' + esc(row.name) + '" maxlength="60" aria-label="Name"></td>'
				+ '<td><span class="lwLabel">Dates like</span><input class="k-textbox lwLocale" value="' + esc(row.locale) + '" maxlength="20" placeholder="' + esc(String(row.code).replace("-", "_")) + '" aria-label="Locale"></td>'
				+ '<td><span class="lwLabel">Writing</span><input class="lwDirection" value="' + (row.direction === "rtl" ? "rtl" : "ltr") + '" aria-label="Writing direction"></td>'
				+ '<td class="lwCheck"><span class="lwLabel">Main</span><input type="radio" name="lwMain" class="lwMain" aria-label="Main language"' + (row.isMain ? " checked" : "") + '></td>'
				+ '<td class="lwCheck"><span class="lwLabel">Shown</span><input type="checkbox" class="lwActive" aria-label="Shown to readers"' + (row.active || row.isMain ? " checked" : "") + (row.isMain ? " disabled" : "") + '></td>'
				+ '<td class="lwTools" style="white-space: nowrap;"><button type="button" class="k-button lwUp" title="Move up"' + (i === 0 ? " disabled" : "") + '>&uarr;</button> <button type="button" class="k-button lwDown" title="Move down"' + (i === rows.length - 1 ? " disabled" : "") + '>&darr;</button> <button type="button" class="k-button lwRemove"' + (row.isMain ? " disabled" : "") + '>Remove</button></td>'
				+ '</tr><tr class="lwNote' + (i % 2 ? '' : ' lwOdd') + '"><td colspan="7"><span class="k-form-hint">' + (coverage < 0 ? "No reader text yet: English is shown" : coverage + "% of the reader text") + '</span></td></tr>';
		});
		body.html(html);
		body.find("input.lwDirection").kendoDropDownList({ dataSource: directions, dataTextField: "text", dataValueField: "value" });
		var options = [{ text: "Pick a language...", value: "" }];
		$.each(shipped, function (i, one) {
			var taken = false;
			$.each(rows, function (j, row) { if (String(row.code).toLowerCase() === one.code.toLowerCase()) { taken = true; } });
			if (!taken) { options.push({ text: one.name + " (" + one.code + ", " + one.coverage + "%)", value: one.code }); }
		});
		options.push({ text: "Another language (type its code)...", value: "other" });
		addList.dataSource.data(options);
		addList.value("");
	}
	function read() {
		body.find("tr.lwRow").each(function () {
			var tr = $(this), row = rows[tr.data("index")];
			row.code = $.trim(tr.find(".lwCode").val());
			row.name = $.trim(tr.find(".lwName").val());
			row.locale = $.trim(tr.find(".lwLocale").val());
			row.direction = tr.find("input.lwDirection").data("kendoDropDownList").value();
			row.isMain = tr.find(".lwMain").prop("checked");
			row.active = row.isMain || tr.find(".lwActive").prop("checked");
		});
	}
	body.on("click", ".lwUp, .lwDown, .lwRemove", function () {
		read();
		var i = $(this).closest("tr").data("index"), moved;
		if ($(this).hasClass("lwRemove")) { rows.splice(i, 1); }
		else if ($(this).hasClass("lwUp") && i > 0) { moved = rows.splice(i, 1)[0]; rows.splice(i - 1, 0, moved); }
		else if ($(this).hasClass("lwDown") && i < rows.length - 1) { moved = rows.splice(i, 1)[0]; rows.splice(i + 1, 0, moved); }
		draw();
	});
	body.on("change", ".lwMain", function () { read(); draw(); });
	$("#languagesAddButton").on("click", function () {
		var code = addList.value(), name = "", direction = "ltr";
		read();
		if (!code) { return; }
		if (code === "other") { code = ""; }
		$.each(shipped, function (i, one) { if (one.code === code) { name = one.name; direction = one.direction; } });
		rows.push({ code: code, name: name, locale: "", direction: direction, isMain: rows.length === 0, active: true });
		draw();
		body.find("tr.lwRow:last .lwCode").focus();
	});
	$("#languagesSave").on("click", function () {
		read();
		status.text("Saving...");
		jQuery.ajax({
			type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc?method=saveLanguages", dataType: "json",
			data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", languages: JSON.stringify(rows) },
			success: function (response) {
				if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
				if (!response || !response.success) { status.text((response && response.errorMessage) || "The languages could not be saved."); return; }
				rows = $.map(response.languages || response.LANGUAGES || [], function (one) {
					return { code: one.code || one.CODE, name: one.name || one.NAME, locale: (one.locale || one.LOCALE) === (one.code || one.CODE) ? "" : (one.locale || one.LOCALE), direction: one.direction || one.DIRECTION, isMain: !!(one.isMain || one.ISMAIN), active: !!(one.active || one.ACTIVE) };
				});
				draw();
				status.text("Saved.");
			},
			error: function () { status.text("The languages could not be saved. Check your connection and try again."); }
		});
	});
	draw();
});
</script>
<hr noshade>
<cfinclude template="wording.cfm">
</div>
