<!--- Plugins (window 134, 2026-11-23, public API design step 4). Lists the plugins in the plugins folder and turns them on and off.
Administrators see the list; the blog's owner and the roles with the Manage plugins capability (Roles, 2026-12-10) turn them on and off. The work is in
models/services/Plugins.cfc; this window calls api/Plugins.cfc. A plugin's own settings page opens in window 135. --->
<cfsilent>
<cfset plBlockClass = HtmlUtilsObj.getKendoClass('')>
</cfsilent>
<style>
	#pluginsWindow .k-button .fontAwesomeIcon { margin-right: 6px; }
	/* Your plugins (2026-12-10, owner): every other plugin is k-content / k-alt with a line between them, in a frame, so each one
	stands apart. The rows are div.adminDivBlock (blogContentCss.cfm), which take the theme's colors and its dark-theme line. */
	#pluginsWindow #plList .plFrame { border: 1px solid rgba(128,128,128,.45); border-radius: 4px; overflow: hidden; margin-top: 4px; }
	#pluginsWindow #plList .adminDivBlock { padding: 8px 10px; }
	/* The same light tint as Roles (2026-12-13, owner), not the theme's darker k-alt grey. */
	#pluginsWindow #plList .adminDivBlock.k-alt { background-color: transparent; background-image: linear-gradient(rgba(128,128,128,.06), rgba(128,128,128,.06)); }
	#pluginsWindow .plRow { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
	#pluginsWindow .plWho { flex: 1 1 280px; min-width: 0; }
	#pluginsWindow .plButtons { display: flex; gap: 6px; flex-wrap: wrap; }
	#pluginsWindow .plEmpty { padding: 8px 4px; opacity: .8; }
	#pluginsWindow .plState { margin-left: 6px; }
	/* A plugin's details window (2026-12-10, owner): one row per plugin in the list, everything else in here. */
	.plDetails { padding: 4px 6px 8px; }
	.plDetails h4 { margin: 16px 0 6px; }
	.plDetails h4:first-child { margin-top: 0; }
	.plDetails ul { margin: 0 0 14px; padding-left: 1.3em; }
	.plDetails li { margin: 0 0 4px; }
	.plDetails .plFacts { margin: 0; }
	.plDetails blockquote.k-notification-warning, .plDetails blockquote.k-notification-error { margin: 14px 0 0; }
	.plDetails blockquote p { margin: 0; }
	.plDetails .plDetailButtons { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 18px; position: sticky; bottom: -1em; padding: 10px 0 1em; background-color: inherit; border-top: 1px solid rgba(128,128,128,.3); }
	/* The details window is never taller than the screen, and follows the browser when it is made smaller (2026-12-13, owner): the
	limit is CSS (vh), not a Kendo option, so no Kendo version can turn it into a few pixels. The text scrolls; the buttons stay at the bottom. */
	#pluginDetailsWindow { overflow-y: auto !important; height: auto !important; max-height: calc(88vh - 60px) !important; min-height: 120px; background-color: inherit; }
	#pluginDetailsWindow .plDetails { background-color: inherit; }
	.plDetails .k-button .fontAwesomeIcon { margin-right: 6px; }
