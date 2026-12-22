component displayName="MemberSignIn" output="false" hint="Members sign in with an account they already have: Google, Microsoft, GitHub, or another OpenID Connect service (2026-11-14). Members only: never the admin site. The member itself is found or made by Members.cfc signInWithAccount." {

/*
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

	2026-11-21: converted from tags to script (no change in what it does).
*/

public any function init() output="false" {
	return this;
}

/* ********************************************************************************************************************
	The services
********************************************************************************************************************* */

public string function providerIds() output="false" hint="Every service, in the order the buttons show." {
	return "google,microsoft,github,oidc";
}

public struct function getProvider(required string providerId) output="false" hint="{ id, label, settingName, protocol (oidc or oauth2), discoveryUrl (oidc) or authorizeUrl and tokenUrl (oauth2), scope, trustsVerifiedEmail } for google, microsoft, github or oidc; an empty struct for anything else." {
	var si = signInService();
	var tenant = "";
	switch (lCase(arguments.providerId)) {
		case "google":
			return { "id": "google", "label": "Google", "settingName": "Google", "protocol": "oidc",
				"discoveryUrl": "https://accounts.google.com/.well-known/openid-configuration",
				"scope": "openid email profile", "trustsVerifiedEmail": true };
		case "microsoft":
			// common = personal and work or school accounts; organizations = work or school only; or one organization's id or domain.
			tenant = trim(si.getSetting("memberMicrosoftTenant", "common"));
			if (not reFind("^[A-Za-z0-9.-]{1,100}$", tenant)) {
				tenant = "common";
			}
			return { "id": "microsoft", "label": "Microsoft", "settingName": "Microsoft", "protocol": "oidc",
				"discoveryUrl": "https://login.microsoftonline.com/" & tenant & "/v2.0/.well-known/openid-configuration",
				"scope": "openid email profile" & (rulesUse("department,jobTitle,office,groups") ? " User.Read" : ""), "trustsVerifiedEmail": false };
		case "github":
			// GitHub marks each email as verified or not, and its word is trusted.
			return { "id": "github", "label": "GitHub", "settingName": "Github", "protocol": "oauth2", "discoveryUrl": "",
				"authorizeUrl": "https://github.com/login/oauth/authorize", "tokenUrl": "https://github.com/login/oauth/access_token",
				"scope": "read:user user:email" & (rulesUse("githubOrgs,githubTeams") ? " read:org" : ""), "trustsVerifiedEmail": true };
		case "oidc":
			// Another OpenID Connect service (Okta, Auth0, Keycloak...). Its email_verified is trusted: the blog owner chose it.
			return { "id": "oidc", "label": len(trim(si.getSetting("memberOidcLabel"))) ? trim(si.getSetting("memberOidcLabel")) : application.blog.t("signin.anotherAccount"), "settingName": "Oidc", "protocol": "oidc",
				"discoveryUrl": trim(si.getSetting("memberOidcDiscovery")),
				"scope": "openid email profile", "trustsVerifiedEmail": true };
	}
	return {};
}

public boolean function isOn(required string providerId) output="false" hint="Whether members can sign in with this service: member accounts on, the service turned on, and its client id and secret saved." {
	var p = getProvider(arguments.providerId);
	var si = "";
	if (structIsEmpty(p)) {
		return false;
	}
	try {
		if (not application.members.isEnabled()) {
			return false;
		}
		si = signInService();
		return si.getSetting("member" & p.settingName & "Enabled", "0") eq "1"
			and len(trim(si.getSetting("member" & p.settingName & "ClientId")))
			and len(si.getSecret("member" & p.settingName & "ClientSecret"))
			and (p.protocol eq "oauth2" or reFind("^https?://", p.discoveryUrl));
	} catch (any cfcatch) {
		return false;
	}
}

public array function getButtons() output="false" hint="[{ id, label, startUrl }] for the services that are on, for the member sign-in box." {
	var buttons = [];
	var id = "";
	for (id in listToArray(providerIds())) {
		if (isOn(id)) {
			arrayAppend(buttons, { "id": id, "label": getProvider(id).label, "startUrl": application.baseUrl & "/signin/" & id & "/?start=1" });
		}
	}
	// Windows, for people in the domain (2026-11-19, members-only step 5): IIS signs them in, so it's a plain link.
	try {
		if (createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.WindowsSignIn" : "models.WindowsSignIn").init(signInService()).isMembersOn()) {
			arrayAppend(buttons, { "id": "windows", "label": "Windows", "startUrl": application.baseUrl & "/signin/windows/member.cfm?start=1" });
		}
	} catch (any cfcatch) {}
	return buttons;
}

public string function redirectUri(required string providerId) output="false" hint="The address the service sends people back to. Registered with the service, so it must never change with the request." {
	return application.blogHostUrl & "/signin/" & lCase(arguments.providerId) & "/";
}

/* ********************************************************************************************************************
	The settings, for the Sign-in Options window (admin/adminInterface/signInOptions.cfm, Administrators only)
********************************************************************************************************************* */

public struct function getSettings() output="false" hint="{ membersOn, google: { enabled, clientId, secretSaved, redirectUri }, microsoft: {... tenant}, oidc: {... label, discovery} }. Secrets are never sent back: only whether one is saved." {
	var si = signInService();
	var result = { "membersOn": false, "accessHours": application.members.accessHours() };
	var id = "";
	var p = {};
	try {
		result.membersOn = application.members.isEnabled();
	} catch (any cfcatch) {}
	for (id in listToArray(providerIds())) {
		p = getProvider(id);
		result[id] = {
			"enabled": si.getSetting("member" & p.settingName & "Enabled", "0") eq "1",
			"clientId": si.getSetting("member" & p.settingName & "ClientId"),
			"secretSaved": len(si.getSecret("member" & p.settingName & "ClientSecret")) gt 0,
			"redirectUri": redirectUri(id)
		};
	}
	result.microsoft["tenant"] = si.getSetting("memberMicrosoftTenant", "common");
	result.oidc["label"] = si.getSetting("memberOidcLabel");
	result.oidc["discovery"] = si.getSetting("memberOidcDiscovery");
	return result;
}

public string function saveSettings(required struct settings) output="false" hint="Saves the services in settings (only the ones it has: { google: { enabled, clientId, clientSecret, clearSecret }, ... }). An empty clientSecret keeps the saved one. Returns an empty string when saved, or why not (nothing is saved then)." {
	var si = signInService();
	var id = "";
	var p = {};
	var s = {};
	var clientId = "";
	var secretWillBeSaved = false;
	// Check everything first, so a bad value never leaves half the settings saved.
	if (structKeyExists(arguments.settings, "accessHours") and not reFind("^[0-9]{1,4}$", trim(arguments.settings.accessHours))) {
		return "How long a work account's groups count should be a whole number of hours (0 = until the next sign-in).";
	}
	for (id in listToArray(providerIds())) {
		if (structKeyExists(arguments.settings, id) and isStruct(arguments.settings[id])) {
			p = getProvider(id);
			s = arguments.settings[id];
			clientId = trim(s.clientId ?: "");
			if (len(clientId) and not reFind("^[\x21-\x7E]{1,255}$", clientId)) {
				return "The " & p.label & " client ID doesn't look right: copy it again from " & p.label & ", without spaces.";
			}
			if (len(s.clientSecret ?: "") gt 500) {
				return "The " & p.label & " client secret is too long: copy it again from " & p.label & ".";
			}
			if (isBoolean(s.enabled ?: "") and s.enabled) {
				secretWillBeSaved = len(s.clientSecret ?: "") or (not (isBoolean(s.clearSecret ?: "") and s.clearSecret) and len(si.getSecret("member" & p.settingName & "ClientSecret")));
				if (not len(clientId) or not secretWillBeSaved) {
					return "To turn on " & p.label & ", fill in its client ID and client secret.";
				}
			}
			if (id eq "microsoft" and structKeyExists(s, "tenant") and not reFind("^[A-Za-z0-9.-]{1,100}$", trim(s.tenant))) {
				return "The Microsoft organization should be its domain (eg. uw.edu) or its tenant ID.";
			}
			if (id eq "oidc" and len(trim(s.discovery ?: "")) and not reFind("^https?://[^\s]{1,490}$", trim(s.discovery))) {
				return "The discovery address should start with https://.";
			}
			if (id eq "oidc" and isBoolean(s.enabled ?: "") and s.enabled and not len(trim(s.discovery ?: si.getSetting("memberOidcDiscovery")))) {
				return "To turn on " & p.label & ", fill in its discovery address.";
			}
		}
	}
	for (id in listToArray(providerIds())) {
		if (structKeyExists(arguments.settings, id) and isStruct(arguments.settings[id])) {
			p = getProvider(id);
			s = arguments.settings[id];
			si.setSetting("member" & p.settingName & "Enabled", (isBoolean(s.enabled ?: "") and s.enabled) ? "1" : "0");
			si.setSetting("member" & p.settingName & "ClientId", trim(s.clientId ?: ""));
			if (isBoolean(s.clearSecret ?: "") and s.clearSecret and not len(s.clientSecret ?: "")) {
				si.setSecret("member" & p.settingName & "ClientSecret", "");
			} else if (len(s.clientSecret ?: "")) {
				si.setSecret("member" & p.settingName & "ClientSecret", trim(s.clientSecret));
			}
			if (id eq "microsoft" and structKeyExists(s, "tenant")) {
				si.setSetting("memberMicrosoftTenant", trim(s.tenant));
			}
			if (id eq "oidc") {
				if (structKeyExists(s, "label")) { si.setSetting("memberOidcLabel", left(trim(s.label), 50)); }
				if (structKeyExists(s, "discovery")) { si.setSetting("memberOidcDiscovery", trim(s.discovery)); }
			}
		}
	}
	// How long a work account's groups count (2026-12-17, Members.cfc accessHours).
	if (structKeyExists(arguments.settings, "accessHours")) {
		si.setSetting("memberAccessHours", toString(int(arguments.settings.accessHours)));
	}
	// A changed address (Microsoft organization, discovery) is read again on the next sign-in.
	application.memberSignInDiscovery = {};
	return "";
}

/* ********************************************************************************************************************
	Step 1: send the person to the service
********************************************************************************************************************* */

public struct function startUrl(required string providerId, string returnUrl="", boolean remember="false", boolean again="false" hint="Someone already signed in here whose groups need checking again (2026-12-17): the service isn't told to ask which account, so it usually answers without a question.") output="false" hint="{ success, url, message }: where to send the person to sign in." {
	var result = { "success": false, "url": "", "message": "" };
	var p = getProvider(arguments.providerId);
	var doc = "";
	var state = "";
	var nonce = "";
	var verifier = "";
	var target = "";
	if (not isOn(arguments.providerId)) {
		result.message = application.blog.t("signin.error.accountUnavailable");
		return result;
	}
	doc = p.protocol eq "oauth2" ? { "authorization_endpoint": p.authorizeUrl } : getDiscovery(p);
	if (not len(doc.authorization_endpoint ?: "")) {
		result.message = application.blog.t("signin.error.unreachable", { provider: p.label });
		return result;
	}
	state = newToken();
	nonce = newToken();
	verifier = newToken() & newToken();
	rememberAttempt(state, { "provider": p.id, "nonce": nonce, "verifier": verifier, "returnUrl": safeReturnUrl(arguments.returnUrl), "remember": arguments.remember, "created": now() });
	target = doc.authorization_endpoint & (find("?", doc.authorization_endpoint) ? "&" : "?")
		& "response_type=code"
		& "&client_id=" & encodeForURL(trim(signInService().getSetting("member" & p.settingName & "ClientId")))
		& "&redirect_uri=" & encodeForURL(redirectUri(p.id))
		& "&scope=" & encodeForURL(p.scope)
		& "&state=" & state
		& (p.protocol eq "oidc" ? "&nonce=" & nonce : "")
		& "&code_challenge=" & pkceChallenge(verifier)
		& "&code_challenge_method=S256"
		& (p.protocol eq "oidc" and not arguments.again ? "&prompt=select_account" : "");
	result.success = true;
	result.url = target;
	return result;
}

/* ********************************************************************************************************************
	Step 2: the service sends them back
********************************************************************************************************************* */

public struct function finish(required string providerId, required struct answer hint="The url scope of the return trip: code and state, or error.", string userAgent="", string ipAddress="" hint="For the limit on emailed links (Microsoft's confirm step).") output="false" hint="Checks the service's answer and signs the member in. { success, message, returnUrl }." {
	var p = getProvider(arguments.providerId);
	var result = { "success": false, "pending": false, "message": "", "returnUrl": application.blogHostUrl & "/" };
	var person = {};
	var attempt = {};
	var doc = "";
	var tokens = "";
	var claims = "";
	var check = "";
	var signedIn = "";
	var failed = "";
	if (structIsEmpty(p)) {
		result.message = application.blog.t("signin.error.accountUnavailable");
		return result;
	}
	attempt = takeAttempt(arguments.answer.state ?: "");
	if (not structIsEmpty(attempt)) {
		result.returnUrl = attempt.returnUrl;
		// This address has no language of its own: the one of the page they came from (5.35).
		application.blog.useLanguageOf(attempt.returnUrl);
	}
	failed = application.blog.t("signin.error.provider", { provider: p.label });
	if (len(arguments.answer.error ?: "")) {
		// The service's own reason goes to the log for the blog owner (eg. a return address that doesn't match).
		if (arguments.answer.error neq "access_denied") {
			cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#p.label# sent back an error: #left(reReplace(arguments.answer.error & ' ' & (arguments.answer.error_description ?: ''), '[\r\n]', ' ', 'all'), 400)#");
		}
		result.message = arguments.answer.error eq "access_denied" ? application.blog.t("signin.error.declined", { provider: p.label }) : failed;
		return result;
	}
	// The state must be one this browser asked for, for this service, in the last 10 minutes, and is good once.
	if (structIsEmpty(attempt) or attempt.provider neq p.id or dateDiff("n", attempt.created, now()) gt 10) {
		result.message = application.blog.t("signin.error.attemptExpired");
		return result;
	}
	/* Any printable characters: Microsoft's codes for personal accounts have ! * and $ in them (2026-11-15). The code only goes
	back to the service, as an encoded form field. */
	if (not isOn(p.id)) {
		cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#p.label# sign-in refused: the service isn't turned on.");
		result.message = failed;
		return result;
	}
	if (not reFind("^[!-~]{1,4000}$", arguments.answer.code ?: "")) {
		cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#p.label# sign-in refused: the code it sent back isn't one Galaxie can use (#len(arguments.answer.code ?: '')# characters).");
		result.message = failed;
		return result;
	}
	if (p.protocol eq "oauth2") {
		// GitHub: no ID token; the access token asks its API who the person is, once.
		tokens = redeemCode(p, { "token_endpoint": p.tokenUrl }, arguments.answer.code, attempt.verifier);
		if (not len(tokens.access_token ?: "")) {
			if (len(tokens.error ?: "")) { cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#p.label# refused the sign-in code: #tokens.error# #tokens.error_description ?: ''#"); }
			result.message = failed;
			return result;
		}
		person = githubPerson(tokens.access_token);
		// Organizations and teams (step 4): only asked for when a group rule looks at them.
		if (not structIsEmpty(person) and rulesUse("githubOrgs,githubTeams")) {
			structAppend(person.details, githubMemberships(tokens.access_token), true);
		}
	} else {
		doc = getDiscovery(p);
		tokens = redeemCode(p, doc, arguments.answer.code, attempt.verifier);
		if (not len(tokens.id_token ?: "")) {
			result.message = failed;
			return result;
		}
		claims = readIdToken(tokens.id_token);
		check = checkClaims(p, doc, claims, attempt.nonce);
		if (len(check)) {
			cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#p.label# sign-in refused: #check#");
			result.message = failed;
			return result;
		}
		person = {
			"subject": claims.sub,
			"email": isSimpleValue(claims.email ?: "") ? (claims.email ?: "") : "",
			"emailVerified": p.trustsVerifiedEmail and isBoolean(claims.email_verified ?: "") and claims.email_verified,
			"name": personName(claims),
			"picture": isSimpleValue(claims.picture ?: "") ? (claims.picture ?: "") : ""
		};
		person.details = memberDetailsFromClaims(p.id, claims);
		/* Groups Microsoft left out of the token (2026-12-17). It does that for someone in more than about 200 groups, and when the app
		registration isn't set to send them. Only when a group rule looks at them, Microsoft Graph is asked instead; that works when the
		organization gave the app GroupMember.Read.All. When the list was left out for its length and Graph can't give it, nothing is said
		about their groups: the last known list stays, and stops counting once it's older than the limit (Members.cfc accessHours). */
		if (p.id eq "microsoft" and not len(person.details.groups)) {
			local.leftOut = groupsLeftOut(claims);
			local.asked = rulesUse("groups") and len(tokens.access_token ?: "") ? microsoftGroups(tokens.access_token) : { "known": false, "groups": "", "why": "" };
			if (local.asked.known) {
				person.details.groups = local.asked.groups;
			} else if (local.leftOut) {
				structDelete(person.details, "groups");
				if (rulesUse("groups")) {
					cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "Microsoft left out someone's groups because they are in very many, and Microsoft Graph didn't give them (#local.asked.why#). Give the app the GroupMember.Read.All permission, or use app roles.");
				}
			}
		}
		// Department, job title and office (step 4): from Microsoft Graph, only when a group rule looks at them.
		if (p.id eq "microsoft" and len(tokens.access_token ?: "") and rulesUse("department,jobTitle,office")) {
			structAppend(person.details, microsoftProfile(tokens.access_token), true);
		}
		/* Some Microsoft work or school accounts have no email claim: their sign-in name is usually their address. It is only
		used after the emailed link proves it. */
		if (p.id eq "microsoft" and not len(person.email) and isValid("email", claims.preferred_username ?: "")) {
			person.email = claims.preferred_username;
		}
	}
	if (structIsEmpty(person) or not len(person.subject ?: "")) {
		result.message = failed;
		return result;
	}
	signedIn = application.members.signInWithAccount(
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
		details = person.details ?: {});
	result.success = signedIn.success;
	result.pending = signedIn.pending ?: false;
	result.message = signedIn.message;
	return result;
}

private boolean function rulesUse(required string detailList) output="false" hint="Whether a group rule looks at one of these details (step 4)." {
	return structKeyExists(application, "memberGroups") and application.memberGroups.rulesUse(arguments.detailList);
}

public boolean function groupsLeftOut(required struct claims) output="false" hint="Whether Microsoft says this person has groups but left the list out of the token (2026-12-17): _claim_names with groups in it, or hasgroups." {
	var names = arguments.claims["_claim_names"] ?: "";
	var has = arguments.claims["hasgroups"] ?: false;
	return (isStruct(names) and structKeyExists(names, "groups")) or (isSimpleValue(has) and isBoolean(has) and has);
}

private struct function microsoftGroups(required string accessToken) output="false" hint="{ known, groups, why }: the IDs of the Microsoft groups the person is in, also through other groups (Microsoft Graph getMemberGroups, up to 11,000). known is false when Graph refuses or can't be reached." {
	var found = { "known": false, "groups": "", "why": "" };
	var answer = "";
	var list = "";
	try {
		cfhttp(url="https://graph.microsoft.com/v1.0/me/getMemberGroups", method="post", timeout="15", result="answer", redirect="false") {
			cfhttpparam(type="header", name="Authorization", value="Bearer #arguments.accessToken#");
			cfhttpparam(type="header", name="Content-Type", value="application/json");
			cfhttpparam(type="body", value='{"securityEnabledOnly": true}');
		}
		found.why = "status " & answer.statusCode;
		if (left(answer.statusCode, 3) eq "200" and isJSON(answer.fileContent)) {
			list = deserializeJSON(answer.fileContent);
			if (isStruct(list) and isArray(list.value ?: "")) {
				found.groups = listOf(list.value);
				found.known = true;
			}
		}
	} catch (any cfcatch) { found.why = cfcatch.message; }
	return found;
}

private string function listOf(required array values) output="false" hint="A list of names as one text, name, name. A comma in a name becomes a semicolon, so one group named 'Sales, Staff' can't pass for a group named Staff (MemberGroups.cfc conditionMatches reads it the same way)." {
	var names = [];
	var one = "";
	for (one in arguments.values) {
		if (not isNull(one) and isSimpleValue(one) and len(trim(toString(one)))) {
			arrayAppend(names, replace(trim(toString(one)), ",", ";", "all"));
		}
	}
	return arrayToList(names, ", ");
}

private struct function githubMemberships(required string accessToken) output="false" hint="{ githubOrgs, githubTeams (org/team) } from GitHub's API. One that GitHub didn't answer is left out, so the last known value stays (2026-12-17); one that came back empty clears it." {
	var found = {};
	var answer = "";
	var list = [];
	var item = "";
	try {
		cfhttp(url="https://api.github.com/user/orgs?per_page=100", method="get", timeout="10", result="answer", redirect="false") {
			cfhttpparam(type="header", name="Authorization", value="Bearer #arguments.accessToken#");
			cfhttpparam(type="header", name="Accept", value="application/vnd.github+json");
			cfhttpparam(type="header", name="User-Agent", value="Galaxie-Blog");
		}
		if (left(answer.statusCode, 3) eq "200" and isJSON(answer.fileContent)) {
			for (item in deserializeJSON(answer.fileContent)) {
				if (isStruct(item) and isSimpleValue(item.login ?: "")) { arrayAppend(list, item.login); }
			}
			found["githubOrgs"] = listOf(list);
		}
		list = [];
		cfhttp(url="https://api.github.com/user/teams?per_page=100", method="get", timeout="10", result="answer", redirect="false") {
			cfhttpparam(type="header", name="Authorization", value="Bearer #arguments.accessToken#");
			cfhttpparam(type="header", name="Accept", value="application/vnd.github+json");
			cfhttpparam(type="header", name="User-Agent", value="Galaxie-Blog");
		}
		if (left(answer.statusCode, 3) eq "200" and isJSON(answer.fileContent)) {
			for (item in deserializeJSON(answer.fileContent)) {
				if (isStruct(item) and isSimpleValue(item.slug ?: "") and isStruct(item.organization ?: "")) { arrayAppend(list, (item.organization.login ?: "") & "/" & item.slug); }
			}
			found["githubTeams"] = listOf(list);
		}
	} catch (any cfcatch) { cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "GitHub organizations couldn't be read: #cfcatch.message#"); }
	return found;
}

