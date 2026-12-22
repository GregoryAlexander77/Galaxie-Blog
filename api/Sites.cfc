/*
	The Sites window (151, admin/adminInterface/sites.cfm, multi-site management step 5, 2026-12-22): what it calls. Only when
	sitesPage=yes is in config/galaxie.ini.cfm. Every call needs a signed-in Administrator and the page's CSRF token. See
	models/services/SitesWatch.cfc.
*/
component displayName="Sites" extends="ApiBase" output="false" hint="The status page for many sites (2026-12-22)." {

	private any function watch() output="false" {
		return createObject("component", application.modelsComponentPath & ".services.SitesWatch").init();
	}

	private string function answer(required struct response) output="false" {
		return serializeJSON(arguments.response);
	}

	private string function gate(required string csrfToken) output="false" hint="Empty when the call may go on, otherwise the answer to send." {
		secureFunction("EditServerSetting");
		if (not listFindNoCase(session.roles ?: "", "Administrator")) {
			return answer({ "success": false, "message": "Only an Administrator can use the Sites window." });
		}
		if (not watch().enabled()) {
			return answer({ "success": false, "message": "The Sites window isn't switched on for this blog (sitesPage=yes in config/galaxie.ini.cfm)." });
		}
		if (not len(arguments.csrfToken) or not verifyCsrfToken(arguments.csrfToken)) {
			return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
		}
		return "";
	}

	remote string function getState(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var state = {};
		if (len(stop)) { return stop; }
		state = watch().getState();
		state["success"] = true;
		return answer(state);
	}

	remote string function checkNow(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var ran = {};
		if (len(stop)) { return stop; }
		cfsetting(requestTimeout = 600);
		ran = watch().checkAll(true);
		return answer({ "success": true, "message": ran.checked ? "Checked #ran.checked# site#ran.checked eq 1 ? '' : 's'#." : "A check is already running. Try again in a minute." });
	}

	remote string function saveSite(string csrfToken = "", string id = "", string name = "", string url = "", string home = "", string server = "", string channel = "live", string token = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(watch().saveSite(reReplace(arguments.id, "[^a-z0-9]", "", "all"), arguments.name, arguments.url, arguments.home, arguments.server, arguments.channel, arguments.token));
	}

	remote string function removeSite(string csrfToken = "", string id = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(watch().removeSite(reReplace(arguments.id, "[^a-z0-9]", "", "all")));
	}

	remote string function setReleasesUrl(string csrfToken = "", string url = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(watch().setReleasesUrl(arguments.url));
	}

}
