<!--- Sites (window 151, multi-site management step 5, 2026-12-22; plan: "Galaxie multi-site management", Status page on GB). Every
Galaxie site on the list, on any server, with what its last check found: up and the home page's time, the build and database
version, errors in the last 24 hours and the newest one, and memory. Sites that are down, slow, behind the newest promoted build
or can't be read are at the top. The check runs every 5 minutes (api/sitesWatch.cfm) and the blog's email address gets one message
when a site goes down and one when it comes back. Administrators only. Off until an Administrator switches it on here (2026-12-24),
which writes sitesPage=yes in config/galaxie.ini.cfm; an empty list shows the first steps. See models/services/SitesWatch.cfc and api/Sites.cfc. --->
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
	#sw .swForm .swField { margin: 0 0 8px; }
	#sw .swForm .swField label { margin: 0; }
	#sw .swForm input[type=text] { width: 100%; max-width: 34em; }
	#sw .swResult { display: none; }
	#sw h4 { margin: 18px 0 6px; }
	#sw .swSteps li { margin: 0 0 12px; max-width: 48em; }
	#sw .swSteps .k-button { margin: 6px 8px 0 0; }
	#sw .swLink { background: none; border: 0; padding: 0; font: inherit; color: inherit; text-decoration: underline; cursor: pointer; }
	#sw .swOffLine { margin-top: 24px; }
	#sw .swError { max-width: 28em; overflow-wrap: anywhere; }
	/* A narrow window (700 pixels, 2026-12-22): the table scrolls sideways instead of squeezing Health, and the buttons stack. */
	#sw .swTable, #sw .swScroll { overflow-x: auto; }
	#sw .swUrl { overflow-wrap: anywhere; }
	#sw table.swKeyTable td { white-space: nowrap; }
	#sw .swKeyForm { display: none; max-width: 48em; }
	#sw .swKeyForm .swField { margin: 0 0 12px; }
	#sw .swKeySites label { display: block; margin: 2px 0; }
	#sw table.swSites td.swHealth { min-width: 14em; }
	#sw table.swSites td.swActions .k-button { display: block; margin: 0 0 6px; white-space: nowrap; }
</style>
<cfoutput>
<div id="sw">
<cfif not swMay>
	<blockquote class="k-notification-info"><p>The Sites window is for Administrators.</p></blockquote>
<cfelseif not swOn>
	<blockquote class="swSwitchResult" style="display: none"><p></p></blockquote>
	<p><label><input type="checkbox" class="swOnBox"> <b>Look after several Galaxie sites from this blog</b></label></p>
	<p class="swDim">Adds a status page for all your Galaxie sites, on any server, checked every 5 minutes, with an email when one goes down. Nothing changes on the other sites.</p>
	<p class="swButtons"><button type="button" class="k-button k-primary swOnSave">Save</button></p>
