	<!--- Windows sign-in (2026-11-13, Sign-in Options window 127): a link under the button when it is turned on. --->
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
	<form id="ajaxLogin" name="ajaxLogin">
	<!--- Pass the csrfToken --->
	<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>" />
	<!--- Block look (2026-10-15): see table.adminBlocks in includes/templates/blogContentCss.cfm. --->
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<cfoutput>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<cfif session.isMobile>
	  <tr>
		<td colspan="2" class="#blockClass#"><label for="userName">User Name</label></td>
	  </tr>
	  <tr>
		<td colspan="2" class="#blockClass#">
			<input type="text" id="userName" name="userName" value="" class="k-textbox" required style="width: 95%" />
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td colspan="2" class="#blockClass#"><label for="password">Password</label></td>
	  </tr>
	  <tr>
		<td colspan="2" class="#blockClass#">
			<input type="password" id="password" name="password" value="" class="k-textbox" style="width: 95%" />
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td colspan="2" class="#blockClass#">
			<button id="loginButton" name="loginButton" class="k-button k-primary" type="button">Submit</button>
			<cfif loginWindowsOn><span class="k-form-hint windowsSignInHint"><span><a href="#encodeForHtmlAttribute(application.baseUrl & '/signin/windows/')#">Sign in with your Windows account</a></span></span></cfif>
		</td>
	  </tr>
	<!--- Desktop --->
	<cfelse>
	  <tr>
		<td class="#blockClass#" align="right"><label for="userName">User Name:</label></td>
		<td class="#blockClass#">
			<input type="text" id="userName" name="userName" value="" class="k-textbox" style="width: 50%" />
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td class="#blockClass#" align="right"><label for="password">Password:</label></td>
		<td class="#blockClass#">
			<input type="password" id="password" name="password" value="" class="k-textbox" style="width: 50%" />
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#">
			<button id="loginButton" name="loginButton" class="k-button k-primary" type="button">Submit</button>
		</td>
	  </tr>
	  <cfif loginWindowsOn>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><span class="k-form-hint windowsSignInHint"><span><a href="#encodeForHtmlAttribute(application.baseUrl & '/signin/windows/')#">Sign in with your Windows account</a></span></span></td>
	  </tr>
	  </cfif>
	</cfif><!---<cfif session.isMobile>--->
	</table>
	<!--- Two-step sign-in (2026-11-15, models/TwoStep.cfc): the device days for the window's second step. --->
	<cfscript>
		blockClass = HtmlUtilsObj.getKendoClass('');
		// How long Don't ask again on this device lasts (Sign-in Options, 2026-11-16); 0 hides it.
		ajaxDeviceDays = 30;
		try {
			if (not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "keyedHash")) {
				application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
			}
			ajaxDeviceDays = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.TwoStep" : "models.TwoStep").init(application.signIn).deviceDays();
		} catch (any cfcatch) {
		}
	</cfscript>
	<!--- Two-step sign-in (2026-11-15, models/TwoStep.cfc): shown instead of the table above once the password is right.
	Passkeys (2026-12-16): someone with a passkey gets the passkey card, as on the sign-in page (includes/templates/login.cfm): the
	prompt opens by itself; a cancelled or failed passkey shows a message and "Retry passkey"; "More options" opens "Authenticator app"
	and "Recovery code", which show the code box. Someone with only an authenticator app gets the code box straight away. --->
	<table id="twoStepTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed; display: none;">
	<colgroup><col style="width: 20%"><col></colgroup>
	  <tr class="twoStepWinPasskeyRow" style="display: none;">
		<td colspan="2" class="#blockClass#"><div class="twoStepWinCard">
			<div class="twoStepWinIntro">Sign in with your passkey: your fingerprint, face, PIN or phone unlock.</div>
			<div id="twoStepWinMessage" class="twoStepWinAlert" role="alert"></div>
			<button type="button" id="twoStepWinPasskey" class="k-button k-primary twoStepWinBig">Use your passkey</button>
			<div id="twoStepWinMoreBox">
				<button type="button" id="twoStepWinMore" class="k-button" aria-expanded="false" aria-controls="twoStepWinOptions">More options <span id="twoStepWinMoreArrow">&##9662;</span></button>
				<div id="twoStepWinOptions" class="twoStepWinOptions" style="display: none;">
					<button type="button" id="twoStepWinUseApp" class="k-button">Authenticator app</button>
					<button type="button" id="twoStepWinUseRecovery" class="k-button">Recovery code</button>
				</div>
			</div>
		</div></td>
	  </tr>
	  <tr class="twoStepWinCodeRow">
		<td colspan="2" class="#blockClass#" id="twoStepWinCodeIntro">Open the authenticator app on your phone and type in the 6-digit code it shows for this blog.
			Lost your phone? Type in one of your recovery codes instead.</td>
	  </tr>
	  <tr class="blockSpacer twoStepWinCodeRow"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr class="twoStepWinCodeRow">
		<td class="#blockClass#" align="right"><label for="twoStepCode" id="twoStepWinCodeLabel">Code:</label></td>
		<td class="#blockClass#">
			<!--- No name (2026-11-17): the password step sends this whole form to ajaxLogin, and Adobe ColdFusion refused the extra field. The code is sent on its own by postCode(). --->
			<input type="text" id="twoStepCode" value="" class="k-textbox" style="width: 150px; letter-spacing: 2px;" inputmode="numeric" autocomplete="one-time-code" maxlength="12" />
			<div id="twoStepMessage" style="margin-top: 6px; font-weight: bold;"></div>
		</td>
	  </tr>
	  <cfif ajaxDeviceDays gt 0>
	  <tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><label><input type="checkbox" id="twoStepRemember" /> Don't ask again on this device for #ajaxDeviceDays# days</label></td>
	  </tr>
	  </cfif>
	  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr class="twoStepWinCodeRow">
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><button id="twoStepButton" class="k-button k-primary" type="button">Sign in</button>
			<button id="twoStepWinBackToPasskey" class="k-button" type="button" style="display: none;">Use a passkey instead</button></td>
	  </tr>
	</table>
	</cfoutput>
	</form>
	
	<style>
		/* The passkey card (2026-12-16), as on the sign-in page. */
		#twoStepTable .twoStepWinCard { max-width: 380px; margin: 0 auto; }
		#twoStepTable .twoStepWinCard .k-button { display: block; width: 100%; box-sizing: border-box; margin: 0 0 10px 0; padding: 9px 12px; font-size: 1.05em; }
		#twoStepTable .twoStepWinCard .twoStepWinBig { padding: 12px; font-weight: bold; }
		#twoStepTable .twoStepWinAlert { display: flex; align-items: center; gap: 10px; margin: 0 0 12px 0; padding: 10px 12px; border-radius: 4px;
			border: 1px solid rgba(205, 45, 60, .45); background: rgba(205, 45, 60, .09); }
		#twoStepTable .twoStepWinAlert:empty { display: none; }
		#twoStepTable .twoStepWinAlert::before { content: "!"; flex: none; width: 20px; height: 20px; line-height: 20px; text-align: center; border-radius: 50%;
			background: #cd2d3c; color: #fff; font-weight: bold; font-size: 14px; }
		#twoStepTable .twoStepWinOptions { border-top: 1px solid rgba(128, 128, 128, .35); margin-top: 6px; padding-top: 16px; }
		#twoStepTable .twoStepWinIntro { margin: 0 0 12px 0; }
	</style>
	<script>
		$(document).ready(function() {
			// !!! Note on the validators, all forms need a name attribute, otherwise the positioning of the messages will not work. --->
			var ajaxLoginValidater = $("#ajaxLogin").kendoValidator({
				<!--- Set up custom validation rules --->
				rules: {
					<!--- userName --->
					userName:
					function(input){
						if (input.is("[id='userName']") && $.trim(input.val()).length < 5){
							<!--- Display an error on the page. --->
							input.attr("data-userNameRequired-msg", "The user name must be at least 5 characters");
							<!--- Focus on the current element --->
							$( "#userName" ).focus();
							return false;
						}                                    
						return true;
					},
					<!--- password --->
					password:
					function(input){
						if (input.is("[id='password']") && $.trim(input.val()).length < 5){
							<!--- Display an error on the page. --->
							input.attr("data-userNameRequired-msg", "The password must be at least 7 characters");
							<!--- Focus on the current element --->
							$( "#password" ).focus();
							return false;
						}                                    
						return true;
					},
				}
			}).data("kendoValidator");
		
			<!--- Invoked when the submit button is clicked. Insted of using '$("form").submit(function(event) {' and 'event.preventDefault();', We are using direct binding here to speed up the event. --->
			var ajaxLoginSubmit = $('#loginButton');
			ajaxLoginSubmit.on('click', function(e){      
                e.preventDefault();         
				if (ajaxLoginValidater.validate()) {
					<!--- submit the form. Note: when testing the ui validator, comment out the post line below. It will only validate and not actually do anything when you post. --->
					postCredentials();
				} else {
					$.when(kendo.ui.ExtAlertDialog.show({ title: "There are errors", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", message: "Required fields are missing.", icon: "k-ext-warning" }) // or k-ext-error, k-ext-question
						).done(function () {
						<!--- Do nothing --->
					});
				}
			});
		});//...document.ready
		
		<!--- Post method on the detail form called from the GalleryDetailFormValidator method on the detail page. The action variable will either be 'update' or 'insert'. --->
		function postCredentials(){
			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=ajaxLogin',
				<!--- Serialize the ajaxLogin form. The csrfToken is in the form. --->
				data: $('#ajaxLogin').serialize(),
				dataType: "json",
				success: credentailsResponse, // calls the result function.
				error: function(ErrorMsg) {
					console.log('Error' + ErrorMsg);
				}
			<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
			}).fail(function (jqXHR, textStatus, error) {

				<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the ajaxLogin function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
					).done(function () {
					<!--- Do nothing --->
				});		
			});
		};
		
		<!--- Two-step sign-in (2026-11-15): the code step, in the same window. Passkeys (2026-12-16): the server says which ways this
		person has (ajaxTwoStepMethods); with a passkey the window shows the passkey card and opens the prompt. --->
		var twoStepWin = { hasCode: true, hasPasskey: false, busy: false };
		function twoStepWinShowCode(kind) {
			$("#twoStepTable .twoStepWinPasskeyRow").hide();
			$("#twoStepTable .twoStepWinCodeRow").show();
			$("#twoStepWinBackToPasskey").toggle(twoStepWin.hasPasskey);
			if (kind === "app") {
				$("#twoStepWinCodeIntro").text("Open the authenticator app on your phone and type in the 6-digit code it shows for this blog.");
				$("#twoStepWinCodeLabel").text("Code:"); $("#twoStepCode").attr({ inputmode: "numeric", autocomplete: "one-time-code" });
			} else if (kind === "") {
				$("#twoStepWinCodeIntro").text("Open the authenticator app on your phone and type in the 6-digit code it shows for this blog. Lost your phone? Type in one of your recovery codes instead.");
				$("#twoStepWinCodeLabel").text("Code:"); $("#twoStepCode").attr({ inputmode: "numeric", autocomplete: "one-time-code" });
			} else if (kind === "recovery") {
				$("#twoStepWinCodeIntro").text("Type in one of your recovery codes. Each one signs you in once.");
				$("#twoStepWinCodeLabel").text("Recovery code:"); $("#twoStepCode").attr({ inputmode: "text", autocomplete: "off" });
			}
			$("#twoStepMessage").text("");
			$("#twoStepCode").val("").focus();
		}
		function twoStepWinShowPasskey() {
			$("#twoStepTable .twoStepWinCodeRow").hide();
			$("#twoStepTable .twoStepWinPasskeyRow").show();
			$("#twoStepWinMoreBox").toggle(twoStepWin.hasCode);
			twoStepWinToggleMore(false);
		}
		function twoStepWinToggleMore(open) {
			$("#twoStepWinOptions").toggle(open);
			$("#twoStepWinMore").attr("aria-expanded", open ? "true" : "false");
			$("#twoStepWinMoreArrow").html(open ? "&#9652;" : "&#9662;");
		}
		function showCodeStep() {
			$("#ajaxLogin > table").first().hide();
			$("#twoStepTable").show();
			$("#twoStepWinMessage").text(""); $("#twoStepWinPasskey").text("Use your passkey").prop("disabled", false);
			twoStepWin.hasCode = true; twoStepWin.hasPasskey = false;
			jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=ajaxTwoStepMethods", dataType: "json" })
				.done(function (r) {
					if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
					if (r && r.pending) { twoStepWin.hasCode = !!r.hasCode; twoStepWin.hasPasskey = !!r.hasPasskey; }
				})
				.always(function () {
					var canUse = !!(window.PublicKeyCredential && navigator.credentials);
					if (twoStepWin.hasPasskey && canUse) { twoStepWinShowPasskey(); twoStepWinUsePasskey(true); }
					else if (twoStepWin.hasPasskey && !twoStepWin.hasCode) { twoStepWinShowPasskey(); $("#twoStepWinPasskey").prop("disabled", true); $("#twoStepWinMessage").text("This browser can't use passkeys."); }
					else { twoStepWin.hasPasskey = twoStepWin.hasPasskey && canUse; twoStepWinShowCode(""); }
				});
		}
		function twoStepWinB64(v) { var s = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) { s += "="; } var b = atob(s), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
		function twoStepWinB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
		function twoStepWinPost(method, data) {
			return fetch("<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=" + method, { method: "POST", credentials: "same-origin",
				headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams(data) })
				.then(function (r) { return r.json(); }).then(function (r) { if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } } return r; });
		}
		function twoStepWinFailed(message) {
			twoStepWin.busy = false;
			// The code step ran out or had too many tries: back to the user name and password.
			if (/sign in again/i.test(message)) { backToPassword(message); return; }
			$("#twoStepWinMessage").text(message); $("#twoStepWinPasskey").text("Retry passkey").prop("disabled", false);
		}
		function twoStepWinUsePasskey(automatic) {
			if (twoStepWin.busy) { return; }
			var started = Date.now(), button = $("#twoStepWinPasskey");
			twoStepWin.busy = true; button.prop("disabled", true).text("Waiting for your passkey..."); $("#twoStepWinMessage").text("");
			twoStepWinPost("adminPasskeyPendingOptions", {}).then(function (r) {
				if (!r || !r.success) { throw new Error((r && r.message) || "That took too long. Please sign in again."); }
				var o = r.options;
				started = Date.now();
				return navigator.credentials.get({ publicKey: { challenge: twoStepWinB64(o.challenge), rpId: o.rpId, timeout: o.timeout, userVerification: "preferred",
					allowCredentials: (o.allowCredentials || []).map(function (id) { return { type: "public-key", id: twoStepWinB64(id) }; }) } });
			}).then(function (cred) {
				return twoStepWinPost("adminPasskeyPendingFinish", { remember: $("#twoStepRemember").is(":checked") ? "true" : "false", credential: JSON.stringify({
					id: cred.id, clientDataJSON: twoStepWinB64url(cred.response.clientDataJSON), authenticatorData: twoStepWinB64url(cred.response.authenticatorData), signature: twoStepWinB64url(cred.response.signature) }) });
			}).then(function (r) {
				if (r && r.success) {
					twoStepWin.busy = false;
					jQuery('#loginWindow').kendoWindow('destroy');
					if (typeof window.galaxieSignedBackIn === "function") { window.galaxieSignedBackIn(); }
					return;
				}
				twoStepWinFailed((r && r.message) || "That passkey couldn't sign you in.");
			}).catch(function (e) {
				var cancelled = e && e.name === "NotAllowedError";
				// A browser that won't open the prompt without a click (some Safari versions) refuses at once: the button is there to click.
				if (automatic && cancelled && Date.now() - started < 1000) { twoStepWin.busy = false; button.prop("disabled", false).text("Use your passkey"); return; }
				twoStepWinFailed(cancelled ? "The passkey wasn't used: it was cancelled, or took too long." : ((e && e.message) || "The passkey didn't work."));
			});
		}
		$(document).off(".twoStepWin")
			.on("click.twoStepWin", "#twoStepWinPasskey", function (e) { e.preventDefault(); twoStepWinUsePasskey(false); })
			.on("click.twoStepWin", "#twoStepWinMore", function (e) { e.preventDefault(); twoStepWinToggleMore(!$("#twoStepWinOptions").is(":visible")); })
			.on("click.twoStepWin", "#twoStepWinUseApp", function (e) { e.preventDefault(); twoStepWinShowCode("app"); })
			.on("click.twoStepWin", "#twoStepWinUseRecovery", function (e) { e.preventDefault(); twoStepWinShowCode("recovery"); })
			.on("click.twoStepWin", "#twoStepWinBackToPasskey", function (e) { e.preventDefault(); twoStepWinShowPasskey(); twoStepWinUsePasskey(false); });
		function backToPassword(message) {
			$("#twoStepTable").hide();
			$("#ajaxLogin > table").first().show();
			$("#password").val("");
			if (message) { $.when(kendo.ui.ExtAlertDialog.show({ title: "Please sign in again", message: message, width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-warning" })); }
		}
		function postCode() {
			var code = $.trim($("#twoStepCode").val());
			if (!code) { $("#twoStepMessage").text("Type in the code from your authenticator app."); return; }
			$("#twoStepButton").prop("disabled", true);
			jQuery.ajax({
				type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=ajaxTwoStepCode",
				data: { csrfToken: $("#csrfToken").val(), code: code, remember: $("#twoStepRemember").length > 0 && $("#twoStepRemember").is(":checked") }, dataType: "json",
				success: function (r) {
					$("#twoStepButton").prop("disabled", false);
					if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
					if (r && r.success) {
						jQuery('#loginWindow').kendoWindow('destroy');
						if (typeof window.galaxieSignedBackIn === "function") { window.galaxieSignedBackIn(); }
					} else if (r && r.signInAgain) {
						backToPassword(r.message);
					} else {
						$("#twoStepMessage").text((r && r.message) || "That code doesn't match.");
						$("#twoStepCode").val("").focus();
					}
				},
				error: function () { $("#twoStepButton").prop("disabled", false); $("#twoStepMessage").text("The server could not be reached. Please try again."); }
			});
		}
		<!--- Bound once, however many times the sign-in window opens. --->
		$(document).off(".twoStep").on("click.twoStep", "#twoStepButton", function (e) { e.preventDefault(); postCode(); })
			.on("keydown.twoStep", "#twoStepCode", function (e) { if (e.key === "Enter") { e.preventDefault(); postCode(); } });

		function credentailsResponse(response){
			<!--- The answer (2026-12-20): Lucee sends serializeJSON's text as a JSON string, Adobe ColdFusion sends it as it is, so jQuery
			hands over '"code"' on Lucee and 'code' on ColdFusion. JSON.parse('code') threw, so on ColdFusion the window did nothing after
			a right password whenever a second step was needed. Read both. --->
			if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
			<!--- The password was right and two-step sign-in is on: ask for the code. --->
			if (response === "code") { showCodeStep(); return; }
			<!--- Required (Sign-in Options) but not set up yet (2026-11-16): that's done on the sign-in page, which has room for the QR code. --->
			if (response === "setup") {
				$.when(kendo.ui.ExtYesNoDialog.show({ title: "Set up two-step sign-in",
					message: "This blog now requires two-step sign-in for you. It's set up on the sign-in page, which takes a minute. Go there now? Anything not saved on this page will be lost.",
					icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
					if (answer['button'] === 'Yes') { window.location.href = "<cfoutput>#application.baseUrl#</cfoutput>/admin/"; }
				});
				return;
			}
			<!--- Are the credentials correct? --->
			if (response === true || response === "true"){
				<!--- Close the login window --->
				jQuery('#loginWindow').kendoWindow('destroy');	
				<!--- Signed back in on a page that was already open (2026-10-31): it takes the new session's token and reloads
				admin windows that came up empty (blogJsContent.cfm galaxieSignedBackIn, only on pages drawn while signed in). --->
				if (typeof window.galaxieSignedBackIn === "function") { window.galaxieSignedBackIn(); }
			} else {
				<!--- Alert the user that the login has failed. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Login Failed", message: "Please try again", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-warning" }) // or k-ext-error, k-ext-question
				).done(function () {
					<!--- Do nothing --->
				});
				<!--- Refresh the Kendo window --->
				$("#login").kendoWindow({
					refresh: function() {
						<!--- Do nothing --->
					}//...refresh
				});//...$("#login").kendoWindow({
			}
		}//..if (response){
		
	</script>