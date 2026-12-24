/*
	This blog's optional keys (2026-12-24, owner: "we can manage the various api keys for the various sites"): which are set, their
	last four characters, whether their last test passed, and replacing one. The Sites window (SitesWatch.cfc) asks each site for this
	over the API (PublicApi.cfc GET /keys, POST /keys/{key}), and this blog directly.

	A key is never given back. What leaves this component for a secret key is set or missing, its last four characters, and a
	fingerprint: a one-way hash that is the same on every site, so sites that share a key can be told apart from those that don't.
	Both only for keys of 16 characters or more: a short one may be a word somebody chose, which the hash would let others guess.
	The mail password is one of those, so it shows only as set or missing.

	Not here at all: webhook secrets, the fediverse private key, the directory and database passwords and the encryption keys.
	Shown but not replaced from another site: Stripe's keys (whoever could change them could send the payments elsewhere), X's four
	keys and LinkedIn's client secret (each only works together with other values), and public ids, which are each site's own.

	Replacing: the new key is tried first, where there is a test, and saved only when it works, so the old key stays in use until
	then. Another site may replace keys here only when acceptKeyChanges=yes is under [sites] in config/galaxie.ini.cfm, with a token
	that has the Keys part and works as an Administrator (PublicApi.cfc routeKeyReplace).
*/
component displayName="SiteKeys" output="false" hint="This blog's optional keys: their state, their tests and replacing one (2026-12-24)." {

	variables.fingerprintLabel = "galaxie-site-key-v1";
	variables.shortest = 16;
	variables.testEverySeconds = 300;

	public any function init() output="false" {
		return this;
	}

	/**
	 * @hint Every key, in the table's order: id (letters, digits and dashes), label, kind (blogOption, plugin, signIn, stripe, mail),
	 * where it is, public, test (there is one) and replace (it may be replaced from the Sites window).
	 */
	public array function catalog() output="false" {
		return [
			{ "id": "azure-maps", "label": "Azure Maps", "kind": "blogOption", "at": "AzureMapsApiKey", "public": false, "test": true, "replace": true },
			{ "id": "google-analytics", "label": "Google Analytics", "kind": "blogOption", "at": "GoogleAnalyticsString", "public": true, "test": false, "replace": false },
			{ "id": "facebook-app", "label": "Facebook App ID", "kind": "blogOption", "at": "FacebookAppId", "public": true, "test": false, "replace": false },
			{ "id": "bluesky", "label": "Bluesky app password", "kind": "plugin", "at": "bluesky.appPassword", "public": false, "test": true, "replace": true },
			{ "id": "mastodon", "label": "Mastodon token", "kind": "plugin", "at": "mastodon.token", "public": false, "test": true, "replace": true },
			{ "id": "linkedin", "label": "LinkedIn token", "kind": "plugin", "at": "linkedin.token", "public": false, "test": true, "replace": true },
			{ "id": "linkedin-secret", "label": "LinkedIn client secret", "kind": "plugin", "at": "linkedin.clientSecret", "public": false, "test": false, "replace": false },
			{ "id": "x", "label": "X access token", "kind": "plugin", "at": "x.accessToken", "public": false, "test": true, "replace": false },
			{ "id": "facebook", "label": "Facebook Page token", "kind": "plugin", "at": "facebook.token", "public": false, "test": true, "replace": true },
			{ "id": "threads", "label": "Threads token", "kind": "plugin", "at": "threads.token", "public": false, "test": true, "replace": true },
			{ "id": "instagram", "label": "Instagram token", "kind": "plugin", "at": "instagram.token", "public": false, "test": true, "replace": true },
			{ "id": "signin-google", "label": "Google sign-in secret", "kind": "signIn", "at": "memberGoogleClientSecret", "public": false, "test": false, "replace": true },
			{ "id": "signin-microsoft", "label": "Microsoft sign-in secret", "kind": "signIn", "at": "memberMicrosoftClientSecret", "public": false, "test": false, "replace": true },
			{ "id": "signin-github", "label": "GitHub sign-in secret", "kind": "signIn", "at": "memberGithubClientSecret", "public": false, "test": false, "replace": true },
			{ "id": "signin-other", "label": "Other sign-in secret", "kind": "signIn", "at": "memberOidcClientSecret", "public": false, "test": false, "replace": true },
			{ "id": "stripe-live", "label": "Stripe live key", "kind": "stripe", "at": "live", "public": false, "test": true, "replace": false },
			{ "id": "stripe-test", "label": "Stripe test key", "kind": "stripe", "at": "test", "public": false, "test": true, "replace": false },
			{ "id": "mail", "label": "Mail password", "kind": "mail", "at": "", "public": false, "test": false, "replace": false }
		];
	}

	public struct function findKey(required string id) output="false" hint="One key of the catalog, or an empty struct." {
		var item = {};
		for (item in catalog()) {
			if (compare(item.id, arguments.id) eq 0) {
				return item;
			}
		}
		return {};
	}

	public boolean function acceptsChanges() output="false" hint="acceptKeyChanges=yes under [sites] in config/galaxie.ini.cfm: another site may replace this blog's keys. Off when it isn't there." {
		try {
			return lCase(trim(getProfileString(application.blogIniPath, "sites", "acceptKeyChanges"))) eq "yes";
		} catch (any e) {
			return false;
		}
	}

	// ********************************************************************************************
	//	What may be shown
	// ********************************************************************************************

	/**
	 * @hint { acceptsChanges, keys: [{ id, state (set, missing or failing), ends, shown, fingerprint, testedAt, problem }] }. Never a secret.
	 */
	public struct function getState() output="false" {
		var out = { "acceptsChanges": javaCast("boolean", acceptsChanges()), "keys": [] };
		var item = {};
		var row = {};
		var value = "";
		var last = {};
		for (item in catalog()) {
			value = readKey(item);
			row = { "id": item.id, "state": len(value) ? "set" : "missing", "ends": "", "shown": "", "fingerprint": "", "testedAt": "", "problem": "" };
			if (len(value) and item.kind neq "mail") {
				if (item.public) {
					row["shown"] = "ID " & left(value, 200);
				} else if (len(value) gte variables.shortest) {
					row["ends"] = "..." & right(value, 4);
				}
				if (len(value) gte variables.shortest) {
					row["fingerprint"] = "k" & fingerprint(value);
				}
				last = readTest(item, value);
				if (not structIsEmpty(last)) {
					row["testedAt"] = last.at;
					if (not last.ok) {
						row["state"] = "failing";
						row["problem"] = last.problem;
					}
				}
			}
			arrayAppend(out.keys, row);
		}
		return out;
	}

	private string function fingerprint(required string value) output="false" hint="The same for the same key on every site, and one-way." {
		return lCase(hmac(arguments.value, variables.fingerprintLabel, "HmacSHA256", "utf-8"));
	}

	private string function endsWords(required string value) output="false" {
		return len(arguments.value) gte variables.shortest ? " It ends in " & right(arguments.value, 4) & "." : "";
	}

	private string function withoutKey(required string text, required string value) output="false" hint="A message without the key in it, as it is or as it looks in an address." {
		var out = arguments.text;
		if (len(arguments.value)) {
			out = replace(out, arguments.value, "(key)", "all");
			out = replace(out, urlEncodedFormat(arguments.value), "(key)", "all");
		}
		// The Instagram test adds how the token starts, for its own card.
		return left(trim(reReplace(out, "\s*\[plugin [^\]]*\]", "", "all")), 300);
	}

	// ********************************************************************************************
	//	Reading and writing (the value never leaves this component)
	// ********************************************************************************************

	private string function readKey(required struct item) output="false" {
		var value = "";
		try {
			switch (arguments.item.kind) {
				case "blogOption":
					value = queryOption(arguments.item.at);
					break;
				case "plugin":
					value = application.blog.plugins.getSetting("autopost", "secret:" & arguments.item.at, "");
					value = len(value) ? application.signIn.decryptText(value) : "";
					break;
				case "signIn":
					value = application.signIn.getSecret(arguments.item.at);
					break;
				case "stripe":
					value = application.payments.getSecretKeyFor(arguments.item.at);
					break;
				case "mail":
					value = isNull(application.BlogDbObj.getBlogMailServerPassword()) ? "" : application.BlogDbObj.getBlogMailServerPassword();
					break;
			}
		} catch (any readError) {
			logLine("error", "The #arguments.item.label# couldn't be read: #readError.message#");
			return "";
		}
		return trim(value);
	}

	private string function queryOption(required string name) output="false" {
		var rows = ormExecuteQuery("SELECT o.#arguments.name# FROM BlogOption o WHERE o.BlogOptionId = :id", { id: javaCast("int", application.BlogOptionDbObj.getBlogOptionId()) });
		return arrayLen(rows) and arrayIsDefined(rows, 1) ? toString(rows[1]) : "";
	}

	private void function writeKey(required struct item, required string value) output="false" {
		if (arguments.item.kind eq "signIn") {
			application.signIn.setSecret(arguments.item.at, arguments.value);
		} else if (arguments.item.id eq "azure-maps") {
			// Not through the entity: when a save fails, its unsaved value stays in the ORM session and makes the next save, of the old key, fail too.
			transaction {
				ormExecuteQuery("UPDATE BlogOption SET AzureMapsApiKey = :value WHERE BlogOptionId = :id", { value: arguments.value, id: javaCast("int", application.BlogOptionDbObj.getBlogOptionId()) });
			}
			structDelete(application, "blogRowsLoaded");
			application.azureMapsApiKey = arguments.value;
		} else {
			throw(message = "This key can't be replaced here.");
		}
	}

	// ********************************************************************************************
	//	Tests
	// ********************************************************************************************

	/**
	 * @hint Tests every key that has a test, at most once every 5 minutes: { ran, message }. What it finds is kept for getState.
	 */
	public struct function testAll() output="false" {
		var item = {};
		var value = "";
		var found = {};
		var count = 0;
		lock name="galaxieSiteKeysTest_#application.applicationName#" type="exclusive" timeout="5" {
			if (structKeyExists(application, "galaxieSiteKeysTestedAt") and dateDiff("s", application.galaxieSiteKeysTestedAt, now()) lt variables.testEverySeconds) {
				return { "ran": false, "message": "Its keys were tested less than 5 minutes ago." };
			}
			application.galaxieSiteKeysTestedAt = now();
		}
		for (item in catalog()) {
			if (item.test) {
				value = readKey(item);
				if (len(value) and (item.kind neq "plugin" or isObject(application.blog.plugins.getLoaded("autopost")))) {
					found = testKey(item, "");
					keepTest(item, value, found);
					count = count + 1;
				}
			}
		}
		return { "ran": true, "message": "Tested #count# key#count eq 1 ? '' : 's'#." };
	}

	/**
	 * @hint Tests a key: { result, message }. result is ok, bad (the service said no) or unknown (it didn't answer). With no value,
	 * the saved key. Nothing is saved or posted.
	 */
	private struct function testKey(required struct item, required string value) output="false" {
		var key = len(arguments.value) ? arguments.value : readKey(arguments.item);
		var answer = {};
		var words = "";
		var good = false;
		try {
			switch (arguments.item.kind) {
				case "blogOption":
					return testAzure(key);
				case "plugin":
					answer = autopost().adminAction("check", { "network": listFirst(arguments.item.at, "."), "fields": len(arguments.value) ? { "#listLast(arguments.item.at, '.')#": arguments.value } : {} },
						application.blog.plugins.getContext("autopost"));
					good = answer.success;
					words = len(answer.account ?: "") ? "It works, as " & answer.account & "." : answer.message;
					break;
				case "stripe":
					answer = application.payments.testKeys(arguments.item.at);
					// The first line is the secret key itself; the others are about the webhook and the publishable key.
					good = answer.lines[1].ok;
					words = answer.lines[1].text;
					break;
			}
		} catch (any testError) {
			return { "result": "unknown", "message": withoutKey(testError.message, key) };
		}
		words = withoutKey(words, key);
		return { "result": good ? "ok" : (noAnswer(words) ? "unknown" : "bad"), "message": words };
	}

	private boolean function noAnswer(required string words) output="false" hint="Whether a test failed because the service didn't answer, not because of the key." {
		return reFindNoCase("No answer from|Connection Failure|Connection timeout|Connection refused|timed? ?out|Unknown ?Host|it answered 5[0-9][0-9]|\(429\)|(^|: )5[0-9][0-9]\b", arguments.words) gt 0;
	}

	private struct function testAzure(required string key) output="false" hint="One place search, which costs next to nothing. The key goes in a header, never in the address." {
		var answer = {};
		var code = 0;
		cfhttp(method = "get", url = azureAddress() & "/search/address/json?api-version=1.0&limit=1&query=Seattle", timeout = 15, redirect = false, throwOnError = false, result = "answer") {
			cfhttpparam(type = "header", name = "subscription-key", value = arguments.key);
		}
		code = val(left(answer.statusCode ?: "", 3));
		if (code eq 200) {
			return { "result": "ok", "message": "It works: Azure Maps answered." };
		}
		if (listFind("400,401,403", code)) {
			return { "result": "bad", "message": "Azure Maps said no (#code#)." };
		}
		return { "result": "unknown", "message": code ? "Azure Maps answered #code#, so the key couldn't be checked." : "Azure Maps didn't answer, so the key couldn't be checked." };
	}

	private string function azureAddress() output="false" hint="Microsoft's address. On a copy at localhost only, the setting siteKeysTestBase sends the test to a stand-in on the same computer, as the auto-post plugin's testBase does." {
		var testBase = "";
		if (reFindNoCase("^https?://(localhost|127\.0\.0\.1)(:[0-9]+)?(/|$)", application.blogHostUrl ?: "")) {
			testBase = application.events.getSetting(0, "siteKeysTestBase", "");
			if (reFind("^http://127\.0\.0\.1:[0-9]+$", testBase)) {
				return testBase & "/azure";
			}
		}
		return "https://atlas.microsoft.com";
	}

	private any function autopost() output="false" {
		var plugin = application.blog.plugins.getLoaded("autopost");
		if (not isObject(plugin)) {
			throw(message = "The Post to social media plugin is off on this site.");
		}
		return plugin;
	}

	private void function keepTest(required struct item, required string value, required struct found) output="false" hint="The last test of the key that is in use, tied to that key by the start of its fingerprint. An unknown result changes nothing." {
		if (arguments.found.result eq "unknown") {
			return;
		}
		application.events.setSetting(0, "siteKeyTest:" & arguments.item.id, (arguments.found.result eq "ok" ? "ok" : "bad") & "|" & isoNow() & "|" & left(testMark(arguments.value), 24)
			& "|" & (arguments.found.result eq "ok" ? "" : left(replace(arguments.found.message, "|", " ", "all"), 200)));
	}

	private struct function readTest(required struct item, required string value) output="false" {
		var parts = listToArray(application.events.getSetting(0, "siteKeyTest:" & arguments.item.id, ""), "|", true);
		if (arrayLen(parts) lt 4 or parts[3] neq left(testMark(arguments.value), 24)) {
			return {};
		}
		return { "ok": parts[1] eq "ok", "at": parts[2], "problem": parts[4] };
	}

	private string function testMark(required string value) output="false" hint="Kept in the database, so it is made with the blog's own key, not the shared label." {
		return application.signIn.keyedHash("siteKeyTest:" & arguments.value);
	}

	// ********************************************************************************************
	//	Replacing
	// ********************************************************************************************

	/**
	 * @hint Replaces one key: { success, result (tested, saved, kept or refused), message }. Tried first where there is a test, and saved only
	 * when it works; if the saved key doesn't read back, the old one is put back. The caller has checked who may do this.
	 */
	public struct function replaceKey(required string id, required string value, required string by) output="false" {
		var item = findKey(arguments.id);
		var key = trim(arguments.value);
		var before = "";
		var found = { "result": "", "message": "" };
		var saved = {};
		var problem = checkValue(item, key);
		if (len(problem)) {
			return { "success": false, "result": "refused", "message": problem };
		}
		lock name="galaxieSiteKeysReplace_#application.applicationName#" type="exclusive" timeout="60" {
			before = readKey(item);
			if (compare(before, key) eq 0) {
				return { "success": true, "result": "saved", "message": "This site already uses that key. Nothing was changed." };
			}
			if (item.test) {
				found = testKey(item, key);
				if (found.result neq "ok") {
					logLine("warning", "#item.label# not replaced by #arguments.by#, the old one stays: #found.message#");
					return { "success": false, "result": "kept", "message": "The new key didn't pass its test, so the old one stays. " & found.message };
				}
			}
			try {
				if (item.kind eq "plugin") {
					// The plugin saves its own token, with the account it belongs to.
					saved = autopost().adminAction("keepToken", { "network": listFirst(item.at, "."), "field": listLast(item.at, "."), "value": key }, application.blog.plugins.getContext("autopost"));
					if (not saved.success) {
						throw(message = saved.message);
					}
				} else {
					writeKey(item, key);
				}
				if (compare(readKey(item), key) neq 0) {
					throw(message = "it didn't read back as it was sent");
				}
			} catch (any writeError) {
				problem = withoutKey(writeError.message, key);
				try {
					if (item.kind eq "plugin") {
						application.blog.plugins.getContext("autopost").setSecret(item.at, before);
					} else {
						writeKey(item, before);
					}
					if (compare(readKey(item), before) neq 0) {
						throw(message = "it didn't read back");
					}
				} catch (any backError) {
					logLine("error", "#item.label#: the old key couldn't be put back.");
					return { "success": false, "result": "refused", "message": "The key couldn't be saved, and the old one couldn't be put back. Enter it again on that site." };
				}
				logLine("error", "#item.label# not replaced by #arguments.by#, the old one was put back: #problem#");
				return { "success": false, "result": "kept", "message": "The key couldn't be saved, so the old one was put back: #reReplace(problem, '[. ]+$', '')#." };
			}
			// Whoever replaced it, this blog or another one: the error log takes the new key out too, from now on.
			application.blog.publicApi.forgetKnownSecrets();
			if (item.test) {
				keepTest(item, key, found);
			}
			logLine("information", "#item.label# replaced by #arguments.by#.#endsWords(key)#");
		}
		return { "success": true, "result": item.test ? "tested" : "saved", "message": item.test ? "Saved. " & found.message : "Saved. There is no test for this key, so try it on that site." };
	}

	public string function checkValue(required struct item, required string value) output="false" hint="Empty when the value may be sent for this key, otherwise why not." {
		if (structIsEmpty(arguments.item)) {
			return "This site doesn't know that key.";
		}
		if (not arguments.item.replace) {
			return "The #arguments.item.label# can only be changed on the site itself.";
		}
		if (not reFind("^[\x21-\x7E]{8,1000}$", trim(arguments.value))) {
			return "That doesn't look like a key: paste it whole, without spaces or line breaks.";
		}
		// The column in the database.
		if (arguments.item.id eq "azure-maps" and len(trim(arguments.value)) gt 100) {
			return "That's too long for an Azure Maps key.";
		}
		return "";
	}

	private void function logLine(required string type, required string text) output="false" {
		cflog(file = "galaxieSiteKeys", type = arguments.type, text = (request.galaxieLogSite ?: "") & arguments.text);
	}

	private string function isoNow() output="false" {
		return dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd'T'HH:nn:ss'Z'");
	}

}