<cfelse>
	<p class="swButtons swTop">
		<button type="button" class="k-button k-primary swCheck"><i class="fontAwesomeIcon fas fa-sync"></i> Check now</button>
		<button type="button" class="k-button swAdd"><i class="fontAwesomeIcon fas fa-plus"></i> Add a site</button>
		<span class="swDim swLastRun"></span>
	</p>
	<blockquote class="swResult"><p></p></blockquote>

	<div class="swForm">
		<input type="hidden" class="swId" value="">
		<label>Name<br><input type="text" class="k-textbox swName" maxlength="60" placeholder="savewoodcreek"><br><span class="swDim">A short name: letters, digits, dots, dashes and underscores.</span></label>
		<label>The blog's address<br><input type="text" class="k-textbox swUrl" maxlength="300" placeholder="https://www.savewoodcreek.org/blog"></label>
		<label>Front page <span class="swDim">(only when the blog is part of a bigger site: the address of that site's front page, which is then the page that's checked)</span><br><input type="text" class="k-textbox swHome" maxlength="300" placeholder="https://www.savewoodcreek.org/"></label>
		<label>Server <span class="swDim">(any name you like for the server it's on, the same for every site there)</span><br><input type="text" class="k-textbox swServer" maxlength="60" placeholder="GA"></label>
		<div class="swField"><label for="swChannel">Channel</label><select id="swChannel" class="swChannel" style="width: 100%; max-width: 34em;"><option value="early">early: takes a build first</option><option value="live" selected>live: takes promoted builds</option><option value="hold">hold: not updated for now</option></select></div>
		<label>Sites token <span class="swDim swTokenNote">(optional: shows its build, errors and memory. Make it on that site: Admin, Integrations, a new API token with only Site status)</span><br><input type="text" class="k-textbox swToken" maxlength="200" autocomplete="off" spellcheck="false"></label>
		<label>Keys token <span class="swDim swKeysTokenNote"></span><br><input type="text" class="k-textbox swKeysToken" maxlength="200" autocomplete="off" spellcheck="false"></label>
		<p class="swButtons">
			<button type="button" class="k-button k-primary swSave">Save</button>
			<button type="button" class="k-button swCancel">Cancel</button>
		</p>
	</div>

	<div class="swTable"><p class="swDim">Loading...</p></div>

	<h4>Memory by server</h4>
	<p class="swDim">The sites on a server share its ColdFusion or Lucee memory, so the server's figure is exact. A site's own figure is an estimate: how much the memory grew while that site started.</p>
	<div class="swServers"></div>

	<h4>Servers and remote jobs</h4>
	<p class="swDim"><b>Optional.</b> Check, update or roll back your sites from here, instead of signing in to each server. The status page above works without it.</p>
	<p class="swDim">Each server runs a small program, its agent, that asks this blog every minute whether there's a job for it. Nothing happens until you allow it on that server, site by site, in its list of sites (the file <code>sites.conf</code>: <code>remote = check</code> lets a job only check a build, <code>remote = apply</code> also lets it update and roll back). A server applies only builds you've signed, and updating or rolling back asks you to confirm it's you. How to set it up: tools/release/README.md, Remote jobs.</p>
	<p><label>The build to check or apply <input type="text" class="k-textbox swJobTag" maxlength="60" placeholder="build-20261222c" style="width: 14em"></label></p>
	<div class="swAgents"><p class="swDim">Loading...</p></div>
	<p class="swButtons"><input type="text" class="k-textbox swAgentName" maxlength="40" placeholder="GA" style="width: 10em">
		<button type="button" class="k-button swAgentAdd"><i class="fontAwesomeIcon fas fa-plus"></i> Add a server</button></p>
	<div class="swAgentToken" style="display:none"><blockquote class="k-notification-warning"><p><b>Copy this token now</b>, it isn't shown again. It's the password that server's agent uses to ask this blog for jobs. Put it on that server like this (more in tools/release/README.md, Remote jobs):</p><pre class="swTokenText" style="white-space: pre-wrap; overflow-wrap: anywhere"></pre></blockquote></div>
	<div class="swFresh" style="display:none">
		<blockquote class="k-notification-warning"><p><b>Confirm it's you.</b> <span class="swFreshWhy">Applying a build or rolling back</span> needs a new code from your authenticator app, or your passkey, each time.</p>
		<p class="swNoStep" style="display:none"><b>You have no second step yet.</b> Set up an authenticator app or a passkey for your account first (your profile, Two-step sign-in), then try again.</p>
		<p><label>Code from your authenticator app<br><input type="text" class="k-textbox swCode" inputmode="numeric" autocomplete="one-time-code" maxlength="12" style="width: 10em"></label></p>
		<p class="swButtons"><button type="button" class="k-button swCodeButton">Confirm with the code</button><button type="button" class="k-button swKeyButton"><i class="fontAwesomeIcon fas fa-fingerprint"></i> Use a passkey</button><button type="button" class="k-button swFreshCancel">Cancel</button></p></blockquote>
	</div>
	<h4>Jobs</h4>
	<p class="swDim">What you've asked the servers to do, newest first, with what each one answered.</p>
	<div class="swJobs"></div>

	<h4 class="swKeysTitle">Keys</h4>
	<p class="swDim"><b>Optional.</b> See which keys each site has (maps, social media, sign-in and others), which sites share one, and replace a key on several sites at once. No site's keys are kept here, and a saved key can never be read back, only replaced.</p>
	<p class="swButtons"><button type="button" class="k-button swKeysShow"><i class="fontAwesomeIcon fas fa-key"></i> Show the keys</button><button type="button" class="k-button swKeysTest" style="display:none" title="Each site tries its keys, at most once every 5 minutes. Nothing is posted."><i class="fontAwesomeIcon fas fa-check"></i> Test the keys</button><button type="button" class="k-button swKeysReplace" style="display:none"><i class="fontAwesomeIcon fas fa-pen"></i> Replace a key</button></p>
	<div class="swKeys"></div>
	<div class="swForm swKeyForm">
		<div class="swField"><label for="swKeyPick">Key</label><input id="swKeyPick" class="swKeyPick" style="width: 100%; max-width: 34em;"><div class="swDim swKeyNote"></div></div>
		<label>The new key<br><input type="text" class="k-textbox swKeyValue" maxlength="1000" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false" style="width: 100%; max-width: 34em"></label>
		<div class="swField swKeySites"></div>
		<p class="swDim">The key goes to each site you tick and isn't kept here. A site tries the new key first, where there's a test, and keeps its old one if it doesn't work.</p>
		<p class="swQuick swWarn" style="display:none"></p>
		<p class="swButtons"><button type="button" class="k-button k-primary swKeySend">Send</button><button type="button" class="k-button swKeyCancel">Cancel</button></p>
	</div>
	<div class="swKeyResults"></div>
	<details class="swKeyHow"><summary>How a site allows key changes from here</summary>
		<p>To see a site's keys, its sites token is enough. To change them, that site has to agree first. It's off until you do both of these. This blog itself needs neither.</p>
		<ol>
			<li>On that site's server, put <code>acceptKeyChanges=yes</code> under <code>[sites]</code> in <code>config/galaxie.ini.cfm</code> (add the line <code>[sites]</code> if it isn't there).</li>
			<li>On that site, make a new API token (Admin, Integrations) with only <b>Keys</b>, working as an Administrator. Then press Edit on its row above and paste it as the Keys token. It ends after 90 days unless you choose otherwise.</li>
		</ol>
		<p>Take the line out, or revoke the token, and that site can't be changed from here any more.</p>
	</details>

	<h4>Promoted builds</h4>
	<p class="swDim"><b>Optional.</b> A promoted build is one that's ready for live sites. Give the address of the list of them (releases.txt), and a site that's behind the newest one is shown at the top.</p>
	<p><input type="text" class="k-textbox swReleases" style="width: 100%; max-width: 34em" maxlength="300" placeholder="https://updates.galaxieblog.org/releases.txt">
		<button type="button" class="k-button swReleasesSave" style="margin-left: 6px">Save</button></p>

	<p class="swOffLine"><button type="button" class="swLink swOff">Switch off</button></p>
	<blockquote class="k-notification-warning swOffAsk" style="display: none"><p><b>Switch off the Sites window?</b> The 5-minute check and its emails stop, and servers get no jobs from here. Your list is kept, and the other sites aren't changed.</p>
		<p class="swButtons"><button type="button" class="k-button swOffYes">Switch off</button><button type="button" class="k-button swOffNo">Cancel</button></p></blockquote>
	<blockquote class="swSwitchResult" style="display: none"><p></p></blockquote>
