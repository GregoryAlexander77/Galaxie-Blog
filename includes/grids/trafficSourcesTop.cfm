<cfsilent>
<!--- The top of the Traffic Sources window (117, 2026-10-25, owner), shared by kendo/trafficSources.cfm and jsGrid/trafficSources.cfm:
the period buttons, the bar of people by type, and trafficSourcesLoad(days, render), which reads the period's sites
(ProxyController.cfc getTrafficSources, AdminHome.cfc getTrafficSources) and hands the rows to the grid. Opened with
createAdminInterfaceWindow(117, days); days is 7, 30, 90 or 0 (everything in the log). --->
<cfscript>
	trafficDays = (structKeyExists(URL, "optArgs") and listFind("7,30,90,0", URL.optArgs)) ? URL.optArgs : 30;
	trafficUrl = application.baseUrl & "/api/Visitors.cfc?method=getTrafficSources&csrfToken=" & csrfToken;
	// The theme's primary color, as the admin home's Where they came from card draws it.
	try {
		trafficAccent = application.blog.themes.getPrimaryColorsByTheme(kendoTheme: kendoTheme, setting: "accentColor");
	} catch (any cfcatch) {
		trafficAccent = "";
	}
	if (not reFindNoCase("^##?[0-9a-f]{3,8}$|^rgba?\(", trim(trafficAccent))) {
		trafficAccent = "##0969da";
	}
	if (reFindNoCase("^[0-9a-f]{3,8}$", trim(trafficAccent))) {
		trafficAccent = "##" & trim(trafficAccent);
	}
