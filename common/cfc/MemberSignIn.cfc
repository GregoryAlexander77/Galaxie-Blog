<cfcomponent displayName="MemberSignIn" output="false" hint="Members sign in with an account they already have: Google, Microsoft, GitHub, or another OpenID Connect service (2026-11-14). Members only: never the admin site. The member itself is found or made by Members.cfc signInWithAccount.">

<!---
	How a sign-in goes (OpenID Connect, authorization code flow):

	1. startUrl(): three random values go into the session: state (the answer must come back to the browser that asked), nonce
	   (ties the answer to this one sign-in) and a PKCE code verifier (a stolen code is useless without it). The person is sent
	   to the service's sign-in page.
	2. The service sends them back to /signin/<provider>/ with a one-time code.
	3. finish(): checks the state, trades the code for the person's details by calling the service directly, server to server,
	   with the blog's client secret, then checks those details: who sent them (iss), that they are for this blog (aud), that
	   they haven't expired (exp) and the nonce.

	The ID token comes straight from the service's token address over HTTPS, so its signature isn't checked: OpenID Connect
	Core 3.1.3.7 allows TLS to stand in for it in this flow. That keeps key handling (different on Adobe and Lucee) out.

	Members are linked by the service's own id for the person (sub), never by email after the first time. An email only links
	to an existing member when the service says it has verified it, and the service is trusted to say so (Microsoft isn't:
	some Microsoft accounts carry an email nobody checked - the "nOAuth" problem).

	Settings live in SignInSetting through application.signIn (the client secret encrypted with setSecret):
	member<Provider>Enabled, member<Provider>ClientId, member<Provider>ClientSecret, memberMicrosoftTenant,
	memberOidcLabel, memberOidcDiscovery.

	GitHub (2026-11-15) isn't OpenID Connect: it is plain OAuth (protocol "oauth2"). The same state and PKCE go with it, but there
	is no ID token: the access token is used once, server to server, to ask GitHub's API who the person is (their numeric id is
	the subject) and which of their emails GitHub has verified.

	Microsoft's email isn't trusted, so the first time a Microsoft account would link to an email, Members.cfc emails a one-time
	link to that address instead (requestAccountLink): clicking it proves the address and links the account.
--->

<cffunction name="init" access="public" returntype="any" output="false">
	<cfreturn this>
</cffunction>

<!--- ********************************************************************************************************************
	The services
********************************************************************************************************************* --->

<cffunction name="providerIds" access="public" returntype="string" output="false" hint="Every service, in the order the buttons show.">
	<cfreturn "google,microsoft,github,oidc">
</cffunction>

<cffunction name="getProvider" access="public" returntype="struct" output="false" hint="{ id, label, settingName, protocol (oidc or oauth2), discoveryUrl (oidc) or authorizeUrl and tokenUrl (oauth2), scope, trustsVerifiedEmail } for google, microsoft, github or oidc; an empty struct for anything else.">
	<cfargument name="providerId" type="string" required="true">
	<cfset var si = signInService()>
	<cfset var tenant = "">
	<cfswitch expression="#lCase(arguments.providerId)#">
		<cfcase value="google">
			<cfreturn { "id": "google", "label": "Google", "settingName": "Google", "protocol": "oidc",
				"discoveryUrl": "https://accounts.google.com/.well-known/openid-configuration",
				"scope": "openid email profile", "trustsVerifiedEmail": true }>
		</cfcase>
		<cfcase value="microsoft">
			<!--- common = personal and work or school accounts; organizations = work or school only; or one organization's id or domain. --->
			<cfset tenant = trim(si.getSetting("memberMicrosoftTenant", "common"))>
			<cfif not reFind("^[A-Za-z0-9.-]{1,100}$", tenant)>
				<cfset tenant = "common">
			</cfif>
			<cfreturn { "id": "microsoft", "label": "Microsoft", "settingName": "Microsoft", "protocol": "oidc",
				"discoveryUrl": "https://login.microsoftonline.com/" & tenant & "/v2.0/.well-known/openid-configuration",
				"scope": "openid email profile" & (rulesUse("department,jobTitle,office") ? " User.Read" : ""), "trustsVerifiedEmail": false }>
		</cfcase>
		<cfcase value="github">
			<!--- GitHub marks each email as verified or not, and its word is trusted. --->
			<cfreturn { "id": "github", "label": "GitHub", "settingName": "Github", "protocol": "oauth2", "discoveryUrl": "",
				"authorizeUrl": "https://github.com/login/oauth/authorize", "tokenUrl": "https://github.com/login/oauth/access_token",
				"scope": "read:user user:email" & (rulesUse("githubOrgs,githubTeams") ? " read:org" : ""), "trustsVerifiedEmail": true }>
		</cfcase>
		<cfcase value="oidc">
			<!--- Another OpenID Connect service (Okta, Auth0, Keycloak...). Its email_verified is trusted: the blog owner chose it. --->
			<cfreturn { "id": "oidc", "label": len(trim(si.getSetting("memberOidcLabel"))) ? trim(si.getSetting("memberOidcLabel")) : "another account", "settingName": "Oidc", "protocol": "oidc",
				"discoveryUrl": trim(si.getSetting("memberOidcDiscovery")),
				"scope": "openid email profile", "trustsVerifiedEmail": true }>
		</cfcase>
	</cfswitch>
	<cfreturn {}>
</cffunction>