</style>
<cfoutput>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>

	<tr data-pl="intro"><td colspan="2" class="#plBlockClass#">
		<h4 class="adminBlockHeading">Plugins</h4>
		A plugin adds something to your blog without changing Galaxie's own files: it can act when something happens (a post goes
		live, a comment comes in), keep its own settings, and answer in the blog's API. Each plugin is a folder in your blog's
		<code>plugins</code> folder, put there by whoever looks after the server; this list shows the ones that are there.
	</td></tr>
	<cfset plBlockClass = HtmlUtilsObj.getKendoClass(plBlockClass)>
	<tr data-pl="list" class="blockSpacer"><td colspan="2" class="#plBlockClass# border"></td></tr>
	<tr data-pl="list"><td colspan="2" class="#plBlockClass#">
		<h4 class="adminBlockHeading">Your plugins</h4>
		<div id="plList"><div class="plEmpty">Loading...</div></div>
	</td></tr>
	<cfset plHelpClass = HtmlUtilsObj.getKendoClass(plBlockClass)>
	<tr data-pl="help" class="blockSpacer"><td colspan="2" class="#plHelpClass# border"></td></tr>
	<!--- Plugin or Blog Options (2026-12-18, owner): how a plugin differs from a feature turned on in Blog Options, such as GreenSock. --->
	<tr data-pl="help"><td colspan="2" class="#plHelpClass#">
		<h4 class="adminBlockHeading">A plugin, or a setting in Blog Options?</h4>
		A feature you turn on in Blog Options, such as the GreenSock animation library, is part of Galaxie itself: it comes with every
		blog, and the setting only turns it on or off. A plugin is a folder of its own, with its own settings, records and timed jobs.
		It can be added, updated, turned off or removed without changing Galaxie, and anyone can write one. Features most blogs use
		stay in Galaxie; optional ones, and the ones that connect your blog to another service, are plugins.
		<a href="https://galaxieblog.org/writing-a-plugin##plugin-or-option" target="_blank" rel="noopener">Learn more</a>
	</td></tr>
	<tr data-pl="help"><td colspan="2" class="#plHelpClass#">
		<h4 class="adminBlockHeading">Before you turn one on</h4>
		A plugin runs with all of your blog's rights: it can read and change anything the blog can. Only turn on plugins you trust,
		from someone you know, and only after reading what it does. A plugin that fails when the blog starts is turned off by
		itself, and you get a notice.
	</td></tr>
	<tr data-pl="help"><td colspan="2" class="#plHelpClass#">
		<h4 class="adminBlockHeading">Writing a plugin</h4>
		<a href="https://galaxieblog.org/writing-a-plugin" target="_blank" rel="noopener">Writing a Plugin</a> on galaxieblog.org shows how to make one,
		starting from a copy of the <code>example</code> folder.
	</td></tr>
