<!--- Visitor paths (window 150, 2026-12-20, owner: "I want to be able to track the paths of an individual user by ip"). One visitor's
visits, or everyone's on an IP address, as sessions: where they came from, each page in order with its time and the time before the
next, and the page they left from. A new session starts after 30 minutes without a page. IP addresses are masked until Show full
addresses is ticked (each time is written to the galaxieBlogAdmin log). Only while Visitor paths are on (Blog Options, Logging).
optArgs: the visitor's AnonymousUserId, from the visitor's detail window (Path); empty to search by IP address.
See models/services/VisitorPaths.cfc and api/VisitorPaths.cfc. --->
<cfsilent>
<cfscript>
	pathsVisitor = (structKeyExists(URL, "optArgs") and isNumeric(URL.optArgs)) ? max(0, int(URL.optArgs)) : 0;
	pathsOn = application.blog.getVisitorPaths().isOn();
	pathsConfig = {
		"url": application.baseUrl & "/api/VisitorPaths.cfc?method=getPaths&csrfToken=" & csrfToken,
		"visitor": pathsVisitor
	};
	blockClass = HtmlUtilsObj.getKendoClass('');
</cfscript>
</cfsilent>
<style>
	#pathsRoot { font-size: 14px; }
	#pathsRoot .pathsBar { display: flex; flex-wrap: wrap; gap: 6px 14px; align-items: center; margin: 6px 0 10px; }
	#pathsRoot .pathsNote { font-size: 12px; opacity: .8; margin: 2px 0 8px; }
	#pathsRoot .pathsVisitor { padding: 6px 10px; border: 1px solid rgba(128,128,128,.3); border-radius: 6px; margin-bottom: 6px; font-size: 13px; }
	#pathsRoot .pathsSession { padding: 8px 12px; border: 1px solid rgba(128,128,128,.3); border-radius: 6px; margin-bottom: 10px; }
	#pathsRoot .pathsSession h4 { margin: 0 0 4px; font-size: 14px; }
	#pathsRoot .pathsSession ol { margin: 4px 0 2px 20px; padding: 0; }
	#pathsRoot .pathsSession li { margin: 2px 0; }
	#pathsRoot .pathsTime { opacity: .75; font-size: 12px; margin-right: 6px; font-variant-numeric: tabular-nums; }
	#pathsRoot .pathsStay { opacity: .75; font-size: 12px; margin-left: 6px; }
	#pathsRoot .pathsUrl { opacity: .7; font-size: 12px; margin-left: 6px; word-break: break-all; }
	#pathsRoot .pathsError { color: #d1242f; font-weight: bold; }
	#pathsRoot .pathsLoading { opacity: .5; pointer-events: none; }
</style>
<cfoutput>
<div id="pathsRoot">
<cfif not pathsOn>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0">
		<tr><td class="#blockClass#">Visitor paths are off. Turn them on in Blog Options, Logging, Visitor paths.</td></tr>
	</table>
<cfelse>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0">
		<tr><td class="#blockClass#">Each visitor's visits, split into sessions wherever 30 minutes pass without a page. One IP address can be several visitors (a phone and a laptop), and one person's address can change. IP addresses are personal data: they are shown masked until you ask for them.</td></tr>
	</table>
	<div class="pathsBar">
		<label for="pathsIp">IP address</label> <input type="text" id="pathsIp" class="k-textbox" maxlength="45" style="width: 200px;" placeholder="203.0.113.45">
		<button type="button" class="k-button k-primary" id="pathsFind">Find</button>
		<span id="pathsScope" style="display: none;">
			<input type="radio" name="pathsWhole" id="pathsThis" value="0" class="k-radio" checked> <label for="pathsThis">This visitor</label>
			<input type="radio" name="pathsWhole" id="pathsAll" value="1" class="k-radio"> <label for="pathsAll">Everyone on this IP</label>
		</span>
		<label for="pathsDays">Show</label>
		<select id="pathsDays" style="width: 190px;"><option value="7">The last 7 days</option><option value="30">The last 30 days</option><option value="90" selected>The last 90 days</option><option value="365">The last 12 months</option><option value="3660">Everything in the log</option></select>
		<input type="checkbox" id="pathsShowIp" class="k-checkbox"> <label for="pathsShowIp">Show full addresses</label>
	</div>
	<div class="pathsNote" id="pathsStatus"></div>
	<div id="pathsVisitors"></div>
	<div id="pathsSessions"></div>
