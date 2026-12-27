/*
	The journey player (2026-12-25): a road trip in a post's hero. preview/journey.cfm writes the page and window.galaxieJourney:
		journey   what models/services/Journeys.cfc keeps: the points, the road's line and the options
		words     the player's text in the reader's language
		files     where MapLibre is
		full      true when the page was opened on its own, as the full map

	Nothing is asked from the map servers until the reader presses Play: before that there is only the cover picture.

	The pictures of the land come from the US Geological Survey (the United States only), streets and names from OpenFreeMap, and the
	road's line was looked up once with OSRM when the journey was saved. Their credits stay on the map.

	The speed: one even speed on the screen from start to end, whatever the bends do. It eases only near a stop whose pictures are still
	showing, and near the finish. It goes by the clock, so a slow computer shows fewer pictures a second but the drive takes as long.
*/
(function () {
	"use strict";

	var page = window.galaxieJourney, J = page.journey, words = page.words;
	var box = document.getElementById("gj"), $ = function (id) { return document.getElementById("gj-" + id); };
	var calm = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
	var RATES = { slow: 0.6, normal: 1, fast: 1.6 }, SPEEDS = ["slow", "normal", "fast"];
	// The stretch colors, from least to most scenic.
	var SCORES = ["#6f8fa6", "#7fb09a", "#e2c04f", "#ef8f35", "#d9412f"];
	// The same for the traffic, from wide open to congested.
	var TRAFFIC = ["#3d9a63", "#a3b84a", "#e2c04f", "#ef8f35", "#c8322b"];
	var SKIES = { clear: "\u2600\ufe0f", part: "\u26c5", cloud: "\u2601\ufe0f", rain: "\ud83c\udf27\ufe0f", snow: "\u2744\ufe0f", storm: "\u26c8\ufe0f", fog: "\ud83c\udf2b\ufe0f", wind: "\ud83d\udca8", night: "\ud83c\udf19" };
	var STYLE = "https://tiles.openfreemap.org/styles/liberty";
	var GROUND = "https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/";
	var CREDITS = '<a href="https://www.usgs.gov/programs/national-geospatial-program/national-map" target="_blank" rel="noopener">USGS</a>';
	var MAP_CREDITS = '<a href="https://openfreemap.org" target="_blank" rel="noopener">OpenFreeMap</a> · <a href="https://www.openmaptiles.org/" target="_blank" rel="noopener">©&nbsp;OpenMapTiles</a> · <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">©&nbsp;OpenStreetMap</a>';
	var ICONS = {
		play: "M8 5v14l11-7z", pause: "M7 5h3.500v14H7zM13.500 5H17v14h-3.500z",
		flag: "M6 3h2v1h10l-2 4 2 4H8v9H6z", star: "M12 3l2.700 5.800 6.300.7-4.700 4.300 1.300 6.200L12 16.900 6.400 20l1.300-6.200L3 9.500l6.300-.7z",
		camera: "M9 4h6l1.500 2.500H20a1 1 0 0 1 1 1V18a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V7.500a1 1 0 0 1 1-1h3.500zM12 8.500a4 4 0 1 0 0 8 4 4 0 0 0 0-8z",
		heart: "M12 20.500C5 15.500 3 12 3 8.800A4.800 4.800 0 0 1 12 6.500a4.800 4.800 0 0 1 9 2.300c0 3.200-2 6.700-9 11.700z"
	};
	var map = null, car = null, loading = null, hasSatellite = J.map === "satellite";
	var base = null, detours = [], added = {}, others = [], taken = {}, road, cruise, zoom, speed = SPEEDS.indexOf(J.speed) < 0 ? "normal" : J.speed;
	var pos = 0, velocity = 0, next = 0, running = false, ended = false, frame = 0, last = 0, lastAhead = 0, wait = 0;
	var queue = [], showing = null, shown = 0, open = 0, said = "";

	// ---------- the road ----------

	function decode(text) {
		var out = [], i = 0, lat = 0, lon = 0;
		function step() {
			var shift = 0, value = 0, c;
			do { c = text.charCodeAt(i++) - 63; value |= (c & 31) << shift; shift += 5; } while (c >= 32);
			return value & 1 ? ~(value >> 1) : value >> 1;
		}
		while (i < text.length) { lat += step(); lon += step(); out.push([lon / 1e5, lat / 1e5]); }
		return out;
	}
	function km(a, b) {
		var c = Math.cos((a[1] + b[1]) * Math.PI / 360);
		return Math.hypot((b[0] - a[0]) * c, b[1] - a[1]) * 111.2;
	}
	function between(list, d) {
		var a = 0, b = list.length - 1, m;
		while (b - a > 1) { m = (a + b) >> 1; if (list[m] <= d) { a = m; } else { b = m; } }
		return a;
	}
	function pointAt(d) {
		d = Math.max(0, Math.min(road.km, d));
		var k = between(road.d, d), f = (d - road.d[k]) / ((road.d[k + 1] - road.d[k]) || 1), p = road.p[k], q = road.p[k + 1];
		return [p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f];
	}
	function piece(a, b) {
		return [pointAt(a)].concat(road.p.slice(between(road.d, a) + 1, between(road.d, b) + 1), [pointAt(b)]);
	}
	// The camera follows a smoothed copy of the road, so bends don't shake it. even(d) is how far the camera moves for each km of road
	// there: dividing by it keeps the speed on the screen the same on straight and winding parts.
	function cameraPath(width) {
		var n = Math.max(60, Math.min(4000, Math.round(road.km / (width * 0.27)))), step = road.km / n, reach = Math.ceil(3 * width / step);
		var pts = [], out = [], moved = [0], i, k, x, y, q, m, p;
		for (i = 0; i <= n; i++) { pts.push(pointAt(i * step)); }
		for (i = 0; i <= n; i++) {
			x = y = q = 0;
			for (k = -reach; k <= reach; k++) {
				p = pts[Math.max(0, Math.min(n, i + k))]; m = Math.exp(-0.5 * Math.pow(k * step / width, 2));
				x += p[0] * m; y += p[1] * m; q += m;
			}
			out.push([x / q, y / q]);
		}
		for (i = 1; i <= n; i++) { moved.push(moved[i - 1] + km(out[i - 1], out[i])); }
		road.moved = moved[n];
		road.camera = function (d) {
			var f = Math.max(0, Math.min(n - 1e-6, d / step)), i = Math.floor(f), t = f - i;
			var a = out[Math.max(0, i - 1)], b = out[i], c = out[i + 1], e = out[Math.min(n, i + 2)];
			return [0, 1].map(function (z) {
				return 0.5 * (2 * b[z] + (c[z] - a[z]) * t + (2 * a[z] - 5 * b[z] + 4 * c[z] - e[z]) * t * t + (3 * b[z] - a[z] - 3 * c[z] + e[z]) * t * t * t);
			});
		};
		road.even = function (d) {
			var i = Math.max(0, Math.min(n, d / step)), a = Math.max(0, Math.floor(i) - 2), b = Math.min(n, Math.floor(i) + 3);
			return Math.max(0.3, (moved[b] - moved[a]) / ((b - a) * step));
		};
	}
	// The blogger's own picture that a card shows: the first one, when the card has no picture. A card's own picture stays on it (2026-12-27,
	// owner: "adding a picture does not do anything"): the first picture took its place, and a new picture on the card was never seen.
	function onCard(point) { return point.card && point.card.picture ? null : (point.pictures || [])[0]; }
	// What comes up at a stop: its place card first (2026-12-26, owner), then its pictures. The one on the card isn't shown again by itself
	// unless it has a caption. The card stays long enough to read.
	function slides(point) {
		var own = onCard(point), out = (point.pictures || []).map(function (p) { return { src: p.src, caption: p.caption, credit: p.credit, stop: String(point.name), seconds: J.photoSeconds }; }), text;
		if (!window.galaxieStops.hasCard(point)) { return out; }
		text = String(point.card.text || "");
		if (own && !own.caption) { out.shift(); }
		out.unshift({ src: own ? own.src : point.card.picture || "", place: point, own: own, stop: String(point.name), seconds: Math.max(J.photoSeconds, Math.min(14, 1.5 + text.split(/\s+/).length / 3.6)) });
		return out;
	}
	// The trip as the blogger made it, once.
	function survey() {
		var p = J.road ? decode(J.road) : J.points.map(function (q) { return [q.lon, q.lat]; }), d = [0], i, sum = 0, whole = 0, at, best, near, span;
		for (i = 1; i < p.length; i++) { d.push(d[i - 1] + km(p[i - 1], p[i])); }
		base = road = { p: p, d: d, km: d[d.length - 1], stops: [] };
		(J.legs || []).forEach(function (leg) { whole += leg; });
		road.miles = J.miles > 0 ? J.miles : road.km / 1.609344;
		J.points.forEach(function (point, n) {
			if (!J.road) { at = d[n]; }
			else {
				// The router's distance says about where on the line the stop is; the nearest place around there is where it is.
				if (n) { sum += J.legs[n - 1]; }
				at = whole ? sum / whole * road.km : 0; span = Math.max(0.5, road.km * 0.02); best = 1e9;
				if (n === J.points.length - 1) { at = road.km; }
				else if (n) {
					for (i = between(d, Math.max(0, at - span)), near = at; i < d.length && d[i] <= at + span; i++) {
						if (km(p[i], [point.lon, point.lat]) < best) { best = km(p[i], [point.lon, point.lat]); near = d[i]; }
					}
					at = near;
				}
			}
			if (!point.via) { road.stops.push({ id: "s" + n, at: at, name: String(point.name), score: +point.score || 0, traffic: +point.traffic || 0, pictures: slides(point), kind: point.kind, services: point.services, card: point.card }); }
		});
		// The detours, in the order they leave the road.
		(J.detours || []).forEach(function (point, n) {
			if (!point.line) { return; }
			var line = [[+point.fromLon, +point.fromLat]].concat(decode(point.line));
			detours.push({ id: "d" + n, n: n, side: true, at: along(+point.fromLon, +point.fromLat), line: line, miles: +point.miles || 0, minutes: +point.minutes || 0, place: line[line.length - 1],
				name: String(point.name), score: 0, traffic: 0, pictures: slides(point), own: onCard(point), kind: point.kind, services: point.services, card: point.card });
		});
		detours.forEach(function (j) { j.to = j.at; });
		detours.sort(function (a, b) { return a.at - b.at; });
		(J.alternates || []).forEach(function (w, n) {
			if (!w.line) { return; }
			var a = along(+w.fromLon, +w.fromLat), b = along(+w.toLon, +w.toLat), line = decode(w.line), same;
			// It really leaves where the two roads part, which can be miles after the end that was put on the map, and comes back where they
			// meet. A stop on a stretch they share stays in the trip.
			same = shared(line, a, 1); line = line.slice(same.count); a = same.at;
			same = shared(line.slice().reverse(), b, -1); line = line.slice(0, line.length - same.count); b = same.at;
			if (b - a > 0.1 && line.length > 1) { others.push({ id: "w" + n, n: n, at: a, to: b, line: line, main: piece(a, b), name: String(w.name), text: String(w.text || ""), miles: +w.miles || 0, minutes: +w.minutes || 0, mainMiles: +w.mainMiles || 0, mainMinutes: +w.mainMinutes || 0 }); }
		});
		others.sort(function (a, b) { return a.at - b.at; });
	}
	// How far along the trip the place on it nearest to a point is.
	function along(lon, lat) {
		var c = Math.cos(lat * Math.PI / 180), best = 1e9, where = 0, i, a, b, x, y, t, far;
		for (i = 1; i < base.p.length; i++) {
			a = base.p[i - 1]; b = base.p[i]; x = (b[0] - a[0]) * c; y = b[1] - a[1];
			t = x || y ? Math.max(0, Math.min(1, ((lon - a[0]) * c * x + (lat - a[1]) * y) / (x * x + y * y))) : 0;
			far = Math.hypot((a[0] - lon) * c + x * t, a[1] - lat + y * t);
			if (far < best) { best = far; where = base.d[i - 1] + (base.d[i] - base.d[i - 1]) * t; }
		}
		return where;
	}
	// How many points of a line, from its start, lie on the trip's road when it is followed from there (way 1) or back (-1), and how far that is.
	function shared(line, at, way) {
		var count = 0, i, t, next, best, far, where;
		for (i = 1; i < line.length - 1; i++) {
			next = at + way * km(line[i - 1], line[i]); best = 1e9;
			for (t = -5; t < 6; t++) { far = km(pointAt(Math.max(0, Math.min(base.km, next + t * 0.02))), line[i]); if (far < best) { best = far; where = next + t * 0.02; } }
			if (best > 0.06 || where < 0 || where > base.km) { break; }
			at = where; count = i;
		}
		return { count: count, at: at };
	}
	// The trip with what the reader chose (2026-12-26, owner): the detours, there and back from where each leaves the road, and the alternate
	// routes, each in place of the trip's own road between its two ends. The stops on a road that isn't taken are left out.
	function compose() {
		var on = detours.filter(function (j) { return added[j.n]; }).concat(others.filter(function (w) { return taken[w.n]; })).sort(function (a, b) { return a.at - b.at; });
		var p = [], from = 0, d = [0], marks, i;
		if (!on.length) { road = Object.assign({}, base); road.toNew = road.toBase = function (x) { return x; }; road.apart = function () { return false; }; }
		else {
			road = base;
			marks = on.map(function (j) {
				var m = [];
				p = p.concat(piece(from, j.at)); m.push(p.length - 1);
				p = p.concat(j.line); m.push(p.length - 1);
				if (j.side) { p = p.concat(j.line.slice(0, -1).reverse()); }
				m.push(p.length - 1);
				from = j.to;
				return m;
			});
			p = p.concat(piece(from, base.km));
			for (i = 1; i < p.length; i++) { d.push(d[i - 1] + km(p[i - 1], p[i])); }
			on.forEach(function (j, k) { j.start = d[marks[k][0]]; j.there = d[marks[k][1]]; j.back = d[marks[k][2]]; });
			road = { p: p, d: d, km: d[d.length - 1], miles: base.miles, stops: [] };
			// Between a place on the trip as it was made and the same place on this one. A detour that leaves from a stop comes after that stop.
			road.toNew = function (x) {
				var more = 0, inside = null;
				on.forEach(function (j) {
					if (j.side ? x > j.at + 0.001 : x >= j.to - 0.001) { more = j.back - j.to; }
					else if (!j.side && x > j.at) { inside = j.start + (x - j.at) / (j.to - j.at) * (j.back - j.start); }
				});
				return inside === null ? x + more : inside;
			};
			road.toBase = function (y) {
				var out = null, more = 0;
				on.forEach(function (j) { if (out !== null || y <= j.start) { return; } if (y < j.back) { out = j.side ? j.at : j.at + (y - j.start) / (j.back - j.start) * (j.to - j.at); } else { more = j.back - j.to; } });
				return out === null ? y - more : out;
			};
			base.stops.forEach(function (s, i) {
				if (on.some(function (w) { return !w.side && s.at > w.at + 0.05 && s.at < w.to - 0.05; })) { return; }
				road.stops.push(Object.assign({}, s, { at: i === base.stops.length - 1 ? road.km : i ? road.toNew(s.at) : 0 }));
			});
			// The heights are the trip's own road's: a road the reader adds has none.
			road.apart = function (y) { return on.some(function (j) { return y > j.start + 0.01 && y < j.back - 0.01; }); };
			on.forEach(function (j) { road.miles += j.side ? 2 * j.miles : j.miles - j.mainMiles; if (j.side) { road.stops.push(Object.assign({}, j, { at: j.there })); } });
			road.stops.sort(function (a, b) { return a.at - b.at; });
		}
		// Where the ones that aren't in the trip leave it. One beside a road that isn't taken can't be offered on the way.
		detours.concat(others).forEach(function (j) {
			if (j.side ? !added[j.n] : !taken[j.n]) { j.start = road.toNew(j.at); }
			j.off = on.some(function (w) { return w !== j && !w.side && clash(w, j); });
		});
	}
	function clash(a, b) { return a.at < b.to - 0.02 && b.at < a.to - 0.02 || b.at > a.at + 0.02 && b.at < a.to - 0.02; }
	function measure() {
		box.classList.toggle("fill", !inCard()); box.classList.toggle("card", inCard());
		if (!base) { survey(); }
		compose();
		// The speed: time for each stop and each mile, and in the card, time for every picture on the way.
		var pictures = 0, seconds;
		road.stops.forEach(function (s) { s.pictures.forEach(function (p) { pictures += p.seconds; }); });
		seconds = Math.max(16, road.stops.length * 3.5 + Math.min(90, road.miles * 0.11));
		zoom = zoomFor(road.km / seconds);
		if (inCard()) { seconds = Math.max(seconds, pictures * 1.08); }
		road.seconds = seconds;
		cameraPath(Math.min(Math.max(0.2, road.km / 12), 3 * Math.pow(2, 9.15 - zoom)));
		cruise = road.moved / seconds;
	}
	// The faster the drive, the further out the camera, so the land goes by at the same pace on a short trip and on a long one.
	function zoomFor(speedNeeded) {
		var base = 7.8 + Math.min(1.35, box.clientWidth / 640) - Math.log(Math.max(0.05, speedNeeded) / 6.6) / Math.LN2;
		return Math.max(4.6, Math.min(12.4, base + ({ closer: 0.8, wider: -0.8 }[J.distance] || 0)));
	}
	// Pictures in a card with the map around it, or over the whole hero. Phones have their own setting.
	function inCard() {
		return (box.clientWidth <= 600 ? J.photosPhone : J.photos) !== "fill";
	}

	// ---------- the map ----------

	function get(src, css) {
		return new Promise(function (ok, no) {
			var e = document.createElement(css ? "link" : "script");
			e.onload = ok; e.onerror = function () { no(new Error("The map's files could not be loaded")); };
			if (css) { e.rel = "stylesheet"; e.href = src; } else { e.src = src; }
			document.head.appendChild(e);
		});
	}
	var LINES = { road_motorway: 0.55, road_trunk_primary: 0.3, boundary_2: 0.6, boundary_3: 0.8 };
	function overLand(style) {
		if (!hasSatellite) { return style; }
		style.layers.forEach(function (l) {
			if (l.type === "background") { l.paint = { "background-color": "#0c1e30" }; return; }
			if (l.type === "symbol") {
				if (/shield/.test(l.id)) { return; }
				l.paint = Object.assign({}, l.paint, { "text-color": "#ffffff", "text-halo-color": "rgba(8,18,14,.85)", "text-halo-width": 1.4 });
				return;
			}
			if (l.id in LINES) { l.paint = Object.assign({}, l.paint, { "line-color": "#ffffff", "line-opacity": LINES[l.id] }); return; }
			l.layout = Object.assign({}, l.layout, { visibility: "none" });
		});
		style.sources.ground = { type: "raster", tiles: [GROUND + "{z}/{y}/{x}"], tileSize: 256, maxzoom: 15 };
		style.sources.far = { type: "raster", tiles: [GROUND + "{z}/{y}/{x}"], tileSize: 256, maxzoom: 6 };
		style.layers.splice(1, 0,
			{ id: "gj-far", type: "raster", source: "far", paint: { "raster-fade-duration": 0 } },
			{ id: "gj-ground", type: "raster", source: "ground", paint: { "raster-fade-duration": 250, "raster-brightness-min": 0.04, "raster-saturation": 0.08 } },
			{ id: "gj-sea", type: "fill", source: "openmaptiles", "source-layer": "water", filter: ["==", ["get", "class"], "ocean"], paint: { "fill-color": "#1a3d62" } });
		return style;
	}
	function scoreColor(score) { return SCORES[Math.max(0, Math.min(4, Math.ceil(score / 2) - 1))]; }
	function trafficColor(traffic) { return TRAFFIC[traffic - 1]; }
	// Interest colors the road when both are on, and the traffic is in the words.
	function partColor(s) { return J.showScore ? s.score ? scoreColor(s.score) : J.lineColor : s.traffic ? trafficColor(s.traffic) : J.lineColor; }
	function lines() {
		var parts = [], from = 0;
		if (!J.showScore && !J.showTraffic) { return { type: "FeatureCollection", features: [{ type: "Feature", properties: { c: J.lineColor }, geometry: { type: "LineString", coordinates: road.p } }] }; }
		road.stops.forEach(function (s, i) {
			if (!i || s.side) { return; }
			parts.push({ type: "Feature", properties: { c: partColor(s) }, geometry: { type: "LineString", coordinates: piece(from, s.at) } });
			from = s.at;
		});
		return { type: "FeatureCollection", features: parts };
	}
	function load() {
		if (loading) { return loading; }
		loading = Promise.all([window.maplibregl || get(page.files.js), get(page.files.css, true), fetch(STYLE).then(function (r) { if (!r.ok) { throw new Error("The map answered " + r.status); } return r.json(); })]).then(function (got) {
			return new Promise(function (ok, no) {
				var gl = window.maplibregl, slow = setTimeout(function () { no(new Error("The map took too long")); }, 30000), going = false;
				map = new gl.Map({ container: "gj-map", style: overLand(got[2]), center: pointAt(0), zoom: zoom, minZoom: 2, maxZoom: 15, maxPitch: 60, attributionControl: false,
					fadeDuration: page.picture ? 0 : 200, pixelRatio: page.picture || Math.min(window.devicePixelRatio || 1, 2), interactive: true });
				hands(false);
				// Outside the United States there are no pictures close up: the ones from far out stay underneath.
				map.on("error", function () {});
				map.once("style.load", function () {
					var first = (map.getStyle().layers.filter(function (l) { return l.type === "symbol"; })[0] || {}).id;
					var round = { "line-cap": "round", "line-join": "round" }, e = document.createElement("div");
					map.addSource("gj-road", { type: "geojson", data: lines(), tolerance: 0.2 });
					map.addLayer({ id: "gj-edge", type: "line", source: "gj-road", layout: round, paint: { "line-color": hasSatellite ? "#ffffff" : "#4a3520", "line-width": 9 } }, first);
					map.addLayer({ id: "gj-line", type: "line", source: "gj-road", layout: round, paint: { "line-color": ["get", "c"], "line-width": 5.5 } }, first);
					map.addSource("gj-stops", { type: "geojson", data: { type: "FeatureCollection", features: road.stops.slice(0, -1).filter(function (s) { return !marked(s); }).map(function (s) {
						return { type: "Feature", properties: { name: s.name }, geometry: { type: "Point", coordinates: pointAt(s.at) } };
					}) } });
					// The same dot as the end's (.gj-end .circle), 2026-12-25, owner.
					map.addLayer({ id: "gj-stop", type: "circle", source: "gj-stops", paint: { "circle-radius": 7, "circle-color": "#d9412f", "circle-stroke-color": "#ffffff", "circle-stroke-width": 4 } });
					// Detours that aren't in the trip: a side road in white dashes on the trip's color.
					map.addSource("gj-side", { type: "geojson", data: sideRoads() });
					map.addLayer({ id: "gj-side-edge", type: "line", source: "gj-side", layout: round, paint: { "line-color": "#0d4f6e", "line-width": 6.5 } }, "gj-edge");
					map.addLayer({ id: "gj-side", type: "line", source: "gj-side", paint: { "line-color": "#ffffff", "line-width": 3, "line-dasharray": [2, 2] } }, "gj-edge");
					// The road not taken: another way, or the trip's own road while another way is taken.
					map.addSource("gj-other", { type: "geojson", data: otherRoads() });
					map.addLayer({ id: "gj-other-edge", type: "line", source: "gj-other", layout: round, paint: { "line-color": "#ffffff", "line-width": 7.5 } }, "gj-edge");
					map.addLayer({ id: "gj-other", type: "line", source: "gj-other", layout: round, paint: { "line-color": "#7a2f8f", "line-width": 4.5 } }, "gj-edge");
					// Connectors (2026-12-26, owner): short dotted lines that point the way to other places.
					(J.connectors || []).forEach(function (c, i) {
						var f = { type: "geojson", data: { type: "Feature", properties: {}, geometry: { type: "LineString", coordinates: c.line } } };
						map.addSource("gj-way" + i, f);
						map.addLayer({ id: "gj-way-edge" + i, type: "line", source: "gj-way" + i, layout: round, paint: { "line-color": "#ffffff", "line-width": 9, "line-dasharray": [0, 1.2] } }, "gj-stop");
						map.addLayer({ id: "gj-way" + i, type: "line", source: "gj-way" + i, layout: round, paint: { "line-color": "#1c6b43", "line-width": 6, "line-dasharray": [0, 1.8] } }, "gj-stop");
						var sign = window.galaxieStops.sign(fill(words.to, { name: c.name }), c.line, "gj-sign", c.icon);
						if (window.galaxieStops.hasCard(c) || (c.pictures || []).length) {
							sign.classList.add("opens"); sign.tabIndex = 0; sign.setAttribute("role", "button");
							sign.addEventListener("click", function (event) { event.stopPropagation(); openSign(c, sign); });
							sign.addEventListener("keydown", function (event) { if (event.key === "Enter" || event.key === " ") { event.preventDefault(); openSign(c, sign); } });
						}
						new gl.Marker({ element: sign, anchor: sign.side }).setLngLat(c.line[c.line.length - 1]).addTo(map);
					});
					road.stops.slice(0, -1).filter(marked).forEach(function (s) { new gl.Marker({ element: markOf(s) }).setLngLat(pointAt(s.at)).addTo(map); });
					detours.forEach(function (j) {
						j.mark = window.galaxieStops.mark(j, function () { openDetour(j); }, true);
						new gl.Marker({ element: j.mark }).setLngLat(j.place).addTo(map);
					});
					others.forEach(function (w) {
						w.mark = make("button", "gj-road"); w.mark.type = "button";
						w.mark.addEventListener("click", function (event) { event.stopPropagation(); openDetour(w); });
						w.pin = new gl.Marker({ element: w.mark }).setLngLat(middle(w)).addTo(map);
					});
					tellDetours();
					e.className = "gj-car";
					car = new gl.Marker({ element: e, subpixelPositioning: true }).setLngLat(pointAt(0)).addTo(map);
					drawEnd();
					place();
					clearTimeout(slow);
					// Give the first pictures a moment, then go.
					var go = function () { if (!going) { going = true; ok(); } };
					map.once("idle", go); setTimeout(go, 3500);
				});
			});
		});
		loading.catch(function () { loading = null; if (map) { map.remove(); map = null; } });
		return loading;
	}
	// The reader's hands on the map: only on the full map, while it is paused. In the hero, scrolling scrolls the post.
	function hands(on) {
		if (!map) { return; }
		["dragPan", "scrollZoom", "touchZoomRotate", "doubleClickZoom", "keyboard"].forEach(function (k) { map[k][on ? "enable" : "disable"](); });
		["dragRotate", "boxZoom", "touchPitch"].forEach(function (k) { map[k].disable(); });
		$("map").classList.toggle("free", on);
	}
	// A stop that is a point of interest, or has services or a place card, has its own mark. Pressing it goes there and shows the card.
	function marked(s) { return window.galaxieStops.icons(s).length > 0 || window.galaxieStops.hasCard(s); }
	function markOf(s) { return window.galaxieStops.mark(s, function () { if (box.classList.contains("on")) { tapped[s.id] = true; jump(road.stops.filter(function (x) { return x.id === s.id; })[0].at, false); } }); }

	// ---------- the detours ----------

	var panel = null, resume = false, offered = {}, offer = null, offerTime = 0;
	function sideRoads() {
		return { type: "FeatureCollection", features: detours.filter(function (j) { return !added[j.n]; }).map(function (j) { return { type: "Feature", properties: {}, geometry: { type: "LineString", coordinates: j.line } }; }) };
	}
	function otherRoads() { return { type: "FeatureCollection", features: others.map(function (w) { return { type: "Feature", properties: {}, geometry: { type: "LineString", coordinates: taken[w.n] ? w.main : w.line } }; }) }; }
	// Where the two roads are farthest apart, for the name.
	function middle(w) {
		var line = taken[w.n] ? w.main : w.line, other = taken[w.n] ? w.line : w.main, best = -1, where = line[line.length >> 1], step = Math.ceil(line.length / 60), near = Math.ceil(other.length / 80);
		line.forEach(function (p, i) {
			if (i % step) { return; }
			var least = 1e9;
			other.forEach(function (q, k) { if (k % near === 0) { least = Math.min(least, km(p, q)); } });
			if (least > best) { best = least; where = p; }
		});
		return where;
	}
	function nameOf(w) { return taken[w.n] ? words.mainRoad : w.name; }
	function tellDetours() {
		others.forEach(function (w) { if (w.mark) { w.mark.textContent = nameOf(w); w.pin.setLngLat(middle(w)); } });
		detours.forEach(function (j) {
			if (!j.mark) { return; }
			j.mark.classList.add("gj-side"); j.mark.classList.toggle("in", !!added[j.n]);
			j.mark.setAttribute("aria-label", what(j) + ": " + j.name + (added[j.n] ? ", " + words.inTrip : ""));
		});
	}
	function hours(m) { m = Math.max(5, Math.round(m / 5) * 5); return m < 60 ? fill(words.minutes, { count: m }) : fill(words.hours, { hours: Math.floor(m / 60), minutes: m % 60 }); }
	function distance(miles) { return fill(J.units === "km" ? words.kms : words.miles, { count: Math.max(1, Math.round(J.units === "km" ? miles * 1.609344 : miles)) }); }
	// What it costs: a detour there and back; another road, next to the one the car is on.
	function extra(j) {
		var way = function (miles, minutes) { return distance(miles) + (minutes ? ", " + hours(minutes) : ""); };
		if (!j.side) { return taken[j.n] ? fill(words.instead, { way: way(j.mainMiles, j.mainMinutes), other: way(j.miles, j.minutes) }) : fill(words.instead, { way: way(j.miles, j.minutes), other: way(j.mainMiles, j.mainMinutes) }); }
		return j.minutes ? fill(words.extra, { distance: distance(j.miles * 2), time: hours(j.minutes * 2) }) : "+ " + distance(j.miles * 2);
	}
	function what(j) { return j.side ? words.detour : words.alternate; }
	function make(tag, name, text) { var e = document.createElement(tag); if (name) { e.className = name; } if (text) { e.textContent = text; } return e; }
	function openDetour(j) {
		if (!box.classList.contains("on")) { return; }
		var x = make("button", "gs-close", "\u00d7"), foot = make("div", "gj-foot"), b = make("button", "gj-add", j.side ? added[j.n] ? words.takeOut : words.add : words.take), was = panel ? resume : running, card;
		closeDetour(true); closeOffer(); resume = was;
		run(false);
		panel = make("div", "gj-panel"); panel.setAttribute("role", "dialog"); panel.setAttribute("aria-label", what(j) + ": " + (j.side ? j.name : nameOf(j)));
		card = window.galaxieStops.card(j.side ? j : { name: nameOf(j), card: { text: taken[j.n] ? "" : j.text } }, words, j.own && { src: j.own.src, caption: j.own.caption, credit: j.own.credit ? fill(words.photo, { name: j.own.credit }) : "" });
		card.querySelector("h3").insertAdjacentElement("beforebegin", make("p", "gj-eyebrow", j.side && added[j.n] ? words.inTrip : what(j)));
		if (j.side) { tapped[j.id] = true; skyLine(card, j); }
		x.type = b.type = "button"; x.setAttribute("aria-label", words.closeCard);
		x.addEventListener("click", function () { closeDetour(); });
		b.addEventListener("click", function () { closeDetour(true); change(j, j.side ? !added[j.n] : !taken[j.n]); });
		foot.appendChild(make("p", "", extra(j))); foot.appendChild(b);
		panel.appendChild(card); panel.appendChild(foot); panel.appendChild(x);
		panel.addEventListener("keydown", function (e) { if (e.key === "Escape") { e.stopPropagation(); closeDetour(); } });
		box.appendChild(panel); b.focus({ preventScroll: true });
	}
	// What is down the road a connector points to (2026-12-27, owner): its place card and all of its pictures. The trip waits, and goes on after.
	function openSign(c, from) {
		if (!box.classList.contains("on")) { return; }
		var x = make("button", "gs-close", "\u00d7"), was = panel ? resume : running, credit = function (p) { return p.credit ? fill(words.photo, { name: p.credit }) : ""; }, all = c.pictures || [], own = onCard(c), card;
		closeDetour(true); closeOffer(); resume = was; run(false);
		panel = make("div", "gj-panel"); panel.setAttribute("role", "dialog"); panel.setAttribute("aria-label", fill(words.to, { name: c.name }));
		card = window.galaxieStops.card(c, words, own && { src: own.src, caption: own.caption, credit: credit(own) });
		if (own && own.caption) { card.querySelector("h3").insertAdjacentElement("afterend", make("p", "gs-text", own.caption)); }
		all.slice(own ? 1 : 0).forEach(function (p) {
			var f = make("figure"), i = make("img"), text = [p.caption, credit(p)].filter(Boolean).join(" \u00b7 ");
			i.src = p.src; i.alt = p.caption || c.name; f.appendChild(i);
			if (text) { f.appendChild(make("figcaption", "", text)); }
			card.appendChild(f);
		});
		x.type = "button"; x.setAttribute("aria-label", words.closeCard); x.addEventListener("click", function () { closeDetour(); });
		panel.appendChild(card); panel.appendChild(x);
		panel.addEventListener("keydown", function (e) { if (e.key === "Escape") { e.stopPropagation(); closeDetour(); from.focus({ preventScroll: true }); } });
		box.appendChild(panel); x.focus({ preventScroll: true });
	}
	function closeDetour(quiet) {
		if (!panel) { return; }
		panel.remove(); panel = null;
		if (!quiet) { if (resume) { run(true); } $("pp").focus({ preventScroll: true }); }
	}
	// Into the trip, or out of it. The car stays where it is on the road; one already past the turn goes back to it.
	function change(j, on) {
		var at = road.toBase(pos), to;
		// Only one road can be driven: another way takes out the ones it crosses, and the detours beside the road it leaves. The other way round too.
		if (on) {
			others.forEach(function (w) { if (w !== j && clash(w, j)) { taken[w.n] = false; } });
			if (!j.side) { detours.forEach(function (x) { if (clash(j, x)) { added[x.n] = false; } }); }
		}
		(j.side ? added : taken)[j.n] = on;
		measure();
		to = on && at > j.at + 0.01 ? j.start : !on && !j.side && at < j.to ? road.toNew(Math.min(at, j.at)) : road.toNew(at);
		map.getSource("gj-road").setData(lines()); map.getSource("gj-side").setData(sideRoads()); map.getSource("gj-other").setData(otherRoads());
		tellDetours(); list(); said = "";
		goTo(to); run(true); $("pp").focus({ preventScroll: true });
	}
	// Just before the car gets to the turn: what is down there, and the button to go.
	function closeOffer() { if (offer) { offer.remove(); offer = null; } }
	function offerDetour(dt) {
		var soon = velocity * 3.5 / road.even(pos), j;
		if (offer && (offerTime += dt) > 8) { closeOffer(); }
		if (offer) { return; }
		j = detours.concat(others).filter(function (j) { return !(j.side ? added : taken)[j.n] && !j.off && !offered[j.id] && pos <= j.start + 0.05 && j.start - pos < soon; })[0];
		if (!j) { return; }
		offered[j.id] = true; offerTime = 0;
		var name = make("button", "gj-what"), b = make("button", "gj-add", j.side ? words.add : words.take);
		offer = make("div", "gj-offer"); name.type = b.type = "button";
		name.appendChild(make("small", "", what(j))); name.appendChild(make("b", "", j.name)); name.appendChild(make("span", "", extra(j)));
		name.addEventListener("click", function () { openDetour(j); });
		b.addEventListener("click", function () { closeOffer(); change(j, true); });
		offer.appendChild(name); offer.appendChild(b);
		box.appendChild(offer);
	}
	function drawEnd() {
		var e = document.createElement("div"), i = document.createElement("div"), kind = J.end, picture = J.endPicture;
		var lastStop = road.stops[road.stops.length - 1], firstPicture = (J.points[J.points.length - 1].pictures || [])[0];
		// An icon or a picture chosen for the end wins over what the stop is.
		if (kind === "circle" && marked(lastStop)) { new window.maplibregl.Marker({ element: markOf(lastStop) }).setLngLat(pointAt(road.km)).addTo(map); return; }
		if (kind === "picture" && !picture) { picture = firstPicture ? firstPicture.src : ""; kind = picture ? kind : "circle"; }
		e.className = "gj-end";
		i.className = kind === "circle" || kind === "picture" ? kind : "icon";
		if (i.className === "icon") { i.innerHTML = svg(ICONS[kind] || ICONS.flag); }
		if (kind === "picture") { i.style.backgroundImage = 'url("' + picture.replace(/["\\\n]/g, "") + '")'; }
		e.appendChild(i);
		new window.maplibregl.Marker({ element: e }).setLngLat(pointAt(road.km)).addTo(map);
	}
	function svg(path) { return '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill-rule="evenodd" d="' + path + '"/></svg>'; }

	function room() {
		// The card stands on the right, so the car drives in the middle of what is left.
		var side = inCard() && box.clientWidth > 600 && road.stops.some(function (s) { return s.pictures.length; }) ? $("pic").offsetWidth + 20 : 0;
		var under = inCard() && box.clientWidth <= 600 ? box.clientHeight * 0.3 : 0;
		return { top: 20 + under, bottom: box.clientHeight * 0.16, left: 0, right: side };
	}
	function view() { return { center: road.camera(pos), zoom: zoom, pitch: 42, bearing: 0, padding: room() }; }
	function place() {
		map.jumpTo(view());
		car.setLngLat(pointAt(pos));
		tell();
	}
	function finalView() {
		map[calm ? "jumpTo" : "flyTo"](Object.assign(view(), { center: pointAt(road.km), zoom: Math.min(13.5, zoom + 2.8), duration: 4200, curve: 1, essential: true }));
	}
	// Ask for the next pictures of the land just before the camera needs them.
	var asked = {};
	function ahead(t) {
		if (!hasSatellite || t - lastAhead < 900) { return; }
		lastAhead = t;
		var z = Math.max(0, Math.min(15, Math.round(zoom + 1))), n = Math.pow(2, z), left = 8;
		[3, 5].forEach(function (s) {
			var d = pos + velocity * s, c, r, x, y, a, b, u;
			if (d > road.km) { return; }
			c = road.camera(d); r = c[1] * Math.PI / 180; x = Math.floor((c[0] + 180) / 360 * n);
			y = Math.floor((1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2 * n);
			for (a = -2; a <= 2; a++) { for (b = -1; b <= 1; b++) {
				u = GROUND + z + "/" + (y + b) + "/" + (x + a);
				if (left && !asked[u]) { asked[u] = true; left--; fetch(u, { priority: "low" }).then(function (r) { return r.blob(); }).catch(function () {}); }
			} }
		});
	}

	// ---------- the words ----------

	function fill(text, values) { return String(text).replace(/\{(\w+)\}/g, function (all, name) { return name in values ? values[name] : all; }); }
	function nearest() {
		var best = 0;
		road.stops.forEach(function (s, i) { if (Math.abs(s.at - pos) < Math.abs(road.stops[best].at - pos)) { best = i; } });
		return best;
	}
	// The stop at the end of the part of the road the car is on: its score and traffic are that part's.
	function coming() {
		for (var i = 1; i < road.stops.length; i++) { if (pos < road.stops[i].at && !road.stops[i].side) { return road.stops[i]; } }
		return { score: 0, traffic: 0 };
	}
	function comingScore() { return coming().score; }

	// ---------- the heights (2026-12-26, owner) ----------

	var hasHeights = J.showElevation && (J.heights || []).length > 1 && !page.picture;
	function number(value) { return Number(value).toLocaleString(document.documentElement.lang || undefined); }
	// To the nearest ten on the way, which is about as well as they are known.
	function height(meters, to) { var v = J.units === "km" ? meters : meters * 3.28084; return fill(J.units === "km" ? words.meters : words.feet, { count: number(Math.round(v / (to || 1)) * (to || 1)) }); }
	function heightAt(at) {
		var f = road.toBase(at) / base.km * (J.heights.length - 1), i = Math.max(0, Math.min(J.heights.length - 2, Math.floor(f)));
		return J.heights[i] + (J.heights[i + 1] - J.heights[i]) * Math.max(0, Math.min(1, f - i));
	}
	function heightHere() { return hasHeights && !road.apart(pos) ? height(heightAt(pos), 10) : ""; }
	// Over the bar: the road from the side, its way so far brighter.
	function drawHeights() {
		var low = Math.min.apply(null, J.heights), span = Math.max(150, Math.max.apply(null, J.heights) - low), n = 300, tops = "", on = false, i, at, x, y;
		for (i = 0; i <= n; i++) {
			at = road.km * i / n; x = (i / n * 1000).toFixed(1);
			if (road.apart(at)) { if (on) { tops += "V100Z"; } on = false; continue; }
			y = (94 - (heightAt(at) - low) / span * 90).toFixed(1);
			tops += on ? "L" + x + " " + y : "M" + x + " 100L" + x + " " + y;
			on = true;
		}
		if (on) { tops += "V100Z"; }
		$("high").innerHTML = '<svg viewBox="0 0 1000 100" preserveAspectRatio="none" aria-hidden="true"><path d="' + tops + '"/></svg><i><svg viewBox="0 0 1000 100" preserveAspectRatio="none" aria-hidden="true"><path d="' + tops + '"/></svg></i>';
	}

	// ---------- the weather (2026-12-26, owner) ----------

	// Asked for one stop at a time, by the blog (api/weather.cfm), and only after the reader turned it on or tapped that stop.
	var hasWeather = J.showWeather && !page.picture && !!page.weatherUrl, skyOn = false, tapped = {}, weather = {}, weatherFrom = {};
	function warmth(celsius) { return J.units === "km" ? Math.round(celsius) + "\u00a0\u00b0C" : Math.round(celsius * 1.8 + 32) + "\u00b0F"; }
	function ask(s) {
		if (!weather[s.id]) {
			weather[s.id] = { text: "", asked: fetch(page.weatherUrl + "&stop=" + s.id, { credentials: "same-origin" }).then(function (r) { if (!r.ok) { throw new Error("The weather answered " + r.status); } return r.json(); }).then(function (w) {
				var mine = weather[s.id];
				if (!w.ok) { return mine; }
				mine.icon = w.sky === "clear" && !w.day ? SKIES.night : SKIES[w.sky] || SKIES.part; mine.sky = words[w.sky] || ""; mine.text = mine.icon + " " + warmth(w.celsius);
				if (!weatherFrom[w.from]) { weatherFrom[w.from] = true; $("src").insertAdjacentHTML("beforeend", w.from === "nws" ? ' \u00b7 <a href="https://www.weather.gov/" target="_blank" rel="noopener">National Weather Service</a>' : ' \u00b7 <a href="https://azure.microsoft.com/products/azure-maps" target="_blank" rel="noopener">Azure Maps</a> (AccuWeather)'); }
				return mine;
			}).catch(function (error) { console.log(String(error)); return weather[s.id]; }) };
			weather[s.id].asked.then(function () { if (map) { said = ""; tell(); } });
		}
		return weather[s.id];
	}
	function skyAt(s) { return hasWeather && (skyOn || tapped[s.id]) ? ask(s) : null; }
	// On a place card, under its name.
	function skyLine(card, s) {
		var line = document.createElement("p"), sky;
		if (!hasWeather || !(skyOn || tapped[s.id])) { return; }
		line.className = "gj-sky"; card.querySelector("h3").insertAdjacentElement("afterend", line);
		sky = ask(s);
		sky.asked.then(function () { if (sky.text) { line.textContent = fill(words.skyNow, { weather: sky.text + (sky.sky ? ", " + sky.sky : "") }); } else { line.remove(); } });
	}
	function tell() {
		var there = pos >= road.km - 0.03, s = there ? road.stops[road.stops.length - 1] : road.stops[nearest()];
		var gone = pos / road.km * road.miles, count = Math.round(J.units === "km" ? gone * 1.609344 : gone), part = there ? { score: 0, traffic: 0 } : coming(), score = J.showScore ? part.score : 0, traffic = J.showTraffic ? part.traffic : 0;
		var high = there ? "" : heightHere(), sky = skyAt(s), now = [s.name, count, score, traffic, there, high, sky && sky.text, skyOn].join("|"), cap = $("cap"), b, along = pos / road.km;
		$("line").style.transform = "scaleX(" + along + ")"; $("knob").style.left = along * 100 + "%";
		if (hasHeights) { $("high").style.setProperty("--done", along * 100 + "%"); }
		if (now === said) { return; }
		said = now;
		b = document.createElement("b"); b.textContent = s.name;
		cap.textContent = "";
		cap.appendChild(b);
		cap.appendChild(document.createTextNode(there ? ", " + words.theEnd : ", " + fill(J.units === "km" ? words.km : words.mile, { count: number(count) }) + (high ? " \u00b7 " + high : "") + (there ? "" : "\u2003")));
		if (sky && sky.text) { chip(sky.text, "", sky.sky); }
		if (score) { chip(fill(words.scenic, { score: score }), scoreColor(score)); }
		if (traffic) { chip(words["traffic" + traffic], trafficColor(traffic)); }
		// The whole climb, once it is done. With a road the reader added there would be more to it.
		if (there && hasHeights && road.km === base.km) {
			b = make("small", "gj-climb", fill(words.highest, { height: height(J.highest) }) + (J.climb ? ". " + fill(words.climb, { height: height(J.climb, 100) }) : ""));
			cap.appendChild(b);
		}
		function chip(text, color, title) {
			var e = make("span", "gj-score", text);
			if (color) { e.style.setProperty("--c", color); } else { e.classList.add("plain"); }
			if (title) { e.title = title; e.setAttribute("aria-label", text + ", " + title); }
			cap.appendChild(e);
		}
		$("track").setAttribute("aria-valuenow", Math.round(along * 100)); $("track").setAttribute("aria-valuetext", cap.textContent);
		box.classList.toggle("there", there);
		Array.prototype.forEach.call($("stops").children, function (e, i) { e.setAttribute("aria-current", road.stops[i] === s ? "true" : "false"); });
	}

	// ---------- the pictures ----------

	var pictures = {};
	function picture(src) {
		if (!pictures[src]) {
			var i = new Image(); i.src = src;
			pictures[src] = i.decode().then(function () { return i; }, function () { return null; });
		}
		return pictures[src];
	}
	function nextPicture() {
		var p = queue.shift(), me = p || {};
		if (!p) { closePictures(); return; }
		showing = me; shown = -1e9;
		picture(p.src).then(function (img) {
			if (showing !== me) { return; }
			// A picture that can't be read is passed over. A place card still has its words.
			if (!img && !p.place) { nextPicture(); return; }
			var f = document.createElement("figure"), i = img && img.cloneNode(), blur, hold = $("pic"), card, text = [p.caption, p.credit ? fill(words.photo, { name: p.credit }) : ""].filter(Boolean);
			if (p.place) { f.className = img ? "place" : "place words"; f.appendChild(card = window.galaxieStops.card(p.place, words, p.own && { src: p.own.src, caption: p.own.caption, credit: p.own.credit ? fill(words.photo, { name: p.own.credit }) : "" })); skyLine(card, p.at); put(f); return; }
			i.alt = p.caption || p.stop;
			// An upright picture in a wide space is shown whole, over a soft copy of itself.
			if (img.naturalHeight > img.naturalWidth && hold.clientWidth > hold.clientHeight * 1.1) { f.className = "tall"; blur = img.cloneNode(); blur.className = "blur"; blur.alt = ""; f.appendChild(blur); }
			f.appendChild(i);
			if (text.length) { blur = document.createElement("figcaption"); blur.textContent = text.join(" · "); f.appendChild(blur); }
			put(f);
		});
	}
	function put(f) {
		var hold = $("pic");
		hold.appendChild(f); hold.classList.add("on"); void f.offsetWidth; f.classList.add("in");
		shown = 0;
		setTimeout(function () { while (f.previousElementSibling) { f.previousElementSibling.remove(); } }, 900);
		if (queue[0]) { picture(queue[0].src); }
	}
	function closePictures() {
		showing = null; open = 0;
		var hold = $("pic");
		hold.classList.remove("on");
		setTimeout(function () { if (!hold.classList.contains("on")) { hold.textContent = ""; } }, 750);
	}
	function visit(s) {
		s.pictures.forEach(function (p) { queue.push(Object.assign({ at: s }, p)); });
		if (queue.length && !showing) { nextPicture(); }
	}

	// ---------- the drive ----------

	function wanted() {
		var v = cruise * RATES[speed], score;
		// "Faster through quiet stretches", for a blogger who turns it on.
		if (J.pace === "interest" && (score = comingScore())) { v *= score <= 3 ? 1.6 : score <= 5 ? 1.25 : score >= 9 ? 0.8 : 1; }
		return v;
	}
	// How far the car may go while a stop's card or pictures are up beside it (2026-12-27, owner: "the timing on these cards appears to be off":
	// it drove on, and a card was still up a hundred miles past its place). It waits at the place while the card is read, and stays in the
	// first part of the road to the next stop for the pictures after it.
	function leash(stop, early) {
		var from = showing.at.at, after = road.stops.filter(function (s) { return s.at > from + 0.01; })[0], to = showing.place ? from : from + ((after ? after.at : road.km) - from) * 0.35;
		return Math.max(pos, stop && stop.pictures.length ? Math.min(to, stop.at - early) : to);
	}
	function drive(dt, to) {
		// Easing into a place only starts when the car is nearly there: the finish, or a stop whose turn hasn't come.
		var v = wanted(), target = Math.min(v, Math.max(v * 0.06, (to - pos) * 1.4));
		velocity += (target - velocity) * Math.min(1, dt * (target < v ? 4 : 2));
		pos = Math.min(to, pos + velocity * dt / road.even(pos));
		place();
	}
	function step(t) {
		frame = 0;
		if (!running) { return; }
		// Asked for before the map is drawn, or the map would draw itself twice.
		frame = requestAnimationFrame(step);
		var dt = Math.min(0.2, (t - (last || t)) / 1000), card = inCard(), stop = road.stops[next], early, hidden;
		last = t;
		if (showing) {
			shown += dt; open = $("pic").classList.contains("on") ? open + dt : 0;
			if (shown >= showing.seconds) { nextPicture(); }
		}
		if (stop && stop.pictures[0]) { picture(stop.pictures[0].src); }
		// In the card the pictures come up a little before the car is there.
		early = stop && card ? Math.min(velocity * 0.8, stop.at - (next ? road.stops[next - 1].at : 0)) : 0;
		if (stop && pos >= stop.at - early - 0.005 && (!showing && !queue.length || !stop.pictures.length)) { visit(stop); next++; stop = road.stops[next]; }
		if (calm) {
			// No moving camera: from stop to stop. The detours are on the map.
			if (!showing && (wait += dt) > 2.5) { wait = 0; if (pos >= road.km - 0.01) { finish(); } else if (stop) { pos = stop.at; place(); } }
			return;
		}
		hidden = !card && showing && open > 0.8;
		if (pos >= road.km - 0.01) { if (!showing && !queue.length && next >= road.stops.length) { finish(); } }
		else if (!hidden) { drive(dt, showing && card ? leash(stop, early) : road.km); }
		else { velocity = wanted(); }
		if (!hidden) { ahead(t); }
		offerDetour(dt);
	}
	function finish() { ended = true; run(false); finalView(); }
	function run(on) {
		running = on; last = 0;
		cancelAnimationFrame(frame);
		$("pp").innerHTML = svg(on ? ICONS.pause : ICONS.play);
		$("pp").setAttribute("aria-label", on ? words.pause : ended ? words.again : words.play);
		box.classList.toggle("wait", !on);
		hands(!on && isFull());
		if (on) { frame = requestAnimationFrame(step); }
	}
	function goTo(at) {
		map.stop(); queue = []; closePictures(); closeOffer(); ended = false;
		pos = Math.max(0, Math.min(road.km, at)); velocity = 0; wait = 0; next = 0;
		while (next < road.stops.length && road.stops[next].at < pos - 0.01) { next++; }
		detours.concat(others).forEach(function (j) { if (j.start > pos) { offered[j.id] = false; } });
		place();
	}
	// To a stop, or along the bar (2026-12-25, owner). A drive that was going goes on from there; a paused one shows the place and its
	// first picture, and waits.
	function jump(at, keepGoing) {
		goTo(at);
		if (keepGoing) { run(true); return; }
		run(false);
		if (road.stops[next] && Math.abs(road.stops[next].at - pos) < 0.02) { visit(road.stops[next]); next++; }
	}
	function toStop(way) {
		var i, there = -1;
		for (i = 0; i < road.stops.length; i++) { if (road.stops[i].at <= pos + 0.02) { there = i; } }
		// In the card a stop's pictures come up a little before the car is there: it counts as reached.
		there = Math.max(there, Math.min(next, road.stops.length) - 1);
		// Back goes to the stop just passed, or, right after it, to the one before.
		i = way > 0 ? there + 1 : there >= 0 && pos - road.stops[there].at > road.km / road.seconds * 2.5 ? there : there - 1;
		i = Math.max(0, Math.min(road.stops.length - 1, i));
		jump(road.stops[i].at, running);
	}
	// The credits fold into a small button (2026-12-26, owner), as OpenStreetMap allows (osmfoundation.org/wiki/Attribution): after five
	// seconds, or as soon as the reader uses the map or the bar. The button opens them again. "Always shown" is the blogger's other choice.
	function tuck(away) {
		if (J.credits === "shown" || page.picture) { return; }
		box.classList.toggle("tucked", away);
		$("info").setAttribute("aria-expanded", away ? "false" : "true");
	}
	function play() {
		var button = $("go"), word = button.lastElementChild;
		button.disabled = true; word.textContent = words.loading;
		load().then(function () {
			button.disabled = false; word.textContent = words.play;
			goTo(0); box.classList.add("on"); run(true); tuck(false); setTimeout(function () { tuck(true); }, 5000); $("pp").focus({ preventScroll: true });
		}, function () { button.disabled = false; word.textContent = words.retry; });
	}

	// ---------- the buttons ----------

	function isFull() { return page.full || !!document.fullscreenElement; }
	function setSpeed(value) {
		speed = value;
		$("speed").lastElementChild.textContent = words[value];
		$("speed").setAttribute("aria-label", words.speed + ": " + words[value]);
	}
	function fullChanged() {
		var full = isFull(), was = pos;
		box.classList.toggle("full", full);
		$("full").setAttribute("aria-label", full ? words.close : words.full); $("full").title = full ? words.close : words.full;
		measure();
		if (map) { map.resize(); pos = was; hands(!running && full); if (ended) { finalView(); } else { place(); } }
	}
	$("go").addEventListener("click", play);
	$("pp").addEventListener("click", function () {
		closeDetour(true);
		if (ended) { goTo(0); run(true); } else if (running) { run(false); } else { if (map) { map.stop(); } run(true); }
	});
	// The full map in a tab of its own has the same detours and roads in the trip.
	function fullUrl() { return page.fullUrl + "#chosen=" + detours.concat(others).filter(function (j) { return (j.side ? added : taken)[j.n]; }).map(function (j) { return j.id; }).join(","); }
	$("prev").addEventListener("click", function () { toStop(-1); });
	$("next").addEventListener("click", function () { toStop(1); });
	// Along the bar, with a finger, a mouse or the arrow keys.
	(function () {
		var bar = $("track"), wasRunning = false, dragging = false, wanted = 0, waiting = 0;
		function at(e) { var r = bar.getBoundingClientRect(); return Math.max(0, Math.min(1, (e.clientX - r.left) / r.width)) * road.km; }
		function show() { waiting = 0; if (dragging) { goTo(wanted); } }
		bar.addEventListener("pointerdown", function (e) {
			if (!map || e.button) { return; }
			dragging = true; wasRunning = running; wanted = at(e);
			bar.setPointerCapture(e.pointerId); bar.classList.add("held");
			run(false); show();
		});
		bar.addEventListener("pointermove", function (e) { if (dragging) { wanted = at(e); waiting = waiting || requestAnimationFrame(show); } });
		function drop() {
			if (!dragging) { return; }
			cancelAnimationFrame(waiting); waiting = 0; dragging = false; bar.classList.remove("held");
			jump(wanted, wasRunning);
		}
		bar.addEventListener("pointerup", drop);
		bar.addEventListener("pointercancel", drop);
		bar.addEventListener("keydown", function (e) {
			var to = { ArrowLeft: pos - road.km * 0.03, ArrowDown: pos - road.km * 0.03, ArrowRight: pos + road.km * 0.03, ArrowUp: pos + road.km * 0.03, Home: 0, End: road.km }[e.key];
			if (to === undefined || !map) { return; }
			e.preventDefault(); jump(to, running);
		});
	})();
	$("speed").addEventListener("click", function () { setSpeed(SPEEDS[(SPEEDS.indexOf(speed) + 1) % 3]); });
	$("map").addEventListener("click", function () { if (box.classList.contains("on") && !isFull()) { $("pp").click(); } });
	$("pic").addEventListener("click", function () { if (!isFull()) { $("pp").click(); } });
	$("full").addEventListener("click", function () {
		if (document.fullscreenElement) { document.exitFullscreen(); }
		else if (document.fullscreenEnabled) { document.documentElement.requestFullscreen().catch(function () { window.open(fullUrl(), "_blank"); }); }
		else { if (running) { run(false); } window.open(fullUrl(), "_blank"); }
	});
	document.addEventListener("fullscreenchange", fullChanged);
	document.addEventListener("visibilitychange", function () { last = 0; });
	var resizing = 0;
	window.addEventListener("resize", function () { clearTimeout(resizing); resizing = setTimeout(fullChanged, 150); });

	// The stops down the side of the full map, and a mark on the bar for each one between the start and the end.
	function list() {
		$("stops").textContent = "";
		road.stops.forEach(function (s) {
			var b = document.createElement("button");
			b.type = "button"; b.textContent = s.name;
			b.addEventListener("click", function () { tapped[s.id] = true; goTo(s.at); run(true); });
			$("stops").appendChild(b);
		});
		if (hasHeights) { drawHeights(); }
		Array.prototype.slice.call($("track").querySelectorAll("s")).forEach(function (e) { e.remove(); });
		road.stops.slice(1, -1).forEach(function (s) { var mark = document.createElement("s"); mark.style.left = s.at / road.km * 100 + "%"; $("track").insertBefore(mark, $("knob")); });
	}
	(/^#chosen=([dw\d,]+)$/.exec(location.hash) || ["", ""])[1].split(",").forEach(function (id) { if (id) { (id.charAt(0) === "d" ? added : taken)[+id.slice(1)] = true; } });
	measure();
	setSpeed(speed);
	// Opened on its own, there is nothing smaller to go back to: the post is in the other tab.
	$("full").hidden = page.full;
	box.classList.toggle("full", isFull());
	box.classList.toggle("satellite", hasSatellite);
	$("high").hidden = !hasHeights; box.classList.toggle("high", hasHeights);
	$("sky").hidden = !hasWeather;
	$("sky").setAttribute("aria-label", words.weather); $("sky").title = words.weather; $("sky").setAttribute("aria-pressed", "false");
	$("sky").addEventListener("click", function () { skyOn = !skyOn; if (!skyOn) { tapped = {}; } $("sky").setAttribute("aria-pressed", skyOn ? "true" : "false"); said = ""; tell(); });
	list();
	// Who made what: the blog's own line first and apart, so it doesn't seem that Galaxie made the map (2026-12-26, owner). The card's picture
	// has no links and little room.
	$("src").innerHTML = page.picture ? "© OpenStreetMap · OpenMapTiles" : '<a href="https://galaxieblog.org" target="_blank" rel="noopener"></a> &nbsp;|&nbsp; ' + (hasSatellite ? CREDITS + " · " : "") + MAP_CREDITS + (J.road ? ' · <a href="https://project-osrm.org" target="_blank" rel="noopener">OSRM</a>' : "") + (hasHeights ? ' · <a href="https://github.com/tilezen/joerd/blob/master/docs/attribution.md" target="_blank" rel="noopener">Mapzen Terrain Tiles</a>' : "");
	if (!page.picture) { $("src").firstElementChild.textContent = fill(words.madeWith, { name: "Galaxie Blog" }); }
	$("info").setAttribute("aria-label", words.credits); $("info").title = words.credits;
	$("info").hidden = J.credits === "shown" || !!page.picture;
	$("info").addEventListener("click", function () { tuck(!box.classList.contains("tucked")); });
	["map", "track", "steps", "speed"].forEach(function (id) { $(id).addEventListener("pointerdown", function () { if (box.classList.contains("on")) { tuck(true); } }); });
	$("prev").setAttribute("aria-label", words.previous); $("prev").title = words.previous;
	$("next").setAttribute("aria-label", words.next); $("next").title = words.next;
	$("track").setAttribute("aria-label", words.seek);
	$("miles").textContent = fill(J.units === "km" ? words.kms : words.miles, { count: number(Math.round(J.units === "km" ? road.miles * 1.609344 : road.miles)) }) + (hasHeights && J.climb ? " \u00b7 " + fill(words.climb, { height: height(J.climb, 100) }) : "");
	// The picture for the post cards (galaxieJourneyPicture.js): at the first stop on the way, as if the reader had just paused there. The
	// Journey window calls this for each size of its frame. Resolves to a JPEG.
	page.still = function () {
		return load().then(function () {
			box.classList.add("on"); run(false); map.resize(); measure();
			goTo(road.stops.length > 2 ? road.stops[1].at : road.km * 0.4);
			return new Promise(function (ok) {
				// Every piece of the land, or what there is after a while.
				var end = Date.now() + 20000;
				(function look() { if (map.loaded() && map.areTilesLoaded() || Date.now() > end) { setTimeout(ok, 150); } else { setTimeout(look, 100); } })();
			});
		}).then(function () { return window.galaxieJourneyPicture(map, box, page.picture); }).then(function (canvas) { return canvas.toDataURL("image/jpeg", 0.86); });
	};
	// For the Journey window's preview, and for tests.
	page.state = function () { return { pos: pos, km: road.km, velocity: velocity, next: next, running: running, ended: ended, showing: !!showing, card: showing && showing.at ? showing.at.id + (showing.place ? "" : " picture") : "", zoom: zoom, speed: speed, seconds: road.seconds, miles: road.miles, stops: road.stops, detours: detours, others: others, offer: !!offer }; };
})();
