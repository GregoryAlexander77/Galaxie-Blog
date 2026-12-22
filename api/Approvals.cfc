/*
	Approval requests (2026-12-10): what the admin home's "Waiting for you" calls. The work is in models/services/Approvals.cfc
	(application.blog.approvals). Each function needs a signed-in user and the page's token; who may decide what is checked there,
	with the signed-in user's own capabilities. Answers are JSON made here (returnformat plain), the same on Lucee and Adobe ColdFusion.
*/
component displayName="Approvals" extends="ApiBase" output="false" hint="Approval requests (2026-12-10): the admin home's Waiting for you. Called by the browser." {

	private string function answer(required struct response) output="false" {
		cfheader(name="Cache-Control", value="no-store");
		return serializeJSON(arguments.response);
	}

	private boolean function allowed(required string csrfToken) output="false" {
		return cgi.request_method eq "POST" and application.Udf.isLoggedIn() and len(arguments.csrfToken) and verifyCsrfToken(arguments.csrfToken);
	}

	remote string function getWaiting(string csrfToken = "") returnformat="plain" output="false" hint="The waiting requests the signed-in user may see. { success, requests }." {
		if (not allowed(arguments.csrfToken)) {
			return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
		}
		return answer({ "success": true, "requests": application.blog.approvals.waitingFor(sessionActor()) });
	}

	remote string function decide(string csrfToken = "", numeric requestId = 0, string decision = "", string reason = "") returnformat="plain" output="false" hint="approve or decline one request. { success, message, request }." {
		if (not allowed(arguments.csrfToken)) {
			return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
		}
		if (not listFind("approve,decline", arguments.decision)) {
			return answer({ "success": false, "message": "Approve or decline." });
		}
		local.result = application.blog.approvals.decide(sessionActor(), val(arguments.requestId), arguments.decision eq "approve", left(arguments.reason, 500));
		if (local.result.success) {
			cflog(file="galaxieApi", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName# #arguments.decision eq 'approve' ? 'approved' : 'declined'# approval request #val(arguments.requestId)#: #local.result.request.summary ?: ''#.");
		}
		return answer(local.result);
	}

}