private struct function microsoftProfile(required string accessToken) output="false" hint="{ department, jobTitle, office } from Microsoft Graph /me. An empty struct when Graph didn't answer, so the last known values stay (2026-12-17)." {
	var found = {};
	var answer = "";
	var me = "";
	try {
		cfhttp(url="https://graph.microsoft.com/v1.0/me?$select=department,jobTitle,officeLocation", method="get", timeout="10", result="answer", redirect="false") {
			cfhttpparam(type="header", name="Authorization", value="Bearer #arguments.accessToken#");
		}
		if (left(answer.statusCode, 3) eq "200" and isJSON(answer.fileContent)) {
			me = deserializeJSON(answer.fileContent);
			found["department"] = isSimpleValue(me.department ?: "") ? (me.department ?: "") : "";
			found["jobTitle"] = isSimpleValue(me.jobTitle ?: "") ? (me.jobTitle ?: "") : "";
			found["office"] = isSimpleValue(me.officeLocation ?: "") ? (me.officeLocation ?: "") : "";
		}
	} catch (any cfcatch) { cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "The Microsoft profile couldn't be read: #cfcatch.message#"); }
	return found;
}

private struct function memberDetailsFromClaims(required string providerId, required struct claims) output="false"
		hint="Member details from an ID token (2026-11-19, members-only step 2): first and last name, user name, organization (Microsoft's tenant ID, a Google Workspace domain), roles and groups. Lists become comma lists; anything that isn't text or a list of text is left out." {
	var c = arguments.claims;
	var details = {};
	var textOf = function (value) {
		if (isNull(value)) { return ""; }
		if (isSimpleValue(value)) { return trim(toString(value)); }
		if (isArray(value)) { return listOf(value); }
		return "";
	};
	details["firstName"] = textOf(c.given_name ?: "");
	details["lastName"] = textOf(c.family_name ?: "");
	details["username"] = textOf(c.preferred_username ?: "");
	if (arguments.providerId eq "microsoft") {
		// The organization's tenant ID. Personal Microsoft accounts all share one (9188040d-...), so it says "personal account".
		details["organization"] = textOf(c.tid ?: "") eq "9188040d-6c67-4c5b-b112-36a304b66dad" ? "Personal Microsoft account" : textOf(c.tid ?: "");
	} else if (arguments.providerId eq "google") {
		// Only Google Workspace accounts have hd, the company's domain, confirmed by Google.
		details["organization"] = textOf(c.hd ?: "");
	}
	// Roles: Entra app roles (roles), Keycloak realm roles (realm_access.roles). Groups: Entra and Keycloak (groups).
	details["roles"] = textOf(c.roles ?: "");
	if (not len(details["roles"]) and isStruct(c.realm_access ?: "")) {
		details["roles"] = textOf(c.realm_access.roles ?: "");
	}
	details["groups"] = textOf(c.groups ?: "");
	return details;
}