</cfscript>
</cfsilent>
<style>
	#trafficSourcesTop { --trafficAccent: <cfoutput>#trafficAccent#</cfoutput>; margin-bottom: 10px; }
	#trafficSourcesTop .trafficPeriods .k-button { margin: 0 6px 6px 0; }
	#trafficSourcesTop .trafficStack { display: flex; height: 12px; border-radius: 6px; overflow: hidden; background: rgba(128,128,128,.2); margin: 6px 0; }
	#trafficSourcesTop .trafficLegend span { display: inline-block; margin-right: 14px; }
	#trafficSourcesTop .trafficCountries h4 { margin: 12px 0 6px; }
	#trafficSourcesTop .trafficCountry { display: grid; grid-template-columns: minmax(90px, 180px) 1fr auto; gap: 8px; align-items: center; margin: 3px 0; font-size: 13px; }
	#trafficSourcesTop .trafficCountry .trafficBar { height: 10px; border-radius: 5px; background: var(--trafficAccent); min-width: 2px; }
	#trafficSourcesTop .trafficDot { display: inline-block; width: 10px; height: 10px; border-radius: 50%; margin-right: 4px; }
	.trafficPart0 { background: var(--trafficAccent); } .trafficPart1 { background: color-mix(in srgb, var(--trafficAccent) 55%, #ffffff); }
	.trafficPart2 { background: color-mix(in srgb, var(--trafficAccent) 60%, #000000); } .trafficPart3 { background: #9aa4ae; }
</style>
<div id="trafficSourcesTop">
	<div class="trafficPeriods" role="group" aria-label="Period">
		<cfoutput><cfloop list="7,30,90,0" index="d"><button type="button" class="k-button<cfif d eq trafficDays> k-primary</cfif>" data-days="#d#">#d ? 'Last ' & d & ' days' : 'Everything in the log'#</button></cfloop></cfoutput>
	</div>
	<div class="trafficLegend"></div>
	<!--- The Where people came from chart from Statistics in place of the bar (2026-12-26, owner: "should we make everything consistent", then
	"yes"): a column opens the pages its people landed on and its visitors, in the same details window. It follows the period buttons. --->
	<cfif application.blog.users.windowOpens(138)>
		<cfset statsEmbedOnly = "sources">
		<cfset statsEmbedDays = trafficDays eq 0 ? "all" : trafficDays>
		<cfinclude template="../../admin/adminInterface/statisticsEmbed.cfm">
	<cfelse>
		<div class="trafficStack"></div>
	</cfif>
	<p>People, not visits, and no bots. Click a site to see its visits in the Visitor Log.</p>
	<!--- Countries (2026-12-16): filled in while the Visitor locations plugin is on. --->
	<div class="trafficCountries"></div>
</div>
<script>
	var trafficSourcesDays = <cfoutput>#trafficDays#</cfoutput>;
	var trafficSourcesTypes = ["Search", "Social", "Other site", "Straight in"];
	function trafficSourcesText(value) { return $("<div/>").text(value === null || value === undefined ? "" : String(value)).html(); }
	// The site's name, a link to its visits; Straight in has no site.
	function trafficSourcesSite(item) {
		if (!item.site) { return "<i>Straight in</i>"; }
		// Only plain site names can be looked up in the Visitor Log (ProxyController checks them the same way).
		if (!/^[a-z0-9][a-z0-9.-]*$/.test(item.site)) { return '<span title="' + trafficSourcesText(item.address) + '">' + trafficSourcesText(item.site) + "</span>"; }
		return '<a href="javascript:void(0)" class="trafficSiteLink" data-site="' + trafficSourcesText(item.site) + '" title="' + trafficSourcesText(item.address) + '">' + trafficSourcesText(item.site) + "</a>";
	}
	function trafficSourcesDate(value) { return String(value || "").replace(/^\d\d(\d\d)-(\d\d)-(\d\d)$/, "$2/$3/$1"); }
	function trafficSourcesLoad(days, render) {
		trafficSourcesDays = days;
		$("#trafficSourcesTop .statsEmbed").trigger("statsPeriod", [Number(days) === 0 ? "all" : Number(days)]);
		$("#trafficSourcesTop .trafficPeriods .k-button").each(function () { $(this).toggleClass("k-primary", String($(this).data("days")) === String(days)); });
		$.getJSON("<cfoutput>#trafficUrl#</cfoutput>&days=" + days).done(function (result) {
			// Adobe ColdFusion sends the answer as a JSON string inside JSON (the ProxyController pattern); Lucee sends it as is.
			if (typeof result === "string") { try { result = JSON.parse(result); } catch (e) { result = {}; } }
			var types = result.types || {}, total = 0;
			$.each(trafficSourcesTypes, function (i, t) { total += Number(types[t] || 0); });
			$("#trafficSourcesTop .trafficStack").html($.map(trafficSourcesTypes, function (t, i) {
				return types[t] ? '<span class="trafficPart' + i + '" style="width:' + (types[t] / total * 100) + '%" title="' + t + '"></span>' : "";
			}).join(""));
			$("#trafficSourcesTop .trafficLegend").html($.map(trafficSourcesTypes, function (t, i) {
				return '<span><i class="trafficDot trafficPart' + i + '"></i>' + t + " " + Number(types[t] || 0) + "</span>";
			}).join(""));
			// The dots take the chart's own colors (2026-12-26): Statistics names them --s1 to --s4, in the same order as the types.
			$("#trafficSourcesTop .statsEmbed").first().each(function () {
				var chart = getComputedStyle(this);
				$("#trafficSourcesTop .trafficDot").each(function (i) { $(this).css("background", chart.getPropertyValue("--s" + (i + 1)).trim()); });
			});
			trafficSourcesCountries(result.countries, result.geoCredit, days);
			render(result.rows || []);
		}).fail(function () { $("#trafficSourcesTop .trafficLegend").text("The traffic sources couldn't be read."); });
	}
	// Where people came from (2026-12-16, the Visitor locations plugin): the top countries, each a link to its visits in the Visitor Log.
	function trafficSourcesCountries(countries, credit, days) {
		var box = $("#trafficSourcesTop .trafficCountries").empty(), most = 0;
		if (!countries) { return; }
		box.append("<h4>Countries</h4>");
		if (!countries.length) { box.append("<p class='k-form-hint'>No locations yet for this period. New visitors get one as they arrive; Integrations, Visitor locations can look up the ones you already have.</p>"); }
		$.each(countries, function (i, c) { most = Math.max(most, Number(c.people || 0)); });
		$.each(countries, function (i, c) {
			var row = $("<div class='trafficCountry'></div>");
			row.append($("<a href='javascript:void(0)' class='trafficCountryLink'></a>").attr("data-country", c.countryCode).text(c.country || c.countryCode));
			row.append($("<span class='trafficBar'></span>").css("width", (most ? Number(c.people) / most * 100 : 0) + "%"));
			row.append($("<span></span>").text(Number(c.people) + (Number(c.people) === 1 ? " person" : " people")));
			box.append(row);
		});
		if (credit && credit.text) { box.append($("<p class='k-form-hint'></p>").append($("<a target='_blank' rel='noopener'></a>").attr("href", credit.url).text(credit.text))); }
	}
	$(document).off("click.trafficCountry").on("click.trafficCountry", ".trafficCountryLink", function (event) {
		event.preventDefault();
		if (/^[A-Z]{2}$/.test($(this).attr("data-country"))) { createAdminInterfaceWindow(48, "country:" + $(this).attr("data-country") + ":" + trafficSourcesDays); }
	});
	$(document).off("click.trafficSite").on("click.trafficSite", ".trafficSiteLink", function (event) {
		event.preventDefault();
		createAdminInterfaceWindow(48, "from:" + $(this).attr("data-site") + ":" + trafficSourcesDays);
	});
</script>
