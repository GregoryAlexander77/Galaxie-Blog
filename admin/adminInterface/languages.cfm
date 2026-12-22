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
	#languagesTable tbody tr:nth-child(odd) td { background-image: linear-gradient(rgba(0,0,0,0.04), rgba(0,0,0,0.04)); }
	.languagesHint { display: block; margin: 4px 0 10px 0; }
</style>
<div style="padding: 12px 16px;">
	<p style="margin-top: 0;">The languages your readers can choose. Pages in your main language keep their addresses; the others are under their code, such as <code>/fr/</code>, with a language switcher at the top of each page. In Edit Post, each post then shows its translations, and a button to start one.</p>
	<table id="languagesTable">
		<thead>
			<tr><th style="width: 13%;">Code</th><th style="width: 24%;">Name</th><th style="width: 13%;">Dates like</th><th style="width: 10%;">Writing</th><th style="width: 9%;">Main</th><th style="width: 9%;">Shown</th><th style="width: 22%;"></th></tr>
		</thead>
		<tbody id="languagesRows"></tbody>
	</table>
	<p>
		<label for="languagesAdd">Add a language:</label>
		<select id="languagesAdd" class="k-textbox" style="min-width: 220px;"></select>
		<button type="button" id="languagesAddButton" class="k-button">Add</button>
	</p>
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
	function coverageOf(code) {
		for (var i = 0; i < shipped.length; i++) {
			if (shipped[i].code.toLowerCase() === String(code).toLowerCase() || shipped[i].code.toLowerCase() === String(code).toLowerCase().split("-")[0]) { return shipped[i].coverage; }
		}
		return -1;
	}
	function draw() {
		var html = "";
		$.each(rows, function (i, row) {
			var coverage = coverageOf(row.code);
			html += '<tr data-index="' + i + '">'
				+ '<td><input class="k-textbox lwCode" value="' + esc(row.code) + '" maxlength="20" aria-label="Code"></td>'
				+ '<td><input class="k-textbox lwName" value="' + esc(row.name) + '" maxlength="60" aria-label="Name"><span class="k-form-hint" style="margin-top: 2px;">' + (coverage < 0 ? "No reader text yet: English is shown" : coverage + "% of the reader text") + '</span></td>'
				+ '<td><input class="k-textbox lwLocale" value="' + esc(row.locale) + '" maxlength="20" placeholder="' + esc(String(row.code).replace("-", "_")) + '" aria-label="Locale"></td>'
				+ '<td><select class="k-textbox lwDirection" aria-label="Writing direction"><option value="ltr"' + (row.direction !== "rtl" ? " selected" : "") + '>Left to right</option><option value="rtl"' + (row.direction === "rtl" ? " selected" : "") + '>Right to left</option></select></td>'
				+ '<td><input type="radio" name="lwMain" class="lwMain" aria-label="Main language"' + (row.isMain ? " checked" : "") + '></td>'
				+ '<td><input type="checkbox" class="lwActive" aria-label="Shown to readers"' + (row.active || row.isMain ? " checked" : "") + (row.isMain ? " disabled" : "") + '></td>'
				+ '<td style="white-space: nowrap;"><button type="button" class="k-button lwUp" title="Move up"' + (i === 0 ? " disabled" : "") + '>&uarr;</button> <button type="button" class="k-button lwDown" title="Move down"' + (i === rows.length - 1 ? " disabled" : "") + '>&darr;</button> <button type="button" class="k-button lwRemove"' + (row.isMain ? " disabled" : "") + '>Remove</button></td>'
				+ '</tr>';
		});
		body.html(html);
		var options = '<option value="">Pick a language...</option>';
		$.each(shipped, function (i, one) {
			var taken = false;
			$.each(rows, function (j, row) { if (String(row.code).toLowerCase() === one.code.toLowerCase()) { taken = true; } });
			if (!taken) { options += '<option value="' + esc(one.code) + '">' + esc(one.name) + ' (' + esc(one.code) + ', ' + one.coverage + '%)</option>'; }
		});
		options += '<option value="other">Another language (type its code)...</option>';
		$("#languagesAdd").html(options);
	}
	function read() {
		body.find("tr").each(function () {
			var tr = $(this), row = rows[tr.data("index")];
			row.code = $.trim(tr.find(".lwCode").val());
			row.name = $.trim(tr.find(".lwName").val());
			row.locale = $.trim(tr.find(".lwLocale").val());
			row.direction = tr.find(".lwDirection").val();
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
		var code = $("#languagesAdd").val(), name = "", direction = "ltr";
		read();
		if (!code) { return; }
		if (code === "other") { code = ""; }
		$.each(shipped, function (i, one) { if (one.code === code) { name = one.name; direction = one.direction; } });
		rows.push({ code: code, name: name, locale: "", direction: direction, isMain: rows.length === 0, active: true });
		draw();
		body.find("tr:last .lwCode").focus();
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
<cfinclude template="wording.cfm">