/* ********************************************************************************************************************
	The pieces
********************************************************************************************************************* */

private struct function getDiscovery(required struct provider) output="false" hint="The service's OpenID configuration (its addresses and issuer), kept for an hour. An empty struct when it can't be read." {
	var key = hash(arguments.provider.discoveryUrl, "SHA-256");
	var http = "";
	var doc = "";
	if (not structKeyExists(application, "memberSignInDiscovery")) {
		application.memberSignInDiscovery = {};
	}
	if (structKeyExists(application.memberSignInDiscovery, key) and dateDiff("n", application.memberSignInDiscovery[key].fetched, now()) lt 60) {
		return application.memberSignInDiscovery[key].doc;
	}
	try {
		cfhttp(url=arguments.provider.discoveryUrl, method="get", timeout="10", result="http", redirect="false");
		if (left(http.statusCode, 3) neq "200" or not isJSON(http.fileContent)) {
			cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#arguments.provider.label# configuration couldn't be read (#http.statusCode#).");
			return {};
		}
		doc = deserializeJSON(http.fileContent);
		if (not isStruct(doc) or not len(doc.authorization_endpoint ?: "") or not len(doc.token_endpoint ?: "") or not len(doc.issuer ?: "")) {
			return {};
		}
		application.memberSignInDiscovery[key] = { "doc": doc, "fetched": now() };
		return doc;
	} catch (any cfcatch) {
		cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#arguments.provider.label# configuration couldn't be read: #cfcatch.message#");
		return {};
	}
}

