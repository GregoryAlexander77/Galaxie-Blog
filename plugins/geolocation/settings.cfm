<!--- Visitor locations: its card in Integrations (window 133), after the Fediverse (2026-12-16). Like the other plugins' settings.cfm,
it writes table rows only (in a tbody, #geoSettings), each section's <tr> with a data-ig name for Integrations' recolor(). It finds
plugin (this plugin's PluginContext) and csrfToken, and talks to Plugin.cfc adminAction through api/Plugins.cfc pluginAction. --->
<cfif not structKeyExists(variables, "plugin") or not isObject(variables.plugin)><cfexit method="exitTemplate"></cfif>
<cfsilent>
<cfscript>
	geoInstance = application.blog.plugins.getSettingsInstance(plugin.getName());
	geoInstance.setPlugin(plugin);
	geoStatus = geoInstance.getStatus();
	// Whether they may open Files (2026-12-16): its button is left out when their role doesn't include it.
	geoFiles = application.blog.users.windowOpens(137);
	geoClass = HtmlUtilsObj.getKendoClass('');
	geoSize = geoStatus.bytes gt 0 ? numberFormat(geoStatus.bytes / 1048576, "0.0") & " MB" : "";
</cfscript>
</cfsilent>
<style>
	/* What to keep (owner, 2026-12-16: "alternating colors and dividers"): one row a choice, with the tint and line of Integrations' lists. */
	#geoSettings .geoRow { max-width: 95%; padding: 8px; border-top: 1px solid rgba(128,128,128,.25); }
	#geoSettings .geoRow:first-child { border-top: none; }
	#geoSettings .geoRow:nth-child(odd) { background-image: linear-gradient(rgba(128,128,128,.07), rgba(128,128,128,.07)); }
	/* From the text's color where the browser can: gray on a dark theme's gray hardly shows. */
	@supports (color: color-mix(in srgb, currentColor 6%, transparent)) {
		#geoSettings .geoRow { border-top-color: color-mix(in srgb, currentColor 22%, transparent); }
		#geoSettings .geoRow:nth-child(odd) { background-image: linear-gradient(color-mix(in srgb, currentColor 6%, transparent), color-mix(in srgb, currentColor 6%, transparent)); }
	}
	#geoSettings .geoChoice { display: grid; grid-template-columns: auto 1fr; column-gap: 8px; row-gap: 2px; align-items: start; margin: 4px 0; }
	#geoSettings .geoChoice .k-form-hint { grid-column: 2; margin: 0; }
	#geoSettings .geoButtons { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
	#geoSettings .geoFacts { margin: 6px 0 0; padding-left: 18px; }
	#geoSettings .geoFacts li { margin: 3px 0; word-break: break-word; }
	#geoSettings .geoError { color: #c0392b; }
	/* The download's progress (owner, 2026-12-16). Kendo's ProgressBar is in Kendo Core but not in the admin's small bundle, so this is its
	   look only: its classes take the theme's colors, without another script to load. */
	#geoSettings .geoProgress { display: none; margin: 12px 0 4px; max-width: 95%; }
	#geoSettings .geoBar { display: block; position: relative; width: 100%; height: 14px; box-sizing: border-box; overflow: hidden; border: 1px solid rgba(128,128,128,.5); border-radius: 4px; }
	#geoSettings .geoBar > div { position: absolute; left: 0; top: 0; bottom: 0; width: 0; height: 100%; border: 0; border-radius: 0; transition: width .4s; }
	#geoSettings .geoProgressText { margin-top: 6px; }
</style>
<cfoutput>
<tbody id="geoSettings">
	<tr data-ig="geo"><td colspan="2" class="#geoClass#">
		<h4 class="adminBlockHeading">Visitor locations</h4>
		<p>The country, region and city each visitor comes from, looked up on your own server in the free DB-IP Lite database. No visitor's
		address is sent anywhere, and each address is looked up once, so pages don't get slower. <a href="#geoStatus.helpUrl#" target="_blank" rel="noopener">Learn more</a></p>
		<ul class="geoFacts">
			<cfif len(geoStatus.file)>
			<li id="geoInUse">In use: <strong>#encodeForHtml(geoStatus.file)#</strong><cfif len(geoSize)> (#geoSize#)</cfif></li>
			<cfelse>
			<li id="geoInUse"><strong>No database yet.</strong><cfif not geoStatus.updating> Press Update now<cfif geoFiles>, or upload the file in the File Manager</cfif>.</cfif></li>
			</cfif>
			<cfif len(geoStatus.lastResult)><li class="geoLast">#encodeForHtml(geoStatus.lastResult)#</li></cfif>
			<cfif len(geoStatus.lastError) and not geoStatus.updating><li class="geoLast geoError">#encodeForHtml(geoStatus.lastError)#</li></cfif>
			<li>Kept in #encodeForHtml(geoStatus.folder)#</li>
			<cfif not geoStatus.inboxReady><li class="geoError">The server can't make the folder #encodeForHtml(geoStatus.inbox)#, so a file can't be uploaded there. Downloads don't need it.</li></cfif>
			<cfif geoStatus.placesWaiting><li class="geoError">Some places were saved with a question mark instead of a letter, and the blog's database can't keep those letters yet. They're looked up again by themselves when it can. With SQL Server on Adobe ColdFusion, turn on "Enable High ASCII characters and Unicode" in the datasource's advanced settings.</li></cfif>
			<cfif not geoStatus.timersRunning><li>The blog's timers aren't running on a schedule, so the daily check waits for the next page view.</li></cfif>
		</ul>
		<div class="geoProgress" id="geoProgress">
			<div class="k-progressbar k-progressbar-horizontal geoBar" role="progressbar" aria-label="Download" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><div class="k-state-selected k-selected"></div></div>
			<div class="geoProgressText" role="status"></div>
		</div>
		<div class="geoButtons igEndButtons">
			<button type="button" class="k-button normalFontWeight" id="geoUpdate" title="Download this month's file from DB-IP">Update now</button>
			<cfif geoFiles><button type="button" class="k-button normalFontWeight" id="geoFiles" title="Open the File Manager at #encodeForHtmlAttribute(geoStatus.inbox)#">Upload it in File Manager</button></cfif>
			<button type="button" class="k-button normalFontWeight" id="geoCheck" title="Use a file you uploaded in the File Manager now">Check the file</button>
		</div>
		<p class="k-form-hint">Can't download from your server? Get the MMDB file of <a href="https://db-ip.com/db/download/ip-to-city-lite" target="_blank" rel="noopener">IP to City Lite</a>
		(or IP to Country Lite) from DB-IP, then <cfif geoFiles>upload the .mmdb.gz or .mmdb file to #encodeForHtml(geoStatus.inbox)# with the File Manager. It's a data
		file, so it works with code uploads off.<cfelse>ask someone who can open the File Manager to upload the .mmdb.gz or .mmdb file to
		#encodeForHtml(geoStatus.inbox)#.</cfif> If your server won't take a file that large (the City file is about 60 MB), copy it to that folder
		over FTP or Remote Desktop, then press Check the file.</p>
		<div id="geoResult"></div>
	</td></tr>
	<cfset geoClass = HtmlUtilsObj.getKendoClass(geoClass)>
	<tr data-ig="geoopts"><td colspan="2" class="#geoClass#">
		<h4 class="adminBlockHeading">What to keep</h4>
		<div class="geoRows">
		<div class="geoRow">
			<label class="geoChoice"><input type="radio" class="k-radio" name="geoEdition" value="city"<cfif geoStatus.edition eq "city"> checked</cfif>><span>City Lite database</span><span class="k-form-hint">About 120 MB on disk. Country, region and city.</span></label>
			<label class="geoChoice"><input type="radio" class="k-radio" name="geoEdition" value="country"<cfif geoStatus.edition eq "country"> checked</cfif>><span>Country Lite database</span><span class="k-form-hint">Under 10 MB. The country only.</span></label>
		</div>
		<div class="geoRow">
			<label class="geoChoice"><input type="radio" class="k-radio" name="geoKeep" value="city"<cfif geoStatus.keep eq "city"> checked</cfif>><span>Keep the country, region and city</span></label>
			<label class="geoChoice"><input type="radio" class="k-radio" name="geoKeep" value="country"<cfif geoStatus.keep eq "country"> checked</cfif>><span>Keep the country only</span></label>
		</div>
		<div class="geoRow">
			<label class="geoChoice"><input type="checkbox" class="k-checkbox" id="geoCoordinates"<cfif geoStatus.coordinates> checked</cfif>><span>Save coordinates too</span><span class="k-form-hint">The approximate centre of the city or region, for maps. Not where the visitor is. Turning it off removes the saved ones.</span></label>
		</div>
		<div class="geoRow">
			<label class="geoChoice"><input type="checkbox" class="k-checkbox" id="geoAutoUpdate"<cfif geoStatus.autoUpdate> checked</cfif>><span>Check for a new month's file every day</span><span class="k-form-hint">DB-IP puts out a new file each month. Only a new file is downloaded.</span></label>
		</div>
		</div>
		<div class="geoButtons igEndButtons">
			<button type="button" class="k-button k-primary normalFontWeight" id="geoSave">Save</button>
		</div>
		<div id="geoSaveResult"></div>
	</td></tr>
	<cfset geoClass = HtmlUtilsObj.getKendoClass(geoClass)>
	<tr data-ig="geopast"><td colspan="2" class="#geoClass#">
		<h4 class="adminBlockHeading">Visitors you already have</h4>
		<p id="geoCounts">#numberFormat(geoStatus.withLocation)# address<cfif geoStatus.withLocation neq 1>es</cfif> with a location &middot;
		#numberFormat(geoStatus.withoutLocation)# never looked up.</p>
		<!--- Look up past visitors' progress (2026-12-17), with the download's look. --->
		<div class="geoProgress" id="geoPastProgress">
			<div class="k-progressbar k-progressbar-horizontal geoBar" role="progressbar" aria-label="Past visitors looked up" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><div class="k-state-selected k-selected"></div></div>
			<div class="geoProgressText" role="status"></div>
			<div class="k-form-hint geoPastNote"></div>
		</div>
		<div class="geoButtons igEndButtons">
			<button type="button" class="k-button normalFontWeight" id="geoBackfill" data-none="#(geoStatus.withoutLocation and not geoStatus.backfill) ? 0 : 1#"<cfif geoStatus.backfill or not geoStatus.withoutLocation or not len(geoStatus.file)> disabled</cfif>>Look up past visitors</button>
			<button type="button" class="k-button normalFontWeight" id="geoClear"<cfif not geoStatus.withLocation> disabled</cfif>>Remove all locations</button>
		</div>
		<div id="geoPastResult"></div>
		<p class="k-form-hint" style="margin-top: 10px"><a href="#geoStatus.credit.url#" target="_blank" rel="noopener">#encodeForHtml(geoStatus.credit.text)#</a>.
		DB-IP Lite is free under the Creative Commons Attribution 4.0 license, which asks for this link wherever the locations are shown.</p>
	</td></tr>
</tbody>
</cfoutput>
<script>
(function () {
	function send(action, data, done) {
		jQuery.post("<cfoutput>#application.baseUrl#</cfoutput>/api/Plugins.cfc?method=pluginAction", {
			csrfToken: "<cfoutput>#csrfToken#</cfoutput>", name: "geolocation", action: action, data: JSON.stringify(data || {})
		}, function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
			done(r || {});
		}).fail(function () { done({ success: false, message: "The server didn't answer. Please try again." }); });
	}
	function show(where, ok, message) {
		$(where).empty().append($("<blockquote></blockquote>").addClass(ok ? "k-notification-success" : "k-notification-error").append($("<p></p>").text(message || (ok ? "Done." : "Please try again."))));
	}
	function busy(button, on, text) {
		if (on) { button.data("words", button.text()).text(text || button.text()); } else if (button.data("words")) { button.text(button.data("words")); }
		button.prop("disabled", on);
	}
	// The download's progress (2026-12-16): asked for every second while one runs, until it's done, has failed or looks stuck.
	var watching = false, misses = 0;
	function mb(bytes) { return (bytes / 1048576).toFixed(1); }
	function watch() {
		if (watching) { return; }
		watching = true; misses = 0;
		$("#geoUpdate").prop("disabled", true); $("#geoResult").empty();
		ask("progress");
	}
	function ask(action) {
		send(action, {}, function (r) {
			if (!document.getElementById("geoProgress")) { watching = false; return; }	// the window was closed
			if (!r.progress) {
				// The plugin's own answer (it's off, signed out), or no answer: a few tries, then say so.
				if (++misses < 5) { setTimeout(function () { ask("progress"); }, 2000); return; }
				finish(false, r.message);
				return;
			}
			misses = 0;
			paint(r.progress);
		});
	}
	function paint(p) {
		var percent = p.total > 0 ? Math.min(100, Math.floor(p.bytes * 100 / p.total)) : 0, words = "Connecting to DB-IP...";
		if (p.stage === "stuck") { finish(false, p.message); return; }
		if (p.stage === "failed") { finish(false, p.message); return; }
		if (!p.running) {
			if (p.file) {
				$("#geoInUse").empty().append(document.createTextNode("In use: "), $("<strong></strong>").text(p.file), document.createTextNode(" (" + mb(p.size) + " MB)"));
				$("#geoBackfill").prop("disabled", $("#geoBackfill").attr("data-none") === "1");
			}
			$("#geoSettings .geoLast").remove();
			finish(true, p.message);
			return;
		}
		if (p.stage === "downloading") { words = p.total > 0 ? "Downloading: " + percent + "% (" + mb(p.bytes) + " of " + mb(p.total) + " MB)" : "Downloading: " + mb(p.bytes) + " MB so far"; }
		if (p.stage === "unpacking") { words = "Downloaded. Unpacking..."; percent = 100; }
		if (p.stage === "testing") { words = "Unpacked. Testing the new file..."; percent = 100; }
		$("#geoProgress").show().find(".geoBar").attr("aria-valuenow", percent).children().css("width", percent + "%");
		$("#geoProgress .geoProgressText").text(words);
		setTimeout(function () { ask("progress"); }, 1000);
	}
	function finish(ok, message) {
		watching = false;
		$("#geoProgress").hide();
		$("#geoUpdate").prop("disabled", false);
		show("#geoResult", ok, message);
	}
	$("#geoUpdate").on("click", function () {
		if (watching) { return; }
		watching = true; misses = 0;
		$(this).prop("disabled", true); $("#geoResult").empty(); $("#geoSettings .geoLast.geoError").remove();
		ask("update");
	});
	<cfif geoStatus.updating>watch();</cfif>
	$("#geoFiles").on("click", function () {
		try { createAdminInterfaceWindow(137, "plugins/geolocation/data"); } catch (e) { show("#geoResult", false, "Open Tools, File Manager, and go to plugins/geolocation/data."); }
	});
	$("#geoCheck").on("click", function () {
		var button = $(this);
		busy(button, true, "Checking...");
		send("check", {}, function (r) { busy(button, false); show("#geoResult", r.success, r.message); });
	});
	$("#geoSave").on("click", function () {
		var button = $(this), data = {
			edition: $("input[name=geoEdition]:checked").val(), keep: $("input[name=geoKeep]:checked").val(),
			coordinates: $("#geoCoordinates").prop("checked"), autoUpdate: $("#geoAutoUpdate").prop("checked")
		};
		busy(button, true, "Saving...");
		send("save", data, function (r) {
			busy(button, false);
			show("#geoSaveResult", r.success, r.message);
			if (r.success) { galaxieNotify("Visitor locations", r.message || "Saved.", "info"); }
			if (r.downloading) { watch(); }
		});
	});
	$("#geoBackfill").on("click", function () {
		var button = $(this);
		busy(button, true, "Starting...");
		$("#geoPastResult").empty();
		send("backfill", {}, function (r) {
			busy(button, false);
			if (!r.past) { show("#geoPastResult", false, r.message); return; }
			pastMisses = 0;
			paintPast(r.past);
		});
	});
	// Look up past visitors' progress (2026-12-17): the minute timer does a batch at a time, and this asks every 3 seconds how far it is.
	var pastTimer = 0, pastMisses = 0;
	function count(n) { return Number(n || 0).toLocaleString("en-US"); }
	function about(seconds) {
		var minutes = Math.ceil(seconds / 60);
		if (minutes <= 1) { return "about a minute left"; }
		return minutes < 90 ? "about " + minutes + " minutes left" : "about " + (minutes / 60).toFixed(1).replace(".0", "") + " hours left";
	}
	function askPast() {
		send("past", {}, function (r) {
			if (!document.getElementById("geoPastProgress")) { return; }	// the window was closed
			if (!r.past) {
				if (++pastMisses < 5) { pastTimer = setTimeout(askPast, 3000); return; }
				$("#geoPastProgress").hide();
				show("#geoPastResult", false, r.message);
				return;
			}
			pastMisses = 0;
			paintPast(r.past, true);
		});
	}
	function paintPast(p, watched) {
		var percent = p.total > 0 ? Math.min(100, Math.floor(p.done * 100 / p.total)) : 0, note = "";
		clearTimeout(pastTimer);
		$("#geoCounts").text(count(p.withLocation) + (p.withLocation === 1 ? " address" : " addresses") + " with a location \u00b7 " + count(p.remaining) + " never looked up.");
		$("#geoBackfill").attr("data-none", p.remaining > 0 && !p.running ? "0" : "1").prop("disabled", p.running || !(p.remaining > 0));
		$("#geoClear").prop("disabled", !(p.withLocation > 0));
		if (!p.running || !(p.remaining > 0)) {
			$("#geoPastProgress").hide();
			if (p.remaining > 0) { if (watched) { show("#geoPastResult", false, "Stopped. " + count(p.remaining) + " were never looked up."); } }
			else { show("#geoPastResult", true, "Done. Every past visitor has been looked up."); }
			return;
		}
		if (p.error) { note = "The last try didn't work: " + p.error; }
		else if (p.late) { note = "The blog's minute timer isn't running, so the next " + count(Math.min(p.batch, p.remaining)) + " start when a page is viewed, about every 3 minutes."; }
		else { note = "The next " + count(Math.min(p.batch, p.remaining)) + " start " + (p.nextIn > 5 ? "in about " + Math.ceil(p.nextIn / 5) * 5 + " seconds" : "in a moment") + ". You can close this window: it goes on by itself."; }
		$("#geoPastProgress").show().find(".geoBar").attr("aria-valuenow", percent).children().css("width", percent + "%");
		$("#geoPastProgress .geoProgressText").text("Looked up " + count(p.done) + " of " + count(p.total) + " (" + percent + "%), " + about(p.secondsLeft));
		$("#geoPastProgress .geoPastNote").text(note);
		pastTimer = setTimeout(askPast, 3000);
	}
	<cfif geoStatus.backfill>askPast();</cfif>
	$("#geoClear").on("click", function () {
		var button = $(this);
		if (button.data("sure") !== true) { button.data("sure", true).text("Press again to remove them all"); return; }
		busy(button, true, "Removing...");
		send("clear", {}, function (r) { busy(button, false); button.data("sure", false).text("Remove all locations"); if (r.past) { paintPast(r.past); } show("#geoPastResult", r.success, r.message); });
	});
})();
</script>
