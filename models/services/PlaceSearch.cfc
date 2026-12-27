/*
	Finding places in the Journey window without an Azure Maps key (2026-12-26, owner: "we need to get the info somewhere else ... if the
	admin does not enter in an azure key"). It asks Photon (https://photon.komoot.io), which searches OpenStreetMap's places as you type.

	Photon is free, and Komoot asks for fair use: they may slow down or turn away blogs that ask too much. So the blog's server does the
	asking and remembers what it was told, and the address is in Blog Options for a blog that runs its own Photon or uses another one.
	Volunteers run it, and it is often busy: 2026-12, https://github.com/komoot/photon/issues/1170. After two questions in a row without an
	answer the blog leaves it alone for a while, and the window says that the search didn't work.

	With an Azure key the window goes on asking Azure (MapRequests.cfc), and the Map and Map Routes windows always do.

	OpenStreetMap's places may be kept with the journey. Every map a journey is drawn on names OpenStreetMap.
*/
component displayName="PlaceSearch" output="false" hint="Places found without an Azure Maps key (2026-12-26). Reached as application.blog.placeSearch." {

	variables.usualAddress = "https://photon.komoot.io";
	variables.timeoutSeconds = 7;
	// Questions in a row that got no answer, and when to ask again.
	variables.failed = 0;
	variables.waitUntil = now();
	variables.waitSeconds = 30;
	variables.keepHours = 24;
	variables.kept = {};
	// What OpenStreetMap calls a place, as Journey calls it. The rest is just a stop.
	variables.services = {
		"lodging": "hotel,motel,guest_house,hostel,apartment,chalet,alpine_hut,wilderness_hut,camp_site,caravan_site,camp_pitch",
		"gas": "fuel",
		"food": "restaurant,cafe,fast_food,pub,bar,biergarten,food_court,ice_cream"
	};

	public any function init() output="false" {
		return this;
	}

	public string function getAddress() output="false" hint="Where Photon is, without a slash at the end." {
		var saved = "";
		try {
			saved = application.events.getSetting(0, "placeSearchUrl", "");
		} catch (any cfcatch) {
			// The usual one.
		}
		return cleanAddress(saved);
	}

	public string function cleanAddress(required any value) output="false" hint="An address as Blog Options sent it. Empty, or not an address, is the usual one." {
		var text = isSimpleValue(arguments.value) ? reReplace(trim(arguments.value), "(/api)?/*$", "") : "";
		return len(text) lte 300 and reFind("^https?://[A-Za-z0-9.:\[\]-]+(/[A-Za-z0-9._~/-]*)?$", text) ? text : variables.usualAddress;
	}

	/**
	 * @hint { success, places }: up to 10 places, as galaxiePlaces.js shows them. countries are two-letter codes with commas between them, or
	 * nothing for everywhere. near is a latitude and longitude with a comma: places around it come first.
	 */
	public struct function search(required string query, string countries="", string near="") output="false" {
		var out = { "success": false, "places": [] };
		var text = left(trim(reReplace(arguments.query, "[[:cntrl:]]+", " ", "all")), 200);
		var place = reFind("^-?[0-9]{1,2}(\.[0-9]+)?,-?[0-9]{1,3}(\.[0-9]+)?$", arguments.near) ? arguments.near : "";
		var codes = reFindNoCase("^[a-z]{2}(,[a-z]{2}){0,59}$", arguments.countries) ? uCase(arguments.countries) : "";
		var address = getAddress();
		var language = lCase(listFirst(application.blog.getMainLanguage(), "-_"));
		var answer = {};
		var body = "";
		var code = "";
		var feature = {};
		var found = {};
		var seen = {};
		var key = "";
		if (len(text) lt 2) {
			out.success = true;
			return out;
		}
		if (len(place)) {
			// To about ten miles: near enough to put places in order, and the same question is asked less often.
			place = numberFormat(listFirst(place), "0.0") & "," & numberFormat(listLast(place), "0.0");
		}
		key = "q" & hash(address & "|" & lCase(text) & "|" & codes & "|" & place & "|" & language);
		if (structKeyExists(variables.kept, key) and dateDiff("h", variables.kept[key].at, now()) lt variables.keepHours) {
			return duplicate(variables.kept[key].answer);
		}
		if (dateCompare(now(), variables.waitUntil) lt 0) {
			return out;
		}
		try {
			cfhttp(method="get", url=address & "/api", result="answer", charset="utf-8", timeout=variables.timeoutSeconds, throwOnError="false") {
				cfhttpparam(type="header", name="User-Agent", value="GalaxieBlog");
				// Photon has names in these three. The rest get the names people there use, or English.
				cfhttpparam(type="header", name="Accept-Language", value=language);
				cfhttpparam(type="url", name="lang", value=listFind("de,fr", language) ? language : "en");
				cfhttpparam(type="url", name="q", value=text);
				cfhttpparam(type="url", name="limit", value="20");
				for (code in listToArray(codes)) {
					cfhttpparam(type="url", name="countrycode", value=code);
				}
				if (len(place)) {
					cfhttpparam(type="url", name="lat", value=listFirst(place));
					cfhttpparam(type="url", name="lon", value=listLast(place));
					// A day's drive around the last stop, and still the well-known places first.
					cfhttpparam(type="url", name="zoom", value="7");
					cfhttpparam(type="url", name="location_bias_scale", value="0.6");
				}
			}
		} catch (any cfcatch) {
			answer = { "statusCode": cfcatch.message, "fileContent": "" };
		}
		body = isBinary(answer.fileContent ?: "") ? charsetEncode(answer.fileContent, "utf-8") : toString(answer.fileContent ?: "");
		body = isJSON(body) ? deserializeJSON(body) : {};
		if (not isStruct(body) or not isArray(body.features ?: "")) {
			cflog(file="galaxieMaps", type="warning", text=(request.galaxieLogSite ?: "") & "Place search: " & address & " answered " & left(answer.statusCode ?: "nothing", 200) & ".");
			variables.failed++;
			if (variables.failed gte 2) {
				variables.failed = 0;
				variables.waitUntil = dateAdd("s", variables.waitSeconds, now());
			}
			return out;
		}
		variables.failed = 0;
		for (feature in inOrder(body.features, text)) {
			found = toPlace(feature);
			if (not structIsEmpty(found) and not structKeyExists(seen, found.name & "|" & found.address) and arrayLen(out.places) lt 10) {
				seen[found.name & "|" & found.address] = true;
				arrayAppend(out.places, found);
			}
		}
		out.success = true;
		if (structCount(variables.kept) gte 500) {
			variables.kept = {};
		}
		variables.kept[key] = { "at": now(), "answer": duplicate(out) };
		return out;
	}

	private string function word(required struct from, required string name) output="false" {
		var value = arguments.from[arguments.name] ?: "";
		return isSimpleValue(value) ? trim(value) : "";
	}

	private array function inOrder(required array features, required string text) output="false" hint="Parks, cities and towns first and streets last, otherwise as Photon had them (2026-12-27: Bryce found five hamlets before Bryce Canyon). A street address, which starts with its number, stays as it is." {
		var groups = [[], [], []];
		var feature = {};
		var from = {};
		if (reFind("^[0-9]", arguments.text)) {
			return arguments.features;
		}
		for (feature in arguments.features) {
			from = isStruct(feature) and isStruct(feature.properties ?: "") ? feature.properties : {};
			if (listFind("nature_reserve,national_park,protected_area,city,town", word(from, "osm_value"))) {
				arrayAppend(groups[1], feature);
			} else if (listFind("highway,building", word(from, "osm_key"))) {
				arrayAppend(groups[3], feature);
			} else {
				arrayAppend(groups[2], feature);
			}
		}
		for (feature in groups[2]) {
			arrayAppend(groups[1], feature);
		}
		for (feature in groups[3]) {
			arrayAppend(groups[1], feature);
		}
		return groups[1];
	}

	private struct function toPlace(required any feature) output="false" hint="One of Photon's answers as galaxiePlaces.js wants it. Empty when it has no name or no place." {
		var from = isStruct(arguments.feature) and isStruct(arguments.feature.properties ?: "") ? arguments.feature.properties : {};
		var at = isStruct(arguments.feature) and isStruct(arguments.feature.geometry ?: "") and isArray(arguments.feature.geometry.coordinates ?: "") ? arguments.feature.geometry.coordinates : [];
		var street = trim(word(from, "housenumber") & " " & word(from, "street"));
		var name = word(from, "name");
		var address = [];
		var part = "";
		var value = word(from, "osm_value");
		var key = word(from, "osm_key");
		var out = {};
		if (arrayLen(at) lt 2 or not isNumeric(at[1]) or not isNumeric(at[2]) or abs(at[2]) gt 85) {
			return {};
		}
		if (not len(name)) {
			name = street;
			street = "";
		}
		if (not len(name)) {
			return {};
		}
		for (part in [street, word(from, len(street) ? "city" : "county"), word(from, "state"), word(from, "country")]) {
			if (len(part) and part neq name and not arrayFind(address, part)) {
				arrayAppend(address, part);
			}
		}
		out = { "name": name, "address": arrayToList(address, ", "), "lat": at[2], "lon": at[1], "kind": "stop", "services": [], "bounds": "" };
		for (part in ["lodging", "gas", "food"]) {
			if (listFind("tourism,amenity", key) and listFind(variables.services[part], value)) {
				out.kind = "services";
				out.services = [part];
			}
		}
		if (out.kind eq "stop" and ((key eq "tourism" and not listFind("information,yes", value)) or listFind("historic,natural", key) or listFind("national_park,protected_area,park,nature_reserve,waterfall,dam", value))) {
			out.kind = "poi";
		}
		// Photon gives west, north, east, south.
		if (isArray(from.extent ?: "") and arrayLen(from.extent) eq 4) {
			out.bounds = [from.extent[1], from.extent[4], from.extent[3], from.extent[2]];
		}
		return out;
	}
}