private struct function redeemCode(required struct provider, required struct doc, required string code, required string verifier) output="false" hint="Trades the one-time code for the tokens, server to server. An empty struct when the service says no." {
	var si = signInService();
	var http = "";
	var answer = "";
	if (not len(arguments.doc.token_endpoint ?: "")) {
		return {};
	}
	try {
		cfhttp(url=arguments.doc.token_endpoint, method="post", timeout="15", result="http", redirect="false") {
			cfhttpparam(type="header", name="Accept", value="application/json");
			cfhttpparam(type="formfield", name="grant_type", value="authorization_code");
			cfhttpparam(type="formfield", name="code", value=arguments.code);
			cfhttpparam(type="formfield", name="redirect_uri", value=redirectUri(arguments.provider.id));
			cfhttpparam(type="formfield", name="client_id", value=trim(si.getSetting('member' & arguments.provider.settingName & 'ClientId')));
			cfhttpparam(type="formfield", name="client_secret", value=si.getSecret('member' & arguments.provider.settingName & 'ClientSecret'));
			cfhttpparam(type="formfield", name="code_verifier", value=arguments.verifier);
		}
		if (left(http.statusCode, 3) neq "200" or not isJSON(http.fileContent)) {
			// The service's own error code helps the blog owner (eg. invalid_client = the secret is wrong); never the secret.
			answer = isJSON(http.fileContent) ? deserializeJSON(http.fileContent) : {};
			cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#arguments.provider.label# refused the sign-in code (#http.statusCode#): #isStruct(answer) ? (answer.error ?: '') & ' ' & (answer.error_description ?: '') : ''#");
			return {};
		}
		answer = deserializeJSON(http.fileContent);
		return isStruct(answer) ? answer : {};
	} catch (any cfcatch) {
		cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#arguments.provider.label# couldn't be reached to finish a sign-in: #cfcatch.message#");
		return {};
	}
}

