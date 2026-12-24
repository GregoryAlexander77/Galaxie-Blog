<cfsetting enablecfoutputonly="true" showdebugoutput="false" requesttimeout="30">
<!---
	The maps' own address (2026-12-24): models/services/MapRequests.cfc asks Azure Maps with the owner's key, so the key is never in a
	page. Asked by assets/js/galaxieMaps.js.

	maps.cfm?do=pass                      { "pass": "...", "seconds": 43200 }, for a page of this blog
	maps.cfm?p=/map/tile&tilesetId=...    what Azure Maps answers, with the pass in the X-Galaxie-Map-Pass header
--->
<cfscript>
	mapStatus = 0;
	mapHeaders = getHttpRequestData(false).headers;
	if (not len(application.azureMapsApiKey ?: "") or not structKeyExists(application.blog, "mapRequests")) {
		mapStatus = 503;
	} else if (not application.blog.mapRequests.sameSite(mapHeaders["Sec-Fetch-Site"] ?: "", mapHeaders["Origin"] ?: "", mapHeaders["Referer"] ?: "", cgi.http_host)) {
		mapStatus = 403;
	} else if ((url.do ?: "") eq "pass") {
		cfheader(name="Cache-Control", value="no-store");
		cfcontent(reset="true", type="application/json; charset=utf-8");
		writeOutput(serializeJSON(application.blog.mapRequests.newPass()));
		abort;
	} else {
		mapPassId = application.blog.mapRequests.passId(mapHeaders["X-Galaxie-Map-Pass"] ?: "");
		if (not len(mapPassId)) {
			mapStatus = 401;
		} else {
			mapWanted = application.blog.mapRequests.checked(url.p ?: "", url, application.Udf.isLoggedIn() and application.blog.users.windowOpens("19"));
			if (not mapWanted.ok) {
				mapStatus = 404;
			} else if (not application.blog.mapRequests.countRequest(mapPassId, left(mapWanted.path, 9) neq "/styling/")) {
				mapStatus = 429;
			}
		}
	}
	if (mapStatus eq 0) {
		mapAnswer = application.blog.mapRequests.send(mapWanted, left(mapHeaders["If-None-Match"] ?: "", 200), left(reReplace(mapHeaders["Accept-Language"] ?: "", "[^A-Za-z0-9,;=.* -]", "", "all"), 100));
		mapStatus = mapAnswer.status;
	}
	cfheader(statuscode=mapStatus);
	cfheader(name="X-Content-Type-Options", value="nosniff");
	if (not listFind("200,304", mapStatus)) {
		cfheader(name="Cache-Control", value="no-store");
		cfcontent(reset="true", type="text/plain; charset=utf-8");
		abort;
	}
	// Private: kept by this reader's browser for as long as Microsoft says, never by a shared cache on the way. The style files only
	// have an s-maxage (20 minutes).
	mapMaxAge = reFindNoCase("max-?age=[0-9]+", mapAnswer.cacheControl) ? reReplaceNoCase(mapAnswer.cacheControl, "^.*?max-?age=([0-9]+).*$", "\1") : 0;
	cfheader(name="Cache-Control", value=(reFindNoCase("no-store|no-cache", mapAnswer.cacheControl) or mapMaxAge eq 0) ? "private, no-cache" : "private, max-age=" & mapMaxAge);
	if (len(mapAnswer.etag)) {
		cfheader(name="ETag", value=mapAnswer.etag);
	}
	if (mapStatus eq 304) {
		cfcontent(reset="true");
		abort;
	}
	if (mapAnswer.gzip) {
		cfheader(name="Content-Encoding", value="gzip");
	}
	cfcontent(reset="true", type=mapAnswer.type, variable=mapAnswer.body);
</cfscript>