<cffunction name="isOn" access="public" returntype="boolean" output="false" hint="Whether members can sign in with this service: member accounts on, the service turned on, and its client id and secret saved.">
	<cfargument name="providerId" type="string" required="true">
	<cfset var p = getProvider(arguments.providerId)>
	<cfset var si = "">
	<cfif structIsEmpty(p)>
		<cfreturn false>
	</cfif>
	<cftry>
		<cfif not application.members.isEnabled()>
			<cfreturn false>
		</cfif>
		<cfset si = signInService()>
		<cfreturn si.getSetting("member" & p.settingName & "Enabled", "0") eq "1"
			and len(trim(si.getSetting("member" & p.settingName & "ClientId")))
			and len(si.getSecret("member" & p.settingName & "ClientSecret"))
			and (p.protocol eq "oauth2" or reFind("^https?://", p.discoveryUrl))>
		<cfcatch type="any">
			<cfreturn false>
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="getButtons" access="public" returntype="array" output="false" hint="[{ id, label, startUrl }] for the services that are on, for the member sign-in box.">
	<cfset var buttons = []>
	<cfset var id = "">
	<cfloop list="#providerIds()#" index="id">
		<cfif isOn(id)>
			<cfset arrayAppend(buttons, { "id": id, "label": getProvider(id).label, "startUrl": application.baseUrl & "/signin/" & id & "/?start=1" })>
		</cfif>
	</cfloop>
	<!--- Windows, for people in the domain (2026-11-19, members-only step 5): IIS signs them in, so it's a plain link. --->
	<cftry>
		<cfif createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.WindowsSignIn" : "common.cfc.WindowsSignIn").init(signInService()).isMembersOn()>
			<cfset arrayAppend(buttons, { "id": "windows", "label": "Windows", "startUrl": application.baseUrl & "/signin/windows/member.cfm?start=1" })>
		</cfif>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfreturn buttons>
</cffunction>

<cffunction name="redirectUri" access="public" returntype="string" output="false" hint="The address the service sends people back to. Registered with the service, so it must never change with the request.">
	<cfargument name="providerId" type="string" required="true">
	<cfreturn application.blogHostUrl & "/signin/" & lCase(arguments.providerId) & "/">
</cffunction>

<!--- ********************************************************************************************************************
	The settings, for the Sign-in Options window (admin/adminInterface/signInOptions.cfm, Administrators only)
********************************************************************************************************************* --->

<cffunction name="getSettings" access="public" returntype="struct" output="false" hint="{ membersOn, google: { enabled, clientId, secretSaved, redirectUri }, microsoft: {... tenant}, oidc: {... label, discovery} }. Secrets are never sent back: only whether one is saved.">
	<cfset var si = signInService()>
	<cfset var result = { "membersOn": false }>
	<cfset var id = "">
	<cfset var p = {}>
	<cftry>
		<cfset result.membersOn = application.members.isEnabled()>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfloop list="#providerIds()#" index="id">
		<cfset p = getProvider(id)>
		<cfset result[id] = {
			"enabled": si.getSetting("member" & p.settingName & "Enabled", "0") eq "1",
			"clientId": si.getSetting("member" & p.settingName & "ClientId"),
			"secretSaved": len(si.getSecret("member" & p.settingName & "ClientSecret")) gt 0,
			"redirectUri": redirectUri(id)
		}>
	</cfloop>
	<cfset result.microsoft["tenant"] = si.getSetting("memberMicrosoftTenant", "common")>
	<cfset result.oidc["label"] = si.getSetting("memberOidcLabel")>
	<cfset result.oidc["discovery"] = si.getSetting("memberOidcDiscovery")>
	<cfreturn result>
</cffunction>