private struct function readIdToken(required string idToken) output="false" hint="The claims in an ID token (the middle part of the JWT). An empty struct when it isn't one." {
	var part = "";
	var claims = "";
	if (listLen(arguments.idToken, ".") neq 3) {
		return {};
	}
	try {
		part = replace(replace(listGetAt(arguments.idToken, 2, "."), "-", "+", "all"), "_", "/", "all");
		part = part & repeatString("=", (4 - len(part) mod 4) mod 4);
		claims = deserializeJSON(charsetEncode(binaryDecode(part, "base64"), "utf-8"));
		return isStruct(claims) ? claims : {};
	} catch (any cfcatch) {
		return {};
	}
}

private string function checkClaims(required struct provider, required struct doc, required struct claims, required string nonce) output="false" hint="Why the ID token can't be used, or an empty string when it's fine." {
	var c = arguments.claims;
	var issuer = arguments.doc.issuer ?: "";
	var clientId = trim(signInService().getSetting("member" & arguments.provider.settingName & "ClientId"));
	var audiences = [];
	var nowSeconds = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000);
	if (structIsEmpty(c) or not len(c.sub ?: "") or len(c.sub) gt 255) {
		return "no subject";
	}
	/* Microsoft's shared addresses (common, organizations) name the issuer with a {tenantid} placeholder: it is the person's
	own organization, which the token carries as tid. */
	if (find("{tenantid}", issuer)) {
		if (not reFind("^[0-9a-fA-F-]{36}$", c.tid ?: "")) {
			return "no tenant";
		}
		issuer = replace(issuer, "{tenantid}", c.tid);
	}
	if ((c.iss ?: "") neq issuer) {
		return "wrong issuer (#c.iss ?: ''#)";
	}
	if (isArray(c.aud ?: "")) {
		audiences = c.aud;
	} else {
		audiences = [c.aud ?: ""];
	}
	if (not arrayFind(audiences, clientId)) {
		return "not for this blog";
	}
	if (arrayLen(audiences) gt 1 and (c.azp ?: "") neq clientId) {
		return "wrong authorized party";
	}
	// Five minutes either way for clocks that are a little off.
	if (not isNumeric(c.exp ?: "") or c.exp lt nowSeconds - 300) {
		return "expired";
	}
	if (isNumeric(c.iat ?: "") and c.iat gt nowSeconds + 300) {
		return "issued in the future";
	}
	if ((c.nonce ?: "") neq arguments.nonce) {
		return "wrong nonce";
	}
	return "";
}

