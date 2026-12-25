/*
	Map requests (2026-12-24): the blog asks Azure Maps for a reader's map, so the owner's key never leaves the server.

	Before this, every page with a map carried the key from Blog Options in its source. Now the page loads assets/js/galaxieMaps.js,
	which sends each request the map makes (its style, tiles, copyright line and driving directions) to api/maps.cfm on this blog.
	That page calls this component, which adds the key and passes Microsoft's answer on, unchanged.

	Who may ask:
		- api/maps.cfm?do=pass gives a page on this blog a pass: an expiry time and a random id, signed with the blog's own key
		  (SignIn.cfc keyedHash). Every map request needs one in the X-Galaxie-Map-Pass header.
		- Only what Galaxie's maps use is passed on (see checked()). Driving directions are for a saved map's own stops. Looking up
		  a place, and directions between any places, are for people who may open the map windows.
		- One pass is good for variables.perPass requests, and the whole blog for the "Map requests a day" in Blog Options, so nobody
		  can run up the owner's Azure bill by calling this address over and over.

	Nothing is kept on the server: Microsoft's terms allow a cache for speed, not one that serves many readers from one request. The
	browser keeps what Microsoft says it may keep (Cache-Control and ETag are passed on, always as private).
*/
component displayName="MapRequests" output="false" hint="Azure Maps requests made by the blog for its readers, so the key stays on the server. Reached as application.blog.mapRequests." {

	variables.azureUrl = "https://atlas.microsoft.com";
	variables.passHours = 12;
	variables.perPass = 6000;
	variables.dailyDefault = 20000;
	variables.timeoutSeconds = 15;

	public any function init() output="false" {
		return this;
	}

	// ********************************************************************************************
	//	Passes
	// ********************************************************************************************

	public struct function newPass() output="false" hint="{ pass, seconds }: a pass for one page's maps, and how long it lasts." {
		var expires = nowSeconds() + variables.passHours * 3600;
		var body = expires & "." & lCase(left(replace(createUUID(), "-", "", "all"), 20));
		return { "pass": body & "." & sign(body), "seconds": variables.passHours * 3600 };
	}

	public string function passId(required string pass) output="false" hint="The id inside a good pass, or an empty string when it's made up, changed or expired." {
		if (not reFind("^[0-9]{10}\.[0-9a-f]{20}\.[0-9a-f]{64}$", arguments.pass)) {
			return "";
		}
		if (val(listFirst(arguments.pass, ".")) lt nowSeconds()) {
			return "";
		}
		if (compare(sign(listDeleteAt(arguments.pass, 3, ".")), listLast(arguments.pass, ".")) neq 0) {
			return "";
		}
		return listGetAt(arguments.pass, 2, ".");
	}

	private string function sign(required string value) output="false" {
		return application.signIn.keyedHash("mapPass:" & arguments.value);
	}

	private numeric function nowSeconds() output="false" {
		return int(createObject("java", "java.lang.System").currentTimeMillis() / 1000);
	}

	public boolean function sameSite(required string fetchSite, required string origin, required string referer, required string host) output="false" hint="Whether a request comes from a page of this site, by the headers browsers send. A script can make them up; the pass and the limits are for that." {
		var from = len(arguments.origin) ? arguments.origin : arguments.referer;
		if (len(arguments.fetchSite)) {
			return arguments.fetchSite eq "same-origin";
		}
		return len(from) gt 0 and reReplaceNoCase(from, "^https?://([^/]+).*$", "\1") eq arguments.host;
	}

	// ********************************************************************************************
	//	Limits
	// ********************************************************************************************

	public numeric function getDailyLimit() output="false" hint="Map requests a day, from Blog Options. 0 is no limit." {
		var saved = "";
		if (not structKeyExists(application, "galaxieMapDailyLimit")) {
			try {
				saved = application.events.getSetting(0, "mapRequestsPerDay", "");
			} catch (any cfcatch) {
			}
			application.galaxieMapDailyLimit = cleanDailyLimit(saved);
		}
		return application.galaxieMapDailyLimit;
	}

	public numeric function cleanDailyLimit(required any value) output="false" hint="A whole number of requests. Empty or not a number is the usual limit." {
		var text = trim(arguments.value);
		return reFind("^[0-9]{1,9}$", text) ? int(text) : variables.dailyDefault;
	}

	public boolean function countRequest(required string passId, boolean billed = true) output="false" hint="Counts one request. False when the pass or the blog has had its share for today. The map's style files are free at Microsoft, so only the pass counts those (billed = false)." {
		var today = dateFormat(now(), "yyyymmdd");
		var limit = getDailyLimit();
		var use = {};
		var firstOver = false;
		var allowed = true;
		lock name="galaxieMapUse_#application.applicationName#" type="exclusive" timeout="5" {
			if (not structKeyExists(application, "galaxieMapUse") or application.galaxieMapUse.day neq today) {
				application.galaxieMapUse = { day: today, total: 0, passes: {}, told: false };
			}
			use = application.galaxieMapUse;
			if (arguments.billed and limit gt 0 and use.total gte limit) {
				allowed = false;
				firstOver = not use.told;
				use.told = true;
			} else if ((use.passes[arguments.passId] ?: 0) gte variables.perPass) {
				allowed = false;
			} else {
				use.total += arguments.billed ? 1 : 0;
				use.passes[arguments.passId] = (use.passes[arguments.passId] ?: 0) + 1;
			}
		}
		if (firstOver) {
			cflog(file="galaxieMaps", type="warning", text=(request.galaxieLogSite ?: "") & "The blog reached its #limit# map requests for today, so maps are blank until midnight. Change it in Blog Options, Azure Maps Library, Map requests a day.");
		}
		return allowed;
	}

	// ********************************************************************************************
	//	Requests
	// ********************************************************************************************

	/**
	 * @hint Works out the Azure address for a request, without the key. Returns { ok, path, query }: query is a struct of the values
	 * to send. Everything not listed here is refused.
	 */
	public struct function checked(required string path, required struct values, boolean mayEdit = false) output="false" {
		var out = { "ok": false, "path": arguments.path, "query": {} };
		var name = "";
		var stops = "";
		if (len(arguments.path) gt 300 or find("..", arguments.path)) {
			return out;
		}
		if (arguments.path eq "/route/directions/json") {
			if (reFind("^[0-9]{1,9}$", arguments.values.mapId ?: "")) {
				stops = mapStops(arguments.values.mapId);
			} else if (arguments.mayEdit) {
				stops = arguments.values.query ?: "";
			}
			if (not reFind("^-?[0-9.]{1,25},-?[0-9.]{1,25}(:-?[0-9.]{1,25},-?[0-9.]{1,25}){1,30}$", stops)) {
				return out;
			}
			out.query = { "api-version": "1.0", "query": stops, "routeRepresentation": "polyline", "view": "Auto",
				"travelMode": (arguments.mayEdit and reFind("^[a-z]{2,12}$", arguments.values.travelMode ?: "")) ? arguments.values.travelMode : "car" };
			out.ok = true;
			return out;
		}
		if (arguments.path eq "/search/fuzzy/json") {
			if (not arguments.mayEdit or not len(trim(arguments.values.query ?: ""))) {
				return out;
			}
			out.query = { "api-version": "1.0", "typeahead": "true", "language": "en-US", "lon": "0", "lat": "0", "view": "Auto", "query": left(trim(arguments.values.query), 200) };
			// One country, or several: the route window sends an array, which jQuery names countrySet[].
			name = arguments.values.countrySet ?: (arguments.values["countrySet[]"] ?: "");
			if (reFindNoCase("^[a-z]{2,3}(,[a-z]{2,3}){0,60}$", name)) {
				out.query["countrySet"] = name;
			}
			// The Journey window (2026-12-25) asks for landmarks and towns only, near the stops it has, and for the whole name as typed.
			if (reFind("^(Addr|Geo|PAD|POI|Str|Xstr)(,(Addr|Geo|PAD|POI|Str|Xstr)){0,5}$", arguments.values.idxSet ?: "")) {
				out.query["idxSet"] = arguments.values.idxSet;
			}
			if (structKeyExists(arguments.values, "typeahead") and compareNoCase(arguments.values.typeahead, "false") eq 0) {
				out.query["typeahead"] = "false";
			}
			if (reFind("^-?[0-9]{1,3}(\.[0-9]{1,8})?$", arguments.values.lat ?: "") and reFind("^-?[0-9]{1,3}(\.[0-9]{1,8})?$", arguments.values.lon ?: "") and abs(arguments.values.lat) lte 90 and abs(arguments.values.lon) lte 180) {
				out.query["lat"] = arguments.values.lat;
				out.query["lon"] = arguments.values.lon;
			}
			if (reFind("^[1-9][0-9]?$", arguments.values.limit ?: "")) {
				out.query["limit"] = arguments.values.limit;
			}
			out.ok = true;
			return out;
		}
		if (listFind("/map/tile,/map/tileset,/map/attribution", arguments.path)) {
			// The road, satellite and relief maps the style buttons offer (core is their pictures of Korea). Weather and the rest aren't
			// used by Galaxie. Every style also reads what the traffic tiles are, though the maps never show them.
			if (not reFind("^microsoft\.(base|imagery|terra|dem|core" & (arguments.path eq "/map/tileset" ? "|traffic" : "") & ")(\.[a-z0-9_.]{1,60})?$", arguments.values.tilesetId ?: "")) {
				return out;
			}
		} else if (not reFind("^/styling/[A-Za-z0-9 _.,@/-]{1,250}$", arguments.path)) {
			return out;
		}
		for (name in arguments.values) {
			if (reFind("^[A-Za-z][A-Za-z-]{0,39}$", name) and isSimpleValue(arguments.values[name]) and len(arguments.values[name]) lte 200
				and not listFindNoCase("p,subscription-key,mapId", name)) {
				out.query[name] = arguments.values[name];
			}
		}
		out.ok = true;
		return out;
	}

	private string function mapStops(required string mapId) output="false" hint="A saved route's stops as latitude,longitude pairs, the way Azure's directions take them." {
		var stops = "";
		var stop = {};
		if (isNull(entityLoadByPK("Map", arguments.mapId))) {
			return "";
		}
		for (stop in application.blog.media.getMapRoutesByMapId(arguments.mapId)) {
			stops = listAppend(stops, trim(listFirst(stop["GeoCoordinates"])) & "," & trim(listLast(stop["GeoCoordinates"])), ":");
		}
		return stops;
	}

	/**
	 * @hint Asks Azure Maps, with the key, for something checked() allowed. Returns { status, type, body (binary), gzip, cacheControl, etag }.
	 */
	public struct function send(required struct wanted, string etag = "", string language = "") output="false" {
		var out = { "status": 502, "type": "text/plain", "body": charsetDecode("", "utf-8"), "gzip": false, "cacheControl": "", "etag": "" };
		var address = variables.azureUrl & replace(replace(arguments.wanted.path, " ", "%20", "all"), ",", "%2C", "all");
		var answer = {};
		var name = "";
		try {
			cfhttp(method="get", url=address, result="answer", getAsBinary="yes", timeout=variables.timeoutSeconds, throwOnError="false", redirect="false") {
				// In a header, so it's never in an address that a log or an error could show.
				cfhttpparam(type="header", name="subscription-key", value=application.azureMapsApiKey);
				// Each engine encodes these itself. Adobe ColdFusion encodes some characters a second time when they're already in the address.
				for (name in arguments.wanted.query) {
					cfhttpparam(type="url", name=name, value=arguments.wanted.query[name]);
				}
				if (len(arguments.etag)) {
					cfhttpparam(type="header", name="If-None-Match", value=arguments.etag);
				}
				if (len(arguments.language)) {
					cfhttpparam(type="header", name="Accept-Language", value=arguments.language);
				}
			}
		} catch (any cfcatch) {
			logProblem(arguments.wanted.path, cfcatch.message);
			return out;
		}
		if (not reFind("^[0-9]{3}", answer.statusCode ?: "")) {
			logProblem(arguments.wanted.path, "no answer: " & (answer.statusCode ?: ""));
			return out;
		}
		out.status = val(left(answer.statusCode, 3));
		out.cacheControl = answerHeader(answer, "Cache-Control");
		out.etag = answerHeader(answer, "ETag");
		if (out.status eq 304 or out.status eq 204) {
			return out;
		}
		if (out.status neq 200) {
			// Microsoft's own words can describe the account, so readers only get the number. A tile that doesn't exist (404) is normal.
			if (out.status neq 404) {
				logProblem(arguments.wanted.path, "Azure Maps answered " & out.status & (listFind("401,403", out.status) ? ". Check the key in Blog Options, Azure Maps Library." : "."));
			}
			out.cacheControl = "";
			out.etag = "";
			// 401 is how galaxieMaps.js learns that its pass is no good, so a bad key is not a 401 here.
			if (listFind("401,403", out.status)) {
				out.status = 502;
			}
			return out;
		}
		out.type = answerHeader(answer, "Content-Type");
		if (not reFindNoCase("^[a-z0-9.+-]+/[a-z0-9.+-]+(; *charset=[a-z0-9-]+)?$", out.type)) {
			out.type = "application/octet-stream";
		}
		if (isBinary(answer.fileContent)) {
			out.body = answer.fileContent;
		} else {
			out.body = charsetDecode(toString(answer.fileContent), "utf-8");
		}
		// Tiles come compressed. Some servers unpack them here and some don't, so look at the bytes (gzip starts with 1F 8B).
		out.gzip = arrayLen(out.body) gt 2 and bitAnd(out.body[1], 255) eq 31 and bitAnd(out.body[2], 255) eq 139;
		return out;
	}

	private string function answerHeader(required struct answer, required string name) output="false" {
		var headers = arguments.answer.responseHeader ?: {};
		var value = structKeyExists(headers, arguments.name) ? headers[arguments.name] : "";
		if (isStruct(value)) {
			value = structCount(value) ? value[listFirst(structKeyList(value))] : "";
		} else if (isArray(value)) {
			value = arrayLen(value) ? value[1] : "";
		}
		// Never a line break in a header we send on.
		return left(reReplace(toString(value), "[\r\n]", "", "all"), 300);
	}

	private void function logProblem(required string path, required string problem) output="false" hint="One line in galaxieMaps.log, at most one a minute for the whole blog: one map can make dozens of requests." {
		if (dateDiff("s", application.galaxieMapLogged ?: "2000-01-01", now()) lt 60) {
			return;
		}
		application.galaxieMapLogged = now();
		cflog(file="galaxieMaps", type="error", text=(request.galaxieLogSite ?: "") & arguments.path & ": " & replace(arguments.problem, application.azureMapsApiKey, "(key)", "all"));
	}

	// ********************************************************************************************
	//	Pages
	// ********************************************************************************************

	public string function scriptTag() output="false" hint="The script every page with an Azure map needs, after Microsoft's own." {
		var file = application.rootDirectoryPath & "assets/js/galaxieMaps.js";
		if (not structKeyExists(application, "galaxieMapsJsVersion")) {
			application.galaxieMapsJsVersion = fileExists(file) ? dateTimeFormat(getFileInfo(file).lastModified, "yyyymmddHHnnss") : "1";
		}
		// The address in a line of its own: jQuery, which puts the admin's windows in place, runs a script without its attributes.
		return '<script>window.galaxieMapsUrl = "' & encodeForJavaScript(application.baseUrl) & '/api/maps.cfm";</script><script src="' & application.baseUrl & '/assets/js/galaxieMaps.js?v=' & application.galaxieMapsJsVersion & '"></script>';
	}

}
