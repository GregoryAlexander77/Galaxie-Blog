<!--- Sign-in Options (window 127, 2026-11-13, Sign-in options step 2). Windows sign-in: people IIS has signed in with their Windows
account get in either as the Galaxie user an Administrator gave that account (Simple, the default, 2026-11-14), or with the roles their
directory groups map to (Directory groups) (common/cfc/WindowsSignIn.cfc, signin/windows/index.cfm).
Members: sign in with Google (2026-11-15, common/cfc/MemberSignIn.cfc, signin/google/index.cfm). Members only, never the admin site.
An accordion like Blog Options (owner 11-15): one panel per way in, Windows last.
Administrators only, here and in ProxyController.cfc (getSignInOptions, saveSignInOptions, testWindowsSignIn): these settings decide who can
become an administrator and who can make a member account. Passwords and client secrets are never sent to the page, only whether one is saved.

In the Windows panel, each section is its own tbody.sioSection, one color for the whole section (owner 11-14). Which sections show depends on the mode, so
recolor() sets the colors again whenever the mode changes. The last row of each section is the old-color spacer. --->
<cfsilent>
<cfset signInIsAdministrator = application.Udf.isLoggedIn() and listFindNoCase(session.roles ?: "", "Administrator") gt 0>
<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<cfset membersOn = false>
<cftry>
	<cfset membersOn = application.members.isEnabled()>
	<cfcatch type="any"></cfcatch>
</cftry>
</cfsilent>
<cfif not signInIsAdministrator>
	<cfoutput><table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0"><tr><td class="#blockClass#">Only an Administrator can change how people sign in.</td></tr></table></cfoutput>
<cfelse>
<style>
	#signInOptionsWindow .k-button .fontAwesomeIcon { margin-right: 6px; }
	.sioGroupRow { display: flex; gap: 8px; align-items: center; flex-wrap: wrap; margin-bottom: 6px; }
	.sioGroupRow .sioGroupName { flex: 1 1 280px; max-width: 60%; }
	.sioGroupRow .sioRolePick { width: 180px; }
	.sioEmpty { padding: 4px 0; opacity: .8; }
	.sioResult { margin-top: 8px; line-height: 1.5; }
	.sioResult ul { margin: 4px 0 0 18px; padding: 0; }
	.sioModeChoice { display: block; margin: 2px 0 8px; }
	/* Default and LDAP apart, with a thin line between them (owner 11-15). The line is gray at part strength, so it suits light and dark themes. */
	.sioModeChoice + .sioModeChoice { border-top: 1px solid rgba(128,128,128,0.65); margin-top: 12px; padding-top: 12px; }
	.sioModeChoice .k-form-hint { display: block; margin-left: 24px; }
	/* The accordion looks like Blog Options': flat, no lines around the panels; the setting dividers come back. */
	#sioPanelBar, #sioPanelBar .k-item, #sioPanelBar .k-link, #sioPanelBar .k-header, #sioPanelBar .k-content, #sioPanelBar .k-panelbar-content,
	#sioPanelBar .k-panelbar-content-wrapper, #sioPanelBar .k-panelbar-item, #sioPanelBar .k-panelbar-link, #sioPanelBar .k-group,
	#sioPanelBar > .k-item > *, #sioPanelBar > .k-item > * > * { border: none !important; box-shadow: none !important; background-image: none !important; }
	#sioPanelBar td.border { border-top: 1px solid #ddd !important; }
	/* Kendo's panel bar takes the padding off anything with k-content, our white cells too: give them what the k-alt cells get. */
	#sioPanelBar tr:not(.blockSpacer) > td.k-content { padding: 5px 10px; }
</style>
<cfoutput>
<form id="signInOptionsForm" action="##" method="post" onsubmit="return false;">
<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<tr><td class="#blockClass#">Set up two-step sign-in for the admin site, and choose other ways people can sign in. Signing in with a user name and password, and members' emailed links, always work.</td></tr>
</table>
<br>

