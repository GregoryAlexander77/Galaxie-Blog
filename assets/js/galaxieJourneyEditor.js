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
		photoSeconds: 4, distance: "normal", units: galaxiePlaces.units(), showScore: false, end: "circle", endPicture: "", lineColor: "#ff7a1a",
		points: (S.fromRoute || []).map(function (r) { return $.extend(point(r.lat, r.lon, r.name), r.details); })
	};
	var map = null, ready = false, pins = [], asking = 0, waiting = 0, changed = false, filesFor = null, popup = null, phone = false;
	var root = $("#journeyEditor"), roadLine = [], signs = [], miles = "";
	trip.connectors = trip.connectors || [];
	var LISTS = { jeUnits: "units", jeSpeed: "speed", jePace: "pace", jeDistance: "distance", jeMapKind: "map", jeFollow: "follow", jePhotos: "photos", jePhotosPhone: "photosPhone", jePhotoSeconds: "photoSeconds", jeEnd: "end" };

	function point(lat, lon, name, via) { return { lat: +lat, lon: +lon, name: name || "", via: !!via, score: 0, pictures: [], kind: "stop", services: [], card: null }; }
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

	// The list itself, with its drag and drop, is the one the map windows have too (galaxiePlaces.js). A stop here has pictures and a score.
	var list = galaxiePlaces.stops($("#jeStops"), {
		points: function () { return trip.points; },
		changed: function () { changed = true; },
		moved: function () { route(); },
		remove: remove,
		draw: function () { draw(); },
		more: function (li, p, number, row) {
			var score;
			row.append(button("Add pictures", "camera-retro", "", function () { pick(function (src) { p.pictures.push({ src: src, caption: "", credit: "" }); }, true); }));
			if (number > 1) {
				score = $("<select class=\"jeScore\"></select>").attr("aria-label", "How scenic is the road to this stop");
				score.append($("<option></option>").val(0).text("Scenic score: none"));
				for (var n = 1; n <= 10; n++) { score.append($("<option></option>").val(n).text("Scenic score: " + n)); }
				score.val(p.score || 0).on("change", function () { p.score = +this.value; changed = true; });
				row.append(score);
			}
			if (p.pictures.length) { row.after(drawPictures(p)); }
		}
	});
	function draw() {
		list.draw();
		$("#jeStops").find("select.jeScore").each(function () { $(this).kendoDropDownList({ autoWidth: true }); });
		drawPins();
	}
	function drawPictures(p) {
		var box = $('<div class="jePictures"></div>');
		p.pictures.forEach(function (picture, i) {
			var words = $("<div></div>");
			words.append($('<input type="text" class="k-textbox" maxlength="200" placeholder="Caption (optional)" aria-label="Caption">').val(picture.caption).on("input", function () { picture.caption = this.value; changed = true; }));
			words.append($('<input type="text" class="k-textbox" maxlength="120" placeholder="Photo by (optional)" aria-label="Photo by">').val(picture.credit).on("input", function () { picture.credit = this.value; changed = true; }));
			box.append($('<div class="jePicture"></div>').append($('<img alt="">').attr("src", picture.src), words, $("<div></div>").append(
				button("", "arrow-up", "Show earlier", function () { p.pictures.splice(i, 1); p.pictures.splice(i - 1, 0, picture); changed = true; draw(); }).prop("disabled", i === 0),
				button("", "trash-can", "Remove this picture", function () { p.pictures.splice(i, 1); changed = true; draw(); }))));
		});
		return box;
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
				if (r && r.success) { drawRoad(r.road); miles = trip.follow === "straight" ? "" : trip.units === "km" ? Math.round(r.miles * 1.609344) + " km" : r.miles + " miles"; status(miles); }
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
			e.addEventListener("click", function (event) { event.stopPropagation(); });
			pin = new maplibregl.Marker({ element: e, draggable: true }).setLngLat([p.lon, p.lat]).addTo(map);
			pin.on("dragend", function () { var at = pin.getLngLat(); p.lat = at.lat; p.lon = at.lng; route(); });
			return pin;
		});
	}
	function fit() {
		if (!map || !trip.points.length) { return; }
		var b = new maplibregl.LngLatBounds();
		trip.points.forEach(function (p) { b.extend([p.lon, p.lat]); });
		map.fitBounds(b, { padding: 50, maxZoom: 11, duration: 600 });
	}
	function startMap() {
		map = new maplibregl.Map({ container: "jeMap", style: "https://tiles.openfreemap.org/styles/liberty", center: [-98, 39], zoom: 3, attributionControl: { compact: true } });
		map.addControl(new maplibregl.NavigationControl({ showCompass: false }), "top-right");
		// The stylesheet can arrive after the map is made, and MapLibre misses that first change of size: the map then filled only a strip.
		var touched = false;
		map.on("movestart", function (e) { if (e.originalEvent) { touched = true; } });
		new ResizeObserver(function () { if (!map || !map.getContainer().clientWidth) { return; } map.resize(); if (ready && !touched) { fit(); } }).observe(map.getContainer());
		map.once("style.load", function () {
			map.addSource("road", { type: "geojson", data: { type: "FeatureCollection", features: [] } });
			map.addLayer({ id: "road", type: "line", source: "road", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": trip.lineColor, "line-width": 5 } });
			map.addSource("connectors", { type: "geojson", data: { type: "FeatureCollection", features: [] } });
			map.addLayer({ id: "connectors-edge", type: "line", source: "connectors", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": "#ffffff", "line-width": 9, "line-dasharray": [0, 1.2] } });
			map.addLayer({ id: "connectors", type: "line", source: "connectors", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": "#1c6b43", "line-width": 6, "line-dasharray": [0, 1.8] } });
			ready = true; drawPins(); drawSigns(); fit(); if (trip.points.length) { findRoad(); }
		});
		map.on("click", function (e) {
			var at = e.lngLat, ask = $('<div class="gpAsk"></div>');
			if (popup) { popup.remove(); }
			ask.append(button("Add a stop here", "location-dot", "", function () { popup.remove(); add(point(at.lat, at.lng, "")); $("#jeStops input").last().trigger("focus"); }));
			if (trip.points.length > 1) {
				ask.append(button("Add a stop along the way", "location-dot", "", function () { popup.remove(); var p = point(at.lat, at.lng, ""); add(p, galaxiePlaces.bestPlace(trip.points, p)); }));
				ask.append(button("Make the road go through here", "route", "", function () { popup.remove(); var p = point(at.lat, at.lng, "", true); add(p, galaxiePlaces.bestPlace(trip.points, p)); }));
			}
			// On the road itself, or next to it.
			var on = nearestOn(roadLine, at.lat, at.lng), there = on && map.project([on.lon, on.lat]);
			if (on && Math.hypot(there.x - e.point.x, there.y - e.point.y) < 14) {
				ask.append(button("Add a connector here", "diamond-turn-right", "", function () { popup.remove(); addConnector(on); }));
			}
			popup = new maplibregl.Popup({ closeButton: false }).setLngLat(at).setDOMContent(ask[0]).addTo(map);
		});
	}

	// ---------- connectors ----------

	// A connector (2026-12-26, owner) is a road sign: a short dotted line from anywhere on the road, along the real road towards another place,
	// with an arrow and its name. It adds no stop and no miles. road is the whole way there, asked for once; line is the part that shows.
	var LENGTHS = [5, 10, 15, 25, 50], roads = [];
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
	function addConnector(on) {
		if (trip.connectors.length >= 20) { status("A journey can have 20 connectors at the most."); return; }
		trip.connectors.push({ lat: on.lat, lon: on.lon, name: "", toLat: null, toLon: null, miles: 15, line: [] });
		changed = true; drawConnectors();
		$("#jeConnectors input").last().trigger("focus");
		$("#jeConnectors li").last()[0].scrollIntoView({ block: "nearest" });
	}
	function findConnector(c, then) {
		var asked = c.asked = (c.asked || 0) + 1;
		if (c.toLat === null) { drawSigns(); return; }
		status("Finding the road to " + c.name + "…");
		$.ajax({ type: "post", url: S.base + "/api/Media.cfc?method=journeyConnector", dataType: "json", data: $.extend({ csrfToken: S.csrfToken, fromLat: c.lat, fromLon: c.lon, toLat: c.toLat, toLon: c.toLon }, S.owner) }).then(function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
			if (asked !== c.asked) { return; }
			status(r && r.success ? miles : (r && r.message) || "The road could not be looked up. Please try again.");
			if (!r || !r.success) { return; }
			roads = roads.filter(function (x) { return x.of !== c; }); roads.push({ of: c, line: decode(r.road) });
			if (then) { then(); }
			show(c); drawConnectors();
		}, function (xhr) { if (xhr.status === 403) { createLoginWindow(); } status("The road could not be looked up. Please try again."); });
	}
	function lengthText(miles) { return !miles ? "All the way" : trip.units === "km" ? Math.round(miles * 1.609344) + " km" : Math.round(miles * 10) / 10 + (miles === 1 ? " mile" : " miles"); }
	function drawConnectors() {
		var box = $("#jeConnectors").empty();
		trip.connectors.forEach(function (c, i) {
			var li = $('<li class="gpStop"></li>').appendTo(box), head = $('<div class="gpHead"></div>').append(galaxiePlaces.icon("diamond-turn-right")).appendTo(li), input = $('<input type="text">').appendTo(head), list;
			var gone = function () { trip.connectors.splice(i, 1); changed = true; drawConnectors(); };
			if (c.toLat === null) {
				input.attr({ placeholder: "Where does it lead? For example St. George", "aria-label": "Where the connector leads", autocomplete: "off" }).css("flex", 1);
				galaxiePlaces.search({ id: "je", input: input, say: status, near: function () { return c; }, take: function (place) {
					c.name = place.name; c.toLat = place.lat; c.toLon = place.lon; changed = true; drawConnectors(); findConnector(c);
				} }).wrapper.css({ flex: 1, minWidth: 0 });
				head.append(button("", "trash-can", "Remove this connector", gone));
				return;
			}
			input.addClass("k-textbox").attr({ maxlength: 120, "aria-label": "The name on the connector" }).val(c.name).on("input", function () { c.name = this.value; changed = true; drawSigns(); });
			head.append(button("", "trash-can", "Remove this connector", gone));
			list = $("<select></select>").attr("aria-label", "How long the dotted line is");
			LENGTHS.concat(LENGTHS.indexOf(c.miles) < 0 && c.miles ? [c.miles] : []).sort(function (a, b) { return a - b; }).concat(0).forEach(function (m) { list.append($("<option></option>").val(m).text(lengthText(m))); });
			$('<div class="gpRow"></div>').append(list).appendTo(li);
			list.val(c.miles).kendoDropDownList({ autoWidth: true, change: function () {
				c.miles = +this.value(); changed = true;
				if (roadOf(c)) { show(c); drawSigns(); } else { findConnector(c); }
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
			e = galaxieStops.sign($("<i>").text("To " + c.name).text(), c.line, "jeSign");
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
			if (key === "units") { drawConnectors(); }
		} });
	});
	$("#jeTitle").val(trip.title).on("input", function () { trip.title = this.value; changed = true; });
	$("#jeSubtitle").val(trip.subtitle).on("input", function () { trip.subtitle = this.value; changed = true; });
	$("#jeShowScore").prop("checked", trip.showScore).on("change", function () { trip.showScore = this.checked; changed = true; });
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

	$("#jeSave").on("click", function () {
		var save = $(this);
		if (stops().length < 2) { warn("Add the stops first", "A journey needs a start and at least one more stop."); return; }
		save.prop("disabled", true); status("Saving…");
		post("saveJourney").then(function (r) {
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
	});

	var close = galaxiePlaces.window(root, {
		title: "Journey", lost: "The changes to this journey are lost.",
		changed: function () { return changed; },
		close: function () { changed = false; if (map) { map.remove(); map = null; } }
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
	drawConnectors();
	drawPicks();
	startMap();
	// For tests.
	root.data("journey", { trip: trip, map: function () { return map; } });
})();
