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
	#sw .swForm .swField { margin: 0 0 8px; }
	#sw .swForm .swField label { margin: 0; }
	#sw .swForm input[type=text] { width: 100%; max-width: 34em; }
	#sw .swResult { display: none; }
	#sw h4 { margin: 18px 0 6px; }
	#sw .swError { max-width: 28em; overflow-wrap: anywhere; }
	/* A narrow window (700 pixels, 2026-12-22): the table scrolls sideways instead of squeezing Health, and the buttons stack. */
	#sw .swTable, #sw .swScroll { overflow-x: auto; }
	#sw .swUrl { overflow-wrap: anywhere; }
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
		<div class="swField"><label for="swChannel">Channel</label><select id="swChannel" class="swChannel" style="width: 100%; max-width: 34em;"><option value="early">early: takes a build first</option><option value="live" selected>live: takes promoted builds</option><option value="hold">hold: not updated for now</option></select></div>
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

	<h4>Servers and remote jobs</h4>
	<p class="swDim">A server with an agent (<code>galaxie-release agent</code>, every minute) fetches jobs from here: check a site, apply a build, or roll back. Each server decides what a job may do for each site (<code>remote = off</code>, <code>check</code> or <code>apply</code> in its sites.conf) and applies only a build signed with your key. Applying and rolling back ask you to confirm it's you.</p>
	<p><label>Build for Check a build and Apply a build <input type="text" class="k-textbox swJobTag" maxlength="60" placeholder="build-20261222c" style="width: 14em"></label></p>
	<div class="swAgents"><p class="swDim">Loading...</p></div>
	<p class="swButtons"><input type="text" class="k-textbox swAgentName" maxlength="40" placeholder="GA" style="width: 10em">
		<button type="button" class="k-button swAgentAdd"><i class="fontAwesomeIcon fas fa-plus"></i> Add a server's agent</button></p>
	<div class="swAgentToken" style="display:none"><blockquote class="k-notification-warning"><p><b>Copy this token now</b>, it isn't shown again. On that server (tools/release/README.md, Remote jobs):</p><pre class="swTokenText" style="white-space: pre-wrap; overflow-wrap: anywhere"></pre></blockquote></div>
	<div class="swFresh" style="display:none">
		<blockquote class="k-notification-warning"><p><b>Confirm it's you.</b> Applying a build or rolling back on a server needs a fresh second step.</p>
		<p class="swNoStep" style="display:none"><b>You have no second step yet.</b> Set up an authenticator app or a passkey for your account first (your profile, Two-step sign-in), then try again.</p>
		<p><label>Code from your authenticator app<br><input type="text" class="k-textbox swCode" inputmode="numeric" autocomplete="one-time-code" maxlength="12" style="width: 10em"></label></p>
		<p class="swButtons"><button type="button" class="k-button swCodeButton">Confirm with the code</button><button type="button" class="k-button swKeyButton"><i class="fontAwesomeIcon fas fa-fingerprint"></i> Use a passkey</button><button type="button" class="k-button swFreshCancel">Cancel</button></p></blockquote>
	</div>
	<h4>Jobs</h4>
	<div class="swJobs"></div>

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
			root.find(".swServer").val(s ? s.server : ""); channel.value(s ? s.channel : "live"); root.find(".swToken").val("");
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
				server: root.find(".swServer").val(), channel: channel.value(), token: root.find(".swToken").val() }).then(function (r) {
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
		// ---- Servers and remote jobs
		var agents = [], afterFresh = null;
		function fromB64url(v) { var t = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (t.length % 4) { t += "="; } var b = atob(t), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
		function toB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
		function renderAgents(r) {
			var html = "", i, j, a, st, jb;
			agents = r.agents || [];
			if (!agents.length) { html = '<p class="swDim">No agents yet.</p>'; }
			for (i = 0; i < agents.length; i++) {
				a = agents[i];
				html += '<div style="margin: 0 0 12px"><b>' + esc(a.server) + '</b> <span class="' + (a.late ? 'swWarn' : 'swDim') + '">' + (a.lastSeen ? 'last heard from ' + esc(when(a.lastSeen)) + (a.late ? ': more than 5 minutes ago' : '') : 'not heard from yet') + '</span>'
					+ ' <button type="button" class="k-button swAgentRemove" data-i="' + i + '">Remove</button>';
				if (a.sites && a.sites.length) {
					html += '<div class="swScroll"><table class="swSites"><tr><th>Site</th><th>Release</th><th>Channel</th><th>Remote jobs</th><th></th></tr>';
					for (j = 0; j < a.sites.length; j++) {
						st = a.sites[j];
						html += '<tr><td>' + esc(st.name) + '<br><span class="swDim swUrl">' + esc(st.url) + '</span></td><td>' + esc(st.release) + '</td><td>' + esc(st.channel) + '</td><td>' + esc(st.remote) + '</td><td class="swActions">'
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
				if (r && r.fresh) { afterFresh = function () { queue(i, site, action, tag); }; root.find(".swFresh").show(); root.find(".swCode").trigger("focus"); return; }
				show(r.message, r.success); loadAgents();
			}, failed);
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