private struct function githubPerson(required string accessToken) output="false" hint="Who signed in with GitHub, from its API: { subject, email, emailVerified, name, picture }. The email is their primary one, and verified only when GitHub says so. An empty struct when GitHub can't be asked." {
	var user = "";
	var emails = "";
	var one = "";
	var person = { "subject": "", "email": "", "emailVerified": false, "name": "", "picture": "" };
	try {
		// GitHub's API asks every caller to name itself (User-Agent): a plain product name, nothing about the blog.
		cfhttp(url="https://api.github.com/user", method="get", timeout="10", result="user", redirect="false") {
			cfhttpparam(type="header", name="Authorization", value="Bearer #arguments.accessToken#");
			cfhttpparam(type="header", name="Accept", value="application/vnd.github+json");
			cfhttpparam(type="header", name="User-Agent", value="Galaxie-Blog");
		}
		if (left(user.statusCode, 3) neq "200" or not isJSON(user.fileContent)) {
			cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "GitHub didn't say who signed in (#user.statusCode#).");
			return {};
		}
		user = deserializeJSON(user.fileContent);
		if (not isStruct(user) or not isNumeric(user.id ?: "")) {
			return {};
		}
		person.subject = toString(user.id);
		person.name = left(reReplace(trim(isSimpleValue(user.name ?: "") and len(user.name ?: "") ? user.name : (user.login ?: "")), "[
<>]", "", "all"), 125);
		person.picture = isSimpleValue(user.avatar_url ?: "") ? (user.avatar_url ?: "") : "";
		// Member details (2026-11-19): their GitHub user name. Organizations and teams need another permission (step 4).
		person.details = { "username": isSimpleValue(user.login ?: "") ? (user.login ?: "") : "" };
		cfhttp(url="https://api.github.com/user/emails", method="get", timeout="10", result="emails", redirect="false") {
			cfhttpparam(type="header", name="Authorization", value="Bearer #arguments.accessToken#");
			cfhttpparam(type="header", name="Accept", value="application/vnd.github+json");
			cfhttpparam(type="header", name="User-Agent", value="Galaxie-Blog");
		}
		if (left(emails.statusCode, 3) eq "200" and isJSON(emails.fileContent) and isArray(deserializeJSON(emails.fileContent))) {
			for (one in deserializeJSON(emails.fileContent)) {
				if (isStruct(one) and isBoolean(one.primary ?: "") and one.primary) {
					person.email = one.email ?: "";
					person.emailVerified = isBoolean(one.verified ?: "") and one.verified;
				}
			}
		}
		return person;
	} catch (any cfcatch) {
		cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "GitHub couldn't be reached to finish a sign-in: #cfcatch.message#");
		return {};
	}
}

