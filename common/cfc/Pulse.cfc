/*
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayName="Pulse" output="false" hint="Live updates (2026-11-07, owner: 'another polling function to check for new comments and render the new comments on the front page ... this poll needs to be used for our new notifications in future versions, so the polling needs to be fast and adaptable'). A tiny in-memory change log, by channel. Anything that changes calls touch(channel, data); browsers ask common/services/pulse.cfm every so often what changed since the version they last saw (common/js/galaxiePulse.js). Answering never touches the database or the disk. Used through blog.cfc getPulse()." {

/*
	Channels are plain names. Who may read one is decided here, in canRead():
	  comments         - public: a comment was approved, changed or deleted. data = { postId }.
	  admin:<name>     - signed-in admins only (for the admin notifications to come).
	  member:<id>      - only that signed-in member (for member notifications to come).
	A channel that has never been touched has the version of the moment this log started.

	A version is the time it changed, in milliseconds (always larger than the one before), so it means the same thing to every
	browser. The log is kept in memory only: after a restart it starts again, empty, and a browser that last looked before then
	(or further back than the log reaches) is told to start over ("reset") instead of being sent changes it may have missed.
*/

variables.channels = {};
// When this log started (a restart starts a new, empty one): a browser that last looked before then may have missed changes.
variables.started = createObject("java", "java.lang.System").currentTimeMillis();
// How many changes each channel keeps. A browser further behind than this gets "reset".
variables.keep = 100;

public numeric function touch(required string channel, struct data={}) output="false" hint="Records a change on a channel and returns its new version. data is any small struct that tells a browser what changed (for comments, { postId })." {
	var name = lCase(trim(arguments.channel));
	var entry = "";
	var version = 0;
	if (not len(name)) { return 0; }
	lock name="galaxiePulse_#application.applicationName#" type="exclusive" timeout="5" {
		if (not structKeyExists(variables.channels, name)) {
			variables.channels[name] = { version: 0, events: [] };
		}
		entry = variables.channels[name];
		version = max(nowMs(), entry.version + 1);
		arrayAppend(entry.events, { "v": version, "data": duplicate(arguments.data) });
		if (arrayLen(entry.events) gt variables.keep) {
			arrayDeleteAt(entry.events, 1);
		}
		entry.version = version;
	}
	return version;
}

public struct function read(required struct since hint="{ channel: last version seen }") output="false"
		hint="What changed on each channel since the version the browser last saw: { channel: { v, events: [data...], reset } }. A channel the visitor may not read is left out. since = 0 (first ask) gives the version and no events." {
	var result = {};
	var name = "";
	var seen = 0;
	var entry = "";
	var events = [];
	var one = "";
	lock name="galaxiePulse_#application.applicationName#" type="readonly" timeout="5" {
		for (name in arguments.since) {
			if (canRead(name)) {
				seen = isNumeric(arguments.since[name]) ? arguments.since[name] : 0;
				entry = structKeyExists(variables.channels, lCase(name)) ? variables.channels[lCase(name)] : { version: 0, events: [] };
				events = [];
				if (seen gt 0 and entry.version gt seen and seen ge variables.started) {
					for (one in entry.events) {
						if (one.v gt seen) { arrayAppend(events, one.data); }
					}
				}
				/* Start over when the browser last looked before this log began (a restart), or when more changed since then than
				the log keeps (the oldest kept change is newer than what it saw, and some were dropped). The version goes as text: a 13-digit
				number can come out as 1.7E12 in JSON. */
				result[lCase(name)] = {
					"v": numberFormat(max(entry.version, variables.started), "0"),
					"events": events,
					"reset": seen gt 0 and (seen lt variables.started or (arrayLen(entry.events) ge variables.keep and entry.events[1].v gt seen))
				};
			}
		}
	}
	return result;
}

public boolean function canRead(required string channel) output="false" hint="Whether this visitor may read a channel." {
	var name = lCase(trim(arguments.channel));
	var member = "";
	if (listFind("comments", name)) {
		return true;
	}
	if (left(name, 6) eq "admin:") {
		return application.Udf.isLoggedIn();
	}
	if (left(name, 7) eq "member:" and isNumeric(listLast(name, ":")) and structKeyExists(application, "members")) {
		member = application.members.getCurrentMember();
		return not structIsEmpty(member) and member.memberId eq val(listLast(name, ":"));
	}
	return false;
}

private numeric function nowMs() output="false" {
	return createObject("java", "java.lang.System").currentTimeMillis();
}

}
