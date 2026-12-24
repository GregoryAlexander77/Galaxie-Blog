/*
	The Sites window (151, admin/adminInterface/sites.cfm, multi-site management step 5, 2026-12-22): what it calls. All but
	setEnabled need the feature on (sitesPage=yes in config/galaxie.ini.cfm). Every call needs a signed-in Administrator and the page's CSRF token. See
	models/services/SitesWatch.cfc.
*/
component displayName="Sites" extends="ApiBase" output="false" hint="The status page for many sites (2026-12-22)." {

	private any function watch() output="false" {
		return createObject("component", application.modelsComponentPath & ".services.SitesWatch").init();
	}

	private string function answer(required struct response) output="false" {
		return serializeJSON(arguments.response);
	}

	private string function gate(required string csrfToken, boolean needsOn = true) output="false" hint="Empty when the call may go on, otherwise the answer to send. needsOn=false only for the switch itself." {
		secureFunction("EditServerSetting");
		if (not listFindNoCase(session.roles ?: "", "Administrator")) {
			return answer({ "success": false, "message": "Only an Administrator can use the Sites window." });
		}
		if (arguments.needsOn and not watch().enabled()) {
			return answer({ "success": false, "message": "The Sites window isn't switched on for this blog. Open Sites in Admin, Tools to switch it on." });
		}
		if (not len(arguments.csrfToken) or not verifyCsrfToken(arguments.csrfToken)) {
			return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
		}
		return "";
	}

	remote string function setEnabled(string csrfToken = "", string on = "") returnformat="plain" output="false" hint="Switches the Sites window on (yes) or off (no) for this blog (2026-12-24)." {
		var stop = gate(arguments.csrfToken, false);
		if (len(stop)) { return stop; }
		if (not listFind("yes,no", arguments.on)) {
			return answer({ "success": false, "message": "Say yes or no." });
		}
		return answer(watch().setEnabled(arguments.on eq "yes"));
	}

	remote string function addThisBlog(string csrfToken = "") returnformat="plain" output="false" hint="Puts this blog on its own list, with its name and address (2026-12-24)." {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(watch().addThisBlog());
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

	// Agents and remote jobs (2026-12-22). Applying a build or rolling back on another server needs a fresh second step
	// (a code from the authenticator app or a passkey, TwoStep.cfc purpose "sites"), like approving a release.

	private any function twoStep() output="false" {
		if (not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "setSetting")) {
			application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init();
		}
		return createObject("component", application.modelsComponentPath & ".TwoStep").init(application.signIn);
	}

	remote string function getAgents(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var out = {};
		if (len(stop)) { return stop; }
		out = watch().getAgents();
		out["success"] = true;
		out["hasCode"] = twoStep().isOn(val(session.userId ?: 0));
		out["hasPasskey"] = twoStep().hasPasskeys(val(session.userId ?: 0));
		return answer(out);
	}

	remote string function addAgent(string csrfToken = "", string server = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(watch().addAgent(arguments.server));
	}

	remote string function removeAgent(string csrfToken = "", string id = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(watch().removeAgent(reReplace(arguments.id, "[^a-z0-9]", "", "all")));
	}

	remote string function queueJob(string csrfToken = "", string agentId = "", string site = "", string action = "", string tag = "") returnformat="plain" output="false" hint="check, apply, rollback or promote. All but check need a fresh second step first ({ fresh: true } asks for it)." {
		var stop = gate(arguments.csrfToken);
		var result = {};
		if (len(stop)) { return stop; }
		if (arguments.action neq "check" and not twoStep().isFresh("sites")) {
			return answer({ "success": false, "fresh": true, "message": "Confirm it's you first." });
		}
		result = watch().queueJob(reReplace(arguments.agentId, "[^a-z0-9]", "", "all"), arguments.site, arguments.action, trim(arguments.tag), session.userName ?: "");
		if (result.success and arguments.action neq "check") {
			twoStep().forgetFresh("sites");
		}
		return answer(result);
	}

	remote string function freshCode(string csrfToken = "", string code = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(twoStep().freshWithCode(arguments.code, "sites"));
	}

	remote string function freshPasskeyOptions(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var options = {};
		if (len(stop)) { return stop; }
		options = twoStep().freshPasskeyOptions();
		return answer({ "success": not structIsEmpty(options), "options": options, "message": structIsEmpty(options) ? "You have no passkey. Use a code from your authenticator app." : "" });
	}

	remote string function freshPasskey(string csrfToken = "", string credential = "{}") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var data = {};
		if (len(stop)) { return stop; }
		try { data = deserializeJSON(arguments.credential); } catch (any parseError) { data = {}; }
		return answer(twoStep().freshWithPasskey(isStruct(data) ? data : {}, "sites"));
	}

	remote string function setReleasesUrl(string csrfToken = "", string url = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(watch().setReleasesUrl(arguments.url));
	}

}