private string function personName(required struct claims) output="false" hint="The person's name from the token, or an empty string." {
	var name = trim(arguments.claims.name ?: "");
	if (not len(name)) {
		name = trim((arguments.claims.given_name ?: "") & " " & (arguments.claims.family_name ?: ""));
	}
	return left(reReplace(name, "[\r\n<>]", "", "all"), 125);
}

private string function safeReturnUrl(required string returnUrl) output="false" hint="The page to come back to: only a page on this blog, and not the admin site, else the home page." {
	var target = listFirst(trim(arguments.returnUrl), "##");
	// Not the admin site (owner 11-16): a member coming back to its sign-in page looked like they'd been sent to the admin.
	if (not len(target) or left(target, len(application.blogHostUrl) + 1) neq application.blogHostUrl & "/" or reFind("[\r\n<>""]", target)
		or reFindNoCase("^/admin([/?]|$)", mid(target, len(application.blogHostUrl) + 1, len(target)))) {
		return application.blogHostUrl & "/";
	}
	return target;
}

private void function rememberAttempt(required string state, required struct attempt) output="false" hint="Keeps a sign-in attempt in the session by its state. At most five at once; anything older than 10 minutes goes." {
	var key = "";
	if (not structKeyExists(session, "memberSignInAttempts") or not isStruct(session.memberSignInAttempts)) {
		session.memberSignInAttempts = {};
	}
	cfloop(collection=session.memberSignInAttempts, item="key") {
		if (dateDiff("n", session.memberSignInAttempts[key].created, now()) gt 10) {
			structDelete(session.memberSignInAttempts, key);
		}
	}
	if (structCount(session.memberSignInAttempts) gte 5) {
		session.memberSignInAttempts = {};
	}
	session.memberSignInAttempts[arguments.state] = arguments.attempt;
}

