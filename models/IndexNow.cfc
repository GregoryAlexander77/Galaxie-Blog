component displayName="IndexNow" output="false" hint="Tells search engines that support IndexNow (Bing, Yandex, Seznam, Naver and others) when a post or page goes live, changes, or comes down, so they look again soon instead of on their next crawl (2026-11-11, owner 11-09)." {

/*
	How it works (https://www.indexnow.org):
	- The blog has a key: 32 letters and digits, made the first time it's needed and kept in the settings (BlogEventSetting, post 0).
	  The same key is written to <key>.txt in the blog's own folder, so the search engines can see that the blog really sent it.
	  A blog in a folder (www.example.com/blog/) can only send addresses inside that folder, which is where its posts are.
	- When a post or page that is live (released, not removed, its date not in the future) is saved, released, renamed, or taken
	  down, its address goes to api.indexnow.org, which passes it to every search engine that takes part. A new address and the
	  old one both go when the address changed. Google doesn't take part; its sitemap does that job.
	- It runs in the background (cfthread), so a save never waits for it and never fails because of it. Each send is one line in
	  the galaxieIndexNow log (galaxieIndexNow.log in the ColdFusion or Lucee logs folder).
	- The same address isn't sent again within 10 minutes (saving a post three times in a row sends it once).
	- Nothing is sent from a test site (localhost, a private address, a name with no dot, .local or .test).
	- On by default for a new blog (the installer saves indexNow=1); an updated blog is off until the box in Blog Options,
	  Search Engines, is checked.

	Callers take a snapshot before the change and pass it back after: snapshot(postId) then changed(postId, snapshot).

	2026-11-21: converted from tags to script (no change in what it does).
*/

public boolean function isOn() output="false" {
	return application.events.getSetting(0, "indexNow", "0") eq "1";
}

public boolean function isProduction() output="false" hint="Blog Settings, Is Production (2026-11-18): a development site never tells the search engines anything." {
	return application.blog.isProductionSite();
}

public void function setOn(required boolean on) output="false" {
	// Not on a development site (Blog Settings, Is Production unchecked).
	if (arguments.on and not isProduction()) { arguments.on = false; }
	application.events.setSetting(0, "indexNow", arguments.on ? "1" : "0");
	if (arguments.on) {
		try {
			getKey();
		} catch (any cfcatch) {
			cflog(file = "galaxieIndexNow", type = "warning", text = (request.galaxieLogSite ?: "") & "Turned on, but the key file could not be written: #cfcatch.message#");
		}
	}
}

	public string function getKey() output="false" hint="The blog's key, made the first time; makes sure <key>.txt is in the blog's folder." {
		var key = application.events.getSetting(0, "indexNowKey", "");
		var path = "";
		if (not reFind("^[A-Za-z0-9]{32}$", key)) {
			lock name="galaxieIndexNowKey_#application.applicationName#" type="exclusive" timeout="10" {
				key = application.events.getSetting(0, "indexNowKey", "");
				if (not reFind("^[A-Za-z0-9]{32}$", key)) {
					key = lCase(replace(createUUID(), "-", "", "all"));
					application.events.setSetting(0, "indexNowKey", key);
				}
			}
		}
		path = keyFilePath(key);
		// Readable by everyone (644): on Linux a file Lucee writes can come out 600, and then the web server answers the search engines'
		// key check with 403 Forbidden and every send is refused. A key file written before this fix gets its mode set once per start.
		if (not fileExists(path)) {
			cffile(action="write", file=path, output=key, charset="utf-8", addnewline="false", mode="644");
		} else if (not structKeyExists(variables, "keyFileModeChecked")) {
			try {
				fileSetAccessMode(path, "644");
			} catch (any cfcatch) {
			}
		}
		variables.keyFileModeChecked = true;
		return key;
	}

private string function keyFilePath(required string key) output="false" {
	return reReplace(application.rootDirectoryPath, "[\\/]+$", "") & "/" & arguments.key & ".txt";
}

public string function keyFileUrl() output="false" {
	return reReplace(application.blogHostUrl, "/+$", "") & "/" & getKey() & ".txt";
}

public boolean function isTestSite() output="false" hint="True for an address the search engines can't reach: nothing is sent from it." {
	var host = lCase(reReplace(reReplace(application.blogHostUrl, "^[a-zA-Z]+://", ""), "[:/].*$", ""));
	return not find(".", host) or reFind("^(localhost|127\.|10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|0\.)", host) or reFind("\.(local|test|localhost|internal)$", host);
}

public struct function snapshot(required numeric postId) output="false" hint="Before a change: whether the post is live now, and its address." {
	var state = { live: false, url: "" };
	try {
		state = liveState(arguments.postId);
	} catch (any cfcatch) {
	}
	return state;
}

public void function changed(required numeric postId, struct before = { live: false, url: '' }, boolean gone = false hint="True when the post was deleted: only the old address is sent.") output="false" hint="After a change: sends the address (and the old one, if it changed) when the post is live now or was live before. Never throws." {
	var after = { live: false, url: "" };
	var urls = [];
	try {
		if (not isOn()) { return; }
		if (not arguments.gone) { after = liveState(arguments.postId); }
		if (after.live and len(after.url)) { arrayAppend(urls, after.url); }
		// The old address when it was live and isn't the same one: it now redirects, or says not found.
		if ((arguments.before.live ?: false) and len(arguments.before.url ?: "") and not arrayFind(urls, arguments.before.url)) {
			arrayAppend(urls, arguments.before.url);
		}
		if (arrayLen(urls)) { send(urls); }
	} catch (any cfcatch) {
		cflog(file = "galaxieIndexNow", type = "warning", text = (request.galaxieLogSite ?: "") & "Post #arguments.postId#: not sent: #cfcatch.message#");
	}
}

private struct function liveState(required numeric postId) output="false" {
	var q = queryExecute("
		SELECT PostId, IsPage, PostAlias, DatePosted, Released, Remove FROM Post WHERE PostId = :postId AND BlogRef = :blogId",
		{ postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } },
		{ datasource = application.dsn });
	var live = false;
	if (not q.recordCount or not len(q.PostAlias)) { return { live: false, url: "" }; }
	live = isBoolean(q.Released) and q.Released and not (isBoolean(q.Remove) and q.Remove)
		and (not isDate(q.DatePosted) or q.DatePosted lte application.blog.blogNow())
		and not application.blog.postIsHidden(arguments.postId);
	return { live: live, url: application.blog.makeLink(isPage = q.IsPage, postAlias = q.PostAlias, datePosted = q.DatePosted) };
}

