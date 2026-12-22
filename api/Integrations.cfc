/*
	Integrations (2026-11-22): what the Integrations window (window 133) calls. Outgoing webhooks, and the public
	API's tokens (2026-11-23). Custom feeds (2026-12-14). Every function needs a signed-in user who may change server settings (EditServerSetting) and the
	window's token. The answers are JSON made here (returnformat plain), so they look the same on Lucee and Adobe ColdFusion.
	The work is in models/services/Webhooks.cfc (application.blog.webhooks) and PublicApi.cfc (application.blog.publicApi).
*/
component displayName="Integrations" extends="ApiBase" output="false" hint="Outgoing webhooks (2026-11-22): what the Integrations window calls. Called by the browser." {

	private boolean function allowed(required string csrfToken) output="false" {
		secureFunction("EditServerSetting");
		return len(arguments.csrfToken) and verifyCsrfToken(arguments.csrfToken);
	}

	private string function answer(required struct response) output="false" {
		return serializeJSON(arguments.response);
	}

	private string function refused() output="false" {
		return answer({ "success": false, "message": "Your session ran out. Sign in again and try once more." });
	}

	remote string function getWebhooks(string csrfToken = "") returnformat="plain" output="false" hint="Every webhook (no secrets) and the events they can ask for." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({ "success": true, "webhooks": application.blog.webhooks.getWebhooks(), "events": application.blog.webhooks.getEventList() });
	}

	remote string function saveWebhook(string csrfToken = "", numeric webhookId = 0, string name = "", string url = "", string events = "*", boolean active = true) returnformat="plain" output="false" hint="Adds or changes a webhook. A new one answers with its secret, once." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer(application.blog.webhooks.saveWebhook(webhookId = arguments.webhookId, name = arguments.name, url = arguments.url, events = arguments.events, active = arguments.active));
	}

	remote string function newWebhookSecret(string csrfToken = "", numeric webhookId = 0) returnformat="plain" output="false" hint="A new secret for a webhook (shown once); the old one stops working." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer(application.blog.webhooks.newSecret(arguments.webhookId));
	}

	remote string function deleteWebhook(string csrfToken = "", numeric webhookId = 0) returnformat="plain" output="false" hint="Removes a webhook and its delivery log." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({ "success": application.blog.webhooks.deleteWebhook(arguments.webhookId) });
	}

	remote string function getWebhookDeliveries(string csrfToken = "", numeric webhookId = 0) returnformat="plain" output="false" hint="The last 50 deliveries of a webhook." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({ "success": true, "deliveries": application.blog.webhooks.getDeliveries(arguments.webhookId) });
	}

	remote string function sendWebhookTest(string csrfToken = "", numeric webhookId = 0) returnformat="plain" output="false" hint="Sends a webhook.test event to one webhook now." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer(application.blog.webhooks.sendTest(arguments.webhookId));
	}

	// API tokens (2026-11-23, public API v1): models/services/PublicApi.cfc.

	remote string function getApiTokens(string csrfToken = "") returnformat="plain" output="false" hint="Every API token (never the token itself), the parts a token can read, and the API's addresses." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		local.users = [];
		for (local.user in ormExecuteQuery("FROM Users u WHERE u.Active = :active ORDER BY u.UserName", { active: javaCast("boolean", true) })) {
			arrayAppend(local.users, { "userId": local.user.getUserId(), "name": trim((local.user.getFirstName() ?: "") & " " & (local.user.getLastName() ?: "")) & " (" & local.user.getUserName() & ")" });
		}
		return answer({ "success": true, "tokens": application.blog.publicApi.getTokens(), "scopes": application.blog.publicApi.getScopeList(), "users": local.users,
			"writesOn": application.blog.publicApi.writesAllowed(),
			"trustedOn": application.blog.approvals.trustedPublishingOn(), "myUserId": val(session.userId ?: 0),
			"apiUrl": application.blog.publicApi.getBaseUrl(), "docsUrl": (application.blogHostUrl ?: "") & "/api/v1/docs.cfm" });
	}

	remote string function saveApiToken(string csrfToken = "", numeric tokenId = 0, string name = "", string scopes = "", string allowedOrigins = "", numeric userId = 0, string authorIds = "", boolean trusted = false, string ends = "keep") returnformat="plain" output="false" hint="Adds or changes an API token. A new one answers with the token, once. userId: the user a token that may change things works as; authorIds: the authors it may write drafts for (2026-12-09); trusted: its publish requests for the signed-in user's own posts are done at once (2026-12-10)." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer(application.blog.publicApi.saveToken(tokenId = arguments.tokenId, name = arguments.name, scopes = arguments.scopes, allowedOrigins = arguments.allowedOrigins, userId = arguments.userId, authorIds = arguments.authorIds, trusted = arguments.trusted, createdBy = val(session.userId ?: 0), ends = arguments.ends));
	}

	remote string function setTrustedPublishing(string csrfToken = "", boolean trustedOn = true) returnformat="plain" output="false" hint="Turns trusted publishing on or off for every token at once (2026-12-10). Off: every publish waits for approval again." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		application.blog.approvals.setTrustedPublishing(arguments.trustedOn);
		return answer({ "success": true, "trustedOn": application.blog.approvals.trustedPublishingOn() });
	}

	remote string function setApiWrites(string csrfToken = "", boolean writesOn = true) returnformat="plain" output="false" hint="Turns changes made with tokens on or off for every token at once (2026-12-09, the kill switch). Reading goes on." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		application.blog.publicApi.setWritesAllowed(arguments.writesOn);
		return answer({ "success": true, "writesOn": application.blog.publicApi.writesAllowed() });
	}

	remote string function getApiActions(string csrfToken = "") returnformat="plain" output="false" hint="The last 100 changes made with tokens, refused ones too (2026-12-09)." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({ "success": true, "actions": application.blog.publicApi.getActions(100) });
	}

	remote string function undoApiAction(string csrfToken = "", numeric actionId = 0) returnformat="plain" output="false" hint="Undoes an organizing change made with a token (2026-12-10): a category, tag or collection, a post's categories and tags, the order of a collection or the home page. { success, message }." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		local.result = application.blog.publicApi.undoAction(sessionActor(), val(arguments.actionId));
		if (local.result.success) {
			cflog(file="galaxieApi", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName ?: ''# undid change #val(arguments.actionId)# made with a token.");
		}
		return answer(local.result);
	}

	remote string function revokeApiToken(string csrfToken = "", numeric tokenId = 0) returnformat="plain" output="false" hint="Revokes an API token: refused from now on." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({ "success": application.blog.publicApi.revokeToken(arguments.tokenId) });
	}

	remote string function deleteApiToken(string csrfToken = "", numeric tokenId = 0) returnformat="plain" output="false" hint="Removes an API token from the list." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({ "success": application.blog.publicApi.deleteToken(arguments.tokenId) });
	}

	remote string function sendWebhookAgain(string csrfToken = "", numeric deliveryId = 0) returnformat="plain" output="false" hint="Sends one delivery again now." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer(application.blog.webhooks.sendAgain(arguments.deliveryId));
	}

	// Your profiles (2026-12-13): the blog's own accounts elsewhere (models/services/SocialProfiles.cfc).

	remote string function getProfiles(string csrfToken = "") returnformat="plain" output="false" hint="Every network in the owner's order with its saved address and a suggestion, and the switches." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not structKeyExists(application.blog, "socialProfiles")) {
			return answer({ "success": false, "message": "Open the site with ?reinit=1 once, so the new files are used." });
		}
		return answer({ "success": true, "settings": application.blog.socialProfiles.getForAdmin() });
	}

	// Post to social media's follow prompt (2026-12-14): after its Save, offer each enabled network that isn't in Your profiles yet.
	remote string function getFollowPrompts(string csrfToken = "", string keys = "", string accounts = "{}", boolean knownOnly = false) returnformat="plain" output="false" hint="The networks (a list of keys) to offer a Your profiles address for: { success, prompts: [{ key, label, icon, hint, url }] }." {
		var found = {};
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not structKeyExists(application.blog, "socialProfiles")) {
			return answer({ "success": false, "prompts": [] });
		}
		// accounts: the names Test connection just found, { network: "@name" }. knownOnly: only the networks with an address to offer.
		try {
			found = deserializeJSON(left(arguments.accounts, 3000));
		} catch (any jsonError) {
			found = {};
		}
		return answer({ "success": true, "prompts": application.blog.socialProfiles.getFollowPrompts(left(arguments.keys, 300), isStruct(found) ? found : {}, arguments.knownOnly) });
	}

	remote string function answerFollowPrompt(string csrfToken = "", string key = "", boolean add = false, string url = "", boolean offered = true) returnformat="plain" output="false" hint="Add (the address typed) or Cancel; that network isn't asked about again. { success, message, url }." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not structKeyExists(application.blog, "socialProfiles")) {
			return answer({ "success": false, "message": "Open the site with ?reinit=1 once, so the new files are used." });
		}
		return answer(application.blog.socialProfiles.answerFollowPrompt(arguments.key, arguments.add, left(arguments.url, 500), arguments.offered));
	}

	remote string function saveProfiles(string csrfToken = "", string urls = "{}", string order = "", boolean inMenu = false, boolean followNames = false, boolean followPod = false, string followMenu = "") returnformat="plain" output="false" hint="Saves the profiles (urls: JSON, { key: what was typed }), their order (a list of keys) and the switches (inMenu: icons in the header; followMenu: the Follow us on submenu, true or false, blank leaves it as it is). { success, message, problems, settings }." {
		var typed = {};
		var result = {};
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not structKeyExists(application.blog, "socialProfiles")) {
			return answer({ "success": false, "message": "Open the site with ?reinit=1 once, so the new files are used." });
		}
		try {
			typed = deserializeJSON(arguments.urls);
		} catch (any jsonError) {
			typed = {};
		}
		if (not isStruct(typed)) {
			typed = {};
		}
		result = application.blog.socialProfiles.save(typed, arguments.order, arguments.inMenu, arguments.followNames, arguments.followPod, arguments.followMenu);
		result[ "settings" ] = application.blog.socialProfiles.getForAdmin();
		return answer(result);
	}

	// Custom feeds (2026-12-14): RSS feeds of the posts with some categories or tags (models/services/CustomFeeds.cfc).

	remote string function getCustomFeeds(string csrfToken = "") returnformat="plain" output="false" hint="Every custom feed with its address and how many posts it has, and the blog's categories and tags." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not structKeyExists(application.blog, "customFeeds")) {
			return answer({ "success": false, "message": "Open the site with ?reinit=1 once, so the new files are used." });
		}
		return answer({ "success": true, "settings": application.blog.customFeeds.getForAdmin() });
	}

	remote string function countCustomFeedPosts(string csrfToken = "", string cats = "", string tags = "", string feedId = "") returnformat="plain" output="false" hint="How many posts a feed with these categories and tags (lists of ids) would have, while it's being changed. { success, count }." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not structKeyExists(application.blog, "customFeeds")) {
			return answer({ "success": false, "count": 0 });
		}
		return answer({ "success": true, "count": javaCast("int", application.blog.customFeeds.countPosts(arguments.cats, arguments.tags, reFind("^[a-z0-9-]{1,50}$", arguments.feedId) ? arguments.feedId : "")) });
	}

	remote string function saveCustomFeeds(string csrfToken = "", string feeds = "[]") returnformat="plain" output="false" hint="Saves every custom feed at once, in this order (feeds: JSON, [{ name, slug, cats, tags, full, show }]). { success, message, problems, settings }." {
		var typed = [];
		var result = {};
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		if (not structKeyExists(application.blog, "customFeeds")) {
			return answer({ "success": false, "message": "Open the site with ?reinit=1 once, so the new files are used." });
		}
		try {
			typed = deserializeJSON(arguments.feeds);
		} catch (any jsonError) {
			typed = [];
		}
		if (not isArray(typed)) {
			typed = [];
		}
		result = application.blog.customFeeds.save(typed);
		if (result.success) {
			result[ "settings" ] = application.blog.customFeeds.getForAdmin();
		}
		return answer(result);
	}

}
