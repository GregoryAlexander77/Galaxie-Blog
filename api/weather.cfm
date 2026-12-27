<cfsetting enablecfoutputonly="true" showdebugoutput="false" requesttimeout="40">
<!---
	The weather now at one stop of a journey (2026-12-26): models/services/Weather.cfc. Asked by assets/js/galaxieJourney.js when a reader
	turns the weather on, or taps a stop.

	weather.cfm?mapId=12&stop=s3           { "ok": true, "sky": "part", "celsius": 5.2, "day": true, "from": "nws" }
	weather.cfm?journeyDraft=1&stop=d0     the same for the Journey window's preview

	stop is what the player calls it: s and its place in the journey's points, or d and its place in the detours, both from 0.
--->
<cfscript>
	weatherStatus = 200;
	weatherAnswer = { "ok": false };
	weatherHeaders = getHttpRequestData(false).headers;
	weatherJourney = {};
	if (not application.blog.mapRequests.sameSite(weatherHeaders["Sec-Fetch-Site"] ?: "", weatherHeaders["Origin"] ?: "", weatherHeaders["Referer"] ?: "", cgi.http_host)) {
		weatherStatus = 403;
	} else {
		if (structKeyExists(url, "journeyDraft")) {
			if (structKeyExists(session, "journeyDraft") and application.Udf.isLoggedIn()) {
				weatherJourney = deserializeJSON(session.journeyDraft);
			}
		} else if (reFind("^[0-9]{1,9}$", url.mapId ?: "")) {
			weatherJourney = application.blog.journeys.getJourney(url.mapId);
		}
		weatherPlaces = left(url.stop ?: "", 1) eq "d" ? (weatherJourney.detours ?: []) : (weatherJourney.points ?: []);
		weatherNumber = reFind("^[sd][0-9]{1,3}$", url.stop ?: "") ? val(mid(url.stop, 2, 3)) + 1 : 0;
		if (not (weatherJourney.showWeather ?: false) or weatherNumber lt 1 or weatherNumber gt arrayLen(weatherPlaces)) {
			weatherStatus = 404;
		} else {
			weatherAnswer = application.blog.weather.weatherAt(weatherPlaces[weatherNumber].lat, weatherPlaces[weatherNumber].lon);
		}
	}
	cfheader(statuscode=weatherStatus);
	cfheader(name="X-Content-Type-Options", value="nosniff");
	cfheader(name="Cache-Control", value=weatherAnswer.ok ? "private, max-age=900" : "no-store");
	cfcontent(reset="true", type="application/json; charset=utf-8");
	writeOutput(serializeJSON(weatherAnswer));
</cfscript>
