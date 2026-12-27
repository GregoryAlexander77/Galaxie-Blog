/*
	The weather at a journey's stops (2026-12-26, owner): the sky and the temperature there right now, when a reader asks for them.

	In the United States it comes from the National Weather Service (api.weather.gov): free, no key, and free to use for anything. Its
	answer is kept half an hour for every reader. Elsewhere it comes from Azure Maps, with the key in Blog Options, for one reader at a
	time: Microsoft's terms don't allow one answer to serve many readers. "Weather requests a day" in Blog Options is the most the blog
	asks Azure in a day. Without a key, stops outside the United States have no weather.

	Nobody can ask for any place they like: api/weather.cfm takes a saved journey and one of its stops, never a latitude and longitude.
*/
component displayName="Weather" output="false" hint="The weather now at a journey's stops (2026-12-26). Reached as application.blog.weather." {

	variables.serviceUrl = "https://api.weather.gov";
	variables.azureUrl = "https://atlas.microsoft.com/weather/currentConditions/json";
	variables.timeoutSeconds = 8;
	variables.keepMinutes = 30;
	// An answer that failed is asked for again after this long, not at every tap.
	variables.failedMinutes = 3;
	// The Weather Service has no price and no fixed limit. This only stops a fault from asking all day.
	variables.serviceDaily = 3000;
	// The first 1,000 a month are free at Microsoft.
	variables.azureDaily = 30;
	variables.kept = {};
	// Where the Weather Service has each place's forecast. That hardly ever changes.
	variables.places = {};

	public any function init() output="false" {
		return this;
	}

	/**
	 * @hint { ok, sky, celsius, day, from }. sky is clear, part, cloud, rain, snow, storm, fog or wind; from is nws or azure.
	 */
	public struct function weatherAt(required numeric lat, required numeric lon) output="false" {
		var key = "at" & numberFormat(arguments.lat, "0.00") & "," & numberFormat(arguments.lon, "0.00");
		var out = none();
		var found = {};
		if (mayBeUnitedStates(arguments.lat, arguments.lon)) {
			// One reader asks, and the others at the same stop wait for that answer.
			lock name="galaxieWeather_#application.applicationName#_#key#" type="exclusive" timeout="25" {
				if (structKeyExists(variables.kept, key) and variables.kept[key].until gt seconds()) {
					found = variables.kept[key].weather;
				} else if (count("nws", variables.serviceDaily)) {
					found = fromService(arguments.lat, arguments.lon);
					if (structCount(variables.kept) gte 500) {
						variables.kept = {};
					}
					variables.kept[key] = { "until": seconds() + (found.ok or found.elsewhere ? variables.keepMinutes : variables.failedMinutes) * 60, "weather": found };
				}
			}
			// Close to a border the Weather Service says when a place isn't one of its own.
			if (not structIsEmpty(found) and not found.elsewhere) {
				structAppend(out, found);
				structDelete(out, "elsewhere");
				return out;
			}
			if (structIsEmpty(found)) {
				return out;
			}
		}
		if (len(application.azureMapsApiKey ?: "") and count("azure", getDailyLimit())) {
			return fromAzure(arguments.lat, arguments.lon);
		}
		return out;
	}

	private struct function none() output="false" {
		return { "ok": false, "sky": "", "celsius": 0, "day": true, "from": "" };
	}

	// ********************************************************************************************
	//	Limits
	// ********************************************************************************************

	public numeric function getDailyLimit() output="false" hint="The most the blog asks Azure for weather in a day, from Blog Options. 0 is never." {
		var saved = "";
		try {
			saved = application.events.getSetting(0, "weatherRequestsPerDay", "");
		} catch (any cfcatch) {
			// The usual limit.
		}
		return cleanDailyLimit(saved);
	}

	public numeric function cleanDailyLimit(required any value) output="false" hint="A whole number of requests. Empty or not a number is the usual limit." {
		var text = trim(arguments.value);
		return reFind("^[0-9]{1,6}$", text) ? int(text) : variables.azureDaily;
	}

	private boolean function count(required string who, required numeric most) output="false" hint="Counts one request. False when today's are used up. The count starts over when the server restarts." {
		var today = dateFormat(now(), "yyyymmdd");
		var firstOver = false;
		var allowed = true;
		var use = {};
		lock name="galaxieWeatherUse_#application.applicationName#" type="exclusive" timeout="5" {
			if (not structKeyExists(application, "galaxieWeatherUse") or application.galaxieWeatherUse.day neq today) {
				application.galaxieWeatherUse = { "day": today, "nws": 0, "azure": 0, "told": "" };
			}
			use = application.galaxieWeatherUse;
			if (use[arguments.who] gte arguments.most) {
				allowed = false;
				firstOver = arguments.most gt 0 and not listFind(use.told, arguments.who);
				use.told = listAppend(use.told, arguments.who);
			} else {
				use[arguments.who] = use[arguments.who] + 1;
			}
		}
		if (firstOver) {
			problem(arguments.who eq "azure" ? "the blog reached its #arguments.most# weather requests to Azure Maps for today. Change it in Blog Options, Azure Maps Library, Weather requests a day." : "the blog reached its #arguments.most# weather requests to the National Weather Service for today.");
		}
		return allowed;
	}

	private numeric function seconds() output="false" {
		return int(createObject("java", "java.lang.System").currentTimeMillis() / 1000);
	}

	private void function problem(required string text) output="false" {
		cflog(file="galaxieMaps", type="warning", text=(request.galaxieLogSite ?: "") & "Weather: " & arguments.text);
	}

	// ********************************************************************************************
	//	Asking
	// ********************************************************************************************

	private boolean function mayBeUnitedStates(required numeric lat, required numeric lon) output="false" hint="Whether it is worth asking the Weather Service: rough boxes around the states, Puerto Rico, Guam and American Samoa. It decides itself inside them." {
		var box = [];
		for (box in [ [24, 50, -125.5, -66], [51, 72, -180, -129], [51, 56, 172, 180], [18.5, 23, -161, -154], [17.5, 18.8, -68, -64.4], [13, 21, 144, 146.5], [-15, -10.8, -171.5, -168] ]) {
			if (arguments.lat gte box[1] and arguments.lat lte box[2] and arguments.lon gte box[3] and arguments.lon lte box[4]) {
				return true;
			}
		}
		return false;
	}

	private struct function ask(required string address, string azureKey="") output="false" hint="{ status, body }: body is the JSON as a struct, empty when there was none. status 0 is no answer." {
		var answer = {};
		var text = "";
		try {
			cfhttp(method="get", url=arguments.address, result="answer", charset="utf-8", timeout=variables.timeoutSeconds, throwOnError="false") {
				// The Weather Service turns away programs that don't say what they are.
				cfhttpparam(type="header", name="User-Agent", value="GalaxieBlog");
				cfhttpparam(type="header", name="Accept", value=len(arguments.azureKey) ? "application/json" : "application/geo+json");
				if (len(arguments.azureKey)) {
					cfhttpparam(type="header", name="subscription-key", value=arguments.azureKey);
				}
			}
		} catch (any cfcatch) {
			return { "status": 0, "body": {} };
		}
		text = isBinary(answer.fileContent ?: "") ? charsetEncode(answer.fileContent, "utf-8") : toString(answer.fileContent ?: "");
		text = isJSON(text) ? deserializeJSON(text) : {};
		return { "status": reFind("^[0-9]{3}", answer.statusCode ?: "") ? val(left(answer.statusCode, 3)) : 0, "body": isStruct(text) ? text : {} };
	}

	private string function coordinate(required numeric value) output="false" hint="Four decimals and no zeros at the end, the way the Weather Service wants them." {
		var text = numberFormat(arguments.value, "0.0000");
		return reReplace(reReplace(text, "0+$", ""), "\.$", "");
	}

	private struct function fromService(required numeric lat, required numeric lon) output="false" hint="As weatherAt() gives it, with elsewhere: true when the place isn't one of the Weather Service's." {
		var out = none();
		var place = coordinate(arguments.lat) & "," & coordinate(arguments.lon);
		var answer = {};
		var hour = {};
		var hours = [];
		out["elsewhere"] = false;
		if (not structKeyExists(variables.places, place)) {
			answer = ask(variables.serviceUrl & "/points/" & place);
			if (answer.status eq 404) {
				out.elsewhere = true;
				return out;
			}
			if (not isStruct(answer.body.properties ?: "") or not len(answer.body.properties.forecastHourly ?: "")) {
				problem("the National Weather Service answered " & answer.status & " for " & place & ".");
				return out;
			}
			if (structCount(variables.places) gte 1000) {
				variables.places = {};
			}
			variables.places[place] = answer.body.properties.forecastHourly;
		}
		// Only ever its own address.
		if (not reFind("^https://api\.weather\.gov/", variables.places[place])) {
			return out;
		}
		answer = ask(variables.places[place]);
		if (answer.status eq 500 or answer.status eq 503) {
			// It says itself that these pass, and to ask again.
			sleep(1500);
			answer = ask(variables.places[place]);
		}
		hours = isStruct(answer.body.properties ?: "") and isArray(answer.body.properties.periods ?: "") ? answer.body.properties.periods : [];
		// The hour that is going on now: the list can start with one that is over.
		for (hour in hours) {
			if (secondsOf(hour.endTime ?: "") gt seconds()) {
				if (isNumeric(hour.temperature ?: "") and len(hour.shortForecast ?: "")) {
					out.ok = true;
					out.celsius = (hour.temperatureUnit ?: "F") eq "C" ? tenth(hour.temperature) : tenth((hour.temperature - 32) / 1.8);
					out.sky = skyOf(hour.shortForecast);
					out.day = dayOf(hour, "isDaytime");
					out.from = "nws";
				}
				break;
			}
		}
		if (not out.ok) {
			structDelete(variables.places, place);
			problem("the National Weather Service answered " & answer.status & " without the weather for " & place & ".");
		}
		return out;
	}

	private struct function fromAzure(required numeric lat, required numeric lon) output="false" {
		var out = none();
		var answer = ask(variables.azureUrl & "?api-version=1.1&unit=metric&language=en-US&query=" & coordinate(arguments.lat) & "," & coordinate(arguments.lon), application.azureMapsApiKey);
		var one = {};
		if (isArray(answer.body.results ?: "") and arrayLen(answer.body.results) and isStruct(answer.body.results[1])) {
			one = answer.body.results[1];
			if (isStruct(one.temperature ?: "") and isNumeric(one.temperature.value ?: "")) {
				out.ok = true;
				out.celsius = tenth(one.temperature.value);
				out.sky = skyOf(one.phrase ?: "");
				out.day = dayOf(one, "isDayTime");
				out.from = "azure";
			}
		}
		if (not out.ok) {
			problem("Azure Maps answered " & answer.status & (listFind("401,403", answer.status) ? ". Check the key in Blog Options, Azure Maps Library." : "."));
		}
		return out;
	}

	private boolean function dayOf(required struct from, required string name) output="false" hint="Not with ?: here: Adobe ColdFusion takes a false for something that isn't there." {
		return not structKeyExists(arguments.from, arguments.name) or not isBoolean(arguments.from[arguments.name]) or arguments.from[arguments.name] ? true : false;
	}

	private numeric function tenth(required numeric value) output="false" {
		return round(arguments.value * 10) / 10;
	}

	private numeric function secondsOf(required string time) output="false" hint="A time like 2026-12-26T14:00:00-07:00 as seconds since 1970. 0 when it isn't one." {
		try {
			return createObject("java", "java.time.OffsetDateTime").parse(javaCast("string", arguments.time)).toEpochSecond();
		} catch (any cfcatch) {
			return 0;
		}
	}

	public string function skyOf(required string words hint="In English, as both services say it: Slight Chance Snow Showers, Mostly Sunny, Intermittent clouds.") output="false" hint="One of the player's eight skies." {
		var text = lCase(arguments.words);
		// Isolated and Slight Chance are less than one in four: the sky is mostly just cloudy.
		if (reFind("slight chance|isolated", text)) {
			text = "cloudy";
		}
		if (find("thunder", text) or find("t-storm", text)) { return "storm"; }
		if (reFind("snow|sleet|ice|icy|freezing|flurr|blizzard|wintry", text)) { return "snow"; }
		if (reFind("rain|shower|drizzle", text)) { return "rain"; }
		if (reFind("fog|mist|haz|smoke|dust|sand", text)) { return "fog"; }
		if (reFind("partly|partial|intermittent|mostly sunny|mostly clear", text)) { return "part"; }
		if (reFind("cloud|overcast|dreary", text)) { return "cloud"; }
		if (reFind("sun|clear|fair", text)) { return "clear"; }
		return reFind("wind|breez|blustery", text) ? "wind" : "part";
	}
}
