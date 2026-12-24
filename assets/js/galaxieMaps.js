/*
	Galaxie's Azure maps (2026-12-24). The blog asks Azure Maps for the map, so its key is never in the page: every request the map
	makes goes to api/maps.cfm on the blog, with a pass this script gets first. See models/services/MapRequests.cfc.

		galaxieMaps.ready(function () { ... });     runs once the pass is here
		new atlas.Map("myMap", galaxieMaps.options({ center: [...], zoom: 7 }));
		galaxieMaps.route({ mapId: 12 })            a saved map's driving directions
		galaxieMaps.route({ query: "lat,lon:lat,lon", travelMode: "car" })      in the map windows only
		galaxieMaps.find({ query: "zion", countrySet: "US" })                   in the map windows only
*/
(function () {
	"use strict";
	// The admin loads the map windows more than once.
	if (window.galaxieMaps) {
		return;
	}

	var blogUrl = new URL(window.galaxieMapsUrl, window.location.href).href;
	var azure = "https://atlas.microsoft.com";
	var pass = "";
	var passEnds = 0;
	var asking = null;

	function askForPass() {
		if (!asking) {
			asking = fetch(blogUrl + "?do=pass", { credentials: "same-origin" }).then(function (answer) {
				if (!answer.ok) {
					throw new Error("The blog's maps answered " + answer.status);
				}
				return answer.json();
			}).then(function (got) {
				pass = got.pass;
				passEnds = Date.now() + got.seconds * 1000;
				asking = null;
			}, function (error) {
				asking = null;
				throw error;
			});
		}
		return asking;
	}

	// Asks for the next pass an hour before this one ends, so a page left open keeps its map.
	function currentPass() {
		if (Date.now() > passEnds - 3600000) {
			askForPass().catch(function (error) { console.log("Maps: " + error); });
		}
		return pass;
	}

	function ready(run) {
		return (pass && Date.now() < passEnds - 3600000 ? Promise.resolve() : askForPass()).then(run).catch(function (error) {
			console.log("Error loading Azure Maps: " + error);
		});
	}

	// https://atlas.microsoft.com/map/tile?a=b becomes /blog/api/maps.cfm?p=/map/tile&a=b. The SDK's own files (its languages and
	// scripts) need no key and stay with Microsoft.
	function transformRequest(url) {
		var from, path;
		if (url.indexOf(azure + "/") !== 0) {
			return { url: url };
		}
		from = new URL(url);
		// The SDK can write its style pictures' addresses with two slashes in front.
		path = decodeURIComponent(from.pathname).replace(/^\/+/, "/");
		if (!/^\/(map|styling)\//.test(path)) {
			return { url: url };
		}
		return {
			url: blogUrl + "?p=" + encodeURIComponent(path) + (from.search ? "&" + from.search.slice(1) : ""),
			headers: { "X-Galaxie-Map-Pass": currentPass() }
		};
	}

	// Some countries need borders drawn their own way. Azure's "Auto" goes by the address that asks, which is now the blog's server
	// and not the reader, so the reader's own time zone decides.
	function view() {
		var zones = {
			"Asia/Dubai": "AE", "America/Buenos_Aires": "AR", "Asia/Bahrain": "BH", "Asia/Kolkata": "IN", "Asia/Calcutta": "IN",
			"Asia/Baghdad": "IQ", "Asia/Amman": "JO", "Asia/Kuwait": "KW", "Asia/Beirut": "LB", "Africa/Casablanca": "MA", "Africa/El_Aaiun": "MA",
			"Asia/Muscat": "OM", "Asia/Karachi": "PK", "Asia/Gaza": "PS", "Asia/Hebron": "PS", "Asia/Qatar": "QA", "Asia/Riyadh": "SA",
			"Asia/Damascus": "SY", "Asia/Aden": "YE"
		};
		var zone = "";
		try {
			zone = Intl.DateTimeFormat().resolvedOptions().timeZone || "";
		} catch (error) {}
		return zones[zone] || (zone.indexOf("America/Argentina/") === 0 ? "AR" : "Unified");
	}

	function options(own) {
		return Object.assign({
			view: view(),
			// The SDK wants a key. This one opens nothing: the blog puts the real one in.
			authOptions: { authType: "subscriptionKey", subscriptionKey: "kept-by-the-blog" },
			transformRequest: transformRequest,
			// It would look places up straight from Azure, with the key above. Screen readers get the names on the map itself.
			enableAccessibilityLocationFallback: false
		}, own || {});
	}

	function ask(path, values) {
		var url = blogUrl + "?p=" + encodeURIComponent(path);
		Object.keys(values).forEach(function (name) {
			if (values[name] !== undefined && values[name] !== null && values[name] !== "") {
				url += "&" + name + "=" + encodeURIComponent(values[name]);
			}
		});
		return (pass ? Promise.resolve() : askForPass()).then(function () {
			return fetch(url, { credentials: "same-origin", headers: { "X-Galaxie-Map-Pass": currentPass() } });
		}).then(function (answer) {
			if (!answer.ok) {
				throw new Error("The blog's maps answered " + answer.status);
			}
			return answer.json();
		});
	}

	window.galaxieMaps = {
		ready: ready,
		options: options,
		route: function (values) { return ask("/route/directions/json", values); },
		find: function (values) { return ask("/search/fuzzy/json", values); }
	};
})();
