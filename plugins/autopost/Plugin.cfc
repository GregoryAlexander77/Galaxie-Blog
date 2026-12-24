/*
	Auto-post to social media (2026-11-23, owner: "make it automatically go on the various social media sites"). The first plugin
	that ships with Galaxie; plugins/README.md explains plugins.

	When a post goes live (the post.published event: saved as live, or released at its scheduled time), it is posted to each
	network that is turned on in this plugin's settings, in the background so saving the post doesn't wait. A post is sent to a
	network once: putting it live again doesn't post it twice. The settings (in Integrations since 2026-12-12: settings.cfm) can send a post by hand, and shows how the last
	ones went. When one can't be sent, the administrators get a notice (plugin.notify).

	The networks, and what each needs (the settings page says where to get them):
		Bluesky        handle + an app password (Settings, Privacy and security, App passwords); a link card with the cover picture
		Mastodon       server + an access token (Preferences, Development, New application, write:statuses)
		LinkedIn       Connect LinkedIn (2026-12-17), with the Client ID and Client Secret of the owner's own LinkedIn app (products
		               Share on LinkedIn and Sign In with LinkedIn using OpenID Connect), or an access token pasted in (openid, profile,
		               w_member_social); posts as the person, or as a company Page (urn:li:organization:..., which needs the app's
		               Community Management API product and w_organization_social), with the cover picture (Images API)
		X              the four keys of an X developer app (OAuth 1.0a, read and write); X may charge for its API
		Facebook       a Page id + a Page access token; Facebook doesn't let apps post to a person's own timeline
		Threads        an access token (Threads API, threads_basic + threads_content_publish)
		Instagram      an access token (Instagram API with Instagram Login, instagram_business_content_publish); a business or
		               creator account; it needs a JPEG cover picture, and links in a caption can't be clicked. Or (2026-12-14,
		               owner, whose Meta app offered only "API setup with Unified login") a Facebook-login token (EAA..., eg. a
		               system user's, instagram_basic + instagram_content_publish): it posts through graph.facebook.com, to the
		               Instagram account linked to the token's Facebook Page, or to the "Instagram account id" typed on the card

	LinkedIn's Connect (2026-12-17, owner: "The token expires in two months unfortunately"). Connect saves what is typed in the card,
	opens LinkedIn's sign-in in a new tab (plugin.expectSignIn keeps the state in the session) and LinkedIn sends the owner back to
	admin/oauthReturn.cfm, which calls onSignInReturn: the code is traded for a token, server to server, with the Client Secret. Kept:
	the secrets "linkedin.token" and "linkedin.refreshToken" (only some apps get one: Community Management API apps do), and the settings
	"linkedin.expires" and "linkedin.refreshExpires" (yyyy-mm-dd HH:nn:ss, the server's time), "linkedin.scope", "linkedin.person" (the
	person's urn, for posting as themselves) and "linkedin.warned" (the last notice sent). A token lasts 60 days. With a refresh token
	it is renewed by itself in its last week (onTick, hourly, or just before a post); without, the administrators get a notice 10 days
	before and 2 days before it ends, and when it has ended, and Reconnect on the card is one click (and a LinkedIn sign-in).

	Passwords and tokens are kept with plugin.setSecret (encrypted with the blog's key) and never sent back to the browser.
	Test connection, Send a test post and Send now use what is typed in a network's card, saved or not (5.3 beta 2, 2026-12-10):
	only Save stores it. A typed token or password is used for that one call and never logged or sent back.

	Settings: paused, pages, membersOnly, template, and for each network "<key>.on", its fields ("<key>.<field>") and "<key>.account"
	(the name the last check found); "history" (the last sends, JSON) and "sent.<key>" (the post ids already sent).

	Which posts go where (2026-12-13, owner: "allow the author to select what posts go to what service", and by category):
		"<key>.categories"   the category ids a network takes (a list).
		"<key>.tags"         the tag ids it takes (a list; owner, 2026-12-13: "a unique tag instead of a category"). A post goes to a
		                     network when it has one of its categories or one of its tags; with neither picked, the network takes every
		                     post. A page has no categories or tags, so it goes only to the networks with neither (and only with
		                     "Pages too" on).
		postNetworks record  the author's own picks for one post (key: the post id; body { networks: [...], chosen: true }), saved by
		                     the post editor's Post to social media tiles (postEditor.cfm, through postEditorAction). When a post has
		                     picks, it goes to those networks that are on; without, to the ones whose categories or tags match.

	For testing on a copy at localhost only: the setting "testBase" (eg. http://127.0.0.1:8765) sends every call there instead,
	as <testBase>/<network>/<the network's own path>. It is ignored on any other blog.
*/
component output="false" {

	// The Graph API version for an Instagram account reached with a Facebook-login token (2026-12-14).
	variables.facebookGraphVersion = "v21.0";

	variables.networks = [
		{ "key": "bluesky", "label": "Bluesky", "fields": ["handle", "service"], "secrets": ["appPassword"], "limit": 300, "icon": "fa-brands fa-bluesky" },
		{ "key": "mastodon", "label": "Mastodon", "fields": ["server"], "secrets": ["token"], "limit": 500, "icon": "fa-brands fa-mastodon" },
		{ "key": "linkedin", "label": "LinkedIn", "fields": ["clientId", "author"], "secrets": ["clientSecret", "token"], "order": ["clientId", "clientSecret", "author", "token"], "limit": 3000, "icon": "fa-brands fa-linkedin-in" },
		{ "key": "x", "label": "X", "fields": [], "secrets": ["apiKey", "apiSecret", "accessToken", "accessSecret"], "limit": 280, "icon": "fa-brands fa-x-twitter" },
		{ "key": "facebook", "label": "Facebook", "fields": ["pageId"], "secrets": ["token"], "limit": 5000, "icon": "fa-brands fa-facebook-f" },
		{ "key": "threads", "label": "Threads", "fields": [], "secrets": ["token"], "limit": 500, "icon": "fa-brands fa-threads" },
		{ "key": "instagram", "label": "Instagram", "fields": ["accountId"], "secrets": ["token"], "limit": 2200, "icon": "fa-brands fa-instagram" }
	];
	variables.defaultTemplate = "{title}" & chr(10) & chr(10) & "{description}";
	variables.keepHistory = 15;
	variables.keepSent = 300;
	variables.timeoutSeconds = 20;

	// ********************************************************************************************
	//	What Galaxie calls
	// ********************************************************************************************

	public void function onEnable(required any plugin) {
		if (not len(arguments.plugin.getSetting("template"))) {
			arguments.plugin.setSetting("template", variables.defaultTemplate);
			arguments.plugin.setSetting("membersOnly", "1");
		}
	}

	public void function onLoad(required any plugin) {
		variables.plugin = arguments.plugin;
		arguments.plugin.listen("post.published", "onPublished");
		// LinkedIn's connection: renewed, or the administrators told, before it ends (2026-12-17).
		arguments.plugin.every(60, "onTick");
	}

	/**
	 * @hint Hourly (2026-12-17): a LinkedIn connection that ends within a week is renewed when LinkedIn gave a refresh token; without
	 * one, the administrators get a notice 10 days before, 2 days before, and when it has ended (once each).
	 */
	public void function onTick(required any plugin) {
		var ends = "";
		var hoursLeft = 0;
		var stage = "";
		var words = "";
		variables.plugin = arguments.plugin;
		if (variables.plugin.getSetting("linkedin.on", "0") neq "1" or not len(variables.plugin.getSecret("linkedin.token"))) {
			return;
		}
		ends = linkedInEnds();
		if (not isDate(ends)) {
			return;
		}
		hoursLeft = dateDiff("h", now(), ends);
		if (hoursLeft lt 7 * 24 and canRenewLinkedIn()) {
			try {
				renewLinkedIn();
				return;
			} catch (any renewError) {
				variables.plugin.log("Couldn't renew the LinkedIn connection: " & renewError.message, "error");
			}
		}
		stage = hoursLeft le 0 ? "ended" : (hoursLeft le 48 ? "2" : (hoursLeft le 240 ? "10" : ""));
		if (not len(stage) or variables.plugin.getSetting("linkedin.warned", "") eq stage & "@" & dateTimeFormat(ends, "yyyy-mm-dd HH:nn:ss")) {
			return;
		}
		variables.plugin.setSetting("linkedin.warned", stage & "@" & dateTimeFormat(ends, "yyyy-mm-dd HH:nn:ss"));
		words = "Open Integrations, Post to social media, and press Reconnect LinkedIn on the LinkedIn card. It takes one click and a LinkedIn sign-in.";
		if (stage eq "ended") {
			variables.plugin.notify("LinkedIn connection ended", "LinkedIn's connection ended on " & dateWords(ends) & ", so new posts aren't going to LinkedIn. " & words);
		} else {
			variables.plugin.notify("LinkedIn connection ends " & dateWords(ends), "Galaxie can post to LinkedIn until " & dateWords(ends) & ". LinkedIn ends every connection after 60 days. To keep it going: " & words);
		}
	}

	/**
	 * @hint Where LinkedIn's sign-in comes back (admin/oauthReturn.cfm, 2026-12-17): trades the code for a token, with the Client
	 * Secret, and keeps it. { success, message, network, account, expires }.
	 */
	public struct function onSignInReturn(required struct answer, required any plugin) {
		var data = isStruct(arguments.answer.data ?: "") ? arguments.answer.data : {};
		var out = { "success": false, "message": "", "network": "linkedin", "account": "", "expires": "" };
		var json = {};
		var who = {};
		var scope = "";
		var author = "";
		variables.plugin = arguments.plugin;
		if ((data.network ?: "") neq "linkedin") {
			out.message = "This sign-in wasn't for LinkedIn.";
			return out;
		}
		scope = toString(data.scope ?: "");
		if (len(arguments.answer.error)) {
			switch (arguments.answer.error) {
				case "user_cancelled_login":
				case "user_cancelled_authorize":
					out.message = "You didn't allow it on LinkedIn, so nothing changed.";
					break;
				case "unauthorized_scope_error":
					out.message = find("w_organization_social", scope)
						? "LinkedIn says your app may not post to a Page yet: that needs its Community Management API product. Until LinkedIn approves it, empty Post as (to post to your own profile) and press Connect LinkedIn again."
						: "LinkedIn says your app doesn't have what it needs. On the app's Products tab, add Share on LinkedIn and Sign In with LinkedIn using OpenID Connect, then press Connect LinkedIn again.";
					break;
				default:
					out.message = "LinkedIn said no (" & arguments.answer.error & ")" & (len(arguments.answer.errorDescription) ? ": " & left(arguments.answer.errorDescription, 300) : "") & ".";
			}
			variables.plugin.log("LinkedIn's Connect came back with " & arguments.answer.error & ".", "warning");
			return out;
		}
		if (not len(arguments.answer.code)) {
			out.message = "LinkedIn didn't send a code back. Press Connect LinkedIn again.";
			return out;
		}
		try {
			json = linkedInTokenRequest({
				"grant_type": "authorization_code",
				"code": arguments.answer.code,
				"redirect_uri": variables.plugin.signInReturnUrl(),
				"client_id": variables.plugin.getSetting("linkedin.clientId", ""),
				"client_secret": variables.plugin.getSecret("linkedin.clientSecret")
			});
			who = call("GET", base("linkedin", "https://api.linkedin.com") & "/v2/userinfo", { "Authorization": "Bearer " & json.access_token });
			need(who, "sub");
		} catch (any connectError) {
			out.message = "LinkedIn: " & connectError.message;
			variables.plugin.log("Couldn't connect LinkedIn: " & connectError.message, "error");
			return out;
		}
		keepLinkedInTokens(json, true);
		variables.plugin.setSetting("linkedin.person", "urn:li:person:" & who.json.sub);
		out.account = left(who.json.name ?: "your LinkedIn account", 200);
		variables.plugin.setSetting("linkedin.account", out.account);
		variables.plugin.setSetting("linkedin.on", "1");
		out.success = true;
		out.expires = dateWords(linkedInEnds());
		out.message = "Connected as " & out.account & ". LinkedIn is enabled: new posts go there. ";
		author = variables.plugin.getSetting("linkedin.author", "");
		if (find("urn:li:organization:", author) and not linkedInMay("w_organization_social")) {
			out.message &= "LinkedIn didn't allow posting to the Page, so empty Post as to post to your profile. ";
		}
		out.message &= canRenewLinkedIn()
			? "The connection renews itself."
			: "LinkedIn ends the connection on " & out.expires & ": you'll get a notice before then, and Reconnect LinkedIn takes one click.";
		variables.plugin.log("Connected LinkedIn as " & out.account & ", until " & out.expires & (canRenewLinkedIn() ? ", renewing itself." : "."));
		return out;
	}

	/**
	 * @hint A post went live: send it, in the background, to each network that is on and hasn't had it.
	 */
	public void function onPublished(required struct event) {
		var post = {};
		var keys = [];
		if (variables.plugin.getSetting("paused", "0") eq "1") {
			return;
		}
		post = variables.plugin.getPost(val(arguments.event.data.postId ?: 0));
		if (structIsEmpty(post) or not wanted(post)) {
			return;
		}
		keys = networksFor(post);
		if (not arrayLen(keys)) {
			return;
		}
		sendInBackground(post, keys);
	}

	/**
	 * @hint The networks a post goes to when it goes live: the author's picks (of the networks that are on), or else each network
	 * that is on and whose categories match the post's.
	 */
	public array function networksFor(required struct post) {
		var picks = picksFor(val(arguments.post.id ?: 0));
		var out = [];
		var key = "";
		var categoryIds = postCategoryIds(arguments.post);
		var tagIds = postTagIds(arguments.post);
		for (key in networksOn()) {
			if (picks.chosen ? arrayFind(picks.networks, key) gt 0 : matchesRules(key, categoryIds, tagIds, isTrue(arguments.post.isPage ?: false))) {
				arrayAppend(out, key);
			}
		}
		return out;
	}

	/**
	 * @hint What the post editor's Post to social media tiles send (api/Plugins.cfc postEditorAction: anyone who may edit posts).
	 */
	public struct function postEditorAction(required string action, required struct data, required any plugin) {
		var postId = int(val(arguments.data.postId ?: 0));
		var keys = [];
		var key = "";
		variables.plugin = arguments.plugin;
		if (arguments.action neq "savePicks") {
			return { "success": false, "message": "The auto-post plugin doesn't know " & arguments.action & "." };
		}
		if (postId le 0) {
			return { "success": false, "message": "Which post?" };
		}
		if (not isTrue(arguments.data.chosen ?: "")) {
			// The author didn't change the tiles: the category rules decide when it goes live.
			arguments.plugin.deleteRecord("postNetworks", postId);
			return { "success": true, "message": "The category rules decide." };
		}
		for (key in (isArray(arguments.data.networks ?: "") ? arguments.data.networks : [])) {
			if (isSimpleValue(key) and isNetwork(key) and not arrayFind(keys, key)) {
				arrayAppend(keys, toString(key));
			}
		}
		arguments.plugin.saveRecord("postNetworks", postId, { "networks": keys, "chosen": true });
		return { "success": true, "message": "Saved.", "networks": keys };
	}

	public struct function adminAction(required string action, required struct data, required any plugin) {
		variables.plugin = arguments.plugin;
		switch (arguments.action) {
			case "save":
				return saveSettings(arguments.data);
			case "connect":
				return connectStart(toString(arguments.data.network ?: ""), givenFor(arguments.data));
			case "check":
				return checkNetwork(toString(arguments.data.network ?: ""), arguments.data);
			case "test":
				return sendTest(toString(arguments.data.network ?: ""), givenFor(arguments.data));
			case "send":
				return sendByHand(val(arguments.data.postId ?: 0), isBoolean(arguments.data.again ?: "") and arguments.data.again,
					isArray(arguments.data.networks ?: "") ? arguments.data.networks : networksOn(), isStruct(arguments.data.typed ?: "") ? arguments.data.typed : {});
			case "keepToken":
				return keepToken(toString(arguments.data.network ?: ""), toString(arguments.data.field ?: ""), toString(arguments.data.value ?: ""));
			case "clearHistory":
				arguments.plugin.setSetting("history", "[]");
				return { "success": true, "message": "The list is cleared." };
			case "postPicks":
				return postPicksForSending(val(arguments.data.postId ?: 0));
		}
		return { "success": false, "message": "The auto-post plugin doesn't know " & arguments.action & "." };
	}

	// ********************************************************************************************
	//	For the settings page (admin.cfm)
	// ********************************************************************************************

	public array function getNetworks() {
		var out = [];
		var network = "";
		var item = {};
		var field = "";
		for (network in variables.networks) {
			item = duplicate(network);
			item["on"] = variables.plugin.getSetting(network.key & ".on", "0") eq "1";
			item["account"] = variables.plugin.getSetting(network.key & ".account", "");
			item["categories"] = rulesFor(network.key);
			item["tags"] = tagRulesFor(network.key);
			item["values"] = {};
			for (field in network.fields) {
				item.values[field] = variables.plugin.getSetting(network.key & "." & field, "");
			}
			item["saved"] = {};
			for (field in network.secrets) {
				item.saved[field] = len(variables.plugin.getSecret(network.key & "." & field)) gt 0;
			}
			if (network.key eq "linkedin") {
				item["connect"] = linkedInState();
			}
			arrayAppend(out, item);
		}
		return out;
	}

	public array function getHistory() {
		try {
			return deserializeJSON(variables.plugin.getSetting("history", "[]"));
		} catch (any readError) {
			return [];
		}
	}

	public string function getDefaultTemplate() {
		return variables.defaultTemplate;
	}

	public void function setPlugin(required any plugin) {
		variables.plugin = arguments.plugin;
	}

	public string function getHelpUrl() {
		return "https://galaxieblog.org/auto-post-to-social-media";
	}

	/**
	 * @hint For the post editor's Post to social media tiles (postEditor.cfm): the networks that are on, each with its category rule and
	 * whether this post went there already; the author's picks for it ({ chosen, networks }); and the settings that decide whether it goes.
	 */
	public struct function getEditorState(required numeric postId) {
		var out = { "networks": [], "picks": picksFor(arguments.postId), "paused": variables.plugin.getSetting("paused", "0") eq "1",
			"pages": variables.plugin.getSetting("pages", "0") eq "1", "membersOnly": variables.plugin.getSetting("membersOnly", "1") eq "1" };
		var network = "";
		for (network in variables.networks) {
			if (variables.plugin.getSetting(network.key & ".on", "0") eq "1") {
				arrayAppend(out.networks, { "key": network.key, "label": network.label, "icon": network.icon,
					"categories": listToArray(rulesFor(network.key)), "tags": listToArray(tagRulesFor(network.key)), "sent": wasSent(network.key, arguments.postId) });
			}
		}
		return out;
	}

	// ********************************************************************************************
	//	Which posts go where: the category rules and the author's picks
	// ********************************************************************************************

	/**
	 * @hint The category ids a network takes, as a list; empty when it takes every category.
	 */
	private string function rulesFor(required string key) {
		return cleanIdList(variables.plugin.getSetting(arguments.key & ".categories", ""));
	}

	/**
	 * @hint The tag ids a network takes, as a list (2026-12-13, owner: "add tags ... a unique tag instead of a category").
	 */
	private string function tagRulesFor(required string key) {
		return cleanIdList(variables.plugin.getSetting(arguments.key & ".tags", ""));
	}

	/**
	 * @hint Whether a network's rule takes a post. With no categories and no tags picked it takes every post and page; otherwise a
	 * post in one of its categories or with one of its tags, and never a page (a page has neither).
	 */
	private boolean function matchesRules(required string key, required array categoryIds, required array tagIds, required boolean isPage) {
		var rule = rulesFor(arguments.key);
		var tagRule = tagRulesFor(arguments.key);
		var id = "";
		if (not len(rule) and not len(tagRule)) {
			return true;
		}
		if (arguments.isPage) {
			return false;
		}
		for (id in arguments.categoryIds) {
			if (listFind(rule, int(val(id)))) {
				return true;
			}
		}
		for (id in arguments.tagIds) {
			if (listFind(tagRule, int(val(id)))) {
				return true;
			}
		}
		return false;
	}

	private array function postTagIds(required struct post) {
		var out = [];
		var item = "";
		for (item in (isArray(arguments.post.tags ?: "") ? arguments.post.tags : [])) {
			if (isStruct(item) and val(item.id ?: 0)) {
				arrayAppend(out, val(item.id));
			} else if (not isStruct(item) and isNumeric(item)) {
				arrayAppend(out, val(item));
			}
		}
		return out;
	}

	private array function postCategoryIds(required struct post) {
		var out = [];
		var item = "";
		for (item in (isArray(arguments.post.categories ?: "") ? arguments.post.categories : [])) {
			arrayAppend(out, isStruct(item) ? val(item.id ?: 0) : val(item));
		}
		return out;
	}

	/**
	 * @hint The author's picks for one post: { chosen: true, networks: [...] }, or { chosen: false, networks: [] } when there are none.
	 */
	private struct function picksFor(required numeric postId) {
		var record = {};
		if (arguments.postId le 0) {
			return { "chosen": false, "networks": [] };
		}
		try {
			record = variables.plugin.getRecord("postNetworks", int(arguments.postId));
		} catch (any readError) {
			variables.plugin.log("Couldn't read the picks of post " & arguments.postId & ": " & readError.message, "warning");
			record = {};
		}
		if (structIsEmpty(record) or not isTrue(record.chosen ?: "")) {
			return { "chosen": false, "networks": [] };
		}
		return { "chosen": true, "networks": isArray(record.networks ?: "") ? record.networks : [] };
	}

	/**
	 * @hint For Send a post now: the networks a live post would go to (its picks, or the category rules), and the ones that have it already.
	 */
	private struct function postPicksForSending(required numeric postId) {
		var post = variables.plugin.getPost(arguments.postId);
		var sent = [];
		var network = "";
		if (structIsEmpty(post)) {
			return { "success": false, "message": "That post isn't live." };
		}
		for (network in variables.networks) {
			if (wasSent(network.key, post.id)) {
				arrayAppend(sent, network.key);
			}
		}
		return { "success": true, "picks": picksFor(post.id), "categories": postCategoryIds(post), "tags": postTagIds(post), "isPage": javaCast("boolean", isTrue(post.isPage ?: false)),
			"networks": networksFor(post), "sent": sent };
	}

	private boolean function isNetwork(required string key) {
		var network = "";
		for (network in variables.networks) {
			if (network.key eq arguments.key) {
				return true;
			}
		}
		return false;
	}

	/**
	 * @hint A list of whole numbers (category ids), from a list or an array: anything else is left out, and each is there once.
	 */
	private string function cleanIdList(required any value) {
		var out = "";
		var item = "";
		for (item in (isArray(arguments.value) ? arguments.value : listToArray(toString(arguments.value)))) {
			if (isSimpleValue(item) and reFind("^\s*[0-9]{1,9}\s*$", item) and int(trim(item)) gt 0 and not listFind(out, int(trim(item)))) {
				out = listAppend(out, int(trim(item)));
			}
		}
		return out;
	}

	// ********************************************************************************************
	//	What a network signs in with: what is typed in its card, or else what is saved
	// ********************************************************************************************

	private struct function givenFor(required struct data) {
		return (structKeyExists(arguments.data, "fields") and isStruct(arguments.data.fields)) ? arguments.data.fields : {};
	}

	/**
	 * @hint The fields and secrets of one network: each typed value, or the saved one when the box is empty. typed is true when any typed value is used.
	 */
	private struct function credsFor(required string key, struct given = {}) {
		var network = networkFor(arguments.key);
		var out = { "typed": false };
		var field = "";
		var value = "";
		for (field in network.fields) {
			value = len(trim(toString(arguments.given[field] ?: ""))) ? cleanField(arguments.key, field, toString(arguments.given[field])) : "";
			if (len(value)) {
				out[field] = value;
				out.typed = out.typed or value neq variables.plugin.getSetting(arguments.key & "." & field, "");
			} else {
				if (len(trim(toString(arguments.given[field] ?: "")))) {
					throw(message="The " & fieldWords(field) & " doesn't look right.");
				}
				out[field] = variables.plugin.getSetting(arguments.key & "." & field, "");
			}
		}
		for (field in network.secrets) {
			value = trim(toString(arguments.given[field] ?: ""));
			if (field eq "token") {
				value = cleanToken(value);
			}
			if (len(value)) {
				out[field] = left(value, 2000);
				out.typed = true;
			} else {
				out[field] = variables.plugin.getSecret(arguments.key & "." & field);
				if (field eq "token") {
					out[field] = cleanToken(out[field]);
				}
			}
		}
		return out;
	}

	// ********************************************************************************************
	//	Settings
	// ********************************************************************************************

	private struct function saveSettings(required struct data) {
		var network = "";
		var given = {};
		var field = "";
		var value = "";
		var problems = [];
		variables.plugin.setSetting("paused", isTrue(arguments.data.paused ?: "") ? "1" : "0");
		variables.plugin.setSetting("pages", isTrue(arguments.data.pages ?: "") ? "1" : "0");
		variables.plugin.setSetting("membersOnly", isTrue(arguments.data.membersOnly ?: "") ? "1" : "0");
		value = left(trim(toString(arguments.data.template ?: "")), 1000);
		variables.plugin.setSetting("template", len(value) ? value : variables.defaultTemplate);
		for (network in variables.networks) {
			given = (structKeyExists(arguments.data, "networks") and isStruct(arguments.data.networks) and structKeyExists(arguments.data.networks, network.key) and isStruct(arguments.data.networks[network.key])) ? arguments.data.networks[network.key] : {};
			if (structIsEmpty(given)) {
				continue;
			}
			if (isTrue(given.forget ?: "")) {
				for (field in network.secrets) {
					variables.plugin.setSecret(network.key & "." & field, "");
				}
				variables.plugin.setSetting(network.key & ".account", "");
				if (network.key eq "linkedin") {
					forgetLinkedInConnection();
				}
			}
			for (field in network.fields) {
				value = cleanField(network.key, field, toString(given[field] ?: ""));
				if (field neq "author" or len(value) or len(toString(given[field] ?: "")) eq 0) {
					if (value neq variables.plugin.getSetting(network.key & "." & field, "")) {
						variables.plugin.setSetting(network.key & "." & field, value);
						variables.plugin.setSetting(network.key & ".account", "");
					}
				}
				if (len(trim(toString(given[field] ?: ""))) and not len(value)) {
					arrayAppend(problems, network.label & ": the " & fieldWords(field) & " doesn't look right, so it wasn't saved.");
				}
			}
			for (field in network.secrets) {
				value = trim(toString(given[field] ?: ""));
				if (field eq "token") {
					value = cleanToken(value);
				}
				if (len(value)) {
					variables.plugin.setSecret(network.key & "." & field, left(value, 2000));
					if (field neq "clientSecret") {
						variables.plugin.setSetting(network.key & ".account", "");
					}
					// A LinkedIn token pasted in replaces the connection: its end and renewal aren't known.
					if (network.key eq "linkedin" and field eq "token") {
						forgetLinkedInConnection();
					}
				}
			}
			variables.plugin.setSetting(network.key & ".on", isTrue(given.on ?: "") ? "1" : "0");
			if (structKeyExists(given, "categories")) {
				variables.plugin.setSetting(network.key & ".categories", cleanIdList(given.categories));
			}
			if (structKeyExists(given, "tags")) {
				variables.plugin.setSetting(network.key & ".tags", cleanIdList(given.tags));
			}
		}
		if (arrayLen(problems)) {
			return { "success": false, "message": "Saved, but: " & arrayToList(problems, " ") };
		}
		return { "success": true, "message": "Saved." };
	}

	/**
	 * @hint Saves one network's token or password that was just checked, and nothing else (2026-12-24, the Sites window's keys table).
	 */
	private struct function keepToken(required string key, required string field, required string value) {
		var network = isNetwork(arguments.key) ? networkFor(arguments.key) : {};
		if (structIsEmpty(network) or not arrayFind(network.secrets, arguments.field) or not len(arguments.value)) {
			return { "success": false, "message": "There's no such token." };
		}
		variables.plugin.setSecret(arguments.key & "." & arguments.field, left(arguments.value, 2000));
		variables.plugin.setSetting(arguments.key & ".account", "");
		if (arguments.key eq "linkedin" and arguments.field eq "token") {
			forgetLinkedInConnection();
		}
		return { "success": true, "message": "Saved." };
	}

	/**
	 * @hint An access token as pasted, without what copying can add (2026-12-14): spaces and line breaks, invisible characters
	 * (no-break and zero-width spaces, a byte order mark), quotes around it, "Bearer " or "access_token=" in front. A token has none of these.
	 */
	private string function cleanToken(required string value) {
		var out = arguments.value;
		var hidden = [chr(160), chr(8203), chr(8204), chr(8205), chr(8288), chr(65279)];
		var i = 0;
		for (i = 1; i lte arrayLen(hidden); i++) {
			out = replace(out, hidden[i], "", "all");
		}
		out = trim(out);
		out = reReplace(out, "^[""']+", "");
		out = reReplace(out, "[""']+$", "");
		out = reReplaceNoCase(out, "^bearer\s+", "");
		out = reReplaceNoCase(out, "^access_token=", "");
		out = reReplace(out, "\s+", "", "all");
		return out;
	}

	private string function cleanField(required string network, required string field, required string value) {
		var clean = trim(arguments.value);
		switch (arguments.field) {
			case "handle":
				clean = lCase(reReplace(clean, "^@", ""));
				return reFind("^[a-z0-9.-]{3,253}$", clean) or reFind("^did:[a-z]+:[A-Za-z0-9._:%-]+$", clean) ? clean : "";
			case "service":
			case "server":
				clean = lCase(reReplace(reReplace(clean, "^https?://", "", "one"), "/.*$", ""));
				return isPublicHostName(clean) ? clean : "";
			case "author":
				// 2026-12-17: a Page's number, or its admin address (linkedin.com/company/12345/admin/), is the Page's urn too.
				if (reFind("^[0-9]{1,20}$", clean)) {
					return "urn:li:organization:" & clean;
				}
				if (reFindNoCase("^(https?://)?([a-z]+\.)?linkedin\.com/company/[0-9]{1,20}(/.*)?$", clean)) {
					return "urn:li:organization:" & reReplaceNoCase(clean, "^.*/company/([0-9]+).*$", "\1");
				}
				return reFind("^urn:li:(person|organization):[A-Za-z0-9_-]{1,100}$", clean) ? clean : "";
			case "clientId":
				return reFind("^[A-Za-z0-9_-]{6,60}$", clean) ? clean : "";
			case "pageId":
			case "accountId":
				return reFind("^[0-9]{5,30}$", clean) ? clean : "";
		}
		return left(clean, 200);
	}

	private string function fieldWords(required string field) {
		var words = { "handle": "handle", "service": "server", "server": "server", "author": "Post as (a Page's number, or empty for you)", "clientId": "Client ID", "pageId": "Page id", "accountId": "Instagram account id" };
		return words[arguments.field] ?: arguments.field;
	}

	private boolean function isPublicHostName(required string host) {
		if (not reFind("^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$", arguments.host) or reFind("^[0-9.]+$", arguments.host)) {
			return false;
		}
		return not listFindNoCase("localhost,local,internal,lan,home", listLast(arguments.host, "."));
	}

	// ********************************************************************************************
	//	Sending
	// ********************************************************************************************

	private boolean function wanted(required struct post) {
		if (arguments.post.isPage and variables.plugin.getSetting("pages", "0") neq "1") {
			return false;
		}
		if (arguments.post.membersOnly and variables.plugin.getSetting("membersOnly", "1") neq "1") {
			return false;
		}
		return true;
	}

	private array function networksOn() {
		var out = [];
		var network = "";
		for (network in variables.networks) {
			if (variables.plugin.getSetting(network.key & ".on", "0") eq "1") {
				arrayAppend(out, network.key);
			}
		}
		return out;
	}

	private void function sendInBackground(required struct post, required array keys) {
		var threadName = "galaxieAutopost_" & replace(createUUID(), "-", "", "all");
		try {
			thread name=threadName action="run" post=duplicate(arguments.post) keys=duplicate(arguments.keys) {
				var key = "";
				for (key in attributes.keys) {
					try {
						sendOne(attributes.post, key, false);
					} catch (any threadError) {
						variables.plugin.log("Sending post " & attributes.post.id & " to " & key & " failed: " & threadError.message, "error");
					}
				}
			}
		} catch (any startError) {
			// No threads on this server: send them now.
			variables.plugin.log("No background thread (" & startError.message & "), sending now.", "warning");
			for (var key in arguments.keys) {
				sendOne(arguments.post, key, false);
			}
		}
	}

	private struct function sendByHand(required numeric postId, required boolean again, required array networks, struct typed = {}) {
		var post = variables.plugin.getPost(arguments.postId);
		var keys = [];
		var results = [];
		var key = "";
		var sent = 0;
		var words = [];
		for (key in arguments.networks) {
			if (isSimpleValue(key) and arrayFind(variables.networks, function (n) { return n.key eq key; }) and not arrayFind(keys, key)) {
				arrayAppend(keys, key);
			}
		}
		if (structIsEmpty(post)) {
			return { "success": false, "message": "That post isn't live." };
		}
		if (not arrayLen(keys)) {
			return { "success": false, "message": "Tick at least one network to send it to." };
		}
		for (key in keys) {
			arrayAppend(results, sendOne(post, key, arguments.again, isStruct(arguments.typed[key] ?: "") ? arguments.typed[key] : {}));
		}
		for (key in results) {
			if (key.skipped) {
				arrayAppend(words, key.label & ": sent before");
			} else if (key.success) {
				sent++;
				arrayAppend(words, key.label & ": posted");
			} else {
				arrayAppend(words, key.label & ": " & reReplace(key.message, "\.+$", ""));
			}
		}
		return { "success": sent gt 0 or not arrayFind(results, function (r) { return not r.success and not r.skipped; }),
			"message": arrayToList(words, ". ") & ".", "results": results };
	}

	/**
	 * @hint Sends one post to one network, notes it in the history, and tells the administrators when it fails. Returns { success, skipped, message, link, label }.
	 */
	private struct function sendOne(required struct post, required string key, required boolean again, struct given = {}, boolean isTest = false) {
		var network = networkFor(arguments.key);
		var result = { "success": false, "skipped": false, "message": "", "link": "", "label": network.label };
		var answer = {};
		var c = {};
		if (not arguments.isTest and not arguments.again and wasSent(arguments.key, arguments.post.id)) {
			result.skipped = true;
			return result;
		}
		try {
			c = credsFor(arguments.key, arguments.given);
			switch (arguments.key) {
				case "bluesky": answer = sendBluesky(arguments.post, c); break;
				case "mastodon": answer = sendMastodon(arguments.post, c); break;
				case "linkedin": answer = sendLinkedIn(arguments.post, c); break;
				case "x": answer = sendX(arguments.post, c); break;
				case "facebook": answer = sendFacebook(arguments.post, c); break;
				case "threads": answer = sendThreads(arguments.post, c); break;
				case "instagram": answer = sendInstagram(arguments.post, c); break;
			}
			result.success = true;
			result.link = answer.link ?: "";
		} catch (any sendError) {
			result.message = left(sendError.message, 300);
		}
		if (result.success) {
			if (not arguments.isTest) {
				markSent(arguments.key, arguments.post.id);
			}
			variables.plugin.log((arguments.isTest ? "Test post" : "Posted " & arguments.post.id) & " to " & network.label & (len(result.link) ? ": " & result.link : "."));
		} else {
			variables.plugin.log("Couldn't " & (arguments.isTest ? "send the test post" : "post " & arguments.post.id) & " to " & network.label & ": " & result.message, "error");
			if (not arguments.isTest) {
				variables.plugin.notify("Couldn't post to " & network.label, chr(8220) & short(arguments.post.title, 80) & chr(8221) & " wasn't posted to " & network.label & ": " & result.message & " See Integrations, Post to social media.");
			}
		}
		addHistory(arguments.post, network.label & (arguments.isTest ? " (test)" : ""), result);
		return result;
	}

	/**
	 * @hint Sends a short test post to one network, with what is typed in its card. It links to the blog's home page and isn't noted as a post sent.
	 */
	private struct function sendTest(required string key, required struct given) {
		var blog = variables.plugin.getBlog();
		var recent = variables.plugin.getRecentPosts(1);
		var newest = arrayLen(recent) ? variables.plugin.getPost(val(recent[1].id)) : {};
		var post = { "id": 0, "title": "Testing auto-post from " & blog.name, "description": "A test from Galaxie Blog's Auto-post plugin. You can delete it.",
			"url": blog.url, "image": newest.image ?: "", "tags": [], "isPage": false, "membersOnly": false };
		var result = {};
		try {
			networkFor(arguments.key);
		} catch (any unknown) {
			return { "success": false, "message": unknown.message };
		}
		result = sendOne(post, arguments.key, true, arguments.given, true);
		if (result.success) {
			return { "success": true, "message": "Posted the test to " & result.label & ". You can delete it there.", "link": result.link };
		}
		return { "success": false, "message": result.message };
	}

	private struct function networkFor(required string key) {
		var network = "";
		for (network in variables.networks) {
			if (network.key eq arguments.key) {
				return network;
			}
		}
		throw(message="There's no network called " & arguments.key & ".");
	}

	private boolean function wasSent(required string key, required numeric postId) {
		return listFind(variables.plugin.getSetting("sent." & arguments.key, ""), int(arguments.postId)) gt 0;
	}

	private void function markSent(required string key, required numeric postId) {
		lock name="galaxieAutopostSent_#application.applicationName#" type="exclusive" timeout="10" {
			var list = variables.plugin.getSetting("sent." & arguments.key, "");
			if (not listFind(list, int(arguments.postId))) {
				list = listPrepend(list, int(arguments.postId));
				while (listLen(list) gt variables.keepSent) {
					list = listDeleteAt(list, listLen(list));
				}
				variables.plugin.setSetting("sent." & arguments.key, list);
			}
		}
	}

	private void function addHistory(required struct post, required string label, required struct result) {
		lock name="galaxieAutopostHistory_#application.applicationName#" type="exclusive" timeout="10" {
			var history = getHistory();
			var text = "";
			arrayPrepend(history, {
				"at": dateTimeFormat(now(), "yyyy-mm-dd HH:nn"),
				"postId": javaCast("int", arguments.post.id),
				"title": short(arguments.post.title, 60),
				"network": arguments.label,
				"ok": javaCast("boolean", arguments.result.success),
				"message": left(arguments.result.message, 120),
				"link": left(arguments.result.link, 200)
			});
			while (arrayLen(history) gt variables.keepHistory) {
				arrayDeleteAt(history, arrayLen(history));
			}
			text = serializeJSON(history);
			while (len(text) gt 3900 and arrayLen(history) gt 1) {
				arrayDeleteAt(history, arrayLen(history));
				text = serializeJSON(history);
			}
			variables.plugin.setSetting("history", text);
		}
	}

	// ********************************************************************************************
	//	The words
	// ********************************************************************************************

	/**
	 * @hint The post's words for one network: the template filled in and cut to fit, with the link added where the network needs it in the text.
	 */
	private string function textFor(required struct post, required string key) {
		var template = variables.plugin.getSetting("template", variables.defaultTemplate);
		var network = networkFor(arguments.key);
		var hasUrl = findNoCase("{url}", template) gt 0;
		var addUrl = not hasUrl and listFind("mastodon,x,threads", arguments.key);
		// X and Mastodon count every link as 23 characters.
		var urlCost = listFind("x,mastodon", arguments.key) ? 23 : len(arguments.post.url);
		var text = template;
		var room = network.limit;
		text = replaceNoCase(text, "{title}", arguments.post.title, "all");
		text = replaceNoCase(text, "{description}", arguments.post.description, "all");
		text = replaceNoCase(text, "{hashtags}", hashtags(arguments.post), "all");
		text = reReplace(text, "[ \t]+(\r?\n)", "\1", "all");
		text = trim(reReplace(text, "(\r?\n){3,}", chr(10) & chr(10), "all"));
		if (hasUrl) {
			// Cut the words around the link, never the link itself.
			room = network.limit - urlCost * (arrayLen(reMatchNoCase("\{url\}", text)));
			return replaceNoCase(fit(replaceNoCase(text, "{url}", chr(1), "all"), room + arrayLen(reMatchNoCase("\{url\}", text))), chr(1), arguments.post.url, "all");
		}
		if (addUrl) {
			return fit(text, network.limit - urlCost - 2) & chr(10) & chr(10) & arguments.post.url;
		}
		return fit(text, network.limit);
	}

	private string function hashtags(required struct post) {
		var out = [];
		var tag = "";
		var word = "";
		for (tag in arguments.post.tags ?: []) {
			word = reReplace(toString(isStruct(tag) ? tag.name : tag), "[^A-Za-z0-9_]", "", "all");
			if (len(word) and not reFind("^[0-9]+$", word)) {
				arrayAppend(out, "##" & word);
			}
		}
		return arrayToList(out, " ");
	}

	private string function fit(required string text, required numeric room) {
		var cut = "";
		if (len(arguments.text) le arguments.room) {
			return arguments.text;
		}
		if (arguments.room lt 2) {
			return "";
		}
		cut = left(arguments.text, arguments.room - 1);
		if (reFind("\s\S*$", cut) gt arguments.room * 0.6) {
			cut = left(cut, reFind("\s\S*$", cut) - 1);
		}
		return trim(cut) & chr(8230);
	}

	// ********************************************************************************************
	//	The networks
	// ********************************************************************************************

	private struct function sendBluesky(required struct post, required struct c) {
		var login = blueskySession(arguments.c);
		var root = blueskyBase(arguments.c);
		var external = { "uri": arguments.post.url, "title": left(arguments.post.title, 300), "description": left(arguments.post.description, 1000) };
		var thumb = {};
		var answer = {};
		var record = {};
		if (len(arguments.post.image)) {
			try {
				thumb = blueskyThumb(login, arguments.post.image, arguments.c);
				if (not structIsEmpty(thumb)) {
					external["thumb"] = thumb;
				}
			} catch (any thumbError) {
				variables.plugin.log("Bluesky: no picture on the card (" & thumbError.message & ").", "warning");
			}
		}
		record = {
			"$type": "app.bsky.feed.post",
			"text": textFor(arguments.post, "bluesky"),
			"createdAt": isoNow(),
			"embed": { "$type": "app.bsky.embed.external", "external": external }
		};
		answer = call("POST", root & "/xrpc/com.atproto.repo.createRecord", { "Authorization": "Bearer " & login.accessJwt },
			toJson({ "repo": login.did, "collection": "app.bsky.feed.post", "record": record }));
		need(answer, "uri");
		return { "link": "https://bsky.app/profile/" & login.handle & "/post/" & listLast(answer.json.uri, "/") };
	}

	private struct function blueskySession(required struct c) {
		var handle = arguments.c.handle;
		var password = arguments.c.appPassword;
		var answer = {};
		if (not len(handle) or not len(password)) {
			throw(message="Add the Bluesky handle and an app password.");
		}
		answer = call("POST", blueskyBase(arguments.c), {}, toJson({ "identifier": handle, "password": password }), "/xrpc/com.atproto.server.createSession");
		need(answer, "accessJwt");
		return { "accessJwt": answer.json.accessJwt, "did": answer.json.did, "handle": answer.json.handle ?: handle };
	}

	private string function blueskyBase(required struct c) {
		var service = arguments.c.service;
		return base("bluesky", "https://" & (len(service) ? service : "bsky.social"));
	}

	private struct function blueskyThumb(required struct login, required string imageUrl, required struct c) {
		var picture = {};
		var mime = "";
		var answer = {};
		cfhttp(method="get", url=arguments.imageUrl, timeout=10, redirect=true, throwOnError=false, getAsBinary="yes", result="picture") {
			cfhttpparam(type="header", name="User-Agent", value=userAgent());
		}
		mime = lCase(listFirst(picture.mimeType ?: (picture.responseHeader["Content-Type"] ?: ""), ";"));
		if (val(listFirst(picture.statusCode ?: "0", " ")) neq 200 or not listFind("image/jpeg,image/png,image/webp,image/gif", mime) or not isBinary(picture.fileContent)) {
			return {};
		}
		// Bluesky takes pictures up to about 1 MB.
		if (arrayLen(picture.fileContent) gt 976000) {
			return {};
		}
		answer = call("POST", blueskyBase(arguments.c) & "/xrpc/com.atproto.repo.uploadBlob", { "Authorization": "Bearer " & arguments.login.accessJwt, "Content-Type": mime }, picture.fileContent);
		need(answer, "blob");
		return { "$type": "blob", "ref": { "$link": answer.json.blob.ref["$link"] }, "mimeType": mime, "size": javaCast("int", arrayLen(picture.fileContent)) };
	}

	private struct function sendMastodon(required struct post, required struct c) {
		var host = arguments.c.server;
		var token = arguments.c.token;
		var answer = {};
		if (not len(host) or not len(token)) {
			throw(message="Add the Mastodon server and an access token.");
		}
		answer = call("POST", base("mastodon", "https://" & host) & "/api/v1/statuses",
			{ "Authorization": "Bearer " & token, "Idempotency-Key": "galaxie-" & arguments.post.id & "-" & left(hash(createUUID()), 8) },
			{ "status": textFor(arguments.post, "mastodon"), "visibility": "public" });
		need(answer, "id");
		return { "link": answer.json.url ?: "" };
	}

	private struct function sendLinkedIn(required struct post, required struct c) {
		var token = linkedInToken(arguments.c);
		var author = arguments.c.author;
		var answer = {};
		var urn = "";
		var article = {};
		var thumb = "";
		if (not len(author)) {
			author = linkedInSelf(token, arguments.c);
		}
		if (find("urn:li:organization:", author) and not linkedInTokenTyped(arguments.c) and len(variables.plugin.getSetting("linkedin.scope", "")) and not linkedInMay("w_organization_social")) {
			throw(message="LinkedIn hasn't allowed your app to post to a Page: that needs its Community Management API product. Until then, empty Post as on the LinkedIn card to post to your profile; once LinkedIn approves it, press Reconnect LinkedIn.");
		}
		article = { "source": arguments.post.url, "title": left(arguments.post.title, 400), "description": left(arguments.post.description, 4000) };
		// The cover picture (2026-12-17): LinkedIn doesn't fetch it from the post's page, so it is uploaded first. Without it, the post still goes.
		thumb = linkedInThumb(token, author, toString(arguments.post.image ?: ""));
		if (len(thumb)) {
			article["thumbnail"] = thumb;
		}
		answer = call("POST", base("linkedin", "https://api.linkedin.com") & "/rest/posts", linkedInHeaders(token), toJson({
			"author": author,
			"commentary": linkedInText(textFor(arguments.post, "linkedin")),
			"visibility": "PUBLIC",
			"distribution": { "feedDistribution": "MAIN_FEED", "targetEntities": [], "thirdPartyDistributionChannels": [] },
			"content": { "article": article },
			"lifecycleState": "PUBLISHED",
			"isReshareDisabledByAuthor": javaCast("boolean", false)
		}));
		urn = answer.headers["x-restli-id"] ?: (answer.headers["X-RestLi-Id"] ?: "");
		return { "link": len(urn) ? "https://www.linkedin.com/feed/update/" & urn & "/" : "" };
	}

	private string function linkedInPerson(required string token) {
		var answer = call("GET", base("linkedin", "https://api.linkedin.com") & "/v2/userinfo", { "Authorization": "Bearer " & arguments.token });
		need(answer, "sub");
		return "urn:li:person:" & answer.json.sub;
	}

	/**
	 * @hint The person the token belongs to, as an author: the one Connect found, else asked of LinkedIn (and kept, for the saved token).
	 */
	private string function linkedInSelf(required string token, required struct c) {
		var person = "";
		if (not linkedInTokenTyped(arguments.c)) {
			person = variables.plugin.getSetting("linkedin.person", "");
			if (len(person)) {
				return person;
			}
		}
		person = linkedInPerson(arguments.token);
		if (not linkedInTokenTyped(arguments.c)) {
			variables.plugin.setSetting("linkedin.person", person);
		}
		return person;
	}

	// ********************************************************************************************
	//	LinkedIn's Connect (2026-12-17)
	// ********************************************************************************************

	/**
	 * @hint Connect LinkedIn: keeps what is typed in the card (the answer comes back in another request) and answers { success, url },
	 * the address of LinkedIn's sign-in, which the card opens in a new tab.
	 */
	private struct function connectStart(required string key, required struct given) {
		var c = {};
		var scope = "openid profile w_member_social";
		var state = "";
		if (arguments.key neq "linkedin") {
			return { "success": false, "message": "Only LinkedIn connects this way." };
		}
		try {
			c = credsFor("linkedin", arguments.given);
		} catch (any typedError) {
			return { "success": false, "message": "LinkedIn: " & typedError.message };
		}
		// An emptied Post as means the person themselves (credsFor would keep the saved one).
		if (structKeyExists(arguments.given, "author") and not len(trim(toString(arguments.given.author)))) {
			c.author = "";
		}
		if (not len(c.clientId) or not len(c.clientSecret)) {
			return { "success": false, "message": "LinkedIn: add the Client ID and Client Secret from your LinkedIn app's Auth tab first." };
		}
		variables.plugin.setSetting("linkedin.clientId", c.clientId);
		if (c.clientSecret neq variables.plugin.getSecret("linkedin.clientSecret")) {
			variables.plugin.setSecret("linkedin.clientSecret", left(c.clientSecret, 2000));
		}
		if (c.author neq variables.plugin.getSetting("linkedin.author", "")) {
			variables.plugin.setSetting("linkedin.author", c.author);
		}
		if (find("urn:li:organization:", c.author)) {
			scope &= " w_organization_social";
		}
		state = variables.plugin.expectSignIn({ "network": "linkedin", "scope": scope });
		return { "success": true, "message": "Sign in on LinkedIn's page.", "redirectUri": variables.plugin.signInReturnUrl(),
			"url": base("linkedin-oauth", "https://www.linkedin.com") & "/oauth/v2/authorization?response_type=code&client_id=" & pct(c.clientId)
				& "&redirect_uri=" & pct(variables.plugin.signInReturnUrl()) & "&state=" & state & "&scope=" & pct(scope) };
	}

	/**
	 * @hint For the LinkedIn card: { redirectUri, expires (words), ended, renews, page (whether Page posting was allowed), connected }.
	 */
	private struct function linkedInState() {
		var ends = linkedInEnds();
		return {
			"redirectUri": variables.plugin.signInReturnUrl(),
			"connected": isDate(ends) and len(variables.plugin.getSecret("linkedin.token")) gt 0,
			"expires": isDate(ends) ? dateWords(ends) : "",
			"ended": isDate(ends) and ends lt now(),
			"renews": canRenewLinkedIn(),
			"page": linkedInMay("w_organization_social")
		};
	}

	/**
	 * @hint The token to send with: a typed one as it is; the saved one, renewed first when it ends within a week and LinkedIn gave a
	 * refresh token. Throws, saying what to do, when the saved one has ended.
	 */
	private string function linkedInToken(required struct c) {
		var ends = "";
		if (not len(arguments.c.token)) {
			throw(message="Press Connect LinkedIn on the LinkedIn card, or add an access token.");
		}
		if (linkedInTokenTyped(arguments.c)) {
			return arguments.c.token;
		}
		ends = linkedInEnds();
		if (not isDate(ends)) {
			return arguments.c.token;
		}
		if (dateDiff("h", now(), ends) lt 7 * 24 and canRenewLinkedIn()) {
			try {
				return renewLinkedIn();
			} catch (any renewError) {
				variables.plugin.log("Couldn't renew the LinkedIn connection: " & renewError.message, "error");
			}
		}
		if (ends lt now()) {
			throw(message="the connection ended on " & dateWords(ends) & " (LinkedIn ends them after 60 days). Press Reconnect LinkedIn on the LinkedIn card in Integrations, Post to social media.");
		}
		return arguments.c.token;
	}

	private boolean function linkedInTokenTyped(required struct c) {
		return arguments.c.token neq cleanToken(variables.plugin.getSecret("linkedin.token"));
	}

	private any function linkedInEnds() {
		var ends = variables.plugin.getSetting("linkedin.expires", "");
		return isDate(ends) ? parseDateTime(ends) : "";
	}

	private boolean function canRenewLinkedIn() {
		var ends = variables.plugin.getSetting("linkedin.refreshExpires", "");
		return len(variables.plugin.getSecret("linkedin.refreshToken")) gt 0 and len(variables.plugin.getSetting("linkedin.clientId", "")) gt 0
			and (not isDate(ends) or parseDateTime(ends) gt now());
	}

	/**
	 * @hint Whether LinkedIn allowed this scope when the token was made (its answer lists them, with commas or spaces).
	 */
	private boolean function linkedInMay(required string scope) {
		return listFindNoCase(variables.plugin.getSetting("linkedin.scope", ""), arguments.scope, ", ") gt 0;
	}

	/**
	 * @hint Renews the saved token with the refresh token (only apps LinkedIn gives one to). Returns the new token.
	 */
	private string function renewLinkedIn() {
		var json = {};
		lock name="galaxieAutopostLinkedIn_#application.applicationName#" type="exclusive" timeout="30" {
			// Another request may have just renewed it.
			if (isDate(linkedInEnds()) and dateDiff("h", now(), linkedInEnds()) ge 7 * 24) {
				return cleanToken(variables.plugin.getSecret("linkedin.token"));
			}
			json = linkedInTokenRequest({
				"grant_type": "refresh_token",
				"refresh_token": variables.plugin.getSecret("linkedin.refreshToken"),
				"client_id": variables.plugin.getSetting("linkedin.clientId", ""),
				"client_secret": variables.plugin.getSecret("linkedin.clientSecret")
			});
			keepLinkedInTokens(json);
		}
		variables.plugin.log("Renewed the LinkedIn connection, until " & dateWords(linkedInEnds()) & ".");
		return json.access_token;
	}

	/**
	 * @hint Keeps a token LinkedIn just gave. fresh: from Connect, where an answer without a refresh token means the app gets none
	 * (any refresh token from before is dropped, so the card doesn't promise a renewal); a renewal without one keeps the old one.
	 */
	private void function keepLinkedInTokens(required struct json, boolean fresh = false) {
		variables.plugin.setSecret("linkedin.token", left(cleanToken(arguments.json.access_token), 2000));
		variables.plugin.setSetting("linkedin.expires", dateTimeFormat(dateAdd("s", max(60, val(arguments.json.expires_in ?: 5184000)), now()), "yyyy-mm-dd HH:nn:ss"));
		variables.plugin.setSetting("linkedin.scope", left(toString(arguments.json.scope ?: ""), 500));
		if (len(arguments.json.refresh_token ?: "")) {
			variables.plugin.setSecret("linkedin.refreshToken", left(toString(arguments.json.refresh_token), 2000));
			if (val(arguments.json.refresh_token_expires_in ?: 0) gt 0) {
				variables.plugin.setSetting("linkedin.refreshExpires", dateTimeFormat(dateAdd("s", val(arguments.json.refresh_token_expires_in), now()), "yyyy-mm-dd HH:nn:ss"));
			} else {
				// No end date with it: an old one mustn't block the new refresh token.
				variables.plugin.setSetting("linkedin.refreshExpires", "");
			}
		} else if (arguments.fresh) {
			variables.plugin.setSecret("linkedin.refreshToken", "");
			variables.plugin.setSetting("linkedin.refreshExpires", "");
		}
		variables.plugin.setSetting("linkedin.warned", "");
	}

	private void function forgetLinkedInConnection() {
		variables.plugin.setSecret("linkedin.refreshToken", "");
		variables.plugin.setSetting("linkedin.refreshExpires", "");
		variables.plugin.setSetting("linkedin.expires", "");
		variables.plugin.setSetting("linkedin.scope", "");
		variables.plugin.setSetting("linkedin.person", "");
		variables.plugin.setSetting("linkedin.warned", "");
	}

	/**
	 * @hint LinkedIn's token address, server to server (a form, with the Client Secret). Returns its answer, with access_token; throws
	 * with words for the owner (never the secret) when LinkedIn says no.
	 */
	private struct function linkedInTokenRequest(required struct fields) {
		var answer = {};
		var json = {};
		var name = "";
		var code = "";
		cfhttp(method="post", url=base("linkedin-oauth", "https://www.linkedin.com") & "/oauth/v2/accessToken", timeout=variables.timeoutSeconds, redirect=false, throwOnError=false, charset="utf-8", result="answer") {
			cfhttpparam(type="header", name="User-Agent", value=userAgent());
			cfhttpparam(type="header", name="Accept", value="application/json");
			for (name in arguments.fields) {
				cfhttpparam(type="formfield", name=name, value=arguments.fields[name]);
			}
		}
		json = isJSON(answer.fileContent ?: "") ? deserializeJSON(answer.fileContent) : {};
		json = isStruct(json) ? json : {};
		if (val(listFirst(answer.statusCode ?: "0", " ")) eq 200 and len(json.access_token ?: "")) {
			return json;
		}
		code = toString(json.error ?: "");
		if (code eq "invalid_client" or findNoCase("client", json.error_description ?: "") and findNoCase("authentication", json.error_description ?: "")) {
			throw(message="LinkedIn didn't take the Client ID and Client Secret. Copy them again from your app's Auth tab, then press Connect LinkedIn.");
		}
		if (findNoCase("redirect_uri", json.error_description ?: "")) {
			throw(message="LinkedIn says the redirect URL doesn't match. On your app's Auth tab, the redirect URL must be exactly " & variables.plugin.signInReturnUrl());
		}
		if (code eq "invalid_grant" or code eq "invalid_request") {
			throw(message=(arguments.fields.grant_type eq "refresh_token" ? "LinkedIn wouldn't renew the connection (" : "the sign-in code ran out or was already used (") & code & ")" & (len(json.error_description ?: "") ? ": " & left(json.error_description, 200) : "") & ". Press Connect LinkedIn again.");
		}
		if (val(listFirst(answer.statusCode ?: "0", " ")) eq 0) {
			throw(message="No answer from LinkedIn" & (len(answer.errorDetail ?: "") ? " (" & answer.errorDetail & ")" : "") & ".");
		}
		throw(message="it answered " & listFirst(answer.statusCode ?: "0", " ") & (len(code) ? " (" & code & (len(json.error_description ?: "") ? ": " & left(json.error_description, 200) : "") & ")" : "") & ".");
	}

	/**
	 * @hint The cover picture as a LinkedIn image (Images API: initializeUpload, then the picture is PUT to the address it gives), for the
	 * link card. An empty string when there's no picture or anything goes wrong: the post goes without it.
	 */
	private string function linkedInThumb(required string token, required string author, required string imageUrl) {
		var picture = {};
		var mime = "";
		var answer = {};
		var uploadUrl = "";
		var image = "";
		var api = base("linkedin", "https://api.linkedin.com");
		if (not reFindNoCase("^https?://", arguments.imageUrl)) {
			return "";
		}
		try {
			cfhttp(method="get", url=arguments.imageUrl, timeout=10, redirect=true, throwOnError=false, getAsBinary="yes", result="picture") {
				cfhttpparam(type="header", name="User-Agent", value=userAgent());
			}
			mime = lCase(listFirst(picture.mimeType ?: (picture.responseHeader["Content-Type"] ?: ""), ";"));
			if (val(listFirst(picture.statusCode ?: "0", " ")) neq 200 or not listFind("image/jpeg,image/png,image/gif", mime) or not isBinary(picture.fileContent) or arrayLen(picture.fileContent) gt 8000000) {
				variables.plugin.log("LinkedIn: the cover picture wasn't sent (" & (len(mime) ? mime : "no picture") & "); the post goes without it.");
				return "";
			}
			answer = call("POST", api & "/rest/images?action=initializeUpload", linkedInHeaders(arguments.token), toJson({ "initializeUploadRequest": { "owner": arguments.author } }));
			uploadUrl = toString(answer.json.value.uploadUrl ?: "");
			image = toString(answer.json.value.image ?: "");
			if (not len(image) or not (reFindNoCase("^https://[a-z0-9.-]+\.linkedin\.com/", uploadUrl) or (api neq "https://api.linkedin.com" and left(uploadUrl, len(api)) eq api))) {
				variables.plugin.log("LinkedIn: its answer for the cover picture wasn't one Galaxie knows; the post goes without it.", "warning");
				return "";
			}
			call("PUT", uploadUrl, { "Authorization": "Bearer " & arguments.token, "Content-Type": mime }, picture.fileContent);
			return image;
		} catch (any pictureError) {
			variables.plugin.log("LinkedIn: the cover picture wasn't sent (" & left(pictureError.message, 200) & "); the post goes without it.", "warning");
			return "";
		}
	}

	private string function dateWords(required any value) {
		return isDate(arguments.value) ? dateFormat(arguments.value, "mmmm d, yyyy") : "";
	}

	private struct function linkedInHeaders(required string token) {
		// LinkedIn's API wants a month (YYYYMM) it still supports, for a year after it comes out: two months back is always one.
		return { "Authorization": "Bearer " & arguments.token, "LinkedIn-Version": dateFormat(dateAdd("m", -2, now()), "yyyymm"), "X-Restli-Protocol-Version": "2.0.0" };
	}

	private string function linkedInText(required string text) {
		// LinkedIn's "little text" reads these as markup, so they are escaped.
		return reReplace(arguments.text, "([\\|{}@\[\]()<>##*_~])", "\\\1", "all");
	}

	private struct function sendX(required struct post, required struct c) {
		var keys = xKeys(arguments.c);
		var address = base("x", "https://api.x.com") & "/2/tweets";
		var answer = call("POST", address, { "Authorization": xAuthorization("POST", address, keys) }, toJson({ "text": textFor(arguments.post, "x") }));
		need(answer, "data");
		return { "link": "https://x.com/i/web/status/" & answer.json.data.id };
	}

	private struct function xKeys(required struct c) {
		var out = {};
		var field = "";
		for (field in ["apiKey", "apiSecret", "accessToken", "accessSecret"]) {
			out[field] = arguments.c[field];
			if (not len(out[field])) {
				throw(message="Add all four X keys: the API key and secret, and the access token and secret.");
			}
		}
		return out;
	}

	/**
	 * @hint The OAuth 1.0a header X wants (HMAC-SHA1). Only the oauth_ values and the address's query are signed: a JSON body isn't.
	 */
	private string function xAuthorization(required string method, required string address, required struct keys, string nonce = "", string timestamp = "") {
		var params = {
			"oauth_consumer_key": arguments.keys.apiKey,
			"oauth_nonce": len(arguments.nonce) ? arguments.nonce : lCase(replace(createUUID(), "-", "", "all")),
			"oauth_signature_method": "HMAC-SHA1",
			"oauth_timestamp": len(arguments.timestamp) ? arguments.timestamp : toString(int(dateDiff("s", createDateTime(1970, 1, 1, 0, 0, 0), dateConvert("local2utc", now())))),
			"oauth_token": arguments.keys.accessToken,
			"oauth_version": "1.0"
		};
		var signed = duplicate(params);
		var pairs = [];
		var name = "";
		var query = listRest(arguments.address, "?");
		var plainAddress = listFirst(arguments.address, "?");
		var signature = "";
		var pair = "";
		if (find("?", arguments.address)) {
			for (pair in listToArray(query, "&")) {
				signed[urlDecode(listFirst(pair, "="))] = urlDecode(listRest(pair, "="));
			}
		}
		for (name in signed) {
			arrayAppend(pairs, pct(name) & "=" & pct(signed[name]));
		}
		arraySort(pairs, "text");
		signature = binaryEncode(binaryDecode(hmac(uCase(arguments.method) & "&" & pct(plainAddress) & "&" & pct(arrayToList(pairs, "&")),
			pct(arguments.keys.apiSecret) & "&" & pct(arguments.keys.accessSecret), "HmacSHA1", "utf-8"), "hex"), "base64");
		params["oauth_signature"] = signature;
		pairs = [];
		for (name in params) {
			arrayAppend(pairs, pct(name) & "=""" & pct(params[name]) & """");
		}
		arraySort(pairs, "text");
		return "OAuth " & arrayToList(pairs, ", ");
	}

	/**
	 * @hint For the plugin's own test: the X signature for fixed values, to compare with X's documented example.
	 */
	public string function xSignatureForTest(required string method, required string address, required struct keys, required string nonce, required string timestamp) {
		return xAuthorization(arguments.method, arguments.address, arguments.keys, arguments.nonce, arguments.timestamp);
	}

	private string function pct(required string value) {
		// RFC 3986, as OAuth wants: everything but letters, digits and - . _ ~
		return replace(replace(replace(createObject("java", "java.net.URLEncoder").encode(arguments.value, "UTF-8"), "+", "%20", "all"), "*", "%2A", "all"), "%7E", "~", "all");
	}

	private struct function sendFacebook(required struct post, required struct c) {
		var pageId = arguments.c.pageId;
		var token = arguments.c.token;
		var answer = {};
		if (not len(pageId) or not len(token)) {
			throw(message="Add the Facebook Page id and a Page access token.");
		}
		answer = call("POST", base("facebook", "https://graph.facebook.com") & "/" & pageId & "/feed", {},
			{ "message": textFor(arguments.post, "facebook"), "link": arguments.post.url, "access_token": token });
		need(answer, "id");
		return { "link": "https://www.facebook.com/" & answer.json.id };
	}

	private struct function sendThreads(required struct post, required struct c) {
		var token = arguments.c.token;
		var root = base("threads", "https://graph.threads.net") & "/v1.0";
		var made = {};
		var published = {};
		var link = "";
		if (not len(token)) {
			throw(message="Add a Threads access token.");
		}
		made = call("POST", root & "/me/threads", {}, { "media_type": "TEXT", "text": textFor(arguments.post, "threads"), "access_token": token });
		need(made, "id");
		published = call("POST", root & "/me/threads_publish", {}, { "creation_id": made.json.id, "access_token": token });
		need(published, "id");
		try {
			link = call("GET", root & "/" & published.json.id & "?fields=permalink&access_token=" & pct(token), {}).json.permalink ?: "";
		} catch (any linkError) {}
		return { "link": link };
	}

	/**
	 * @hint Where an Instagram token posts (2026-12-14): an Instagram-login token (IG...) to graph.instagram.com as /me; a Facebook-login
	 * token (EAA..., Meta's "API setup with Unified login" or "with Facebook login", eg. a system user's) to graph.facebook.com as the
	 * Instagram account: the one typed on the card, or the one linked to the token's Facebook Page. { root, id, facebook }.
	 */
	private struct function instagramRoute(required struct c) {
		var out = { "root": base("instagram", "https://graph.instagram.com"), "id": "me", "facebook": false };
		var pages = {};
		var page = "";
		if (not reFind("^EAA", arguments.c.token)) {
			return out;
		}
		out.facebook = true;
		out.root = base("instagramfb", "https://graph.facebook.com") & "/" & variables.facebookGraphVersion;
		if (len(arguments.c.accountId ?: "")) {
			out.id = arguments.c.accountId;
			return out;
		}
		// connected_instagram_account too (2026-12-16): a Page linked through Accounts Center can have only that one.
		pages = call("GET", out.root & "/me/accounts?fields=name,instagram_business_account%7Bid%7D,connected_instagram_account%7Bid%7D&limit=100&access_token=" & pct(arguments.c.token), {});
		if (isStruct(pages.json) and isArray(pages.json.data ?: "")) {
			for (page in pages.json.data) {
				if (isStruct(page.instagram_business_account ?: "") and len(page.instagram_business_account.id ?: "")) {
					out.id = toString(page.instagram_business_account.id);
					return out;
				}
				if (isStruct(page.connected_instagram_account ?: "") and len(page.connected_instagram_account.id ?: "")) {
					out.id = toString(page.connected_instagram_account.id);
					return out;
				}
			}
		}
		// 2026-12-16: say which it is. No Pages at all is the token's permissions (pages_show_list), not the link.
		if (not (isStruct(pages.json) and isArray(pages.json.data ?: "") and arrayLen(pages.json.data))) {
			throw(message="this Facebook-login token can't see any Facebook Page. Make the token again with pages_show_list (and pages_read_engagement) ticked, with the Page assigned to the system user, or type the Instagram account id (17 digits, starting 1784, in Business settings > Instagram accounts).");
		}
		throw(message="this token sees " & arrayLen(pages.json.data) & " Facebook Page" & (arrayLen(pages.json.data) eq 1 ? "" : "s") & ", and none has an Instagram account linked. Link it in the Page's settings (Linked accounts), or type the Instagram account id (17 digits, starting 1784, in Business settings > Instagram accounts).");
	}

	private struct function sendInstagram(required struct post, required struct c) {
		var token = arguments.c.token;
		var route = {};
		var root = "";
		var made = {};
		var published = {};
		var link = "";
		var tries = 0;
		if (not len(token)) {
			throw(message="Add an Instagram access token.");
		}
		if (not len(arguments.post.image)) {
			throw(message="Instagram needs a picture, and this post has no cover picture.");
		}
		if (not reFindNoCase("\.jpe?g$", listFirst(arguments.post.image, "?"))) {
			throw(message="Instagram takes only JPEG pictures, and this post's cover is a ." & lCase(listLast(listFirst(arguments.post.image, "?"), ".")) & ".");
		}
		route = instagramRoute(arguments.c);
		root = route.root;
		made = call("POST", root & "/" & route.id & "/media", {}, { "image_url": arguments.post.image, "caption": textFor(arguments.post, "instagram"), "access_token": token });
		need(made, "id");
		// Instagram fetches the picture first; publishing too soon answers "not ready".
		while (true) {
			tries++;
			sleep(tries eq 1 ? 2000 : 5000);
			try {
				published = call("POST", root & "/" & route.id & "/media_publish", {}, { "creation_id": made.json.id, "access_token": token });
				need(published, "id");
				break;
			} catch (any notReady) {
				if (tries ge 3) {
					rethrow;
				}
			}
		}
		try {
			link = call("GET", root & "/" & published.json.id & "?fields=permalink&access_token=" & pct(token), {}).json.permalink ?: "";
		} catch (any linkError) {}
		return { "link": link };
	}

	// ********************************************************************************************
	//	Check: signs in without posting, and says who it found
	// ********************************************************************************************

	private struct function checkNetwork(required string key, required struct data) {
		var c = {};
		var account = "";
		var answer = {};
		var me = {};
		var route = {};
		var address = "";
		var label = "";
		var message = "";
		try {
			label = networkFor(arguments.key).label;
			c = credsFor(arguments.key, givenFor(arguments.data));
			switch (arguments.key) {
				case "bluesky":
					account = "@" & blueskySession(c).handle;
					break;
				case "mastodon":
					if (not len(c.server) or not len(c.token)) { throw(message="Add the Mastodon server and an access token."); }
					answer = call("GET", base("mastodon", "https://" & c.server) & "/api/v1/accounts/verify_credentials", { "Authorization": "Bearer " & c.token });
					need(answer, "acct");
					account = "@" & answer.json.acct & "@" & c.server;
					break;
				case "linkedin":
					answer = call("GET", base("linkedin", "https://api.linkedin.com") & "/v2/userinfo", { "Authorization": "Bearer " & linkedInToken(c) });
					need(answer, "sub");
					account = answer.json.name ?: "your LinkedIn account";
					if (not linkedInTokenTyped(c)) {
						variables.plugin.setSetting("linkedin.person", "urn:li:person:" & answer.json.sub);
					}
					break;
				case "x":
					address = base("x", "https://api.x.com") & "/2/users/me";
					answer = call("GET", address, { "Authorization": xAuthorization("GET", address, xKeys(c)) });
					need(answer, "data");
					account = "@" & answer.json.data.username;
					break;
				case "facebook":
					if (not len(c.pageId) or not len(c.token)) { throw(message="Add the Facebook Page id and a Page access token."); }
					// A Page's own token answers /me as the Page. Any other answer is a person's token, which can't post to the Page.
					me = call("GET", base("facebook", "https://graph.facebook.com") & "/me?fields=id,name&access_token=" & pct(c.token), {});
					need(me, "id");
					if (toString(me.json.id) neq c.pageId) {
						throw(message="this token is " & (len(me.json.name ?: "") ? me.json.name & "'s" : "a person's") & " own token, not the Page's. "
							& "In the Graph API Explorer, ask for me/accounts and use the access_token next to your Page, with that Page's id.");
					}
					account = me.json.name ?: c.pageId;
					break;
				case "threads":
					if (not len(c.token)) { throw(message="Add a Threads access token."); }
					answer = call("GET", base("threads", "https://graph.threads.net") & "/v1.0/me?fields=username&access_token=" & pct(c.token), {});
					need(answer, "username");
					account = "@" & answer.json.username;
					break;
				case "instagram":
					if (not len(c.token)) { throw(message="Add an Instagram access token."); }
					route = instagramRoute(c);
					answer = call("GET", route.root & "/" & route.id & "?fields=username&access_token=" & pct(c.token), {});
					need(answer, "username");
					account = "@" & answer.json.username;
					// A Facebook-login token: the account found through the Page is kept, so sending doesn't look it up each time.
					if (route.facebook and not c.typed and not len(c.accountId ?: "")) {
						variables.plugin.setSetting("instagram.accountId", route.id);
					}
					break;
			}
		} catch (any checkError) {
			// Instagram (2026-12-14b): say where the token went and what kind it is (never the token), to tell which code is running.
			if (arguments.key eq "instagram" and len(c.token ?: "")) {
				return { "success": false, "message": label & ": " & checkError.message & " [plugin 2026-12-16; sent to "
					& (isStruct(route) and len(route.root ?: "") ? listGetAt(route.root, 2, "/") : (reFind("^EAA", c.token) ? "graph.facebook.com, looking up the Page" : "not sent")) & "; the token starts with "
					& left(c.token, 3) & " and is " & len(c.token) & " characters long]" };
			}
			return { "success": false, "message": (len(label) ? label & ": " : "") & checkError.message };
		}
		if (not c.typed) {
			variables.plugin.setSetting(arguments.key & ".account", left(account, 200));
		}
		message = arguments.key eq "facebook" ? "Connected to " & account & "." : "Connected as " & account & ".";
		return { "success": true, "message": message & (c.typed ? " Nothing is saved yet: click Save to keep it." : " Nothing was posted."), "account": account, "typed": c.typed };
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	/**
	 * @hint One call to a network. body: a string (sent as JSON, or the bytes as they are) or a struct (sent as a form). Returns { code, json, text, headers }; throws with the network's own words when it says no.
	 */
	private struct function call(required string method, required string address, struct headers = {}, any body = "", string path = "") {
		var answer = {};
		var name = "";
		var out = { "code": 0, "json": {}, "text": "", "headers": {} };
		var target = arguments.address & arguments.path;
		cfhttp(method=lCase(arguments.method), url=target, timeout=variables.timeoutSeconds, redirect=false, throwOnError=false, charset="utf-8", result="answer") {
			cfhttpparam(type="header", name="User-Agent", value=userAgent());
			cfhttpparam(type="header", name="Accept", value="application/json");
			for (name in arguments.headers) {
				cfhttpparam(type="header", name=name, value=arguments.headers[name]);
			}
			if (isStruct(arguments.body)) {
				for (name in arguments.body) {
					cfhttpparam(type="formfield", name=name, value=arguments.body[name]);
				}
			} else if (isBinary(arguments.body)) {
				cfhttpparam(type="body", value=arguments.body);
			} else if (len(arguments.body)) {
				if (not structKeyExists(arguments.headers, "Content-Type")) {
					cfhttpparam(type="header", name="Content-Type", value="application/json; charset=utf-8");
				}
				cfhttpparam(type="body", value=arguments.body);
			}
		}
		out.code = val(listFirst(answer.statusCode ?: "0", " "));
		out.text = isBinary(answer.fileContent ?: "") ? charsetEncode(answer.fileContent, "utf-8") : toString(answer.fileContent ?: "");
		if (isStruct(answer.responseHeader ?: "")) {
			for (name in answer.responseHeader) {
				out.headers[lCase(name)] = isSimpleValue(answer.responseHeader[name]) ? answer.responseHeader[name] : "";
			}
		}
		if (isJSON(out.text)) {
			out.json = deserializeJSON(out.text);
			if (not isStruct(out.json)) {
				out.json = { "items": out.json };
			}
		}
		if (out.code eq 0) {
			throw(message="No answer from " & listGetAt(target, 2, "/") & (len(answer.errorDetail ?: "") ? " (" & answer.errorDetail & ")" : "") & ".");
		}
		if (out.code lt 200 or out.code ge 300) {
			throw(message=networkWords(out, target));
		}
		return out;
	}

	private string function networkWords(required struct answer, string target = "") {
		var json = arguments.answer.json;
		var said = "";
		var fbCode = 0;
		// Facebook's Graph API: its error numbers say more than the status code does.
		if (findNoCase("facebook", arguments.target) and isStruct(json.error ?: "")) {
			fbCode = val(json.error.code ?: 0);
			// 2026-12-16: an Instagram account id that is really a Facebook person's or Page's id answers #12 ("username field is deprecated").
			if (fbCode eq 12 and findNoCase("username", json.error.message ?: "")) {
				return "the Account id isn't an Instagram account's id (Facebook answered ##12 for it). Use the Instagram account's id, 17 digits starting 1784 (Business settings > Instagram accounts), or leave the box empty to find it from your Page.";
			}
			if (fbCode eq 190) {
				return "Facebook says the token isn't good any more (##190): it ran out, or the password or the app's access changed. Make a new Page access token.";
			}
			if (fbCode eq 200 or (fbCode ge 200 and fbCode lt 300) or fbCode eq 10) {
				return "Facebook says this token can't post to the Page (##" & fbCode & "). Use the Page's own token, the access_token next to your Page in me/accounts, "
					& "made with pages_manage_posts and pages_read_engagement. Test connection tells you which kind of token it is.";
			}
		}
		// graph.instagram.com reads only Instagram-login tokens (IG...); a Facebook-login token (EAA...) answers "Cannot parse access token" there.
		if (findNoCase("graph.instagram.com", arguments.target) and isStruct(json.error ?: "") and findNoCase("parse access token", json.error.message ?: "")) {
			return "Instagram couldn't read this token (it answered " & arguments.answer.code & ": Cannot parse access token). An Instagram-login token starts with IG; "
				& "a Facebook-login token starts with EAA and is sent to graph.facebook.com instead. Check that the whole token was copied, from the first letter to the last.";
		}
		if (isStruct(json.error ?: "") and len(json.error.message ?: "")) {
			said = json.error.message;
		} else if (len(json.message ?: "") and isSimpleValue(json.message)) {
			said = json.message;
		} else if (len(json.detail ?: "") and isSimpleValue(json.detail)) {
			said = json.detail;
		} else if (len(json.error_description ?: "")) {
			said = json.error_description;
		} else if (isSimpleValue(json.error ?: {}) and len(json.error ?: "")) {
			said = json.error;
		} else if (isArray(json.errors ?: "") and arrayLen(json.errors) and isStruct(json.errors[1])) {
			said = json.errors[1].message ?: (json.errors[1].detail ?: "");
		} else if (isStruct(json.errors ?: "") ) {
			said = serializeJSON(json.errors);
		}
		said = reReplace(trim(said), "[.\s]+$", "");
		if (arguments.answer.code eq 401 or arguments.answer.code eq 403) {
			return "it said no (" & arguments.answer.code & ")" & (len(said) ? ": " & left(said, 200) : "") & ". The token or password may have run out; make a new one.";
		}
		if (arguments.answer.code eq 429) {
			return "too many posts for now (429). Try again later.";
		}
		return "it answered " & arguments.answer.code & (len(said) ? ": " & left(said, 200) : (len(arguments.answer.text) ? ": " & left(reReplace(arguments.answer.text, "<[^>]*>", " ", "all"), 150) : "")) & ".";
	}

	private void function need(required struct answer, required string field) {
		if (not isStruct(arguments.answer.json) or not structKeyExists(arguments.answer.json, arguments.field)) {
			throw(message="its answer was missing " & arguments.field & ".");
		}
	}

	private string function base(required string key, required string real) {
		var testBase = variables.plugin.getSetting("testBase", "");
		if (len(testBase) and reFindNoCase("^https?://(localhost|127\.0\.0\.1)(:[0-9]+)?(/|$)", application.blogHostUrl ?: "") and reFindNoCase("^http://[a-z0-9.-]+(:[0-9]+)?$", testBase)) {
			return testBase & "/" & arguments.key;
		}
		return arguments.real;
	}

	private string function userAgent() {
		return "Galaxie-Blog-Autopost/1 (+" & (application.blogHostUrl ?: "") & ")";
	}

	private string function isoNow() {
		return dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd") & "T" & dateTimeFormat(dateConvert("local2utc", now()), "HH:nn:ss") & ".000Z";
	}

	private string function short(required string text, required numeric most) {
		return len(arguments.text) le arguments.most ? arguments.text : trim(left(arguments.text, arguments.most - 1)) & chr(8230);
	}

	private boolean function isTrue(required any value) {
		return isBoolean(arguments.value) and arguments.value;
	}

	/**
	 * @hint JSON with every value as it is meant: strings stay strings on both engines (Adobe ColdFusion's serializeJSON can turn "12" into 12).
	 */
	private string function toJson(required any value) {
		var parts = [];
		var key = "";
		var item = "";
		var className = "";
		if (isStruct(arguments.value)) {
			for (key in arguments.value) {
				arrayAppend(parts, jsonString(key) & ":" & toJson(arguments.value[key]));
			}
			return "{" & arrayToList(parts, ",") & "}";
		}
		if (isArray(arguments.value)) {
			for (item in arguments.value) {
				arrayAppend(parts, toJson(item));
			}
			return "[" & arrayToList(parts, ",") & "]";
		}
		className = arguments.value.getClass().getName();
		if (className eq "java.lang.Boolean") {
			return arguments.value ? "true" : "false";
		}
		if (listFind("java.lang.Integer,java.lang.Long,java.lang.Short", className)) {
			return toString(arguments.value);
		}
		return jsonString(toString(arguments.value));
	}

	private string function jsonString(required string text) {
		var out = createObject("java", "java.lang.StringBuilder").init('"');
		var i = 0;
		var c = 0;
		for (i = 1; i le len(arguments.text); i++) {
			c = asc(mid(arguments.text, i, 1));
			if (c eq 34) { out.append('\"'); }
			else if (c eq 92) { out.append("\\"); }
			else if (c eq 10) { out.append("\n"); }
			else if (c eq 13) { out.append("\r"); }
			else if (c eq 9) { out.append("\t"); }
			else if (c lt 32) { out.append("\u" & right("000" & formatBaseN(c, 16), 4)); }
			else { out.append(mid(arguments.text, i, 1)); }
		}
		out.append('"');
		return out.toString();
	}

}
