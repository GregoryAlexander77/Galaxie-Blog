<!--- Your profiles (2026-12-13; in Blog Options since 2026-12-14, owner: "why is this in integrations? I initially looked in the blog
settings ... Profile is more generic"). A section of Blog Options (admin/adminInterface/blogOptions.cfm includes it after Sharing): the
blog's own accounts on other sites, for the menu, the Follow box, the footer, rel="me" and sameAs (models/services/SocialProfiles.cfc).
The same rows, order, suggestions and checks as it had in Integrations, through the same api/Integrations.cfc getProfiles and
saveProfiles, so nothing saved changes. It has its own Save; Blog Options' Submit saves it too when it was changed.
createAdminInterfaceWindow(38, 'yourprofiles') opens Blog Options here. --->
<!--- Your profiles (2026-12-13, owner): the blog's own accounts on other sites, for the menu, the Follow box in the sidebar, the footer, rel="me"
and the structured data (models/services/SocialProfiles.cfc). The networks' rows are drawn by the script below, in the owner's order. --->
<cfscript>
	// The numbers for the hints (before a reinit, the service isn't there yet: its own defaults).
	pfMenuIconMax = 3;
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
		Your profiles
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
	#yourProfiles .pfName i { width: 1.25em; text-align: center; margin-right: 4px; }
	#yourProfiles .pfLine { display: flex; align-items: center; gap: 6px; max-width: 95%; }
	#yourProfiles .pfLine .k-textbox { flex: 1 1 auto; min-width: 0; width: auto; }
	#yourProfiles .pfLine .k-button { flex: none; padding-left: 8px; padding-right: 8px; }
	#yourProfiles .pfLine .k-button .fontAwesomeIcon { margin-right: 0; }
	#yourProfiles .pfLine .k-textbox.pfSuggested { font-style: italic; }
	#yourProfiles .pfHelp { display: block; max-width: 95%; margin-top: 4px; }
	#yourProfiles .pfSuggestion { display: block; max-width: 95%; margin-top: 4px; }
	/* Past the first five (owner, 2026-12-13: "only put 5 in the sidebar"): not in the Follow box or the footer. */
	#yourProfiles tr.pfBeyond .pfName { opacity: .55; }
	#yourProfiles .pfBeyondHint { display: block; max-width: 95%; margin-top: 4px; font-style: italic; }
	#yourProfiles .pfSuggestion .k-button { margin-left: 6px; padding: 0 8px; }
	#yourProfiles .pfProblem { display: block; max-width: 95%; margin-top: 4px; color: #c0392b; }
	@media (max-width: 640px) {
		#yourProfiles .pfName span.pfLabel { display: none; }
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
		Your accounts on other sites. Galaxie links to them from the menu, a Follow box in the sidebar and the footer, and tells
		Mastodon and search engines that they're yours. Type the address, or just the name: <em>@you@mastodon.social</em>, <em>you.bsky.social</em> or a
		GitHub name each become the full address when you save. Leave a site empty to skip it. The arrows set the order they're shown in.
		<span class="k-form-hint" style="display: block; margin-top: 6px;">The first #pfPodMax# you fill in show in the Follow box and the footer; the menu's #encodeForHtml(pfFollowLabel)# submenu has them all.</span>
	</td></tr>
	<tr data-ig="pfloading"><td colspan="2" class="#igPfClass#"><div class="igEmpty" id="pfLoading">Loading...</div></td></tr>
	<cfset igPfShowClass = HtmlUtilsObj.getKendoClass(igPfClass)>
	<tr data-ig="pfshow" class="blockSpacer"><td colspan="2" class="#igPfShowClass# border"></td></tr>
	<tr data-ig="pfshow">
		<td class="#igPfShowClass#" align="right" valign="top">Show them:</td>
		<td class="#igPfShowClass#">
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfInMenu"><label for="pfInMenu">Show icons in the menu</label>
				<span class="k-form-hint">Small icons at the end of the menu bar, on computers, only while you have #pfMenuIconMax# or fewer. With more, and on phones, they're under About, #encodeForHtml(pfFollowLabel)#.</span></div>
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfFollowPod"><label for="pfFollowPod">In a Follow box in the sidebar</label>
				<span class="k-form-hint">The first #pfPodMax#. The same switch as Sidebar: Follow in Themes, Content. It shows near the top of the sidebar, under Subscribe.</span></div>
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfFollowNames"><label for="pfFollowNames">With their names in the Follow box</label>
				<span class="k-form-hint">A list with each site's name beside its icon, instead of a row of icons.</span></div>
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfInFooter"><label for="pfInFooter">Show icons in the footer</label>
				<span class="k-form-hint">The same first #pfPodMax#, as a row of round icons near the top of the footer, on every page.</span></div>
			<div class="igOption" style="margin-top: 8px;"><span class="k-form-hint" id="pfFollowMenuHint" style="display: block;"></span></div>
		</td>
	</tr>
	<tr data-ig="pfshow" class="blockSpacer"><td colspan="2" class="#igPfShowClass# border"></td></tr>
	<tr data-ig="pfshow" class="igButtonRow">
		<td class="#igPfShowClass#"></td>
		<td class="#igPfShowClass#"><button type="button" class="k-button k-primary normalFontWeight" id="pfSave" title="Save your profiles"><i class="fontAwesomeIcon fas fa-check"></i>Save</button></td>
	</tr>
	<cfset igPfMeClass = HtmlUtilsObj.getKendoClass(igPfShowClass)>
	<tr data-ig="pfme" class="blockSpacer"><td colspan="2" class="#igPfMeClass# border"></td></tr>
	<tr data-ig="pfme"><td colspan="2" class="#igPfMeClass#">
		<h4 class="adminBlockHeading">The green check on Mastodon</h4>
		Every page links to your profiles with rel="me", whether or not they're shown. To have Mastodon show your blog's address with a green
		check on your profile, also put your blog's address, <em>#encodeForHtml(reReplace(application.blogHostUrl, "/$", "") & "/")#</em>, in one of your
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
	// One row a network, in the owner's order: its icon and name, the address, Up and Down, and Open to try the address. Before the
	// first save, what Galaxie already knows is filled in, in italics and marked as a suggestion; after that, a suggestion for an empty
	// row has a Use button instead, so a profile the owner cleared on purpose doesn't come back.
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
			var name = $('<td align="right" valign="top" class="pfName"></td>').append($('<label></label>').attr({ "for": id, "title": n.label })
				.append($('<i aria-hidden="true"></i>').addClass(n.icon), $('<span class="pfLabel"></span>').text(n.label)));
			var input = $('<input type="text" class="k-textbox pfUrl" maxlength="300" autocomplete="off" spellcheck="false">').attr({ id: id, placeholder: "https://", "aria-label": n.label + " profile" }).val(n.url);
			var line = $('<div class="pfLine"></div>').append(input,
				$('<button type="button" class="k-button pfUp" title="Move up"><i class="fontAwesomeIcon fas fa-arrow-up"></i></button>').attr("aria-label", "Move " + n.label + " up"),
				$('<button type="button" class="k-button pfDown" title="Move down"><i class="fontAwesomeIcon fas fa-arrow-down"></i></button>').attr("aria-label", "Move " + n.label + " down"),
				$('<button type="button" class="k-button pfOpen" title="Open this address in a new tab"><i class="fontAwesomeIcon fas fa-arrow-up-right-from-square"></i></button>').attr("aria-label", "Open the " + n.label + " address"));
			var cell = $('<td></td>').append(line, $('<span class="k-form-hint pfHelp"></span>').text(n.hint));
			if (n.suggestion && !n.url) {
				if (!settings.saved) {
					input.val(n.suggestion).addClass("pfSuggested");
					cell.append($('<span class="k-form-hint pfSuggestion"></span>').text("Suggested: " + n.suggestedBy + ". Save to keep it, or clear it."));
				} else {
					cell.append($('<span class="k-form-hint pfSuggestion"></span>').text("Suggestion: " + n.suggestion + " (" + n.suggestedBy + ")")
						.append($('<button type="button" class="k-button pfUse" title="Put the suggestion in the box">Use</button>').data("url", n.suggestion)));
				}
			}
			row.append(name, cell);
			after.after(spacer, row);
			after = row;
			pfSyncOpen(row);
		});
		$("#pfInMenu").prop("checked", !!settings.inMenu);
		$("#pfFollowPod").prop("checked", !!settings.followPod);
		$("#pfFollowNames").prop("checked", !!settings.followNames);
		$("#pfInFooter").prop("checked", !!settings.inFooter);
		pfPodMax = settings.podMax || 5;
		var where = { about: "under About", menu: "under Menu" }[settings.followMenu];
		$("#pfFollowMenuHint").text(where ? "All of them are in the menu " + where + ", in a submenu named " + settings.followLabel + ". Configure Menu moves it or takes it out." : "The " + settings.followLabel + " submenu is off. Configure Menu puts it back.");
		pfSyncArrows();
		pfRecolor();
	}
	// The first row has no Up, the last no Down. A filled-in row past the first five is marked: it isn't in the Follow box or the footer.
	function pfSyncArrows() {
		var keys = pfOrder(), filled = 0;
		$.each(keys, function (i, key) {
			var row = pfRowsOf(key).not(".blockSpacer");
			row.find(".pfUp").prop("disabled", i === 0).toggleClass("k-state-disabled", i === 0);
			row.find(".pfDown").prop("disabled", i === keys.length - 1).toggleClass("k-state-disabled", i === keys.length - 1);
			var beyond = false;
			if ($.trim(row.find(".pfUrl").val()).length) { filled++; beyond = filled > pfPodMax; }
			row.toggleClass("pfBeyond", beyond);
			if (beyond && !row.find(".pfBeyondHint").length) {
				row.find(".pfHelp").after($('<span class="k-form-hint pfBeyondHint"></span>').text("Not in the Follow box or the footer: only the first " + pfPodMax + " are. It's still in the menu's submenu. Move it up to show it."));
			} else if (!beyond) {
				row.find(".pfBeyondHint").remove();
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
		rows.not(".blockSpacer").find(step < 0 ? ".pfUp" : ".pfDown").filter(":enabled").focus();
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
		pfSyncOpen(row);
		pfSyncArrows();
	});
	pfTable.on("input", ".pfUrl", function () {
		var row = $(this).closest("tr");
		$(this).removeClass("pfSuggested");
		row.find(".pfProblem").remove();
		pfSyncOpen(row);
		pfSyncArrows();
	});
	$("#pfSave").on("click", function () { pfSave($(this)); });
	// Blog Options' Submit saves them too when they were changed (they're saved on their own, with their own checks).
	$(document).off("click.yourProfiles").on("click.yourProfiles", "#optionsSubmit", function () { if (pfDirty) { pfSave($("#pfSave")); } });
	$("#yourProfiles").on("input change", "input", function () { pfDirty = true; });
	function pfSave(button) {
		var btn = button.prop("disabled", true), urls = {};
		pfDirty = false;
		$('#yourProfiles tr[data-key]').each(function () { urls[$(this).attr("data-key")] = $.trim($(this).find(".pfUrl").val()); });
		pfCall("saveProfiles", { urls: JSON.stringify(urls), order: pfOrder().join(","), inMenu: $("#pfInMenu").prop("checked"), followPod: $("#pfFollowPod").prop("checked"), followNames: $("#pfFollowNames").prop("checked"), inFooter: $("#pfInFooter").prop("checked") }, function (r) {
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
			galaxieNotify("Saved", "Your profiles were saved. The menu, the sidebar and the footer show them now.", "info");
		});
	}

	pfLoad();
})();
</script>
	</div>
	</li>
