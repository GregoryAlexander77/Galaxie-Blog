/*
	Finding places, and putting them in order, the same way in the Map, Map Routes and Journey windows (2026-12-25, owner: "Make both
	interfaces consistent, please and use Kendo"). admin/adminInterface/placeSearch.cfm draws the search and loads this file; places are
	looked up through assets/js/galaxieMaps.js.

		galaxiePlaces.search({ id: "je", near: function () {...}, take: function (place) {...}, say: function (text) {...} })
			suggests as you type. take gets { name, address, lat, lon, bounds }. keepText leaves the choice in the box.
		galaxiePlaces.stops($("#list"), { points: function () { return [...]; }, changed, moved, remove, more })
			the numbered list, dragged into order by its handle. A point is { name, lat, lon, via }.
		galaxiePlaces.azureMap("myMap", { zoom: 7 }, [styles], function (map, points) {...})
			an Azure map with its zoom and style buttons.
*/
(function () {
	"use strict";
	// The admin loads the windows more than once.
	if (window.galaxiePlaces) { return; }

	var COUNTRIES = "galaxiePlaceCountries";

	// ---------- finding a place ----------

	// A town, or a place people go to see. Shops, hotels and the like come after them.
	function isLandmark(f) {
		return f.type === "Geography" || ((f.poi && f.poi.classifications) || []).some(function (c) { return /^(PARK_RECREATION_AREA|IMPORTANT_TOURIST_ATTRACTION|GEOGRAPHIC_FEATURE|SCENIC_PANORAMIC_VIEW|TRAIL_SYSTEM|MUSEUM|BEACH)$/.test(c.code); });
	}
	// The place's name: without the town and zip code, unless it's a street address.
	function nameOf(f) {
		var a = f.address || {}, first = (a.freeformAddress || "").split(",")[0];
		if (f.poi && f.poi.name) { return f.poi.name; }
		if (a.municipality && !a.streetName) { return a.municipality; }
		return /^\d/.test(first) ? a.freeformAddress : first;
	}
	function toPlace(f) {
		var v = f.viewport, name = nameOf(f);
		return {
			name: name, address: (f.address && f.address.freeformAddress) || name, lat: f.position.lat, lon: f.position.lon,
			// West, south, east, north.
			bounds: v ? [v.topLeftPoint.lon, v.btmRightPoint.lat, v.btmRightPoint.lon, v.topLeftPoint.lat] : null
		};
	}
	function results(values) { return galaxieMaps.find(values).then(function (r) { return r.results || []; }); }

	// Parks, landmarks and towns come first, then streets and addresses, then the rest (2026-12-25: "Delicate Arches National Park" found
	// only a crossing of two roads).
	function lookUp(text, more) {
		var places = $.extend({ idxSet: "POI,Geo", limit: 20 }, more), failed = 0;
		var none = function () { failed++; return []; };
		return Promise.all([
			results($.extend({ query: text }, places)).then(function (found) {
				// As you type, a search is for words that begin that way. A whole name that finds nothing is asked for once more, as it is.
				return found.some(isLandmark) || text.length < 8 || /^\d/.test(text) ? found : results($.extend({ query: text, typeahead: "false" }, places)).then(function (again) { return again.concat(found); }, function () { return found; });
			}).catch(none),
			results($.extend({ query: text }, more)).catch(none)
		]).then(function (both) {
			var landmarks = both[0].filter(isLandmark), seen = {}, order;
			if (failed === 2) { throw new Error("No answer"); }
			// A street address starts with its number.
			order = /^\d/.test(text) ? both[1].concat(both[0]) : landmarks.slice(0, 6).concat(both[1], both[0]);
			return order.filter(function (f) { return f.position; }).map(toPlace).filter(function (p) {
				var key = p.name + "|" + p.address;
				return p.name && !seen[key] && (seen[key] = true);
			}).slice(0, 10);
		});
	}

	// The countries last chosen are kept for the next window.
	function countries(select) {
		var kept = [];
		try { kept = JSON.parse(localStorage.getItem(COUNTRIES)) || []; } catch (e) {}
		return select.kendoMultiSelect({
			filter: "contains", placeholder: "All countries", downArrow: true, value: kept,
			change: function () { try { localStorage.setItem(COUNTRIES, JSON.stringify(this.value())); } catch (e) {} }
		}).data("kendoMultiSelect");
	}

	// Esc with the list open closes the list. Without this it closed the whole window with it.
	function escOnlyCloses(widget) {
		var open = false;
		widget.wrapper[0].addEventListener("keydown", function () { open = widget.popup.visible(); }, true);
		widget.wrapper.on("keydown", function (e) { if (e.key === "Escape" && open) { e.stopPropagation(); } });
	}

	function search(o) {
		var input = $("#" + o.id + "Search"), chosen = countries($("#" + o.id + "Countries")), hasSearch = input.data("search") === 1, say = o.say || $.noop;
		var box = input.kendoAutoComplete({
			minLength: 3, delay: 300, height: 340, dataTextField: "name", highlightFirst: true,
			template: function (p) {
				var line = $("<div></div>").append($('<div class="gpName"></div>').text(p.name));
				if (p.address && p.address !== p.name) { line.append($('<div class="gpAddress"></div>').text(p.address)); }
				return line.html();
			},
			noDataTemplate: "Nothing found. Try another name.",
			dataSource: {
				// Without this the list is asked for only once.
				serverFiltering: true,
				transport: { read: function (options) {
					var text = $.trim(input.val()), typed = /^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/.exec(text), near = o.near && o.near();
					// A place's numbers work too, and need no search.
					if (typed && Math.abs(typed[1]) <= 85 && Math.abs(typed[2]) <= 180) { options.success([{ name: typed[1] + ", " + typed[2], address: "This latitude and longitude", lat: +typed[1], lon: +typed[2], bounds: null, typed: true }]); return; }
					if (!hasSearch) { say("Looking places up needs the Azure Maps key in Blog Options. A latitude and longitude, like 37.62, -112.17, works without it."); options.success([]); return; }
					lookUp(text, $.extend({ countrySet: chosen.value().join(",") }, near ? { lat: (+near.lat).toFixed(4), lon: (+near.lon).toFixed(4) } : {})).then(function (places) { say(""); options.success(places); }, function (error) {
						say("The search didn't answer. Please try again.");
						options.error(error);
					});
				} }
			},
			select: function (e) {
				var p = e.dataItem || this.dataItem(e.item.index());
				if (!p) { return; }
				p = { name: p.name, address: p.address, lat: +p.lat, lon: +p.lon, bounds: p.bounds ? [].slice.call(p.bounds) : null, typed: !!p.typed };
				// Kendo writes the choice in the box after this.
				setTimeout(function () { if (!o.keepText) { box.value(""); } o.take(p); }, 0);
			}
		}).data("kendoAutoComplete");
		escOnlyCloses(box);
		escOnlyCloses(chosen);
		// Enter picks a suggestion. It never sends a form.
		input.on("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); } });
		return box;
	}

	// ---------- the stops ----------

	function icon(name) { return $('<i class="fontAwesomeIcon fas" aria-hidden="true"></i>').addClass("fa-" + name); }
	function button(text, iconName, title, onClick) {
		var b = $('<button type="button" class="k-button normalFontWeight gpSmall"></button>').on("click", onClick);
		if (iconName) { b.append(icon(iconName)); }
		if (text) { b.append(document.createTextNode(text)); }
		return title ? b.attr({ title: title, "aria-label": title }) : b;
	}
	function stops(list, o) {
		// Esc while dragging puts the stop back. Without this it also closed the window.
		function esc(e) {
			var dragged = list.data("kendoSortable").draggable;
			if (e.key !== "Escape") { return; }
			e.stopImmediatePropagation(); e.preventDefault();
			if (dragged && dragged._captureEscape) { dragged._captureEscape({ keyCode: 27 }); }
		}
		function move(from, to) {
			var points = o.points();
			points.splice(to, 0, points.splice(from, 1)[0]);
			o.moved();
		}
		// The arrows are for the keyboard: the stop that moved keeps the focus.
		function arrow(i, by, which) {
			move(i, i + by);
			var buttons = list.children().eq(i + by).find(".gpHead > .k-button");
			(buttons.eq(which).prop("disabled") ? buttons.eq(1 - which) : buttons.eq(which)).trigger("focus");
		}
		function draw() {
			var number = 0, points = o.points();
			list.empty();
			points.forEach(function (p, i) {
				var li = $('<li class="gpStop"></li>').toggleClass("gpVia", !!p.via), head = $('<div class="gpHead"></div>').appendTo(li);
				head.append($('<span class="gpGrip" title="Drag to change the order"></span>').append(icon("grip-vertical")));
				head.append($('<span class="gpNumber"></span>').text(p.via ? "" : ++number));
				if (p.via) { head.append($('<span class="gpWords"></span>').text("The road goes through here")); }
				else { head.append($('<input type="text" class="k-textbox" maxlength="120">').attr("aria-label", "Name of stop " + number).val(p.name).on("input", function () { p.name = this.value; o.changed(p); })); }
				head.append(button("", "arrow-up", "Move up", function () { arrow(i, -1, 0); }).prop("disabled", i === 0));
				head.append(button("", "arrow-down", "Move down", function () { arrow(i, 1, 1); }).prop("disabled", i === points.length - 1));
				head.append(button("", "trash-can", "Remove", function () { o.remove(i); }));
				if (o.more) { o.more(li, p, number); }
				list.append(li);
			});
		}
		if ($.fn.kendoSortable) {
			list.kendoSortable({
				filter: "li.gpStop", handler: ".gpGrip, .gpGrip i", cursor: "grabbing", autoScroll: true,
				// Everything but the handle: Kendo would cancel the mouse press on the whole stop, and its boxes would get no focus.
				ignore: ":not(.gpGrip, .gpGrip i)",
				placeholder: function () { return $('<li class="gpDrop k-button k-primary"></li>'); },
				hint: function (li) {
					return $('<div class="gpDragHint k-content"></div>').append(icon("grip-vertical"), li.find(".gpNumber").clone(), $("<b></b>").text(li.find(".gpHead .k-textbox").val() || li.find(".gpWords").text() || "This stop"));
				},
				start: function () { document.addEventListener("keydown", esc, true); },
				end: function () { setTimeout(function () { document.removeEventListener("keydown", esc, true); }, 0); },
				cancel: function () { setTimeout(function () { document.removeEventListener("keydown", esc, true); }, 0); },
				// Kendo moves the stop in the page after this, then the list is drawn again.
				change: function (e) {
					var from = e.oldIndex, to = e.newIndex;
					// Kendo tells of one drag twice, the second time as a stop from another list (-1).
					if (e.action !== "sort" || from < 0 || to < 0 || from === to) { return; }
					setTimeout(function () { move(from, to); }, 0);
				}
			});
			// Kendo also turns off scrolling by touch on the whole list; only the handle needs that (galaxiePlaces.css).
			list.css("touch-action", "");
		}
		return { draw: draw };
	}

	// ---------- the Azure map ----------

	// Microsoft's script comes from another site, so it can arrive after the window has opened.
	function atlasHere() {
		return new Promise(function (go, stop) {
			var tries = 0;
			(function look() {
				if (window.atlas && window.atlas.Map) { go(); }
				else if (++tries > 150) { stop(new Error("The map's script didn't arrive")); }
				else { setTimeout(look, 100); }
			})();
		});
	}
	function azureMap(id, own, styles, ready) {
		atlasHere().then(function () {
			return galaxieMaps.ready(function () {
				// The window can be closed by now.
				if (!document.getElementById(id)) { return; }
				var map = new atlas.Map(id, galaxieMaps.options(own));
				map.events.add("ready", function () {
					var points = new atlas.source.DataSource();
					map.sources.add(points);
					map.controls.add(new atlas.control.ZoomControl({ zoomDelta: 1, style: "light" }), { position: "top-right" });
					map.controls.add(new atlas.control.StyleControl({ mapStyles: styles, layout: "icons" }), { position: "top-right" });
					ready(map, points);
				});
			});
		}).catch(function (error) { console.log("Error loading Azure Maps: " + error); });
	}

	window.galaxiePlaces = { search: search, stops: stops, button: button, azureMap: azureMap };
})();
