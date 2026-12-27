<!--- Approve an update (window 141, 2026-12-19, owner: "I would prefer a popup window in a kendo window"). The release updater on the
server waits for an answer here before it changes any file: models/services/ReleaseApproval.cfc. The admin home opens this window by
itself while an update waits (and with ?approveRelease=1); Blog Updates has a button for it. Approve asks for a
fresh second step (a code from the authenticator app or a passkey); Cancel doesn't. Shown only when releaseUpdater=yes is in
config/galaxie.ini.cfm, to those with Approve Releases (ApproveReleases, 2026-12-19c). While releaseApprovalRelaxedUntil is in force
(ReleaseApproval.cfc relaxedUntil) Approve and lifting a hold need no second step, and this window says so. --->
<cfsilent>
<cfset raService = createObject("component", application.modelsComponentPath & ".services.ReleaseApproval").init()>
<cfset raMay = raService.mayApprove()>
<cfif raMay>
	<cfset raRequest = raService.pending()>
	<cfset raHold = raService.hold()>
	<cfset raRelaxedUntil = raService.relaxedUntil()>
	<cfset raHasCode = raService.twoStep().isOn(val(session.userId ?: 0))>
	<cfset raHasPasskey = raService.twoStep().hasPasskeys(val(session.userId ?: 0))>
</cfif>
</cfsilent>
<style>
	#ra { padding: 14px 20px; line-height: 1.5; }
	#ra table { border-collapse: collapse; margin: 6px 0 12px; }
	#ra td { padding: 3px 16px 3px 0; vertical-align: top; }
	#ra td:first-child { opacity: .7; white-space: nowrap; }
	#ra .raButtons .k-button { margin: 0 8px 8px 0; }
	#ra .k-button i.fontAwesomeIcon { margin-right: 6px; }
	#ra .raCode { font-size: 1.2em; letter-spacing: 2px; width: 10em; }
	#ra .raResult { display: none; }
	#ra h4 { margin: 18px 0 6px; }
	#ra .raSteps { list-style: none; padding: 0; margin: 8px 0 4px; }
	#ra .raSteps li { margin: 2px 0; opacity: .55; }
	#ra .raSteps li.raNow, #ra .raSteps li.raDone { opacity: 1; }
	#ra .raSteps li.raNow { font-weight: bold; }
	#ra .raSteps i { width: 1.4em; }
</style>
<cfoutput>
<div id="ra" data-request="#raMay ? encodeForHtmlAttribute(raRequest.id) : ''#" data-to="#raMay ? encodeForHtmlAttribute(raRequest.to) : ''#">
<cfif not raMay>
	<blockquote class="k-notification-info"><p>Approving updates is for those with Approve Releases (Administrators have it; it can be given to other roles in Roles).</p></blockquote>
