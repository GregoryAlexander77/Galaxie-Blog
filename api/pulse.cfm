<cfsetting enablecfoutputonly="true" showdebugoutput="false">
<!---
	Live updates (2026-11-07): what changed since the browser last looked, by channel (models/Pulse.cfc). Asked every so often by
	assets/js/galaxiePulse.js. Kept as small as a request can be: no database, no files, no visitor logging (it isn't a page view).

	Ask:    pulse.cfm?c=comments:1731012345678,admin:comments:0     (channel:last version seen; 0 = first ask)
	Answer: { "on": true, "seconds": 30, "channels": { "comments": { "v": 1731012399999, "events": [ { "postId": 14 } ], "reset": false } } }
	        { "on": false } when Live Updates is off in Blog Options - the browser stops asking.
	A channel this visitor may not read (Pulse.cfc canRead) is left out of the answer.
--->
<cfscript>
	pulseAnswer = { "on": false };
	try {
		pulseSettings = application.blog.visitors.getLiveUpdates();
		if (pulseSettings.on) {
			pulseSince = {};
			// At most 10 channels, each name letters, digits, colons, dashes and underscores.
			cfloop(list=left(URL.c ?: "", 600), index="pulseItem") {
				pulseName = reReplace(listDeleteAt(pulseItem, listLen(pulseItem, ":"), ":"), "[^A-Za-z0-9:_\-]", "", "all");
				pulseSeen = listLast(pulseItem, ":");
				if (listLen(pulseItem, ":") gt 1 and len(pulseName) and len(pulseName) le 60 and structCount(pulseSince) lt 10) {
					pulseSince[pulseName] = isNumeric(pulseSeen) ? pulseSeen : 0;
				}
			}
			// Errors counted during the last 5 minutes are told to admins now, rather than at the next error (blog.cfc, 2026-11-16).
			if (structKeyExists(pulseSince, "admin:activity")) {
				try {
					application.blog.visitors.flushErrorNotice();
				} catch (any cfcatch) {
				}
			}
			pulseAnswer = { "on": true, "seconds": pulseSettings.seconds, "channels": application.blog.getPulse().read(pulseSince) };
		}
	} catch (any cfcatch) {
		// Never an error page: the browser just tries again later.
		pulseAnswer = { "on": true, "seconds": 60, "channels": {} };
	}
	cfheader(name="Cache-Control", value="no-store");
	cfcontent(reset="true", type="application/json; charset=utf-8");
</cfscript><cfoutput>#serializeJSON(pulseAnswer)#</cfoutput>