</cfif>
</div>
<cfif swMay>
<script>
	// On and off (2026-12-24): saved in config/galaxie.ini.cfm by api/Sites.cfc setEnabled, and then the window loads again.
	(function () {
		var root = $("##sw");
		function said(text) { root.find(".swSwitchResult").attr("class", "swSwitchResult k-notification-error").show().find("p").text(text); }
		function save(on) {
			var buttons = root.find(".swOnSave, .swOffYes").prop("disabled", true);
			$.ajax({ type: "post", url: "#application.baseUrl#/api/Sites.cfc?method=setEnabled", dataType: "json", data: { csrfToken: "#csrfToken#", on: on ? "yes" : "no" } }).then(function (r) {
				buttons.prop("disabled", false);
				if (r && r.success) { $("##sitesWindow").data("kendoWindow").refresh(); } else { said((r && r.message) || "That didn't work."); }
			}, function () { buttons.prop("disabled", false); said("The server could not be reached."); });
		}
		root.find(".swOnSave").on("click", function () { save(root.find(".swOnBox").prop("checked")); });
		root.find(".swOff").on("click", function () { root.find(".swOffAsk").show()[0].scrollIntoView({ block: "nearest" }); root.find(".swOffNo").trigger("focus"); });
		root.find(".swOffNo").on("click", function () { root.find(".swOffAsk").hide(); root.find(".swOff").trigger("focus"); });
		root.find(".swOffYes").on("click", function () { save(false); });
	})();
