<!--- Sites (window 151, multi-site management step 5, 2026-12-22; plan: "Galaxie multi-site management", Status page on GB). Every
Galaxie site on the list, on any server, with what its last check found: up and the home page's time, the build and database
version, errors in the last 24 hours and the newest one, and memory. Sites that are down, slow, behind the newest promoted build
or can't be read are at the top. The check runs every 5 minutes (api/sitesWatch.cfm) and the blog's email address gets one message
when a site goes down and one when it comes back. Administrators only, and only with sitesPage=yes in config/galaxie.ini.cfm.
See models/services/SitesWatch.cfc and api/Sites.cfc. --->
<cfsilent>
<cfset swObj = createObject("component", application.modelsComponentPath & ".services.SitesWatch").init()>
<cfset swOn = swObj.enabled()>
<cfset swMay = listFindNoCase(session.roles ?: "", "Administrator") gt 0>
</cfsilent>
<style>
	#sw { padding: 12px 18px; line-height: 1.45; }
	#sw table.swSites { border-collapse: collapse; width: 100%; margin: 8px 0 14px; }
	#sw table.swSites th { text-align: left; font-weight: 600; padding: 4px 10px 4px 0; border-bottom: 1px solid rgba(128,128,128,.4); white-space: nowrap; }
	#sw table.swSites td { padding: 6px 10px 6px 0; vertical-align: top; border-bottom: 1px solid rgba(128,128,128,.2); }
	#sw .swDim { opacity: .7; font-size: .92em; }
	#sw .swBad { color: #c62828; font-weight: 600; }
	#sw .swWarn { color: #b26a00; font-weight: 600; }
	#sw .swGood { color: #2e7d32; font-weight: 600; }
	#sw .swButtons .k-button { margin: 0 8px 8px 0; }
	#sw .k-button i.fontAwesomeIcon { margin-right: 6px; }
	#sw .swForm { display: none; margin: 6px 0 14px; padding: 10px 14px; border: 1px solid rgba(128,128,128,.35); border-radius: 4px; }
	#sw .swForm label { display: block; margin: 0 0 8px; }
	#sw .swForm input[type=text], #sw .swForm select { width: 100%; max-width: 34em; }
	#sw .swResult { display: none; }
	#sw h4 { margin: 18px 0 6px; }
	#sw .swError { max-width: 28em; overflow-wrap: anywhere; }
	/* A narrow window (700 pixels, 2026-12-22): the table scrolls sideways instead of squeezing Health, and the buttons stack. */
	#sw .swTable { overflow-x: auto; }
	#sw table.swSites td.swHealth { min-width: 14em; }
	#sw table.swSites td.swActions .k-button { display: block; margin: 0 0 6px; white-space: nowrap; }
</style>
<cfoutput>
<div id="sw">
<cfif not swMay>
	<blockquote class="k-notification-info"><p>The Sites window is for Administrators.</p></blockquote>
<cfelseif not swOn>
	<blockquote class="k-notification-info"><p>The Sites window shows every Galaxie site you look after, on any server, on one screen. It's switched off. To use it on this blog, add <code>sitesPage=yes</code> under <code>[default]</code> in config/galaxie.ini.cfm.</p></blockquote>
<cfelse>
	<p class="swButtons">
		<button type="button" class="k-button k-primary swCheck"><i class="fontAwesomeIcon fas fa-sync"></i> Check now</button>
		<button type="button" class="k-button swAdd"><i class="fontAwesomeIcon fas fa-plus"></i> Add a site</button>
		<span class="swDim swLastRun"></span>
	</p>
	<blockquote class="swResult"><p></p></blockquote>

	<div class="swForm">
		<input type="hidden" class="swId" value="">
		<label>Name<br><input type="text" class="k-textbox swName" maxlength="60" placeholder="savewoodcreek"></label>
		<label>The blog's address<br><input type="text" class="k-textbox swUrl" maxlength="300" placeholder="https://www.savewoodcreek.org/blog"></label>
		<label>Front page to time, if it isn't the blog's (a site around the blog)<br><input type="text" class="k-textbox swHome" maxlength="300" placeholder="https://www.savewoodcreek.org/"></label>
		<label>Server<br><input type="text" class="k-textbox swServer" maxlength="60" placeholder="GA"></label>
		<label>Channel<br><select class="swChannel"><option value="early">early: takes a build first</option><option value="live" selected>live: takes promoted builds</option><option value="hold">hold: not updated for now</option></select></label>
		<label>Sites token <span class="swDim swTokenNote">(made on that site: Integrations, a new API token with Site status only)</span><br><input type="text" class="k-textbox swToken" maxlength="200" autocomplete="off" spellcheck="false"></label>
		<p class="swButtons">
			<button type="button" class="k-button k-primary swSave">Save</button>
			<button type="button" class="k-button swCancel">Cancel</button>
		</p>
	</div>

	<div class="swTable"><p class="swDim">Loading...</p></div>

	<h4>Memory by server</h4>
	<p class="swDim">The sites on a server share one Java heap, so the server's figure is exact. A site's own figure is what the heap grew by while it started, an estimate.</p>
	<div class="swServers"></div>

	<h4>Promoted builds</h4>
	<p class="swDim">The list of builds that live sites may take (releases.txt). With it, a site behind the newest promoted build shows at the top.</p>
	<p><input type="text" class="k-textbox swReleases" style="width: 100%; max-width: 34em" maxlength="300" placeholder="https://updates.galaxieblog.org/releases.txt">
		<button type="button" class="k-button swReleasesSave" style="margin-left: 6px">Save</button></p>