</cfif>
</div>
</cfoutput>
<cfif pathsOn>
<script>
$(document).ready(function () {
	var cfg = <cfoutput>#serializeJson(pathsConfig)#</cfoutput>;
	var root = $("#pathsRoot");
	var lastIp = "";
	<!--- Kendo passes a pick on as the select's own change event, which the handler below listens for. --->
	$("#pathsDays").kendoDropDownList();
	function esc(value) { return $("<div></div>").text(value === null || value === undefined ? "" : String(value)).html(); }
	function stay(seconds) {
		if (seconds === "" || seconds === null || seconds === undefined) { return ""; }
		seconds = Number(seconds);
		return seconds < 60 ? seconds + " s" : seconds < 3600 ? Math.round(seconds / 60) + " min" : Math.round(seconds / 360) / 10 + " h";
	}
	function load() {
		var ip = $.trim($("#pathsIp").val());
		var whole = $("#pathsAll").is(":checked");
		var q = "&days=" + $("#pathsDays").val() + "&showIp=" + ($("#pathsShowIp").is(":checked") ? "true" : "false");
		if (cfg.visitor && (!ip || ip === lastIp)) { q += "&anonymousUserId=" + cfg.visitor + "&wholeIp=" + (whole ? "true" : "false"); }
		else if (ip) { q += "&ipAddress=" + encodeURIComponent(ip); }
		else { $("#pathsStatus").text("Type an IP address, then Find."); return; }
		root.addClass("pathsLoading");
		$.getJSON(cfg.url + q).done(function (r) {
			root.removeClass("pathsLoading");
			if (!r || typeof r !== "object" || r.error) { $("#pathsStatus").html('<span class="pathsError">' + esc(r && r.error ? r.error : "The paths could not be loaded.") + "</span>"); return; }
			show(r);
		}).fail(function () { root.removeClass("pathsLoading"); $("#pathsStatus").html('<span class="pathsError">The paths could not be loaded.</span>'); });
	}
	function show(r) {
		var byId = {};
		if (cfg.visitor && r.ip) { $("#pathsIp").val(r.ip); lastIp = r.ip; $("#pathsScope").show(); }
		$("#pathsVisitors").html(r.visitors.map(function (v) {
			byId[v.id] = v;
			return '<div class="pathsVisitor"><strong>Visitor ' + v.id + '</strong> &middot; ' + esc(v.ip) + (v.place ? " &middot; " + esc(v.place) : "") + (v.screen ? " &middot; screen " + esc(v.screen) : "")
				+ (v.isBot ? " &middot; <em>bot</em>" : "") + ' &middot; <a href="javascript:createAdminInterfaceWindow(63, ' + v.id + ');">details</a><br><span class="pathsNote">' + esc(v.browser) + "</span></div>";
		}).join(""));
		$("#pathsStatus").text((r.sessions.length ? r.sessions.length + (r.sessions.length === 1 ? " session" : " sessions") + ", newest first." : "No visits in this time.") + (r.note ? " " + r.note : ""));
		$("#pathsSessions").html(r.sessions.map(function (s) {
			var many = r.visitors.length > 1 ? "Visitor " + s.visitorId + " \u00B7 " : "";
			return '<div class="pathsSession k-content"><h4>' + esc(many + s.start.slice(0, 16)) + " \u00B7 " + (Number(s.minutes) ? s.minutes + " min" : "under a minute") + " \u00B7 " + s.pages.length + (s.pages.length === 1 ? " page" : " pages") + "</h4>"
				+ '<div class="pathsNote">Came from <strong>' + esc(s.from) + "</strong>" + (s.fromUrl ? ' <span class="pathsUrl">' + esc(s.fromUrl) + "</span>" : "") + "</div><ol>"
				+ s.pages.map(function (p) {
					return '<li><span class="pathsTime">' + esc(p.time.slice(11, 19)) + "</span>" + esc(p.title) + (p.url && p.kind === "page" ? "" : (p.url ? '<span class="pathsUrl">' + esc(p.url) + "</span>" : "")) + (p.secondsToNext !== "" ? '<span class="pathsStay">' + stay(p.secondsToNext) + " before the next</span>" : "") + "</li>";
				}).join("") + '</ol><div class="pathsNote">Left from <strong>' + esc(s.leftFrom) + "</strong></div></div>";
		}).join(""));
	}
	$("#pathsFind").on("click", load);
	$("#pathsIp").on("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); load(); } });
	root.on("change", "#pathsDays, #pathsShowIp, input[name=pathsWhole]", function () { if (cfg.visitor || $.trim($("#pathsIp").val())) { load(); } });
	if (cfg.visitor) { load(); } else { $("#pathsStatus").text("Type an IP address, then Find."); }
});
</script>
</cfif>