private struct function takeAttempt(required string state) output="false" hint="The attempt for this state, removed so it can't be used again. An empty struct when there is none." {
	var attempt = {};
	if (not reFind("^[a-f0-9]{64}$", arguments.state) or not structKeyExists(session, "memberSignInAttempts") or not isStruct(session.memberSignInAttempts)
		or not structKeyExists(session.memberSignInAttempts, arguments.state)) {
		return {};
	}
	attempt = session.memberSignInAttempts[arguments.state];
	structDelete(session.memberSignInAttempts, arguments.state);
	return attempt;
}

private string function pkceChallenge(required string verifier) output="false" hint="The PKCE S256 challenge: base64url of the SHA-256 of the verifier, without padding." {
	var digest = binaryEncode(binaryDecode(hash(arguments.verifier, "SHA-256", "US-ASCII"), "hex"), "base64");
	return replace(replace(replace(digest, "+", "-", "all"), "/", "_", "all"), "=", "", "all");
}

private string function newToken() output="false" hint="64 hex characters (256 bits) from the platform's secure random generator." {
	var random = createObject("java", "java.security.SecureRandom").init();
	var raw = javacast("byte[]", listToArray(repeatString("0,", 32)));
	random.nextBytes(raw);
	return lCase(binaryEncode(raw, "hex"));
}

private any function signInService() output="false" hint="application.signIn (SignIn.cfc): the settings and encrypted secrets." {
	if (not structKeyExists(application, "signIn")) {
		application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
	}
	return application.signIn;
}

}
