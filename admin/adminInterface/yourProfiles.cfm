<!--- Site's social accounts (Your profiles until 2026-12-17; owner: the site's accounts and a person's own are two different things; a
person's own are on their user profile and show in the bio). (2026-12-13; in Blog Options since 2026-12-14, owner: "why is this in integrations? I initially looked in the blog
settings ... Profile is more generic"). A section of Blog Options (admin/adminInterface/blogOptions.cfm includes it after Sharing): the
blog's own accounts on other sites, for the menu, the Follow box, rel="me" and sameAs (models/services/SocialProfiles.cfc).
The same rows, order, suggestions and checks as it had in Integrations, through the same api/Integrations.cfc getProfiles and
saveProfiles, so nothing saved changes. It has its own Save; Blog Options' Submit saves it too when it was changed.
createAdminInterfaceWindow(38, 'sitessocialaccounts') opens Blog Options here. --->
<!--- Your profiles (2026-12-13, owner): the blog's own accounts on other sites, for the menu, the Follow box in the sidebar, rel="me"
and the structured data (models/services/SocialProfiles.cfc). The networks' rows are drawn by the script below, in the owner's order. --->
<cfscript>
	// The numbers for the hints (before a reinit, the service isn't there yet: its own defaults).
	pfMenuIconMax = 2;
	pfPodMax = 5;
	pfFollowLabel = "Follow us on";
	try {
		pfMenuIconMax = application.blog.socialProfiles.getMenuIconMax();
		pfPodMax = application.blog.socialProfiles.getPodMax();
		pfFollowLabel = application.blog.socialProfiles.getFollowMenu().label;
	} catch (any cfcatch) {}
</cfscript>
<cfoutput>
	<li>
		Site's social accounts
	<div class="k-content">
	<div style="padding: 15px;" id="yourProfiles">