<!--- One panel per way in, like Blog Options (owner 11-15). Two-step sign-in first (owner 11-16), then the members' services; Windows last, as few blogs are on an intranet.
createAdminInterfaceWindow(127, 'google') opens at a panel: the key is the panel's data-key. --->
<ul id="sioPanelBar">
	<!---//***********************************************************************************************
						Two-step sign-in for the admin site (2026-11-16, common/cfc/TwoStep.cfc)
	//************************************************************************************************--->
	<li data-key="twostep">
		Two-step Sign-in for the Admin Site
	<div class="k-content">
	<div style="padding: 15px;">
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">
		With two-step sign-in, signing in to the administrative site also asks for a 6-digit code from an authenticator app on the
		person's phone, so a stolen or guessed password isn't enough. Each person sets it up in their own
		<a href="javascript:createAdminInterfaceWindow(7);">User Profile</a>. It's for people who sign in with a user name and password:
		Windows sign-in and members don't use it.
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioTwoStepRequire">Require it for:</label></td>
		<td class="#blockClass#">
			<select id="sioTwoStepRequire" style="width: 85%;">
				<option value="nobody">Nobody: each person chooses</option>
				<option value="administrators">Administrators</option>
				<option value="everyone">Everyone who signs in with a password</option>
			</select>
			<div class="k-form-hint" style="margin-top: 6px;">Anyone it's required for who hasn't set it up is walked through it right after their
				password, the next time they sign in. They can't turn it off while it's required.</div>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioTwoStepDays">Remember a device:</label></td>
		<td class="#blockClass#">
			<select id="sioTwoStepDays" style="width: 85%;">
				<option value="0">Never: always ask for the code</option>
				<option value="7">For 7 days</option>
				<option value="30">For 30 days</option>
				<option value="90">For 90 days</option>
			</select>
			<div class="k-form-hint" style="margin-top: 6px;">How long "Don't ask again on this device" lasts. The password is still asked for
				every time.</div>
		</td>
	</tr>
	</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Google sign-in for members (2026-11-15)
	//************************************************************************************************--->
	<li data-key="google">
		Google Sign-in for Members
	<div class="k-content">
	<div style="padding: 15px;">
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">
		Members can sign in with their Google account, as well as with the emailed link. This is only for members on the site: it never
		signs anyone in to the administrative site. Your live site has to use https://.<cfif not membersOn><br><br>Member accounts are off,
		so nobody sees this button yet. Turn them on in <a href="javascript:createAdminInterfaceWindow(38, 'memberAccounts');">Blog Options &gt; Member Accounts</a>.</cfif>
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">
		In the <a href="https://console.cloud.google.com/apis/credentials" target="_blank" rel="noopener">Google Cloud Console</a>, go to
		APIs &amp; Services &gt; Credentials and create an OAuth client ID for a web application. Google asks you to fill in the consent
		screen first: the blog's name and your email address. Paste the return address below into Authorized redirect URIs. Google then
		shows you the client ID and the client secret.
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGoogleEnabled">Turn on:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioGoogleEnabled" class="k-checkbox"> <label for="sioGoogleEnabled">Show a Continue with Google button in the member sign-in box</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGoogleClientId">Client ID:</label></td>
		<td class="#blockClass#"><input type="text" id="sioGoogleClientId" class="k-textbox" maxlength="255" style="width: 95%;" placeholder="eg. 1234-abcd.apps.googleusercontent.com" autocomplete="off"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGoogleSecret">Client secret:</label></td>
		<td class="#blockClass#"><input type="password" id="sioGoogleSecret" class="k-textbox" maxlength="500" style="width: 50%;" autocomplete="new-password"> <span class="k-form-hint" id="sioGoogleSecretHint"></span></td>
	</tr>
	<tr class="blockSpacer sioGoogleClearRow"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioGoogleClearRow">
		<td class="#blockClass#" align="right"></td>
		<td class="#blockClass#"><input type="checkbox" id="sioGoogleClearSecret" class="k-checkbox"> <label for="sioGoogleClearSecret">Remove the saved client secret</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGoogleRedirect">Return address:</label></td>
		<td class="#blockClass#">
			<input type="text" id="sioGoogleRedirect" class="k-textbox" readonly style="width: calc(95% - 110px);">
			<button type="button" class="k-button normalFontWeight sioCopy" title="Copy the return address to paste into Google" data-copy="##sioGoogleRedirect"><i class="fontAwesomeIcon fas fa-copy"></i>Copy</button>
		</td>
	</tr>
	</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Microsoft sign-in for members (2026-11-15)
	//************************************************************************************************--->
	<li data-key="microsoft">
		Microsoft Sign-in for Members
	<div class="k-content">
	<div style="padding: 15px;">
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">
		Members can sign in with their Microsoft account (Outlook, Hotmail, or a work or school account), as well as with the emailed
		link. This is only for members on the site: it never signs anyone in to the administrative site. Microsoft doesn't promise that
		an account's email address belongs to the person, so the first time someone signs in with Microsoft, the blog emails them a link
		to confirm their address. After that, Microsoft signs them straight in. Your live site has to use https://.<cfif not membersOn><br><br>Member accounts are off,
		so nobody sees this button yet. Turn them on in <a href="javascript:createAdminInterfaceWindow(38, 'memberAccounts');">Blog Options &gt; Member Accounts</a>.</cfif>
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">
		In the <a href="https://entra.microsoft.com/" target="_blank" rel="noopener">Microsoft Entra admin center</a>, go to App
		registrations and choose New registration. For Supported account types, choose the same accounts as in Accounts below. Under
		Redirect URI, choose Web and paste the return address below. Once it's made, copy its Application (client) ID, then make a client
		secret under Certificates &amp; secrets and copy its Value.
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioMicrosoftEnabled">Turn on:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioMicrosoftEnabled" class="k-checkbox"> <label for="sioMicrosoftEnabled">Show a Continue with Microsoft button in the member sign-in box</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioMicrosoftClientId">Client ID:</label></td>
		<td class="#blockClass#"><input type="text" id="sioMicrosoftClientId" class="k-textbox" maxlength="255" style="width: 95%;" placeholder="eg. 1b2c3d4e-0000-1111-2222-333344445555" autocomplete="off"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioMicrosoftSecret">Client secret:</label></td>
		<td class="#blockClass#"><input type="password" id="sioMicrosoftSecret" class="k-textbox" maxlength="500" style="width: 50%;" autocomplete="new-password"> <span class="k-form-hint" id="sioMicrosoftSecretHint"></span></td>
	</tr>
	<tr class="blockSpacer sioMicrosoftClearRow"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioMicrosoftClearRow">
		<td class="#blockClass#" align="right"></td>
		<td class="#blockClass#"><input type="checkbox" id="sioMicrosoftClearSecret" class="k-checkbox"> <label for="sioMicrosoftClearSecret">Remove the saved client secret</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right" valign="top"><label for="sioMicrosoftAccounts">Accounts:</label></td>
		<td class="#blockClass#">
			<select id="sioMicrosoftAccounts" style="width: 85%;">
				<option value="common">Personal, work and school accounts</option>
				<option value="consumers">Personal accounts only (Outlook, Hotmail)</option>
				<option value="organizations">Work and school accounts only</option>
				<option value="one">One organization only</option>
			</select>
			<div id="sioMicrosoftTenantRow" style="margin-top: 8px;"><input type="text" id="sioMicrosoftTenant" class="k-textbox" maxlength="100" style="width: 85%;" placeholder="Its domain, eg. uw.edu, or its tenant ID" autocomplete="off"></div>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioMicrosoftRedirect">Return address:</label></td>
		<td class="#blockClass#">
			<input type="text" id="sioMicrosoftRedirect" class="k-textbox" readonly style="width: calc(95% - 110px);">
			<button type="button" class="k-button normalFontWeight sioCopy" title="Copy the return address to paste into Microsoft" data-copy="##sioMicrosoftRedirect"><i class="fontAwesomeIcon fas fa-copy"></i>Copy</button>
		</td>
	</tr>
	</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						GitHub sign-in for members (2026-11-15)
	//************************************************************************************************--->
	<li data-key="github">
		GitHub Sign-in for Members
	<div class="k-content">
	<div style="padding: 15px;">
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">
		Members can sign in with their GitHub account, as well as with the emailed link. This is only for members on the site: it never
		signs anyone in to the administrative site. It suits a blog about programming. Your live site has to use https://.<cfif not membersOn><br><br>Member accounts are off,
		so nobody sees this button yet. Turn them on in <a href="javascript:createAdminInterfaceWindow(38, 'memberAccounts');">Blog Options &gt; Member Accounts</a>.</cfif>
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">
		On GitHub, go to <a href="https://github.com/settings/developers" target="_blank" rel="noopener">Settings &gt; Developer settings &gt;
		OAuth Apps</a> and choose New OAuth App. Fill in the blog's name and address, and paste the return address below into
		Authorization callback URL. Then copy the Client ID, choose Generate a new client secret, and copy the secret.
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGitHubEnabled">Turn on:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioGitHubEnabled" class="k-checkbox"> <label for="sioGitHubEnabled">Show a Continue with GitHub button in the member sign-in box</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGitHubClientId">Client ID:</label></td>
		<td class="#blockClass#"><input type="text" id="sioGitHubClientId" class="k-textbox" maxlength="255" style="width: 95%;" placeholder="eg. Ov23liAbCdEfGhIjKlMn" autocomplete="off"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGitHubSecret">Client secret:</label></td>
		<td class="#blockClass#"><input type="password" id="sioGitHubSecret" class="k-textbox" maxlength="500" style="width: 50%;" autocomplete="new-password"> <span class="k-form-hint" id="sioGitHubSecretHint"></span></td>
	</tr>
	<tr class="blockSpacer sioGitHubClearRow"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioGitHubClearRow">
		<td class="#blockClass#" align="right"></td>
		<td class="#blockClass#"><input type="checkbox" id="sioGitHubClearSecret" class="k-checkbox"> <label for="sioGitHubClearSecret">Remove the saved client secret</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGitHubRedirect">Return address:</label></td>
		<td class="#blockClass#">
			<input type="text" id="sioGitHubRedirect" class="k-textbox" readonly style="width: calc(95% - 110px);">
			<button type="button" class="k-button normalFontWeight sioCopy" title="Copy the return address to paste into GitHub" data-copy="##sioGitHubRedirect"><i class="fontAwesomeIcon fas fa-copy"></i>Copy</button>
		</td>
	</tr>
	</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Another OpenID Connect service for members: Okta, Auth0, Keycloak... (2026-11-15)
	//************************************************************************************************--->
	<li data-key="oidc">
		Other Sign-in Service for Members
	<div class="k-content">
	<div style="padding: 15px;">
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">
		Members can sign in with another service that uses OpenID Connect, such as Okta, Auth0, Keycloak or your organization's own, as
		well as with the emailed link. This is only for members on the site: it never signs anyone in to the administrative site. The blog
		trusts the email address this service says is verified, so only use a service you trust. Your live site has to use https://.<cfif not membersOn><br><br>Member accounts are off,
		so nobody sees this button yet. Turn them on in <a href="javascript:createAdminInterfaceWindow(38, 'memberAccounts');">Blog Options &gt; Member Accounts</a>.</cfif>
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">
		In the service, create a client (some call it an application) for a web app that signs people in with a code. Paste the return
		address below into its redirect URI. Then copy its client ID, its client secret, and its discovery address: the address that ends
		in /.well-known/openid-configuration.
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioOidcEnabled">Turn on:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioOidcEnabled" class="k-checkbox"> <label for="sioOidcEnabled">Show its button in the member sign-in box</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioOidcLabel">Button name:</label></td>
		<td class="#blockClass#"><input type="text" id="sioOidcLabel" class="k-textbox" maxlength="50" style="width: 320px;" placeholder="eg. Acme" autocomplete="off"> <span class="k-form-hint" id="sioOidcLabelHint"></span></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioOidcDiscovery">Discovery address:</label></td>
		<td class="#blockClass#"><input type="text" id="sioOidcDiscovery" class="k-textbox" maxlength="490" style="width: 95%;" placeholder="eg. https://acme.okta.com/.well-known/openid-configuration" autocomplete="off"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioOidcClientId">Client ID:</label></td>
		<td class="#blockClass#"><input type="text" id="sioOidcClientId" class="k-textbox" maxlength="255" style="width: 95%;" autocomplete="off"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioOidcSecret">Client secret:</label></td>
		<td class="#blockClass#"><input type="password" id="sioOidcSecret" class="k-textbox" maxlength="500" style="width: 50%;" autocomplete="new-password"> <span class="k-form-hint" id="sioOidcSecretHint"></span></td>
	</tr>
	<tr class="blockSpacer sioOidcClearRow"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioOidcClearRow">
		<td class="#blockClass#" align="right"></td>
		<td class="#blockClass#"><input type="checkbox" id="sioOidcClearSecret" class="k-checkbox"> <label for="sioOidcClearSecret">Remove the saved client secret</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioOidcRedirect">Return address:</label></td>
		<td class="#blockClass#">
			<input type="text" id="sioOidcRedirect" class="k-textbox" readonly style="width: calc(95% - 110px);">
			<button type="button" class="k-button normalFontWeight sioCopy" title="Copy the return address to paste into the service" data-copy="##sioOidcRedirect"><i class="fontAwesomeIcon fas fa-copy"></i>Copy</button>
		</td>
	</tr>
	</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Windows sign-in for intranets (2026-11-13). Last: few blogs are on an intranet (owner 11-15).
	Each section is its own tbody.sioSection; recolor() alternates the ones that show in the chosen mode.
	//************************************************************************************************--->
	<li data-key="windows">
		Windows Sign-in for Intranets
	<div class="k-content">
	<div style="padding: 15px;">
	<blockquote class="k-notification-info"><p><strong>For intranets only.</strong> Windows sign-in works when the blog runs on IIS on your
		organization's own network, and people are signed in to Windows there (a work or school domain).</p></blockquote>
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<cfset firstSectionClass = blockClass>
	<table id="sioWindowsTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tbody class="sioSection">
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Turn it on</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">
		People on your Windows network can sign in to the administrative site with their Windows account, without a password. Signing in
		with a user name and password always keeps working, so a Windows problem can't lock you out. The web server needs one setting too:
		Windows Authentication on the <strong>signin/windows</strong> folder (see the docs).
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioEnabled">Turn on:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioEnabled" class="k-checkbox"> <label for="sioEnabled">Let people sign in with their Windows account</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Your organization's Windows domain: the name before the user name when people sign in to Windows (DOMAIN\jsmith). People from any other domain are turned away.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioDomain">Windows domain:</label></td>
		<td class="#blockClass#"><input type="text" id="sioDomain" class="k-textbox" maxlength="100" style="width: 50%;" placeholder="eg. NETID"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	</tbody>

	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tbody class="sioSection">
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Who gets in</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right" valign="top">Roles come from:</td>
		<td class="#blockClass#">
			<label class="sioModeChoice"><input type="radio" name="sioMode" id="sioModeSimple" value="simple" class="k-radio"> <strong>Default (simple)</strong><br>
				<span class="k-form-hint">Give each person their Windows account in Users. They sign in with the role they have there.</span></label>
			<label class="sioModeChoice"><input type="radio" name="sioMode" id="sioModeDirectory" value="directory" class="k-radio"> <strong>LDAP or Active Directory</strong><br>
				<span class="k-form-hint">Each person's role comes from their groups in your directory, using the groups you map below. Setting it up takes a working knowledge of your Active Directory or LDAP server: its address, where people and groups are kept, and an account that can read them. If you're not sure, ask your IT team or choose Default (simple).</span></label>
		</td>
	</tr>
	<tr class="blockSpacer sioSimpleOnly"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioSimpleOnly">
		<td class="#blockClass#" align="right"><label for="sioRequests">New people:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioRequests" class="k-checkbox"> <label for="sioRequests">Let people who aren't set up yet ask for access. They type their name and email the first time, the blog's email is told, and they get in once you give them a role in Users.</label></td>
	</tr>
	<tr class="blockSpacer sioDirectoryOnly"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioDirectoryOnly">
		<td class="#blockClass#" align="right"></td>
		<td class="#blockClass#"><input type="checkbox" id="sioGuest" class="k-checkbox"> <label for="sioGuest">Let anyone in the domain sign in as a Guest, even when none of their groups is mapped</label></td>
	</tr>
	<!--- Domain users as members, and intranet mode (2026-11-19, members-only step 5): WindowsSignIn.cfc signInMember, Application.cfc intranetGate. --->
	<tr class="blockSpacer sioDirectoryOnly"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioDirectoryOnly">
		<td class="#blockClass#" align="right"><label for="sioMembers">Readers:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioMembers" class="k-checkbox"> <label for="sioMembers">Let people in the domain sign in to the site as members, to read what's for members</label>
			<div class="k-form-hint" style="display: block;">They never get the administrative site. Their directory groups, department, job title and office become member details, so <a href="javascript:createAdminInterfaceWindow(132);">Member Groups</a> rules can use them (eg. Groups includes HR-Staff). Needs member accounts turned on in Blog Options.</div></td>
	</tr>
	<tr class="blockSpacer sioDirectoryOnly"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioDirectoryOnly">
		<td class="#blockClass#" align="right"><label for="sioIntranet">Intranet:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioIntranet" class="k-checkbox"> <label for="sioIntranet">The whole site is only for people who are signed in</label>
			<div class="k-form-hint" style="display: block;">Visitors are sent to Windows sign-in, which signs in people on a PC in the domain without asking, then back to the page they wanted. Feeds and pages are closed to everyone else. Your own sign-in to the administrative site still works. Needs Readers above.</div></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	</tbody>

	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tbody class="sioSection sioDirectoryOnly">
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Directory</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Where Galaxie finds each person's name, email address and groups: your Active Directory or LDAP server.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioServer">Server:</label></td>
		<td class="#blockClass#"><input type="text" id="sioServer" class="k-textbox" maxlength="255" style="width: 95%;" placeholder="eg. dc1.example.org"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioPort">Port:</label></td>
		<td class="#blockClass#"><input type="text" id="sioPort" class="k-textbox" maxlength="5" style="width: 80px;"> <span class="k-form-hint">636 for secure LDAP, 389 without</span></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioSecure">Secure:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="sioSecure" class="k-checkbox"> <label for="sioSecure">Use secure LDAP (LDAPS). Recommended: without it, the directory password crosses the network unencrypted.</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Where to look for people, eg. DC=example,DC=org. Groups are looked for under the same place unless you give their own.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioBaseDn">People under:</label></td>
		<td class="#blockClass#"><input type="text" id="sioBaseDn" class="k-textbox" maxlength="500" style="width: 95%;" placeholder="eg. DC=example,DC=org"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioGroupBaseDn">Groups under:</label></td>
		<td class="#blockClass#"><input type="text" id="sioGroupBaseDn" class="k-textbox" maxlength="500" style="width: 95%;" placeholder="Optional, eg. OU=Groups,DC=example,DC=org"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioUserAttribute">User name is:</label></td>
		<td class="#blockClass#">
			<select id="sioUserAttribute" style="width: 260px;">
				<option value="sAMAccountName">sAMAccountName (Active Directory)</option>
				<option value="uid">uid (OpenLDAP)</option>
				<option value="userPrincipalName">userPrincipalName</option>
			</select>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">The account Galaxie reads the directory with. A read-only service account is best. Leave both empty if your directory can be read without signing in.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioBindUser">Read as:</label></td>
		<td class="#blockClass#"><input type="text" id="sioBindUser" class="k-textbox" maxlength="500" style="width: 95%;" placeholder="eg. CN=galaxie-reader,OU=Service,DC=example,DC=org" autocomplete="off"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioBindPassword">Password:</label></td>
		<td class="#blockClass#"><input type="password" id="sioBindPassword" class="k-textbox" maxlength="255" style="width: 50%;" autocomplete="new-password"> <span class="k-form-hint" id="sioPasswordHint"></span></td>
	</tr>
	<tr class="blockSpacer sioClearRow"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="sioClearRow">
		<td class="#blockClass#" align="right"></td>
		<td class="#blockClass#"><input type="checkbox" id="sioClearPassword" class="k-checkbox"> <label for="sioClearPassword">Remove the saved password</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	</tbody>

	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tbody class="sioSection sioDirectoryOnly">
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Groups and roles</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">
		Which directory group gives which role. Type the group's name (eg. Web Editors) or its full name (CN=Web Editors,OU=Groups,DC=example,DC=org).
		Someone in several mapped groups gets all of their roles. Roles are set again at every sign-in, so taking someone out of a group takes
		effect the next time they sign in. Galaxie never makes anyone an Administrator unless a group here says so.
	</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Groups:</td>
		<td class="#blockClass#">
			<div id="sioGroups"><div class="sioEmpty">Loading...</div></div>
			<button type="button" id="sioAddGroup" class="k-button normalFontWeight" title="Choose a directory group and the role its people get"><i class="fontAwesomeIcon fas fa-plus"></i>Add a group</button>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	</tbody>

	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tbody class="sioSection sioDirectoryOnly">
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Test</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Look up one person with the saved settings and see what would happen when they sign in. Nobody is signed in. Save your changes first.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="sioTestUser">User name:</label></td>
		<td class="#blockClass#">
			<input type="text" id="sioTestUser" class="k-textbox" maxlength="255" style="width: calc(95% - 110px);" placeholder="eg. jsmith" autocomplete="off">
			<button type="button" id="sioTest" class="k-button normalFontWeight" title="See what would happen when this person signs in"><i class="fontAwesomeIcon fas fa-vial"></i>Test</button>
			<div class="sioResult" id="sioResult"></div>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	</tbody>
	</table>
	</div>
	</div>
	</li>
