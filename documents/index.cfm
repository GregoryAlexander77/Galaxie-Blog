<cfsetting enablecfoutputonly="true" showdebugoutput="false">
<!---
	The Documents page (2026-12-17): what this visitor may open, with a search box. The list comes from assets/js/documents.js and
	api/Documents.cfc readerList, the same as the Documents block in a post or a page, which is the way to have it in the site's own
	theme. ?get=12 is where documents/get.cfm sends someone who isn't signed in: they sign in here and the download starts.

	Signing in is the same as everywhere on the site: the services' own pages (signin/), or a link by email (api/Members.cfc), which
	comes back here with ?memberSignIn=<token>.
--->
<cfscript>
	param name="url.get" default="";
	docGet = reFind("^[0-9]{1,9}$", trim(url.get)) ? trim(url.get) : "";
	// This page has no language of its own: ?lang=fr (from documents/get.cfm and the sign-in links back here), or the page of this
	// blog the visitor came from.
	param name="url.lang" default="";
	docLangAsked = reReplace(trim(url.lang), "[^A-Za-z0-9-]", "", "all");
	if (len(docLangAsked)) {
		application.blog.useLanguageOf("?lang=" & left(docLangAsked, 20));
	} else if (len(cgi.http_referer) and left(cgi.http_referer, len(application.blogHostUrl)) eq application.blogHostUrl) {
		application.blog.useLanguageOf(cgi.http_referer);
	}
	docLang = application.blog.getPageLanguageCode();
	docService = application.blog.getDocuments();
	docMember = application.members.getCurrentMember();
	docSignedIn = docService.isAdmin() or not structIsEmpty(docMember);
	if (len(docGet) and docSignedIn) {
		location(url=application.baseUrl & "/documents/get.cfm?id=" & docGet & (len(docLang) ? "&lang=" & encodeForUrl(docLang) : ""), addToken=false);
	}
	docBack = application.blogHostUrl & "/documents/index.cfm" & (len(docGet) ? "?get=" & docGet : "");
	if (len(docLang)) {
		docBack &= (len(docGet) ? "&" : "?") & "lang=" & encodeForUrl(docLang);
	}
	docCanSignIn = not docSignedIn and application.members.isEnabled();
	docButtons = docCanSignIn ? createObject("component", application.modelsComponentPath & ".MemberSignIn").init().getButtons() : [];
	docTitle = application.BlogDbObj.getBlogTitle();
	try {
		docJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/documents.js")).lastModified, "yyyymmddHHnnss");
	} catch (any versionError) {
		docJsVersion = application.blog.getVersion();
	}
	cfheader(name="Cache-Control", value="no-store");
	cfheader(name="X-Robots-Tag", value="noindex");
	cfcontent(type="text/html; charset=utf-8", reset="true");