<cffunction name="saveSettings" access="public" returntype="string" output="false" hint="Saves the services in settings (only the ones it has: { google: { enabled, clientId, clientSecret, clearSecret }, ... }). An empty clientSecret keeps the saved one. Returns an empty string when saved, or why not (nothing is saved then).">
	<cfargument name="settings" type="struct" required="true">
	<cfset var si = signInService()>
	<cfset var id = "">
	<cfset var p = {}>
	<cfset var s = {}>
	<cfset var clientId = "">
	<cfset var secretWillBeSaved = false>
	<!--- Check everything first, so a bad value never leaves half the settings saved. --->
	<cfloop list="#providerIds()#" index="id">
		<cfif structKeyExists(arguments.settings, id) and isStruct(arguments.settings[id])>
			<cfset p = getProvider(id)>
			<cfset s = arguments.settings[id]>
			<cfset clientId = trim(s.clientId ?: "")>
			<cfif len(clientId) and not reFind("^[\x21-\x7E]{1,255}$", clientId)>
				<cfreturn "The " & p.label & " client ID doesn't look right: copy it again from " & p.label & ", without spaces.">
			</cfif>
			<cfif len(s.clientSecret ?: "") gt 500>
				<cfreturn "The " & p.label & " client secret is too long: copy it again from " & p.label & ".">
			</cfif>
			<cfif isBoolean(s.enabled ?: "") and s.enabled>
				<cfset secretWillBeSaved = len(s.clientSecret ?: "") or (not (isBoolean(s.clearSecret ?: "") and s.clearSecret) and len(si.getSecret("member" & p.settingName & "ClientSecret")))>
				<cfif not len(clientId) or not secretWillBeSaved>
					<cfreturn "To turn on " & p.label & ", fill in its client ID and client secret.">
				</cfif>
			</cfif>
			<cfif id eq "microsoft" and structKeyExists(s, "tenant") and not reFind("^[A-Za-z0-9.-]{1,100}$", trim(s.tenant))>
				<cfreturn "The Microsoft organization should be its domain (eg. uw.edu) or its tenant ID.">
			</cfif>
			<cfif id eq "oidc" and len(trim(s.discovery ?: "")) and not reFind("^https?://[^\s]{1,490}$", trim(s.discovery))>
				<cfreturn "The discovery address should start with https://.">
			</cfif>
			<cfif id eq "oidc" and isBoolean(s.enabled ?: "") and s.enabled and not len(trim(s.discovery ?: si.getSetting("memberOidcDiscovery")))>
				<cfreturn "To turn on " & p.label & ", fill in its discovery address.">
			</cfif>
		</cfif>
	</cfloop>
	<cfloop list="#providerIds()#" index="id">
		<cfif structKeyExists(arguments.settings, id) and isStruct(arguments.settings[id])>
			<cfset p = getProvider(id)>
			<cfset s = arguments.settings[id]>
			<cfset si.setSetting("member" & p.settingName & "Enabled", (isBoolean(s.enabled ?: "") and s.enabled) ? "1" : "0")>
			<cfset si.setSetting("member" & p.settingName & "ClientId", trim(s.clientId ?: ""))>
			<cfif isBoolean(s.clearSecret ?: "") and s.clearSecret and not len(s.clientSecret ?: "")>
				<cfset si.setSecret("member" & p.settingName & "ClientSecret", "")>
			<cfelseif len(s.clientSecret ?: "")>
				<cfset si.setSecret("member" & p.settingName & "ClientSecret", trim(s.clientSecret))>
			</cfif>
			<cfif id eq "microsoft" and structKeyExists(s, "tenant")>
				<cfset si.setSetting("memberMicrosoftTenant", trim(s.tenant))>
			</cfif>
			<cfif id eq "oidc">
				<cfif structKeyExists(s, "label")><cfset si.setSetting("memberOidcLabel", left(trim(s.label), 50))></cfif>
				<cfif structKeyExists(s, "discovery")><cfset si.setSetting("memberOidcDiscovery", trim(s.discovery))></cfif>
			</cfif>
		</cfif>
	</cfloop>
	<!--- A changed address (Microsoft organization, discovery) is read again on the next sign-in. --->
	<cfset application.memberSignInDiscovery = {}>
	<cfreturn "">
</cffunction>

<!--- ********************************************************************************************************************
	Step 1: send the person to the service
********************************************************************************************************************* --->

<cffunction name="startUrl" access="public" returntype="struct" output="false" hint="{ success, url, message }: where to send the person to sign in.">
	<cfargument name="providerId" type="string" required="true">
	<cfargument name="returnUrl" type="string" required="false" default="">
	<cfargument name="remember" type="boolean" required="false" default="false">
	<cfset var result = { "success": false, "url": "", "message": "" }>
	<cfset var p = getProvider(arguments.providerId)>
	<cfset var doc = "">
	<cfset var state = "">
	<cfset var nonce = "">
	<cfset var verifier = "">
	<cfset var target = "">
	<cfif not isOn(arguments.providerId)>
		<cfset result.message = "Signing in with that account isn't available on this site.">
		<cfreturn result>
	</cfif>
	<cfset doc = p.protocol eq "oauth2" ? { "authorization_endpoint": p.authorizeUrl } : getDiscovery(p)>
	<cfif not len(doc.authorization_endpoint ?: "")>
		<cfset result.message = p.label & " can't be reached right now. Please try again later, or use the emailed link.">
		<cfreturn result>
	</cfif>
	<cfset state = newToken()>
	<cfset nonce = newToken()>
	<cfset verifier = newToken() & newToken()>
	<cfset rememberAttempt(state, { "provider": p.id, "nonce": nonce, "verifier": verifier, "returnUrl": safeReturnUrl(arguments.returnUrl), "remember": arguments.remember, "created": now() })>
	<cfset target = doc.authorization_endpoint & (find("?", doc.authorization_endpoint) ? "&" : "?")
		& "response_type=code"
		& "&client_id=" & encodeForURL(trim(signInService().getSetting("member" & p.settingName & "ClientId")))
		& "&redirect_uri=" & encodeForURL(redirectUri(p.id))
		& "&scope=" & encodeForURL(p.scope)
		& "&state=" & state
		& (p.protocol eq "oidc" ? "&nonce=" & nonce : "")
		& "&code_challenge=" & pkceChallenge(verifier)
		& "&code_challenge_method=S256"
		& (p.protocol eq "oidc" ? "&prompt=select_account" : "")>
	<cfset result.success = true>
	<cfset result.url = target>
	<cfreturn result>
</cffunction>

<!--- ********************************************************************************************************************
	Step 2: the service sends them back
********************************************************************************************************************* --->

