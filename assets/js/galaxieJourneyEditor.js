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
		photoSeconds: 4, distance: "normal", units: /^(US|GB|LR|MM)$/.test((navigator.language || "").split("-")[1] || "US") ? "mi" : "km", showScore: false, end: "circle", endPicture: "", lineColor: "#ff7a1a",
		points: (S.fromRoute || []).map(function (r) { return point(r.lat, r.lon, r.name); })
	};
	var map = null, ready = false, pins = [], asking = 0, waiting = 0, changed = false, filesFor = null, popup = null, phone = false;
	var root = $("#journeyEditor"), windowBox = root.closest(".k-window-content");
	var LISTS = { jeUnits: "units", jeSpeed: "speed", jePace: "pace", jeDistance: "distance", jeMapKind: "map", jeFollow: "follow", jePhotos: "photos", jePhotosPhone: "photosPhone", jePhotoSeconds: "photoSeconds", jeEnd: "end" };

	function point(lat, lon, name, via) { return { lat: +lat, lon: +lon, name: name || "", via: !!via, score: 0, pictures: [] }; }
	function status(text) { $("#jeStatus").text(text || ""); }
	function warn(title, message) { $.when(kendo.ui.ExtAlertDialog.show({ title: title, message: $("<i>").text(message).html(), icon: "k-ext-warning", width: S.alertWidth })); }
	function stops() { return trip.points.filter(function (p) { return !p.via; }); }
	function icon(name) { return $('<i class="fontAwesomeIcon fas"></i>').addClass("fa-" + name); }
	function button(text, iconName, title, onClick) {
		var b = $('<button type="button" class="k-button normalFontWeight jeSmall"></button>').on("click", onClick);
		if (iconName) { b.append(icon(iconName)); }
		if (text) { b.append(document.createTextNode(text)); }
		return title ? b.attr({ title: title, "aria-label": title }) : b;
	}
	function post(method, extra) {
		return $.ajax({ type: "post", url: S.base + "/api/Media.cfc?method=" + method, dataType: "json", data: $.extend({ csrfToken: S.csrfToken, journey: JSON.stringify(trip) }, S.owner, extra) }).then(function (r) {
			// ColdFusion sends the answer as a string of JSON, Lucee as JSON.
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
			return r;
		}, function (xhr) { if (xhr.status === 403) { createLoginWindow(); } return $.Deferred().reject(xhr).promise(); });
	}

	// ---------- the stops ----------

	function draw() {
		var list = $("#jeStops").empty(), number = 0;
		trip.points.forEach(function (p, i) {
			var li = $('<li class="jeStop"></li>').toggleClass("jeVia", p.via), head = $('<div class="jeHead"></div>').appendTo(li);
			head.append($('<span class="jeNumber"></span>').text(p.via ? "" : ++number));
			if (p.via) { head.append($('<span style="flex: 1"></span>').text("The road goes through here")); }
			else {
				head.append($('<input type="text" class="k-textbox" maxlength="120">').attr("aria-label", "Name of stop " + number).val(p.name).on("input", function () { p.name = this.value; changed = true; }));
			}
			head.append(button("", "arrow-up", "Move up", function () { move(i, -1); }).prop("disabled", i === 0));
			head.append(button("", "arrow-down", "Move down", function () { move(i, 1); }).prop("disabled", i === trip.points.length - 1));
			head.append(button("", "trash-can", "Remove", function () { remove(i); }));
			if (!p.via) {
				var row = $('<div class="jeRow"></div>').appendTo(li), score;
				row.append(button("Add pictures", "camera-retro", "", function () { pick(function (src) { p.pictures.push({ src: src, caption: "", credit: "" }); }, true); }));
				if (number > 1) {
					score = $("<select></select>").attr("aria-label", "How scenic is the road to this stop");
					score.append($("<option></option>").val(0).text("Scenic score: none"));
					for (var n = 1; n <= 10; n++) { score.append($("<option></option>").val(n).text("Scenic score: " + n)); }
					score.val(p.score || 0).on("change", function () { p.score = +this.value; changed = true; });
					row.append(score);
				}
				if (p.pictures.length) { li.append(drawPictures(p)); }
			}
			list.append(li);
		});
		list.find("select").each(function () { $(this).kendoDropDownList({ autoWidth: true }); });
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
	function move(i, by) { var p = trip.points.splice(i, 1)[0]; trip.points.splice(i + by, 0, p); route(); }
	function remove(i) {
		var p = trip.points[i], go = function () { trip.points.splice(i, 1); route(); };
		if (p.pictures.length) { galaxieConfirm("Remove this stop?", "Its pictures come off this journey too.", go); } else { go(); }
	}
	// Where a new point belongs, so that the way through all of them grows the least.
	function bestPlace(p) {
		var best = trip.points.length, least = Infinity, i, a, b, more;
		var far = function (x, y) { var c = Math.cos(x.lat * Math.PI / 180); return Math.hypot((x.lon - y.lon) * c, x.lat - y.lat); };
		for (i = 1; i < trip.points.length; i++) {
			a = trip.points[i - 1]; b = trip.points[i]; more = far(a, p) + far(p, b) - far(a, b);
			if (more < least) { least = more; best = i; }
		}
		return best;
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
				if (r && r.success) { drawRoad(r.road); status(trip.units === "km" ? Math.round(r.miles * 1.609344) + " km" : r.miles + " miles"); if (trip.follow === "straight") { status(""); } }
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
		if (!ready) { return; }
		var line = road ? decode(road) : trip.follow === "straight" ? trip.points.map(function (p) { return [p.lon, p.lat]; }) : [];
		map.getSource("road").setData({ type: "Feature", properties: {}, geometry: { type: "LineString", coordinates: line } });
	}
	function drawPins() {
		if (!map) { return; }
		var number = 0;
		pins.forEach(function (pin) { pin.remove(); });
		pins = trip.points.map(function (p) {
			var e = $('<div class="jePin"></div>').toggleClass("via", p.via).text(p.via ? "" : ++number)[0], pin;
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
		map.once("style.load", function () {
			map.addSource("road", { type: "geojson", data: { type: "FeatureCollection", features: [] } });
			map.addLayer({ id: "road", type: "line", source: "road", layout: { "line-cap": "round", "line-join": "round" }, paint: { "line-color": trip.lineColor, "line-width": 5 } });
			ready = true; drawPins(); fit(); if (trip.points.length) { findRoad(); }
		});
		map.on("click", function (e) {
			var at = e.lngLat, ask = $('<div class="jeAsk"></div>');
			if (popup) { popup.remove(); }
			ask.append(button("Add a stop here", "location-dot", "", function () { popup.remove(); add(point(at.lat, at.lng, "")); $("#jeStops input").last().trigger("focus"); }));
			if (trip.points.length > 1) {
				ask.append(button("Add a stop along the way", "location-dot", "", function () { popup.remove(); var p = point(at.lat, at.lng, ""); add(p, bestPlace(p)); }));
				ask.append(button("Make the road go through here", "route", "", function () { popup.remove(); var p = point(at.lat, at.lng, "", true); add(p, bestPlace(p)); }));
			}
			popup = new maplibregl.Popup({ closeButton: false }).setLngLat(at).setDOMContent(ask[0]).addTo(map);
		});
	}

	// ---------- finding a place ----------

	// A town, or a place people go to see. Shops, hotels and the like come after them.
	function isLandmark(f) {
		return f.type === "Geography" || ((f.poi && f.poi.classifications) || []).some(function (c) { return /^(PARK_RECREATION_AREA|IMPORTANT_TOURIST_ATTRACTION|GEOGRAPHIC_FEATURE|SCENIC_PANORAMIC_VIEW|TRAIL_SYSTEM|MUSEUM|BEACH)$/.test(c.code); });
	}
	function placeLabel(f) { var a = (f.address && f.address.freeformAddress) || ""; return f.poi && f.poi.name ? f.poi.name + (a ? ", " + a : "") : a; }
	// The stop's name: without the town and zip code, unless it's a street address.
	function placeName(f) {
		var a = f.address || {}, first = (a.freeformAddress || "").split(",")[0];
		if (f.poi && f.poi.name) { return f.poi.name; }
		if (a.municipality && !a.streetName) { return a.municipality; }
		return /^\d/.test(first) ? a.freeformAddress : first;
	}

	function find() {
		var text = $.trim($("#jeSearch").val()), box = $("#jeFound").empty(), typed = /^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/.exec(text);
		var take = function (lat, lon, name) { box.empty(); $("#jeSearch").val("").trigger("focus"); add(point(lat, lon, name)); fit(); };
		if (!text) { return; }
		// A place's numbers work too, and need no search.
		if (typed && Math.abs(typed[1]) <= 85 && Math.abs(typed[2]) <= 180) { take(typed[1], typed[2], ""); return; }
		if (!S.hasSearch) { status("Looking places up needs the Azure Maps key in Blog Options. You can click the map instead, or type a latitude and longitude, like 37.62, -112.17."); return; }
		status("Looking…");
		// Parks, landmarks and towns first, near the stops there are (2026-12-25: "Delicate Arches National Park" found only a crossing of
		// two roads). Streets and addresses are asked for only when those come to little.
		var last = trip.points[trip.points.length - 1], near = last ? { lat: last.lat.toFixed(4), lon: last.lon.toFixed(4) } : {}, places = [];
		// A street address starts with its number.
		(/^\d/.test(text) ? Promise.resolve({}) : galaxieMaps.find($.extend({ query: text, idxSet: "POI,Geo", typeahead: "false", limit: 20 }, near))).then(function (r) {
			places = (r.results || []).map(function (f, i) { return { f: f, order: (isLandmark(f) ? 0 : 100) + i }; }).sort(function (a, b) { return a.order - b.order; }).map(function (p) { return p.f; });
			return places.length > 2 ? { results: [] } : galaxieMaps.find($.extend({ query: text }, near));
		}).then(function (r) {
			var seen = {};
			places = places.concat(r.results || []).filter(function (f) { var key = placeLabel(f); return key && !seen[key] && (seen[key] = true); });
			status(places.length ? "" : "Nothing found. Try another name, or click the map.");
			places.slice(0, 6).forEach(function (f) {
				box.append($("<li></li>").append(button(placeLabel(f), "plus", "", function () { take(f.position.lat, f.position.lon, placeName(f)); })));
			});
		}, function () { status("The search didn't answer. Please try again, or click the map."); });
	}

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

	function close() { var w = windowBox.data("kendoWindow"); changed = false; if (map) { map.remove(); map = null; } if (w) { w.destroy(); } else { windowBox.remove(); } }
	// An admin page still open from before an update doesn't know this window (blogJsContent.cfm): no title, no size, and it
	// opened at the bottom right (2026-12-25, owner: "the window is not centered when opening"). On a low screen it's made to fit.
	(function () {
		var w = windowBox.data("kendoWindow"), known = windowBox.attr("id") === "journeyWindow", room = Math.floor($(window).height() * 0.92) - 45, phone = $(window).width() < 700;
		if (!w) { return; }
		if (!known) { w.setOptions({ title: "Journey", width: phone ? "98%" : 1180, height: Math.min(860, room) }); }
		else if (!phone && windowBox.height() > room) { w.setOptions({ height: room }); }
		else { return; }
		w.center();
	})();
	// Closing with changes asks first.
	(function () {
		var w = windowBox.data("kendoWindow");
		if (!w) { return; }
		w.bind("close", function (e) {
			if (!changed || !e.userTriggered) { return; }
			e.preventDefault();
			galaxieConfirm("Close without saving?", "The changes to this journey are lost.", close);
		});
	})();

	$(".jeTab").on("click", function () {
		var view = $(this).data("view");
		$(".jeTab").removeClass("k-primary").attr("aria-selected", "false");
		$(this).addClass("k-primary").attr("aria-selected", "true");
		$(".jeView").hide().filter("#jeView-" + view).show();
		if (view === "route" && map) { map.resize(); }
		if (view === "preview") { preview(); } else { $("#jePreview").empty(); }
	});
	$("#jeFind").on("click", find);
	$("#jeSearch").on("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); find(); } });
	draw();
	drawPicks();
	startMap();
	// For tests.
	root.data("journey", { trip: trip, map: function () { return map; } });
})();
