<!--- Release approval (2026-12-19, models/services/ReleaseApproval.cfc): the page the owner opens from the email, or from Blog Updates,
to approve or cancel the update the release updater is waiting on, and to hold updates. The admin folder already makes the visitor
sign in. Opening the page changes nothing (email programs open links to check them): Approve and Cancel are buttons, posted with
the CSRF token, and Approve asks for a code or a passkey first. --->
<cfsilent>
<cfparam name="url.id" default="">
<cfset raService = createObject("component", application.modelsComponentPath & ".services.ReleaseApproval").init()>
<cfset raMay = raService.mayApprove()>
<cfset raRequest = raService.pending()>
<cfset raHold = raService.hold()>
<cfset raHasCode = raService.twoStep().isOn(val(session.userId ?: 0))>
<cfset raHasPasskey = raService.twoStep().hasPasskeys(val(session.userId ?: 0))>
<cfset csrfToken = csrfGenerateToken("admin", false)>
</cfsilent>
<!doctype html>
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<meta name="robots" content="noindex">
	<title>Approve an update</title>
	<style>
		body { font-family: Arial, Helvetica, sans-serif; max-width: 600px; margin: 8vh auto; padding: 0 20px; color: #222; line-height: 1.5; }
		h1 { font-size: 24px; }
		h2 { font-size: 18px; margin-top: 28px; }
		button { font-size: 16px; padding: 10px 18px; border-radius: 4px; border: 0; cursor: pointer; margin: 0 8px 8px 0; }
		button[disabled] { opacity: .5; cursor: default; }
		.yes { background: #37b400; color: #fff; }
		.no { background: #c41a10; color: #fff; }
		.plain { background: #e4e4e4; color: #222; }
		.note { padding: 10px 12px; border-left: 4px solid #c41a10; background: #fbeceb; }
		.ok { border-left-color: #37b400; background: #eef8e8; }
		.info { border-left-color: #0f3d63; background: #eaf1f8; }
		table { border-collapse: collapse; margin: 10px 0; }
		td { padding: 3px 14px 3px 0; vertical-align: top; }
		td:first-child { color: #666; }
		input[type=text] { font-size: 18px; padding: 6px 8px; width: 10em; letter-spacing: 2px; }
		a { color: #0f3d63; }
	</style>
</head>
<body>
<cfoutput>
	<h1>Approve an update</h1>
	<cfif not raMay>
		<p class="note">Only someone who may change the blog's server settings (the owner or an Administrator) can answer this. Sign out, then open the link again signed in as one of them.</p>
	<cfelse>
		<cfif not len(raRequest.id) or (len(url.id) and url.id neq raRequest.id)>
			<p class="note info">No update is waiting<cfif len(url.id)> for this link: the updater was stopped, or a newer update replaced it</cfif>.</p>
		<cfelseif raRequest.answered>
			<p class="note info">This update was already <b>#encodeForHtml(raRequest.answer)#</b>.</p>
		<cfelseif not raRequest.waiting>
			<p class="note">The time to answer has run out, so the updater stopped without changing anything. Run it again on the server to ask once more.</p>
		<cfelse>
			<p>The release updater on the server is waiting for your answer. Nothing has been changed yet.</p>
			<table>
				<tr><td>#raRequest.action eq "rollback" ? "Roll back" : "Update"#</td><td>from #encodeForHtml(raRequest.from)# to <b>#encodeForHtml(raRequest.to)#</b></td></tr>
				<tr><td>Commit</td><td>#encodeForHtml(left(raRequest.commit, 12))#</td></tr>
				<tr><td>Files</td><td>#raRequest.written# written, #raRequest.deleted# deleted (the files it replaces are backed up first)</td></tr>
				<tr><td>Database steps</td><td><cfif arrayLen(raRequest.steps)>#encodeForHtml(arrayToList(raRequest.steps, ", "))#, run on the next reinit<cfelse>none</cfif></td></tr>
				<tr><td>Answer by</td><td>#encodeForHtml(replace(replace(raRequest.until, "T", " "), "Z", " UTC"))#</td></tr>
			</table>
			<cfif raRequest.action eq "apply" and raHold.on>
				<p class="note">Updates are on hold, so this one can't be approved until the hold is lifted (below).</p>
			</cfif>
			<div id="raFresh" style="display:none">
				<p><b>Confirm it's you.</b> Approving needs a fresh second step; a remembered device doesn't count.</p>
				<cfif raHasCode><p><label>Code from your authenticator app<br><input type="text" id="raCode" inputmode="numeric" autocomplete="one-time-code" maxlength="12"></label></p></cfif>
				<p>
					<cfif raHasCode><button type="button" class="plain" id="raCodeButton">Confirm with the code</button></cfif>
					<cfif raHasPasskey><button type="button" class="plain" id="raKeyButton">Use a passkey</button></cfif>
				</p>
				<cfif not raHasCode and not raHasPasskey>
					<p class="note">Approving needs two-step sign-in: set up an authenticator app or a passkey in your profile first. You can still cancel.</p>
				</cfif>
			</div>
			<p>
				<button type="button" class="yes" id="raApprove" data-decision="approved">Approve</button>
				<button type="button" class="no" id="raCancel" data-decision="cancelled">Cancel the update</button>
			</p>
			<p>If you didn't start an update, press Cancel, and check who has access to the server.</p>
		</cfif>
		<p id="raResult" class="note" style="display:none"></p>

		<h2>Hold updates</h2>
		<cfif raHold.on>
			<p>Updates are on hold<cfif len(raHold.user)> (#encodeForHtml(raHold.user)#, #encodeForHtml(replace(replace(raHold.at, "T", " "), "Z", " UTC"))#)</cfif>: the updater refuses to apply anything. A rollback still works.</p>
			<p><button type="button" class="plain" id="raHoldOff">Lift the hold</button></p>
		<cfelse>
			<p>Holding stops every update until you lift it here, for example while you're away. A rollback still works.</p>
			<p><button type="button" class="plain" id="raHoldOn">Hold updates</button></p>
		</cfif>
	</cfif>
	<p><a href="#application.baseUrl#/admin/">Back to the administration</a></p>

	<cfif raMay>
	<script>
		(function () {
			var API = "#application.baseUrl#/api/Release.cfc?method=", CSRF = "#csrfToken#", ID = "#encodeForJavaScript(raRequest.id)#", after = null;
			var result = document.getElementById("raResult");
			function show(text, good) { result.style.display = "block"; result.className = good ? "note ok" : "note"; result.textContent = text; }
			function post(method, data) {
				data.csrfToken = CSRF;
				return fetch(API + method, { method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams(data) })
					.then(function (r) { return r.json(); });
			}
			function fromB64url(v) { var s = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) { s += "="; } var b = atob(s), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
			function toB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
			function askFresh(then) { after = then; document.getElementById("raFresh").style.display = "block"; var c = document.getElementById("raCode"); if (c) { c.focus(); } }
			function passed(r) { if (r && r.success) { document.getElementById("raFresh").style.display = "none"; if (after) { after(); } } else { show((r && r.message) || "That didn't work.", false); } }
			function decide(decision, button) {
				button.disabled = true;
				post("decide", { id: ID, decision: decision }).then(function (r) {
					if (r && r.fresh) { button.disabled = false; askFresh(function () { decide(decision, button); }); return; }
					show(r.message, r.success);
					if (r.success) { document.querySelectorAll("##raApprove, ##raCancel").forEach(function (b) { b.disabled = true; }); } else { button.disabled = false; }
				}).catch(function () { show("The server could not be reached.", false); button.disabled = false; });
			}
			function hold(on, button) {
				button.disabled = true;
				post("setHold", { on: on ? "true" : "false" }).then(function (r) {
					if (r && r.fresh) { button.disabled = false; askFresh(function () { hold(on, button); }); return; }
					show(r.message, r.success);
					if (r.success) { setTimeout(function () { location.reload(); }, 1200); } else { button.disabled = false; }
				}).catch(function () { show("The server could not be reached.", false); button.disabled = false; });
			}
			["raApprove", "raCancel"].forEach(function (id) {
				var b = document.getElementById(id);
				if (b) { b.addEventListener("click", function () { decide(b.getAttribute("data-decision"), b); }); }
			});
			var on = document.getElementById("raHoldOn"), off = document.getElementById("raHoldOff");
			if (on) { on.addEventListener("click", function () { hold(true, on); }); }
			if (off) { off.addEventListener("click", function () { hold(false, off); }); }
			var codeButton = document.getElementById("raCodeButton"), codeBox = document.getElementById("raCode"), keyButton = document.getElementById("raKeyButton");
			if (codeButton) { codeButton.addEventListener("click", function () { post("freshCode", { code: codeBox.value }).then(passed); }); }
			if (codeBox) { codeBox.addEventListener("keydown", function (e) { if (e.key === "Enter") { codeButton.click(); } }); }
			if (keyButton) {
				if (!window.PublicKeyCredential) { keyButton.style.display = "none"; }
				keyButton.addEventListener("click", function () {
					post("freshPasskeyOptions", {}).then(function (r) {
						if (!r || !r.success) { throw new Error((r && r.message) || "No passkey."); }
						var o = r.options;
						return navigator.credentials.get({ publicKey: { challenge: fromB64url(o.challenge), rpId: o.rpId, timeout: o.timeout, userVerification: "preferred",
							allowCredentials: (o.allowCredentials || []).map(function (id) { return { type: "public-key", id: fromB64url(id) }; }) } });
					}).then(function (cred) {
						return post("freshPasskey", { credential: JSON.stringify({ id: cred.id, clientDataJSON: toB64url(cred.response.clientDataJSON),
							authenticatorData: toB64url(cred.response.authenticatorData), signature: toB64url(cred.response.signature) }) });
					}).then(passed, function (e) { show(e && e.name === "NotAllowedError" ? "The passkey wasn't used." : ((e && e.message) || "The passkey didn't work."), false); });
				});
			}
		})();
	</script>
	</cfif>
</cfoutput>
</body>
</html>