<cffunction name="finish" access="public" returntype="struct" output="false" hint="Checks the service's answer and signs the member in. { success, message, returnUrl }.">
	<cfargument name="providerId" type="string" required="true">
	<cfargument name="answer" type="struct" required="true" hint="The url scope of the return trip: code and state, or error.">
	<cfargument name="userAgent" type="string" required="false" default="">
	<cfargument name="ipAddress" type="string" required="false" default="" hint="For the limit on emailed links (Microsoft's confirm step).">
	<cfset var p = getProvider(arguments.providerId)>
	<cfset var result = { "success": false, "pending": false, "message": "", "returnUrl": application.blogHostUrl & "/" }>
	<cfset var person = {}>
	<cfset var attempt = {}>
	<cfset var doc = "">
	<cfset var tokens = "">
	<cfset var claims = "">
	<cfset var check = "">
	<cfset var signedIn = "">
	<cfset var failed = "">
	<cfif structIsEmpty(p)>
		<cfset result.message = "Signing in with that account isn't available on this site.">
		<cfreturn result>
	</cfif>
	<cfset failed = p.label & " didn't sign you in. Please try again, or use the emailed link.">
	<cfset attempt = takeAttempt(arguments.answer.state ?: "")>
	<cfif not structIsEmpty(attempt)>
		<cfset result.returnUrl = attempt.returnUrl>
	</cfif>
	<cfif len(arguments.answer.error ?: "")>
		<!--- The service's own reason goes to the log for the blog owner (eg. a return address that doesn't match). --->
		<cfif arguments.answer.error neq "access_denied">
			<cflog file="galaxieMembers" type="warning" text="#p.label# sent back an error: #left(reReplace(arguments.answer.error & ' ' & (arguments.answer.error_description ?: ''), '[\r\n]', ' ', 'all'), 400)#">
		</cfif>
		<cfset result.message = arguments.answer.error eq "access_denied" ? "You chose not to sign in with " & p.label & "." : failed>
		<cfreturn result>
	</cfif>
	<!--- The state must be one this browser asked for, for this service, in the last 10 minutes, and is good once. --->
	<cfif structIsEmpty(attempt) or attempt.provider neq p.id or dateDiff("n", attempt.created, now()) gt 10>
		<cfset result.message = "That sign-in had expired. Please try again.">
		<cfreturn result>
	</cfif>
	<!--- Any printable characters: Microsoft's codes for personal accounts have ! * and $ in them (2026-11-15). The code only goes
	back to the service, as an encoded form field. --->
	<cfif not isOn(p.id)>
		<cflog file="galaxieMembers" type="warning" text="#p.label# sign-in refused: the service isn't turned on.">
		<cfset result.message = failed>
		<cfreturn result>
	</cfif>
	<cfif not reFind("^[!-~]{1,4000}$", arguments.answer.code ?: "")>
		<cflog file="galaxieMembers" type="warning" text="#p.label# sign-in refused: the code it sent back isn't one Galaxie can use (#len(arguments.answer.code ?: '')# characters).">
		<cfset result.message = failed>
		<cfreturn result>
	</cfif>
	<cfif p.protocol eq "oauth2">
		<!--- GitHub: no ID token; the access token asks its API who the person is, once. --->
		<cfset tokens = redeemCode(p, { "token_endpoint": p.tokenUrl }, arguments.answer.code, attempt.verifier)>
		<cfif not len(tokens.access_token ?: "")>
			<cfif len(tokens.error ?: "")><cflog file="galaxieMembers" type="warning" text="#p.label# refused the sign-in code: #tokens.error# #tokens.error_description ?: ''#"></cfif>
			<cfset result.message = failed>
			<cfreturn result>
		</cfif>
		<cfset person = githubPerson(tokens.access_token)>
		<!--- Organizations and teams (step 4): only asked for when a group rule looks at them. --->
		<cfif not structIsEmpty(person) and rulesUse("githubOrgs,githubTeams")>
			<cfset structAppend(person.details, githubMemberships(tokens.access_token), true)>
		</cfif>
	<cfelse>
		<cfset doc = getDiscovery(p)>
		<cfset tokens = redeemCode(p, doc, arguments.answer.code, attempt.verifier)>
		<cfif not len(tokens.id_token ?: "")>
			<cfset result.message = failed>
			<cfreturn result>
		</cfif>
		<cfset claims = readIdToken(tokens.id_token)>
		<cfset check = checkClaims(p, doc, claims, attempt.nonce)>
		<cfif len(check)>
			<cflog file="galaxieMembers" type="warning" text="#p.label# sign-in refused: #check#">
			<cfset result.message = failed>
			<cfreturn result>
		</cfif>
		<cfset person = {
			"subject": claims.sub,
			"email": isSimpleValue(claims.email ?: "") ? (claims.email ?: "") : "",
			"emailVerified": p.trustsVerifiedEmail and isBoolean(claims.email_verified ?: "") and claims.email_verified,
			"name": personName(claims),
			"picture": isSimpleValue(claims.picture ?: "") ? (claims.picture ?: "") : ""
		}>
		<cfset person.details = memberDetailsFromClaims(p.id, claims)>
		<!--- Department, job title and office (step 4): from Microsoft Graph, only when a group rule looks at them. --->
		<cfif p.id eq "microsoft" and len(tokens.access_token ?: "") and rulesUse("department,jobTitle,office")>
			<cfset structAppend(person.details, microsoftProfile(tokens.access_token), true)>
		</cfif>
		<!--- Some Microsoft work or school accounts have no email claim: their sign-in name is usually their address. It is only
		used after the emailed link proves it. --->
		<cfif p.id eq "microsoft" and not len(person.email) and isValid("email", claims.preferred_username ?: "")>
			<cfset person.email = claims.preferred_username>
		</cfif>
	</cfif>
	<cfif structIsEmpty(person) or not len(person.subject ?: "")>
		<cfset result.message = failed>
		<cfreturn result>
	</cfif>
	<cfset signedIn = application.members.signInWithAccount(
		provider = p.id,
		providerLabel = p.label,
		subject = person.subject,
		email = person.email,
		emailVerified = person.emailVerified,
		name = person.name,
		remember = attempt.remember,
		userAgent = arguments.userAgent,
		pictureUrl = person.picture,
		confirmByEmail = not p.trustsVerifiedEmail,
		returnUrl = attempt.returnUrl,
		ipAddress = arguments.ipAddress,
		details = person.details ?: {})>
	<cfset result.success = signedIn.success>
	<cfset result.pending = signedIn.pending ?: false>
	<cfset result.message = signedIn.message>
	<cfreturn result>
