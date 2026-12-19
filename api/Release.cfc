/*
	Release approval (2026-12-19): what admin window 141 (admin/adminInterface/releaseApproval.cfm) and the admin home call, and the
	one call the release updater makes. Only when releaseUpdater=yes is in config/galaxie.ini.cfm. See
	models/services/ReleaseApproval.cfc. Every call but announce needs a signed-in user with Approve Releases (ApproveReleases, 2026-12-19c) and the page's CSRF
	token; approving and lifting a hold also need a fresh second step (TwoStep.cfc, purpose "release"), unless releaseApprovalRelaxedUntil is in force.
*/
component displayName="Release" extends="ApiBase" output="false" hint="Approving a release from the blog's admin (2026-12-19)." {

	private any function approval() output="false" {
		return createObject("component", application.modelsComponentPath & ".services.ReleaseApproval").init();
	}

	private string function answer(required struct response) output="false" {
		return serializeJSON(arguments.response);
	}

	private string function gate(required string csrfToken) output="false" hint="Empty when the call may go on, otherwise the answer to send." {
		secureFunction("ApproveReleases");
		if (not approval().enabled()) {
			return answer({ "success": false, "message": "Release approval isn't switched on for this blog." });
		}
		if (not len(arguments.csrfToken) or not verifyCsrfToken(arguments.csrfToken)) {
			return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
		}
		return "";
	}

	remote string function getState(string csrfToken = "") returnformat="plain" output="false" hint="The waiting request, the hold, and which second steps the signed-in user has." {
		var stop = gate(arguments.csrfToken);
		var ra = "";
		if (len(stop)) { return stop; }
		ra = approval();
		return answer({
			"success": true, "request": ra.pending(), "hold": ra.hold(), "fresh": ra.relaxed() or ra.twoStep().isFresh("release"), "relaxedUntil": ra.relaxedUntil(),
			"hasCode": ra.twoStep().isOn(val(session.userId ?: 0)), "hasPasskey": ra.twoStep().hasPasskeys(val(session.userId ?: 0))
		});
	}

	remote string function freshCode(string csrfToken = "", string code = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(approval().twoStep().freshWithCode(arguments.code, "release"));
	}

	remote string function freshPasskeyOptions(string csrfToken = "") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var options = {};
		if (len(stop)) { return stop; }
		options = approval().twoStep().freshPasskeyOptions();
		return answer({ "success": not structIsEmpty(options), "options": options, "message": structIsEmpty(options) ? "You have no passkey. Use a code from your authenticator app." : "" });
	}

	remote string function freshPasskey(string csrfToken = "", string credential = "{}") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		var data = {};
		if (len(stop)) { return stop; }
		try { data = deserializeJSON(arguments.credential); } catch (any parseError) { data = {}; }
		return answer(approval().twoStep().freshWithPasskey(isStruct(data) ? data : {}, "release"));
	}

	remote string function decide(string csrfToken = "", string id = "", string decision = "") returnformat="plain" output="false" hint="approved or cancelled." {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(approval().decide(reReplace(arguments.id, "[^a-f0-9]", "", "all"), arguments.decision));
	}

	remote string function setHold(string csrfToken = "", string on = "false") returnformat="plain" output="false" {
		var stop = gate(arguments.csrfToken);
		if (len(stop)) { return stop; }
		return answer(approval().setHold(isBoolean(arguments.on) and arguments.on));
	}

	remote string function announce(string id = "") returnformat="plain" output="false" hint="The updater asks the blog to email the owner about its waiting request. Open to anyone: it only emails the owner, once per request, about a request the server wrote." {
		try {
			approval().announce(reReplace(arguments.id, "[^a-f0-9]", "", "all"));
		} catch (any announceError) {
			cflog(file="galaxieRelease", type="warning", text="announce: #announceError.message#");
		}
		return answer({ "success": true });
	}

}
