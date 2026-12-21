<cfsilent>
<cfscript>
	qs = cgi.query_string;
	qs = reReplace(qs, "logout=[^&]+", "");
	// Include our string utils object to trim strings
	StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
</cfscript>
</cfsilent>
<!---application.Udf.isLoggedIn():<cfoutput>#application.Udf.isLoggedIn()#</cfoutput>--->
	
<div id="pagePanel" class="panel">
				
	<h4 class="topContent">
		Login
	</h4>

	<p class="bottomContent">

	<!--- Submit the form to the admin home page. --->
	<form id="adminLogin" name="adminLogin" action="<cfoutput>#application.baseUrl#</cfoutput>/admin/index.cfm?<cfoutput>#qs#</cfoutput>" method="post" enctype="multipart/form-data">
			<!--- Copy additional fields. The user may have been logged out before they clicked on submit (on any of the admin forms). --->
			<cfloop item="field" collection="#form#">
			<!--- Check to see if an enclosure image was made (while on the create or edit post page). --->
			<cfif field is "enclosure" and len(trim(form.enclosure))>
				<input type="hidden" name="enclosureerror" value="true">
			<cfelseif not listFindNoCase("username,password,twoStepCode,twoStepCancel,twoStepRemember,twoStepSetupCode,twoStepContinue,login", field) and isSimpleValue(form[field])>
				<input type="hidden" name="<cfoutput>#field#</cfoutput>" value="<cfoutput>#encodeForHTMLAttribute(form[field])#</cfoutput>">
			</cfif>
		</cfloop>

		<!--- Two-step sign-in (2026-11-15, models/TwoStep.cfc): the password was right, now the code from their app (stage code).
		Step 3 (2026-11-16): when the blog requires it and they haven't set it up, they set it up here first (stage setup), then see
		their recovery codes once (stage codes), then they're signed in. --->
		<cfscript>
			loginStage = "";
			loginDeviceDays = 30;
			try {
				if (not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "keyedHash")) {
					application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
				}
				loginTwoStep = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.TwoStep" : "models.TwoStep").init(application.signIn);
				loginStage = loginTwoStep.pendingStage();
				loginDeviceDays = loginTwoStep.deviceDays();
			} catch (any cfcatch) {
			}
			loginCodeStep = loginStage eq "code";
			// Passkeys (2026-11-19, step 9): the code step can take a passkey instead of a code; someone with only a passkey gets no code box.
			loginHasCode = true;
			loginHasPasskey = false;
			if (loginCodeStep) {
				try {
					loginHasCode = loginTwoStep.pendingHasCode();
					loginHasPasskey = loginTwoStep.pendingHasPasskey();
				} catch (any cfcatch) {
					loginHasCode = true;
				}
			}
			loginCodeMessage = (structKeyExists(request, "twoStepResult") and not request.twoStepResult.success) ? request.twoStepResult.message : "";
		</cfscript>
		<cfif loginStage eq "setup">
		<cfset loginSetup = loginTwoStep.getPendingSetup()>
		<table class="k-content" width="100%" cellpadding="3" cellspacing="0">
			<tr>
				<td></td>
				<td align="left">This blog requires two-step sign-in for you: after your password, a 6-digit code from an authenticator app
					on your phone, such as Google Authenticator, Microsoft Authenticator or 1Password. It takes a minute to set up.</td>
			</tr>
			<cfif len(loginCodeMessage)>
			<tr>
				<td></td>
				<td align="left"><strong><cfoutput>#encodeForHtml(loginCodeMessage)#</cfoutput></strong></td>
			</tr>
			</cfif>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			<tr>
				<td align="right" valign="top" width="30%">1.</td>
				<td align="left" width="*">On your authenticator app, add an account, then scan this code from inside the app.
					Don't use your phone's camera: it may open a different app, such as a password manager.
					<div><div id="twoStepQr" style="background: #fff; display: inline-block; padding: 8px; margin: 8px 0; line-height: 0;"></div></div>
					<div>Can't scan it? Type in this key instead: <strong style="letter-spacing: 1px;"><cfoutput>#encodeForHtml(loginSetup.key)#</cfoutput></strong></div>
				</td>
			</tr>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			<tr height="30px">
				<td align="right"><label for="twoStepSetupCode">2. Code:</label></td>
				<td align="left"><input id="twoStepSetupCode" name="twoStepSetupCode" class="k-textbox" style="width: 150px; letter-spacing: 2px;" inputmode="numeric" autocomplete="one-time-code" maxlength="10" required autofocus />
					<span class="k-form-hint">The 6-digit code your authenticator app shows.</span></td>
			</tr>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			<tr>
				<td></td>
				<td><input type="submit" id="login" name="login" value="Turn on" class="k-button k-primary" style="width: <cfif session.isMobile>115px<cfelse>85px</cfif>" />
					<input type="submit" name="twoStepCancel" value="Start over" class="k-button" formnovalidate /></td>
			</tr>
		</table>
		<!--- The QR code is drawn here in the browser: the key never goes to an outside service. --->
		<script src="<cfoutput>#application.baseUrl#</cfoutput>/assets/libs/qrcode-generator/qrcode.js"></script>
		<script>
			(function () {
				var qr = qrcode(0, "M");
				qr.addData("<cfoutput>#encodeForJavaScript(loginSetup.uri)#</cfoutput>");
				qr.make();
				document.getElementById("twoStepQr").innerHTML = qr.createSvgTag({ cellSize: 4, margin: 2 });
			})();
		</script>
		<cfelseif loginStage eq "codes">
		<cfset loginCodes = loginTwoStep.getPendingRecoveryCodes()>
		<table class="k-content" width="100%" cellpadding="3" cellspacing="0">
			<tr>
				<td></td>
				<td align="left"><strong>Two-step sign-in is on.</strong> These are your recovery codes. If you lose your phone, each one signs you
					in once in place of a code from your authenticator app. Keep them somewhere safe away from your phone, such as a password
					manager or a printed copy. They won't be shown again.</td>
			</tr>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			<tr>
				<td align="right" valign="top" width="30%">Recovery codes:</td>
				<td align="left" width="*">
					<div id="twoStepCodeList" style="font-family: monospace; font-size: 1.1em; letter-spacing: 1px; margin: 4px 0 10px 0; display: grid; grid-template-columns: repeat(2, max-content); column-gap: 40px; row-gap: 4px;"><cfloop array="#loginCodes#" index="loginOneCode"><div><cfoutput>#encodeForHtml(loginOneCode)#</cfoutput></div></cfloop></div>
					<button type="button" id="twoStepCopyCodes" class="k-button">Copy</button> <span id="twoStepCopyMessage"></span>
				</td>
			</tr>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			<tr>
				<td></td>
				<td><input type="submit" id="login" name="twoStepContinue" value="I've saved them, continue" class="k-button k-primary" /></td>
			</tr>
		</table>
		<script>
			document.getElementById("twoStepCopyCodes").addEventListener("click", function () {
				var text = <cfoutput>#serializeJSON(arrayToList(loginCodes, chr(10)))#</cfoutput>;
				var note = document.getElementById("twoStepCopyMessage");
				if (navigator.clipboard && window.isSecureContext) {
					navigator.clipboard.writeText(text).then(function () { note.textContent = "Copied."; }, function () { note.textContent = "Couldn't copy. Select them and copy instead."; });
				} else {
					note.textContent = "Couldn't copy here. Select them and copy instead.";
				}
			});
		</script>
		<cfelseif loginCodeStep>
		<!--- Passkey first (2026-12-16): someone with a passkey gets the passkey prompt straight away, as Google, GitHub and Microsoft
		do, on a card with one big passkey button. Cancelling the prompt or a passkey that doesn't work keeps the card, with a message
		and "Retry passkey". "More options" offers the authenticator app and a recovery code, which open the code box. After a wrong
		code the page opens on the code box. Without JavaScript, or in a browser that can't use passkeys, the code box shows as before. --->
		<cfset loginPasskeyFirst = loginHasPasskey and loginHasCode and not len(loginCodeMessage)>
		<style>
			#twoStepForm .twoStepCard { max-width: 380px; }
			#twoStepForm .twoStepCard .k-button { display: block; width: 100%; box-sizing: border-box; margin: 0 0 10px 0; padding: 9px 12px; font-size: 1.05em; }
			#twoStepForm .twoStepCard .twoStepBig { padding: 12px; font-weight: bold; }
			#twoStepForm .twoStepAlert { display: flex; align-items: center; gap: 10px; margin: 0 0 12px 0; padding: 10px 12px; border-radius: 4px;
				border: 1px solid rgba(205, 45, 60, .45); background: rgba(205, 45, 60, .09); }
			#twoStepForm .twoStepAlert:empty { display: none; }
			#twoStepForm .twoStepAlert::before { content: "!"; flex: none; width: 20px; height: 20px; line-height: 20px; text-align: center; border-radius: 50%;
				background: #cd2d3c; color: #fff; font-weight: bold; font-size: 14px; }
			#twoStepForm .twoStepOptions { border-top: 1px solid rgba(128, 128, 128, .35); margin-top: 6px; padding-top: 16px; }
			#twoStepForm .twoStepIntro { margin: 0 0 12px 0; }
		</style>
		<cfif loginPasskeyFirst><noscript><style>#twoStepForm .twoStepPasskeyOnly { display: none !important; } #twoStepForm tr.twoStepCodeOnly { display: table-row !important; } #twoStepForm input.twoStepCodeOnly { display: inline-block !important; }</style></noscript></cfif>
		<table id="twoStepForm" class="k-content" width="100%" cellpadding="3" cellspacing="0">
			<cfif loginHasPasskey>
			<tr<cfif loginHasCode> class="twoStepPasskeyOnly"<cfif not loginPasskeyFirst> style="display: none;"</cfif></cfif>>
				<td width="30%"></td>
				<td align="left" width="*"><div class="twoStepCard">
					<div class="twoStepIntro">Sign in with your passkey: your fingerprint, face, PIN or phone unlock.</div>
					<div id="twoStepPasskeyMessage" class="twoStepAlert" role="alert"></div>
					<button type="button" id="twoStepPasskey" class="k-button k-primary twoStepBig">Use your passkey</button>
					<cfif loginHasCode>
					<button type="button" id="twoStepMore" class="k-button" aria-expanded="false" aria-controls="twoStepOptions">More options <span id="twoStepMoreArrow">&#9662;</span></button>
					<div id="twoStepOptions" class="twoStepOptions" style="display: none;">
						<button type="button" id="twoStepUseApp" class="k-button">Authenticator app</button>
						<button type="button" id="twoStepUseRecovery" class="k-button">Recovery code</button>
					</div>
					</cfif>
				</div></td>
			</tr>
			</cfif>
			<cfif loginHasCode>
			<tr class="twoStepCodeOnly"<cfif loginPasskeyFirst> style="display: none;"</cfif>>
				<td></td>
				<td align="left" id="twoStepCodeIntro">Open the authenticator app on your phone and type in the 6-digit code it shows for this blog.
					Lost your phone? Type in one of your recovery codes instead.<cfif loginHasPasskey> Or use your passkey.</cfif></td>
			</tr>
			<cfif len(loginCodeMessage)>
			<tr class="twoStepCodeOnly">
				<td></td>
				<td align="left"><strong><cfoutput>#encodeForHtml(loginCodeMessage)#</cfoutput></strong></td>
			</tr>
			</cfif>
			<tr height="30px" class="twoStepCodeOnly"<cfif loginPasskeyFirst> style="display: none;"</cfif>>
				<td align="right" width="30%"><label for="twoStepCode" id="twoStepCodeLabel">Code:</label></td>
				<td align="left" width="*"><input id="twoStepCode" name="twoStepCode" class="k-textbox" style="width: 150px; letter-spacing: 2px;" inputmode="numeric" autocomplete="one-time-code" maxlength="12"<cfif not loginPasskeyFirst> required autofocus</cfif> /></td>
			</tr>
			<cfif loginHasPasskey>
			<tr class="twoStepCodeOnly twoStepScriptOnly"<cfif loginPasskeyFirst> style="display: none;"</cfif>>
				<td></td>
				<td align="left"><button type="button" id="twoStepBackToPasskey" class="k-button">Use a passkey instead</button></td>
			</tr>
			</cfif>
			</cfif>
			<cfif not loginHasCode and len(loginCodeMessage)>
			<tr>
				<td></td>
				<td align="left"><strong><cfoutput>#encodeForHtml(loginCodeMessage)#</cfoutput></strong></td>
			</tr>
			</cfif>
			<cfif loginDeviceDays gt 0>
			<tr>
				<td></td>
				<td align="left"><label><input type="checkbox" name="twoStepRemember" value="1" /> Don't ask again on this device for <cfoutput>#loginDeviceDays#</cfoutput> days</label></td>
			</tr>
			</cfif>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			<tr>
				<td></td>
				<td><cfif loginHasCode><input type="submit" id="login" name="login" value="Sign in" class="k-button k-primary twoStepCodeOnly" style="width: <cfif session.isMobile>115px<cfelse>85px</cfif>;<cfif loginPasskeyFirst> display: none;</cfif>" /></cfif>
					<input type="submit" name="twoStepCancel" value="Start over" class="k-button" formnovalidate /></td>
			</tr>
		</table>
		<cfif loginHasPasskey>
		<noscript><style>#twoStepForm tr.twoStepScriptOnly { display: none !important; }</style></noscript>
		<script>
			(function () {
				var button = document.getElementById("twoStepPasskey");
				var note = document.getElementById("twoStepPasskeyMessage");
				var hasCode = <cfoutput>#loginHasCode ? "true" : "false"#</cfoutput>;
				var passkeyFirst = <cfoutput>#loginPasskeyFirst ? "true" : "false"#</cfoutput>;
				var proxy = "<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=";
				var form = document.getElementById("twoStepForm");
				function byId(id) { return document.getElementById(id); }
				function fromB64url(v) { var s = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) { s += "="; } var b = atob(s), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
				function toB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
				function post(method, data) { return fetch(proxy + method, { method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams(data) }).then(function (r) { return r.json(); }); }
				function setAll(selector, display) { var list = form.querySelectorAll(selector); for (var i = 0; i < list.length; i++) { list[i].style.display = display; } }
				// The passkey card, or the code box (kind "app", "recovery", or "" for the text that covers both).
				function showPasskey() { setAll(".twoStepCodeOnly", "none"); setAll(".twoStepPasskeyOnly", ""); var input = byId("twoStepCode"); if (input) { input.required = false; } }
				function showCode(kind) {
					if (!hasCode) { return; }
					setAll(".twoStepPasskeyOnly", "none"); setAll(".twoStepCodeOnly", "");
					var input = byId("twoStepCode"), intro = byId("twoStepCodeIntro"), label = byId("twoStepCodeLabel");
					if (kind === "app") {
						intro.textContent = "Open the authenticator app on your phone and type in the 6-digit code it shows for this blog.";
						label.textContent = "Code:"; input.setAttribute("inputmode", "numeric"); input.setAttribute("autocomplete", "one-time-code");
					} else if (kind === "recovery") {
						intro.textContent = "Type in one of your recovery codes. Each one signs you in once.";
						label.textContent = "Recovery code:"; input.setAttribute("inputmode", "text"); input.setAttribute("autocomplete", "off");
					}
					input.required = true; input.focus();
				}
				function toggleMore(open) {
					var more = byId("twoStepMore"); if (!more) { return; }
					byId("twoStepOptions").style.display = open ? "" : "none";
					more.setAttribute("aria-expanded", open ? "true" : "false");
					byId("twoStepMoreArrow").innerHTML = open ? "&#9652;" : "&#9662;";
				}
				if (!window.PublicKeyCredential || !navigator.credentials) {
					button.disabled = true; note.textContent = "This browser can't use passkeys."; showCode(""); return;
				}
				if (byId("twoStepMore")) {
					byId("twoStepMore").addEventListener("click", function () { toggleMore(byId("twoStepOptions").style.display === "none"); });
					byId("twoStepUseApp").addEventListener("click", function () { showCode("app"); });
					byId("twoStepUseRecovery").addEventListener("click", function () { showCode("recovery"); });
				}
				if (byId("twoStepBackToPasskey")) { byId("twoStepBackToPasskey").addEventListener("click", function () { showPasskey(); toggleMore(false); usePasskey(false); }); }
				function failed(message) { note.textContent = message; button.textContent = "Retry passkey"; button.disabled = false; }
				function usePasskey(automatic) {
					var started = Date.now();
					button.disabled = true; note.textContent = ""; button.textContent = "Waiting for your passkey...";
					post("adminPasskeyPendingOptions", {}).then(function (r) {
						if (!r || !r.success) { throw new Error((r && r.message) || "That took too long. Please sign in again."); }
						var o = r.options;
						started = Date.now();
						return navigator.credentials.get({ publicKey: { challenge: fromB64url(o.challenge), rpId: o.rpId, timeout: o.timeout, userVerification: "preferred",
							allowCredentials: (o.allowCredentials || []).map(function (id) { return { type: "public-key", id: fromB64url(id) }; }) } });
					}).then(function (cred) {
						var remember = document.querySelector("input[name=twoStepRemember]");
						return post("adminPasskeyPendingFinish", { remember: remember && remember.checked ? "true" : "false", credential: JSON.stringify({
							id: cred.id, clientDataJSON: toB64url(cred.response.clientDataJSON), authenticatorData: toB64url(cred.response.authenticatorData), signature: toB64url(cred.response.signature) }) });
					}).then(function (r) {
						if (r && r.success) { button.textContent = "Signing you in..."; window.location.href = "<cfoutput>#application.baseUrl#</cfoutput>/admin/"; return; }
						failed((r && r.message) || "That passkey couldn't sign you in.");
					}).catch(function (e) {
						var cancelled = e && e.name === "NotAllowedError";
						// A browser that won't open the prompt without a click (some Safari versions) refuses at once: that isn't a
						// failure, the button is there to click.
						if (automatic && cancelled && Date.now() - started < 1000) { button.textContent = "Use your passkey"; button.disabled = false; return; }
						failed(cancelled ? "The passkey wasn't used: it was cancelled, or took too long." : ((e && e.message) || "The passkey didn't work."));
					});
				}
				button.addEventListener("click", function () { usePasskey(false); });
				if (passkeyFirst || !hasCode) {
					// Browsers open the passkey prompt only for the tab in front: wait for it if this one isn't.
					if (document.hasFocus()) { usePasskey(true); }
					else { window.addEventListener("focus", function once() { window.removeEventListener("focus", once); usePasskey(true); }); }
				}
			})();
		</script>
		</cfif>
		<cfelse>
		<table class="k-content" width="100%" cellpadding="3" cellspacing="0">
			<cfif len(loginCodeMessage)>
			<tr>
				<td></td>
				<td align="left"><strong><cfoutput>#encodeForHtml(loginCodeMessage)#</cfoutput></strong></td>
			</tr>
			</cfif>
			<tr height="30px">
				<td align="right" width="30%"><label for="userName">User Name:</label></td>
				<td align="left"  width="*"><input id="userName" name="userName" class="k-textbox" style="width:<cfif session.isMobile>85%<cfelse>350px;</cfif>" autocomplete="username" required data-required-msg="Enter User Name." /></td>
			</tr>
			<tr height="30%">
				<td align="right">Password:</td>
				<td align="left">
					<input type="password" id="password" name="password" class="k-textbox" style="width:<cfif session.isMobile>85%<cfelse>350px;</cfif>" autocomplete="current-password" required data-required-msg="Enter Pasword."/>
				</td>
			</tr>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			<tr>
				<td></td>
				<td><input type="submit" id="login" name="login" value="Submit" class="k-button k-primary" style="width: <cfif session.isMobile>115px<cfelse>85px</cfif>" /></td>
			</tr>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			<!--- Windows sign-in (2026-11-14): the same link as the pop-up sign-in (admin/adminInterface/ajaxLogin.cfm), when it is turned on in Sign-in Options. --->
			<cfscript>
				loginWindowsOn = false;
				try {
					if (not structKeyExists(application, "signIn")) {
						application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
					}
					loginWindowsOn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.WindowsSignIn" : "models.WindowsSignIn").init(application.signIn).isEnabled();
				} catch (any cfcatch) {
				}
			</cfscript>
			<cfif loginWindowsOn>
			<tr>
				<td></td>
				<td><span class="k-form-hint windowsSignInHint"><span>On your organization's network? <a href="<cfoutput>#encodeForHtmlAttribute(application.baseUrl & '/signin/windows/')#</cfoutput>">Sign in with your Windows account</a>.</span></span></td>
			</tr>
			<tr>
				<td class="border" colspan="2"></td>
			</tr>
			</cfif>
		</table>
		</cfif><!---<cfif loginStage eq "setup">--->
		</form>

	</p><!---<p class="bottomContent">--->