</cffunction>

<cffunction name="rulesUse" access="private" returntype="boolean" output="false" hint="Whether a group rule looks at one of these details (step 4).">
	<cfargument name="detailList" type="string" required="true">
	<cfreturn structKeyExists(application, "memberGroups") and application.memberGroups.rulesUse(arguments.detailList)>
</cffunction>

<cffunction name="githubMemberships" access="private" returntype="struct" output="false" hint="{ githubOrgs, githubTeams (org/team) } from GitHub's API. Empty on any trouble: the sign-in goes on without them.">
	<cfargument name="accessToken" type="string" required="true">
	<cfset var found = { "githubOrgs": "", "githubTeams": "" }>
	<cfset var answer = "">
	<cfset var list = []>
	<cfset var item = "">
	<cftry>
		<cfhttp url="https://api.github.com/user/orgs?per_page=100" method="get" timeout="10" result="answer" redirect="false">
			<cfhttpparam type="header" name="Authorization" value="Bearer #arguments.accessToken#">
			<cfhttpparam type="header" name="Accept" value="application/vnd.github+json">
			<cfhttpparam type="header" name="User-Agent" value="Galaxie-Blog">
		</cfhttp>
		<cfif left(answer.statusCode, 3) eq "200" and isJSON(answer.fileContent)>
			<cfloop array="#deserializeJSON(answer.fileContent)#" index="item">
				<cfif isStruct(item) and isSimpleValue(item.login ?: "")><cfset arrayAppend(list, item.login)></cfif>
			</cfloop>
			<cfset found.githubOrgs = arrayToList(list, ", ")>
		</cfif>
		<cfset list = []>
		<cfhttp url="https://api.github.com/user/teams?per_page=100" method="get" timeout="10" result="answer" redirect="false">
			<cfhttpparam type="header" name="Authorization" value="Bearer #arguments.accessToken#">
			<cfhttpparam type="header" name="Accept" value="application/vnd.github+json">
			<cfhttpparam type="header" name="User-Agent" value="Galaxie-Blog">
		</cfhttp>
		<cfif left(answer.statusCode, 3) eq "200" and isJSON(answer.fileContent)>
			<cfloop array="#deserializeJSON(answer.fileContent)#" index="item">
				<cfif isStruct(item) and isSimpleValue(item.slug ?: "") and isStruct(item.organization ?: "")><cfset arrayAppend(list, (item.organization.login ?: "") & "/" & item.slug)></cfif>
			</cfloop>
			<cfset found.githubTeams = arrayToList(list, ", ")>
		</cfif>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="GitHub organizations couldn't be read: #cfcatch.message#"></cfcatch>
	</cftry>
	<cfreturn found>
</cffunction>

<cffunction name="microsoftProfile" access="private" returntype="struct" output="false" hint="{ department, jobTitle, office } from Microsoft Graph /me. Empty on any trouble (a personal account has none).">
	<cfargument name="accessToken" type="string" required="true">
	<cfset var found = { "department": "", "jobTitle": "", "office": "" }>
	<cfset var answer = "">
	<cfset var me = "">
	<cftry>
		<cfhttp url="https://graph.microsoft.com/v1.0/me?$select=department,jobTitle,officeLocation" method="get" timeout="10" result="answer" redirect="false">
			<cfhttpparam type="header" name="Authorization" value="Bearer #arguments.accessToken#">
		</cfhttp>
		<cfif left(answer.statusCode, 3) eq "200" and isJSON(answer.fileContent)>
			<cfset me = deserializeJSON(answer.fileContent)>
			<cfset found.department = isSimpleValue(me.department ?: "") ? (me.department ?: "") : "">
			<cfset found.jobTitle = isSimpleValue(me.jobTitle ?: "") ? (me.jobTitle ?: "") : "">
			<cfset found.office = isSimpleValue(me.officeLocation ?: "") ? (me.officeLocation ?: "") : "">
		</cfif>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="The Microsoft profile couldn't be read: #cfcatch.message#"></cfcatch>
	</cftry>
	<cfreturn found>
</cffunction>

