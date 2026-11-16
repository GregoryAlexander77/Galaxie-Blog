<cfsilent>
<cfset qs = cgi.query_string>
<cfset qs = reReplace(qs, "logout=[^&]+", "")>
<!--- Include our string utils object to trim strings --->
<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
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

		<!--- Two-step sign-in (2026-11-15, common/cfc/TwoStep.cfc): the password was right, now the code from their app (stage code).
		Step 3 (2026-11-16): when the blog requires it and they haven't set it up, they set it up here first (stage setup), then see
		their recovery codes once (stage codes), then they're signed in. --->
		<cfset loginStage = "">
		<cfset loginDeviceDays = 30>
		<cftry>
			<cfif not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "keyedHash")><cfset application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.SignIn" : "common.cfc.SignIn").init()></cfif>
			<cfset loginTwoStep = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.TwoStep" : "common.cfc.TwoStep").init(application.signIn)>
			<cfset loginStage = loginTwoStep.pendingStage()>
			<cfset loginDeviceDays = loginTwoStep.deviceDays()>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfset loginCodeStep = loginStage eq "code">
		<cfset loginCodeMessage = (structKeyExists(request, "twoStepResult") and not request.twoStepResult.success) ? request.twoStepResult.message : "">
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
		<script src="<cfoutput>#application.baseUrl#</cfoutput>/common/libs/qrcode-generator/qrcode.js"></script>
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
		<table class="k-content" width="100%" cellpadding="3" cellspacing="0">
			<tr>
				<td></td>
				<td align="left">Open the authenticator app on your phone and type in the 6-digit code it shows for this blog.
					Lost your phone? Type in one of your recovery codes instead.</td>
			</tr>
			<cfif len(loginCodeMessage)>
			<tr>
				<td></td>
				<td align="left"><strong><cfoutput>#encodeForHtml(loginCodeMessage)#</cfoutput></strong></td>
			</tr>
			</cfif>
			<tr height="30px">
				<td align="right" width="30%"><label for="twoStepCode">Code:</label></td>
				<td align="left" width="*"><input id="twoStepCode" name="twoStepCode" class="k-textbox" style="width: 150px; letter-spacing: 2px;" inputmode="numeric" autocomplete="one-time-code" maxlength="12" required autofocus /></td>
			</tr>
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
				<td><input type="submit" id="login" name="login" value="Sign in" class="k-button k-primary" style="width: <cfif session.isMobile>115px<cfelse>85px</cfif>" />
					<input type="submit" name="twoStepCancel" value="Start over" class="k-button" formnovalidate /></td>
			</tr>
		</table>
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
			<cfset loginWindowsOn = false>
			<cftry>
				<cfif not structKeyExists(application, "signIn")><cfset application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.SignIn" : "common.cfc.SignIn").init()></cfif>
				<cfset loginWindowsOn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.WindowsSignIn" : "common.cfc.WindowsSignIn").init(application.signIn).isEnabled()>
				<cfcatch type="any"></cfcatch>
			</cftry>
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
	<cfquery name="Data" dbtype="hql">
		SELECT new Map (
			UserName as UserName,
			Password as Password
		)
		FROM Users
		WHERE 0=0
			AND Password = <cfqueryparam cfsqltype="cf_sql_varchar" value="#StringUtilsObj.trimStr(URL.pkey)#" maxlength="175">
			AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			AND BlogRef = #application.BlogDbObj.getBlogId()#
	</cfquery>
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