</script>
</cfif>
<cfif swMay and swOn>
<script>
	(function () {
		var root = $("##sw"), API = "#application.baseUrl#/api/Sites.cfc?method=", CSRF = "#csrfToken#", sites = [];
		var channel = root.find(".swChannel").kendoDropDownList().data("kendoDropDownList");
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
			root.find(".swLastRun").text((state.lastRun ? "Last checked " + when(state.lastRun) + "." : "Not checked yet.") + (state.taskOk ? " Checked every 5 minutes." : " The 5-minute check couldn't be scheduled on this server (see the error log), so only Check now runs it."))
				.toggleClass("swWarn", !state.taskOk);
			root.find(".swReleases").val(state.releasesUrl || "");
			root.find(".swTop").toggle(sites.length > 0);
			if (!sites.length) {
				root.find(".swTable").html('<h4>First steps</h4><ol class="swSteps">'
					+ '<li><b>Add this blog.</b><br><button type="button" class="k-button k-primary swAddThis">Add this blog</button></li>'
					+ '<li><b>Add your other Galaxie sites:</b> their address, and the server they\'re on (any name you like, e.g. GA).<br><button type="button" class="k-button swAdd">Add a site</button></li>'
					+ '<li><b>Optional:</b> for a site\'s build, errors and memory, make a "sites token" on that site (Admin, Integrations, a new API token with only Site status) and paste it into the site\'s row here (Edit). Without one, only its home page is checked.</li>'
					+ '<li><b>Optional:</b> to check, update or roll back sites from here, set up each server\'s agent (Servers and remote jobs, below). It stays off until that server allows it, and applies only builds you\'ve signed.</li></ol>');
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
			root.find(".swServer").val(s ? s.server : ""); channel.value(s ? s.channel : "live"); root.find(".swToken").val("");
			root.find(".swTokenNote").text(s && s.hasToken ? "(a token is kept: leave this empty to keep it)" : "(optional: shows its build, errors and memory. Make it on that site: Admin, Integrations, a new API token with only Site status)");
			root.find(".swKeysToken").val("");
			root.find(".swKeysTokenNote").text(s && s.hasKeysToken ? "(a token is kept: leave this empty to keep it)" : "(optional: lets you replace its keys from here. See Keys, below)");
			root.find(".swForm").not(".swKeyForm").show(); root.find(".swName").trigger("focus");
		}
		root.on("click", ".swAdd", function () { form(null); });
		root.on("click", ".swAddThis", function () {
			busy("Adding this blog...");
			post("addThisBlog").then(function (r) { idle(); show(r.message, r.success); load(); }, failed);
		});
		root.find(".swCancel").on("click", function () { root.find(".swForm").not(".swKeyForm").hide(); });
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
				server: root.find(".swServer").val(), channel: channel.value(), token: root.find(".swToken").val(), keysToken: root.find(".swKeysToken").val() }).then(function (r) {
				idle(); show(r.message, r.success); if (r.success) { root.find(".swForm").not(".swKeyForm").hide(); root.find(".swToken, .swKeysToken").val(""); load(); if (keyState) { loadKeys(""); } }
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
		// ---- Servers and remote jobs
		var agents = [], afterFresh = null;
		function fromB64url(v) { var t = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (t.length % 4) { t += "="; } var b = atob(t), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
		function toB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
		function renderAgents(r) {
			var html = "", i, j, a, st, jb;
			agents = r.agents || [];
			if (!agents.length) { html = '<p class="swDim">No servers yet. Give one a name below to get the token its agent needs.</p>'; }
			for (i = 0; i < agents.length; i++) {
				a = agents[i];
				html += '<div style="margin: 0 0 12px"><b>' + esc(a.server) + '</b> <span class="' + (a.late ? 'swWarn' : 'swDim') + '">' + (a.lastSeen ? 'last heard from ' + esc(when(a.lastSeen)) + (a.late ? ': more than 5 minutes ago' : '') : 'not heard from yet') + '</span>'
					+ ' <button type="button" class="k-button swAgentRemove" data-i="' + i + '">Remove</button>';
				if (a.sites && a.sites.length) {
					html += '<div class="swScroll"><table class="swSites"><tr><th>Site</th><th>Release</th><th>Channel</th><th>Remote jobs</th><th></th></tr>';
					for (j = 0; j < a.sites.length; j++) {
						st = a.sites[j];
						html += '<tr><td>' + esc(st.name) + '<br><span class="swDim swUrl">' + esc(st.url) + '</span></td><td>' + esc(st.release) + '</td><td>' + esc(st.channel) + '</td><td>' + (st.remote === "apply" ? "check, apply and roll back" : (st.remote === "check" ? "check only" : "off")) + '</td><td class="swActions">'
							+ (st.remote !== "off" ? '<button type="button" class="k-button swJob" data-i="' + i + '" data-site="' + esc(st.name) + '" data-action="check">Check a build</button>' : '<span class="swDim">off on that server</span>')
							+ (st.remote === "apply" ? '<button type="button" class="k-button swJob" data-i="' + i + '" data-site="' + esc(st.name) + '" data-action="apply">Apply a build</button><button type="button" class="k-button swJob" data-i="' + i + '" data-site="' + esc(st.name) + '" data-action="rollback">Roll back</button>' : '')
							+ '</td></tr>';
					}
					html += '</table></div>';
				}
				html += '</div>';
			}
			root.find(".swAgents").html(html);
			html = "";
			for (i = 0; i < (r.jobs || []).length && i < 20; i++) {
				jb = r.jobs[i];
				html += '<tr><td>' + esc(when(jb.at)) + '<br><span class="swDim">' + esc(jb.by) + '</span></td><td>' + esc(jb.server) + '</td><td>' + esc(jb.site) + '</td><td>' + esc(jb.action) + (jb.tag ? ' ' + esc(jb.tag) : '') + '</td><td><span class="' + (jb.status === "done" ? "swGood" : (jb.status === "failed" || jb.status === "refused" ? "swBad" : "swWarn")) + '">' + esc(jb.status) + '</span>'
					+ (jb.output ? '<details><summary class="swDim">output</summary><pre style="white-space: pre-wrap; max-height: 24em; overflow: auto">' + esc(jb.output) + '</pre></details>' : '') + '</td></tr>';
			}
			root.find(".swJobs").html(html ? '<div class="swScroll"><table class="swSites"><tr><th>When</th><th>Server</th><th>Site</th><th>Job</th><th>Result</th></tr>' + html + '</table></div>' : '<p class="swDim">None yet.</p>');
			root.find(".swCode").closest("p").toggle(!!r.hasCode); root.find(".swCodeButton").toggle(!!r.hasCode); root.find(".swKeyButton").toggle(!!r.hasPasskey && !!window.PublicKeyCredential);
			root.find(".swNoStep").toggle(!r.hasCode && !(r.hasPasskey && window.PublicKeyCredential));
		}
		function loadAgents() { return post("getAgents").then(function (r) { if (r && r.success) { renderAgents(r); } }, function () {}); }
		function queue(i, site, action, tag) {
			busy("Queueing the job...");
			post("queueJob", { agentId: agents[i].id, site: site, action: action, tag: tag || "" }).then(function (r) {
				idle();
				if (r && r.fresh) { askFresh(root.find(".swAgentToken"), "Applying a build or rolling back", function () { queue(i, site, action, tag); }); return; }
				show(r.message, r.success); loadAgents();
			}, failed);
		}
		// One box for both: it goes under what asked for it.
		function askFresh(after, why, go) {
			afterFresh = go; root.find(".swFreshWhy").text(why);
			root.find(".swFresh").insertAfter(after).show()[0].scrollIntoView({ block: "nearest" }); root.find(".swCode").trigger("focus");
		}
		function passedFresh(r) { idle(); if (r && r.success) { root.find(".swFresh").hide(); root.find(".swCode").val(""); if (afterFresh) { afterFresh(); afterFresh = null; } } else { show((r && r.message) || "That didn't work.", false); } }
		root.on("click", ".swJob", function () {
			var i = +$(this).attr("data-i"), site = $(this).attr("data-site"), action = $(this).attr("data-action"), tag = $.trim(root.find(".swJobTag").val());
			if (action !== "rollback" && !/^[A-Za-z0-9._-]+$/.test(tag)) { show("Type the build to check or apply first, such as build-20261222c.", false); root.find(".swJobTag").trigger("focus"); return; }
			queue(i, site, action, tag);
		});
		root.on("click", ".swAgentRemove", function () {
			var a = agents[+$(this).attr("data-i")];
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Remove " + a.server + "'s agent?", message: "Its token stops working at once, and its waiting jobs are dropped.", icon: "k-ext-warning",
				width: "#application.kendoExtendedUiWindowWidth#", height: "215px" })).done(function (response) {
				if (response["button"] !== "Yes") { return; }
				post("removeAgent", { id: a.id }).then(function (r) { show(r.message, r.success); loadAgents(); }, failed);
			});
		});
		root.find(".swAgentAdd").on("click", function () {
			post("addAgent", { server: root.find(".swAgentName").val() }).then(function (r) {
				show(r.message, r.success);
				if (r.success) {
					root.find(".swAgentName").val("");
					root.find(".swTokenText").text("Linux, in /root/galaxie-release/settings:\n  AGENT_URL=#encodeForJavaScript(application.blogHostUrl)#\n  AGENT_TOKEN=" + r.token
						+ "\n\nWindows, once, as the account the scheduled task runs as (it asks for the token and keeps it encrypted):\n  galaxie-release.ps1 agent-setup -AgentUrl #encodeForJavaScript(application.blogHostUrl)#");
					root.find(".swAgentToken").show();
					loadAgents();
				}
			}, failed);
		});
		root.find(".swFreshCancel").on("click", function () { afterFresh = null; root.find(".swFresh").hide(); });
		// ---- Keys
		var keyState = null, keyPick = root.find(".swKeyPick").kendoDropDownList({ dataTextField: "label", dataValueField: "id", optionLabel: { id: "", label: "Pick a key" }, dataSource: [], change: drawKeySites }).data("kendoDropDownList");
		function keySaid(text) { root.find(".swKeyResults").html($('<blockquote class="k-notification-error"></blockquote>').append($("<p></p>").text(text))); }
		function keyInfo(id) { return $.grep(keyState ? keyState.keys : [], function (k) { return k.id === id; })[0]; }
		function sharedWith(id, site) {
			var mine = (site.keys[id] || {}).fingerprint;
			return mine ? $.map(keyState.sites, function (s) { return s.id !== site.id && (s.keys[id] || {}).fingerprint === mine ? s.name : null; }) : [];
		}
		function keyCell(k, site) {
			var c = site.keys[k.id], same, out;
			if (!c) { return '<td class="swDim">not known</td>'; }
			if (c.state === "missing") { return '<td class="swDim">missing</td>'; }
			out = c.state === "failing" ? '<span class="swBad" title="' + esc(c.problem).replace(/"/g, "&quot;") + '">failing</span>' : '<span class="swGood"' + (c.testedAt ? ' title="Tested ' + esc(when(c.testedAt)) + '"' : '') + '>set</span>';
			out += c.shown ? '<br>' + esc(c.shown.replace(/^ID /, "")) : (c.ends ? ' ' + esc(c.ends) : '');
			same = sharedWith(k.id, site);
			if (same.length) { out += '<br><span class="swWarn" title="' + esc(same.join(", ")).replace(/"/g, "&quot;") + '">same as ' + esc(same.slice(0, 2).join(", ")) + (same.length > 2 ? " and " + (same.length - 2) + " more" : "") + '</span>'; }
			return '<td>' + out + '</td>';
		}
		function drawKeys() {
			var used = [], unused = [], html;
			$.each(keyState.keys, function (i, k) {
				($.grep(keyState.sites, function (s) { return s.keys[k.id] && s.keys[k.id].state !== "missing"; }).length ? used : unused).push(k);
			});
			html = '<div class="swScroll"><table class="swSites swKeyTable"><tr><th>Site</th>' + $.map(used, function (k) { return '<th>' + esc(k.label) + '</th>'; }).join("") + (used.length ? '' : '<th></th>') + '</tr>';
			$.each(keyState.sites, function (i, s) {
				html += '<tr><td>' + esc(s.name) + (s.thisBlog && s.name !== "This blog" ? '<br><span class="swDim">this blog</span>' : '') + (s.note ? '<br><span class="swDim">' + esc(s.note) + '</span>' : '') + '</td>'
					+ (s.problem ? '<td colspan="' + Math.max(1, used.length) + '"><span class="swWarn">' + esc(s.problem) + '</span></td>' : (used.length ? $.map(used, function (k) { return keyCell(k, s); }).join("") : '<td class="swDim">no keys yet</td>')) + '</tr>';
			});
			html += '</table></div>';
			if (unused.length) { html += '<p class="swDim">Not set on any site: ' + esc($.map(unused, function (k) { return k.label; }).join(", ")) + '.</p>'; }
			root.find(".swKeys").html(html);
			root.find(".swKeysTest, .swKeysReplace").show();
			root.find(".swQuick").toggle(!!keyState.quickUntil).text(keyState.quickUntil ? "Quick mode is on until " + keyState.quickUntil + ", so Send won't ask for a code or passkey. That uses it up, for approving an update too." : "");
		}
		function drawKeySites() {
			var id = keyPick.value(), k = keyInfo(id), box = root.find(".swKeySites").empty(), note = root.find(".swKeyNote").text("");
			if (!k) { return; }
			note.text(k.test ? "Each site tries the new key before it saves it." : "There's no test for this key, so it's saved as you paste it. Try it on each site afterwards.");
			box.append("<b>Sites</b>");
			$.each(keyState.sites, function (i, s) {
				var c = s.keys[id] || {};
				box.append($("<label></label>").append($('<input type="checkbox" class="swKeySite">').val(s.id).prop("disabled", !s.mayChange), " ", document.createTextNode(s.name),
					$('<span class="swDim"></span>').text(s.mayChange ? (c.state && c.state !== "missing" ? ": now " + (c.ends || c.state) : ": has none yet") : ": " + s.whyNot)));
			});
		}
		function loadKeys(test) {
			busy(test ? "Each site is testing its keys. This can take a minute..." : "Asking each site...");
			return post("getKeys", { test: test }).then(function (r) {
				idle();
				if (!r || !r.success) { keySaid((r && r.message) || "That didn't work."); return; }
				var picked = keyPick.value();
				keyState = r; drawKeys();
				keyPick.setDataSource($.grep(r.keys, function (k) { return k.replace; })); keyPick.value(picked); drawKeySites();
			}, failed);
		}
		function sendKey(id, value, ids) {
			busy("Sending the key to each site...");
			post("replaceKey", { key: id, newKey: value, siteIds: ids }).then(function (r) {
				idle();
				if (r && r.fresh) { askFresh(root.find(".swKeyForm"), "Replacing a key", function () { sendKey(id, value, ids); }); return; }
				if (!r || !r.results) { keySaid((r && r.message) || "That didn't work."); return; }
				root.find(".swKeyValue").val(""); root.find(".swKeyForm").hide();
				var list = $("<ul></ul>");
				$.each(r.results, function (i, x) { list.append($("<li></li>").append($("<b></b>").text(x.name), ": ", $("<span></span>").addClass(x.success ? "swGood" : "swBad").text(x.success ? (x.result === "tested" ? "replaced and tested" : "saved") : (x.result === "kept" ? "old key kept" : "not replaced")), ". ", document.createTextNode(x.message))); });
				root.find(".swKeyResults").empty().append($("<blockquote></blockquote>").addClass(r.success ? "k-notification-success" : "k-notification-warning").append($("<p></p>").append($("<b></b>").text(r.message)), list));
				loadKeys("");
			}, function () { idle(); keySaid("The server could not be reached, or it took too long. Press Show the keys to see which sites have the new key."); });
		}
		root.find(".swKeysShow").on("click", function () { root.find(".swKeyResults").empty(); loadKeys(""); });
		root.find(".swKeysTest").on("click", function () { root.find(".swKeyResults").empty(); loadKeys("yes"); });
		root.find(".swKeysReplace").on("click", function () { root.find(".swKeyForm").show()[0].scrollIntoView({ block: "nearest" }); });
		root.find(".swKeyCancel").on("click", function () { afterFresh = null; root.find(".swFresh, .swKeyForm").hide(); root.find(".swKeyValue").val(""); });
		root.find(".swKeySend").on("click", function () {
			var ids = root.find(".swKeySite:checked").map(function () { return this.value; }).get().join(","), value = $.trim(root.find(".swKeyValue").val());
			root.find(".swKeyResults").empty();
			if (!keyPick.value()) { keySaid("Pick the key to replace."); return; }
			if (!value) { keySaid("Paste the new key first."); return; }
			if (!ids) { keySaid("Tick at least one site."); return; }
			sendKey(keyPick.value(), value, ids);
		});
		root.find(".swCodeButton").on("click", function () { busy("Checking the code..."); post("freshCode", { code: root.find(".swCode").val() }).then(passedFresh, failed); });
		root.find(".swCode").on("keydown", function (ev) { if (ev.key === "Enter") { root.find(".swCodeButton").trigger("click"); } });
		root.find(".swKeyButton").on("click", function () {
			post("freshPasskeyOptions", {}).then(function (r) {
				if (!r || !r.success) { throw new Error((r && r.message) || "No passkey."); }
				var o = r.options;
				return navigator.credentials.get({ publicKey: { challenge: fromB64url(o.challenge), rpId: o.rpId, timeout: o.timeout, userVerification: "preferred",
					allowCredentials: (o.allowCredentials || []).map(function (id) { return { type: "public-key", id: fromB64url(id) }; }) } });
			}).then(function (cred) {
				busy("Checking the passkey...");
				return post("freshPasskey", { credential: JSON.stringify({ id: cred.id, clientDataJSON: toB64url(cred.response.clientDataJSON),
					authenticatorData: toB64url(cred.response.authenticatorData), signature: toB64url(cred.response.signature) }) });
			}).then(passedFresh, function (ex) { idle(); show(ex && ex.name === "NotAllowedError" ? "The passkey wasn't used." : ((ex && ex.message) || "The passkey didn't work."), false); });
		});
		load();
		loadAgents();
		// While the window is open, the jobs and agents refresh every 20 seconds.
		var swTimer = setInterval(function () { if (!document.body.contains(root[0])) { clearInterval(swTimer); return; } loadAgents(); }, 20000);
	})();
</script>
</cfif>
</cfoutput>