</cfoutput>
<style>
	/* Your profiles (2026-12-13): one row a network, its icon and name on the left; the address, the arrows that set the order and
	   an Open button on the right, with its help (or a suggestion) under them. */
	#yourProfiles .igOption { display: grid; grid-template-columns: auto 1fr; column-gap: 8px; row-gap: 4px; align-items: start; max-width: 95%; margin: 0 0 16px; }
	#yourProfiles .igOption .k-checkbox { margin-top: .2em; }
	#yourProfiles .igOption .k-form-hint { grid-column: 2; display: block; margin: 0; max-width: none; }
	#yourProfiles .igOption:last-child { margin-bottom: 0; }
	#yourProfiles .igEmpty { padding: 8px 4px; opacity: .8; }
	#yourProfiles tr.igButtonRow > td { padding-top: 10px !important; padding-bottom: 22px !important; }
	#yourProfiles .k-button .fontAwesomeIcon { margin-right: 6px; }
	/* The same padding on every row: the theme pads a k-alt cell and not a k-content one, which made every other row's box start further right. */
	#yourProfiles tr[data-key] > td, #yourProfiles tr[data-ig="pfshow"]:not(.blockSpacer):not(.igButtonRow) > td { padding: 8px 6px !important; }
	#yourProfiles .pfName { white-space: nowrap; }
	/* Drag a row by its handle (2026-12-18, owner); the arrows do the same. touch-action: a finger on the handle drags instead of scrolling. */
	#yourProfiles .pfGrip { float: left; padding: 6px 8px; margin: -6px 4px -6px 0; cursor: grab; opacity: .55; touch-action: none; -webkit-user-select: none; user-select: none; }
	#yourProfiles .pfGrip:hover { opacity: 1; }
	#yourProfiles .pfName .pfGrip i { width: auto; margin: 0; }
	/* Where the row will land: a line in the theme's primary color. */
	#yourProfiles tr.pfDrop > td { padding: 0 !important; }
	#yourProfiles .pfDropLine { display: block; box-sizing: border-box; width: 100%; height: 6px; min-height: 0; padding: 0; margin: 2px 0; border: 0; border-radius: 3px; }
	/* What follows the pointer. Outside #yourProfiles: Kendo puts it on the body. */
	.pfDragHint { display: flex; align-items: center; gap: 8px; padding: 8px 14px; max-width: min(420px, 60vw); box-sizing: border-box; border-radius: 4px; box-shadow: 0 4px 14px rgba(0,0,0,.35); cursor: grabbing; }
	.pfDragHint span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
	#yourProfiles .pfName i { width: 1.25em; text-align: center; margin-right: 4px; }
	#yourProfiles .pfLine { display: flex; align-items: center; gap: 6px; max-width: 95%; }
	#yourProfiles .pfLine .k-textbox { flex: 1 1 auto; min-width: 0; width: auto; }
	#yourProfiles .pfLine .k-button { flex: none; padding-left: 8px; padding-right: 8px; }
	#yourProfiles .pfLine .k-button .fontAwesomeIcon { margin-right: 0; }
	#yourProfiles .pfHelp { display: block; max-width: 95%; margin-top: 4px; }
	#yourProfiles .pfSuggestion { display: block; max-width: 95%; margin-top: 4px; }
	#yourProfiles .pfSuggestionText { opacity: .7; }
	#yourProfiles tr[data-ig="pfintro"] .k-form-hint { margin-left: 0; margin-right: 0; }
	/* Past the first five (owner, 2026-12-13: "only put 5 in the sidebar"): not in the Follow box. */
	#yourProfiles tr.pfBeyond .pfName { opacity: .55; }
	#yourProfiles .pfBeyondHint { display: block; max-width: 95%; margin-top: 4px; font-style: italic; }
	#yourProfiles .pfSuggestion .k-button { margin-left: 6px; padding: 0 8px; }
	#yourProfiles .pfProblem { display: block; max-width: 95%; margin-top: 4px; color: #c0392b; }
	@media (max-width: 640px) {
		#yourProfiles .pfName span.pfLabel { display: none; }
		.pfDragHint span { display: none; }
	}
	/* Custom feeds (2026-12-14): one row a feed, its name on the left; on the right its name, address, categories and tags, whole posts
	   or summaries and Show on the site, then how many posts it has and its buttons. The same padding on every row, as for Your profiles. */
	#yourProfiles tr[data-cf] > td { padding: 10px 6px !important; }
	#yourProfiles .cfTitle { word-break: break-word; }
	#yourProfiles .cfTitle i { width: 1.25em; text-align: center; margin-right: 4px; color: #f26522; }
	#yourProfiles .cfGrid { display: grid; grid-template-columns: max-content minmax(0, 1fr); column-gap: 12px; row-gap: 9px; align-items: center; max-width: 95%; }
	#yourProfiles .cfGrid > .cfLabel { text-align: right; }
	#yourProfiles .cfGrid .k-textbox { width: 100%; box-sizing: border-box; }
	/* The blog's part of the address, then the box for the feed's own part; on a narrow screen the box goes under it. */
	#yourProfiles .cfAddress { display: flex; flex-wrap: wrap; align-items: center; column-gap: 4px; row-gap: 4px; min-width: 0; }
	#yourProfiles .cfAddressStart { flex: 0 1 auto; min-width: 0; overflow-wrap: anywhere; opacity: .75; }
	#yourProfiles .cfAddress .k-textbox { flex: 1 1 10em; width: auto; min-width: 8em; }</style>
