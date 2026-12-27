/*
	Journeys (2026-12-25, owner: "I want this on the hero where i can choose the route and the different options and upload pictures
	myself"): a road trip that plays in a post's hero. The map drives the road from stop to stop, and the stops' pictures come up along
	the way.

	How it is kept, so that a blog can go back to a Galaxie without Journeys and forward again:
		- The hero is an ordinary route map: a Map with its MapRoute rows, saved by Media.cfc saveMapRoute, the same as Create Map Routes
		  makes. A Galaxie without Journeys shows it as a plain route map.
		- The Journey table holds the rest (the pictures, the options and the road's own line) as JSON, next to the map and never in it.
		- preview/maps.cfm, the page every map hero already shows, draws the journey (preview/journey.cfm) when the map has one.
		- When the map's stops are no longer the journey's (someone saved a plain route over it), the plain route is what shows.

	Journey: the JSON in pieces of up to 30,000 characters, one row each, because Adobe ColdFusion cuts a long text at 64,000 characters
	unless the datasource has CLOB retrieval turned on, and a long road is longer than that.

	The road between the stops comes from the OSRM project's server (router.project-osrm.org, OpenStreetMap's roads) once, when the
	journey is saved, and is kept with it. Readers never ask for it. Azure's own directions may not be kept or drawn on another map.
*/
component displayName="Journeys" output="false" hint="Road trips that play in a post's hero (2026-12-25). Reached as application.blog.journeys." {

	include "galaxieServiceShared.cfm";

	variables.tableReady = false;
	variables.pieceLength = 30000;
	variables.maxPoints = 60;
	variables.maxPictures = 12;
	variables.routeUrl = "https://router.project-osrm.org/route/v1/driving/";
	// mapId -> { card, share }, the addresses of its pictures ("" for none), so the post cards don't read a whole journey each time.
	variables.covers = {};
	// The last roads looked up, so saving right after a preview doesn't ask again.
	variables.roads = {};

	// ********************************************************************************************
	//	Reading
	// ********************************************************************************************

	public struct function getJourney(required any mapId) output="false" hint="The journey kept with this map, or an empty struct: none, or the map's stops were changed since by something else." {
		var journey = {};
		try {
			journey = readJourney(arguments.mapId);
			return structIsEmpty(journey) or not sameStops(arguments.mapId, journey) ? {} : journey;
		} catch (any cfcatch) {
			// The reader still gets the plain route map.
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Journeys: the journey of map #val(arguments.mapId)# could not be read: " & cfcatch.message & " " & (cfcatch.detail ?: ""));
			return {};
		}
	}

	public boolean function isJourney(required any mapId) output="false" hint="Whether a journey plays for this map." {
		return not structIsEmpty(getJourney(arguments.mapId));
	}

	public string function getCover(required any mapId, string use="card" hint="card or share") output="false" hint="The address of the picture a post card or a shared link shows for this map (coverOf). Empty when the map has no journey, or no picture." {
		var key = "map" & val(arguments.mapId);
		var journey = {};
		if (not structKeyExists(variables.covers, key)) {
			journey = getJourney(arguments.mapId);
			variables.covers[key] = structIsEmpty(journey) ? { "card": "", "share": "" } : { "card": coverOf(journey), "share": coverOf(journey, "share") };
		}
		return variables.covers[key][arguments.use];
	}

	public void function forgetCover(required any mapId) output="false" hint="After the map is saved: the card's picture is worked out again." {
		structDelete(variables.covers, "map" & val(arguments.mapId));
	}

	public string function coverOf(required struct journey, string use="card" hint="card or share") output="false" hint="The picture for the post cards or for shared links: the cover chosen, or the picture of the map made when the journey was saved (2026-12-26, owner). One saved before that has its first picture." {
		if (len(arguments.journey.cover ?: "")) {
			return arguments.journey.cover;
		}
		if (len(arguments.journey.mapPicture[arguments.use] ?: "")) {
			return arguments.journey.mapPicture[arguments.use];
		}
		return stillOf(arguments.journey);
	}

	public string function stillOf(required struct journey) output="false" hint="What the hero shows until the reader presses Play: the cover chosen, or the first picture of the first stop that has one. Never the map's picture: it has buttons on it that can't be pressed." {
		var point = {};
		if (len(arguments.journey.cover ?: "")) {
			return arguments.journey.cover;
		}
		for (point in arguments.journey.points) {
			if (arrayLen(point.pictures)) {
				return point.pictures[1].src;
			}
		}
		return "";
	}

	private struct function writePictures(required numeric mapId, required struct pictures, required struct kept) output="false" hint="Writes the pictures of the map the browser made, always under the same names, and gives their addresses: { card, share }. One that didn't come, or isn't a JPEG, leaves the one the journey had (kept)." {
		var out = duplicate(arguments.kept);
		var use = "";
		var data = "";
		var name = "";
		for (use in ["card", "share"]) {
			data = arguments.pictures[use] ?: "";
			// About 4 MB. A JPEG in base64 always starts with /9j/.
			if (len(data) gt 6000000 or left(data, 27) neq "data:image/jpeg;base64,/9j/") {
				continue;
			}
			name = "journey-" & arguments.mapId & (use eq "share" ? "-share" : "") & ".jpg";
			try {
				data = binaryDecode(listLast(data, ","), "base64");
				cffile(action="write", file=expandPath(application.baseUrl & "/enclosures/post") & "/" & name, output=data, mode="644");
				// A new address each time, so that browsers don't show the one they have.
				out[use] = application.baseUrl & "/enclosures/post/" & name & "?v=" & dateTimeFormat(now(), "yyyymmddHHnnss");
			} catch (any cfcatch) {
				cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Journey picture: " & cfcatch.message & " " & (cfcatch.detail ?: ""));
			}
		}
		return out;
	}

	public array function getStops(required any mapId) output="false" hint="What each stop of a route map is, with its place card (2026-12-26), in the order of its routes: { kind, services, card }. Empty when nothing was said about them, or the map's stops were changed since by something else." {
		var kept = {};
		try {
			kept = readKept(arguments.mapId);
			// Said in Map Routes, or else in the Journey window.
			if (isArray(kept.stops ?: "") and sameStops(arguments.mapId, { "points": kept.stops })) {
				return detailsOf(kept.stops);
			}
			if (isArray(kept.points ?: "") and sameStops(arguments.mapId, kept)) {
				return detailsOf(kept.points);
			}
		} catch (any cfcatch) {
			// The map still shows, with plain pins.
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Journeys: the stops of map #val(arguments.mapId)# could not be read: " & cfcatch.message & " " & (cfcatch.detail ?: ""));
		}
		return [];
	}

	private array function detailsOf(required array points) output="false" {
		var out = [];
		var point = {};
		for (point in arguments.points) {
			if (not trueOrFalse(point.via ?: false)) {
				arrayAppend(out, cleanDetails(point));
			}
		}
		return out;
	}

	public void function saveStops(required any mapId, required string stops hint="From the Map Routes window: JSON, [{ lat, lon, kind, services, card }], one for each stop.") output="false" hint="Keeps what the stops of a route map are, next to the map. A Galaxie from before 2026-12-26 doesn't read it: it looks for points, and these are called stops." {
		var given = isJSON(arguments.stops) ? deserializeJSON(arguments.stops) : [];
		var kept = {};
		var list = [];
		var stop = {};
		var said = false;
		var details = {};
		var i = 0;
		if (val(arguments.mapId) lte 0 or not isArray(given)) {
			return;
		}
		for (stop in given) {
			if (not isStruct(stop) or not isNumeric(stop.lat ?: "") or not isNumeric(stop.lon ?: "") or arrayLen(list) gte variables.maxPoints) {
				continue;
			}
			details = cleanDetails(stop);
			said = said or details.kind neq "stop" or not structIsEmpty(details.card);
			structAppend(details, { "lat": round(stop.lat * 1000000) / 1000000, "lon": round(stop.lon * 1000000) / 1000000, "via": false }, true);
			arrayAppend(list, details);
		}
		ensureTable();
		kept = readKept(arguments.mapId);
		if (not said and structIsEmpty(kept)) {
			return;
		}
		// A journey is never lost to a plain route: it stays, and plays again when its stops are the map's. While they are, it gets the same details.
		if (isArray(kept.points ?: "") and sameStops(arguments.mapId, kept)) {
			i = 0;
			for (stop in kept.points) {
				if (not trueOrFalse(stop.via ?: false) and ++i lte arrayLen(list)) {
					structAppend(stop, { "kind": list[i].kind, "services": list[i].services, "card": list[i].card }, true);
				}
			}
		}
		kept["stops"] = list;
		writeJourney(val(arguments.mapId), serializeJSON(kept));
		forgetCover(arguments.mapId);
	}

	private struct function cleanDetails(required struct given) output="false" hint="What a stop is and its place card, each value checked: { kind, services, card }. card is an empty struct when it has no words and no picture." {
		var out = { "kind": oneOf(arguments.given.kind ?: "", "stop,photoStop,poi,services"), "services": [], "card": {} };
		var card = isStruct(arguments.given.card ?: "") ? arguments.given.card : {};
		var service = "";
		if (out.kind eq "services") {
			for (service in ["lodging", "gas", "food"]) {
				if (isArray(arguments.given.services ?: "") and arrayFind(arguments.given.services, service)) {
					arrayAppend(out.services, service);
				}
			}
		}
		if (len(plainText(card.text ?: "", 600)) or len(pictureUrl(card.picture ?: ""))) {
			out.card = {
				"text": plainText(card.text ?: "", 600),
				"picture": pictureUrl(card.picture ?: ""),
				"credit": plainText(card.credit ?: "", 160),
				"pictureLink": secureLink(card.pictureLink ?: ""),
				"source": secureLink(card.source ?: "")
			};
		}
		return out;
	}

	private struct function readJourney(required any mapId) output="false" {
		var journey = readKept(arguments.mapId);
		return isArray(journey.points ?: "") ? journey : {};
	}

	private struct function readKept(required any mapId) output="false" hint="Everything kept next to a map: a journey (points), what a route map's stops are (stops), or both." {
		var rows = "";
		var row = {};
		var text = createObject("java", "java.lang.StringBuilder").init();
		var journey = {};
		if (val(arguments.mapId) lte 0) {
			return {};
		}
		ensureTable();
		rows = queryExecute("SELECT PartNumber, JourneyData FROM Journey WHERE MapRef = :mapId ORDER BY PartNumber",
			{ mapId: { value: val(arguments.mapId), cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
		for (row in rows) {
			text.append(toString(row.JourneyData));
		}
		if (not text.length() or not isJSON(text.toString())) {
			return {};
		}
		journey = deserializeJSON(text.toString());
		return isStruct(journey) ? journey : {};
	}

	private boolean function sameStops(required any mapId, required struct journey) output="false" hint="Whether the map still has the journey's own stops, in order." {
		var routes = variables.blog.media.getMapRoutesByMapId(val(arguments.mapId));
		var stops = [];
		var point = {};
		var i = 0;
		for (point in arguments.journey.points) {
			if (not point.via) {
				arrayAppend(stops, point);
			}
		}
		if (arrayLen(stops) neq arrayLen(routes)) {
			return false;
		}
		arraySort(routes, function (a, b) { return sgn(a["MapRouteId"] - b["MapRouteId"]); });
		for (i = 1; i lte arrayLen(stops); i++) {
			if (abs(val(routes[i]["Latitude"]) - stops[i].lat) gt 0.0001 or abs(val(routes[i]["Longitude"]) - stops[i].lon) gt 0.0001) {
				return false;
			}
		}
		return true;
	}

	// ********************************************************************************************
	//	Saving
	// ********************************************************************************************

	public struct function save(required struct owner hint="From Heroes.cfc ownerFromRequest.", required struct journey hint="From cleanJourney.", struct pictures={} hint="The pictures of the map from the Journey window: { card, share }, JPEGs as data addresses.") output="false" hint="Makes the journey the owner's hero. Returns { success, message, mapId, miles }." {
		var out = { "success": false, "message": "", "mapId": 0, "miles": 0 };
		var entity = variables.blog.heroes.loadEntity(arguments.owner);
		var trip = arguments.journey;
		var oldMap = entity.getEnclosureMap();
		var oldMapId = "";
		var road = {};
		var list = [];
		var point = {};
		var before = {};
		// Before anything is saved: a table can't be made inside a transaction on every database.
		ensureTable();
		// Saved over a map that already has routes, as Create Map Routes does; any other hero gets a new map.
		if (not isNull(oldMap) and isObject(oldMap) and isBoolean(oldMap.getHasMapRoutes() ?: "") and oldMap.getHasMapRoutes()) {
			oldMapId = oldMap.getMapId();
		}
		before = len(oldMapId) ? readJourney(oldMapId) : {};
		road = findRoad(trip.points, trip.follow, before);
		if (not road.success) {
			out.message = road.message;
			return out;
		}
		structAppend(trip, { "road": road.road, "legs": road.legs, "miles": road.miles }, true);
		// The plain route: only the stops. Its own separators can't be in a name.
		for (point in trip.points) {
			if (not point.via) {
				arrayAppend(list, trim(left(reReplace(point.name, "[:_]+", " ", "all"), 200)) & "_" & plainNumber(point.lat) & "_" & plainNumber(point.lon));
			}
		}
		out.mapId = variables.blog.media.saveMapRoute(
			mapId = oldMapId,
			postId = arguments.owner.type eq "post" ? arguments.owner.id : "",
			pageCollectionId = arguments.owner.type eq "pageCollection" ? arguments.owner.id : "",
			provider = "Azure Maps",
			isEnclosure = true,
			locationGeoCoordinates = arrayToList(list, ":"),
			mapType = "road_shaded_relief"
		);
		trip["mapPicture"] = writePictures(out.mapId, arguments.pictures, isStruct(before.mapPicture ?: "") ? before.mapPicture : {});
		writeJourney(out.mapId, serializeJSON(trip));
		forgetCover(out.mapId);
		shareCover(arguments.owner, coverOf(trip, "share"), structIsEmpty(before) ? "" : coverOf(before, "share"));
		variables.blog.heroes.flush(arguments.owner);
		out.success = true;
		out.miles = trip.miles;
		return out;
	}

	private void function shareCover(required struct owner, required string cover, string before="" hint="The one the journey had until now.") output="false" hint="Search engines and a shared link can't show a drive, so a post without a cover image of its own gets the journey's, and follows it when that changes (2026-12-26). One chosen by hand is never changed." {
		var entity = "";
		if (arguments.owner.type neq "post" or not len(arguments.cover)) {
			return;
		}
		transaction {
			entity = variables.blog.heroes.loadEntity(arguments.owner);
			if (not len(trim(entity.getHeroCoverImageUrl() ?: "")) or (len(arguments.before) and compare(trim(entity.getHeroCoverImageUrl()), arguments.before) eq 0)) {
				entity.setHeroCoverImageUrl(arguments.cover);
				EntitySave(entity);
			}
		}
	}

	private void function writeJourney(required numeric mapId, required string json) output="false" {
		var start = 1;
		var piece = "";
		var number = 0;
		transaction {
			queryExecute("DELETE FROM Journey WHERE MapRef = :mapId", { mapId: { value: arguments.mapId, cfsqltype: "cf_sql_integer" } }, { datasource: application.dsn });
			while (start lte len(arguments.json)) {
				piece = mid(arguments.json, start, variables.pieceLength);
				// An emoji is two characters here: never cut one in half.
				if (len(piece) eq variables.pieceLength and asc(right(piece, 1)) gte 55296 and asc(right(piece, 1)) lte 56319) {
					piece = left(piece, len(piece) - 1);
				}
				number++;
				queryExecute("INSERT INTO Journey (MapRef, PartNumber, JourneyData, SavedAt) VALUES (:mapId, :number, :data, :savedAt)", {
					mapId: { value: arguments.mapId, cfsqltype: "cf_sql_integer" },
					number: { value: number, cfsqltype: "cf_sql_integer" },
					data: { value: piece, cfsqltype: "cf_sql_longvarchar" },
					savedAt: { value: now(), cfsqltype: "cf_sql_timestamp" }
				}, { datasource: application.dsn });
				start += len(piece);
			}
		}
	}

	public struct function cleanJourney(required any posted hint="What the Journey window sent, as a struct.") output="false" hint="{ message, journey }: only what a journey has, each value checked. message says what is missing." {
		var from = isStruct(arguments.posted) ? arguments.posted : {};
		var out = { "message": "", "journey": {} };
		var points = [];
		var point = {};
		var given = {};
		var stops = 0;

		for (given in (isArray(from.points ?: "") ? from.points : [])) {
			if (not isStruct(given) or not isNumeric(given.lat ?: "") or not isNumeric(given.lon ?: "") or abs(given.lat) gt 85 or abs(given.lon) gt 180) {
				continue;
			}
			point = cleanPlace(given);
			if (not point.via) {
				stops++;
				if (not len(point.name)) {
					point["name"] = "Stop " & stops;
				}
			}
			arrayAppend(points, point);
		}
		// A road starts and ends at a stop.
		while (arrayLen(points) and points[1].via) {
			arrayDeleteAt(points, 1);
		}
		while (arrayLen(points) and points[arrayLen(points)].via) {
			arrayDeleteAt(points, arrayLen(points));
		}
		if (stops lt 2) {
			out.message = "A journey needs a start and at least one more stop.";
		} else if (arrayLen(points) gt variables.maxPoints) {
			out.message = "A journey can have up to #variables.maxPoints# stops and points on the road.";
		}
		out.journey = {
			"version": 1,
			"title": plainText(from.title ?: "", 120),
			"subtitle": plainText(from.subtitle ?: "", 200),
			"cover": pictureUrl(from.cover ?: ""),
			"follow": oneOf(from.follow ?: "", "road,straight"),
			"map": oneOf(from.map ?: "", "satellite,map"),
			"credits": oneOf(from.credits ?: "", "tucked,shown"),
			"speed": oneOf(from.speed ?: "", "normal,slow,fast"),
			"pace": oneOf(from.pace ?: "", "steady,interest"),
			"photos": oneOf(from.photos ?: "", "card,fill"),
			"photosPhone": oneOf(from.photosPhone ?: "", "fill,card"),
			"photoSeconds": wholeNumber(from.photoSeconds ?: 4, 2, 12, 4),
			"distance": oneOf(from.distance ?: "", "closer,normal,wider", "normal"),
			"units": oneOf(from.units ?: "", "mi,km"),
			// The road details (2026-12-26, owner): what readers see about the road, each turned on by itself.
			"showScore": trueOrFalse(from.showScore ?: false),
			"showElevation": trueOrFalse(from.showElevation ?: false),
			"showTraffic": trueOrFalse(from.showTraffic ?: false),
			"showWeather": trueOrFalse(from.showWeather ?: false),
			// The height of the road in meters: at even steps from start to end, the highest, and how much it climbs. heightsOf is the road they
			// were looked up for (galaxieElevation.js), so the window knows when they are out of date.
			"heights": cleanHeights(from.heights ?: ""),
			"heightsOf": plainText(from.heightsOf ?: "", 80),
			"highest": wholeNumber(from.highest ?: 0, -500, 9000, 0),
			"climb": wholeNumber(from.climb ?: 0, 0, 500000, 0),
			"end": oneOf(from.end ?: "", "circle,flag,star,camera,heart,picture"),
			"endPicture": pictureUrl(from.endPicture ?: ""),
			"lineColor": reFind("^##[0-9a-fA-F]{6}$", from.lineColor ?: "") ? lCase(from.lineColor) : "##ff7a1a",
			"points": points,
			"connectors": cleanConnectors(from.connectors ?: ""),
			"detours": cleanDetours(from.detours ?: ""),
			"alternates": cleanAlternates(from.alternates ?: "")
		};
		return out;
	}

	// ********************************************************************************************
	//	The road
	// ********************************************************************************************

	public struct function findRoad(required array points, required string follow, struct kept = {}) output="false" hint="{ success, message, road, legs, miles, minutes }: the line of the road through the points (Google's encoded polyline format, five decimals), and each leg's length in meters. kept is the journey saved before: the same points keep their road." {
		var out = { "success": false, "message": "", "road": "", "legs": [], "miles": 0, "minutes": 0 };
		var places = [];
		var point = {};
		var key = "";
		var answer = {};
		var body = {};
		var leg = {};
		if (arguments.follow eq "straight") {
			// The player draws the lines itself.
			out.success = true;
			return out;
		}
		for (point in arguments.points) {
			arrayAppend(places, plainNumber(point.lon) & "," & plainNumber(point.lat));
		}
		key = arrayToList(places, ";");
		if (structKeyExists(arguments.kept, "road") and len(arguments.kept.road) and key eq roadKey(arguments.kept.points)) {
			return { "success": true, "message": "", "road": arguments.kept.road, "legs": arguments.kept.legs, "miles": arguments.kept.miles };
		}
		if (structKeyExists(variables.roads, hash(key))) {
			return duplicate(variables.roads[hash(key)]);
		}
		try {
			cfhttp(method="get", url=variables.routeUrl & key & "?overview=full&geometries=polyline&steps=false", result="answer", timeout="25", throwOnError="false") {
				cfhttpparam(type="header", name="User-Agent", value="GalaxieBlog");
			}
		} catch (any cfcatch) {
			answer = { "statusCode": cfcatch.message, "fileContent": "" };
		}
		body = toString(answer.fileContent ?: "");
		body = isJSON(body) ? deserializeJSON(body) : {};
		if (not isStruct(body) or (body.code ?: "") neq "Ok" or not arrayLen(body.routes ?: [])) {
			if (isStruct(body) and listFind("NoRoute,NoSegment", body.code ?: "")) {
				out.message = "There is no road through all of these places. Move a stop closer to a road, or choose Straight lines.";
			} else {
				out.message = "The road could not be looked up just now. Please try again in a minute, or choose Straight lines.";
				cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Journeys: the road could not be looked up: " & left(answer.statusCode ?: "", 200));
			}
			return out;
		}
		out.road = body.routes[1].geometry;
		for (leg in body.routes[1].legs) {
			arrayAppend(out.legs, round(leg.distance));
		}
		out.miles = round(body.routes[1].distance / 160.9344) / 10;
		out.minutes = round(val(body.routes[1].duration ?: 0) / 60);
		out.success = true;
		if (structCount(variables.roads) gte 20) {
			variables.roads = {};
		}
		variables.roads[hash(key)] = duplicate(out);
		return out;
	}

	private string function roadKey(required array points) output="false" {
		var places = [];
		var point = {};
		for (point in arguments.points) {
			arrayAppend(places, plainNumber(point.lon) & "," & plainNumber(point.lat));
		}
		return arrayToList(places, ";");
	}

	// ********************************************************************************************
	//	Checking what was typed
	// ********************************************************************************************

	private string function plainNumber(required numeric value) output="false" hint="A coordinate as 37.123456: never 1.2E-5, and with a point in every language." {
		return createObject("java", "java.math.BigDecimal").init(javaCast("string", arguments.value)).setScale(javaCast("int", 6), createObject("java", "java.math.RoundingMode").HALF_UP).toPlainString();
	}

	private string function plainText(required any value, required numeric longest) output="false" hint="One line of text. The player writes it as text, never as HTML." {
		return isSimpleValue(arguments.value) ? left(trim(reReplace(arguments.value, "[[:cntrl:]]+", " ", "all")), arguments.longest) : "";
	}

	private string function pictureUrl(required any value) output="false" hint="A picture's address, on this blog or a secure one elsewhere; empty for anything else." {
		var address = isSimpleValue(arguments.value) ? trim(arguments.value) : "";
		return len(address) lte 500 and reFind("^(https?://[^/\s]|/[^/\\])[^\s""'<>\\()]*$", address) ? address : "";
	}

	private struct function cleanPlace(required struct given hint="Its lat and lon are checked already.") output="false" hint="A stop, a point on the road or a detour, each value checked." {
		var point = {
			"lat": round(arguments.given.lat * 1000000) / 1000000,
			"lon": round(arguments.given.lon * 1000000) / 1000000,
			"via": trueOrFalse(arguments.given.via ?: false),
			"name": plainText(arguments.given.name ?: "", 120),
			"score": wholeNumber(arguments.given.score ?: 0, 0, 10, 0),
			// The traffic on the way here: 1 wide open to 5 congested, 0 not said.
			"traffic": wholeNumber(arguments.given.traffic ?: 0, 0, 5, 0),
			"pictures": []
		};
		if (not point.via) {
			point["pictures"] = cleanPictures(arguments.given.pictures ?: "");
		}
		structAppend(point, cleanDetails(arguments.given));
		return point;
	}

	private array function cleanPictures(required any given) output="false" {
		var out = [];
		var picture = {};
		for (picture in (isArray(arguments.given) ? arguments.given : [])) {
			if (isStruct(picture) and len(pictureUrl(picture.src ?: "")) and arrayLen(out) lt variables.maxPictures) {
				arrayAppend(out, { "src": pictureUrl(picture.src), "caption": plainText(picture.caption ?: "", 200), "credit": plainText(picture.credit ?: "", 120) });
			}
		}
		return out;
	}

	private array function cleanHeights(required any given) output="false" hint="Up to 400 whole numbers, or none: with one that isn't a number the rest would be in the wrong place." {
		var out = [];
		var height = "";
		for (height in (isArray(arguments.given) ? arguments.given : [])) {
			if (not isNumeric(height) or arrayLen(out) gte 400) {
				return [];
			}
			arrayAppend(out, wholeNumber(height, -500, 9000, 0));
		}
		return out;
	}

	private array function cleanAlternates(required any given) output="false" hint="Alternate routes (2026-12-26, owner): another road between two places on the trip, which a reader can take instead. { name, text, fromLat, fromLon, toLat, toLon, through: [{ lat, lon }], line (the road, as findRoad gives one), miles, minutes, mainMiles, mainMinutes (the trip's own road between the same two places) }. Kept next to the points, as the detours are." {
		var out = [];
		var one = {};
		var place = {};
		var row = {};
		var key = "";
		for (one in (isArray(arguments.given) ? arguments.given : [])) {
			if (not isStruct(one) or arrayLen(out) gte 10 or not isNumeric(one.fromLat ?: "") or not isNumeric(one.fromLon ?: "") or not isNumeric(one.toLat ?: "") or not isNumeric(one.toLon ?: "")) {
				continue;
			}
			row = {
				"name": plainText(one.name ?: "", 120), "text": plainText(one.text ?: "", 200), "through": [],
				"line": isSimpleValue(one.line ?: "") and len(one.line ?: "") lte 200000 and reFind("^[?-~]+$", one.line ?: "") ? one.line : ""
			};
			for (key in ["fromLat", "fromLon", "toLat", "toLon"]) {
				row[key] = round(one[key] * 1000000) / 1000000;
			}
			for (key in ["miles", "mainMiles"]) {
				row[key] = isNumeric(one[key] ?: "") ? min(10000, max(0, round(one[key] * 10) / 10)) : 0;
			}
			for (key in ["minutes", "mainMinutes"]) {
				row[key] = wholeNumber(one[key] ?: 0, 0, 20000, 0);
			}
			for (place in (isArray(one.through ?: "") ? one.through : [])) {
				if (isStruct(place) and isNumeric(place.lat ?: "") and isNumeric(place.lon ?: "") and abs(place.lat) lte 85 and abs(place.lon) lte 180 and arrayLen(row.through) lt 5) {
					arrayAppend(row.through, { "lat": round(place.lat * 1000000) / 1000000, "lon": round(place.lon * 1000000) / 1000000 });
				}
			}
			if (not len(row.name)) {
				row["name"] = "Another way";
			}
			arrayAppend(out, row);
		}
		return out;
	}

	private array function cleanDetours(required any given) output="false" hint="Optional detours (2026-12-26, owner): places off the road that a reader can add to the trip. A stop's own values, and { fromLat, fromLon } where it leaves the road, line (the road there, as findRoad gives one), miles and minutes one way. Not among the points, so the plain route map, the trip's miles and a Galaxie from before detours don't have them." {
		var out = [];
		var one = {};
		var place = {};
		for (one in (isArray(arguments.given) ? arguments.given : [])) {
			if (not isStruct(one) or not isNumeric(one.lat ?: "") or not isNumeric(one.lon ?: "") or abs(one.lat) gt 85 or abs(one.lon) gt 180 or arrayLen(out) gte 20) {
				continue;
			}
			place = cleanPlace(one);
			structAppend(place, {
				"via": false,
				"fromLat": isNumeric(one.fromLat ?: "") ? round(one.fromLat * 1000000) / 1000000 : place.lat,
				"fromLon": isNumeric(one.fromLon ?: "") ? round(one.fromLon * 1000000) / 1000000 : place.lon,
				"line": isSimpleValue(one.line ?: "") and len(one.line ?: "") lte 200000 and reFind("^[?-~]+$", one.line ?: "") ? one.line : "",
				"miles": isNumeric(one.miles ?: "") ? min(3000, max(0, round(one.miles * 10) / 10)) : 0,
				"minutes": wholeNumber(one.minutes ?: 0, 0, 10000, 0)
			}, true);
			if (not len(place.name)) {
				place["name"] = "Detour " & (arrayLen(out) + 1);
			}
			arrayAppend(out, place);
		}
		return out;
	}

	private array function cleanConnectors(required any given) output="false" hint="The short dotted lines that point the way to other places (2026-12-26): { lat, lon, name, toLat, toLon, miles, line, icon, card, pictures }. line is what shows, as [lon, lat] pairs. icon is on its sign, and a reader who taps the sign sees the card and the pictures (2026-12-27, owner). One without a place to lead to is left out." {
		var out = [];
		var one = {};
		var place = "";
		var line = [];
		for (one in (isArray(arguments.given) ? arguments.given : [])) {
			if (not isStruct(one) or not isNumeric(one.toLat ?: "") or not isNumeric(one.toLon ?: "") or not isNumeric(one.lat ?: "") or not isNumeric(one.lon ?: "") or arrayLen(out) gte 20) {
				continue;
			}
			line = [];
			for (place in (isArray(one.line ?: "") ? one.line : [])) {
				if (isArray(place) and arrayLen(place) eq 2 and isNumeric(place[1]) and isNumeric(place[2]) and abs(place[1]) lte 180 and abs(place[2]) lte 85 and arrayLen(line) lt 1600) {
					arrayAppend(line, [round(place[1] * 100000) / 100000, round(place[2] * 100000) / 100000]);
				}
			}
			if (arrayLen(line) gt 1) {
				arrayAppend(out, {
					"lat": round(one.lat * 1000000) / 1000000, "lon": round(one.lon * 1000000) / 1000000, "name": plainText(one.name ?: "", 120),
					"toLat": round(one.toLat * 1000000) / 1000000, "toLon": round(one.toLon * 1000000) / 1000000,
					"miles": wholeNumber(one.miles ?: 15, 0, 3000, 15), "line": line,
					"icon": oneOf(one.icon ?: "", "none,airport,train,ferry,city,park"), "card": cleanDetails(one).card, "pictures": cleanPictures(one.pictures ?: "")
				});
			}
		}
		return out;
	}

	private string function secureLink(required any value) output="false" hint="An https address (Wikipedia's have letters of every language, and brackets); empty for anything else." {
		var address = isSimpleValue(arguments.value) ? trim(arguments.value) : "";
		return len(address) lte 1000 and reFind("^https://[^/\s""'<>\\]+/[^\s""'<>\\]*$", address) ? address : "";
	}

	private string function oneOf(required any value, required string choices, string otherwise = "") output="false" hint="The value when it is one of the choices; otherwise the first." {
		var fallback = len(arguments.otherwise) ? arguments.otherwise : listFirst(arguments.choices);
		return isSimpleValue(arguments.value) and listFind(arguments.choices, arguments.value) ? toString(arguments.value) : fallback;
	}

	private numeric function wholeNumber(required any value, required numeric lowest, required numeric highest, required numeric otherwise) output="false" {
		return isNumeric(arguments.value) ? max(arguments.lowest, min(arguments.highest, round(arguments.value))) : arguments.otherwise;
	}

	private boolean function trueOrFalse(required any value) output="false" {
		return isBoolean(arguments.value) and arguments.value ? true : false;
	}

	// ********************************************************************************************
	//	The table
	// ********************************************************************************************

	public void function ensureTable() output="false" hint="Makes the Journey table the first time it's needed. The database step 20261225-1-journeys makes it too." {
		var updater = "";
		if (variables.tableReady) {
			return;
		}
		lock name="galaxieJourneyTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not variables.tableReady) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("Journey", getTableSql());
				variables.tableReady = true;
			}
		}
	}

	public struct function getTableSql() output="false" hint="The CREATE TABLE statements, for createTableIfMissing. Oracle, Db2, Derby and SQLite take the PostgreSQL one." {
		return {
			sqlServer: "CREATE TABLE Journey (JourneyId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, MapRef INT NOT NULL, PartNumber INT NOT NULL, JourneyData NVARCHAR(MAX) NULL, SavedAt DATETIME NULL)",
			mySql: "CREATE TABLE Journey (JourneyId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, MapRef INT NOT NULL, PartNumber INT NOT NULL, JourneyData LONGTEXT NULL, SavedAt DATETIME NULL, INDEX (MapRef)) DEFAULT CHARSET=utf8mb4",
			postgre: "CREATE TABLE Journey (JourneyId SERIAL PRIMARY KEY, MapRef INT NOT NULL, PartNumber INT NOT NULL, JourneyData TEXT NULL, SavedAt TIMESTAMP NULL)"
		};
	}

}