public void function send(required array urls, string endpoint = "https://api.indexnow.org/indexnow" hint="Another address only for testing.") output="false" hint="Sends addresses in the background. Skips a test site, and an address sent in the last 10 minutes." {
	var fresh = [];
	var address = "";
	var host = "";
	if (not isProduction() and arguments.endpoint eq "https://api.indexnow.org/indexnow") {
		cflog(file = "galaxieIndexNow", type = "information", text = (request.galaxieLogSite ?: "") & "not sent (not a production site, see Blog Settings): #arrayToList(arguments.urls, ' ')#");
		return;
	}
	if (isTestSite() and arguments.endpoint eq "https://api.indexnow.org/indexnow") {
		cflog(file = "galaxieIndexNow", type = "information", text = (request.galaxieLogSite ?: "") & "not sent (test site, the search engines can't reach it): #arrayToList(arguments.urls, ' ')#");
		return;
	}
	lock name="galaxieIndexNowRecent_#application.applicationName#" type="exclusive" timeout="5" {
		if (not structKeyExists(application, "galaxieIndexNowRecent")) { application.galaxieIndexNowRecent = {}; }
		for (address in arguments.urls) {
			if (not structKeyExists(application.galaxieIndexNowRecent, address) or dateDiff("n", application.galaxieIndexNowRecent[address], now()) gte 10) {
				arrayAppend(fresh, address);
				application.galaxieIndexNowRecent[address] = now();
			}
		}
		// Keep the list short.
		if (structCount(application.galaxieIndexNowRecent) gt 200) { application.galaxieIndexNowRecent = {}; }
	}
	if (not arrayLen(fresh)) { return; }
	host = lCase(reReplace(reReplace(application.blogHostUrl, "^[a-zA-Z]+://", ""), "[:/].*$", ""));
	cfthread(action = "run", name = "galaxieIndexNow_#createUUID()#", urls = fresh, endpoint = arguments.endpoint, host = host, key = getKey(), keyLocation = keyFileUrl()) {
		thread.result = {};
		try {
			cfhttp(url = attributes.endpoint, method = "post", timeout = "15", result = "thread.result", charset = "utf-8") {
				cfhttpparam(type = "header", name = "Content-Type", value = "application/json; charset=utf-8");
				cfhttpparam(type = "body", value = serializeJSON({ 'host': attributes.host, 'key': attributes.key, 'keyLocation': attributes.keyLocation, 'urlList': attributes.urls }));
			}
			/* 200 sent, 202 sent (the key is still being checked), 400 bad request, 403 the key file wasn't found, 422 an address
			isn't on this site, 429 too many. */
			cflog(file = "galaxieIndexNow", type = "information", text = (request.galaxieLogSite ?: "") & "#left(thread.result.statusCode ?: 'no answer', 3)# #arrayToList(attributes.urls, ' ')#");
		} catch (any cfcatch) {
			cflog(file = "galaxieIndexNow", type = "warning", text = (request.galaxieLogSite ?: "") & "failed (#cfcatch.message#): #arrayToList(attributes.urls, ' ')#");
		}
	}
}

}