<cffunction name="memberDetailsFromClaims" access="private" returntype="struct" output="false"
		hint="Member details from an ID token (2026-11-19, members-only step 2): first and last name, user name, organization (Microsoft's tenant ID, a Google Workspace domain), roles and groups. Lists become comma lists; anything that isn't text or a list of text is left out.">
	<cfargument name="providerId" type="string" required="true">
	<cfargument name="claims" type="struct" required="true">
	<cfset var c = arguments.claims>
	<cfset var details = {}>
	<cfset var textOf = function (value) {
		if (isNull(value)) { return ""; }
		if (isSimpleValue(value)) { return trim(toString(value)); }
		if (isArray(value)) { return arrayToList(arrayFilter(value, function (v) { return !isNull(v) && isSimpleValue(v); }), ", "); }
		return "";
	}>
	<cfset details["firstName"] = textOf(c.given_name ?: "")>
	<cfset details["lastName"] = textOf(c.family_name ?: "")>
	<cfset details["username"] = textOf(c.preferred_username ?: "")>
	<cfif arguments.providerId eq "microsoft">
		<!--- The organization's tenant ID. Personal Microsoft accounts all share one (9188040d-...), so it says "personal account". --->
		<cfset details["organization"] = textOf(c.tid ?: "") eq "9188040d-6c67-4c5b-b112-36a304b66dad" ? "Personal Microsoft account" : textOf(c.tid ?: "")>
	<cfelseif arguments.providerId eq "google">
		<!--- Only Google Workspace accounts have hd, the company's domain, confirmed by Google. --->
		<cfset details["organization"] = textOf(c.hd ?: "")>
	</cfif>
	<!--- Roles: Entra app roles (roles), Keycloak realm roles (realm_access.roles). Groups: Entra and Keycloak (groups). --->
	<cfset details["roles"] = textOf(c.roles ?: "")>
	<cfif not len(details["roles"]) and isStruct(c.realm_access ?: "")>
		<cfset details["roles"] = textOf(c.realm_access.roles ?: "")>
	</cfif>
	<cfset details["groups"] = textOf(c.groups ?: "")>
	<cfreturn details>
</cffunction>

<!--- ********************************************************************************************************************
	The pieces
********************************************************************************************************************* --->

<cffunction name="getDiscovery" access="private" returntype="struct" output="false" hint="The service's OpenID configuration (its addresses and issuer), kept for an hour. An empty struct when it can't be read.">
	<cfargument name="provider" type="struct" required="true">
	<cfset var key = hash(arguments.provider.discoveryUrl, "SHA-256")>
	<cfset var http = "">
	<cfset var doc = "">
	<cfif not structKeyExists(application, "memberSignInDiscovery")>
		<cfset application.memberSignInDiscovery = {}>
	</cfif>
	<cfif structKeyExists(application.memberSignInDiscovery, key) and dateDiff("n", application.memberSignInDiscovery[key].fetched, now()) lt 60>
		<cfreturn application.memberSignInDiscovery[key].doc>
	</cfif>
	<cftry>
		<cfhttp url="#arguments.provider.discoveryUrl#" method="get" timeout="10" result="http" redirect="false"></cfhttp>
		<cfif left(http.statusCode, 3) neq "200" or not isJSON(http.fileContent)>
			<cflog file="galaxieMembers" type="warning" text="#arguments.provider.label# configuration couldn't be read (#http.statusCode#).">
			<cfreturn {}>
		</cfif>
		<cfset doc = deserializeJSON(http.fileContent)>
		<cfif not isStruct(doc) or not len(doc.authorization_endpoint ?: "") or not len(doc.token_endpoint ?: "") or not len(doc.issuer ?: "")>
			<cfreturn {}>
		</cfif>
		<cfset application.memberSignInDiscovery[key] = { "doc": doc, "fetched": now() }>
		<cfreturn doc>
		<cfcatch type="any">
			<cflog file="galaxieMembers" type="warning" text="#arguments.provider.label# configuration couldn't be read: #cfcatch.message#">
			<cfreturn {}>
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="redeemCode" access="private" returntype="struct" output="false" hint="Trades the one-time code for the tokens, server to server. An empty struct when the service says no.">
	<cfargument name="provider" type="struct" required="true">
	<cfargument name="doc" type="struct" required="true">
	<cfargument name="code" type="string" required="true">
	<cfargument name="verifier" type="string" required="true">
	<cfset var si = signInService()>
	<cfset var http = "">
	<cfset var answer = "">
	<cfif not len(arguments.doc.token_endpoint ?: "")>
		<cfreturn {}>
	</cfif>
	<cftry>
		<cfhttp url="#arguments.doc.token_endpoint#" method="post" timeout="15" result="http" redirect="false">
			<cfhttpparam type="header" name="Accept" value="application/json">
			<cfhttpparam type="formfield" name="grant_type" value="authorization_code">
			<cfhttpparam type="formfield" name="code" value="#arguments.code#">
			<cfhttpparam type="formfield" name="redirect_uri" value="#redirectUri(arguments.provider.id)#">
			<cfhttpparam type="formfield" name="client_id" value="#trim(si.getSetting('member' & arguments.provider.settingName & 'ClientId'))#">
			<cfhttpparam type="formfield" name="client_secret" value="#si.getSecret('member' & arguments.provider.settingName & 'ClientSecret')#">
			<cfhttpparam type="formfield" name="code_verifier" value="#arguments.verifier#">
		</cfhttp>
		<cfif left(http.statusCode, 3) neq "200" or not isJSON(http.fileContent)>
			<!--- The service's own error code helps the blog owner (eg. invalid_client = the secret is wrong); never the secret. --->
			<cfset answer = isJSON(http.fileContent) ? deserializeJSON(http.fileContent) : {}>
			<cflog file="galaxieMembers" type="warning" text="#arguments.provider.label# refused the sign-in code (#http.statusCode#): #isStruct(answer) ? (answer.error ?: '') & ' ' & (answer.error_description ?: '') : ''#">
			<cfreturn {}>
		</cfif>
		<cfset answer = deserializeJSON(http.fileContent)>
		<cfreturn isStruct(answer) ? answer : {}>
		<cfcatch type="any">
			<cflog file="galaxieMembers" type="warning" text="#arguments.provider.label# couldn't be reached to finish a sign-in: #cfcatch.message#">
			<cfreturn {}>
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="readIdToken" access="private" returntype="struct" output="false" hint="The claims in an ID token (the middle part of the JWT). An empty struct when it isn't one.">
	<cfargument name="idToken" type="string" required="true">
	<cfset var part = "">
	<cfset var claims = "">
	<cfif listLen(arguments.idToken, ".") neq 3>
		<cfreturn {}>
	</cfif>
	<cftry>
		<cfset part = replace(replace(listGetAt(arguments.idToken, 2, "."), "-", "+", "all"), "_", "/", "all")>
		<cfset part = part & repeatString("=", (4 - len(part) mod 4) mod 4)>
		<cfset claims = deserializeJSON(charsetEncode(binaryDecode(part, "base64"), "utf-8"))>
		<cfreturn isStruct(claims) ? claims : {}>
		<cfcatch type="any">
			<cfreturn {}>
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="checkClaims" access="private" returntype="string" output="false" hint="Why the ID token can't be used, or an empty string when it's fine.">
	<cfargument name="provider" type="struct" required="true">
	<cfargument name="doc" type="struct" required="true">
	<cfargument name="claims" type="struct" required="true">
	<cfargument name="nonce" type="string" required="true">
	<cfset var c = arguments.claims>
	<cfset var issuer = arguments.doc.issuer ?: "">
	<cfset var clientId = trim(signInService().getSetting("member" & arguments.provider.settingName & "ClientId"))>
	<cfset var audiences = []>
	<cfset var nowSeconds = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000)>
	<cfif structIsEmpty(c) or not len(c.sub ?: "") or len(c.sub) gt 255>
		<cfreturn "no subject">
	</cfif>
	<!--- Microsoft's shared addresses (common, organizations) name the issuer with a {tenantid} placeholder: it is the person's
	own organization, which the token carries as tid. --->
	<cfif find("{tenantid}", issuer)>
		<cfif not reFind("^[0-9a-fA-F-]{36}$", c.tid ?: "")>
			<cfreturn "no tenant">
		</cfif>
		<cfset issuer = replace(issuer, "{tenantid}", c.tid)>
	</cfif>
	<cfif (c.iss ?: "") neq issuer>
		<cfreturn "wrong issuer (#c.iss ?: ''#)">
	</cfif>
	<cfif isArray(c.aud ?: "")>
		<cfset audiences = c.aud>
	<cfelse>
		<cfset audiences = [c.aud ?: ""]>
	</cfif>
	<cfif not arrayFind(audiences, clientId)>
		<cfreturn "not for this blog">
	</cfif>
	<cfif arrayLen(audiences) gt 1 and (c.azp ?: "") neq clientId>
		<cfreturn "wrong authorized party">
	</cfif>
	<!--- Five minutes either way for clocks that are a little off. --->
	<cfif not isNumeric(c.exp ?: "") or c.exp lt nowSeconds - 300>
		<cfreturn "expired">
	</cfif>
	<cfif isNumeric(c.iat ?: "") and c.iat gt nowSeconds + 300>
		<cfreturn "issued in the future">
	</cfif>
	<cfif (c.nonce ?: "") neq arguments.nonce>
		<cfreturn "wrong nonce">
	</cfif>
	<cfreturn "">
