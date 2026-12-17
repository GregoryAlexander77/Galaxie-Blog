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
	docService = application.blog.getDocuments();
	docMember = application.members.getCurrentMember();
	docSignedIn = docService.isAdmin() or not structIsEmpty(docMember);
	if (len(docGet) and docSignedIn) {
		location(url=application.baseUrl & "/documents/get.cfm?id=" & docGet, addToken=false);
	}
	docBack = application.blogHostUrl & "/documents/index.cfm" & (len(docGet) ? "?get=" & docGet : "");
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
<html lang="en">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<meta name="robots" content="noindex">
	<title>Documents - #encodeForHtml(docTitle)#</title>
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
	<header><h1>Documents</h1><a href="#encodeForHtmlAttribute(application.blogHostUrl)#/">#encodeForHtml(docTitle)#</a></header>
	<cfif docSignedIn and not structIsEmpty(docMember) and not docService.isAdmin()><p class="who">Signed in as #encodeForHtml(len(docMember.name) ? docMember.name : docMember.email)#</p></cfif>
	<section class="card" id="docSignIn"<cfif not docCanSignIn> hidden</cfif>>
		<h2><cfif len(docGet)>Sign in to open this document<cfelse>Sign in</cfif></h2>
		<p><cfif len(docGet)>If it is shared with you, the download starts after you sign in.<cfelse>Some documents are only shown to signed-in members.</cfif></p>
		<cfif arrayLen(docButtons)>
		<div class="buttons">
			<cfloop array="#docButtons#" index="docButton"><a class="button" href="#encodeForHtmlAttribute(docButton.startUrl & "&returnUrl=" & encodeForUrl(docButton.id eq "windows" ? reReplace(docBack, "^https?://[^/]+", "") : docBack))#">Sign in with #encodeForHtml(docButton.label)#</a></cfloop>
		</div>
		</cfif>
		<form id="docEmail">
			<label>Or get a sign-in link by email<input type="email" name="email" required autocomplete="email" placeholder="you@example.com"></label>
			<span class="hp" aria-hidden="true"><input type="text" name="website" tabindex="-1" autocomplete="off"></span>
			<button type="submit">Email me a link</button>
		</form>
		<p class="note" id="docNote" role="status"></p>
	</section>
	<cfif len(docGet) and not docSignedIn and not docCanSignIn><section class="card"><p>This document isn't here, or it isn't shared with you.</p></section></cfif>
	<section class="card"><div class="galaxieDocuments" data-documents="*"></div></section>
</div>
<script src="#application.baseUrl#/assets/js/documents.js?v=#encodeForUrl(docJsVersion)#"></script>
<script>
(function () {
	var base = "#encodeForJavaScript(application.baseUrl)#", back = "#encodeForJavaScript(docBack)#";
	var note = document.getElementById("docNote"), form = document.getElementById("docEmail");
	function post(method, data) {
		var body = new URLSearchParams(data);
		return fetch(base + "/api/Members.cfc?method=" + method, { method: "POST", body: body, credentials: "same-origin" }).then(function (r) { return r.json(); });
	}
	function say(text) { document.getElementById("docSignIn").hidden = false; note.textContent = text; }
	form.addEventListener("submit", function (e) {
		e.preventDefault(); say("Sending...");
		post("memberRequestSignIn", { email: form.email.value, website: form.website.value, returnUrl: back })
			.then(function (r) { say(r.message || (r.success ? "Check your email for the link." : "That didn't work. Please try again.")); })
			.catch(function () { say("The server could not be reached. Please try again."); });
	});
	if (location.hash.indexOf("##memberCheckEmail=") === 0) { say("Check your email: we sent you a link to finish signing in."); }
	// The emailed link. It is used by a click, not by opening the page: mail programs open links to check them.
	var token = /[?&]memberSignIn=([a-f0-9]{64})/.exec(location.search);
	if (token) {
		form.hidden = true; say("");
		var go = document.createElement("button"); go.type = "button"; go.textContent = "Finish signing in";
		note.parentNode.insertBefore(go, note);
		go.addEventListener("click", function () {
			go.disabled = true;
			post("memberCompleteSignIn", { token: token[1] }).then(function (r) {
				if (r.success) { location.replace(back); return; }
				go.remove(); form.hidden = false; say(r.message || "That link doesn't work any more. Ask for a new one.");
			}).catch(function () { go.disabled = false; say("The server could not be reached. Please try again."); });
		});
	}
	galaxieDocuments.init({ baseUrl: base, page: true });
})();
</script>
</body>
</html></cfoutput>