</cfif>
</div>
<cfif swMay and swOn>
<script>
	(function () {
		var root = $("##sw"), API = "#application.baseUrl#/api/Sites.cfc?method=", CSRF = "#csrfToken#", sites = [];
		function esc(v) { return $("<div>").text(v === undefined || v === null ? "" : String(v)).html(); }
		function when(v) { return v ? String(v).replace("T", " ").replace("Z", " UTC") : ""; }
		function show(text, good) { root.find(".swResult").attr("class", "swResult " + (good ? "k-notification-success" : "k-notification-error")).show().find("p").text(text); }
		function busy(message) { try { kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: message, icon: "k-ext-information" }); } catch (e) {} }
		function idle() { try { kendo.ui.ExtWaitDialog.hide(); } catch (e) {} }
		function post(method, data) { return $.ajax({ type: "post", url: API + method, dataType: "json", data: $.extend({ csrfToken: CSRF }, data || {}) }); }
		function failed() { idle(); show("The server could not be reached.", false); }
		function health(s) {
			var c = s.check || {}, st = c.status || {}, out = [];
			if (!c.checkedAt) { return '<span class="swDim">not checked yet</span>'; }
			if (!c.up) { out.push('<span class="swBad">Down</span>: ' + esc(c.problem) + (c.downSince ? '<br><span class="swDim">since ' + esc(when(c.downSince)) + '</span>' : '')); }
			else if (c.slow) { out.push('<span class="swWarn">Slow</span>: ' + esc(c.homeMs) + ' ms, usually ' + esc(c.usualMs) + ' ms'); }
			else { out.push('<span class="swGood">Up</span>, ' + esc(c.homeMs) + ' ms'); }
			if (c.behind) { out.push('<span class="swWarn">Behind</span> the newest promoted build, ' + esc(c.newest)); }
			if (c.statusProblem) { out.push('<span class="swWarn">Status:</span> ' + esc(c.statusProblem)); }
			if (st.startupError && st.startupErrorTime) { out.push('<span class="swDim">Last time it couldn\'t start: ' + esc(when(st.startupErrorTime)) + ', ' + esc(st.startupError) + '</span>'); }
			return out.join("<br>");
		}
		function render(state) {
			var html = "", i, s, c, st, srv, k;
			sites = state.sites || [];
			root.find(".swLastRun").text(state.lastRun ? "Last checked " + when(state.lastRun) + ". Checked every 5 minutes." : "Not checked yet.");
			root.find(".swReleases").val(state.releasesUrl || "");
			if (!sites.length) {
				root.find(".swTable").html('<blockquote class="k-notification-info"><p>No sites yet. Add each Galaxie site you look after, this one too. For the build, errors and memory, make a sites token on each site (Integrations, a new API token with only Site status) and paste it here. Without a token only the home page is checked.</p></blockquote>');
			} else {
				html = '<table class="swSites"><tr><th>Site</th><th>Health</th><th>Build</th><th>Errors, 24 hours</th><th>Memory</th><th></th></tr>';
				for (i = 0; i < sites.length; i++) {
					s = sites[i]; c = s.check || {}; st = c.status || {};
					html += '<tr><td><a href="' + esc(s.url) + '/" target="_blank" rel="noopener">' + esc(s.name) + '</a><br><span class="swDim">' + esc(s.server || "") + (s.server ? ", " : "") + esc(s.channel) + '</span></td>'
						+ '<td class="swHealth">' + health(s) + '</td>'
						+ '<td>' + (st.build ? esc(st.build) : '<span class="swDim">-</span>') + (st.version ? '<br><span class="swDim">Galaxie ' + esc(st.version) + (st.databaseVersion ? ', database ' + esc(st.databaseVersion) : '') + '</span>' : '') + (st.engine ? '<br><span class="swDim">' + esc(st.engine) + '</span>' : '') + '</td>'
						+ '<td>' + (c.checkedAt && st.build !== undefined ? '<span class="' + (st.errors24 > 20 ? 'swWarn' : '') + '">' + esc(st.errors24) + '</span>' + (st.latestError ? '<div class="swDim swError">Newest, ' + esc(when(st.latestErrorTime)) + ': ' + esc(st.latestError) + '</div>' : '') : '<span class="swDim">-</span>') + '</td>'
						+ '<td>' + (st.siteMB !== undefined && st.siteMB !== "" && +st.siteMB > 0 ? 'about ' + esc(st.siteMB) + ' MB' : '<span class="swDim">-</span>') + (st.serverUsedMB !== undefined && st.serverUsedMB !== "" ? '<br><span class="swDim">server ' + esc(st.serverUsedMB) + ' of ' + esc(st.serverMaxMB) + ' MB</span>' : '') + '</td>'
						+ '<td class="swActions"><button type="button" class="k-button swEdit" data-i="' + i + '">Edit</button><button type="button" class="k-button swRemove" data-i="' + i + '">Remove</button></td></tr>';
				}
				root.find(".swTable").html(html + '</table>');
			}
			html = "";
			for (k in (state.servers || {})) {
				srv = state.servers[k];
				html += '<li><b>' + esc(srv.name) + '</b>: ' + esc(srv.sites) + ' site' + (srv.sites == 1 ? '' : 's') + (srv.usedMB !== "" ? ', ' + esc(srv.usedMB) + ' of ' + esc(srv.maxMB) + ' MB in use, about ' + esc(srv.perSiteMB) + ' MB a site' : ', no figures yet (needs a sites token)') + '</li>';
			}
			root.find(".swServers").html(html ? "<ul>" + html + "</ul>" : '<p class="swDim">None yet.</p>');
		}
		function load() { return post("getState").then(function (r) { if (r && r.success) { render(r); } else { show((r && r.message) || "That didn't work.", false); } }, failed); }
		function form(s) {
			root.find(".swId").val(s ? s.id : ""); root.find(".swName").val(s ? s.name : ""); root.find(".swUrl").val(s ? s.url : ""); root.find(".swHome").val(s ? s.home : "");
			root.find(".swServer").val(s ? s.server : ""); root.find(".swChannel").val(s ? s.channel : "live"); root.find(".swToken").val("");
			root.find(".swTokenNote").text(s && s.hasToken ? "(a token is kept: leave this empty to keep it)" : "(made on that site: Integrations, a new API token with Site status only)");
			root.find(".swForm").show(); root.find(".swName").trigger("focus");
		}
		root.find(".swAdd").on("click", function () { form(null); });
		root.find(".swCancel").on("click", function () { root.find(".swForm").hide(); });
		root.on("click", ".swEdit", function () { form(sites[+$(this).attr("data-i")]); });
		root.on("click", ".swRemove", function () {
			var s = sites[+$(this).attr("data-i")];
			if (!s) { return; }
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Take " + s.name + " off the list?", message: "Its own blog isn't changed, and you can add it again.", icon: "k-ext-warning",
				width: "#application.kendoExtendedUiWindowWidth#", height: "215px" })).done(function (response) {
				if (response["button"] !== "Yes") { return; }
				busy("Removing " + s.name + "...");
				post("removeSite", { id: s.id }).then(function (r) { idle(); show(r.message, r.success); load(); }, failed);
			});
		});
		root.find(".swSave").on("click", function () {
			busy("Saving...");
			post("saveSite", { id: root.find(".swId").val(), name: root.find(".swName").val(), url: root.find(".swUrl").val(), home: root.find(".swHome").val(),
				server: root.find(".swServer").val(), channel: root.find(".swChannel").val(), token: root.find(".swToken").val() }).then(function (r) {
				idle(); show(r.message, r.success); if (r.success) { root.find(".swForm").hide(); root.find(".swToken").val(""); load(); }
			}, failed);
		});
		root.find(".swCheck").on("click", function () {
			var b = $(this).prop("disabled", true);
			busy("Checking every site. This takes a few seconds a site...");
			post("checkNow").then(function (r) { idle(); b.prop("disabled", false); show(r.message, r.success); load(); }, function () { b.prop("disabled", false); failed(); });
		});
		root.find(".swReleasesSave").on("click", function () {
			post("setReleasesUrl", { url: root.find(".swReleases").val() }).then(function (r) { show(r.message, r.success); }, failed);
		});
		load();
	})();
</script>
</cfif>
</cfoutput>
