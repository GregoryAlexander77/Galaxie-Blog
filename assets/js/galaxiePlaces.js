/*
	Finding places, and putting them in order, the same way in the Map, Map Routes and Journey windows (2026-12-25, owner: "Make both
	interfaces consistent, please and use Kendo"). admin/adminInterface/placeSearch.cfm draws the search and loads this file; places are
	looked up through assets/js/galaxieMaps.js.

		galaxiePlaces.settings({ upload: "address", wikipedia: "en", alertWidth: "425px" })   for the place cards, before stops()
		galaxiePlaces.search({ id: "je", near: function () {...}, take: function (place) {...}, say: function (text) {...} })
			suggests as you type. take gets { name, address, lat, lon, bounds }. keepText leaves the choice in the box.
		galaxiePlaces.stops($("#list"), { points: function () { return [...]; }, changed, moved, remove, more })
			the numbered list, dragged into order by its handle. A point is { name, lat, lon, via }.
		galaxiePlaces.azureMap("myMap", { zoom: 7 }, [styles], function (map, points) {...})
			an Azure map with its zoom and style buttons. azurePins, azureAsk and azureFit put the pins on it, show the buttons where it was
			clicked, and show all the places, the way the Journey window's own map does.
		galaxiePlaces.window($("#root"), { title: "Map", changed: function () {...}, lost: "...", close: function () {...} })
			the window's size and place, and the question before it closes with changes. Gives back the function that closes it.
*/
(function () {
	"use strict";
	// The admin loads the windows more than once.
	if (window.galaxiePlaces) { return; }

	var COUNTRIES = "galaxiePlaceCountriesPicked";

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
	// What the search says the place is, to start with (2026-12-26, owner). The list of stops is where it's changed.
	var SERVICES = { HOTEL_MOTEL: "lodging", HOLIDAY_RENTAL: "lodging", CAMPING_GROUND: "lodging", PETROL_STATION: "gas", RESTAURANT: "food", CAFE_PUB: "food" };
	function kindOf(f) {
		var codes = ((f.poi && f.poi.classifications) || []).map(function (c) { return c.code; }), found = codes.map(function (c) { return SERVICES[c]; }).filter(Boolean);
		return found.length ? { kind: "services", services: [found[0]] } : { kind: codes.length && isLandmark(f) ? "poi" : "stop", services: [] };
	}
	function toPlace(f) {
		var v = f.viewport, name = nameOf(f), is = kindOf(f);
		return {
			kind: is.kind, services: is.services,
			name: name, address: (f.address && f.address.freeformAddress) || name, lat: f.position.lat, lon: f.position.lon,
			// West, south, east, north.
			bounds: v ? [v.topLeftPoint.lon, v.btmRightPoint.lat, v.btmRightPoint.lon, v.topLeftPoint.lat] : null
		};
	}
	function results(values) { return galaxieMaps.find(values).then(function (r) { return r.results || []; }); }

	// Without an Azure Maps key: the blog's own search (2026-12-26, owner), models/services/PlaceSearch.cfc. Its places are already as above.
	function lookUpHere(text, more) {
		return Promise.resolve($.ajax({ type: "post", url: set.find, dataType: "json", data: { query: text, countries: more.countrySet, near: more.lat ? more.lat + "," + more.lon : "" } })).then(function (r) {
			if (typeof r === "string") { r = JSON.parse(r); }
			if (!r || !r.success) { throw new Error("No answer"); }
			return r.places.map(function (p) { return $.extend(p, { bounds: p.bounds || null }); });
		}, function (xhr) { if (xhr.status === 403) { createLoginWindow(); } throw new Error("No answer"); });
	}

	// Parks, landmarks and towns come first, then streets and addresses, then the rest (2026-12-25: "Delicate Arches National Park" found
	// only a crossing of two roads).
	function lookUp(text, more) {
		var places = $.extend({ idxSet: "POI,Geo", limit: 20 }, more), failed = 0;
		var none = function () { failed++; return []; };
		// Azure leaves the parks out when the rest of the name isn't typed (2026-12-27): "Bryce" found Bryceville and "Zion" found Zionsville. So
		// it is also asked for a national park that begins with these words. Several of its places can be offices or signs in the towns around
		// the park: the ones on the park's own road are used when there are any.
		var word = text.toLowerCase(), parks = !/^[^\d,]{4,40}$/.test(text) || /\b(park|canyon)\b/i.test(text) ? [] : results($.extend({}, more, { query: text + " national park", idxSet: "POI", limit: 10, typeahead: "false" })).then(function (found) {
			var there = function (f) { var a = ((f.address && f.address.freeformAddress) || "").toLowerCase(); return a.indexOf(word) >= 0 && a.indexOf("park") > a.indexOf(word); };
			found = found.filter(function (f) {
				return f.position && f.poi && f.poi.name.toLowerCase().indexOf(word) === 0 && /national park$/i.test(f.poi.name) && (f.poi.classifications || []).some(function (c) { return c.code === "PARK_RECREATION_AREA"; });
			});
			return (found.some(there) ? found.filter(there) : found).slice(0, 2);
		}).catch(function () { return []; });
		return Promise.all([
			results($.extend({ query: text }, places)).then(function (found) {
				// As you type, a search is for words that begin that way. A whole name that finds nothing is asked for once more, as it is.
				return found.some(isLandmark) || text.length < 8 || /^\d/.test(text) ? found : results($.extend({ query: text, typeahead: "false" }, places)).then(function (again) { return again.concat(found); }, function () { return found; });
			}).catch(none),
			results($.extend({ query: text }, more)).catch(none),
			parks
		]).then(function (both) {
			var landmarks = both[0].filter(isLandmark), seen = {}, order;
			if (failed === 2) { throw new Error("No answer"); }
			// A street address starts with its number.
			order = /^\d/.test(text) ? both[1].concat(both[0]) : both[2].concat(landmarks.slice(0, 6), both[1], both[0]);
			return order.filter(function (f) { return f.position; }).map(toPlace).filter(function (p) {
				var key = p.name + "|" + p.address;
				return p.name && !seen[key] && (seen[key] = true);
			}).slice(0, 10);
		});
	}

	// The countries to search in (2026-12-26, owner). They start with the blog's default. Without one: the last ones picked in this browser,
	// or the country this browser is in (placeSearch.cfm). With a default, another pick is for this window only.
	function countries(select, check, say) {
		var ALL = "all", own = select.attr("data-default") || "", kept = null, list;
		function key(values) { return values.length ? values.slice().sort().join(",") : ALL; }
		function values(text) { return text === ALL ? [] : text.split(",").filter(Boolean); }
		try { kept = localStorage.getItem(COUNTRIES); } catch (e) {}
		function show() { check.prop("checked", !!own && key(list.value()) === own); }
		list = select.kendoMultiSelect({
			// The short name of the two long ones, so it fits in the box. The list and its search have the whole name.
			tagTemplate: function (d) { return kendo.htmlEncode(d.text.replace(/^(United (States|Kingdom)) of .*/, "$1")); },
			filter: "contains", placeholder: "All countries", downArrow: true, value: values(own || kept || select.attr("data-here") || "US"),
			change: function () {
				if (!own) { try { localStorage.setItem(COUNTRIES, key(this.value())); } catch (e) {} }
				show();
			}
		}).data("kendoMultiSelect");
		if (own) { own = key(values(own)); }
		show();
		check.on("change", function () {
			var wanted = this.checked ? key(list.value()) : "";
			$.ajax({ type: "post", url: set.countries, dataType: "json", data: { countries: wanted } }).then(function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				if (!r || !r.success) { say((r && r.message) || "The default wasn't saved. Please try again."); show(); return; }
				own = wanted;
				// Without a default, it goes on with this one.
				if (!own) { try { localStorage.setItem(COUNTRIES, key(list.value())); } catch (e) {} }
				say(own ? "Saved. Maps on this blog now start with this." : "The default is off.");
			}, function (xhr) { if (xhr.status === 403) { createLoginWindow(); } say("The default wasn't saved. Please try again."); show(); });
		});
		return list;
	}

	// Esc with the list open closes the list. Without this it closed the whole window with it.
	function escOnlyCloses(widget) {
		var open = false;
		widget.wrapper[0].addEventListener("keydown", function () { open = widget.popup.visible(); }, true);
		widget.wrapper.on("keydown", function (e) { if (e.key === "Escape" && open) { e.stopPropagation(); } });
	}

	function search(o) {
		// A second box in the same window (input) uses the first one's countries.
		var first = $("#" + o.id + "Search"), input = o.input || first, hasKey = first.data("search") === 1, ownMap = o.id === "je", hasSearch = hasKey || ownMap, chosen = o.input ? $("#" + o.id + "Countries").data("kendoMultiSelect") : countries($("#" + o.id + "Countries"), $("#" + o.id + "Default"), o.say || $.noop), say = o.say || $.noop, failed = false;
		// Why there is nothing (2026-12-26, owner): without a key, or when the search fails, it isn't the name. Kendo writes its own text only once.
		function nothing() {
			// The Journey window needs no key: its map is its own, and the blog finds the places. Azure draws the other two, so without one there
			// is no map to click.
			var also = "<p>You can still " + (hasSearch && !o.input ? "click the map, or " : "") + "type a latitude and longitude, like 37.62, -112.17.</p>";
			if (!hasSearch) {
				return '<div class="gpNothing"><p>The map and the place search need an Azure Maps key.</p>' + also
					+ '<p><a href="javascript:void(0)" onclick="createAdminInterfaceWindow(38, \'azuremapslibrary\', \'azureMapsApiKey\')">Add the key in Blog Options</a></p></div>';
			}
			return failed ? '<div class="gpNothing"><p>The search didn\'t work. Please try again' + (hasKey ? ", or check the Azure Maps key in Blog Options" : " in a minute") + ".</p>" + also + "</div>" : "Nothing found. Try another name.";
		}
		function answer(options, places) { options.success(places); box.noData.children().first().html(nothing()); }
		var box = input.kendoAutoComplete({
			// The free search is run by volunteers: it is asked when the typing stops, not at every letter.
			minLength: 3, delay: hasKey ? 300 : 600, height: 340, dataTextField: "name", highlightFirst: true,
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
					// Emptied: Kendo asks once more, with no words.
					if (!hasSearch || text.length < 3) { answer(options, []); return; }
					(hasKey ? lookUp : lookUpHere)(text, $.extend({ countrySet: chosen.value().join(",") }, near ? { lat: (+near.lat).toFixed(4), lon: (+near.lon).toFixed(4) } : {})).then(function (places) { failed = false; answer(options, places); }, function () {
						failed = true;
						// An empty list, not an error: the list then opens and says it.
						answer(options, []);
					});
				} }
			},
			select: function (e) {
				var p = e.dataItem || this.dataItem(e.item.index());
				if (!p) { return; }
				p = { name: p.name, address: p.address, kind: p.kind || "stop", services: p.services ? [].slice.call(p.services) : [], lat: +p.lat, lon: +p.lon, bounds: p.bounds ? [].slice.call(p.bounds) : null, typed: !!p.typed };
				// Kendo writes the choice in the box after this.
				setTimeout(function () { if (!o.keepText) { box.value(""); } o.take(p); }, 0);
			}
		}).data("kendoAutoComplete");
		escOnlyCloses(box);
		if (!o.input) { escOnlyCloses(chosen); }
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
	var set = { upload: "", find: "", countries: "", wikipedia: "en" };
	function settings(values) { $.extend(set, values); }

	// Sends one picture to the blog, made smaller first (galaxiePictures.js), and gives back its address there.
	function upload(file) {
		var form = new FormData();
		return galaxiePictures.fill(form, file, file.name || "place.jpg", set.upload).then(function () {
			return $.ajax({ url: set.upload, type: "POST", data: form, processData: false, contentType: false, dataType: "json" });
		}).then(function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
			if (!r || !r.location) { throw new Error("The picture could not be uploaded"); }
			return r.location;
		});
	}

	// A card to start from: the beginning of the place's Wikipedia article, and its picture when that one is free to use. Wikipedia is asked
	// from this window only when the button is pressed. The picture is copied to the blog, so readers get nothing from Wikipedia.
	function wiki(host, values) {
		return fetch("https://" + host + "/w/api.php?" + $.param($.extend({ format: "json", formatversion: 2, origin: "*", action: "query" }, values))).then(function (r) {
			if (!r.ok) { throw new Error("Wikipedia answered " + r.status); }
			return r.json();
		});
	}
	function plain(html) { return $.trim(new DOMParser().parseFromString(String(html || ""), "text/html").body.textContent.replace(/\s+/g, " ")); }
	function shorter(text, most) {
		var cut;
		text = $.trim(String(text || "").replace(/\s+/g, " ").replace(/ \(\s*[;,]?\s+[^()]*\)/g, "").replace(/ \(\s*\)/g, ""));
		if (text.length <= most) { return text; }
		// At the end of a sentence (not after the "U.S."), or else of a word. How a name is said, which arrives as "( ray-NEER)", is left out.
		cut = text.slice(0, most).replace(/^(.*[a-z0-9)][.!?])\s.*$/, "$1");
		return /[.!?]$/.test(cut) && cut.length > most * 0.4 ? cut : text.slice(0, most - 1).replace(/\s+\S*$/, "") + "\u2026";
	}
	function suggest(p) {
		var near = "nearcoord:40km," + (+p.lat).toFixed(4) + "," + (+p.lon).toFixed(4) + " ", name = $.trim(p.name.split(",")[0]);
		var ask = function (words) {
			return wiki(set.wikipedia + ".wikipedia.org", { generator: "search", gsrsearch: near + words, gsrlimit: 5, prop: "extracts|pageimages|info", exintro: 1, explaintext: 1, exlimit: 5, piprop: "thumbnail|name", pithumbsize: 1280, pilicense: "free", pilimit: 5, inprop: "url" }).then(function (r) {
				return ((r.query && r.query.pages) || []).filter(function (a) { return a.extract; }).sort(function (a, b) { return a.index - b.index; })[0];
			});
		};
		// The search's names end in a state and a ZIP code, an article's don't. First an article named like the place, then one that mentions it.
		return ask('intitle:"' + name.replace(/"/g, "") + '"').then(function (a) { return a || ask(name); }).then(function (a) {
			var out;
			if (!a) { return null; }
			out = { text: shorter(a.extract, 260), source: a.fullurl || "", picture: "", credit: "", pictureLink: "", from: a.title };
			if (!a.pageimage || !a.thumbnail) { return out; }
			// Who made the picture and its license go with it. Without them the picture is left out.
			return wiki("commons.wikimedia.org", { titles: "File:" + a.pageimage, prop: "imageinfo", iiprop: "extmetadata|url", iiextmetadatafilter: "Artist|LicenseShortName|Copyrighted" }).then(function (r) {
				var page = ((r.query && r.query.pages) || [])[0] || {}, info = (page.imageinfo || [])[0], meta = (info && info.extmetadata) || {}, by = plain(meta.Artist && meta.Artist.value), license = plain(meta.LicenseShortName && meta.LicenseShortName.value);
				if (!info || !license || (!by && !/^(public domain|pd|cc0)/i.test(license))) { return out; }
				return fetch(a.thumbnail.source).then(function (r) { if (!r.ok) { throw new Error("The picture answered " + r.status); } return r.blob(); }).then(function (blob) {
					blob.name = "place-" + (a.title.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "") || "card") + (blob.type === "image/png" ? ".png" : ".jpg");
					return upload(blob);
				}).then(function (address) {
					out.picture = address; out.credit = shorter(by, 80) + (by ? ", " : "") + license; out.pictureLink = info.descriptionurl || "";
					return out;
				});
			}).catch(function (error) { console.log("The place's picture: " + error); return out; });
		});
	}

	// A small window over the map window (2026-12-26, owner: "these two buttons should open a new kendo window. once the user saves ... it
	// should automatically close"). What is in it is a draft until Save: o.save() keeps it, and Cancel, Esc or the X leave everything as it
	// was. o: { title, body, save, changed, more }; more is another button, at the end of the row. Gives back { busy(yes), center(), shut() }: busy while a picture is on its way.
	function sheet(o) {
		var root = $('<div class="gpSheet"></div>'), save = button("Save", "", "", function () { o.save(); shut(); }).addClass("k-primary"), w;
		function shut() {
			var under = $(".gpWindow").closest(".k-window-content").data("kendoWindow");
			w.destroy();
			// The window under it comes to the front now. Kendo did it at the next click, which closed the list that was clicked open.
			if (under) { under.toFront(); }
			if (o.closed) { o.closed(); }
		}
		// Only something to read: one button, and nothing to save.
		root.append(o.body, $('<div class="gpFoot"></div>').append(o.save ? [save, button("Cancel", "", "", function () { w.close(); })] : button("OK", "", "", shut).addClass("k-primary")).append(o.more || null));
		w = root.appendTo(document.body).kendoWindow({
			title: o.title, modal: true, width: Math.min(o.width || 620, $(window).width() - 20), maxHeight: Math.floor($(window).height() * 0.92) - 65, resizable: false, actions: ["Close"], animation: false,
			close: function (e) {
				e.preventDefault();
				if (o.changed && o.changed()) { galaxieConfirm("Close without saving?", "The changes in this window are lost.", shut); } else { shut(); }
			}
		}).data("kendoWindow");
		w.center();
		return { busy: function (yes) { save.prop("disabled", yes); }, center: function () { w.center(); }, shut: shut };
	}

	// What a stop is, under its name in both windows.
	var KINDS = [["stop", "Just a stop"], ["photoStop", "Photo stop"], ["poi", "Point of interest"], ["services", "Services"]], OFFERS = [["lodging", "Lodging"], ["gas", "Gas"], ["food", "Food"]];
	var number = 0;
	function details(li, p, o, again) {
		var row = $('<div class="gpRow"></div>').appendTo(li), list = $("<select></select>").attr("aria-label", "What this stop is").appendTo(row);
		KINDS.forEach(function (k) { list.append($("<option></option>").val(k[0]).text(k[1])); });
		list.val(p.kind || "stop").kendoDropDownList({ autoWidth: true, change: function () {
			p.kind = this.value(); p.services = p.services || [];
			o.changed(p); again(".gpRow .k-dropdown");
			// A photo stop is there for its photo: straight to it.
			if (p.kind === "photoStop") { if (o.pictures) { if (!p.pictures.length) { o.pictures(p); } } else if (!(p.card && p.card.picture)) { cardWindow(p, o, again); } }
		} });
		if (p.kind === "services") {
			OFFERS.forEach(function (s) {
				var id = "gpOffer" + (++number), box = $('<input type="checkbox" class="k-checkbox">').attr("id", id).prop("checked", (p.services || []).indexOf(s[0]) > -1).on("change", function () {
					p.services = (p.services || []).filter(function (x) { return x !== s[0]; }).concat(this.checked ? [s[0]] : []);
					o.changed(p);
				});
				row.append($('<span class="gpOffer"></span>').append(box, $('<label class="k-checkbox-label"></label>').attr("for", id).text(s[1])));
			});
		}
		return row;
	}
	// A button with something behind it is green and has a check mark (2026-12-27, owner: "i have no indication that a card has been placed").
	function filled(b, has) { return has ? b.addClass("gpHas").append(icon("check").addClass("gpCheck")) : b; }
	function cardButton(p, o, again) {
		var has = galaxieStops.hasCard(p);
		return filled(button(has ? "Place card" : "Add a place card", "address-card", "", function () { cardWindow(p, o, again); }).addClass("gpCardButton"), has);
	}
	var FROM = "The words are from Wikipedia. Its name and license are shown under them.";
	// Whether four words in a row of one text are in the other.
	function shares(text, other) {
		var words = text.toLowerCase().match(/[^\s.,;:!?()"]+/g) || [], all = " " + (other.toLowerCase().match(/[^\s.,;:!?()"]+/g) || []).join(" ") + " ", i;
		for (i = 0; i + 4 <= words.length; i++) { if (all.indexOf(" " + words.slice(i, i + 4).join(" ") + " ") > -1) { return true; } }
		return false;
	}
	function cardWindow(p, o, again) {
		var c = $.extend({ text: "", picture: "", credit: "", pictureLink: "", source: "" }, p.card), was = JSON.stringify(c), given = c.text, from = c.text ? c.source : "", box = $('<div class="gpCard"></div>'), over;
		var say = $('<div class="k-form-hint" role="status"></div>'), file = $('<input type="file" accept="image/*" style="display: none;" aria-hidden="true" tabindex="-1">').on("change", function () {
			if (!this.files[0]) { return; }
			say.text("Uploading the picture\u2026"); over.busy(true);
			upload(this.files[0]).then(function (address) { c.picture = address; c.credit = ""; c.pictureLink = ""; say.text(""); draw(); }, function () { say.text("The picture could not be uploaded. Please try again."); }).then(function () { over.busy(false); });
		});
		function draw() {
			box.empty().append(c.picture ? $('<img alt="">').attr("src", c.picture).on("load", function () { over.center(); }) : null);
			box.append($('<textarea class="k-textbox" rows="6" maxlength="600" placeholder="A few words about this place" aria-label="A few words about this place"></textarea>').val(c.text).on("input", function () {
				c.text = this.value;
				// Words of your own aren't Wikipedia's: its name stays only while some of its words do.
				c.source = from && shares(c.text, given) ? from : "";
				say.text(c.source ? FROM : "");
			}));
			if (c.picture) { box.append($('<input type="text" class="k-textbox" maxlength="160" placeholder="Photo by (optional)" aria-label="Photo by">').val(c.credit).on("input", function () { c.credit = this.value; })); }
			box.append($('<div class="gpCardFoot"></div>').append(
				button("Suggest", "wand-magic-sparkles", "Suggest a card from Wikipedia", ask).addClass("gpSuggest"),
				button(c.picture ? "Change picture" : "Add a picture", "camera-retro", "", function () { file.val("").trigger("click"); }),
				c.picture ? button("Remove the picture", "trash-can", "", function () { c.picture = c.credit = c.pictureLink = ""; draw(); }) : null
			));
		}
		function ask() {
			var go = function () {
				var self = box.find(".gpSuggest").prop("disabled", true);
				var words = c.text, picture = c.picture;
				say.text("Looking for " + p.name + "\u2026");
				suggest(p).then(function (found) {
					if (!found) { self.prop("disabled", false); say.text("Nothing found for this name. You can write your own."); return; }
					// What was written or added while Wikipedia was asked is kept.
					if (c.picture === picture && found.picture) { c.picture = found.picture; c.credit = found.credit; c.pictureLink = found.pictureLink; }
					if (c.text === words) { c.text = given = found.text; c.source = from = found.source; }
					draw(); say.text(c.source ? FROM : ""); over.center();
				}).catch(function (error) { console.log("The card: " + error); self.prop("disabled", false); say.text("Wikipedia didn't answer. Please try again, or write your own."); });
			};
			if (!$.trim(p.name)) { say.text("Give the stop a name first."); return; }
			if (c.text || c.picture) { galaxieConfirm("Suggest another card?", "It takes the place of these words, and of the picture if it finds one.", go); } else { go(); }
		}
		draw();
		if (from) { say.text(FROM); }
		over = sheet({
			title: "Place card" + (p.name ? ": " + $("<i>").text(p.name).html() : ""), body: $("<div></div>").append(box, say, file),
			changed: function () { return JSON.stringify(c) !== was; },
			save: function () { p.card = c; o.changed(p); },
			// (2026-12-27, owner: "we can't delete a card".)
			more: galaxieStops.hasCard(p) ? button("Delete the card", "trash-can", "", function () {
				galaxieConfirm("Delete this card?", "Its words and its picture are removed. The place itself stays.", function () { p.card = null; o.changed(p); over.shut(); });
			}).addClass("gpDelete") : null,
			closed: function () { again(".gpCardButton"); }
		});
		// A new card starts with what Wikipedia says; a photo stop's is for its photo.
		if (!c.text && !c.picture && $.trim(p.name) && p.kind !== "photoStop") { ask(); } else { box.find("textarea").trigger("focus"); }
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
				// side: places next to the route, without an order (the Journey window's detours). It is their icon.
				if (o.side) { number++; head.append($('<span class="gpSide"></span>').append(icon(o.side))); }
				else {
					head.append($('<span class="gpGrip" title="Drag to change the order"></span>').append(icon("grip-vertical")));
					head.append($('<span class="gpNumber"></span>').text(p.via ? "" : ++number));
				}
				if (p.via) { head.append($('<span class="gpWords"></span>').text("The road goes through here")); }
				else { head.append($('<input type="text" class="k-textbox" maxlength="120">').attr("aria-label", (o.side ? "Name of detour " : "Name of stop ") + number).val(p.name).on("input", function () { p.name = this.value; o.changed(p); })); }
				if (!o.side) {
					head.append(button("", "arrow-up", "Move up", function () { arrow(i, -1, 0); }).prop("disabled", i === 0));
					head.append(button("", "arrow-down", "Move down", function () { arrow(i, 1, 1); }).prop("disabled", i === points.length - 1));
				}
				head.append(button("", "trash-can", "Remove", function () { o.remove(i); }));
				list.append(li);
				if (p.via) { return; }
				// Drawn again when what it shows changes; the keyboard stays where it was.
				var row = details(li, p, o, again);
				function again(focus) { var box = list.closest(".gpScroll"), top = box.scrollTop(); (o.draw || draw)(); box.scrollTop(top); list.children().eq(points.indexOf(p)).find(focus).filter(":visible").first().trigger("focus"); }
				if (o.more) { o.more(li, p, number, row); }
				row.append(cardButton(p, o, again));
				if (o.pictures) { row.append(filled(button(p.pictures.length ? "Pictures (" + p.pictures.length + ")" : "Add pictures", "camera-retro", "", function () { o.pictures(p); }).addClass("gpPicturesButton"), p.pictures.length > 0)); }
			});
		}
		if ($.fn.kendoSortable && !o.side) {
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

	// Where a new place belongs, so that the way through all of them grows the least.
	function bestPlace(points, p) {
		var best = points.length, least = Infinity, i, a, b, more;
		var far = function (x, y) { var c = Math.cos(x.lat * Math.PI / 180); return Math.hypot((x.lon - y.lon) * c, x.lat - y.lat); };
		for (i = 1; i < points.length; i++) {
			a = points[i - 1]; b = points[i]; more = far(a, p) + far(p, b) - far(a, b);
			if (more < least) { least = more; best = i; }
		}
		return best;
	}

	// ---------- the window ----------

	// Miles where people use them.
	function units() { return /^(US|GB|LR|MM)$/.test((navigator.language || "").split("-")[1] || "US") ? "mi" : "km"; }

	// All three windows have the same size and place: most of the screen, with the room for the map (2026-12-26, owner). It's set here too, because an admin page still open from before an update opens them its
	// own way: without a title and at the bottom right (2026-12-25, owner: "the window is not centered when opening").
	function openWindow(root, o) {
		var box = root.closest(".k-window-content"), w = box.data("kendoWindow"), room = Math.floor($(window).height() * 0.92) - 45, phone = $(window).width() < 700;
		function shut() { try { o.close(); } catch (e) { console.log("Closing the map: " + e); } if (box.data("kendoWindow")) { box.data("kendoWindow").destroy(); } else { box.remove(); } }
		if (!w) { return shut; }
		w.setOptions({ title: o.title, width: phone ? "98%" : Math.min(2300, Math.floor($(window).width() * 0.96)), height: room });
		w.center();
		// Closing with changes asks first.
		w.unbind("close");
		w.bind("close", function (e) {
			if (o.changed() && e.userTriggered) { e.preventDefault(); galaxieConfirm("Close without saving?", o.lost, shut); return; }
			setTimeout(shut, 0);
		});
		return shut;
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

	function pinElement(text, via) { return $('<div class="gpPin"></div>').toggleClass("via", !!via).text(text)[0]; }
	// Letting go of a pin also counts as a click on the map under it.
	var dragged = false;
	function azurePins(map, places, moved, numbered) {
		map.markers.clear();
		places.forEach(function (p, i) {
			var element = pinElement(numbered ? i + 1 : ""), pin;
			element.addEventListener("click", function (e) { e.stopPropagation(); });
			pin = new atlas.HtmlMarker({ htmlContent: element, position: [Number(p.lon), Number(p.lat)], anchor: "center", draggable: true });
			map.events.add("dragstart", pin, function () { dragged = true; });
			map.events.add("dragend", pin, function () {
				setTimeout(function () { dragged = false; }, 300);
				var at = pin.getOptions().position;
				p.lat = +(+at[1]).toFixed(6); p.lon = +(+at[0]).toFixed(6); p.bounds = null;
				moved(p);
			});
			map.markers.add(pin);
		});
	}
	// choices is [[text, function (lat, lon) {...}], ...], asked for at every click.
	function azureAsk(map, choices) {
		var popup = new atlas.Popup({ closeButton: false, pixelOffset: [0, -4] });
		map.events.add("click", function (e) {
			var ask = $('<div class="gpAsk"></div>');
			if (!e.position || dragged) { return; }
			choices().forEach(function (c) { ask.append(button(c[0], "location-dot", "", function () { popup.close(); c[1](+e.position[1].toFixed(6), +e.position[0].toFixed(6)); })); });
			popup.setOptions({ content: ask[0], position: e.position });
			popup.open(map);
		});
	}
	// A popup or pin already taken off makes the map complain, and stay.
	function azureClose(map) { ["popups", "markers"].forEach(function (k) { try { map[k].clear(); } catch (e) {} }); map.dispose(); }
	function azureFit(map, places) {
		var only = places[0];
		if (!only) { return; }
		if (places.length === 1) { map.setCamera(only.bounds ? { bounds: only.bounds, padding: 0 } : { center: [Number(only.lon), Number(only.lat)], zoom: only.zoom || 10 }); return; }
		map.setCamera({ bounds: atlas.data.BoundingBox.fromPositions(places.map(function (p) { return [Number(p.lon), Number(p.lat)]; })), padding: 50, maxZoom: 11, type: "ease", duration: 600 });
	}

	window.galaxiePlaces = { settings: settings, upload: upload, icon: icon, search: search, stops: stops, button: button, cardButton: cardButton, filled: filled, bestPlace: bestPlace, units: units, window: openWindow, sheet: sheet, pinElement: pinElement, azureMap: azureMap, azurePins: azurePins, azureAsk: azureAsk, azureFit: azureFit, azureClose: azureClose };
})();