<cfelse>
	<cfif len(raRelaxedUntil)>
		<blockquote class="k-notification-error"><p><b>Relaxed until #encodeForHtml(raRelaxedUntil)#:</b> the next approval (or lift of the hold) needs no code or passkey. It is good once. End it sooner on the server with  galaxie-release quick off.</p></blockquote>
	</cfif>
	<cfif not len(raRequest.id)>
		<blockquote class="k-notification-info"><p>No update is waiting for approval.</p></blockquote>
	<cfelseif raRequest.answered>
		<blockquote class="k-notification-info"><p>The last update was #encodeForHtml(raRequest.answer)#.</p></blockquote>
	<cfelseif not raRequest.waiting>
		<blockquote class="k-notification-warning"><p>The time to answer ran out, so the updater stopped without changing anything. Run it again on the server to ask once more.</p></blockquote>
	<cfelse>
		<div class="raAsk">
			<blockquote class="k-notification-warning raState"><p><b>The release updater is waiting for your answer.</b> Nothing has been changed yet.</p></blockquote>
			<table>
				<tr><td>#raRequest.action eq "rollback" ? "Roll back" : "Update"#</td><td>from #encodeForHtml(raRequest.from)# to <b>#encodeForHtml(raRequest.to)#</b></td></tr>
				<tr><td>Commit</td><td>#encodeForHtml(left(raRequest.commit, 12))#</td></tr>
				<tr><td>Files</td><td>#raRequest.written# written, #raRequest.deleted# deleted (what they replace is backed up first)</td></tr>
				<tr><td>Database steps</td><td><cfif arrayLen(raRequest.steps)>#encodeForHtml(arrayToList(raRequest.steps, ", "))#, run on the next reinit<cfelse>none</cfif></td></tr>
				<tr><td>Answer by</td><td class="raUntil" data-left="#val(raRequest.secondsLeft)#">#encodeForHtml(replace(replace(raRequest.until, "T", " "), "Z", " UTC"))#</td></tr>
			</table>
			<cfif raRequest.action eq "apply" and raHold.on>
				<blockquote class="k-notification-error"><p>Updates are on hold, so this one can't be approved until the hold is lifted (below).</p></blockquote>
			</cfif>
			<div class="raFresh" style="display:none">
				<p><b>Confirm it's you.</b> Approving needs a fresh second step; a remembered device doesn't count.</p>
				<cfif raHasCode><p><label>Code from your authenticator app<br><input type="text" class="k-textbox raCode" inputmode="numeric" autocomplete="one-time-code" maxlength="12"></label></p></cfif>
				<p class="raButtons">
					<cfif raHasCode><button type="button" class="k-button raCodeButton">Confirm with the code</button></cfif>
					<cfif raHasPasskey><button type="button" class="k-button raKeyButton"><i class="fontAwesomeIcon fas fa-fingerprint"></i> Use a passkey</button></cfif>
				</p>
				<cfif not raHasCode and not raHasPasskey>
					<blockquote class="k-notification-error"><p>Approving needs two-step sign-in: set up an authenticator app or a passkey in your profile first. You can still cancel.</p></blockquote>
				</cfif>
			</div>
			<p class="raButtons raDecideButtons">
				<button type="button" class="k-button k-primary raDecide" data-decision="approved"><i class="fontAwesomeIcon fas fa-check"></i> Approve</button>
				<button type="button" class="k-button raDecide" data-decision="cancelled"><i class="fontAwesomeIcon fas fa-times"></i> Cancel the update</button>
			</p>
			<p class="raWarnNote" style="opacity: .8">If you didn't start an update, press Cancel, and check who has access to the server.</p>
		</div>
	</cfif>
	<blockquote class="raResult"><p></p></blockquote>

	<h4>Hold updates</h4>
	<cfif raHold.on>
		<p>Updates are on hold<cfif len(raHold.user)> (#encodeForHtml(raHold.user)#, #encodeForHtml(replace(replace(raHold.at, "T", " "), "Z", " UTC"))#)</cfif>: the updater refuses to apply anything. A rollback still works.</p>
		<p class="raButtons"><button type="button" class="k-button raHold" data-on="false">Lift the hold</button></p>
	<cfelse>
		<p>Holding stops every update until you lift it here, for example while you're away. A rollback still works.</p>
		<p class="raButtons"><button type="button" class="k-button raHold" data-on="true">Hold updates</button></p>
	</cfif>
</cfif>
</div>
<cfif raMay>
<script>
	(function () {
		var root = $("##ra"), API = "#application.baseUrl#/api/Release.cfc?method=", CSRF = "#csrfToken#", ID = "#encodeForJavaScript(raRequest.id)#", after = null;
		function show(text, good) { root.find(".raResult").attr("class", "raResult " + (good ? "k-notification-success" : "k-notification-error")).show().find("p").text(text); }
		// A please-wait dialog while the server checks a code or a passkey and writes the answer (owner, 2026-12-19: "a long delay
		// after entering the code ... a please wait window"). The blog's own ExtWaitDialog, as the other admin windows use.
		function busy(message) { try { kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: message, icon: "k-ext-information" }); } catch (e) {} }
		function idle() { try { kendo.ui.ExtWaitDialog.hide(); } catch (e) {} }
		function post(method, data) { return $.ajax({ type: "post", url: API + method, dataType: "json", data: $.extend({ csrfToken: CSRF }, data) }); }
		function fromB64url(v) { var s = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) { s += "="; } var b = atob(s), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
		function toB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
		function askFresh(then) { after = then; root.find(".raFresh").show(); root.find(".raCode").trigger("focus"); }
		function passed(r) { idle(); if (r && r.success) { root.find(".raFresh").hide(); if (after) { after(); } } else { show((r && r.message) || "That didn't work.", false); } }
		function failed() { idle(); show("The server could not be reached.", false); }
		// Once answered, the window says so at the top and the buttons go (2026-12-23, owner: after approving, the top still said
		// "waiting for your answer" with the buttons greyed out, so it looked as if the approval had failed).
		function answered(decision) {
			var state = root.find(".raState");
			clearInterval(leftTimer);
			leftCell.closest("tr").hide();
			root.find(".raDecideButtons, .raWarnNote, .raFresh").hide();
			root.find(".raResult").hide();
			if (decision === "approved") {
				state.attr("class", "k-notification-success raState").find("p").empty()
					.append($("<b>").text("Approved. "))
					.append(document.createTextNode("The window follows the update from here and reloads the admin when it's done."));
				follow();
			} else {
				state.attr("class", "k-notification-info raState").find("p").empty()
					.append($("<b>").text("Cancelled. "))
					.append(document.createTextNode("The updater stops without changing anything."));
			}
		}
		// "Answer by" on the reader's own clock, with the minutes left (2026-12-27; it showed UTC). It counts the seconds the server says are left,
		// so a computer whose clock is off still shows the right number of minutes.
		var leftCell = root.find(".raUntil"), leftEnd = Date.now() + Number(leftCell.attr("data-left")) * 1000, leftTimer = null;
		function showLeft() {
			if (!$.contains(document.documentElement, root[0])) { clearInterval(leftTimer); return; }
			var ms = leftEnd - Date.now(), minutes = Math.ceil(ms / 60000);
			if (ms <= 0) {
				clearInterval(leftTimer);
				leftCell.closest("tr").hide();
				root.find(".raDecideButtons, .raWarnNote, .raFresh, .raResult").hide();
				root.find(".raState p").text("The time to answer ran out, so the updater stopped without changing anything. Run it again on the server to ask once more.");
				return;
			}
			leftCell.text(new Date(leftEnd).toLocaleTimeString([], { hour: "numeric", minute: "2-digit" }) + " (" + (minutes === 1 ? "1 minute" : minutes + " minutes") + " left)");
		}
		if (leftCell.length) { showLeft(); leftTimer = setInterval(showLeft, 5000); }
		/* After Approve (2026-12-23, owner: "Once the update button is pressed, and the approve process finished, can we auto reinit? all
		approvals on this ui should auto init"): the window asks every 2 seconds what the updater has done (Release.cfc getProgress) and
		shows it. The updater reinitializes the blog itself once the files are written; if that hasn't happened 20 seconds after the files
		are written (an older updater, or one run with --no-web), the window reinitializes it, for those who may (EditServerSetting),
		or offers a button. Never before the files are written. When the blog has restarted, the admin reloads, on Blog Updates when the
		database needs updating (that stays its own button: it asks for a backup first). */
		var steps = [["approved", "Approved"], ["writing", "Writing the files (what they replace is backed up first)"], ["restarting", "Restarting the blog"], ["done", "Done"]];
		function stepTo(key) {
			var list = root.find(".raSteps"), reached = true;
			if (!list.length) {
				list = $("<ul class='raSteps'>").insertAfter(root.find(".raState"));
				$.each(steps, function (i, st) { list.append($("<li>").attr("data-step", st[0]).append("<i class='fontAwesomeIcon fas fa-circle'></i>").append(document.createTextNode(st[1]))); });
			}
			list.find("li").each(function () {
				var li = $(this), here = li.attr("data-step") === key;
				li.removeClass("raNow raDone").find("i").attr("class", "fontAwesomeIcon fas fa-circle");
				if (here) { li.addClass(key === "done" ? "raDone" : "raNow").find("i").attr("class", key === "done" ? "fontAwesomeIcon fas fa-check" : "fontAwesomeIcon fas fa-spinner fa-spin"); reached = false; }
				else if (reached) { li.addClass("raDone").find("i").attr("class", "fontAwesomeIcon fas fa-check"); }
			});
		}
		function note(text, good) { show(text, good); }
		function follow() {
			var started = Date.now(), writtenSeen = 0, reinitAsked = false, offered = false, TO = root.attr("data-to") || "";
			stepTo("writing");
			function reinitHere() {
				reinitAsked = true;
				note("The updater hasn't restarted the blog, so this window does it now.", true);
				// ?reinit=1 on this call: Application.cfc reinitializes the blog first (only for EditServerSetting), then the call answers as usual.
				$.ajax({ type: "post", url: API + "getProgress&reinit=1", dataType: "json", timeout: 300000, data: { csrfToken: CSRF, id: ID, to: TO } }).always(function () { setTimeout(ask, 1000); });
			}
			function offer() {
				if (offered) { return; }
				offered = true;
				var link = $("<a class='k-button k-primary'>").attr("href", "#application.baseUrl#/index.cfm?reinit=1").attr("target", "_blank").text("Reinitialize the blog");
				root.find(".raResult").attr("class", "raResult k-notification-warning").show().find("p").empty()
					.append(document.createTextNode("The files are written, but the blog hasn't restarted yet. Someone with the right to change server settings can reinitialize it: "))
					.append(link);
			}
			function finish(r) {
				stepTo("done");
				if (r.checksFailed) {
					note("The update is written and the blog has restarted, but the updater's checks afterwards found a problem. Look at the updater's output on the server; it can go back with  galaxie-release rollback.", false);
					root.find(".raSteps").after($("<p class='raButtons'>").append($("<button type='button' class='k-button'>").text("Reload the admin").on("click", function () { location.href = "#application.baseUrl#/admin/"; })));
					return;
				}
				note(r.dbUpdateNeeded ? "Done. The database needs updating too: the admin reloads and opens Blog Updates." : "Done. The blog is at " + (r.build || TO) + ". The admin reloads now.", true);
				setTimeout(function () { location.href = "#application.baseUrl#/admin/" + (r.dbUpdateNeeded ? "?blogUpdates=1" : ""); }, 2500);
			}
			function ask() {
				if (Date.now() - started > 15 * 60000) { note("The updater hasn't reported back for 15 minutes. Look at its output on the server.", false); return; }
				post("getProgress", { id: ID, to: TO }).then(function (r) {
					if (!r || !r.success) { setTimeout(ask, 3000); return; }
					if (!r.filesWritten) { stepTo("writing"); setTimeout(ask, 2000); return; }
					if (!writtenSeen) { writtenSeen = Date.now(); }
					if (!r.reinitialized) {
						stepTo("restarting");
						if (r.phase === "reinit-failed" || Date.now() - writtenSeen > 20000) {
							if (r.mayReinit && !reinitAsked) { reinitHere(); return; }
							if (!r.mayReinit || Date.now() - writtenSeen > 60000) { offer(); }
						}
						setTimeout(ask, 2000); return;
					}
					if (!r.finished && Date.now() - writtenSeen < 120000) { stepTo("restarting"); setTimeout(ask, 2000); return; }
					finish(r);
				}, function () { setTimeout(ask, 3000); });
			}
			setTimeout(ask, 2000);
		}
		/* The yellow "waiting for your answer" callout goes as soon as Approve or Cancel is pressed (2026-12-24, owner: "when I click
		approve, can you get rid of the yellow callout here?"). While a code or passkey is still to be confirmed, the top says so; if the
		answer doesn't go through, the callout comes back, since nothing has changed. answered() puts the outcome there. */
		var waitingState = root.find(".raState").clone();
		function stateNote(bold, text) {
			root.find(".raState").attr("class", "k-notification-info raState").find("p").empty()
				.append($("<b>").text(bold)).append(document.createTextNode(" " + text));
		}
		function stillWaiting() { root.find(".raState").replaceWith(waitingState.clone()); }
		function decide(decision, button) {
			button.prop("disabled", true);
			stateNote(decision === "approved" ? "Approving..." : "Cancelling...", "Nothing has been changed yet.");
			busy(decision === "approved" ? "Approving the update..." : "Cancelling the update...");
			post("decide", { id: ID, decision: decision }).then(function (r) {
				idle();
				if (r && r.fresh) {
					button.prop("disabled", false);
					stateNote("One more step, below.", "The update isn't " + (decision === "approved" ? "approved" : "cancelled") + " until it's done. Nothing has been changed yet.");
					askFresh(function () { decide(decision, button); });
					return;
				}
				show(r.message, r.success);
				if (r.success) { answered(decision); } else { stillWaiting(); button.prop("disabled", false); }
			}, function () { failed(); stillWaiting(); button.prop("disabled", false); });
		}
		function hold(on, button) {
			button.prop("disabled", true);
			busy(on ? "Holding updates..." : "Lifting the hold...");
			post("setHold", { on: on ? "true" : "false" }).then(function (r) {
				idle();
				if (r && r.fresh) { button.prop("disabled", false); askFresh(function () { hold(on, button); }); return; }
				show(r.message, r.success);
				if (r.success) { button.text(on ? "Lift the hold" : "Hold updates").attr("data-on", on ? "false" : "true"); }
				button.prop("disabled", false);
			}, function () { failed(); button.prop("disabled", false); });
		}
		root.find(".raDecide").on("click", function () { decide($(this).attr("data-decision"), $(this)); });
		root.find(".raHold").on("click", function () { hold($(this).attr("data-on") === "true", $(this)); });
		root.find(".raCodeButton").on("click", function () { busy("Checking the code..."); post("freshCode", { code: root.find(".raCode").val() }).then(passed, failed); });
		root.find(".raCode").on("keydown", function (e) { if (e.key === "Enter") { root.find(".raCodeButton").trigger("click"); } });
		if (!window.PublicKeyCredential) { root.find(".raKeyButton").hide(); }
		root.find(".raKeyButton").on("click", function () {
			post("freshPasskeyOptions", {}).then(function (r) {
				if (!r || !r.success) { throw new Error((r && r.message) || "No passkey."); }
				var o = r.options;
				return navigator.credentials.get({ publicKey: { challenge: fromB64url(o.challenge), rpId: o.rpId, timeout: o.timeout, userVerification: "preferred",
					allowCredentials: (o.allowCredentials || []).map(function (id) { return { type: "public-key", id: fromB64url(id) }; }) } });
			}).then(function (cred) {
				busy("Checking the passkey...");
				return post("freshPasskey", { credential: JSON.stringify({ id: cred.id, clientDataJSON: toB64url(cred.response.clientDataJSON),
					authenticatorData: toB64url(cred.response.authenticatorData), signature: toB64url(cred.response.signature) }) });
			}).then(passed, function (e) { idle(); show(e && e.name === "NotAllowedError" ? "The passkey wasn't used." : ((e && e.message) || "The passkey didn't work."), false); });
		});
	})();
</script>
</cfif>
</cfoutput>