</cffunction>

<cffunction name="githubPerson" access="private" returntype="struct" output="false" hint="Who signed in with GitHub, from its API: { subject, email, emailVerified, name, picture }. The email is their primary one, and verified only when GitHub says so. An empty struct when GitHub can't be asked.">
	<cfargument name="accessToken" type="string" required="true">
	<cfset var user = "">
	<cfset var emails = "">
	<cfset var one = "">
	<cfset var person = { "subject": "", "email": "", "emailVerified": false, "name": "", "picture": "" }>
	<cftry>
		<!--- GitHub's API asks every caller to name itself (User-Agent): a plain product name, nothing about the blog. --->
		<cfhttp url="https://api.github.com/user" method="get" timeout="10" result="user" redirect="false">
			<cfhttpparam type="header" name="Authorization" value="Bearer #arguments.accessToken#">
			<cfhttpparam type="header" name="Accept" value="application/vnd.github+json">
			<cfhttpparam type="header" name="User-Agent" value="Galaxie-Blog">
		</cfhttp>
		<cfif left(user.statusCode, 3) neq "200" or not isJSON(user.fileContent)>
			<cflog file="galaxieMembers" type="warning" text="GitHub didn't say who signed in (#user.statusCode#).">
			<cfreturn {}>
		</cfif>
		<cfset user = deserializeJSON(user.fileContent)>
		<cfif not isStruct(user) or not isNumeric(user.id ?: "")>
			<cfreturn {}>
		</cfif>
		<cfset person.subject = toString(user.id)>
		<cfset person.name = left(reReplace(trim(isSimpleValue(user.name ?: "") and len(user.name ?: "") ? user.name : (user.login ?: "")), "[
<>]", "", "all"), 125)>
		<cfset person.picture = isSimpleValue(user.avatar_url ?: "") ? (user.avatar_url ?: "") : "">
		<!--- Member details (2026-11-19): their GitHub user name. Organizations and teams need another permission (step 4). --->
		<cfset person.details = { "username": isSimpleValue(user.login ?: "") ? (user.login ?: "") : "" }>
		<cfhttp url="https://api.github.com/user/emails" method="get" timeout="10" result="emails" redirect="false">
			<cfhttpparam type="header" name="Authorization" value="Bearer #arguments.accessToken#">
			<cfhttpparam type="header" name="Accept" value="application/vnd.github+json">
			<cfhttpparam type="header" name="User-Agent" value="Galaxie-Blog">
		</cfhttp>
		<cfif left(emails.statusCode, 3) eq "200" and isJSON(emails.fileContent) and isArray(deserializeJSON(emails.fileContent))>
			<cfloop array="#deserializeJSON(emails.fileContent)#" index="one">
				<cfif isStruct(one) and isBoolean(one.primary ?: "") and one.primary>
					<cfset person.email = one.email ?: "">
					<cfset person.emailVerified = isBoolean(one.verified ?: "") and one.verified>
				</cfif>
			</cfloop>
		</cfif>
		<cfreturn person>
		<cfcatch type="any">
			<cflog file="galaxieMembers" type="warning" text="GitHub couldn't be reached to finish a sign-in: #cfcatch.message#">
			<cfreturn {}>
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="personName" access="private" returntype="string" output="false" hint="The person's name from the token, or an empty string.">
	<cfargument name="claims" type="struct" required="true">
	<cfset var name = trim(arguments.claims.name ?: "")>
	<cfif not len(name)>
		<cfset name = trim((arguments.claims.given_name ?: "") & " " & (arguments.claims.family_name ?: ""))>
	</cfif>
	<cfreturn left(reReplace(name, "[\r\n<>]", "", "all"), 125)>
</cffunction>

<cffunction name="safeReturnUrl" access="private" returntype="string" output="false" hint="The page to come back to: only a page on this blog, and not the admin site, else the home page.">
	<cfargument name="returnUrl" type="string" required="true">
	<cfset var target = listFirst(trim(arguments.returnUrl), "##")>
	<!--- Not the admin site (owner 11-16): a member coming back to its sign-in page looked like they'd been sent to the admin. --->
	<cfif not len(target) or left(target, len(application.blogHostUrl) + 1) neq application.blogHostUrl & "/" or reFind("[\r\n<>""]", target)
		or reFindNoCase("^/admin([/?]|$)", mid(target, len(application.blogHostUrl) + 1, len(target)))>
		<cfreturn application.blogHostUrl & "/">
	</cfif>
	<cfreturn target>
</cffunction>

<cffunction name="rememberAttempt" access="private" returntype="void" output="false" hint="Keeps a sign-in attempt in the session by its state. At most five at once; anything older than 10 minutes goes.">
	<cfargument name="state" type="string" required="true">
	<cfargument name="attempt" type="struct" required="true">
	<cfset var key = "">
	<cfif not structKeyExists(session, "memberSignInAttempts") or not isStruct(session.memberSignInAttempts)>
		<cfset session.memberSignInAttempts = {}>
	</cfif>
	<cfloop collection="#session.memberSignInAttempts#" item="key">
		<cfif dateDiff("n", session.memberSignInAttempts[key].created, now()) gt 10>
			<cfset structDelete(session.memberSignInAttempts, key)>
		</cfif>
	</cfloop>
	<cfif structCount(session.memberSignInAttempts) gte 5>
		<cfset session.memberSignInAttempts = {}>
	</cfif>
	<cfset session.memberSignInAttempts[arguments.state] = arguments.attempt>
</cffunction>

<cffunction name="takeAttempt" access="private" returntype="struct" output="false" hint="The attempt for this state, removed so it can't be used again. An empty struct when there is none.">
	<cfargument name="state" type="string" required="true">
	<cfset var attempt = {}>
	<cfif not reFind("^[a-f0-9]{64}$", arguments.state) or not structKeyExists(session, "memberSignInAttempts") or not isStruct(session.memberSignInAttempts)
		or not structKeyExists(session.memberSignInAttempts, arguments.state)>
		<cfreturn {}>
	</cfif>
	<cfset attempt = session.memberSignInAttempts[arguments.state]>
	<cfset structDelete(session.memberSignInAttempts, arguments.state)>
	<cfreturn attempt>
</cffunction>

<cffunction name="pkceChallenge" access="private" returntype="string" output="false" hint="The PKCE S256 challenge: base64url of the SHA-256 of the verifier, without padding.">
	<cfargument name="verifier" type="string" required="true">
	<cfset var digest = binaryEncode(binaryDecode(hash(arguments.verifier, "SHA-256", "US-ASCII"), "hex"), "base64")>
	<cfreturn replace(replace(replace(digest, "+", "-", "all"), "/", "_", "all"), "=", "", "all")>
</cffunction>

<cffunction name="newToken" access="private" returntype="string" output="false" hint="64 hex characters (256 bits) from the platform's secure random generator.">
	<cfset var random = createObject("java", "java.security.SecureRandom").init()>
	<cfset var raw = javacast("byte[]", listToArray(repeatString("0,", 32)))>
	<cfset random.nextBytes(raw)>
	<cfreturn lCase(binaryEncode(raw, "hex"))>
</cffunction>

<cffunction name="signInService" access="private" returntype="any" output="false" hint="application.signIn (SignIn.cfc): the settings and encrypted secrets.">
	<cfif not structKeyExists(application, "signIn")>
		<cfset application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.SignIn" : "common.cfc.SignIn").init()>
	</cfif>
	<cfreturn application.signIn>
</cffunction>

</cfcomponent>
