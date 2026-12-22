<!--- Where a service sends the blog's owner back after "Connect" in a plugin's settings (2026-12-17, owner: LinkedIn in Post to social
media). This one address is the one registered with the service (PluginContext signInReturnUrl), for every plugin: LinkedIn ignores
the query string of a registered address, so it has to be a page of its own. The admin folder already makes the visitor sign in.

The plugin started the sign-in with plugin.expectSignIn(data), which keeps a random state, the plugin's name and data in this
session for 30 minutes. Here the state that came back is taken (once: a second visit with it finds nothing), the person must still be
someone who may manage plugins, and the plugin's onSignInReturn({ code, error, errorDescription, data }, plugin) does the rest and
answers { success, message, network, account }. The code is never shown or logged.

Connect opens the service in a new tab or window; when this page was opened from the Integrations window it tells that page
(postMessage, same origin only) and closes itself, so the card updates without reloading. --->
<cfsilent>
<cfscript>
	orState = reReplace(toString(url.state ?: ""), "[^a-f0-9]", "", "all");
	orAsk = {};
	orResult = { "success": false, "message": "This sign-in ran out or was already used. Go back to Integrations and press Connect again.", "network": "", "account": "" };
	if (len(orState) eq 64) {
		lock scope="session" type="exclusive" timeout="10" {
			if (structKeyExists(session, "galaxiePluginSignIns") and isStruct(session.galaxiePluginSignIns) and structKeyExists(session.galaxiePluginSignIns, orState)) {
				orAsk = session.galaxiePluginSignIns[orState];
				structDelete(session.galaxiePluginSignIns, orState);
			}
		}
	}
	if (isStruct(orAsk) and not structIsEmpty(orAsk) and dateDiff("n", orAsk.at, now()) le 30) {
		orInstance = application.blog.plugins.getLoaded(orAsk.plugin);
		if (not application.blog.plugins.canManage()) {
			orResult.message = "Only someone who may manage plugins can connect an account.";
		} else if (not isObject(orInstance) or not structKeyExists(orInstance, "onSignInReturn")) {
			orResult.message = "The plugin that asked for this sign-in isn't on any more.";
		} else {
			try {
				orAnswer = orInstance.onSignInReturn({
					"code": left(toString(url.code ?: ""), 2000),
					"error": left(reReplace(toString(url.error ?: ""), "[^A-Za-z0-9_.-]", "", "all"), 100),
					"errorDescription": left(toString(url.error_description ?: ""), 500),
					"data": orAsk.data ?: {}
				}, application.blog.plugins.getContext(orAsk.plugin));
				if (isStruct(orAnswer ?: "")) {
					structAppend(orResult, orAnswer, true);
				}
			} catch (any orError) {
				cflog(file="galaxiePlugins", type="error", text=(request.galaxieLogSite ?: "") & "#orAsk.plugin# onSignInReturn: #orError.message#");
				orResult.message = "The plugin had a problem: " & orError.message;
			}
		}
	}
	orResult.success = isBoolean(orResult.success) and orResult.success;
	orNote = { "galaxieSignIn": { "success": orResult.success, "message": toString(orResult.message), "network": toString(orResult.network ?: ""), "account": toString(orResult.account ?: ""), "expires": toString(orResult.expires ?: "") } };
</cfscript>
</cfsilent>
<!doctype html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<meta name="robots" content="noindex">
	<meta name="referrer" content="no-referrer">
	<title>Connect</title>
	<style>
		body { font-family: Arial, Helvetica, sans-serif; max-width: 560px; margin: 10vh auto; padding: 0 20px; color: #222; line-height: 1.5; }
		h1 { font-size: 24px; }
		.note { padding: 10px 12px; border-left: 4px solid #c41a10; background: #fbeceb; }
		.ok { border-left-color: #37b400; background: #eef8e8; }
		a { color: #0f3d63; }
	</style>
</head>
<body>
<cfoutput>
	<h1>#orResult.success ? "Connected" : "Not connected"#</h1>
	<p class="note<cfif orResult.success> ok</cfif>">#encodeForHtml(orResult.message)#</p>
	<p id="orClose" style="display:none">You can close this tab.</p>
	<p><a href="#application.baseUrl#/admin/">Back to the administration</a></p>
	<script>
		(function () {
			var note = #replace(serializeJSON(orNote), "</", "<\/", "all")#;
			try {
				if (window.opener && window.opener.location.origin === window.location.origin) {
					window.opener.postMessage(note, window.location.origin);
					document.getElementById("orClose").style.display = "block";
					if (note.galaxieSignIn.success) { setTimeout(function () { window.close(); }, 2500); }
				}
			} catch (e) {}
		})();
	</script>
</cfoutput>
</body>
</html>