</cfscript>
<cfoutput><!doctype html>
<html lang="#encodeForHtmlAttribute(application.blog.getPageLanguage())#" dir="#encodeForHtmlAttribute(application.blog.getPageDirection())#">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<meta name="robots" content="noindex">
	<title>#encodeForHtml(application.blog.t("documents.pageTitle", {blog: docTitle}))#</title>
	<style>
		:root { color-scheme: light dark; --bg: ##f4f5f7; --card: ##fff; --ink: ##1d2125; --soft: ##5b6470; --line: ##d7dbe0; --accent: ##1d6fa8; }
		@media (prefers-color-scheme: dark) { :root { --bg: ##17191c; --card: ##212429; --ink: ##e8eaed; --soft: ##a3abb5; --line: ##3a3f46; --accent: ##6db6ea; } }
		* { box-sizing: border-box; }
		body { margin: 0; background: var(--bg); color: var(--ink); font: 16px/1.5 "Segoe UI", system-ui, -apple-system, Roboto, Arial, sans-serif; }
		a { color: var(--accent); }
		.wrap { max-width: 900px; margin: 0 auto; padding: 24px 16px 48px; }
		header { display: flex; flex-wrap: wrap; gap: 4px 16px; align-items: baseline; justify-content: space-between; margin-bottom: 16px; }
		h1 { font-size: 26px; margin: 0; }
		.card { background: var(--card); border: 1px solid var(--line); border-radius: 8px; padding: 18px 20px; margin-bottom: 18px; }
		.card h2 { font-size: 18px; margin: 0 0 6px; } .card p { margin: 0 0 12px; }
		.who { color: var(--soft); font-size: 14px; }
		.buttons { display: flex; flex-wrap: wrap; gap: 8px; margin-bottom: 12px; }
		.button, button { display: inline-block; padding: 9px 16px; border-radius: 6px; border: 1px solid var(--accent); background: var(--accent); color: var(--card); font: inherit; text-decoration: none; cursor: pointer; }
		.buttons .button { background: transparent; color: var(--accent); }
		form { display: flex; flex-wrap: wrap; gap: 8px; align-items: end; }
		form label { flex: 1 1 240px; font-size: 14px; color: var(--soft); }
		input[type=email] { width: 100%; padding: 9px 10px; border-radius: 6px; border: 1px solid var(--line); background: var(--bg); color: var(--ink); font: inherit; }
		.hp { position: absolute; left: -9999px; } .note { margin: 10px 0 0 !important; min-height: 1.5em; }
	</style>
</head>
<body>
<div class="wrap">
	<header><h1>#encodeForHtml(application.blog.t("documents.title"))#</h1><a href="#encodeForHtmlAttribute(application.blogHostUrl)#/">#encodeForHtml(docTitle)#</a></header>
	<cfif docSignedIn and not structIsEmpty(docMember) and not docService.isAdmin()><p class="who">#encodeForHtml(application.blog.t("documents.signedInAs", {name: len(docMember.name) ? docMember.name : docMember.email}))#</p></cfif>
	<section class="card" id="docSignIn"<cfif not docCanSignIn> hidden</cfif>>
		<h2>#encodeForHtml(application.blog.t(len(docGet) ? "documents.signInToOpen" : "js.signIn"))#</h2>
		<p>#encodeForHtml(application.blog.t(len(docGet) ? "documents.startsAfterSignIn" : "documents.membersOnly"))#</p>
		<cfif arrayLen(docButtons)>
		<div class="buttons">
			<cfloop array="#docButtons#" index="docButton"><a class="button" href="#encodeForHtmlAttribute(docButton.startUrl & "&returnUrl=" & encodeForUrl(docButton.id eq "windows" ? reReplace(docBack, "^https?://[^/]+", "") : docBack))#">#encodeForHtml(application.blog.t("documents.signInWith", {provider: docButton.label}))#</a></cfloop>
		</div>
		</cfif>
		<form id="docEmail">
			<label>#encodeForHtml(application.blog.t("documents.emailLabel"))#<input type="email" name="email" required autocomplete="email" placeholder="you@example.com"></label>
			<span class="hp" aria-hidden="true"><input type="text" name="website" tabindex="-1" autocomplete="off"></span>
			<button type="submit">#encodeForHtml(application.blog.t("documents.emailMe"))#</button>
		</form>
		<p class="note" id="docNote" role="status"></p>
	</section>
	<cfif len(docGet) and not docSignedIn and not docCanSignIn><section class="card"><p>#encodeForHtml(application.blog.t("documents.error.notShared"))#</p></section></cfif>
	<section class="card"><div class="galaxieDocuments" data-documents="*"></div></section>
</div>
#application.blog.getPageTextScript()#
<script src="#application.baseUrl#/assets/js/documents.js?v=#encodeForUrl(docJsVersion)#"></script>
<script>
(function () {
	var base = "#encodeForJavaScript(application.baseUrl)#", back = "#encodeForJavaScript(docBack)#";
	var unreachable = "#encodeForJavaScript(application.blog.t('documents.unreachable'))#";
	var note = document.getElementById("docNote"), form = document.getElementById("docEmail");
	function post(method, data) {
		var body = new URLSearchParams(data);
		return fetch(base + "/api/Members.cfc?method=" + method, { method: "POST", body: body, credentials: "same-origin" }).then(function (r) { return r.json(); });
	}
	function say(text) { document.getElementById("docSignIn").hidden = false; note.textContent = text; }
	form.addEventListener("submit", function (e) {
		e.preventDefault(); say("#encodeForJavaScript(application.blog.t('person.sending'))#");
		post("memberRequestSignIn", { email: form.email.value, website: form.website.value, returnUrl: back })
			.then(function (r) { say(r.message || (r.success ? "#encodeForJavaScript(application.blog.t('documents.checkEmailLink'))#" : "#encodeForJavaScript(application.blog.t('documents.didntWork'))#")); })
			.catch(function () { say(unreachable); });
	});
	if (location.hash.indexOf("##memberCheckEmail=") === 0) { say("#encodeForJavaScript(application.blog.t('documents.checkEmailSent'))#"); }
	// The emailed link. It is used by a click, not by opening the page: mail programs open links to check them.
	var token = /[?&]memberSignIn=([a-f0-9]{64})/.exec(location.search);
	if (token) {
		form.hidden = true; say("");
		var go = document.createElement("button"); go.type = "button"; go.textContent = "#encodeForJavaScript(application.blog.t('documents.finishSignIn'))#";
		note.parentNode.insertBefore(go, note);
		go.addEventListener("click", function () {
			go.disabled = true;
			post("memberCompleteSignIn", { token: token[1] }).then(function (r) {
				if (r.success) { location.replace(back); return; }
				go.remove(); form.hidden = false; say(r.message || "#encodeForJavaScript(application.blog.t('documents.linkExpired'))#");
			}).catch(function () { go.disabled = false; say(unreachable); });
		});
	}
	galaxieDocuments.init({ baseUrl: base, page: true });
})();
</script>
</body>
</html></cfoutput>