</div><!---<div id="adminPanel" class="panel">--->
	
<!---//*****************************************************************************************
			New user setup and password change (note: this needs to be put at the end of the page with an abort)
//******************************************************************************************--->

<!--- Handles new users that are required to change their password when first logging in. --->
<cfif structKeyExists(URL, "pkey")>

	<!--- Verify that the password is correct in the link. don't  use the ukey as it won't work. --->
	<cfscript>
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				UserName as UserName,
				Password as Password
				)
				FROM Users as Users
				WHERE 0=0
				AND Password = ");
			cfqueryparam(cfsqltype="cf_sql_varchar", value=StringUtilsObj.trimStr(URL.pkey), maxlength="175");
			writeOutput(" AND Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
	</cfscript>
	<!---<cfdump var="#Data#">--->
		
	<!--- Ask the user to change the password. Note: were sending in the password as the optArgs instead of the user name in order to prevent any hacking. The userName is much easier to guess than a long salted and enrypted password. I don't know of any way to hack the URL sent to Kendo window that is hardcoded, but that you never know... --->	
	<!--- Note: the newUser is appended to the URL.otherArgs as true. --->
	<cfif arrayLen(Data)>
		<!--- Open up the profile --->
		<script type="<cfoutput>#scriptTypeString#</cfoutput>">
			<!--- The invite key goes along as otherArgs1 (2026-10-14), see includes/windows/adminInterface.cfm. --->
			createAdminInterfaceWindow(11, <cfoutput>'#encodeForJavaScript(Data[1]["UserName"])#'</cfoutput>, true, <cfoutput>'#encodeForJavaScript(encodeForURL(StringUtilsObj.trimStr(URL.pkey)))#'</cfoutput>);
		</script>
	</cfif>
	<cfabort>
</cfif>