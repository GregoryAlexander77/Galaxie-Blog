<!--- Statistics (window 138, 2026-12-17, owner: "enhanced statistics and charting", from the 5.x roadmap). Charts of the visitor log's
daily summary (models/services/Statistics.cfc, the StatDaily table) and of engagement, for a period: people and post reads over time
against the period before, where people came from, the most read posts (click one for its reads over time), countries, comments,
likes, subscribers and followers, and when people read (weekday by hour).
Kendo UI Professional's charts when the blog has the commercial license (owner: "If the users are using Kendo Pro, use the Kendo
charting widgets"); Kendo Core has no charts, so otherwise Chart.js 4 and its zoom plugin (assets/libs/chartjs, MIT), loaded only
here. Both draw the same numbers from api/Statistics.cfc. Zoom: drag across a time chart, Shift + drag moves along it (the mouse
wheel scrolls the window, it doesn't zoom); Reset zoom draws it again. The value axis fits the days shown (2026-12-24, see fitTop). Enlarge (2026-12-18, owner: "can we zoom into the charts? I
am trying to see the fine details but can't get a larger view") shows one card over the whole screen; Esc or Close puts it back, and
its own Reset zoom sits beside Close. The hover popup (2026-12-22) is the window's own: above the plot with an arrow, never over the bars.
Drill-downs (2026-12-20, owner; in one window since 2026-12-22): click a country for its regions and cities, a site, a search engine, a kind of site in a column,
an engagement column, a weekday-hour square or a post for what's behind it; a month on the people chart opens its weeks, a week its
days (Back in the toolbar goes up again). A tile scrolls to its chart.
optArgs: the days to open with (7, 30, 90 or 365); 30 otherwise. Opened with createAdminInterfaceWindow(138, days). --->
<cfsilent>
<cfscript>
	statsDays = (structKeyExists(URL, "optArgs") and listFind("7,30,90,365", URL.optArgs)) ? URL.optArgs : 30;
	// One chart inside another window (2026-12-26, owner: "should we make everything consistent?"): statisticsEmbed.cfm sets
	// statsEmbedOnly (sources or posts) and statsEmbedDays, and gives the ids their own names so both windows can be open.
	statsEmbed = (isDefined("statsEmbedOnly") and listFind("sources,posts", statsEmbedOnly)) ? statsEmbedOnly : "";
	if (len(statsEmbed)) {
		statsDays = (isDefined("statsEmbedDays") and listFind("7,30,90,365,all", statsEmbedDays)) ? statsEmbedDays : 30;
	}
	statsConfig = {
		"dataUrl": application.baseUrl & "/api/Statistics.cfc?method=getStatistics&csrfToken=" & csrfToken,
		"postUrl": application.baseUrl & "/api/Statistics.cfc?method=getPostSeries&csrfToken=" & csrfToken,
		"drillUrl": application.baseUrl & "/api/Statistics.cfc?method=getDrill&csrfToken=" & csrfToken,
		"visitorsUrl": application.baseUrl & "/api/Statistics.cfc?method=getVisitors&csrfToken=" & csrfToken,
		"chartJs": application.baseUrl & "/assets/libs/chartjs/chart.umd.min.js",
		"zoomJs": application.baseUrl & "/assets/libs/chartjs/chartjs-plugin-zoom.min.js",
		"kendo": javaCast("boolean", application.kendoCommercial),
		"days": statsDays eq "all" ? "all" : val(statsDays),
		"embed": statsEmbed,
		"mobile": javaCast("boolean", session.isMobile)
	};
	blockClass = HtmlUtilsObj.getKendoClass('');
</cfscript>
</cfsilent>
<style>
	#statsRoot { --s1: #257de0; --s2: #f47230; --s3: #00b894; --s4: #f2a600; --sPrev: #9aa4ae; font-size: 14px; }
	#statsRoot.statsDark { --s1: #338ced; --s2: #e76624; --s3: #00a888; --s4: #d28e05; --sPrev: #8a939c; }
	#statsRoot .statsBar { display: flex; flex-wrap: wrap; gap: 6px 14px; align-items: center; margin: 4px 0 10px; }
	#statsRoot .statsBar .k-button { margin: 0; }
	#statsRoot .statsBar input[type=date] { padding: 3px 4px; }
	#statsRoot .statsGroup { display: inline-flex; flex-wrap: wrap; gap: 6px; align-items: center; }
	#statsRoot .statsNote { font-size: 12px; opacity: .8; margin: 2px 0 8px; }
	#statsRoot .statsTiles { display: grid; grid-template-columns: repeat(auto-fill, minmax(140px, 1fr)); gap: 10px; margin-bottom: 14px; }
	#statsRoot .statsTile { padding: 10px 12px; border-radius: 6px; border: 1px solid rgba(128,128,128,.3); }
	#statsRoot .statsTile .statsTileLabel { font-size: 12px; opacity: .8; }
	#statsRoot .statsTile .statsTileValue { font-size: 24px; font-weight: bold; line-height: 1.3; }
	#statsRoot .statsTile .statsTileNote { font-size: 12px; opacity: .8; }
	#statsRoot .statsGrid { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }
	#statsRoot .statsCard { padding: 10px 12px; border-radius: 6px; border: 1px solid rgba(128,128,128,.3); min-width: 0; }
	#statsRoot .statsCard.statsWide { grid-column: 1 / -1; }
	#statsRoot .statsCard h3 { font-size: 15px; margin: 0 0 4px; }
	#statsRoot .statsChart { position: relative; height: 280px; }
	#statsRoot .statsChart.statsTall { height: 320px; }
	#statsRoot .statsCard h3 .statsEnlarge, #statsRoot .statsCard h3 .statsCardReset { float: right; font-size: 12px; padding: 2px 8px; margin: -2px 0 0 8px; }
	#statsRoot .statsCard h3 .statsCardReset { display: none; }
	#statsRoot .statsCard.statsBig h3 .statsCardReset { display: inline-block; }
	#statsRoot .statsCard.statsBig { position: fixed; top: 0; left: 0; right: 0; bottom: 0; z-index: 30000; overflow: auto; border-radius: 0; padding: 14px 20px; background: var(--statsSurface, #ffffff); }
	#statsRoot .statsCard.statsBig h3 { font-size: 18px; }
	#statsRoot .statsCard.statsBig .statsChart { height: calc(100vh - 150px); min-height: 320px; }
	#statsRoot .statsCard.statsBig .statsHeat td { height: calc((100vh - 190px) / 7); }
	#statsRoot .statsCard.statsBig .statsRow { font-size: 15px; margin: 6px 0; }
	#statsRoot .statsRow { display: grid; grid-template-columns: minmax(90px, 200px) 1fr auto; gap: 8px; align-items: center; margin: 3px 0; font-size: 13px; }
	#statsRoot .statsRow .statsRowBar { height: 10px; border-radius: 0 4px 4px 0; min-width: 2px; }
	#statsRoot.statsEmbed .statsBar, #statsRoot.statsEmbed .statsTiles, #statsRoot.statsEmbed .statsCard, #statsRoot.statsEmbed .statsSelfLink, #statsRoot .statsEmbedOnly { display: none; }
	#statsRoot.statsOnly-sources .statsCardSources, #statsRoot.statsOnly-posts .statsCardPosts { display: block; }
	#statsRoot.statsEmbed .statsEmbedOnly { display: inline; }
	#statsRoot.statsEmbed .statsGrid { display: block; }
	#statsRoot .statsRow .statsRowName { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
	#statsRoot .statsDot { display: inline-block; width: 10px; height: 10px; border-radius: 50%; margin-right: 4px; vertical-align: middle; }
	#statsRoot .statsHeat { border-collapse: separate; border-spacing: 2px; width: 100%; table-layout: fixed; font-size: 11px; }
	#statsRoot .statsHeat td { height: 18px; border-radius: 3px; padding: 0; }
	#statsRoot .statsHeat th { font-weight: normal; opacity: .8; text-align: left; padding: 0 4px 0 0; white-space: nowrap; }
	#statsRoot .statsHeat thead th { text-align: center; padding: 0; }
	#statsRoot .statsTable { border-collapse: collapse; font-size: 13px; margin-top: 6px; }
	#statsRoot .statsTable th, #statsRoot .statsTable td { padding: 3px 10px 3px 0; text-align: right; }
	#statsRoot .statsTable th:first-child, #statsRoot .statsTable td:first-child { text-align: left; }
	#statsRoot .statsLoading { opacity: .5; pointer-events: none; }
	#statsTip { position: fixed; z-index: 40000; pointer-events: none; display: none; padding: 8px 10px; border-radius: 6px; border: 1px solid rgba(128,128,128,.45); box-shadow: 0 4px 14px rgba(0,0,0,.18); font-size: 13px; line-height: 1.45; max-width: 360px; }
	#statsTip .statsTipTitle { font-weight: bold; margin-bottom: 2px; }
	#statsTip .statsTipRow { display: flex; align-items: center; gap: 6px; white-space: nowrap; }
	#statsTip .statsTipKey { display: inline-block; width: 12px; height: 3px; border-radius: 2px; flex: none; }
	#statsTip .statsTipName { flex: 1; overflow: hidden; text-overflow: ellipsis; }
	#statsTip .statsTipValue { font-variant-numeric: tabular-nums; padding-left: 12px; font-weight: bold; }
	#statsTip .statsTipArrow { position: absolute; width: 0; height: 0; border: 8px solid transparent; }
	#statsTip.statsTipUp .statsTipArrow { bottom: -16px; border-top-color: rgba(128,128,128,.7); }
	#statsTip.statsTipRight .statsTipArrow { left: -16px; border-right-color: rgba(128,128,128,.7); }
	#statsTip.statsTipLeft .statsTipArrow { right: -16px; border-left-color: rgba(128,128,128,.7); }
	#statsRoot .statsLink { cursor: pointer; }
	#statsRoot .statsLink:hover .statsRowName { text-decoration: underline; }
	#statsRoot .statsHeat td.statsLink:hover { outline: 2px solid var(--s2); }
	#statsRoot .statsTile.statsLink:hover { border-color: var(--s1); }
	#statsRoot .statsDrill { display: none; margin-top: 12px; padding-top: 10px; border-top: 1px solid rgba(128,128,128,.3); }
	#statsRoot .statsDrillHead { margin-bottom: 4px; }
	#statsRoot .statsDrillHead .k-button { font-size: 12px; padding: 2px 8px; margin-right: 6px; }
	#statsRoot .statsDrillHeading { font-size: 13px; margin: 10px 0 2px; }
	#statsRoot .statsDrillTable td { text-align: left; vertical-align: top; }
	#statsRoot .statsDrillText { max-width: 420px; }
	#statsRoot .statsCard.statsBig .statsDrill .statsChart { height: 40vh; }
	#statsRoot .statsError { color: #d1242f; font-weight: bold; }
	/* The drill-down window (2026-12-22) lives outside #statsRoot (Kendo puts windows in the body): the same looks. */
	.statsDrillWin .statsNote { font-size: 12px; opacity: .8; margin: 2px 0 8px; }
	.statsDrillWin .statsChart { position: relative; height: 280px; }
	.statsDrillWin .statsRow { display: grid; grid-template-columns: minmax(90px, 200px) 1fr auto; gap: 8px; align-items: center; margin: 3px 0; font-size: 13px; }
	.statsDrillWin .statsRow .statsRowBar { height: 10px; border-radius: 0 4px 4px 0; min-width: 2px; }
	.statsDrillWin .statsRow .statsRowName { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
	.statsDrillWin .statsDot { display: inline-block; width: 10px; height: 10px; border-radius: 50%; margin-right: 4px; vertical-align: middle; }
	.statsDrillWin .statsTable { border-collapse: collapse; font-size: 13px; margin-top: 6px; }
	.statsDrillWin .statsTable th, .statsDrillWin .statsTable td { padding: 3px 10px 3px 0; text-align: right; }
	.statsDrillWin .statsTable th:first-child, .statsDrillWin .statsTable td:first-child { text-align: left; }
	.statsDrillWin .statsLoading { opacity: .5; pointer-events: none; }
	.statsDrillWin .statsLink { cursor: pointer; }
	.statsDrillWin .statsLink:hover .statsRowName { text-decoration: underline; }
	.statsDrillWin .statsDrillHead { margin-bottom: 4px; }
	.statsDrillWin .statsDrillHead .k-button { font-size: 12px; padding: 2px 8px; margin-right: 6px; }
	.statsDrillWin .statsDrillHeading { font-size: 13px; margin: 10px 0 2px; }
	.statsDrillWin .statsDrillTable td { text-align: left; vertical-align: top; }
	.statsDrillWin .statsDrillText { max-width: 420px; }
	.statsDrillWin .statsError { color: #d1242f; font-weight: bold; }
	.statsDrillWin { font-size: 14px; }
	.statsDrillWin .statsDrillNarrow { font-size: 12px; padding: 2px 8px; margin: 0 0 6px; }
	.statsDrillWin .statsShowIp { font-size: 12px; padding: 2px 8px; margin: 0 0 6px; }
	.statsDrillWin .statsDrill { display: block; margin: 0; padding: 0; border: 0; }
	.statsDrillWin .statsDrillChart { height: 240px; }
	@media (max-width: 900px) { #statsRoot .statsGrid { grid-template-columns: 1fr; } }
</style>
<cfoutput>
<cfif not len(statsEmbed)>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0">
	<tr><td class="#blockClass#">People are visitors who aren't bots, each counted once a day. Drag across a time chart to zoom in, and hold Shift and drag to move along it; Reset zoom shows the whole period again. Enlarge shows a chart over the whole screen, with its own Reset zoom (Esc to close).</td></tr>
</table>
</cfif>
</cfoutput>
<div id="statsRoot"<cfif len(statsEmbed)> class="statsEmbed statsOnly-<cfoutput>#statsEmbed#</cfoutput>"</cfif>>
	<div class="statsBar">
		<div class="statsGroup statsPeriods" role="group" aria-label="Period">
			<button type="button" class="k-button" data-days="7">7 days</button>
			<button type="button" class="k-button" data-days="30">30 days</button>
			<button type="button" class="k-button" data-days="90">90 days</button>
			<button type="button" class="k-button" data-days="365">12 months</button>
			<button type="button" class="k-button" data-days="all">Everything</button>
		</div>
		<div class="statsGroup">
			<label for="statsFrom">From</label> <input type="date" id="statsFrom" class="k-textbox">
			<label for="statsTo">to</label> <input type="date" id="statsTo" class="k-textbox">
			<button type="button" class="k-button" id="statsApply">Show</button>
		</div>
		<div class="statsGroup statsGrains" role="group" aria-label="Each point is">
			<span>Each point:</span>
			<button type="button" class="k-button" data-grain="day">Day</button>
			<button type="button" class="k-button" data-grain="week">Week</button>
			<button type="button" class="k-button" data-grain="month">Month</button>
		</div>
		<button type="button" class="k-button" id="statsResetZoom">Reset zoom</button>
		<button type="button" class="k-button" id="statsBack" style="display: none;" title="Back to the period before you clicked into it">Back</button>
	</div>
	<div class="statsNote" id="statsStatus"></div>
	<div class="statsTiles" id="statsTiles"></div>
	<div class="statsGrid">
		<div class="statsCard statsWide">
			<h3>People and post reads</h3>
			<div class="statsNote" id="statsVisitorsNote"></div>
			<div class="statsChart statsTall" id="statsVisitors"></div>
			<details>
				<summary>Show the numbers as a table</summary>
				<div id="statsTableWrap" style="overflow-x: auto;"></div>
			</details>
		</div>
		<div class="statsCard statsWide statsCardSources">
			<h3>Where people came from</h3>
			<div class="statsNote">People from each kind of site, counted once a day. <span class="statsSelfLink"><a href="javascript:createAdminInterfaceWindow(117);">Traffic Sources</a> lists every site.</span><span class="statsEmbedOnly">Click a column for the pages its people landed on and the visitors.</span></div>
			<div class="statsChart" id="statsSources"></div>
		</div>
		<!--- Search engines (owner, 2026-12-19: "a new chart showing the clicks by each search engine"): people who came from each one. --->
		<div class="statsCard statsWide">
			<h3>Search engines</h3>
			<div class="statsNote" id="statsEnginesNote"></div>
			<div class="statsChart" id="statsEngines"></div>
			<div id="statsEngineList" style="margin-top: 8px;"></div>
		</div>
		<div class="statsCard">
			<h3>Top sites</h3>
			<div id="statsSites"></div>
		</div>
		<div class="statsCard">
			<h3>Countries</h3>
			<div id="statsCountries"></div>
		</div>
		<div class="statsCard statsWide statsCardPosts">
			<h3>Most read</h3>
			<div class="statsNote">Click a post to see its reads over the period, and its readers.</div>
			<div class="statsChart" id="statsPosts"></div>
			<div id="statsPostDetail" style="display: none; margin-top: 12px;">
				<h3 id="statsPostTitle"></h3>
				<div class="statsChart" id="statsPostChart"></div>
			</div>
		</div>
		<div class="statsCard statsWide">
			<h3>Comments, likes and followers</h3>
			<div class="statsNote" id="statsEngagementNote"></div>
			<div class="statsChart" id="statsEngagement"></div>
		</div>
		<div class="statsCard statsWide">
			<h3>When people read</h3>
			<div class="statsNote">Visits by weekday and hour, in the blog's time zone. Darker is more.</div>
			<div id="statsHours"></div>
		</div>
	</div>
</div>
<script>
$(document).ready(function () {
	var cfg = <cfoutput>#serializeJson(statsConfig)#</cfoutput>;
	var root = $("#statsRoot");
	var state = { from: "", to: "", grain: "", data: null, postId: 0, history: [] };
	var charts = {};

	function esc(value) { return $("<div></div>").text(value === null || value === undefined ? "" : String(value)).html(); }
	function num(value) { return Number(value || 0).toLocaleString(); }
	function ymd(d) { return d.getFullYear() + "-" + ("0" + (d.getMonth() + 1)).slice(-2) + "-" + ("0" + d.getDate()).slice(-2); }
	function daysBefore(day, n) { var p = day.split("-"); var d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])); d.setDate(d.getDate() - n); return ymd(d); }
	function shortDate(day) { var p = String(day || "").split("-"); return p.length === 3 ? new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])).toLocaleDateString(undefined, { month: "short", day: "numeric", year: "numeric" }) : ""; }

	// Dark Kendo themes: the dark steps of the same colors.
	function isDark() {
		var el = root[0], bg = "";
		while (el && el.nodeType === 1) {
			bg = getComputedStyle(el).backgroundColor;
			if (bg && !/rgba?\(0, 0, 0, 0\)|transparent/.test(bg)) { break; }
			el = el.parentNode;
		}
		var m = /(\d+),\s*(\d+),\s*(\d+)/.exec(bg || "");
		return m ? (0.299 * m[1] + 0.587 * m[2] + 0.114 * m[3]) < 128 : false;
	}
	root.toggleClass("statsDark", isDark());
	function color(name) { return getComputedStyle(root[0]).getPropertyValue(name).trim(); }
	var ink = getComputedStyle(root[0]).color;
	var grid = "rgba(128,128,128,0.2)";

	/* ************************************************************************************************
		Drawing: the same four kinds of chart with Kendo or with Chart.js.
		series: [{ name, data, color, dash }]
	************************************************************************************************ */
	var draw = {};
	/* The value axis of a time chart (2026-12-24, owner: "I can't seem to highlight certain areas of the first chart to get an expanded
	view"): it fits the days shown, so a zoom shows them big, and Reset zoom fits the whole period again. The dashed line (the period
	before) counts only when it is at most half again as high as the period itself: one busy day before no longer flattens this period.
	Then its legend says on which days it goes off the top; the popup still gives its numbers. */
	// The top and the step between labels, always whole and even (2026-12-24): up to 6 in ones, then 10 by 2, 15, 20 and 25 by 5, 30 by 5, 40 to 60 by 10, 80 and 100 by 20...
	var niceTop = function (v) {
		if (!(v > 0)) { return { top: 1, unit: 1 }; }
		if (v * 1.05 <= 6) { return { top: Math.max(1, Math.ceil(v * 1.05)), unit: 1 }; }
		var s = Math.pow(10, Math.floor(Math.log(v * 1.05) / Math.LN10)), m = [[1, 0.2], [1.5, 0.5], [2, 0.5], [2.5, 0.5], [3, 0.5], [4, 1], [5, 1], [6, 1], [8, 2], [10, 2]];
		for (var k = 0; k < m.length; k++) { if (m[k][0] * s >= v * 1.05 && m[k][1] * s >= 1) { return { top: Math.round(m[k][0] * s), unit: Math.round(m[k][1] * s) }; } }
		return { top: 10 * s, unit: 2 * s };
	};
	var highest = function (list, stacked, a, b) {
		var top = 0;
		for (var i = a; i <= b; i++) {
			var v = 0;
			list.forEach(function (s) { var x = Number(s.data[i] || 0); v = stacked ? v + x : Math.max(v, x); });
			top = Math.max(top, v);
		}
		return top;
	};
	// a, b: the first and last day shown. Gives the axis's top, and the days the dashed line goes over it.
	var fitTop = function (labels, series, stacked, a, b) {
		var main = series.filter(function (s) { return !s.dash; }), before = series.filter(function (s) { return s.dash; });
		if (!main.length) { main = series; before = []; }
		var top = highest(main, stacked, a, b), prev = highest(before, false, a, b);
		if (prev <= top * 1.5) { top = Math.max(top, prev); }
		var nice = niceTop(top);
		top = nice.top;
		var over = [];
		before.forEach(function (s) { for (var i = a; i <= b; i++) { if (Number(s.data[i] || 0) > top && over.indexOf(labels[i]) < 0) { over.push(labels[i]); } } });
		return { top: top, unit: nice.unit, over: over };
	};
	var offTop = function (series, over) {
		if (!over.length) { return series; }
		return series.map(function (s) {
			if (!s.dash) { return s; }
			var c = $.extend({}, s);
			c.name = s.name + " (off the top on " + over.slice(0, 2).join(", ") + (over.length > 2 ? " and " + (over.length - 2) + " more" : "") + ")";
			return c;
		});
	};
	// After a drag, the selection box is gone even when the mouse is let go outside the chart.
	$(document).off("mouseup.statsZoom").on("mouseup.statsZoom", function () {
		setTimeout(function () { if (document.getElementById("statsRoot")) { $(".k-marquee").remove(); } }, 400);
	});
	/* The hover popup (2026-12-22, owner: "the information popup often hides the item underneath that I have to click. can you move
	the popup a bit further away and have a callout with a small arrow > to point to the graph on hover?"). Every chart draws its own
	popup instead of Kendo's or Chart.js's: it sits above the chart's plot area, clear of every column and point, with an arrow
	pointing down at the hovered one; when there's no room above (the window's top edge), it goes beside the hovered one, pointing at
	it. The Most read bars put it beside the bar's end. It never takes the mouse (pointer-events: none), so a click reaches the bar. */
	var tip = $("#statsTip");
	if (!tip.length) {
		tip = $('<div id="statsTip" role="tooltip"><div class="statsTipBody"></div><span class="statsTipArrow"></span></div>').appendTo(document.body);
	}
	tip.hide();
	function tipHide() { tip.hide(); }
	// rows: [{ name, value, color, dash }]. a (viewport pixels): x, top, bottom, left, right of the hovered thing, and plotTop.
	// The pointer, so the popup is never drawn while the pointer is over the drill-down window (Chart.js keeps hovering underneath it).
	var mouseAt = { x: -1, y: -1 };
	$(document).on("mousemove.statsTip", function (e) { mouseAt = { x: e.clientX, y: e.clientY }; });
	function overDrillWin() {
		return $(".statsDrillWin").closest(".k-window:visible").toArray().some(function (w) {
			var r = w.getBoundingClientRect();
			return mouseAt.x >= r.left && mouseAt.x <= r.right && mouseAt.y >= r.top && mouseAt.y <= r.bottom;
		});
	}
	function tipShow(title, rows, a, side) {
		if (overDrillWin()) { tipHide(); return; }
		// Under the drill-down window, never over its title (2026-12-23), but still over the Statistics window.
		var dz = Math.min.apply(null, $(".statsDrillWin").closest(".k-window:visible").toArray().map(function (w) { return parseInt($(w).css("z-index"), 10) || 0; }).concat([0]).filter(function (z) { return z > 0; }).concat([99999]));
		dz = dz === 99999 ? 0 : dz;
		tip.css("z-index", dz > 1 ? dz - 1 : 40000);
		var surface = root[0].style.getPropertyValue("--statsSurface") || "#ffffff";
		tip.find(".statsTipBody").html('<div class="statsTipTitle">' + esc(title) + "</div>" + rows.map(function (r) {
			return '<div class="statsTipRow"><span class="statsTipKey" style="background:' + r.color + (r.dash ? "; height: 0; border-top: 2px dashed " + r.color + "; background: none" : "") + '"></span><span class="statsTipName">' + esc(r.name) + '</span><span class="statsTipValue">' + num(r.value) + "</span></div>";
		}).join(""));
		tip.css({ background: surface, color: ink, left: 0, top: 0 }).removeClass("statsTipUp statsTipLeft statsTipRight").show();
		var w = tip.outerWidth(), h = tip.outerHeight(), vw = window.innerWidth, vh = window.innerHeight, gap = 12, arrow = 8, left, top, ax;
		var above = Math.min(a.top, a.plotTop) - gap - arrow - h;
		if (!side && above >= 4) {
			left = Math.max(4, Math.min(vw - w - 4, a.x - w / 2));
			ax = Math.max(12, Math.min(w - 12, a.x - left));
			tip.addClass("statsTipUp").css({ left: left, top: above }).find(".statsTipArrow").css({ left: ax - arrow, top: "" });
			return;
		}
		// Beside it: right of it, or left of it when that would leave the screen.
		top = Math.max(4, Math.min(vh - h - 4, (side ? (a.top + a.bottom) / 2 : a.top) - h / 2));
		ax = Math.max(12, Math.min(h - 12, (side ? (a.top + a.bottom) / 2 : a.top) - top));
		if (a.right + gap + arrow + w <= vw - 4) {
			tip.addClass("statsTipRight").css({ left: a.right + gap + arrow, top: top });
		} else {
			tip.addClass("statsTipLeft").css({ left: Math.max(4, a.left - gap - arrow - w), top: top });
		}
		tip.find(".statsTipArrow").css({ top: ax - arrow, left: "" });
	}
	// The popup gives a line's name without the legend's "(off the top on ...)" (2026-12-24): its number says it.
	function plainName(n) { return String(n || "").replace(/ \(off the top on [^)]*\)$/, ""); }
	function tipRows(series, i) {
		return series.filter(function (s) { return s.data[i] !== null && s.data[i] !== undefined; }).map(function (s) { return { name: plainName(s.name), value: s.data[i], color: s.color, dash: s.dash }; });
	}
	root.on("mouseleave", tipHide);
	$(document).on("scroll.statsTip wheel.statsTip", function () { if ($("#statsRoot").length) { tipHide(); } else { $(document).off(".statsTip"); tip.remove(); } });


	if (cfg.kendo) {
		// As many date labels as fit side by side (Kendo would tilt them, or draw them over each other).
		var labelStep = function (id, n) { return Math.max(1, Math.ceil(n / Math.max(2, Math.min(12, Math.floor(($("#" + id).width() || 900) / 85))))); };
		// Small numbers count in ones: Kendo would step by halves and round them (3, 3, 4, 4).
		var wholeSteps = function (series, stacked) {
			var sums = [];
			series.forEach(function (s) { s.data.forEach(function (v, i) { sums[i] = stacked ? (sums[i] || 0) + Number(v || 0) : Math.max(sums[i] || 0, Number(v || 0)); }); });
			return Math.max.apply(null, sums.concat([0])) <= 6 ? 1 : undefined;
		};
		var kendoBase = function (id, labels, series, stacked) {
			var whole = wholeSteps(series, stacked);
			var o = {
				chartArea: { background: "transparent" },
				legend: { position: "bottom", labels: { color: ink } },
				categoryAxis: { name: "cat", categories: labels, labels: { color: ink, step: labelStep(id, labels.length), rotation: 0 }, majorGridLines: { visible: false }, line: { color: grid } },
				valueAxis: { name: "val", labels: { color: ink, format: "n0" }, line: { visible: false }, majorGridLines: { color: grid }, min: 0 },
				tooltip: { visible: false },
				transitions: false
			};
			if (whole) { o.valueAxis.majorUnit = whole; }
			return o;
		};
		var kendoMake = function (id, options, tipFor) {
			var el = $("#" + id);
			if (el.data("kendoChart")) { el.data("kendoChart").destroy(); el.empty(); }
			if (tipFor) {
				options.plotAreaHover = function (e) { kendoTip(el, e.category, tipFor); };
				options.plotAreaLeave = tipHide;
			}
			el.kendoChart(options);
			el.off("mouseleave.statsTip").on("mouseleave.statsTip", tipHide);
			charts[id] = el.data("kendoChart");
		};
		// Where the hovered category is, from the chart's own axes (slot gives the chart's coordinates).
		var kendoTip = function (el, category, tipFor) {
			var chart = el.data("kendoChart"), i = tipFor.labels.indexOf(category);
			if (!chart || i < 0) { tipHide(); return; }
			try {
				var cat = chart.findAxisByName("cat"), val = chart.findAxisByName("val"), box = el[0].getBoundingClientRect();
				var c = cat.slot(i), v = val.slot(0, Math.max(0.0001, tipFor.top(i))), r = val.range(), plot = val.slot(r.min, r.max);
				if (tipFor.horizontal) {
					tipShow(tipFor.title(i), tipFor.rows(i), { x: box.left + v.origin.x + v.size.width, top: box.top + c.origin.y, bottom: box.top + c.origin.y + c.size.height, left: box.left + v.origin.x, right: box.left + v.origin.x + v.size.width + 34, plotTop: box.top + c.origin.y }, true);
				} else {
					tipShow(tipFor.title(i), tipFor.rows(i), { x: box.left + c.origin.x + c.size.width / 2, top: box.top + v.origin.y, bottom: box.top + v.origin.y + v.size.height, left: box.left + c.origin.x, right: box.left + c.origin.x + c.size.width, plotTop: box.top + plot.origin.y });
				}
			} catch (err) { tipHide(); }
		};
		var tipSpec = function (labels, series, stacked) {
			return { labels: labels, title: function (i) { return labels[i]; }, rows: function (i) { return tipRows(series, i); },
				top: function (i) { return series.reduce(function (m, s) { var v = Number(s.data[i] || 0); return stacked ? m + v : Math.max(m, v); }, 0); } };
		};
		// The value axis fits the days shown, again after each zoom or move (see fitTop).
		var kendoFit = function (o, labels, series, stacked) {
			var n = labels.length, f = fitTop(labels, series, stacked, 0, n - 1);
			o.valueAxis.max = f.top; o.valueAxis.majorUnit = f.unit;
			var refit = function (e) {
				var chart = e.sender;
				setTimeout(function () {
					try {
						var r = chart.findAxisByName("cat").range(), at = function (v) { return typeof v === "number" ? v : labels.indexOf(v); };
						var a = Math.max(0, Math.floor(at(r.min))), b = Math.min(n - 1, Math.ceil(at(r.max)) - 1);
						if (!(b >= a)) { return; }
						var g = fitTop(labels, series, stacked, a, b), va = $.isArray(chart.options.valueAxis) ? chart.options.valueAxis[0] : chart.options.valueAxis;
						var ca = $.isArray(chart.options.categoryAxis) ? chart.options.categoryAxis[0] : chart.options.categoryAxis;
						// The legend names only the days shown where the dashed line goes off the top.
						var named = offTop(series, g.over), changed = false;
						(chart.options.series || []).forEach(function (cs, k) { if (named[k] && cs.name !== named[k].name) { cs.name = named[k].name; changed = true; } });
						if (va.max === g.top && !changed) { return; }
						va.max = g.top; va.majorUnit = g.unit;
						ca.min = a; ca.max = b + 1;
						chart.redraw();
					} catch (err) { }
				}, 0);
			};
			o.zoomEnd = refit; o.dragEnd = refit;
			return f.over;
		};
		draw.line = function (id, labels, series, onClick) {
			var o = kendoBase(id, labels, series, false);
			series = offTop(series, kendoFit(o, labels, series, false));
			// A click on the plot gives the day; on a point or its line, also which line (2026-12-24, for the search engines).
			var hitLine = null;
			if (onClick) {
				o.seriesClick = function (e) { hitLine = { at: Date.now(), category: e.category, s: series.map(function (x) { return x.name; }).indexOf(e.series.name) }; };
				o.plotAreaClick = function (e) {
					if (dragged()) { return; }
					setTimeout(function () {
						var s = hitLine && Date.now() - hitLine.at < 500 && hitLine.category === e.category ? hitLine.s : -1;
						hitLine = null;
						onClick(labels.indexOf(e.category), s);
					}, 30);
				};
			}
			o.seriesDefaults = { type: "line", width: 2, markers: { visible: labels.length <= 40, size: 6 } };
			o.series = series.map(function (s) { return { name: s.name, data: s.data, color: s.color, dashType: s.dash ? "dash" : "solid" }; });
			o.pannable = { lock: "y", key: "shift" };
			o.zoomable = { mousewheel: false, selection: { lock: "y", key: "none" } };
			o.legend.visible = series.length > 1;
			kendoMake(id, o, tipSpec(labels, series, false));
		};
		draw.columns = function (id, labels, series, stacked, onClick) {
			var o = kendoBase(id, labels, series, stacked);
			kendoFit(o, labels, series, stacked);
			if (onClick) { o.seriesClick = function (e) { if (!dragged()) { onClick(labels.indexOf(e.category), series.map(function (s) { return s.name; }).indexOf(e.series.name)); } }; }
			o.seriesDefaults = { type: "column", overlay: { gradient: "none" }, stack: !!stacked, gap: 0.4, spacing: 0.1, border: { width: 0 } };
			o.series = series.map(function (s) { return { name: s.name, data: s.data, color: s.color }; });
			o.pannable = { lock: "y", key: "shift" };
			o.zoomable = { mousewheel: false, selection: { lock: "y", key: "none" } };
			kendoMake(id, o, tipSpec(labels, series, stacked));
		};
		draw.bars = function (id, labels, values, barColor, onClick) {
			var o = kendoBase(id, labels, [{ data: values }], false);
			o.categoryAxis.labels.step = 1;
			o.categoryAxis.labels.template = function (e) { var t = String(e.value); return t.length > 38 ? t.slice(0, 36) + "\u2026" : t; };
			o.seriesDefaults = { type: "bar", overlay: { gradient: "none" }, gap: 0.5, border: { width: 0 } };
			o.series = [{ name: "Reads", data: values, color: barColor, labels: { visible: true, color: ink, format: "n0", position: "outsideEnd", background: "transparent" } }];
			o.legend.visible = false;
			if (onClick) { o.seriesClick = function (e) { onClick(labels.indexOf(e.category)); }; }
			kendoMake(id, o, { labels: labels, horizontal: true, title: function (i) { return labels[i]; }, rows: function (i) { return [{ name: "Reads", value: values[i], color: barColor }]; }, top: function (i) { return values[i]; } });
		};
		draw.resetZoom = function () { if (state.data) { render(state.data); } };
		draw.ready = function (go) { go(); };
	} else {
		var chartJsMake = function (id, config) {
			var el = $("#" + id);
			if (charts[id]) { charts[id].destroy(); }
			el.empty().append("<canvas></canvas>");
			charts[id] = new Chart(el.find("canvas")[0], config);
			charts[id].statsFullTop = config.options && config.options.scales && config.options.scales.y ? config.options.scales.y.max : undefined;
			charts[id].statsFullUnit = charts[id].statsFullTop !== undefined ? config.options.scales.y.ticks.stepSize : undefined;
			charts[id].statsFullLabels = config.data.datasets.map(function (ds) { return ds.label; });
		};
		// The hover popup (see tipShow): from the hovered elements' own positions on the canvas.
		var chartJsTip = function (ctx) {
			var chart = ctx.chart, t = ctx.tooltip;
			if (!t || t.opacity === 0 || !t.dataPoints || !t.dataPoints.length) { tipHide(); return; }
			var i = t.dataPoints[0].dataIndex, box = chart.canvas.getBoundingClientRect(), horizontal = chart.options.indexAxis === "y";
			var top = Infinity, bottom = -Infinity, left = Infinity, right = -Infinity, x = 0;
			chart.data.datasets.forEach(function (ds, d) {
				var meta = chart.getDatasetMeta(d), el = meta.data[i];
				if (!el || meta.hidden) { return; }
				var p = el.getProps(["x", "y", "base", "width", "height"], true), half = horizontal ? (p.height || 8) / 2 : (p.width || 8) / 2;
				if (horizontal) { top = Math.min(top, p.y - half); bottom = Math.max(bottom, p.y + half); left = Math.min(left, p.base); right = Math.max(right, p.x); x = p.x; }
				else { top = Math.min(top, p.y, p.base === undefined ? p.y : p.base); bottom = Math.max(bottom, p.y); left = Math.min(left, p.x - half); right = Math.max(right, p.x + half); x = p.x; }
			});
			if (top === Infinity) { tipHide(); return; }
			var rows = chart.data.datasets.filter(function (ds, d) { return !chart.getDatasetMeta(d).hidden && ds.data[i] !== null && ds.data[i] !== undefined; }).map(function (ds) {
				return { name: plainName(ds.label), value: ds.data[i], color: ds.borderColor || ds.backgroundColor, dash: ds.borderDash && ds.borderDash.length };
			});
			tipShow(chart.data.labels[i], rows, { x: box.left + x, top: box.top + top, bottom: box.top + bottom, left: box.left + left, right: box.left + right + (horizontal ? 34 : 0), plotTop: box.top + chart.chartArea.top }, horizontal);
		};
		var chartJsOptions = function (labels, zoom) {
			var o = {
				responsive: true,
				maintainAspectRatio: false,
				animation: false,
				interaction: { mode: "index", intersect: false },
				plugins: { legend: { position: "bottom", labels: { color: ink, usePointStyle: true, boxWidth: 7, boxHeight: 7, padding: 14 } }, tooltip: { enabled: false, external: chartJsTip } },
				scales: {
					x: { ticks: { color: ink, autoSkip: true, maxTicksLimit: cfg.mobile ? 6 : 12, maxRotation: 0 }, grid: { display: false }, border: { color: grid } },
					y: { beginAtZero: true, ticks: { color: ink, precision: 0 }, grid: { color: grid }, border: { display: false } }
				}
			};
			if (zoom) {
				o.plugins.zoom = { zoom: { drag: { enabled: true, backgroundColor: "rgba(128,128,128,0.2)" }, wheel: { enabled: true, modifierKey: "ctrl" }, mode: "x" }, pan: { enabled: true, mode: "x", modifierKey: "shift" } };
			}
			return o;
		};
		var chartJsClick = function (o, mode, onClick) {
			if (!onClick) { return; }
			o.onClick = function (evt, els, chart) {
				if (dragged()) { return; }
				var hit = chart.getElementsAtEventForMode(evt, mode, { intersect: mode === "nearest" }, false);
				if (!hit.length) { return; }
				if (mode === "nearest") { onClick(hit[0].index, hit[0].datasetIndex); return; }
				// A line chart: the day, and which line when a point was hit (2026-12-24, for the search engines).
				var on = chart.getElementsAtEventForMode(evt, "nearest", { intersect: true }, false).filter(function (h) { return h.index === hit[0].index; });
				onClick(hit[0].index, on.length ? on[0].datasetIndex : -1);
			};
			o.onHover = function (evt, els) { evt.native.target.style.cursor = els.length ? "pointer" : "default"; };
		};
		// The value axis fits the days shown, again after each zoom or move (see fitTop); Reset zoom fits the whole period.
		var chartJsFit = function (o, labels, series, stacked) {
			var f = fitTop(labels, series, stacked, 0, labels.length - 1);
			o.scales.y.max = f.top; o.scales.y.ticks.stepSize = f.unit;
			var refit = function (ctx) {
				var c = ctx.chart, a = Math.max(0, Math.floor(c.scales.x.min)), b = Math.min(labels.length - 1, Math.ceil(c.scales.x.max));
				if (!(b >= a)) { return; }
				var g = fitTop(labels, series, stacked, a, b), named = offTop(series, g.over), changed = false;
				c.data.datasets.forEach(function (ds, k) { if (named[k] && ds.label !== named[k].name) { ds.label = named[k].name; changed = true; } });
				if (c.options.scales.y.max !== g.top || changed) { c.options.scales.y.max = g.top; c.options.scales.y.ticks.stepSize = g.unit; c.update("none"); }
			};
			o.plugins.zoom.zoom.onZoomComplete = refit; o.plugins.zoom.pan.onPanComplete = refit;
			return f.over;
		};
		draw.line = function (id, labels, series, onClick) {
			var o = chartJsOptions(labels, true);
			series = offTop(series, chartJsFit(o, labels, series, false));
			chartJsClick(o, "index", onClick);
			o.plugins.legend.display = series.length > 1;
			chartJsMake(id, { type: "line", data: { labels: labels, datasets: series.map(function (s) {
				return { label: s.name, data: s.data, borderColor: s.color, backgroundColor: s.color, borderDash: s.dash ? [6, 4] : [], borderWidth: 2, pointRadius: labels.length <= 40 ? 3 : 0, pointHoverRadius: 5 };
			}) }, options: o });
		};
		draw.columns = function (id, labels, series, stacked, onClick) {
			var o = chartJsOptions(labels, true);
			chartJsFit(o, labels, series, stacked);
			chartJsClick(o, "nearest", onClick);
			o.scales.x.stacked = !!stacked;
			o.scales.y.stacked = !!stacked;
			chartJsMake(id, { type: "bar", data: { labels: labels, datasets: series.map(function (s) {
				return { label: s.name, data: s.data, backgroundColor: s.color, borderWidth: 0, borderRadius: stacked ? 0 : 3, categoryPercentage: 0.7, barPercentage: 0.9 };
			}) }, options: o });
		};
		draw.bars = function (id, labels, values, barColor, onClick) {
			var o = chartJsOptions(labels, false);
			o.indexAxis = "y";
			o.interaction = { mode: "nearest", axis: "y", intersect: false };
			o.plugins.legend.display = false;
			o.scales = {
				x: { beginAtZero: true, ticks: { color: ink, precision: 0 }, grid: { color: grid }, border: { display: false } },
				y: { ticks: { color: ink, autoSkip: false, callback: function (v) { var t = String(labels[v]); return t.length > 38 ? t.slice(0, 36) + "\u2026" : t; } }, grid: { display: false } }
			};
			if (onClick) {
				o.onClick = function (evt, els) { if (els.length) { onClick(els[0].index); } };
				o.onHover = function (evt, els) { evt.native.target.style.cursor = els.length ? "pointer" : "default"; };
			}
			chartJsMake(id, { type: "bar", data: { labels: labels, datasets: [{ label: "Reads", data: values, backgroundColor: barColor, borderWidth: 0, borderRadius: { topRight: 4, bottomRight: 4 }, barPercentage: 0.7 }] }, options: o });
		};
		draw.resetZoom = function () {
			$.each(charts, function (id, c) {
				if (!c || !c.resetZoom) { return; }
				c.resetZoom("none");
				if (c.statsFullTop !== undefined) {
					c.options.scales.y.max = c.statsFullTop; c.options.scales.y.ticks.stepSize = c.statsFullUnit;
					c.data.datasets.forEach(function (ds, k) { if (c.statsFullLabels[k] !== undefined) { ds.label = c.statsFullLabels[k]; } });
					c.update("none");
				}
			});
		};
		draw.ready = function (go) {
			if (window.Chart && window.ChartZoom) { go(); return; }
			// The libraries are UMD: with an AMD loader on the page they would become modules and not window.Chart, so it is hidden while they load.
			var amd = window.define;
			window.define = undefined;
			$.ajax({ url: cfg.chartJs, dataType: "script", cache: true })
				.then(function () { return $.ajax({ url: cfg.zoomJs, dataType: "script", cache: true }); })
				.always(function () { window.define = amd; })
				.then(function () { if (window.ChartZoom) { Chart.register(window.ChartZoom); } go(); })
				.fail(function () { window.define = amd; $("#statsStatus").html('<span class="statsError">The chart library could not be loaded (assets/libs/chartjs).</span>'); });
		};
	}

	/* ************************************************************************************************
		Drill-downs (2026-12-20, owner: "a drill down from the countries chart to the details, I would like drill down charts on
		the other charts as well"). Clicking something opens a panel at the foot of its card, from api/Statistics.cfc getDrill;
		each step inside it can be clicked too, and Back goes up one. A new period closes them.
	************************************************************************************************ */
	var drillSeq = 0;
	function cardOf(id) { return $("#" + id).closest(".statsCard"); }
	function rangeOf(d, i) {
		var b = d.buckets[i];
		return { from: b.from, to: i + 1 < d.buckets.length ? daysBefore(d.buckets[i + 1].from, 1) : d.to, label: b.label };
	}
	/* Drill-downs, each in its own window (2026-12-26, owner: "we should also add the drill down stuff you just built into the charts
	as a new window too"; before, from 2026-12-22, one window with Back). A click on a chart, or on something inside a details window,
	opens a new Kendo window, not modal, a little below and to the right of the one in front; closing it shows the one underneath.
	Clicking the same thing again (the same kind, key and days) brings its window forward instead of opening another. The first opens
	on the right in the top third of the screen; on a phone each fills most of the screen. A new period closes them all. */
	var drills = {}, drillSeq = 0;
	function drillSig(e) { return [e.kind, e.key, e.from, e.to].join("|"); }
	function drillList() { return Object.keys(drills).map(function (k) { return drills[k]; }).filter(function (c) { return c.win && c.win.wrapper.is(":visible"); }); }
	function zOf(c) { return parseInt(c.win.wrapper.css("z-index"), 10) || 0; }
	function topDrill() { var list = drillList(); list.sort(function (a, b) { return zOf(b) - zOf(a); }); return list[0] || null; }
	// The window in front carries statsDrillTop (for the tests and for anything that wants "the details window").
	function markTop() { var t = topDrill(); $(".statsDrillWin").removeClass("statsDrillTop"); if (t) { t.el.addClass("statsDrillTop"); } }
	function makeDrill(e) {
		var n = ++drillSeq, base = root.attr("id") + "Drill" + n;
		var el = $('<div class="statsDrillWin" id="' + base + '"><div class="statsDrill"><div class="statsNote statsDrillNote"></div><div class="statsChart statsDrillChart" id="' + base + 'Chart"></div><div class="statsDrillBody"></div></div></div>').appendTo(document.body);
		var ctx = { el: el, e: e, sig: drillSig(e), result: null, p: el.find(".statsDrill") };
		el.kendoWindow({
			title: "Details", modal: false, visible: false, resizable: true, actions: ["Maximize", "Close"],
			width: cfg.mobile ? "96%" : Math.min(620, Math.round(window.innerWidth * 0.45)), height: cfg.mobile ? "85%" : Math.round(window.innerHeight * 0.7),
			resize: function () { redrawDrill(ctx); }, maximize: function () { setTimeout(function () { redrawDrill(ctx); }, 50); }, restore: function () { setTimeout(function () { redrawDrill(ctx); }, 50); },
			activate: markTop,
			close: function () { if (drills[ctx.sig] === ctx) { delete drills[ctx.sig]; } var id = base + "Chart"; if (charts[id] && charts[id].destroy) { charts[id].destroy(); delete charts[id]; } setTimeout(markTop, 0); },
			deactivate: function () { setTimeout(function () { if (ctx.win) { ctx.win.destroy(); ctx.win = null; } markTop(); }, 0); }
		});
		ctx.win = el.data("kendoWindow");
		ctx.win.wrapper.on("mousedown", function () { setTimeout(markTop, 0); });
		drills[ctx.sig] = ctx;
		return ctx;
	}
	function placeDrill(ctx, behind) {
		if (cfg.mobile) { ctx.win.center(); return; }
		var vw = window.innerWidth, vh = window.innerHeight, w = Math.min(620, Math.round(vw * 0.45));
		var top = Math.max(8, Math.round(vh * 0.08)), h = Math.min(Math.round(vh * 0.7), vh - top - 24), left = Math.max(8, vw - w - 32);
		if (behind && behind.win) {
			// A step down and to the right of the window in front, kept on screen (back to the left edge of the column when it runs out).
			var at = behind.win.wrapper.offset();
			top = at.top - window.pageYOffset + 28; left = at.left - window.pageXOffset + 28;
			if (left + w > vw - 8) { left = Math.max(8, vw - w - 32 - 28 * 4); }
			if (top + 120 > vh) { top = Math.max(8, Math.round(vh * 0.08)); }
			h = Math.min(h, vh - top - 24);
		}
		ctx.win.setOptions({ width: w, height: h, position: { top: top + window.pageYOffset, left: left + window.pageXOffset } });
	}
	// card: the chart that was clicked (kept for the callers; the window no longer opens beside it). keep: from inside a window.
	function drill(card, kind, key, from, to, label, keep) {
		var e = { kind: kind, key: key, from: from || state.from, to: to || state.to, label: label || "" };
		var open = drills[drillSig(e)];
		tipHide();
		if (open && open.win) { open.win.toFront(); markTop(); return; }
		var behind = topDrill(), ctx = makeDrill(e);
		placeDrill(ctx, behind);
		ctx.win.open(); ctx.win.toFront(); markTop();
		loadDrill(ctx);
	}
	function loadDrill(ctx) {
		var p = ctx.p, e = ctx.e;
		p.addClass("statsLoading");
		$.getJSON(cfg.drillUrl + "&kind=" + encodeURIComponent(e.kind) + "&key=" + encodeURIComponent(e.key) + "&fromDay=" + e.from + "&toDay=" + e.to + "&grain=" + (e.from === state.from && e.to === state.to ? state.grain : "")).done(function (r) {
			p.removeClass("statsLoading");
			if (!ctx.win) { return; }
			if (!r || typeof r !== "object" || r.error) { p.find(".statsDrillNote").html('<span class="statsError">' + esc(r && r.error ? r.error : "This could not be loaded.") + "</span>"); return; }
			ctx.result = r;
			showDrill(ctx, r);
			ctx.win.element.scrollTop(0);
		}).fail(function () { p.removeClass("statsLoading"); p.find(".statsDrillNote").html('<span class="statsError">This could not be loaded.</span>'); });
	}
	function closeDrills() { drillList().forEach(function (c) { c.win.close(); }); }
	function redrawDrill(ctx) { if (ctx.win && ctx.result && ctx.win.wrapper.is(":visible")) { showDrill(ctx, ctx.result); } }
	function redrawDrills() { drillList().forEach(redrawDrill); }
	// The windows go with the Statistics window (or the window the chart sits in).
	var drillWatch = setInterval(function () { if (!document.body.contains(root[0])) { clearInterval(drillWatch); Object.keys(drills).forEach(function (k) { var c = drills[k]; if (c.win) { c.win.destroy(); c.win = null; } }); drills = {}; } }, 1500);
	var visitsPoint = null;
	var kindWords = { visits: "", country: "Country", region: "Region", city: "City", site: "Site", engine: "Search engine", type: "Kind of site", engagement: "", hour: "", post: "Post" };
	function showDrill(ctx, r) {
		var e = ctx.e, p = ctx.p, body = p.find(".statsDrillBody").empty(), chartEl = p.find(".statsDrillChart"), id = chartEl.attr("id");
		var period = e.from === e.to ? shortDate(e.from) : shortDate(e.from) + " to " + shortDate(e.to);
		ctx.win.title((kindWords[r.kind] ? kindWords[r.kind] + ": " : "") + (r.title || e.key || "Straight in") + " \u00B7 " + (e.label || period));
		p.find(".statsDrillNote").text(r.note || "");
		var buckets = r.buckets || [];
		if (buckets.length > 1 && buckets.some(function (b) { return b.people > 0; })) {
			chartEl.show();
			// A point narrows the window to its day (or week, or month), with its visitors (2026-12-26, owner: "In the city drill downs,
			// can you show the ip addresses when i click on a point here?").
			draw.line(id, buckets.map(function (b) { return b.label; }), [{ name: "People", data: buckets.map(function (b) { return b.people; }), color: color("--s1") }], function (i) {
				if (i < 0 || !buckets[i]) { return; }
				var to = i + 1 < buckets.length ? daysBefore(buckets[i + 1].from, 1) : e.to;
				if (buckets[i].from === e.from && to === e.to) { return; }
				drill(null, e.kind, e.key, buckets[i].from, to, buckets[i].label, true);
			});
		} else {
			if (charts[id] && charts[id].destroy) { charts[id].destroy(); delete charts[id]; }
			chartEl.empty().hide();
		}
		var section = function (heading, items, next) {
			if (!items || !items.length) { return; }
			var box = $("<div></div>").appendTo(body);
			if (heading) { box.append('<h4 class="statsDrillHeading">' + esc(heading) + "</h4>"); }
			var list = $("<div></div>").appendTo(box);
			rows(list, items, color("--s1"), function (i) { return esc(i.name); }, function (i) { return i.people; },
				function (i) { return i.name + ": " + i.people + " people, " + i.visits + " visits"; },
				function (i) { drill(null, next || i.next, String(i.key), e.from, e.to, e.label, true); });
		};
		if (r.kind === "visits") {
			if (visitsPoint && e.from === (rangeOf(state.data, visitsPoint.i) || {}).from) {
				var down = $('<button type="button" class="k-button statsDrillNarrow">' + (visitsPoint.grain === "month" ? "Show its weeks" : "Show its days") + "</button>").appendTo(body);
				var at = visitsPoint.i;
				down.on("click", function () { ctx.win.close(); narrowTo(at); });
			}
			if (r.visits) {
				body.append('<div class="statsNote">' + num(r.visits) + (r.visits === 1 ? " visit" : " visits") + " by " + num(r.peopleCount || 0) + (r.peopleCount === 1 ? " visitor" : " visitors") + ". People are each visitor once a day.</div>");
				section("Posts read", r.posts, "post");
				if (r.pages && r.pages.length) {
					var pbox = $("<div></div>").appendTo(body);
					pbox.append('<h4 class="statsDrillHeading">Other pages</h4>');
					rows($("<div></div>").appendTo(pbox), r.pages, color("--s1"), function (x) { return esc(x.name); }, function (x) { return x.people; }, function (x) { return x.name + ": " + x.people + " people, " + x.visits + " visits"; });
				}
				visitorsSection(body, e, r);
				section("Where they came from", r.sites, "site");
				section("Countries", r.countries, "country");
			} else if (!r.note) {
				body.append('<div class="statsNote">Nothing in the visitor log for this.</div>');
			}
		} else if (r.kind === "hour" || r.kind === "post") {
			body.append('<div class="statsNote">' + num(r.visits) + (r.visits === 1 ? " visit" : " visits") + ". People are each visitor once a day.</div>");
			if (r.kind === "hour") { section("Posts read", r.posts, "post"); }
			section("Where they came from", r.sites, "site");
			section("Countries", r.countries, "country");
			if (r.visits) { visitorsSection(body, e, r); } else { body.append('<div class="statsNote">Nothing in the visitor log for this.</div>'); }
		} else if (r.kind === "engagement") {
			var links = { comments: 1, subscribers: 26 };
			if (r.list.length) {
				body.append('<table class="statsTable statsDrillTable"><thead><tr><th>When</th><th>Who</th><th>Post</th><th></th></tr></thead><tbody>' + r.list.map(function (x) {
					return "<tr><td>" + esc(x.date) + "</td><td>" + esc(x.who) + "</td><td>" + esc(x.post) + '</td><td class="statsDrillText">' + esc(x.text) + "</td></tr>";
				}).join("") + "</tbody></table>");
			} else {
				body.append('<div class="statsNote">None in this period.</div>');
			}
			if (links[e.key]) { body.append('<div class="statsNote"><a href="javascript:createAdminInterfaceWindow(' + links[e.key] + ');">Open them in the admin</a></div>'); }
		} else {
			// Straight in has no sites to list.
			if (!(r.kind === "type" && e.key === "Straight in")) { section(r.kind === "country" ? "Regions" : r.kind === "region" ? "Cities" : r.kind === "type" || r.kind === "engine" ? "Sites" : "", r.items); }
			// A search engine (or all of them): the pages people landed on, linked, and the search words where the address had them.
			if (r.landing) {
				var link = function (x) { return x.url ? '<a href="' + esc(x.url) + '" target="_blank" rel="noopener">' + esc(x.name) + "</a>" : esc(x.name); };
				var plain = function (heading, items) {
					if (!items.length) { return; }
					var box = $("<div></div>").appendTo(body);
					box.append('<h4 class="statsDrillHeading">' + esc(heading) + "</h4>");
					rows($("<div></div>").appendTo(box), items, color("--s1"), heading === "Search words" ? function (x) { return esc(x.name); } : link, function (x) { return x.people; },
						function (x) { return x.name + ": " + x.people + " people, " + x.visits + " visits"; });
				};
				plain("Pages they landed on", r.landing);
				plain("Search words", r.words || []);
				if (r.landingNote) { body.append('<div class="statsNote">' + esc(r.landingNote) + "</div>"); }
			}
			visitorsSection(body, e, r);
		}
		// Never a blank window (2026-12-26, owner: "is there a reason why this did not get to the ip details?"): when nothing at all came
		// back, say so. An answer without a visitors list is a server still running the code from before an update: restarting the
		// blog's application (or the server) loads the new code.
		if (!body.children().length && !chartEl.is(":visible") && !$.trim(p.find(".statsDrillNote").text())) {
			body.append('<div class="statsNote">' + (r.visitors === undefined && /^(country|region|city|site|engine|type|post|hour|visits)$/.test(r.kind)
				? "Nothing came back for this. If the blog was just updated, restart its application so the new Statistics code is used."
				: "Nothing in the visitor log for this.") + "</div>");
		}
	}
	/* The visitors behind a drill-down (2026-12-26, owner: "can you show the ip addresses when i click on a point here?", then "yes"
	to every chart that can): addresses shortened (203.0.113.x) until Show addresses, which the admin log notes, as Visitor Paths
	does. A visitor opens their own window. Only what the visitor log still has. */
	function visitorsSection(body, e, r) {
		if (!r.visitors) { return; }
		var box = $('<div class="statsVisitorList"></div>').appendTo(body);
		box.append('<h4 class="statsDrillHeading">Visitors' + (r.visitorCount > r.visitors.length ? " (the " + r.visitors.length + " with the most visits, of " + num(r.visitorCount) + ")" : r.visitorCount ? " (" + num(r.visitorCount) + ")" : "") + "</h4>");
		var list = $("<div></div>"), note = $('<div class="statsNote statsVisitorNote"></div>');
		var show = function (vs) {
			rows(list, vs, color("--s2"), function (x) { return esc(x.ip || "No address kept") + (x.place ? " \u00B7 " + esc(x.place) : ""); }, function (x) { return x.visits; },
				function (x) { return "Visitor " + x.id + (x.place ? ", " + x.place : "") + ": " + x.visits + (x.visits === 1 ? " visit" : " visits") + " on " + x.days + (x.days === 1 ? " day" : " days") + (x.last ? ", last " + x.last : ""); },
				function (x) { createAdminInterfaceWindow(63, Number(x.id)); });
			list.children(".statsRow").attr("title", function () { return $(this).find(".statsRowName").attr("title") + ". Click to open the visitor."; });
		};
		if (r.visitors.length) {
			var btn = $('<button type="button" class="k-button statsShowIp">Show addresses</button>');
			if (r.ipShown) { btn.prop("disabled", true).text("Addresses shown"); }
			box.append(btn, list);
			show(r.visitors);
			btn.on("click", function () {
				btn.prop("disabled", true);
				$.getJSON(cfg.visitorsUrl + "&kind=" + encodeURIComponent(e.kind) + "&key=" + encodeURIComponent(e.key) + "&fromDay=" + e.from + "&toDay=" + e.to + "&showIp=true").done(function (v) {
					if (!v || typeof v !== "object" || v.error || !v.visitors) { btn.prop("disabled", false); note.html('<span class="statsError">' + esc(v && v.error ? v.error : "The addresses could not be loaded.") + "</span>"); return; }
					r.visitors = v.visitors; r.ipShown = true; r.visitorNote = v.visitorNote;
					show(v.visitors);
					btn.text("Addresses shown");
					note.text(v.visitorNote || "");
				}).fail(function () { btn.prop("disabled", false); note.html('<span class="statsError">The addresses could not be loaded.</span>'); });
			});
		}
		box.append(note.text(r.visitorNote || ""));
	}

	// A drag zooms: the click at its end isn't a click on the chart.
	var downAt = null, upAt = null;
	root.on("mousedown", ".statsChart", function (ev) { downAt = { x: ev.pageX, y: ev.pageY }; upAt = null; });
	root.on("mouseup", ".statsChart", function (ev) { upAt = { x: ev.pageX, y: ev.pageY }; });
	function dragged() { return !!(downAt && upAt && Math.abs(downAt.x - upAt.x) + Math.abs(downAt.y - upAt.y) > 6); }

	// The people chart: a month opens its weeks, a week its days. Back (in the toolbar) goes back up.
	function narrowTo(i) {
		var d = state.data;
		if (!d || d.grain === "day" || !d.buckets[i]) { return; }
		var r = rangeOf(d, i);
		state.history.push({ from: state.from, to: state.to, grain: state.grain });
		state.from = r.from; state.to = r.to; state.grain = d.grain === "month" ? "week" : "day";
		root.find(".statsPeriods .k-button").removeClass("k-primary");
		load();
	}
	$("#statsBack").on("click", function () {
		var h = state.history.pop();
		if (!h) { return; }
		state.from = h.from; state.to = h.to; state.grain = h.grain;
		load();
	});

	/* ************************************************************************************************
		The window
	************************************************************************************************ */
	function changeText(now, before, words) {
		if (!before) { return now ? "None in " + words : ""; }
		var pct = Math.round((now - before) / before * 100);
		return (pct >= 0 ? "\u25B2 " : "\u25BC ") + Math.abs(pct) + "% on " + words;
	}

	function tiles(d) {
		var words = "the " + d.days + (d.days === 1 ? " day" : " days") + " before";
		var change = function (now, before) { return d.previousPartial ? "Not enough history before this period to compare" : changeText(now, before, words); };
		var people = d.totals.uniquePeople !== "" && d.totals.uniquePeople !== null && d.totals.uniquePeople !== undefined;
		var list = [
			{ go: "statsVisitors", label: "People", value: people ? d.totals.uniquePeople : d.totals.people, note: people ? "each visitor once" : "visitors a day, added up" },
			{ go: "statsVisitors", label: "Visits", value: d.totals.visits, note: change(d.totals.visits, d.previousTotals.visits) },
			{ go: "statsPosts", label: "Post reads", value: d.totals.reads, note: change(d.totals.reads, d.previousTotals.reads) },
			{ go: "statsVisitors", label: "Bots (not counted)", value: d.totals.bots, note: "bot visitors a day, added up" },
			{ go: "statsEngagement", label: "Comments", value: d.totals.comments, note: "approved" },
			{ go: "statsEngagement", label: "Likes", value: d.totals.likes, note: "on posts" },
			{ go: "statsEngagement", label: "New subscribers", value: d.totals.subscribers, note: "confirmed" }
		];
		if (d.hasFediverse) { list.push({ go: "statsEngagement", label: "New followers", value: d.totals.followers, note: "in the fediverse, still following" }); }
		$("#statsTiles").html(list.map(function (t) {
			return '<div class="statsTile k-content statsLink" data-go="' + t.go + '" title="Show its chart"><div class="statsTileLabel">' + esc(t.label) + '</div><div class="statsTileValue">' + num(t.value) + '</div><div class="statsTileNote">' + esc(t.note) + "</div></div>";
		}).join(""));
	}

	function rows(id, items, barColor, nameOf, valueOf, titleOf, onClick) {
		var max = Math.max.apply(null, items.map(valueOf).concat([1]));
		var target = typeof id === "string" ? $("#" + id) : id;
		target.html(items.length ? items.map(function (item) {
			return '<div class="statsRow"><span class="statsRowName" title="' + esc(titleOf ? titleOf(item) : nameOf(item)) + '">' + nameOf(item) + '</span>'
				+ '<span><span class="statsRowBar" style="display:block; width:' + Math.max(1, valueOf(item) / max * 100) + "%; background:" + barColor + '"></span></span>'
				+ "<span>" + num(valueOf(item)) + "</span></div>";
		}).join("") : '<div class="statsNote">Nothing in this period.</div>');
		if (onClick) {
			target.children(".statsRow").each(function (i) { $(this).addClass("statsLink").attr("title", "Click to see more").on("click", function () { onClick(items[i]); }); });
		}
	}

	function heat(d) {
		var days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
		var max = 1, w, h, html;
		var ramp = root.hasClass("statsDark") ? ["#1757ac", "#1b64be", "#2370cd", "#257de0", "#338ced", "#519ced", "#84b9f3"] : ["#cce3fd", "#9dc8f7", "#6aabf1", "#338ced", "#2370cd", "#1757ac", "#0e3d7e"];
		for (w = 0; w < 7; w++) { for (h = 0; h < 24; h++) { max = Math.max(max, d.hours[w][h]); } }
		html = '<table class="statsHeat" aria-label="Visits by weekday and hour"><thead><tr><th style="width: 36px"></th>';
		for (h = 0; h < 24; h++) { html += "<th>" + (h % 3 === 0 ? (h === 0 ? "12a" : h < 12 ? h + "a" : h === 12 ? "12p" : (h - 12) + "p") : "") + "</th>"; }
		html += "</tr></thead><tbody>";
		for (w = 0; w < 7; w++) {
			html += "<tr><th>" + days[w] + "</th>";
			for (h = 0; h < 24; h++) {
				var v = d.hours[w][h];
				var bg = v ? ramp[Math.min(ramp.length - 1, Math.floor(v / max * ramp.length))] : "rgba(128,128,128,0.12)";
				html += '<td class="statsLink" data-slot="' + (w + 1) + "|" + h + '" style="background:' + bg + '" title="' + days[w] + " " + (h < 10 ? "0" : "") + h + ":00 " + num(v) + (v === 1 ? " visit" : " visits") + ': click to see what was read"></td>';
			}
			html += "</tr>";
		}
		$("#statsHours").html(html + "</tbody></table>");
	}

	function table(d) {
		var cols = [["label", "Period"], ["people", "People a day, added up"], ["visits", "Visits"], ["reads", "Post reads"], ["bots", "Bots"], ["comments", "Comments"], ["likes", "Likes"], ["subscribers", "Subscribers"]];
		if (d.hasFediverse) { cols.push(["followers", "Followers"]); }
		$("#statsTableWrap").html('<table class="statsTable"><thead><tr>' + cols.map(function (c) { return "<th>" + esc(c[1]) + "</th>"; }).join("") + "</tr></thead><tbody>"
			+ d.buckets.map(function (b) { return "<tr>" + cols.map(function (c) { return "<td>" + (c[0] === "label" ? esc(b.label) : num(b[c[0]])) + "</td>"; }).join("") + "</tr>"; }).join("")
			+ "</tbody></table>");
	}

	function render(d) {
		tipHide();
		var labels = d.buckets.map(function (b) { return b.label; });
		var grainWord = { day: "day", week: "week", month: "month" }[d.grain];
		tiles(d);
		$("#statsVisitorsNote").text("Each point is a " + grainWord + ". The dashed line is people in the " + d.days + " days before (" + shortDate(d.previousFrom) + " to " + shortDate(d.previousTo) + ").");
		$("#statsBack").toggle(state.history.length > 0);
		$("#statsVisitorsNote").append(d.grain === "day" ? "" : " Click a " + grainWord + " to see its " + (d.grain === "month" ? "weeks" : "days") + ".");
		draw.line("statsVisitors", labels, [
			{ name: "People", data: d.buckets.map(function (b) { return b.people; }), color: color("--s1") },
			{ name: "Post reads", data: d.buckets.map(function (b) { return b.reads; }), color: color("--s2") },
			{ name: "People, the period before", data: d.buckets.map(function (b, i) { return d.previous[i] ? d.previous[i].people : null; }), color: color("--sPrev"), dash: true }
		], function (i) {
			// A point (2026-12-24, owner: "can you show the pages and posts, and people details when a point is clicked?"): its day, week or
			// month in the details window; a week or month there also offers its days or weeks (what a click did before).
			var r = rangeOf(d, i);
			if (!r) { return; }
			visitsPoint = d.grain === "day" ? null : { i: i, grain: d.grain };
			drill(cardOf("statsVisitors"), "visits", "", r.from, r.to, r.label);
		});
		table(d);
		draw.columns("statsSources", labels, [
			{ name: "Search (" + num(d.sourceTotals["Search"]) + ")", data: d.buckets.map(function (b) { return b.sources["Search"]; }), color: color("--s1") },
			{ name: "Social (" + num(d.sourceTotals["Social"]) + ")", data: d.buckets.map(function (b) { return b.sources["Social"]; }), color: color("--s2") },
			{ name: "Other sites (" + num(d.sourceTotals["Other site"]) + ")", data: d.buckets.map(function (b) { return b.sources["Other site"]; }), color: color("--s3") },
			{ name: "Straight in (" + num(d.sourceTotals["Straight in"]) + ")", data: d.buckets.map(function (b) { return b.sources["Straight in"]; }), color: color("--s4") }
		], true, function (i, s) {
			var types = ["Search", "Social", "Other site", "Straight in"], r = rangeOf(d, i);
			if (s >= 0 && r) { drill(cardOf("statsSources"), "type", types[s], r.from, r.to, r.label); }
		});
		engines(d, labels, grainWord);
		var typeColor = { "Search": "--s1", "Social": "--s2", "Other site": "--s3", "Straight in": "--s4" };
		rows("statsSites", d.sites, color("--s1"),
			function (s) { return '<span class="statsDot" style="background:' + color(typeColor[s.type] || "--s3") + '" title="' + esc(s.type) + '"></span>' + (s.site ? esc(s.site) : "<i>Straight in</i>"); },
			function (s) { return s.people; },
			function (s) { return (s.site || "Straight in") + " (" + s.type + "): " + s.people + " people, " + s.visits + " visits"; },
			function (s) { drill(cardOf("statsSites"), "site", s.site || ""); });
		if (d.countries.length) {
			rows("statsCountries", d.countries, color("--s1"), function (c) { return esc(c.country || c.countryCode); }, function (c) { return c.people; }, null,
				function (c) { drill(cardOf("statsCountries"), "country", c.countryCode); });
			if (d.geoCredit && d.geoCredit.text) {
				$("#statsCountries").append('<div class="statsNote"><a href="' + esc(d.geoCredit.url) + '" target="_blank" rel="noopener">' + esc(d.geoCredit.text) + "</a></div>");
			}
		} else {
			$("#statsCountries").html('<div class="statsNote">Countries show while the Visitor locations plugin is on (<a href="javascript:createAdminInterfaceWindow(134);">Plugins</a>), from the day it was turned on.</div>');
		}
		if (d.posts.length) {
			draw.bars("statsPosts", d.posts.map(function (p) { return p.title + (p.isPage ? " (page)" : ""); }), d.posts.map(function (p) { return p.reads; }), color("--s1"), function (i) { if (d.posts[i]) { showPost(d.posts[i], true); } });
		} else {
			if (charts.statsPosts && charts.statsPosts.destroy) { charts.statsPosts.destroy(); delete charts.statsPosts; }
			$("#statsPosts").html('<div class="statsNote">No posts read in this period.</div>');
		}
		$("#statsEngagementNote").text("Approved comments, likes on posts and confirmed subscribers" + (d.hasFediverse ? ", and fediverse followers who still follow" : "") + ", each " + grainWord + ".");
		var engagement = [
			{ name: "Comments", data: d.buckets.map(function (b) { return b.comments; }), color: color("--s1") },
			{ name: "Likes", data: d.buckets.map(function (b) { return b.likes; }), color: color("--s2") },
			{ name: "Subscribers", data: d.buckets.map(function (b) { return b.subscribers; }), color: color("--s3") }
		];
		if (d.hasFediverse) { engagement.push({ name: "Followers", data: d.buckets.map(function (b) { return b.followers; }), color: color("--s4") }); }
		draw.columns("statsEngagement", labels, engagement, false, function (i, s) {
			var fields = ["comments", "likes", "subscribers", "followers"], r = rangeOf(d, i);
			if (s >= 0 && r) { drill(cardOf("statsEngagement"), "engagement", fields[s], r.from, r.to, r.label); }
		});
		heat(d);
		redrawDrills();
		if (state.postId) {
			var again = d.posts.filter(function (p) { return p.postId === state.postId; })[0];
			if (again) { showPost(again); } else { $("#statsPostDetail").hide(); state.postId = 0; }
		}
	}

	/* Search engines (2026-12-19). Color follows the engine, never its rank: Google, Bing, DuckDuckGo and Yahoo keep their own colors,
	and every other engine is one gray line, "Other engines". The list under the chart names each engine. */
	function engines(d, labels, grainWord) {
		var own = [["Google", "--s1"], ["Bing", "--s2"], ["DuckDuckGo", "--s3"], ["Yahoo", "--s4"]];
		var list = d.engines || [];
		var named = own.map(function (o) { return o[0]; });
		var total = function (name) { var e = list.filter(function (x) { return x.name === name; })[0]; return e ? e.people : 0; };
		var others = list.filter(function (e) { return named.indexOf(e.name) < 0; });
		var otherTotal = others.reduce(function (s, e) { return s + e.people; }, 0);
		var series = own.filter(function (o) { return total(o[0]) > 0; }).map(function (o) {
			return { name: o[0] + " (" + num(total(o[0])) + ")", engine: o[0], data: d.buckets.map(function (b) { return (b.engines || {})[o[0]] || 0; }), color: color(o[1]) };
		});
		if (otherTotal > 0) {
			series.push({ name: "Other engines (" + num(otherTotal) + ")", data: d.buckets.map(function (b) {
				var s = 0, e = b.engines || {}; for (var k in e) { if (named.indexOf(k) < 0) { s += e[k]; } } return s;
			}), color: color("--sPrev") });
		}
		$("#statsEnginesNote").text("People who came from each search engine, each " + grainWord + ". A visit counts when the search engine passed its address along; some browsers and private modes hide it, so this runs a little under the engines' own numbers.");
		if (!series.length) {
			if (charts.statsEngines && charts.statsEngines.destroy) { charts.statsEngines.destroy(); delete charts.statsEngines; }
			$("#statsEngines").html('<div class="statsNote">Nobody came from a search engine in this period.</div>');
			$("#statsEngineList").empty();
			return;
		}
		// A point: that engine's day, with the pages people landed on (2026-12-24, owner: "when I click on the search engines point, I
		// would like to see the pages and potentially search query if possible"); elsewhere on a day, or Other engines: every engine that day.
		draw.line("statsEngines", labels, series, function (i, s) {
			var r = rangeOf(d, i);
			if (!r) { return; }
			if (s >= 0 && series[s] && series[s].engine) { drill(cardOf("statsEngines"), "engine", series[s].engine, r.from, r.to, r.label); }
			else { drill(cardOf("statsEngines"), "type", "Search", r.from, r.to, r.label); }
		});
		var colorOf = function (name) { var o = own.filter(function (x) { return x[0] === name; })[0]; return color(o ? o[1] : "--sPrev"); };
		rows("statsEngineList", list, color("--s1"),
			function (e) { return '<span class="statsDot" style="background:' + colorOf(e.name) + '"></span>' + esc(e.name); },
			function (e) { return e.people; },
			function (e) { return e.name + ": " + e.people + " people, " + e.visits + " visits"; },
			function (e) { drill(cardOf("statsEngines"), "engine", e.name); });
	}

	// clicked: the reader clicked the post, so its drill-down opens; a reload of the period only refreshes it if its window is open.
	function showPost(post, clicked) {
		state.postId = post.postId;
		$.getJSON(cfg.postUrl + "&postId=" + encodeURIComponent(post.postId) + "&fromDay=" + state.from + "&toDay=" + state.to + "&grain=" + state.grain).done(function (s) {
			if (!s || s.error) { return; }
			$("#statsPostTitle").html(esc(s.title || post.title) + ' <span class="statsNote">&middot; <a href="javascript:createAdminInterfaceWindow(48, 0, 0, ' + Number(post.postId) + ');">its visits in the Visitor Log</a></span>');
			$("#statsPostDetail").show();
			// The same post's window, already open, comes forward rather than a second one.
			if (clicked) { drill(cardOf("statsPosts"), "post", String(post.postId)); }
			draw.line("statsPostChart", s.buckets.map(function (b) { return b.label; }), [
				{ name: "Reads", data: s.buckets.map(function (b) { return b.reads; }), color: color("--s2") },
				{ name: "People", data: s.buckets.map(function (b) { return b.people; }), color: color("--s1") }
			]);
		});
	}

	function status(d) {
		var parts = [];
		var start = d.summary.firstDay && (!d.logFrom || d.summary.firstDay < d.logFrom) ? d.summary.firstDay : d.logFrom;
		if (d.summary.pending > 0) {
			parts.push("Adding up " + num(d.summary.pending) + (d.summary.pending === 1 ? " earlier day" : " earlier days") + " of the visitor log in the background. Show again in a minute to see them.");
		}
		if (start && d.from < start) {
			parts.push("The numbers start on " + shortDate(start) + ": the visitor log had nothing earlier when the summary began.");
		}
		parts.push("Each day is added up once it ends and kept after the visitor log lets it go. Today is counted from the log as it is now.");
		$("#statsStatus").text(parts.join(" "));
	}

	function load() {
		root.addClass("statsLoading");
		$.getJSON(cfg.dataUrl + "&fromDay=" + state.from + "&toDay=" + state.to + "&grain=" + state.grain).done(function (d) {
			root.removeClass("statsLoading");
			if (!d || typeof d !== "object" || d.error) {
				$("#statsStatus").html('<span class="statsError">' + esc(d && d.error ? d.error : "The statistics could not be loaded.") + "</span>");
				return;
			}
			if (!state.data || state.data.from !== d.from || state.data.to !== d.to || state.data.grain !== d.grain) { closeDrills(); }
			state.data = d;
			state.from = d.from;
			state.to = d.to;
			$("#statsFrom").val(d.from);
			$("#statsTo").val(d.to);
			root.find(".statsGrains .k-button").each(function () { $(this).toggleClass("k-primary", $(this).data("grain") === d.grain); });
			status(d);
			render(d);
		}).fail(function () {
			root.removeClass("statsLoading");
			$("#statsStatus").html('<span class="statsError">The statistics could not be loaded.</span>');
		});
	}

	function period(days) {
		var today = ymd(new Date());
		state.days = days;
		root.find(".statsPeriods .k-button").each(function () { $(this).toggleClass("k-primary", String($(this).data("days")) === String(days)); });
		state.grain = "";
		state.history = [];
		state.to = today;
		if (days === "all") {
			var d = state.data;
			var start = d ? (d.summary.firstDay && (!d.logFrom || d.summary.firstDay < d.logFrom) ? d.summary.firstDay : d.logFrom) : "";
			state.from = start || daysBefore(today, 364);
		} else {
			state.from = daysBefore(today, Number(days) - 1);
		}
		load();
	}

	root.on("click", ".statsPeriods .k-button", function () { period($(this).data("days")); });
	root.on("click", ".statsGrains .k-button", function () { state.grain = $(this).data("grain"); load(); });
	$("#statsApply").on("click", function () {
		var f = $("#statsFrom").val(), t = $("#statsTo").val();
		if (!/^\d{4}-\d{2}-\d{2}$/.test(f) || !/^\d{4}-\d{2}-\d{2}$/.test(t)) { return; }
		root.find(".statsPeriods .k-button").removeClass("k-primary");
		state.from = f < t ? f : t;
		state.to = f < t ? t : f;
		state.grain = "";
		state.history = [];
		load();
	});
	root.on("click", ".statsHeat td.statsLink", function () { drill(cardOf("statsHours"), "hour", String($(this).data("slot")), "", "", ""); });
	root.on("click", ".statsTile.statsLink", function () {
		var el = document.getElementById($(this).data("go"));
		if (el) { el.closest(".statsCard").scrollIntoView({ behavior: "smooth", block: "start" }); }
	});
	$("#statsResetZoom").on("click", function () { draw.resetZoom(); });
	root.on("click", ".statsCardReset", function (e) { e.preventDefault(); draw.resetZoom(); });

	// Enlarge (2026-12-18): one card over the whole screen, its chart as tall as the screen. Kendo draws at its size, so it is drawn again.
	var surface = (function () { var el = root[0], bg = ""; while (el && el.nodeType === 1) { bg = getComputedStyle(el).backgroundColor; if (bg && !/rgba?\(0, 0, 0, 0\)|transparent/.test(bg)) { return bg; } el = el.parentNode; } return "#ffffff"; })();
	root[0].style.setProperty("--statsSurface", surface);
	root.find(".statsCard > h3:first-child").each(function () {
		$(this).prepend('<button type="button" class="k-button statsEnlarge" title="Show this chart over the whole screen">Enlarge</button>');
		// The toolbar's Reset zoom is under the enlarged card (owner, 2026-12-18: "how do i reset the zoom?"): the card has its own, shown only while enlarged.
		if ($(this).parent().find(".statsChart").length) { $(this).find(".statsEnlarge").after('<button type="button" class="k-button statsCardReset" title="Show the whole period again">Reset zoom</button>'); }
	});
	function enlarge(card, big) {
		root.find(".statsCard.statsBig").not(card).removeClass("statsBig").find(".statsEnlarge").text("Enlarge");
		card.toggleClass("statsBig", big);
		card.find(".statsEnlarge").text(big ? "Close" : "Enlarge").attr("title", big ? "Back to the window (Esc)" : "Show this chart over the whole screen");
		if (cfg.kendo && state.data) { render(state.data); }
		if (big) { card.scrollTop(0); }
	}
	root.on("click", ".statsEnlarge", function (e) { e.preventDefault(); var card = $(this).closest(".statsCard"); enlarge(card, !card.hasClass("statsBig")); });
	document.addEventListener("keydown", function (e) {
		var big = root.find(".statsCard.statsBig");
		if (e.key === "Escape" && big.length && document.body.contains(root[0])) { e.stopPropagation(); e.preventDefault(); enlarge(big, false); }
	}, true);
	// Kendo charts draw at their size when made: draw them again when the window's width changes.
	if (cfg.kendo) {
		var resizeTimer = 0, drawnWidth = root.width();
		$(window).on("resize.statsWindow", function () { clearTimeout(resizeTimer); resizeTimer = setTimeout(function () { if ($("#statsRoot").length) { if (state.data && root.width() && root.width() !== drawnWidth) { drawnWidth = root.width(); render(state.data); } } else { $(window).off("resize.statsWindow"); } }, 200); });
	}
	// The window it sits in changes the period (Traffic Sources' buttons).
	root.on("statsPeriod", function (e, days) { if (String(days) !== String(state.days)) { period(days); } });
	draw.ready(function () { period(cfg.days); });
});
</script>