</ul>

<br>
<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><button type="button" id="sioSave" class="k-button k-primary normalFontWeight"><i class="fontAwesomeIcon fas fa-save"></i>Save</button></td>
	</tr>
</table>
</form>
</cfoutput>
<script>
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";
	var FIRST_COLOR = "<cfoutput>#firstSectionClass#</cfoutput>";
	var roles = [];
	// The members' services, each with its own panel: sio<Name>Enabled, ClientId, Secret, ClearSecret, Redirect (2026-11-15).
	var SERVICES = [{ key: "google", name: "Google" }, { key: "microsoft", name: "Microsoft" }, { key: "github", name: "GitHub" }, { key: "oidc", name: "Oidc" }];
	// The name people see: the other service (Okta, Keycloak...) goes by its Button name.
	function title(svc) { return svc.key !== "oidc" ? svc.name : ($.trim($("#sioOidcLabel").val()) || "the other service"); }
	function labelHint() { var t = $.trim($("#sioOidcLabel").val()); $("#sioOidcLabelHint").text("The button says Continue with " + (t || "another account") + "."); }
	var secretSaved = {};
	// The client IDs as they were loaded, to tell when new keys were just put in (2026-11-15).
	var savedClientId = {};
	// The groups already saved as Administrator: saving again doesn't ask about them (owner 11-15).
	var savedAdminGroups = [];
	function isAdministratorRole(roleId) { var r = $.grep(roles, function (x) { return x.id === roleId; })[0]; return !!r && r.name === "Administrator"; }
	function esc(s) { return $("<div/>").text(String(s == null ? "" : s)).html(); }
	function call(method, data, done) {
		jQuery.ajax({
			type: "post", url: BASE + "/common/cfc/ProxyController.cfc?method=" + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				// The token stops matching once the person signs out (the session changes): ask them to sign in again (2026-11-14).
				if (r === "Invalid token") { alert2("You've been signed out", "Please sign in again, then reopen Sign-in Options."); createLoginWindow(); return; }
				done(r && typeof r === "object" ? r : { success: false, message: "Unexpected answer from the server." });
			},
			error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}

	function addGroupRow(groupName, roleId) {
		$("#sioGroups .sioEmpty").remove();
		var row = $('<div class="sioGroupRow"></div>');
		var name = $('<input type="text" class="k-textbox sioGroupName" maxlength="500" placeholder="Group name" aria-label="Directory group">').val(groupName || "");
		var pick = $('<select class="sioRolePick" aria-label="Role"></select>');
		$.each(roles, function (i, r) { pick.append($("<option></option>").val(r.id).text(r.name)); });
		var remove = $('<button type="button" class="k-button normalFontWeight" title="Take this group off the list; Save to keep the change"><i class="fontAwesomeIcon fas fa-trash-alt"></i>Remove</button>');
		remove.on("click", function () { row.remove(); if (!$("#sioGroups .sioGroupRow").length) { $("#sioGroups").append('<div class="sioEmpty">No groups yet: nobody can sign in with Windows until a group is mapped (or Guests are let in).</div>'); } });
		row.append(name, pick, remove);
		$("#sioGroups").append(row);
		pick.kendoDropDownList({ value: roleId ? String(roleId) : "" });
		if (!roleId) {
			// A new row starts on the lowest role (Guest), never on Administrator.
			var guest = $.grep(roles, function (r) { return r.name === "Guest"; })[0];
			if (guest) { pick.data("kendoDropDownList").value(String(guest.id)); }
		}
	}

	function load() {
		call("getSignInOptions", {}, function (r) {
			if (!r.success) { alert2("Not loaded", r.message || "Please try again."); return; }
			var d = r.data;
			roles = d.roles || [];
			$("#sioEnabled").prop("checked", !!d.windowsEnabled);
			$("#sioDomain").val(d.windowsDomain || "");
			$("#sioGuest").prop("checked", !!d.windowsAllowGuest);
			$("#sioMembers").prop("checked", !!d.windowsMembers);
			$("#sioIntranet").prop("checked", !!d.windowsIntranet);
			$(d.windowsMode === "directory" ? "#sioModeDirectory" : "#sioModeSimple").prop("checked", true);
			$("#sioRequests").prop("checked", !!d.windowsAllowRequests);
			showMode();
			$("#sioServer").val(d.ldapServer || "");
			$("#sioPort").val(d.ldapPort || "636");
			$("#sioSecure").prop("checked", !!d.ldapSecure);
			$("#sioBaseDn").val(d.ldapBaseDn || "");
			$("#sioGroupBaseDn").val(d.ldapGroupBaseDn || "");
			$("#sioUserAttribute").data("kendoDropDownList").value(d.ldapUserAttribute || "sAMAccountName");
			$("#sioBindUser").val(d.ldapBindUser || "");
			$("#sioBindPassword").val("").attr("placeholder", d.ldapBindPasswordSaved ? "Saved: leave empty to keep it" : "");
			$("#sioPasswordHint").text(d.ldapBindPasswordSaved ? "A password is saved." : "No password saved.");
			$(".sioClearRow").toggle(!!d.ldapBindPasswordSaved);
			$("#sioClearPassword").prop("checked", false);
			$("#sioGroups").empty();
			if (!(d.groupRoles || []).length) { $("#sioGroups").append('<div class="sioEmpty">No groups yet: nobody can sign in with Windows until a group is mapped (or Guests are let in).</div>'); }
			$.each(d.groupRoles || [], function (i, g) { addGroupRow(g.groupName, g.roleId); });
			savedAdminGroups = $.map($.grep(d.groupRoles || [], function (g) { return isAdministratorRole(g.roleId); }), function (g) { return g.groupName.toLowerCase(); });
			// Members: Google, Microsoft and GitHub.
			$.each(SERVICES, function (i, svc) {
				var one = (d.members || {})[svc.key] || {};
				var id = "#sio" + svc.name;
				secretSaved[svc.key] = !!one.secretSaved;
				savedClientId[svc.key] = one.clientId || "";
				offNote(svc);
				$(id + "Enabled").prop("checked", !!one.enabled);
				$(id + "ClientId").val(one.clientId || "");
				$(id + "Secret").val("").attr("placeholder", one.secretSaved ? "Saved: leave empty to keep it" : "");
				$(id + "SecretHint").text(one.secretSaved ? "A client secret is saved." : "No client secret saved.");
				$(".sio" + svc.name + "ClearRow").toggle(!!one.secretSaved);
				$(id + "ClearSecret").prop("checked", false);
				$(id + "Redirect").val(one.redirectUri || "");
			});
			// Microsoft's accounts: common, consumers, organizations, or one organization's domain or id.
			var tenant = ((d.members || {}).microsoft || {}).tenant || "common";
			var shared = $.inArray(tenant, ["common", "consumers", "organizations"]) > -1;
			$("#sioMicrosoftAccounts").data("kendoDropDownList").value(shared ? tenant : "one");
			$("#sioMicrosoftTenant").val(shared ? "" : tenant);
			showTenant();
			// The other service: its button name and discovery address.
			var oidc = (d.members || {}).oidc || {};
			$("#sioOidcLabel").val(oidc.label || "");
			$("#sioOidcDiscovery").val(oidc.discovery || "");
			labelHint();
			offNote(SERVICES[3]);
			// Two-step sign-in for the admin site (2026-11-16).
			var twoStep = d.twoStep || {};
			$("#sioTwoStepRequire").data("kendoDropDownList").value(twoStep.require || "nobody");
			$("#sioTwoStepDays").data("kendoDropDownList").value(String(twoStep.deviceDays == null ? 30 : twoStep.deviceDays));
		});
	}

	function collect() {
		var groupRoles = [];
		$("#sioGroups .sioGroupRow").each(function () {
			var name = $.trim($(this).find(".sioGroupName").val() || "");
			var roleId = $(this).find("select.sioRolePick").data("kendoDropDownList").value();
			if (name && roleId) { groupRoles.push({ groupName: name, roleId: parseInt(roleId, 10) }); }
		});
		return {
			windowsEnabled: $("#sioEnabled").is(":checked"), windowsDomain: $.trim($("#sioDomain").val()), windowsAllowGuest: $("#sioGuest").is(":checked"), windowsMembers: $("#sioMembers").is(":checked"), windowsIntranet: $("#sioIntranet").is(":checked"),
			windowsMode: mode(), windowsAllowRequests: $("#sioRequests").is(":checked"),
			ldapServer: $.trim($("#sioServer").val()), ldapPort: $.trim($("#sioPort").val()), ldapSecure: $("#sioSecure").is(":checked"),
			ldapBaseDn: $.trim($("#sioBaseDn").val()), ldapGroupBaseDn: $.trim($("#sioGroupBaseDn").val()),
			ldapUserAttribute: $("#sioUserAttribute").data("kendoDropDownList").value(), ldapBindUser: $.trim($("#sioBindUser").val()),
			ldapBindPassword: $("#sioBindPassword").val(), clearBindPassword: $("#sioClearPassword").is(":checked"), groupRoles: groupRoles,
			members: members(),
			twoStep: { require: $("#sioTwoStepRequire").data("kendoDropDownList").value(), deviceDays: $("#sioTwoStepDays").data("kendoDropDownList").value() }
		};
	}

	function members() {
		var all = {};
		$.each(SERVICES, function (i, svc) {
			var id = "#sio" + svc.name;
			all[svc.key] = { enabled: $(id + "Enabled").is(":checked"), clientId: $.trim($(id + "ClientId").val()),
				clientSecret: $.trim($(id + "Secret").val()), clearSecret: $(id + "ClearSecret").is(":checked") };
		});
		var accounts = $("#sioMicrosoftAccounts").data("kendoDropDownList").value();
		all.microsoft.tenant = accounts === "one" ? $.trim($("#sioMicrosoftTenant").val()) : accounts;
		all.oidc.label = $.trim($("#sioOidcLabel").val());
		all.oidc.discovery = $.trim($("#sioOidcDiscovery").val());
		return all;
	}
	// Keys saved but Turn on not checked: say so next to Turn on, so it isn't missed (owner 11-15). Gone once it's checked.
	function offNote(svc) {
		var box = $("#sio" + svc.name + "Enabled");
		var note = box.closest("td").find(".sioOffNote");
		if (!note.length) { note = $('<div class="sioOffNote" style="margin-top: 6px;"></div>').appendTo(box.closest("td")); }
		var keysSaved = !!savedClientId[svc.key] && !!secretSaved[svc.key];
		note.html("<strong>Not on yet.</strong> The client ID and secret are saved, but members won't see the " + title(svc) + " button until you check Turn on and click Save.")
			.toggle(keysSaved && !box.is(":checked"));
	}

	function showTenant() { $("#sioMicrosoftTenantRow").toggle($("#sioMicrosoftAccounts").data("kendoDropDownList").value() === "one"); }

	function save() {
		var s = collect();
		if (s.windowsEnabled && !s.windowsDomain) {
			openPanel("windows");
			alert2("The domain is missing", "To turn Windows sign-in on, fill in the Windows domain.");
			return;
		}
		if (s.windowsEnabled && s.windowsMode === "directory" && (!s.ldapServer || !s.ldapBaseDn)) {
			openPanel("windows");
			alert2("A few things are missing", "For LDAP or Active Directory, fill in the directory server and where people are. Or choose Default (simple).");
			return;
		}
		var missing = $.grep(SERVICES, function (svc) {
			var m = s.members[svc.key];
			return m.enabled && (!m.clientId || !(m.clientSecret || (secretSaved[svc.key] && !m.clearSecret)));
		})[0];
		if (missing) {
			openPanel(missing.key);
			alert2("A few things are missing", "To turn on " + (missing.key === "oidc" ? title(missing) : "Continue with " + missing.name) + ", fill in the client ID and the client secret " + title(missing) + " gave you.");
			return;
		}
		if (s.members.oidc.enabled && !s.members.oidc.discovery) {
			openPanel("oidc");
			alert2("The discovery address is missing", "To turn on " + title(SERVICES[3]) + ", fill in its discovery address: the address that ends in /.well-known/openid-configuration.");
			return;
		}
		if (s.members.oidc.discovery && !/^https?:\/\/\S+$/.test(s.members.oidc.discovery)) {
			openPanel("oidc");
			alert2("The discovery address doesn't look right", "It should start with https:// and end in /.well-known/openid-configuration.");
			return;
		}
		if (!s.members.microsoft.tenant) {
			openPanel("microsoft");
			alert2("The organization is missing", "For One organization only, fill in the organization's domain (eg. uw.edu) or its tenant ID.");
			return;
		}
		// Keys just put in for a service that isn't turned on: ask whether to turn it on (owner 11-15). Only when the client ID or
		// secret was typed in this time, so a service turned off on purpose isn't asked about at every save.
		var notOn = $.grep(SERVICES, function (svc) {
			var m = s.members[svc.key];
			var hasKeys = m.clientId && (m.clientSecret || (secretSaved[svc.key] && !m.clearSecret));
			var keysAreNew = m.clientSecret || m.clientId !== savedClientId[svc.key];
			return !m.enabled && hasKeys && keysAreNew;
		});
		if (notOn.length) {
			var several = notOn.length > 1;
			var names = $.map(notOn, function (svc) { return title(svc); });
			var named = several ? names.slice(0, -1).join(", ") + " and " + names[names.length - 1] : names[0];
			galaxieConfirm(several ? "Turn these on?" : "Turn " + named + " on?",
				"You've added the client ID and secret for " + named + ", but Turn on isn't checked, so members won't see " + (several ? "their buttons" : "its button") + " yet. Turn " + (several ? "them" : "it") + " on now? No saves the keys and leaves " + (several ? "them" : "it") + " off.",
				function () {
					$.each(notOn, function (i, svc) { s.members[svc.key].enabled = true; $("#sio" + svc.name + "Enabled").prop("checked", true); });
					saveChecked(s);
				}, "260px", function () { saveChecked(s); });
			return;
		}
		saveChecked(s);
	}

	// The rest of Save, once the settings are checked (and the turn-on question, if any, answered).
	function saveChecked(s) {
		// Ask only about a group that is newly given the Administrator role, not one saved before.
		var giveAdmin = s.windowsMode !== "directory" ? [] : $.grep(s.groupRoles, function (g) { return isAdministratorRole(g.roleId) && $.inArray(g.groupName.toLowerCase(), savedAdminGroups) === -1; });
		var doSave = function () {
			$("#sioSave").prop("disabled", true);
			call("saveSignInOptions", { settings: JSON.stringify(s) }, function (r) {
				$("#sioSave").prop("disabled", false);
				// Saved: close the window like the other admin windows do (owner 11-14).
				if (r.success) { try { $("#signInOptionsWindow").data("kendoWindow").close(); } catch (error) { load(); } } else { alert2("Not saved", r.message || "Please try again."); }
			});
		};
		if (giveAdmin.length) {
			var names = $.map(giveAdmin, function (g) { return g.groupName; });
			var several = names.length > 1;
			var named = several ? names.slice(0, -1).join(", ") + " and " + names[names.length - 1] : names[0];
			galaxieConfirm(several ? "Give these groups the Administrator role?" : "Give this group the Administrator role?",
				"Everyone in the " + named + " directory group" + (several ? "s" : "") + " will be able to sign in with Windows with full administrative rights, and change anything on the blog. To pick another role, click No.", doSave, "250px", function () { pickRoleFor(giveAdmin[0].groupName); });
		} else {
			doSave();
		}
	}

	// No on "Give this group the Administrator role?": scroll to the group's row and open its role picker (owner 11-15).
	function pickRoleFor(groupName) {
		var row = $("#sioGroups .sioGroupRow").filter(function () { return $.trim($(this).find(".sioGroupName").val() || "").toLowerCase() === groupName.toLowerCase(); }).first();
		if (!row.length) { return; }
		openPanel("windows");
		row[0].scrollIntoView({ block: "center" });
		setTimeout(function () { var pick = row.find("select.sioRolePick").data("kendoDropDownList"); if (pick) { pick.focus(); pick.open(); } }, 300);
	}

	function mode() { return $("#sioModeDirectory").is(":checked") ? "directory" : "simple"; }
	// Only the chosen way's settings show; the other way's are kept, so switching back loses nothing.
	function showMode() {
		var directory = mode() === "directory";
		$(".sioDirectoryOnly").toggle(directory);
		$(".sioSimpleOnly").toggle(!directory);
		recolor(directory);
	}
	// One color per section, the sections taking turns, counting only the ones that show in this mode (owner 11-14).
	function recolor(directory) {
		var color = "";
		$("#sioWindowsTable tbody.sioSection").not(directory ? ".sioSimpleOnly" : ".sioDirectoryOnly").each(function () {
			color = !color ? FIRST_COLOR : (color === "k-alt" ? "k-content" : "k-alt");
			$(this).find("td").removeClass("k-content k-alt").addClass(color);
		});
	}

	function test() {
		var user = $.trim($("#sioTestUser").val() || "");
		var box = $("#sioResult");
		if (!user) { box.html("Type a user name to look up."); return; }
		box.html("Looking up&hellip;");
		call("testWindowsSignIn", { userName: user }, function (r) {
			if (!r.success) { box.html(esc(r.message || "The test couldn't run.")); return; }
			var d = r.data;
			if (d.notSetUp) { box.html(esc(d.message)); return; }
			if (!d.found) { box.html("<strong>Not found.</strong> " + esc(d.message)); return; }
			var html = "<strong>Found:</strong> " + esc(d.fullName) + (d.email ? " (" + esc(d.email) + ")" : "");
			html += "<br><strong>Groups:</strong> " + (d.groups.length ? "<ul>" + $.map(d.groups, function (g) { return "<li>" + esc(g) + "</li>"; }).join("") + "</ul>" : "none found");
			html += "<br><strong>When they sign in:</strong> " + (d.roles.length ? "they get " + esc(d.roles.join(", ")) + "." : (d.allowedIn ? "they get Guest (none of their groups is mapped)." : "they're turned away: none of their groups is mapped."));
			box.html(html);
		});
	}

	// Copy a return address. The field is selected too, so it can be copied by hand where the clipboard isn't allowed (plain http).
	function copy(button) {
		var field = $($(button).data("copy"));
		field.trigger("focus").trigger("select");
		var done = function () { var b = $(button); b.find("span.sioCopied").remove(); b.append('<span class="sioCopied">: copied</span>'); setTimeout(function () { b.find("span.sioCopied").remove(); }, 2000); };
		if (navigator.clipboard && window.isSecureContext) { navigator.clipboard.writeText(field.val()).then(done, function () {}); }
		else { try { if (document.execCommand("copy")) { done(); } } catch (error) {} }
	}

	$("#sioPanelBar").kendoPanelBar({ expandMode: "multiple" });
	function openPanel(key) {
		var item = $("#sioPanelBar > li[data-key='" + key + "']");
		if (item.length) { $("#sioPanelBar").data("kendoPanelBar").expand(item, false); }
	}
	<cfif reFind("^[A-Za-z]+$", url.optArgs ?: "")>openPanel(<cfoutput>#serializeJSON(lCase(url.optArgs))#</cfoutput>);</cfif>
	$("#sioUserAttribute").kendoDropDownList();
	$("#sioTwoStepRequire").kendoDropDownList();
	$("#sioTwoStepDays").kendoDropDownList();
	$("#sioMicrosoftAccounts").kendoDropDownList({ change: showTenant, autoWidth: true });
	$.each(SERVICES, function (i, svc) { $("#sio" + svc.name + "Enabled").on("change", function () { offNote(svc); }); });
	$("#sioOidcLabel").on("input", function () { labelHint(); offNote(SERVICES[3]); });
	$("#sioAddGroup").on("click", function () { addGroupRow("", null); });
	$("#sioSave").on("click", save);
	$("input[name=sioMode]").on("change", showMode);
	$("#sioTest").on("click", test);
	$("#sioTestUser").on("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); test(); } });
	$("#signInOptionsForm .sioCopy").on("click", function () { copy(this); });
	load();
})();
</script>
</cfif>