<cfoutput>
	<table class="k-content adminBlocks pfTable" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<cfset igPfClass = HtmlUtilsObj.getKendoClass('')>
	<tr data-ig="pfintro"><td colspan="2" class="#igPfClass#">
		<span class="k-form-hint" style="display: block; margin-bottom: 6px;">The blog's own accounts, shown in the header, the sidebar Follow box and the menu's #encodeForHtml(pfFollowLabel)#. People's own profiles go on their user profile and show in their bio.</span>
		Galaxie also tells Mastodon and search engines that these accounts are the blog's. Type the address, or just the name: <em>@you@mastodon.social</em>, <em>you.bsky.social</em> or a
		GitHub name each become the full address when you save. Leave a site empty to skip it. Drag a row by its handle, or use the arrows, to set the order they're shown in.
		<span class="k-form-hint" style="display: block; margin-top: 6px;">The first #pfPodMax# you fill in show in the Follow box; the menu's #encodeForHtml(pfFollowLabel)# submenu has them all. Under the list, choose where they show.</span>
	</td></tr>
	<tr data-ig="pfloading"><td colspan="2" class="#igPfClass#"><div class="igEmpty" id="pfLoading">Loading...</div></td></tr>
	<cfset igPfShowClass = HtmlUtilsObj.getKendoClass(igPfClass)>
	<tr data-ig="pfshow" class="blockSpacer"><td colspan="2" class="#igPfShowClass# border"></td></tr>
	<tr data-ig="pfshow">
		<td class="#igPfShowClass#" align="right" valign="top">Show them:</td>
		<td class="#igPfShowClass#">
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfInMenu"><label for="pfInMenu">Icons in the header</label>
				<span class="k-form-hint">Round icons for your first #pfMenuIconMax#, at the right side of the header, on computers.</span></div>
			<!--- Its own choice since 2026-12-18 (owner: "allow users to choose social media icons in the menu and or header"). The same setting as Put it in Configure Menu. --->
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfFollowMenu"><label for="pfFollowMenu">"#encodeForHtml(pfFollowLabel)#" in the menu</label>
				<span class="k-form-hint" id="pfFollowMenuHint">A submenu with all of them, on computers and phones. Configure Menu moves or renames it.</span></div>
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfFollowPod"><label for="pfFollowPod">In a Follow box in the sidebar</label>
				<span class="k-form-hint">The first #pfPodMax#. The same switch as Sidebar: Follow in Themes, Content. It shows near the top of the sidebar, under Subscribe.</span></div>
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfFollowNames"><label for="pfFollowNames">With their names in the Follow box</label>
				<span class="k-form-hint">A list with each site's name beside its icon, instead of a row of icons.</span></div>
		</td>
	</tr>
	<tr data-ig="pfshow" class="blockSpacer"><td colspan="2" class="#igPfShowClass# border"></td></tr>
	<tr data-ig="pfshow" class="igButtonRow">
		<td class="#igPfShowClass#"></td>
		<td class="#igPfShowClass#"><button type="button" class="k-button k-primary normalFontWeight" id="pfSave" title="Save the site's social accounts"><i class="fontAwesomeIcon fas fa-check"></i>Save</button></td>
	</tr>
	<cfset igPfMeClass = HtmlUtilsObj.getKendoClass(igPfShowClass)>
	<tr data-ig="pfme" class="blockSpacer"><td colspan="2" class="#igPfMeClass# border"></td></tr>
	<tr data-ig="pfme"><td colspan="2" class="#igPfMeClass#">
		<h4 class="adminBlockHeading">The green check on Mastodon</h4>
		Every page links to these accounts with rel="me", whether or not they're shown. To have Mastodon show your blog's address with a green
		check on its profile, also put your blog's address, <em>#encodeForHtml(reReplace(application.blogHostUrl, "/$", "") & "/")#</em>, in one of your
		Mastodon profile's extra fields (Edit profile, Extra fields), and save it there after you save here.
	</td></tr>
	</table>
	</div>
