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
	#geoSettings .geoRow { margin: 0 0 12px; max-width: 95%; }
	#geoSettings .geoChoice { display: grid; grid-template-columns: auto 1fr; column-gap: 8px; row-gap: 2px; align-items: start; margin: 4px 0; }
	#geoSettings .geoChoice .k-form-hint { grid-column: 2; margin: 0; }
	#geoSettings .geoButtons { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
	#geoSettings .geoFacts { margin: 6px 0 0; padding-left: 18px; }
	#geoSettings .geoFacts li { margin: 3px 0; word-break: break-word; }
	#geoSettings .geoError { color: #c0392b; }
</style>
<cfoutput>
<tbody id="geoSettings">
	<tr data-ig="geo"><td colspan="2" class="#geoClass#">
		<h4 class="adminBlockHeading">Visitor locations</h4>
		<p>The country, region and city each visitor comes from, looked up on your own server in the free DB-IP Lite database. No visitor's
		address is sent anywhere, and each address is looked up once, so pages don't get slower. <a href="#geoStatus.helpUrl#" target="_blank" rel="noopener">Learn more</a></p>
		<ul class="geoFacts">
			<cfif len(geoStatus.file)>
			<li>In use: <strong>#encodeForHtml(geoStatus.file)#</strong><cfif len(geoSize)> (#geoSize#)</cfif></li>
			<cfelseif geoStatus.updating>
			<li>Downloading the first file. It's about 120 MB for cities, so it can take a few minutes.</li>
			<cfelse>
			<li><strong>No database yet.</strong> Press Update now<cfif geoFiles>, or upload the file in Files</cfif>.</li>
			</cfif>
			<cfif len(geoStatus.lastResult)><li>#encodeForHtml(geoStatus.lastResult)#</li></cfif>
			<cfif len(geoStatus.lastError)><li class="geoError">#encodeForHtml(geoStatus.lastError)#</li></cfif>
			<cfif geoStatus.updating and len(geoStatus.file)><li>Checking for a newer file now.</li></cfif>
			<li>Kept in #encodeForHtml(geoStatus.folder)#</li>
			<cfif not geoStatus.inboxReady><li class="geoError">The server can't make the folder #encodeForHtml(geoStatus.inbox)#, so a file can't be uploaded there. Downloads don't need it.</li></cfif>
			<cfif not geoStatus.timersRunning><li>The blog's timers aren't running on a schedule, so downloads start with the next page view.</li></cfif>
		</ul>
		<div class="geoButtons igEndButtons">
			<button type="button" class="k-button normalFontWeight" id="geoUpdate" title="Download this month's file from DB-IP"<cfif geoStatus.updating> disabled</cfif>>Update now</button>
			<cfif geoFiles><button type="button" class="k-button normalFontWeight" id="geoFiles" title="Open Files at #encodeForHtmlAttribute(geoStatus.inbox)#">Upload it in Files</button></cfif>
			<button type="button" class="k-button normalFontWeight" id="geoCheck" title="Use a file you uploaded in Files now">Check the file</button>
		</div>
		<p class="k-form-hint">Can't download from your server? Get the MMDB file of <a href="https://db-ip.com/db/download/ip-to-city-lite" target="_blank" rel="noopener">IP to City Lite</a>
		(or IP to Country Lite) from DB-IP, then <cfif geoFiles>upload the .mmdb.gz or .mmdb file to #encodeForHtml(geoStatus.inbox)# with Files. It's a data
		file, so it works with code uploads off.<cfelse>ask someone who can open Files to upload the .mmdb.gz or .mmdb file to
		#encodeForHtml(geoStatus.inbox)#.</cfif> If your server won't take a file that large (the City file is about 60 MB), copy it to that folder
		over FTP or Remote Desktop, then press Check the file.</p>
		<div id="geoResult"></div>
	</td></tr>
	<cfset geoClass = HtmlUtilsObj.getKendoClass(geoClass)>
	<tr data-ig="geoopts"><td colspan="2" class="#geoClass#">
		<h4 class="adminBlockHeading">What to keep</h4>
		<div class="geoRow">
			<label class="geoChoice"><input type="radio" class="k-radio" name="geoEdition" value="city"<cfif geoStatus.edition eq "city"> checked</cfif>><span>City Lite database</span><span class="k-form-hint">About 120 MB on disk. Country, region and city.</span></label>
			<label class="geoChoice"><input type="radio" class="k-radio" name="geoEdition" value="country"<cfif geoStatus.edition eq "country"> checked</cfif>><span>Country Lite database</span><span class="k-form-hint">Under 10 MB. The country only.</span></label>
		</div>
		<div class="geoRow">
			<label class="geoChoice"><input type="radio" class="k-radio" name="geoKeep" value="city"<cfif geoStatus.keep eq "city"> checked</cfif>><span>Keep the country, region and city</span></label>
			<label class="geoChoice"><input type="radio" class="k-radio" name="geoKeep" value="country"<cfif geoStatus.keep eq "country"> checked</cfif>><span>Keep the country only</span></label>
			<label class="geoChoice"><input type="checkbox" class="k-checkbox" id="geoCoordinates"<cfif geoStatus.coordinates> checked</cfif>><span>Save coordinates too</span><span class="k-form-hint">The approximate centre of the city or region, for maps. Not where the visitor is. Turning it off removes the saved ones.</span></label>
			<label class="geoChoice"><input type="checkbox" class="k-checkbox" id="geoAutoUpdate"<cfif geoStatus.autoUpdate> checked</cfif>><span>Check for a new month's file every day</span><span class="k-form-hint">DB-IP puts out a new file each month. Only a new file is downloaded.</span></label>
		</div>
		<div class="geoButtons igEndButtons">
			<button type="button" class="k-button k-primary normalFontWeight" id="geoSave">Save</button>
		</div>
		<div id="geoSaveResult"></div>
	</td></tr>
	<cfset geoClass = HtmlUtilsObj.getKendoClass(geoClass)>
	<tr data-ig="geopast"><td colspan="2" class="#geoClass#">
		<h4 class="adminBlockHeading">Visitors you already have</h4>
		<p>#numberFormat(geoStatus.withLocation)# address<cfif geoStatus.withLocation neq 1>es</cfif> with a location &middot;
		#numberFormat(geoStatus.withoutLocation)# never looked up<cfif geoStatus.backfill> (being looked up now, #numberFormat(500)# a minute)</cfif>.</p>
		<div class="geoButtons igEndButtons">
			<button type="button" class="k-button normalFontWeight" id="geoBackfill"<cfif geoStatus.backfill or not geoStatus.withoutLocation or not len(geoStatus.file)> disabled</cfif>>Look up past visitors</button>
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
	$("#geoUpdate").on("click", function () {
		var button = $(this);
		busy(button, true, "Starting...");
		send("update", {}, function (r) { button.text(button.data("words")); button.prop("disabled", r.success); show("#geoResult", r.success, r.message); });
	});
	$("#geoFiles").on("click", function () {
		try { createAdminInterfaceWindow(137, "plugins/geolocation/data"); } catch (e) { show("#geoResult", false, "Open Tools, Files, and go to plugins/geolocation/data."); }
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
		});
	});
	$("#geoBackfill").on("click", function () {
		var button = $(this);
		busy(button, true, "Starting...");
		send("backfill", {}, function (r) { button.text(button.data("words")); button.prop("disabled", r.success); show("#geoPastResult", r.success, r.message); });
	});
	$("#geoClear").on("click", function () {
		var button = $(this);
		if (button.data("sure") !== true) { button.data("sure", true).text("Press again to remove them all"); return; }
		busy(button, true, "Removing...");
		send("clear", {}, function (r) { busy(button, false); button.data("sure", false).text("Remove all locations"); show("#geoPastResult", r.success, r.message); });
	});
})();
</script>
