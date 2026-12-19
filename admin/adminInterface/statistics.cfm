<!--- Statistics (window 138, 2026-12-17, owner: "enhanced statistics and charting", from the 5.x roadmap). Charts of the visitor log's
daily summary (models/services/Statistics.cfc, the StatDaily table) and of engagement, for a period: people and post reads over time
against the period before, where people came from, the most read posts (click one for its reads over time), countries, comments,
likes, subscribers and followers, and when people read (weekday by hour).
Kendo UI Professional's charts when the blog has the commercial license (owner: "If the users are using Kendo Pro, use the Kendo
charting widgets"); Kendo Core has no charts, so otherwise Chart.js 4 and its zoom plugin (assets/libs/chartjs, MIT), loaded only
here. Both draw the same numbers from api/Statistics.cfc. Zoom: drag across a time chart, Shift + drag moves along it (the mouse
wheel scrolls the window, it doesn't zoom); Reset zoom draws it again. Enlarge (2026-12-18, owner: "can we zoom into the charts? I
am trying to see the fine details but can't get a larger view") shows one card over the whole screen; Esc or Close puts it back, and
its own Reset zoom sits beside Close.
optArgs: the days to open with (7, 30, 90 or 365); 30 otherwise. Opened with createAdminInterfaceWindow(138, days). --->
<cfsilent>
<cfscript>
	statsDays = (structKeyExists(URL, "optArgs") and listFind("7,30,90,365", URL.optArgs)) ? URL.optArgs : 30;
	statsConfig = {
		"dataUrl": application.baseUrl & "/api/Statistics.cfc?method=getStatistics&csrfToken=" & csrfToken,
		"postUrl": application.baseUrl & "/api/Statistics.cfc?method=getPostSeries&csrfToken=" & csrfToken,
		"chartJs": application.baseUrl & "/assets/libs/chartjs/chart.umd.min.js",
		"zoomJs": application.baseUrl & "/assets/libs/chartjs/chartjs-plugin-zoom.min.js",
		"kendo": javaCast("boolean", application.kendoCommercial),
		"days": val(statsDays),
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
	#statsRoot .statsError { color: #d1242f; font-weight: bold; }
	@media (max-width: 900px) { #statsRoot .statsGrid { grid-template-columns: 1fr; } }
</style>
<cfoutput>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0">
	<tr><td class="#blockClass#">People are visitors who aren't bots, each counted once a day. Drag across a time chart to zoom in, and hold Shift and drag to move along it; Reset zoom shows the whole period again. Enlarge shows a chart over the whole screen, with its own Reset zoom (Esc to close).</td></tr>
</table>
</cfoutput>
<div id="statsRoot">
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
		<div class="statsCard statsWide">
			<h3>Where people came from</h3>
			<div class="statsNote">People from each kind of site, counted once a day. <a href="javascript:createAdminInterfaceWindow(117);">Traffic Sources</a> lists every site.</div>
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
		<div class="statsCard statsWide">
			<h3>Most read</h3>
			<div class="statsNote">Click a post to see its reads over the period.</div>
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
	var state = { from: "", to: "", grain: "", data: null, postId: 0 };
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
				categoryAxis: { categories: labels, labels: { color: ink, step: labelStep(id, labels.length), rotation: 0 }, majorGridLines: { visible: false }, line: { color: grid } },
				valueAxis: { labels: { color: ink, format: "n0" }, line: { visible: false }, majorGridLines: { color: grid }, min: 0 },
				tooltip: { visible: true, shared: true, format: "n0" },
				transitions: false
			};
			if (whole) { o.valueAxis.majorUnit = whole; }
			return o;
		};
		var kendoMake = function (id, options) {
			var el = $("#" + id);
			if (el.data("kendoChart")) { el.data("kendoChart").destroy(); el.empty(); }
			el.kendoChart(options);
			charts[id] = el.data("kendoChart");
		};
		draw.line = function (id, labels, series) {
			var o = kendoBase(id, labels, series, false);
			o.seriesDefaults = { type: "line", width: 2, markers: { visible: labels.length <= 40, size: 6 } };
			o.series = series.map(function (s) { return { name: s.name, data: s.data, color: s.color, dashType: s.dash ? "dash" : "solid" }; });
			o.pannable = { lock: "y", key: "shift" };
			o.zoomable = { mousewheel: false, selection: { lock: "y", key: "none" } };
			o.legend.visible = series.length > 1;
			kendoMake(id, o);
		};
		draw.columns = function (id, labels, series, stacked) {
			var o = kendoBase(id, labels, series, stacked);
			o.seriesDefaults = { type: "column", overlay: { gradient: "none" }, stack: !!stacked, gap: 0.4, spacing: 0.1, border: { width: 0 } };
			o.series = series.map(function (s) { return { name: s.name, data: s.data, color: s.color }; });
			o.pannable = { lock: "y", key: "shift" };
			o.zoomable = { mousewheel: false, selection: { lock: "y", key: "none" } };
			kendoMake(id, o);
		};
		draw.bars = function (id, labels, values, barColor, onClick) {
			var o = kendoBase(id, labels, [{ data: values }], false);
			o.categoryAxis.labels.step = 1;
			o.categoryAxis.labels.template = function (e) { var t = String(e.value); return t.length > 38 ? t.slice(0, 36) + "\u2026" : t; };
			o.seriesDefaults = { type: "bar", overlay: { gradient: "none" }, gap: 0.5, border: { width: 0 } };
			o.series = [{ name: "Reads", data: values, color: barColor, labels: { visible: true, color: ink, format: "n0", position: "outsideEnd", background: "transparent" } }];
			o.legend.visible = false;
			o.tooltip = { visible: true, template: "#= kendo.htmlEncode(category) #: #= kendo.toString(value, 'n0') #" };
			if (onClick) { o.seriesClick = function (e) { onClick(labels.indexOf(e.category)); }; }
			kendoMake(id, o);
		};
		draw.resetZoom = function () { if (state.data) { render(state.data); } };
		draw.ready = function (go) { go(); };
	} else {
		var chartJsMake = function (id, config) {
			var el = $("#" + id);
			if (charts[id]) { charts[id].destroy(); }
			el.empty().append("<canvas></canvas>");
			charts[id] = new Chart(el.find("canvas")[0], config);
		};
		var chartJsOptions = function (labels, zoom) {
			var o = {
				responsive: true,
				maintainAspectRatio: false,
				animation: false,
				interaction: { mode: "index", intersect: false },
				plugins: { legend: { position: "bottom", labels: { color: ink, usePointStyle: true, boxWidth: 7, boxHeight: 7, padding: 14 } }, tooltip: { callbacks: { label: function (c) { return " " + c.dataset.label + ": " + num(c.parsed.y); } } } },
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
		draw.line = function (id, labels, series) {
			var o = chartJsOptions(labels, true);
			o.plugins.legend.display = series.length > 1;
			chartJsMake(id, { type: "line", data: { labels: labels, datasets: series.map(function (s) {
				return { label: s.name, data: s.data, borderColor: s.color, backgroundColor: s.color, borderDash: s.dash ? [6, 4] : [], borderWidth: 2, pointRadius: labels.length <= 40 ? 3 : 0, pointHoverRadius: 5 };
			}) }, options: o });
		};
		draw.columns = function (id, labels, series, stacked) {
			var o = chartJsOptions(labels, true);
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
			o.plugins.tooltip.callbacks.label = function (c) { return " " + num(c.parsed.x); };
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
		draw.resetZoom = function () { $.each(charts, function (id, c) { if (c && c.resetZoom) { c.resetZoom(); } }); };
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
			{ label: "People", value: people ? d.totals.uniquePeople : d.totals.people, note: people ? "each visitor once" : "visitors a day, added up" },
			{ label: "Visits", value: d.totals.visits, note: change(d.totals.visits, d.previousTotals.visits) },
			{ label: "Post reads", value: d.totals.reads, note: change(d.totals.reads, d.previousTotals.reads) },
			{ label: "Bots (not counted)", value: d.totals.bots, note: "bot visitors a day, added up" },
			{ label: "Comments", value: d.totals.comments, note: "approved" },
			{ label: "Likes", value: d.totals.likes, note: "on posts" },
			{ label: "New subscribers", value: d.totals.subscribers, note: "confirmed" }
		];
		if (d.hasFediverse) { list.push({ label: "New followers", value: d.totals.followers, note: "in the fediverse, still following" }); }
		$("#statsTiles").html(list.map(function (t) {
			return '<div class="statsTile k-content"><div class="statsTileLabel">' + esc(t.label) + '</div><div class="statsTileValue">' + num(t.value) + '</div><div class="statsTileNote">' + esc(t.note) + "</div></div>";
		}).join(""));
	}

	function rows(id, items, barColor, nameOf, valueOf, titleOf) {
		var max = Math.max.apply(null, items.map(valueOf).concat([1]));
		$("#" + id).html(items.length ? items.map(function (item) {
			return '<div class="statsRow"><span class="statsRowName" title="' + esc(titleOf ? titleOf(item) : nameOf(item)) + '">' + nameOf(item) + '</span>'
				+ '<span><span class="statsRowBar" style="display:block; width:' + Math.max(1, valueOf(item) / max * 100) + "%; background:" + barColor + '"></span></span>'
				+ "<span>" + num(valueOf(item)) + "</span></div>";
		}).join("") : '<div class="statsNote">Nothing in this period.</div>');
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
				html += '<td style="background:' + bg + '" title="' + days[w] + " " + (h < 10 ? "0" : "") + h + ":00 " + num(v) + (v === 1 ? " visit" : " visits") + '"></td>';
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
		var labels = d.buckets.map(function (b) { return b.label; });
		var grainWord = { day: "day", week: "week", month: "month" }[d.grain];
		tiles(d);
		$("#statsVisitorsNote").text("Each point is a " + grainWord + ". The dashed line is people in the " + d.days + " days before (" + shortDate(d.previousFrom) + " to " + shortDate(d.previousTo) + ").");
		draw.line("statsVisitors", labels, [
			{ name: "People", data: d.buckets.map(function (b) { return b.people; }), color: color("--s1") },
			{ name: "Post reads", data: d.buckets.map(function (b) { return b.reads; }), color: color("--s2") },
			{ name: "People, the period before", data: d.buckets.map(function (b, i) { return d.previous[i] ? d.previous[i].people : null; }), color: color("--sPrev"), dash: true }
		]);
		table(d);
		draw.columns("statsSources", labels, [
			{ name: "Search (" + num(d.sourceTotals["Search"]) + ")", data: d.buckets.map(function (b) { return b.sources["Search"]; }), color: color("--s1") },
			{ name: "Social (" + num(d.sourceTotals["Social"]) + ")", data: d.buckets.map(function (b) { return b.sources["Social"]; }), color: color("--s2") },
			{ name: "Other sites (" + num(d.sourceTotals["Other site"]) + ")", data: d.buckets.map(function (b) { return b.sources["Other site"]; }), color: color("--s3") },
			{ name: "Straight in (" + num(d.sourceTotals["Straight in"]) + ")", data: d.buckets.map(function (b) { return b.sources["Straight in"]; }), color: color("--s4") }
		], true);
		engines(d, labels, grainWord);
		var typeColor = { "Search": "--s1", "Social": "--s2", "Other site": "--s3", "Straight in": "--s4" };
		rows("statsSites", d.sites, color("--s1"),
			function (s) { return '<span class="statsDot" style="background:' + color(typeColor[s.type] || "--s3") + '" title="' + esc(s.type) + '"></span>' + (s.site ? esc(s.site) : "<i>Straight in</i>"); },
			function (s) { return s.people; },
			function (s) { return (s.site || "Straight in") + " (" + s.type + "): " + s.people + " people, " + s.visits + " visits"; });
		if (d.countries.length) {
			rows("statsCountries", d.countries, color("--s1"), function (c) { return esc(c.country || c.countryCode); }, function (c) { return c.people; });
			if (d.geoCredit && d.geoCredit.text) {
				$("#statsCountries").append('<div class="statsNote"><a href="' + esc(d.geoCredit.url) + '" target="_blank" rel="noopener">' + esc(d.geoCredit.text) + "</a></div>");
			}
		} else {
			$("#statsCountries").html('<div class="statsNote">Countries show while the Visitor locations plugin is on (<a href="javascript:createAdminInterfaceWindow(134);">Plugins</a>), from the day it was turned on.</div>');
		}
		if (d.posts.length) {
			draw.bars("statsPosts", d.posts.map(function (p) { return p.title + (p.isPage ? " (page)" : ""); }), d.posts.map(function (p) { return p.reads; }), color("--s1"), function (i) { if (d.posts[i]) { showPost(d.posts[i]); } });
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
		draw.columns("statsEngagement", labels, engagement, false);
		heat(d);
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
			return { name: o[0] + " (" + num(total(o[0])) + ")", data: d.buckets.map(function (b) { return (b.engines || {})[o[0]] || 0; }), color: color(o[1]) };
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
		draw.line("statsEngines", labels, series);
		var colorOf = function (name) { var o = own.filter(function (x) { return x[0] === name; })[0]; return color(o ? o[1] : "--sPrev"); };
		rows("statsEngineList", list, color("--s1"),
			function (e) { return '<span class="statsDot" style="background:' + colorOf(e.name) + '"></span>' + esc(e.name); },
			function (e) { return e.people; },
			function (e) { return e.name + ": " + e.people + " people, " + e.visits + " visits"; });
	}

	function showPost(post) {
		state.postId = post.postId;
		$.getJSON(cfg.postUrl + "&postId=" + encodeURIComponent(post.postId) + "&fromDay=" + state.from + "&toDay=" + state.to + "&grain=" + state.grain).done(function (s) {
			if (!s || s.error) { return; }
			$("#statsPostTitle").html(esc(s.title || post.title) + ' <span class="statsNote">&middot; <a href="javascript:createAdminInterfaceWindow(48, 0, 0, ' + Number(post.postId) + ');">its visits in the Visitor Log</a></span>');
			$("#statsPostDetail").show();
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
		root.find(".statsPeriods .k-button").each(function () { $(this).toggleClass("k-primary", String($(this).data("days")) === String(days)); });
		state.grain = "";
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
		load();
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
	draw.ready(function () { period(cfg.days); });
});
</script>