</cfoutput>
<script>
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";
	var pfDirty = false;
	function pfCall(method, data, done) {
		jQuery.ajax({
			type: "post", url: BASE + "/api/Integrations.cfc?method=" + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				done(r && typeof r === "object" ? r : { success: false, message: "Unexpected answer from the server." });
			},
			error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}
	// Every other part tinted, as in the other sections: the intro, each network, the switches, the green check.
	function pfRecolor() {
		var table = $("#yourProfiles table.pfTable"), order = [], color = "k-content";
		table.find("tr[data-ig]").each(function () { var name = $(this).attr("data-ig"); if (order.indexOf(name) < 0) { order.push(name); } });
		$.each(order, function (i, name) {
			var rows = table.find('tr[data-ig="' + name + '"]').filter(function () { return this.style.display !== "none"; });
			if (!rows.length) { return; }
			rows.children("td").removeClass("k-content k-alt").addClass(color);
			color = color === "k-content" ? "k-alt" : "k-content";
		});
	}
	// ---------- Your profiles (2026-12-13) ----------
	// One row a network, in the owner's order: its icon and name, the address, Up and Down, and Open to try the address. What Galaxie
	// already knows is only a hint under an empty box, with a Use this button: nothing is filled in, saved or shown on the site until it's
	// clicked (owner, 2026-12-17; before that, the first Save kept every suggestion).
	var pfNetworks = [], pfPodMax = 5;
	function pfRowsOf(key) { return $('#yourProfiles tr[data-ig="pf-' + key + '"]'); }
	function pfIsUrl(v) { return /^https:\/\/[^\s<>"']+$/i.test(v); }
	function pfSyncOpen(row) {
		var v = $.trim(row.find(".pfUrl").val());
		row.find(".pfOpen").prop("disabled", !pfIsUrl(v)).toggleClass("k-state-disabled", !pfIsUrl(v));
	}
	function pfDraw(settings) {
		$('#yourProfiles tr[data-ig^="pf-"]').remove();
		$('#yourProfiles tr[data-ig="pfloading"]').hide();
		pfNetworks = settings.networks || [];
		var after = $('#yourProfiles tr[data-ig="pfloading"]');
		$.each(pfNetworks, function (i, n) {
			var id = "pfUrl_" + n.key;
			var spacer = $('<tr class="blockSpacer"><td colspan="2" class="border"></td></tr>').attr("data-ig", "pf-" + n.key);
			var row = $("<tr></tr>").attr({ "data-ig": "pf-" + n.key, "data-key": n.key });
			var name = $('<td align="right" valign="top" class="pfName"></td>').append($('<span class="pfGrip" aria-hidden="true" title="Drag to change the order"><i class="fas fa-grip-vertical"></i></span>'), $('<label></label>').attr({ "for": id, "title": n.label })
				.append($('<i aria-hidden="true"></i>').addClass(n.icon), $('<span class="pfLabel"></span>').text(n.label)));
			var input = $('<input type="text" class="k-textbox pfUrl" maxlength="300" autocomplete="off" spellcheck="false">').attr({ id: id, placeholder: "https://", "aria-label": n.label + " profile" }).val(n.url);
			var line = $('<div class="pfLine"></div>').append(input,
				$('<button type="button" class="k-button pfUp" title="Move up"><i class="fontAwesomeIcon fas fa-arrow-up"></i></button>').attr("aria-label", "Move " + n.label + " up"),
				$('<button type="button" class="k-button pfDown" title="Move down"><i class="fontAwesomeIcon fas fa-arrow-down"></i></button>').attr("aria-label", "Move " + n.label + " down"),
				$('<button type="button" class="k-button pfOpen" title="Open this address in a new tab"><i class="fontAwesomeIcon fas fa-arrow-up-right-from-square"></i></button>').attr("aria-label", "Open the " + n.label + " address"));
			var cell = $('<td></td>').append(line, $('<span class="k-form-hint pfHelp"></span>').text(n.hint));
			if (n.suggestion && !n.url) {
				cell.append($('<span class="k-form-hint pfSuggestion"></span>').append($('<span class="pfSuggestionText"></span>').text("Suggestion: " + n.suggestion + " (" + n.suggestedBy + ")"))
					.append($('<button type="button" class="k-button pfUse" title="Put this address in the box. Save keeps it.">Use this</button>').data("url", n.suggestion)));
			}
			row.append(name, cell);
			after.after(spacer, row);
			after = row;
			pfSyncOpen(row);
		});
		$("#pfInMenu").prop("checked", !!settings.inMenu);
		$("#pfFollowPod").prop("checked", !!settings.followPod);
		$("#pfFollowNames").prop("checked", !!settings.followNames);
		pfPodMax = settings.podMax || 5;
		$("#pfFollowMenu").prop("checked", settings.followMenu !== "off");
		$("#pfFollowMenuHint").text("A submenu with all of them, under " + (settings.followMenuPlace === "menu" ? "Menu" : "About") + ", on computers and phones. Configure Menu moves or renames it.");
		pfSyncArrows();
		pfRecolor();
		pfSortable();
	}
	// The first row has no Up, the last no Down. A filled-in row past the first five is marked: it isn't in the Follow box.
	function pfSyncArrows() {
		var keys = pfOrder(), filled = 0;
		$.each(keys, function (i, key) {
			var row = pfRowsOf(key).not(".blockSpacer");
			row.find(".pfUp").prop("disabled", i === 0).toggleClass("k-state-disabled", i === 0);
			row.find(".pfDown").prop("disabled", i === keys.length - 1).toggleClass("k-state-disabled", i === keys.length - 1);
			var beyond = false;
			if ($.trim(row.find(".pfUrl").val()).length) { filled++; beyond = filled > pfPodMax; }
			row.toggleClass("pfBeyond", beyond);
			row.find(".pfBeyondHint").remove();
			if (beyond) {
				row.find(".pfHelp").after($('<span class="k-form-hint pfBeyondHint"></span>').text("Not in the Follow box: only the first " + pfPodMax + " are." + ($("#pfFollowMenu").prop("checked") ? " It's still in the menu's submenu." : "") + " Move it up to show it."));
			}
		});
	}
	function pfOrder() {
		return $('#yourProfiles tr[data-key]').map(function () { return $(this).attr("data-key"); }).get();
	}
	function pfMove(key, step) {
		var keys = pfOrder(), at = keys.indexOf(key), to = at + step;
		if (at < 0 || to < 0 || to >= keys.length) { return; }
		var rows = pfRowsOf(key), other = pfRowsOf(keys[to]);
		if (step < 0) { other.first().before(rows); } else { other.last().after(rows); }
		pfSyncArrows();
		pfRecolor();
		pfDirty = true;
		rows.not(".blockSpacer").find(step < 0 ? ".pfUp" : ".pfDown").filter(":enabled").focus();
	}
	// Dragging a row by its handle (2026-12-18, owner). Only the networks' rows are sorted; the line above each one is put back with
	// it here. No axis: that setting of Kendo's needs the rows right next to each other. The order is read from the rows, as with the arrows (pfOrder), so Save stores the same thing.
	// Esc while dragging puts the row back (Kendo, when the key comes up); without this it closed the Blog Options window too.
	function pfEsc(e) { if (e.key === "Escape") { e.stopImmediatePropagation(); e.preventDefault(); } }
	function pfSettle() {
		document.removeEventListener("keydown", pfEsc, true);
		$('#yourProfiles tr[data-key]').each(function () {
			var row = $(this);
			row.before(pfRowsOf(row.attr("data-key")).filter(".blockSpacer").show());
		});
		pfSyncArrows();
		pfRecolor();
	}
	function pfSortable() {
		var body = $('#yourProfiles table.pfTable > tbody');
		if (!$.fn.kendoSortable || body.data("kendoSortable")) { return; }
		body.kendoSortable({
			filter: "tr[data-key]", handler: ".pfGrip, .pfGrip i", cursor: "grabbing", autoScroll: true,
			// Everything but the handle (2026-12-19): handler alone isn't enough. Kendo cancels the mouse press on the whole row, so the
			// address boxes got no focus when clicked and no text could be selected.
			ignore: ":not(.pfGrip, .pfGrip i)",
			placeholder: function () { return $('<tr class="pfDrop"><td colspan="2"><div class="pfDropLine k-button k-primary"></div></td></tr>'); },
			hint: function (row) {
				return $('<div class="pfDragHint k-content"></div>').append($('<i class="fas fa-grip-vertical" aria-hidden="true"></i>'), row.find(".pfName label i").clone(),
					$("<b></b>").text(row.find(".pfLabel").text()), $("<span></span>").text(row.find(".pfUrl").val()));
			},
			start: function (e) {
				document.addEventListener("keydown", pfEsc, true);
				pfRowsOf(e.item.attr("data-key")).filter(".blockSpacer").hide();
			},
			change: function () { pfDirty = true; },
			// Kendo moves the row after these two.
			end: function () { setTimeout(pfSettle, 0); },
			cancel: function () { setTimeout(pfSettle, 0); }
		});
		// Kendo also turns off scrolling by touch on every row; only the handle needs that (its own CSS).
		body.add(body.find("tr[data-key]")).css("touch-action", "");
	}
	// Post to social media's follow prompt adds a profile (2026-12-14): it draws this section again.
	window.galaxieReloadProfiles = function () { pfLoad(); };
	function pfLoad() {
		pfCall("getProfiles", {}, function (r) {
			if (!r.success) { $("#pfLoading").text(r.message || "Couldn't be loaded."); return; }
			pfDraw(r.settings || {});
		});
	}
	var pfTable = $('#yourProfiles table.pfTable');
	pfTable.on("click", ".pfUp", function () { pfMove($(this).closest("tr").attr("data-key"), -1); });
	pfTable.on("click", ".pfDown", function () { pfMove($(this).closest("tr").attr("data-key"), 1); });
	pfTable.on("click", ".pfOpen", function () {
		var v = $.trim($(this).closest("tr").find(".pfUrl").val());
		if (pfIsUrl(v)) { window.open(v, "_blank", "noopener"); }
	});
	pfTable.on("click", ".pfUse", function () {
		var row = $(this).closest("tr");
		row.find(".pfUrl").val($(this).data("url")).focus();
		pfDirty = true;
		pfSyncOpen(row);
		pfSyncArrows();
	});
	pfTable.on("input", ".pfUrl", function () {
		var row = $(this).closest("tr");
		row.find(".pfProblem").remove();
		pfSyncOpen(row);
		pfSyncArrows();
	});
	$("#pfFollowMenu").on("change", pfSyncArrows);
	$("#pfSave").on("click", function () { pfSave($(this)); });
	// Blog Options' Submit saves them too when they were changed (they're saved on their own, with their own checks).
	$(document).off("click.yourProfiles").on("click.yourProfiles", "#optionsSubmit", function () { if (pfDirty) { pfSave($("#pfSave")); } });
	$("#yourProfiles").on("input change", "input", function () { pfDirty = true; });
	function pfSave(button) {
		var btn = button.prop("disabled", true), urls = {};
		pfDirty = false;
		$('#yourProfiles tr[data-key]').each(function () { urls[$(this).attr("data-key")] = $.trim($(this).find(".pfUrl").val()); });
		pfCall("saveProfiles", { urls: JSON.stringify(urls), order: pfOrder().join(","), inMenu: $("#pfInMenu").prop("checked"), followMenu: $("#pfFollowMenu").prop("checked"), followPod: $("#pfFollowPod").prop("checked"), followNames: $("#pfFollowNames").prop("checked") }, function (r) {
			btn.prop("disabled", false);
			if (r.settings) { pfDraw(r.settings); }
			if (r.problems && r.problems.length) {
				$.each(r.problems, function (i, p) {
					if (p.key) {
						pfRowsOf(p.key).not(".blockSpacer").find(".pfUrl").val(urls[p.key]).closest("td").append($('<span class="k-form-hint pfProblem"></span>').text(p.message));
					}
				});
				alert2("Not all saved", r.message || "Please check the boxes marked in red.");
				return;
			}
			if (!r.success) { alert2("Not saved", r.message || "Please try again."); return; }
			galaxieNotify("Saved", "The site's social accounts were saved. The site shows them now.", "info");
		});
	}

	pfLoad();
})();
</script>
	</div>
	</li>