</table>
</cfoutput>
<script>
	// A plugin with a card in Integrations (plugin.json "integration") keeps its settings there. Its Settings button opens Integrations
	// at that card, with no window in between, for anyone who may open Integrations (2026-12-13, owner: it took three clicks).
	var plCanOpenIntegrations = <cfoutput>#(structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditServerSetting")) ? "true" : "false"#</cfoutput>;
	// 2026-12-13 (owner): Settings shows while a plugin is off too; its settings open locked, with a Turn on button.
	function plHasSettings(p) { return !p.problem && (p.hasAdminPage || plInIntegrations(p)); }
	function plInIntegrations(p) { return plCanOpenIntegrations && p.integration && !!p.integration.title; }
	function plOpenSettings(p) {
		if (plInIntegrations(p)) { createAdminInterfaceWindow(133, p.name); } else { createAdminInterfaceWindow(135, p.name, p.title); }
	}
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";

	// One color per section, alternating, counting only the sections that are showing (owner's rule).
	function recolor() {
		var color = "k-content";
		$.each(["intro", "list", "help"], function (i, name) {
			var rows = $('#pluginsWindow tr[data-pl="' + name + '"]').filter(function () { return $(this).css("display") !== "none"; });
			if (!rows.length) { return; }
			rows.children("td").removeClass("k-content k-alt").addClass(color);
			color = color === "k-content" ? "k-alt" : "k-content";
		});
	}

	function call(method, data, done) {
		jQuery.ajax({
			type: "post", url: BASE + "/api/Plugins.cfc?method=" + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				done(r && typeof r === "object" ? r : { success: false, message: "Unexpected answer from the server." });
			},
			error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}

	function drawList() {
		call("getPlugins", {}, function (r) {
			var box = $("#plList").empty();
			if (!r.success) { box.append($('<div class="plEmpty"></div>').text(r.message || "Couldn't be loaded.")); return; }
			recolor();
			var rows = r.plugins || [];
			if (!rows.length) { box.append('<div class="plEmpty">There are no plugins in the plugins folder.</div>'); return; }
			var frame = $('<div class="plFrame"></div>').appendTo(box);
			$.each(rows, function (i, p) {
				// One row per plugin (2026-12-10, owner): its name, whether it's on, one line, and a button for the details window.
				// Every other row is k-alt, with a line between rows (2026-12-10, owner).
				var block = $('<div class="adminDivBlock"></div>').addClass(i % 2 ? "k-alt" : "k-content").appendTo(frame);
				var row = $('<div class="plRow"></div>').appendTo(block);
				var state = p.enabled ? "On" : (p.problem ? "Can't be turned on" : "Off");
				var who = $('<div class="plWho"></div>')
					.append($("<strong></strong>").text(p.title), p.version ? $('<span class="k-form-hint"></span>').text(" " + p.version) : "", $('<span class="k-form-hint plState"></span>').text("(" + state.toLowerCase() + ")"), "<br>");
				if (p.summary || p.description) { who.append($("<span></span>").text(p.summary || p.description)); }
				var buttons = $('<div class="plButtons"></div>');
				$('<button type="button" class="k-button k-primary normalFontWeight plOpen" title="What it does and doesn\'t do, and turning it on or off"><i class="fontAwesomeIcon fas fa-info-circle"></i>Details</button>').on("click", function () { openDetails(p.name); }).appendTo(buttons);
				// Settings right on the row (2026-12-13, owner), so a plugin that's on is one click from its settings.
				if (plHasSettings(p)) {
					$('<button type="button" class="k-button normalFontWeight plSettings" title="This plugin\'s settings"><i class="fontAwesomeIcon fas fa-sliders-h"></i>Settings</button>').on("click", function () { plOpenSettings(p); }).appendTo(buttons);
				}
				row.append(who, buttons);
			});
			plugins = rows; canManage = !!r.canManage;
			if (detailsFor) { openDetails(detailsFor); }
		});
	}

	// ********************************************************************************************
	//	The details window
	// ********************************************************************************************
	var plugins = [], canManage = false, detailsFor = "", detailsWin = null;

	function list(title, items) {
		if (!items || !items.length) { return $(); }
		var ul = $("<ul></ul>");
		$.each(items, function (i, line) { ul.append($("<li></li>").text(line)); });
		return $("<div></div>").append($("<h4></h4>").text(title), ul);
	}

	function openDetails(name) {
		var p = $.grep(plugins, function (x) { return x.name === name; })[0];
		if (!p) { if (detailsWin) { detailsWin.close(); } return; }
		detailsFor = name;
		var box = $('<div class="plDetails"></div>');
		box.append($("<h4></h4>").text("About it"), $("<p></p>").text(p.description || p.summary || "Its plugin.json doesn't say."));
		box.append(list("What it does", p.does), list("What it doesn't do", p.doesNot), list("What it sends to other sites", p.sends));
		var facts = [];
		facts.push("Folder: plugins/" + p.name + ".");
		if (p.requires) { facts.push("Needs Galaxie Blog " + p.requires + " or later."); }
		facts.push(p.enabled ? "On" + (p.enabledAt ? " since " + p.enabledAt : "") + (p.enabledBy ? ", turned on by " + p.enabledBy : "") + "." : "Off.");
		var factsBox = $('<p class="plFacts"></p>');
		// The author's name links to the plugin's homepage when it has one.
		if (p.author) {
			factsBox.append("By ", p.homepage && /^https?:\/\//i.test(p.homepage) ? $('<a target="_blank" rel="noopener"></a>').attr("href", p.homepage).text(p.author) : document.createTextNode(p.author), ". ");
		}
		factsBox.append(document.createTextNode(facts.join(" ")));
		box.append($("<h4></h4>").text("Details"), factsBox);
		if (p.problem) {
			box.append($('<blockquote class="k-notification-error"></blockquote>').append($("<p></p>").append($("<b></b>").text("It can't be turned on. "), document.createTextNode(p.problem))));
		} else if (p.lastError && !p.enabled) {
			box.append($('<blockquote class="k-notification-warning"></blockquote>').append($("<p></p>").append($("<b></b>").text("It was turned off by itself. "), document.createTextNode(p.lastError + (p.lastErrorAt ? " (" + p.lastErrorAt + ")" : "")))));
		}
		if (!p.enabled && !p.problem) {
			box.append($('<blockquote class="k-notification-warning"></blockquote>').append($("<p></p>").text("A plugin runs with all of your blog's rights: it can read and change anything the blog can. Turn it on only if you trust " + (p.author || "whoever wrote it") + " and know what it does.")));
		}
		var buttons = $('<div class="plDetailButtons"></div>').appendTo(box);
		if (canManage) {
			if (p.enabled) {
				$('<button type="button" class="k-button normalFontWeight plTurnOff" title="Turn this plugin off; its settings are kept"><i class="fontAwesomeIcon fas fa-power-off"></i>Turn off</button>').on("click", function () { turnOff(p, $(this)); }).appendTo(buttons);
			} else if (!p.problem) {
				$('<button type="button" class="k-button k-primary normalFontWeight plTurnOn" title="Turn this plugin on"><i class="fontAwesomeIcon fas fa-power-off"></i>Turn on</button>').on("click", function () { turnOn(p, $(this)); }).appendTo(buttons);
			}
		} else {
			buttons.append($('<span class="k-form-hint"></span>').text("Only the blog's owner, and roles with the Manage plugins capability, can turn plugins on and off."));
		}
		if (plHasSettings(p)) {
			$('<button type="button" class="k-button normalFontWeight" title="This plugin\'s own settings"><i class="fontAwesomeIcon fas fa-sliders-h"></i>Settings</button>').on("click", function () { detailsWin.close(); plOpenSettings(p); }).appendTo(buttons);
		}
		$('<button type="button" class="k-button normalFontWeight">Close</button>').on("click", function () { detailsWin.close(); }).appendTo(buttons);
		var title = p.title + (p.version ? " " + p.version : "");
		if (detailsWin) {
			detailsWin.content(box); detailsWin.title(title);
		} else {
			detailsWin = $('<div id="pluginDetailsWindow"></div>').appendTo("body").append(box).kendoWindow({
				title: title, modal: true, width: "<cfoutput>#session.isMobile ? '92%' : '640px'#</cfoutput>", actions: ["Close"],
				close: function () { detailsFor = ""; var w = detailsWin; detailsWin = null; setTimeout(function () { try { w.destroy(); } catch (e) {} }, 0); }
			}).data("kendoWindow");
		}
		// Its wrapper never keeps a fixed height (an older build set one, and the content ran out of it on some themes).
		detailsWin.wrapper.css({ height: "auto", maxHeight: "none" });
		detailsWin.center().open();
	}

	// Kept centered when the browser is resized (its height limit is in the CSS above).
	$(window).off("resize.plDetails").on("resize.plDetails", function () { if (detailsWin) { detailsWin.center(); } });

	// The details window says what a plugin may do (the warning above its Turn on button), so turning one on asks nothing more
	// (2026-12-10). The list is drawn again and the window shows the plugin as it is now.
	function turnOn(p, btn) {
		btn.prop("disabled", true);
		call("enablePlugin", { name: p.name }, function (r) {
			btn.prop("disabled", false);
			if (!r.success) { alert2("Not turned on", r.message || "Please try again."); drawList(); return; }
			galaxieNotify("Turned on", p.title + " is on.", "info");
			drawList();
		});
	}

	function turnOff(p, btn) {
		btn.prop("disabled", true);
		call("disablePlugin", { name: p.name }, function (r) {
			btn.prop("disabled", false);
			if (!r.success) { alert2("Not turned off", r.message || "Please try again."); return; }
			galaxieNotify("Turned off", p.title + " is off. Its settings are kept.", "info");
			drawList();
		});
	}

	recolor();
	drawList();
})();
</script>
