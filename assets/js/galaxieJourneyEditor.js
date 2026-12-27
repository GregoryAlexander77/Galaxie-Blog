/*
	The Journey window (170, 2026-12-25): admin/adminInterface/journeyEditor.cfm. It keeps one struct, trip, the same shape as
	models/services/Journeys.cfc cleanJourney takes, and sends it whole to api/Media.cfc: previewJourney finds the road and keeps a draft for
	the Preview tab, saveJourney makes it the hero.
*/
(function () {
	"use strict";

	var S = window.galaxieJourneySettings, old = S.journey || null;
	var trip = old || {
		title: S.title, subtitle: "", cover: "", follow: "road", map: "satellite", speed: "normal", pace: "steady", photos: "card", photosPhone: "fill",
		photoSeconds: 4, distance: "normal", units: galaxiePlaces.units(), showScore: false, showElevation: false, showTraffic: false, showWeather: false, end: "circle", endPicture: "", lineColor: "#ff7a1a",
		points: (S.fromRoute || []).map(function (r) { return $.extend(point(r.lat, r.lon, r.name), r.details); })
	};
	var map = null, ready = false, pins = [], asking = 0, waiting = 0, changed = false, filesFor = null, popup = null, phone = false;
	var root = $("#journeyEditor"), roadLine = [], signs = [], miles = "", boxes = 0, sides = [], ways = [];
	trip.connectors = trip.connectors || [];
	trip.detours = trip.detours || [];
	trip.alternates = trip.alternates || [];
	trip.credits = trip.credits || "tucked";
	var LISTS = { jeUnits: "units", jeSpeed: "speed", jePace: "pace", jeDistance: "distance", jeMapKind: "map", jeCredits: "credits", jeFollow: "follow", jePhotos: "photos", jePhotosPhone: "photosPhone", jePhotoSeconds: "photoSeconds", jeEnd: "end" };

	function point(lat, lon, name, via) { return { lat: +lat, lon: +lon, name: name || "", via: !!via, score: 0, traffic: 0, pictures: [], kind: "stop", services: [], card: null }; }
	function status(text) { $("#jeStatus").text(text || ""); }
	function warn(title, message) { $.when(kendo.ui.ExtAlertDialog.show({ title: title, message: $("<i>").text(message).html(), icon: "k-ext-warning", width: S.alertWidth })); }
	function stops() { return trip.points.filter(function (p) { return !p.via; }); }
	var button = galaxiePlaces.button;
	function post(method, extra) {
		return $.ajax({ type: "post", url: S.base + "/api/Media.cfc?method=" + method, dataType: "json", data: $.extend({ csrfToken: S.csrfToken, journey: JSON.stringify(trip) }, S.owner, extra) }).then(function (r) {
			// ColdFusion sends the answer as a string of JSON, Lucee as JSON.
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
			return r;
		}, function (xhr) { if (xhr.status === 403) { createLoginWindow(); } return $.Deferred().reject(xhr).promise(); });
	}

	// ---------- the stops ----------

	// Under a stop, and under a detour, which is a stop off the road.
	function more(li, p, number, row, side) {
		var id = "jeOptional" + (++boxes), box = $('<input type="checkbox" class="k-checkbox">').attr("id", id).prop("checked", side);
		// A trip keeps at least its start and its end.
		if (side || stops().length > 2) {
			box.on("change", function () { if (this.checked) { trip.points.splice(trip.points.indexOf(p), 1); addDetour(p, true); route(); } else { backToRoad(p); } });
			row.append($('<span class="gpOffer"></span>').append(box, $('<label class="k-checkbox-label"></label>').attr("for", id).text("Optional detour")));
		}
		if (side) { row.append($('<span class="jeExtra"></span>').text(p.line ? "Adds " + lengthText(Math.round(p.miles * 20) / 10) + (p.minutes ? ", about " + Math.max(1, p.minutes * 2) + " minutes" : "") : "Its road isn't found yet")); }
	}
	// The list itself, with its drag and drop, is the one the map windows have too (galaxiePlaces.js). A stop here has pictures.
	var list = galaxiePlaces.stops($("#jeStops"), {
		points: function () { return trip.points; },
		changed: function () { changed = true; },
		moved: function () { route(); },
		remove: remove,
		draw: function () { draw(); },
		pictures: picturesWindow,
		more: function (li, p, number, row) {
			more(li, p, number, row, false);
		}
	});
	var side = galaxiePlaces.stops($("#jeDetours"), {
		side: "signs-post",
		points: function () { return trip.detours; },
		changed: function () { changed = true; },
		remove: function (i) {
			var go = function () { trip.detours.splice(i, 1); changed = true; draw(); };
			if (trip.detours[i].pictures.length) { galaxieConfirm("Remove this detour?", "Its pictures come off this journey too.", go); } else { go(); }
		},
		draw: function () { draw(); },
		pictures: picturesWindow,
		more: function (li, p, number, row) { more(li, p, number, row, true); }
	});
	function draw() {
		list.draw();
		side.draw();
		drawPins();
	}
	// A stop's pictures, in a window of their own (2026-12-26, owner). They are the stop's once Save is pressed.
	function picturesWindow(p) {
		var draft = p.pictures.map(function (x) { return $.extend({}, x); }), was = JSON.stringify(draft), box = $('<div class="jePictures"></div>'), say = $('<div class="k-form-hint" role="status"></div>'), over;
		var file = $('<input type="file" accept="image/*" multiple style="display: none;" aria-hidden="true" tabindex="-1">').on("change", function () {
			var files = Array.prototype.slice.call(this.files), total = files.length, failed = 0;
			// One after the other, so they keep their order.
			(function next() {
				var one = files.shift();
				if (!one) { over.busy(false); say.text(failed ? (failed === 1 ? "One picture" : failed + " pictures") + " could not be uploaded. Please try again." : ""); over.center(); return; }
				over.busy(true); say.text("Uploading picture " + (total - files.length) + " of " + total + "…");
				galaxiePlaces.upload(one).then(function (src) { draft.push({ src: src, caption: "", credit: "" }); show(); }, function (xhr) { failed++; if (xhr && xhr.status === 403) { createLoginWindow(); files = []; } }).then(next);
			})();
		});
		function show() {
			box.empty();
			draft.forEach(function (picture, i) {
				var words = $("<div></div>");
				words.append($('<input type="text" class="k-textbox" maxlength="200" placeholder="Caption (optional)" aria-label="Caption">').val(picture.caption).on("input", function () { picture.caption = this.value; }));
				words.append($('<input type="text" class="k-textbox" maxlength="120" placeholder="Photo by (optional)" aria-label="Photo by">').val(picture.credit).on("input", function () { picture.credit = this.value; }));
				box.append($('<div class="jePicture"></div>').append($('<img alt="">').attr("src", picture.src), words, $('<div class="gpHead"></div>').append(
					button("", "arrow-up", "Show earlier", function () { draft.splice(i, 1); draft.splice(i - 1, 0, picture); show(); }).prop("disabled", i === 0),
					button("", "trash-can", "Remove this picture", function () { draft.splice(i, 1); show(); }))));
			});
			if (!draft.length) { box.append($("<p></p>").text(p.kind === "photoStop" ? "Add the photo that makes this place worth a stop. You can also save without one: the map shows a camera here as a tip." : p.toLat ? "Readers see the pictures when they tap the sign." : "Pictures show when the journey gets here.")); }
		}
		show();
		over = galaxiePlaces.sheet({
			title: "Pictures" + (p.name ? ": " + $("<i>").text(p.name).html() : ""),
			body: $("<div></div>").append(box, $('<div class="gpCardFoot"></div>').append(button("Choose pictures", "camera-retro", "", function () { file.val("").trigger("click"); })), say, file),
			changed: function () { return JSON.stringify(draft) !== was; },
			save: function () { p.pictures = draft; changed = true; if (p.toLat) { drawConnectors(); } else { draw(); } }
		});
	}
	function remove(i) {
		var p = trip.points[i], go = function () { trip.points.splice(i, 1); route(); };
		if (p.pictures.length) { galaxieConfirm("Remove this stop?", "Its pictures come off this journey too.", go); } else { go(); }
	}
	function add(p, at) {
		trip.points.splice(at === undefined ? trip.points.length : at, 0, p);
		if (!old && trip.points.length === 1 && !(p.lat > 17 && p.lat < 72 && p.lon < -64)) { trip.map = "map"; listValue("jeMapKind", "map"); }
		route();
	}
	function route() { changed = true; draw(); findRoad(); }

	// The road is asked for once the changes stop for a moment.
	function findRoad() {
		clearTimeout(waiting);
		if (stops().length < 2) { asking++; drawRoad(null); status(stops().length ? "Add the next place." : ""); return; }
		waiting = setTimeout(function () {
			var mine = ++asking;
			status("Finding the road…");
			post("previewJourney").then(function (r) {
				if (mine !== asking) { return; }
				if (r && r.success) { drawRoad(r.road); keepDetours(); keepAlternates(); miles = trip.follow === "straight" ? "" : trip.units === "km" ? Math.round(r.miles * 1.609344) + " km" : r.miles + " miles"; status(miles); }
				else { drawRoad(null); status((r && r.message) || "The road could not be found."); }
			}, function () { if (mine === asking) { status("The road could not be looked up. Please try again."); } });
		}, 500);
	}

	// ---------- the map ----------

	function decode(text) {
		var out = [], i = 0, lat = 0, lon = 0;
		function step() { var shift = 0, value = 0, c; do { c = text.charCodeAt(i++) - 63; value |= (c & 31) << shift; shift += 5; } while (c >= 32); return value & 1 ? ~(value >> 1) : value >> 1; }
		while (i < text.length) { lat += step(); lon += step(); out.push([lon / 1e5, lat / 1e5]); }
		return out;
	}
	function drawRoad(road) {
		var line = road ? decode(road) : trip.follow === "straight" ? trip.points.map(function (p) { return [p.lon, p.lat]; }) : [];
		roadLine = line;
		if (!ready) { return; }
		map.getSource("road").setData({ type: "Feature", properties: {}, geometry: { type: "LineString", coordinates: line } });
	}
	function drawPins() {
		if (!map) { return; }
		var number = 0;
		pins.forEach(function (pin) { pin.remove(); });
		pins = trip.points.map(function (p) {
			var e = galaxiePlaces.pinElement(p.via ? "" : ++number, p.via), pin;
			var dragged = 0;
			// A stop offers a connector too (2026-12-27, owner: from the end of the trip there was no road to click).
			e.addEventListener("click", function (event) {
				var on = roadLine.length > 1 && nearestOn(roadLine, p.lat, p.lon);
				event.stopPropagation();
				if (p.via || !on || Date.now() - dragged < 300) { return; }
				if (popup) { popup.remove(); }
				popup = new maplibregl.Popup({ closeButton: false, offset: 16 }).setLngLat([p.lon, p.lat]).setDOMContent($('<div class="gpAsk"></div>').append(button("Add a connector here", "diamond-turn-right", "", function () { popup.remove(); addConnector(on); }))[0]).addTo(map);
			});
			pin = new maplibregl.Marker({ element: e, draggable: true }).setLngLat([p.lon, p.lat]).addTo(map);
			pin.on("dragend", function () { var at = pin.getLngLat(); dragged = Date.now(); p.lat = at.lat; p.lon = at.lng; route(); });
			return pin;
		});
		drawDetours();
	}
	function fit() {
		if (!map || !trip.points.length) { return; }
		var b = new maplibregl.LngLatBounds();
		trip.points.concat(trip.detours).forEach(function (p) { b.extend([p.lon, p.lat]); });
		map.fitBounds(b, { padding: 50, maxZoom: 11, duration: 600 });
	}
	// A new sign can end up past the edge of the map, or half behind it: the map then takes in a little more.
	function seeSign(c) {
		var end = c.line[c.line.length - 1], box, at;
		if (!ready || !map || !end) { return; }
		box = map.getContainer(); at = map.project(end);
		if (at.x < 130 || at.y < 50 || at.x > box.clientWidth - 130 || at.y > box.clientHeight - 50) { map.fitBounds(map.getBounds().extend(end), { padding: { top: 50, bottom: 50, left: 130, right: 130 }, duration: 600 }); }
	}
	function startMap() {
		map = new maplibregl.Map({ container: "jeMap", style: "https://tiles.openfreemap.org/styles/liberty", center: [-98, 39], zoom: 3, attributionControl: { compact: true } });
		map.addControl(new maplibregl.NavigationControl({ showCompass: false }), "top-right");
		// A pin or sign let go outside the map: MapLibre only listens inside it, and the pin stayed stuck to the mouse (2026-12-27).
		$(document).off(".jeLetGo").on("mouseup.jeLetGo touchend.jeLetGo", function (e) {
			if (map && !map.getContainer().contains(e.target)) { map.fire(e.type); }
		});
		// The stylesheet can arrive after the map is made, and MapLibre misses that first change of size: the map then filled only a strip.
		var touched = false;
		map.on("movestart", function (e) { if (e.originalEvent) { touched = true; } });
		new ResizeObserver(function () { if (!map || !map.getContainer().clientWidth) { return; } map.resize(); if (ready && !touched) { fit(); } }).observe(map.getContainer());
		map.once("style.load", function () {
			map.addSource("road", { type: "geojson", data: { type: "FeatureCollection", features: [] } });
			map.addLayer({ id: "road", type: "line", source: "road", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": trip.lineColor, "line-width": 5 } });
			map.addSource("alternates", { type: "geojson", data: { type: "FeatureCollection", features: [] } });
			map.addLayer({ id: "alternates-edge", type: "line", source: "alternates", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": "#ffffff", "line-width": 7 } }, "road");
			map.addLayer({ id: "alternates", type: "line", source: "alternates", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": "#7a2f8f", "line-width": 4 } }, "road");
			map.addSource("detours", { type: "geojson", data: { type: "FeatureCollection", features: [] } });
			map.addLayer({ id: "detours-edge", type: "line", source: "detours", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": "#0d4f6e", "line-width": 5 } }, "road");
			map.addLayer({ id: "detours", type: "line", source: "detours", paint: { "line-color": "#ffffff", "line-width": 2.5, "line-dasharray": [2, 2] } }, "road");
			map.addSource("connectors", { type: "geojson", data: { type: "FeatureCollection", features: [] } });
			map.addLayer({ id: "connectors-edge", type: "line", source: "connectors", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": "#ffffff", "line-width": 9, "line-dasharray": [0, 1.2] } });
			map.addLayer({ id: "connectors", type: "line", source: "connectors", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": "#1c6b43", "line-width": 6, "line-dasharray": [0, 1.8] } });
			ready = true; drawPins(); drawSigns(); drawWays(); fit(); if (trip.points.length) { findRoad(); }
		});
		map.on("click", function (e) {
			var at = e.lngLat, ask = $('<div class="gpAsk"></div>');
			if (popup) { popup.remove(); }
			ask.append(button("Add a stop here", "location-dot", "", function () { popup.remove(); add(point(at.lat, at.lng, "")); $("#jeStops input").last().trigger("focus"); }));
			if (trip.points.length > 1) {
				ask.append(button("Add a stop along the way", "location-dot", "", function () { popup.remove(); var p = point(at.lat, at.lng, ""); add(p, galaxiePlaces.bestPlace(trip.points, p)); }));
				ask.append(button("Make the road go through here", "route", "", function () { popup.remove(); var p = point(at.lat, at.lng, "", true); add(p, galaxiePlaces.bestPlace(trip.points, p)); }));
			}
			if (trip.points.length > 1) { ask.append(button("Add an optional detour here", "signs-post", "", function () { popup.remove(); addDetour(point(at.lat, at.lng, "")); $("#jeDetours input[type=text]").last().trigger("focus"); })); }
			// On the road itself, or next to it.
			var on = nearestOn(roadLine, at.lat, at.lng), there = on && map.project([on.lon, on.lat]);
			if (on && Math.hypot(there.x - e.point.x, there.y - e.point.y) < 14) {
				ask.append(button("Add an alternate route here", "code-branch", "", function () { popup.remove(); addAlternate(on); }));
				ask.append(button("Add a connector here", "diamond-turn-right", "", function () { popup.remove(); addConnector(on); }));
			} else if (on) {
				// Beside the road the sign goes where it was clicked (2026-12-27, owner), and its line starts at the nearest place on the road.
				ask.append(button("Add a connector here", "diamond-turn-right", "", function () { popup.remove(); addConnector(on, { lat: at.lat, lon: at.lng }); }));
			}
			popup = new maplibregl.Popup({ closeButton: false }).setLngLat(at).setDOMContent(ask[0]).addTo(map);
		});
	}

	// ---------- detours ----------

	// An optional detour (2026-12-26, owner) is a place off the road that readers can add to the trip. It leaves the road at fromLat, fromLon,
	// and comes back there. line is the road one way, in the same short text as the trip's own; miles and minutes are one way too.
	function encode(line) {
		var out = "", before = [0, 0];
		line.forEach(function (p) {
			[p[1], p[0]].forEach(function (x, i) {
				var now = Math.round(x * 1e5), v = now - before[i]; before[i] = now;
				v = v < 0 ? ~(v << 1) : v << 1;
				while (v >= 32) { out += String.fromCharCode((32 | (v & 31)) + 63); v >>= 5; }
				out += String.fromCharCode(v + 63);
			});
		});
		return out;
	}
	function askRoad(from, to) {
		return $.ajax({ type: "post", url: S.base + "/api/Media.cfc?method=journeyConnector", dataType: "json", data: $.extend({ csrfToken: S.csrfToken, fromLat: from.lat, fromLon: from.lon, toLat: to.lat, toLon: to.lon }, S.owner) }).then(function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
			return r || {};
		});
	}
	function longOf(line) { var sum = 0, i; for (i = 1; i < line.length; i++) { sum += km(line[i - 1], line[i]); } return sum; }
	// later: the trip's road is about to be looked up again, and the detours are after that (keepDetours).
	function addDetour(p, later) {
		if (trip.detours.length >= 20) { status("A journey can have 20 detours at the most."); trip.points.splice(galaxiePlaces.bestPlace(trip.points, p), 0, p); return; }
		p.via = false; p.score = 0; p.line = ""; p.miles = p.minutes = 0;
		trip.detours.push(p); changed = true;
		draw(); if (!later) { findDetour(p, true); }
	}
	function backToRoad(p) {
		trip.detours.splice(trip.detours.indexOf(p), 1);
		["fromLat", "fromLon", "line", "miles", "minutes"].forEach(function (k) { delete p[k]; });
		add(p, galaxiePlaces.bestPlace(trip.points, p));
	}
	// The lists again, with the keyboard where it was: the answer can come while a name is being typed.
	function drawAround() {
		var had = document.activeElement, li = $(had).closest("#jeStops > li, #jeDetours > li"), box = li.parent(), n = li.index(), k = li.find("input, textarea").index(had), a = 0, z = 0, now;
		try { a = had.selectionStart; z = had.selectionEnd; } catch (e) {}
		draw();
		if (k < 0) { return; }
		now = box.children().eq(n).find("input, textarea")[k];
		if (now) { now.focus({ preventScroll: true }); try { now.setSelectionRange(a, z); } catch (e) {} }
	}
	// Which points of a line lie on the trip's own road.
	function touching(line) {
		var near = {}, i, k, n, a, b, cell = function (p) { return Math.round(p[1] * 1000) + "," + Math.round(p[0] * 1000); };
		for (i = 1; i < roadLine.length; i++) {
			a = roadLine[i - 1]; b = roadLine[i]; n = Math.max(1, Math.ceil(km(a, b) / 0.07));
			for (k = 0; k <= n; k++) { near[cell([a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n])] = 1; }
		}
		return line.map(function (p) {
			for (var x = -1; x <= 1; x++) { for (var y = -1; y <= 1; y++) { if (near[(Math.round(p[1] * 1000) + y) + "," + (Math.round(p[0] * 1000) + x)]) { return true; } } }
			return false;
		});
	}
	// Where a road from one of the trip's stops leaves the trip's own road for good: the rest of it is the detour.
	function leaves(line) { return touching(line).lastIndexOf(true); }
	// The same for a connector, which may cross the trip's road later on: where it stops running along it.
	function parts(line) {
		var on = touching(line), last = 0, run = 0, i;
		for (i = 1; i < line.length; i++) {
			run = on[i] && on[i - 1] ? run + km(line[i - 1], line[i]) : 0;
			if (run > 1 || last === i - 1 && on[i]) { last = i; }
		}
		// All the way along the trip, there is nothing else to show.
		return longOf(line.slice(last)) < 0.5 ? 0 : last;
	}
	// The shortest of the roads from some places on the trip to p, or nothing and why. off: only the part after it has left the trip's road.
	function shortest(from, p, off) {
		return $.when.apply($, from.map(function (one) { return askRoad(one, p).then(null, function (xhr) { if (xhr.status === 403) { createLoginWindow(); } return $.Deferred().resolve({}); }); })).then(function () {
			var best = null, message = "";
			Array.prototype.forEach.call(arguments, function (r) {
				var line, i, whole, rest, far;
				if (!r || !r.success) { message = (r && r.message) || message; return; }
				line = decode(r.road); i = off ? leaves(line) : 0; whole = longOf(line);
				if (i < 0) { return; }
				if (i >= line.length - 1) { i = line.length - 2; }
				rest = line.slice(i); far = longOf(rest);
				if (!best || far < best.off) { best = { off: far, line: rest, miles: r.miles * (whole ? far / whole : 1), minutes: r.minutes * (whole ? far / whole : 1) }; }
			});
			return $.Deferred().resolve(best, message);
		});
	}
	// fresh: also find the best place to leave the road. Otherwise from where it leaves now.
	function findDetour(p, fresh) {
		var asked = p.asked = (p.asked || 0) + 1, on, at, ends;
		if (roadLine.length < 2) { p.line = ""; return; }
		on = fresh || !p.fromLat ? nearestOn(roadLine, p.lat, p.lon) : nearestOn(roadLine, p.fromLat, p.fromLon);
		p.fromLat = on.lat; p.fromLon = on.lon;
		if (trip.follow === "straight") {
			p.line = encode([[on.lon, on.lat], [p.lon, p.lat]]); p.miles = Math.round(km([on.lon, on.lat], [p.lon, p.lat]) / 0.1609344) / 10; p.minutes = 0;
			draw(); return;
		}
		status("Finding the road to " + (p.name || "the detour") + "…");
		at = galaxiePlaces.bestPlace(trip.points, p);
		// From the stop before it and from the one after it, whichever has the shorter way off the road.
		ends = fresh ? [trip.points[Math.max(0, at - 1)], trip.points[Math.min(trip.points.length - 1, at)]] : [{ lat: on.lat, lon: on.lon }];
		shortest(ends, p, fresh).then(function (best, message) {
			if (asked !== p.asked || trip.detours.indexOf(p) < 0) { return; }
			if (!best && fresh && message === "") { findDetour(p, false); return; }
			if (!best) { status(message || "The road to the detour could not be looked up. Please try again."); draw(); return; }
			on = nearestOn(roadLine, best.line[0][1], best.line[0][0]);
			p.fromLat = on.lat; p.fromLon = on.lon; p.line = encode(best.line);
			p.miles = Math.round(best.miles * 10) / 10; p.minutes = Math.round(best.minutes);
			changed = true; status(miles); drawAround();
		});
	}
	// The trip's road changed: a detour that left it where it no longer goes finds a new place.
	function keepDetours() { trip.detours.forEach(function (p) { if (!p.line || nearestOn(roadLine, p.fromLat, p.fromLon).away > 0.15) { findDetour(p, true); } }); }
	function drawDetours() {
		if (!ready || !map) { return; }
		sides.forEach(function (m) { m.remove(); }); sides = [];
		map.getSource("detours").setData({ type: "FeatureCollection", features: trip.detours.filter(function (p) { return p.line; }).map(function (p) { return { type: "Feature", properties: {}, geometry: { type: "LineString", coordinates: [[p.fromLon, p.fromLat]].concat(decode(p.line)) } }; }) });
		trip.detours.forEach(function (p) {
			var e = $('<div class="jeDetour"></div>').attr("title", p.name).append(galaxiePlaces.icon("signs-post"))[0], pin = new maplibregl.Marker({ element: e, draggable: true }).setLngLat([p.lon, p.lat]).addTo(map), from;
			e.addEventListener("click", function (event) { event.stopPropagation(); });
			pin.on("dragend", function () { var at = pin.getLngLat(); p.lat = at.lat; p.lon = at.lng; changed = true; findDetour(p, true); });
			sides.push(pin);
			if (!p.line) { return; }
			from = new maplibregl.Marker({ element: $('<div class="jeFrom side" title="Where it leaves the road. Drag it along the road."></div>')[0], draggable: true }).setLngLat([p.fromLon, p.fromLat]).addTo(map);
			from.on("dragend", function () { var at = from.getLngLat(); p.fromLat = at.lat; p.fromLon = at.lng; changed = true; findDetour(p, false); });
			sides.push(from);
		});
	}

	// ---------- alternate routes ----------

	// An alternate route (2026-12-26, owner) is another road between two places on the trip, such as Utah 128 for I-70. Its two ends stay on
	// the road; the points between them (through) are dragged onto the road it should take.
	function placeAt(line, far) { var part = cut(line, Math.max(0.01, far)), p = part[part.length - 1]; return { lat: p[1], lon: p[0] }; }
	function addAlternate(on) {
		if (trip.alternates.length >= 10) { status("A journey can have 10 alternate routes at the most."); return; }
		var whole = longOf(roadLine), far = Math.max(5, whole * 0.2), a = Math.min(on.along, Math.max(0, whole - far)), from = placeAt(roadLine, a), to = placeAt(roadLine, Math.min(whole, a + far)), mid = placeAt(roadLine, a + far / 2);
		trip.alternates.push({ name: "", text: "", fromLat: from.lat, fromLon: from.lon, toLat: to.lat, toLon: to.lon, through: [mid], line: "", miles: 0, minutes: 0, mainMiles: 0, mainMinutes: 0 });
		changed = true; drawAlternates(); findAlternate(trip.alternates[trip.alternates.length - 1]);
		$("#jeAlternates input").eq(-2).trigger("focus");
		$("#jeAlternates li").last()[0].scrollIntoView({ block: "nearest" });
	}
	function through(places) {
		return $.ajax({ type: "post", url: S.base + "/api/Media.cfc?method=journeyConnector", dataType: "json", data: $.extend({ csrfToken: S.csrfToken, places: places.map(function (p) { return (+p.lat).toFixed(6) + "," + (+p.lon).toFixed(6); }).join(";") }, S.owner) }).then(function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
			return r || {};
		}, function (xhr) { if (xhr.status === 403) { createLoginWindow(); } return $.Deferred().resolve({}); });
	}
	function findAlternate(w) {
		var asked = w.asked = (w.asked || 0) + 1, a = nearestOn(roadLine, w.fromLat, w.fromLon), b = nearestOn(roadLine, w.toLat, w.toLon), t, between, line;
		if (!a || !b) { w.line = ""; return; }
		// Always the way the trip goes.
		if (b.along < a.along) { t = a; a = b; b = t; w.through.reverse(); }
		w.fromLat = a.lat; w.fromLon = a.lon; w.toLat = b.lat; w.toLon = b.lon; changed = true;
		if (trip.follow === "straight") {
			line = [a].concat(w.through, [b]).map(function (p) { return [p.lon, p.lat]; });
			w.line = encode(line); w.miles = Math.round(longOf(line) / 0.1609344) / 10; w.mainMiles = Math.round((b.along - a.along) / 0.1609344) / 10; w.minutes = w.mainMinutes = 0;
			drawAlternates(); return;
		}
		status("Finding the road" + (w.name ? " for " + w.name : "") + "…");
		// The trip's own road between the two, for its miles and time.
		between = trip.points.map(function (p) { return { p: p, along: nearestOn(roadLine, p.lat, p.lon).along }; }).filter(function (x) { return x.along > a.along + 0.05 && x.along < b.along - 0.05; }).map(function (x) { return x.p; });
		$.when(through([a].concat(w.through, [b])), through([a].concat(between.slice(0, 23), [b]))).then(function (r, main) {
			if (asked !== w.asked || trip.alternates.indexOf(w) < 0) { return; }
			if (!r.success || !main.success) { status(r.message || main.message || "The road could not be looked up. Please try again."); return; }
			w.line = r.road; w.miles = r.miles; w.minutes = r.minutes; w.mainMiles = main.miles; w.mainMinutes = main.minutes;
			status(miles); drawAlternates();
		});
	}
	// The trip's road changed: the ends go to the nearest place on it, and the miles and times are looked up again.
	function keepAlternates() { if (changed) { trip.alternates.forEach(findAlternate); } }
	function wayText(w) {
		var time = function (m) { return m ? ", about " + (m < 60 ? m + " minutes" : Math.floor(m / 60) + " h " + m % 60 + " min") : ""; };
		return w.line ? lengthText(w.miles) + time(w.minutes) + ". The trip's own road there: " + lengthText(w.mainMiles) + time(w.mainMinutes) + "." : "Its road isn't found yet";
	}
	function drawAlternates() {
		var had = document.activeElement, n = $("#jeAlternates input").index(had), a = 0, z = 0, now, box = $("#jeAlternates");
		try { a = had.selectionStart; z = had.selectionEnd; } catch (e) {}
		box.empty();
		trip.alternates.forEach(function (w, i) {
			var li = $('<li class="gpStop"></li>').appendTo(box), head = $('<div class="gpHead"></div>').append($('<span class="gpSide"></span>').append(galaxiePlaces.icon("code-branch")), $('<span class="jeWhat"></span>').text("Alternate route")).appendTo(li);
			head.append($('<input type="text" class="k-textbox" maxlength="120" placeholder="Its name, for example Utah 128" aria-label="Name of the alternate route">').val(w.name).on("input", function () { w.name = this.value; changed = true; }));
			head.append(button("", "trash-can", "Remove this alternate route", function () { trip.alternates.splice(i, 1); changed = true; drawAlternates(); }));
			$('<div class="gpRow"></div>').append(
				$('<input type="text" class="k-textbox" maxlength="200" placeholder="Why take it? (optional)" aria-label="Why take it">').val(w.text).on("input", function () { w.text = this.value; changed = true; }),
				button("Add a point to drag", "location-crosshairs", "", function () { addThrough(w); }).prop("disabled", w.through.length >= 5 || !w.line)
			).appendTo(li);
			$('<div class="k-form-hint"></div>').text(wayText(w) + " Drag the purple dot on the map onto the road you want.").appendTo(li);
		});
		if (n > -1) { now = $("#jeAlternates input")[n]; if (now) { now.focus({ preventScroll: true }); now.setSelectionRange(a, z); } }
		drawWays();
	}
	// Another point, in the middle of the longest stretch without one.
	function addThrough(w) {
		var line = decode(w.line), marks = [0].concat(w.through.map(function (p) { return nearestOn(line, p.lat, p.lon).along; }), [longOf(line)]), best = 1, i;
		for (i = 1; i < marks.length; i++) { if (marks[i] - marks[i - 1] > marks[best] - marks[best - 1]) { best = i; } }
		w.through.splice(best - 1, 0, placeAt(line, (marks[best] + marks[best - 1]) / 2));
		changed = true; drawAlternates();
	}
	function drawWays() {
		if (!ready || !map) { return; }
		ways.forEach(function (m) { m.remove(); }); ways = [];
		map.getSource("alternates").setData({ type: "FeatureCollection", features: trip.alternates.filter(function (w) { return w.line; }).map(function (w) { return { type: "Feature", properties: {}, geometry: { type: "LineString", coordinates: decode(w.line) } }; }) });
		trip.alternates.forEach(function (w) {
			function handle(name, title, at, moved) {
				var m = new maplibregl.Marker({ element: $("<div></div>").addClass("jeWay " + name).attr("title", title)[0], draggable: true }).setLngLat(at).addTo(map);
				m.getElement().addEventListener("click", function (event) { event.stopPropagation(); });
				m.on("dragend", function () { var x = m.getLngLat(); moved(x); findAlternate(w); drawWays(); });
				ways.push(m);
			}
			handle("", "Where it leaves the trip. Drag it along the road.", [w.fromLon, w.fromLat], function (x) { w.fromLat = x.lat; w.fromLon = x.lng; });
			handle("", "Where it comes back. Drag it along the road.", [w.toLon, w.toLat], function (x) { w.toLat = x.lat; w.toLon = x.lng; });
			w.through.forEach(function (p) { handle("through", "Drag it onto the road this route should take", [p.lon, p.lat], function (x) { p.lat = x.lat; p.lon = x.lng; }); });
		});
	}

	// ---------- connectors ----------

	// A connector (2026-12-26, owner) is a road sign: a short dotted line from anywhere on the road, along the real road towards another place,
	// with an arrow and its name. It adds no stop and no miles. road is the whole way there, asked for once; line is the part that shows.
	var LENGTHS = [5, 10, 15, 25, 50], ICONS = [["none", "None"], ["airport", "Airport"], ["train", "Train"], ["ferry", "Ferry"], ["city", "City"], ["park", "Park"]], roads = [];
	function km(a, b) { var c = Math.cos((a[1] + b[1]) * Math.PI / 360); return Math.hypot((b[0] - a[0]) * c, b[1] - a[1]) * 111.2; }
	// The place on a line nearest to a point: { lat, lon, away, along }, in kilometers.
	function nearestOn(line, lat, lon) {
		var best = null, gone = 0, c = Math.cos(lat * Math.PI / 180), i, a, b, x, y, t, at, away;
		for (i = 1; i < line.length; i++) {
			a = line[i - 1]; b = line[i]; x = (b[0] - a[0]) * c; y = b[1] - a[1];
			t = x || y ? Math.max(0, Math.min(1, ((lon - a[0]) * c * x + (lat - a[1]) * y) / (x * x + y * y))) : 0;
			at = [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]; away = km(at, [lon, lat]);
			if (!best || away < best.away) { best = { lat: +at[1].toFixed(6), lon: +at[0].toFixed(6), away: away, along: gone + km(a, at) }; }
			gone += km(a, b);
		}
		return best;
	}
	function cut(line, length) {
		var out = [line[0]], gone = 0, i, step, t;
		for (i = 1; i < line.length; i++) {
			step = km(line[i - 1], line[i]);
			if (length && gone + step >= length) { t = step ? (length - gone) / step : 0; out.push([line[i - 1][0] + (line[i][0] - line[i - 1][0]) * t, line[i - 1][1] + (line[i][1] - line[i - 1][1]) * t]); break; }
			gone += step; out.push(line[i]);
		}
		// A long one needs no more points than the eye sees.
		step = Math.ceil(out.length / 1500);
		return (step > 1 ? out.filter(function (p, n) { return n % step === 0 || n === out.length - 1; }) : out).map(function (p) { return [+p[0].toFixed(5), +p[1].toFixed(5)]; });
	}
	function roadOf(c) { return (roads.filter(function (r) { return r.of === c; })[0] || {}).line; }
	function show(c) { var road = roadOf(c); if (road) { c.line = cut(road, c.miles ? c.miles * 1.609344 : 0); } }
	// Where it leads, in a window of its own (2026-12-27, owner: typed in "Add a place" it became a stop). there: the place that was clicked,
	// beside the road; the sign stands there unless another place is picked.
	function addConnector(on, there) {
		var input, over, box, picked = null, say = $('<div class="k-form-hint" role="status"></div>'), body = $("<div></div>");
		if (trip.connectors.length >= 20) { warn("No more connectors", "A journey can have 20 connectors at the most."); return; }
		function ready() { over.busy(!picked && !(there && $.trim(input.val()))); }
		input = $('<input type="text" id="jeLeads" autocomplete="off">').attr("placeholder", there ? "For example Harry Reid Airport" : "Start typing, for example St. George");
		body.append(
			$("<p></p>").text(there ? "A connector is a sign that points the way to another place. This one stands where you clicked: type its name. Or pick a place from the list, and it points there instead." : "A connector is a short dotted line with a sign that points the way to another place. It adds no stop and no miles."),
			$('<div class="gpField"></div>').append($('<label for="jeLeads"></label>').text(there ? "Name" : "Where does it lead?"), input), say);
		over = galaxiePlaces.sheet({
			title: "Add a connector", body: body,
			changed: function () { return false; },
			save: function () {
				var name = $.trim(input.val()), c = picked ? { name: picked.typed ? "" : picked.name, toLat: picked.lat, toLon: picked.lon, miles: 15 } : { name: name, toLat: there.lat, toLon: there.lon, miles: 0 };
				// Its icon, when the name says what it is. The list has them all.
				var icon = /\b(airport|airfield)\b/i.test(c.name) ? "airport" : /\bferry\b/i.test(c.name) ? "ferry" : /\b(national|state) (park|monument|forest)\b/i.test(c.name) ? "park" : "none";
				c = $.extend({ lat: on.lat, lon: on.lon, line: [], icon: icon, card: null, pictures: [] }, c);
				trip.connectors.push(c); changed = true; drawConnectors();
				if (picked) { findConnector(c); } else { leave(c); }
				$("#jeConnectors li").last()[0].scrollIntoView({ block: "nearest" });
			}
		});
		box = galaxiePlaces.search({ id: "je", input: input, say: status, keepText: true, near: function () { return on; }, take: function (place) {
			picked = place; say.text(place.typed ? "It leads to " + place.name + ". You can name it in the list." : "It leads to " + place.name + (place.address && place.address !== place.name ? ", " + place.address : "") + "."); ready();
		} });
		// A name is enough for a place that was clicked: no list with nothing in it, over the Save button.
		if (there) { box.bind("open", function (e) { if (!this.dataSource.view().length) { e.preventDefault(); } }); }
		// Changed after a pick, it isn't that place anymore.
		input.on("input", function () { picked = null; say.text(""); ready(); });
		ready(); over.center();
		// After Kendo, which gives the keyboard to the window itself.
		setTimeout(function () { input.trigger("focus"); }, 60);
	}
	// To a place that was clicked: from where the road there leaves the trip, as a detour does. The nearest place can be on the wrong side of a mountain.
	function leave(c) {
		var at = galaxiePlaces.bestPlace(trip.points, { lat: c.toLat, lon: c.toLon }), ends = [trip.points[Math.max(0, at - 1)], trip.points[Math.min(trip.points.length - 1, at)]], asked = c.asked = (c.asked || 0) + 1;
		if (trip.follow === "straight") { findConnector(c); return; }
		status("Finding the road to " + c.name + "…");
		shortest(ends, { lat: c.toLat, lon: c.toLon }, true).then(function (best) {
			var on;
			if (asked !== c.asked) { return; }
			if (!best) { findConnector(c); return; }
			on = nearestOn(roadLine, best.line[0][1], best.line[0][0]);
			c.lat = on.lat; c.lon = on.lon; status(miles);
			roads = roads.filter(function (x) { return x.of !== c; }); roads.push({ of: c, line: best.line });
			show(c); drawConnectors(); seeSign(c);
		});
	}
	function findConnector(c, then) {
		var asked = c.asked = (c.asked || 0) + 1, way, from;
		status("Finding the road to " + c.name + "…");
		$.ajax({ type: "post", url: S.base + "/api/Media.cfc?method=journeyConnector", dataType: "json", data: $.extend({ csrfToken: S.csrfToken, fromLat: c.lat, fromLon: c.lon, toLat: c.toLat, toLon: c.toLon }, S.owner) }).then(function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
			if (asked !== c.asked) { return; }
			status(r && r.success ? miles : (r && r.message) || "The road could not be looked up. Please try again.");
			if (!r || !r.success) { return; }
			// The road there can follow the trip for miles (2026-12-27, owner: "the connecter overlaps the route"). It starts where the two part.
			way = decode(r.road); from = parts(way); way = way.slice(from);
			if (from) { from = nearestOn(roadLine, way[0][1], way[0][0]); c.lat = from.lat; c.lon = from.lon; }
			roads = roads.filter(function (x) { return x.of !== c; }); roads.push({ of: c, line: way });
			if (then) { then(); }
			show(c); drawConnectors(); seeSign(c);
		}, function (xhr) { if (xhr.status === 403) { createLoginWindow(); } status("The road could not be looked up. Please try again."); });
	}
	function lengthText(miles) { return !miles ? "All the way" : trip.units === "km" ? Math.round(miles * 1.609344) + " km" : Math.round(miles * 10) / 10 + (miles === 1 ? " mile" : " miles"); }
	function drawConnectors() {
		var box = $("#jeConnectors").empty();
		trip.connectors.forEach(function (c, i) {
			var li = $('<li class="gpStop"></li>').appendTo(box), head = $('<div class="gpHead"></div>').append(galaxiePlaces.icon("diamond-turn-right")).appendTo(li), input = $('<input type="text">').appendTo(head), list, icons, row, place;
			var gone = function () { trip.connectors.splice(i, 1); changed = true; drawConnectors(); };
			input.addClass("k-textbox").attr({ maxlength: 120, "aria-label": "The name on the connector" }).val(c.name).on("input", function () { c.name = this.value; changed = true; drawSigns(); });
			head.append(button("", "trash-can", "Remove this connector", gone));
			list = $("<select></select>").attr("id", "jeLength" + i);
			LENGTHS.concat(LENGTHS.indexOf(c.miles) < 0 && c.miles ? [c.miles] : []).sort(function (a, b) { return a - b; }).concat(0).forEach(function (m) { list.append($("<option></option>").val(m).text(lengthText(m))); });
			icons = $("<select></select>").attr("id", "jeIcon" + i);
			ICONS.forEach(function (x) { icons.append($("<option></option>").val(x[0]).text(x[1])); });
			row = $('<div class="gpRow"></div>').append($("<label></label>").attr("for", "jeLength" + i).text("Connector length"), list, $("<label></label>").attr("for", "jeIcon" + i).text("Icon"), icons).appendTo(li);
			icons.val(c.icon || "none").kendoDropDownList({ autoWidth: true, change: function () { c.icon = this.value(); changed = true; drawSigns(); } });
			// The same card and pictures as a stop has. The card is about the place it leads to, not about where it leaves the road.
			place = Object.create(c, { lat: { value: c.toLat }, lon: { value: c.toLon }, card: { value: c.card, writable: true } });
			$('<span class="jeTogether"></span>').appendTo(row).append(
				galaxiePlaces.cardButton(place, { changed: function () { c.card = place.card; changed = true; } }, function (focus) { drawConnectors(); $("#jeConnectors > li").eq(i).find(focus).trigger("focus"); }),
				galaxiePlaces.filled(button((c.pictures || []).length ? "Pictures (" + c.pictures.length + ")" : "Add pictures", "camera-retro", "", function () { c.pictures = c.pictures || []; picturesWindow(c); }).addClass("gpPicturesButton"), !!(c.pictures || []).length));
			list.val(c.miles).kendoDropDownList({ autoWidth: true, change: function () {
				c.miles = +this.value(); changed = true;
				if (roadOf(c)) { show(c); drawSigns(); seeSign(c); } else { findConnector(c); }
			} });
		});
		drawSigns();
	}
	// The dotted lines, where each one starts, and its sign. Both ends can be dragged along their road.
	function drawSigns() {
		if (!ready || !map) { return; }
		signs.forEach(function (m) { m.remove(); }); signs = [];
		map.getSource("connectors").setData({ type: "FeatureCollection", features: trip.connectors.filter(function (c) { return c.line.length > 1; }).map(function (c) { return { type: "Feature", properties: {}, geometry: { type: "LineString", coordinates: c.line } }; }) });
		trip.connectors.forEach(function (c) {
			var from = new maplibregl.Marker({ element: $('<div class="jeFrom" title="Drag along the road"></div>')[0], draggable: true }).setLngLat([c.lon, c.lat]).addTo(map), end = c.line[c.line.length - 1], sign, e;
			signs.push(from);
			from.on("dragend", function () {
				var at = from.getLngLat(), on = nearestOn(roadLine, at.lat, at.lng);
				if (on) { c.lat = on.lat; c.lon = on.lon; }
				changed = true; drawSigns(); findConnector(c);
			});
			if (c.line.length < 2) { return; }
			e = galaxieStops.sign("To " + c.name, c.line, "jeSign", c.icon);
			e.addEventListener("click", function (event) { event.stopPropagation(); });
			sign = new maplibregl.Marker({ element: e, anchor: e.side, draggable: true }).setLngLat(end).addTo(map);
			signs.push(sign);
			sign.on("dragend", function () {
				var at = sign.getLngLat(), set = function () {
					var on = nearestOn(roadOf(c), at.lat, at.lng), all = nearestOn(roadOf(c), c.toLat, c.toLon).along;
					// Let go near the place itself, it goes all the way.
					c.miles = on.along > all * 0.98 ? 0 : Math.max(1, Math.round(on.along / 1.609344));
					changed = true;
				};
				if (roadOf(c)) { set(); show(c); drawConnectors(); } else { findConnector(c, set); }
			});
		});
	}

	// ---------- finding a place ----------

	galaxiePlaces.search({
		id: "je", say: status,
		near: function () { return trip.points[trip.points.length - 1]; },
		take: function (place) { add($.extend(point(place.lat, place.lon, place.typed ? "" : place.name), { kind: place.kind, services: place.services })); fit(); $("#jeSearch").trigger("focus"); }
	});

	// ---------- pictures ----------

	function pick(take, many) { filesFor = take; $("#jeFiles").prop("multiple", !!many).val("").trigger("click"); }
	$("#jeFiles").on("change", function () {
		var files = Array.prototype.slice.call(this.files), take = filesFor, failed = 0, total = files.length;
		var url = S.base + "/api/Media.cfc?method=uploadImage&mediaProcessType=post&csrfToken=" + encodeURIComponent(S.csrfToken);
		// One after the other, so they keep their order.
		var next = function () {
			var file = files.shift(), form = new FormData();
			if (!file) { draw(); drawPicks(); changed = true; status(failed ? failed + (failed === 1 ? " picture" : " pictures") + " could not be uploaded." : ""); return; }
			status("Uploading picture " + (total - files.length) + " of " + total + "…");
			galaxiePictures.fill(form, file, file.name, url).then(function () {
				return $.ajax({ url: url, type: "POST", data: form, processData: false, contentType: false, dataType: "json" });
			}).then(function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				if (r && r.location) { take(r.location); } else { failed++; }
				next();
			}, function (xhr) { if (xhr && xhr.status === 403) { createLoginWindow(); status(""); return; } failed++; next(); });
		};
		if (total) { next(); }
	});
	function drawPicks() {
		$.each({ jeCoverPick: "cover", jeEndPick: "endPicture" }, function (id, key) {
			var box = $("#" + id).empty();
			if (trip[key]) { box.append($('<img class="jeThumb" alt="">').attr("src", trip[key])); }
			box.append(button(trip[key] ? "Change..." : "Upload a picture...", "camera-retro", "", function () { pick(function (src) { trip[key] = src; }, false); }), " ");
			if (trip[key]) { box.append(button("Remove", "trash-can", "", function () { trip[key] = ""; changed = true; drawPicks(); })); }
		});
	}

	// ---------- options, preview, save ----------

	function listValue(id, value) { var list = $("#" + id).data("kendoDropDownList"); if (list) { list.value(String(value)); } }
	$.each(LISTS, function (id, key) {
		$("#" + id).val(String(trip[key])).css("width", 320).kendoDropDownList({ change: function () {
			trip[key] = key === "photoSeconds" ? +this.value() : this.value(); changed = true;
			if (key === "follow" || key === "units") { findRoad(); }
			if (key === "units") { drawConnectors(); drawAlternates(); draw(); }
			if (key === "follow") { trip.detours.forEach(function (p) { p.line = ""; }); }
		} });
	});
	$("#jeMore").on("click", function (e) { e.preventDefault(); galaxiePlaces.sheet({ title: "What you can do here", width: 560, body: $('<ul class="jeTips"></ul>').html($("#jeHelp").html()) }); });
	$("#jeTitle").val(trip.title).on("input", function () { trip.title = this.value; changed = true; });
	$("#jeSubtitle").val(trip.subtitle).on("input", function () { trip.subtitle = this.value; changed = true; });
	// What readers see about the road. Weather needs nothing from here, so its box opens no window.
	var DETAILS = { jeShowScore: "showScore", jeShowElevation: "showElevation", jeShowTraffic: "showTraffic", jeShowWeather: "showWeather" };
	function showLinks() { $("#jeEditDetails").toggle(!!(trip.showScore || trip.showElevation || trip.showTraffic)); }
	$.each(DETAILS, function (id, key) {
		$("#" + id).prop("checked", !!trip[key]).on("change", function () { trip[key] = this.checked; changed = true; if (this.checked && key !== "showWeather") { justOn = true; } showLinks(); });
	});
	$("#jeEditDetails").on("click", function (e) { e.preventDefault(); if (stops().length > 1) { detailsWindow($.noop); } else { warn("Add the stops first", "The road details are about the road between the stops."); } });
	$("#jeAboutDetails").on("click", function (e) {
		e.preventDefault();
		galaxiePlaces.sheet({ title: "Road details", width: 560, body: $('<div><p><b>Interest</b> is your score for each part of the road, from 1 to 10. It colors the road.</p>'
			+ "<p><b>Elevation</b> shows how high the road is, how much it climbs and its highest point. The blog looks it up for you.</p>"
			+ "<p><b>Traffic</b> says how busy each part usually is, from wide open to congested. It colors the road when Interest is off.</p>"
			+ "<p><b>Weather</b> shows what it's like at a stop right now, when a reader asks. The United States works without a key. Other countries need your Azure Maps key.</p>"
			+ "<p>For the first three, a window opens after you press Save journey.</p></div>") });
	});
	showLinks();
	$("#jeLineColor").val(trip.lineColor).on("input", function () { trip.lineColor = this.value; changed = true; if (ready) { map.setPaintProperty("road", "line-color", this.value); } });

	function preview() {
		var box = $("#jePreview").empty();
		if (stops().length < 2) { box.append($("<p></p>").text("Add at least two stops first, under Route and pictures.")); return; }
		status("Making the preview…");
		post("previewJourney").then(function (r) {
			status(r && r.success ? "" : (r && r.message) || "The preview could not be made.");
			if (r && r.success) {
				$('<iframe class="jeFrame" title="Preview of the journey" allowfullscreen></iframe>').toggleClass("phone", phone).attr("src", S.base + "/preview/maps.cfm?journeyDraft=1&n=" + Date.now()).appendTo(box);
			}
		}, function () { status("The preview could not be made. Please try again."); });
	}
	function size(isPhone) { phone = isPhone; $("#jeAsPhone").toggleClass("k-primary", phone); $("#jeAsComputer").toggleClass("k-primary", !phone); preview(); }
	$("#jeAsPhone").on("click", function () { size(true); });
	$("#jeAsComputer").on("click", function () { size(false); });

	// The road details (2026-12-26, owner): what is ticked under Options, all in one window. It opens after Save journey is pressed, when one
	// was just turned on or something is missing, and from the Options tab. The two for each part start in the middle.
	var justOn = false, TRAFFIC = ["Wide open", "Light", "Steady", "Busy", "Congested"];
	function perMeter() { return trip.units === "km" ? 1 : 3.28084; }
	function heightsAreOld() { return !trip.heights || !trip.heights.length || trip.heightsOf !== galaxieElevation.name(roadLine); }
	function missing() {
		var parts = stops().slice(1);
		return trip.showScore && parts.some(function (p) { return !p.score; }) || trip.showTraffic && parts.some(function (p) { return !p.traffic; }) || trip.showElevation && heightsAreOld();
	}
	// Galaxie fills it in from the road, and what it found can be changed: a sign at the pass knows better.
	function heightsPart() {
		var box = $('<div class="jeHeights"></div>'), found = null, unit = trip.units === "km" ? " m" : " ft", of = galaxieElevation.name(roadLine), highest, climb;
		function number(label, meters, step) {
			var input = $("<input>").attr("aria-label", label).val(Math.round(meters * perMeter()));
			$(".jeNumbers", box).append($("<span></span>").append($("<label></label>").text(label + ":"), input));
			return input.kendoNumericTextBox({ format: "n0", decimals: 0, step: step, min: label === "Highest point" ? -1500 : 0, max: 1500000, spinners: false }).data("kendoNumericTextBox");
		}
		function show(f) {
			found = f;
			box.html(galaxieElevation.svg(f.heights) + '<div class="jeNumbers"></div>');
			highest = number("Highest point", f.highest, 10); climb = number("Climbing in all", f.climb, 100);
			$(".jeNumbers", box).append($("<span></span>").text(trip.units === "km" ? "Both in meters." : "Both in feet."));
		}
		function look() {
			box.empty().append($("<p></p>").text("Looking up the heights along the road…"));
			galaxieElevation.of(roadLine).then(show, function (error) {
				console.log("The heights: " + error);
				box.empty().append($("<p></p>").text("The heights could not be looked up. You can save without them, and readers see the journey without its elevation. "), button("Try again", "", "", look));
			}).then(function () { if (opened) { opened.center(); } });
		}
		var opened = null;
		return {
			element: box,
			start: function (w) { opened = w; if (heightsAreOld()) { look(); } else { show({ heights: trip.heights, highest: trip.highest, climb: trip.climb }); w.center(); } },
			keep: function () {
				var h = highest && highest.value(), c = climb && climb.value(), was = JSON.stringify([trip.heights, trip.highest, trip.climb]);
				if (!found) { trip.heights = []; trip.heightsOf = ""; trip.highest = trip.climb = 0; }
				else {
					trip.heights = found.heights; trip.heightsOf = of;
					// Only what was typed is worked out again, or feet would drift on their way to meters and back.
					trip.highest = h === null || h === Math.round(found.highest * perMeter()) ? found.highest : Math.round(h / perMeter());
					trip.climb = c === null || c === Math.round(found.climb * perMeter()) ? found.climb : Math.round(c / perMeter());
				}
				if (JSON.stringify([trip.heights, trip.highest, trip.climb]) !== was) { changed = true; }
			}
		};
	}
	function detailsWindow(then) {
		var parts = stops().slice(1), box = $('<div class="jeParts"></div>'), body = $("<div></div>"), heights = trip.showElevation ? heightsPart() : null, both = trip.showScore && trip.showTraffic;
		var scores = parts.map(function (p) { return p.score || 5; }), traffic = parts.map(function (p) { return p.traffic || 3; }), shown;
		function pick(values, i, what, names) {
			var list = $("<select></select>").attr("aria-label", what + " from " + (stops()[i].name || "stop " + (i + 1)) + " to " + (parts[i].name || "stop " + (i + 2)));
			names.forEach(function (text, n) { list.append($("<option></option>").val(n + 1).text(text)); });
			box.append($("<div></div>").append(list));
			list.val(values[i]).kendoDropDownList({ height: 340, change: function () { values[i] = +this.value(); } });
		}
		if (heights) { body.append($("<h4></h4>").text("Elevation"), heights.element); }
		if (trip.showScore || trip.showTraffic) {
			if (heights) { body.append($("<h4></h4>").text("Each part of the road")); }
			body.append($("<p></p>").text((both ? "How interesting and how busy" : trip.showScore ? "How interesting" : "How busy") + " is each part of the road? They start in the middle, so you only change the ones that stand out."), box);
			if (both) { box.addClass("two").append('<div class="jeHead"></div><b class="jeHead">Interest</b><b class="jeHead">Traffic</b>'); }
			parts.forEach(function (p, i) {
				box.append($('<div class="jePart"></div>').text((stops()[i].name || "Stop " + (i + 1)) + " to " + (p.name || "Stop " + (i + 2))));
				if (trip.showScore) { pick(scores, i, "Interest", ["1, nothing to see", 2, 3, 4, 5, 6, 7, 8, 9, "10, unforgettable"]); }
				if (trip.showTraffic) { pick(traffic, i, "Traffic", TRAFFIC); }
			});
		}
		shown = galaxiePlaces.sheet({
			title: "Road details", width: both ? 760 : 640, body: body,
			changed: function () { return false; },
			save: function () {
				parts.forEach(function (p, i) {
					if (trip.showScore && p.score !== scores[i]) { p.score = scores[i]; changed = true; }
					if (trip.showTraffic && p.traffic !== traffic[i]) { p.traffic = traffic[i]; changed = true; }
				});
				if (heights) { heights.keep(); }
				justOn = false; then();
			}
		});
		if (heights) { heights.start(shown); }
	}

	// The pictures of the journey for the post cards (3 to 2) and for shared links (1200 by 630), drawn by the player itself in a frame that
	// nobody sees (2026-12-26, owner). Nothing in the way of saving: without them (no answer from a map server), the ones it had stay.
	function pictures() {
		var done = $.Deferred(), frame, late, out = {};
		function end() { clearTimeout(late); if (frame) { frame.remove(); } done.resolve(out); }
		if (trip.cover) { return done.resolve(out); }
		late = setTimeout(end, 60000);
		post("previewJourney").then(function (r) {
			if (!r || !r.success) { end(); return; }
			// In sight of the browser, or it would not draw: see-through, and behind everything.
			frame = $('<iframe aria-hidden="true" tabindex="-1" title=""></iframe>').css({ position: "fixed", left: 0, top: 0, width: 420, height: 280, border: 0, opacity: 0, zIndex: -1, pointerEvents: "none" });
			frame.on("load", function () {
				var player = frame[0].contentWindow.galaxieJourney;
				if (!player || !player.still) { end(); return; }
				player.still().then(function (card) {
					out.cardPicture = card;
					frame.css({ width: 600, height: 315 });
					return new Promise(function (ok) { setTimeout(ok, 400); }).then(function () { return player.still(); }).then(function (share) { out.sharePicture = share; });
				}).then(end, end);
			}).attr("src", S.base + "/preview/maps.cfm?journeyDraft=1&picture=1&n=" + Date.now()).appendTo(document.body);
		}, end);
		return done;
	}

	$("#jeSave").on("click", function () {
		if (stops().length > 1 && (trip.showScore || trip.showElevation || trip.showTraffic) && (justOn || missing())) { detailsWindow(saveAll); return; }
		saveAll();
	});
	function saveAll() {
		var save = $("#jeSave");
		if (stops().length < 2) { warn("Add the stops first", "A journey needs a start and at least one more stop."); return; }
		save.prop("disabled", true); status("Making the picture for your post cards…");
		pictures().then(function (made) { status("Saving…"); return post("saveJourney", made); }).then(function (r) {
			save.prop("disabled", false); status("");
			if (!r || !r.success) { warn("The journey wasn't saved", (r && r.message) || "Please try again."); return; }
			changed = false;
			if (typeof window.galaxieRefreshHeroEditorPreview === "function") { window.galaxieRefreshHeroEditorPreview(true); }
			if (typeof window.galaxieHeroSummaryRefresh === "function") { window.galaxieHeroSummaryRefresh(); }
			if (S.owner.pageCollectionId) {
				try { reloadPageCollectionHeroPreview(S.owner.pageCollectionId); } catch (e) {}
				try { $("#configurePageCollectionsWindow").data("kendoWindow").refresh(); } catch (e) {}
			}
			close();
		}, function (xhr) { save.prop("disabled", false); status(""); if (xhr.status !== 403) { warn("The journey wasn't saved", "The blog didn't answer. Please try again."); } });
	}

	var close = galaxiePlaces.window(root, {
		title: "Journey", lost: "The changes to this journey are lost.",
		changed: function () { return changed; },
		close: function () { changed = false; $(document).off(".jeLetGo"); if (map) { map.remove(); map = null; } }
	});

	$(".jeTab").on("click", function () {
		var view = $(this).data("view");
		$(".jeTab").removeClass("k-primary").attr("aria-selected", "false");
		$(this).addClass("k-primary").attr("aria-selected", "true");
		$(".jeView").hide().filter("#jeView-" + view).show();
		if (view === "route" && map) { map.resize(); }
		if (view === "preview") { preview(); } else { $("#jePreview").empty(); }
	});
	draw();
	drawAlternates();
	drawConnectors();
	drawPicks();
	startMap();
	// For tests.
	root.data("journey", { trip: trip, map: function () { return map; } });
})();
