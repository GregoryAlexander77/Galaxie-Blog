<cfsetting enablecfoutputonly="true" showdebugoutput="false" requesttimeout="900">
<!---
	The one address a document is ever sent from (2026-12-17): documents/get.cfm?id=12. Who may open it is worked out every time
	(models/services/Documents.cfc prepareDownload), and the download is written in the log before anything is sent.

	Not signed in: to the Documents page, which asks them to sign in and then brings them back here. The answer is the same for a
	document that doesn't exist, so an address never tells a visitor what there is.
	v=<version id> is an older version, for people with Manage Documents. Always an attachment: nothing uploaded ever shows as a page of this site.
--->
<cfscript>
	param name="url.id" default="";
	param name="url.v" default="";
	if (cgi.request_method neq "GET") {
		// A link checker's HEAD isn't a download.
		cfheader(statuscode="405");
		cfheader(name="Allow", value="GET");
		cfcontent(type="text/plain; charset=utf-8", reset="true");
		abort;
	}
	param name="url.lang" default="";
	// A download link has no language of its own: ?lang=fr, or the page of this blog the link was on. The messages below, and the
	// Documents page a visitor is sent to, speak it.
	docLangAsked = reReplace(trim(url.lang), "[^A-Za-z0-9-]", "", "all");
	if (len(docLangAsked)) {
		application.blog.useLanguageOf("?lang=" & left(docLangAsked, 20));
	} else if (len(cgi.http_referer) and left(cgi.http_referer, len(application.blogHostUrl)) eq application.blogHostUrl) {
		application.blog.useLanguageOf(cgi.http_referer);
	}
	docLang = application.blog.getPageLanguageCode();
	docFile = application.blog.getDocuments().prepareDownload(trim(url.id), trim(url.v));
	docId = reFind("^[0-9]{1,9}$", trim(url.id)) ? trim(url.id) : "";
	if (docFile.status eq 401) {
		location(url=application.baseUrl & "/documents/index.cfm" & (len(docId) ? "?get=" & docId : "") & (len(docLang) ? (len(docId) ? "&" : "?") & "lang=" & encodeForUrl(docLang) : ""), addToken=false);
	}
	if (docFile.status eq 404 and len(docId)) {
		// Signed in, but their work account's groups were confirmed too long ago to count: ask the service again, once, and come back.
		docAgain = application.members.signInAgain(returnUrl = application.blogHostUrl & "/documents/get.cfm?id=" & docId & (len(docLang) ? "&lang=" & encodeForUrl(docLang) : ""), auto = true);
		if (docAgain.needed) {
			location(url=docAgain.url, addToken=false);
		}
	}
</cfscript>
<cfif docFile.status neq 200>
	<cfscript>
		cfheader(statuscode=docFile.status);
		cfheader(name="Cache-Control", value="no-store");
		cfcontent(type="text/html; charset=utf-8", reset="true");
	</cfscript>
	<cfoutput><!doctype html><html lang="#encodeForHtmlAttribute(application.blog.getPageLanguage())#" dir="#encodeForHtmlAttribute(application.blog.getPageDirection())#"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="robots" content="noindex"><title>#encodeForHtml(application.blog.t("documents.error.pageTitle"))#</title></head><body style="font-family:Arial,sans-serif;max-width:560px;margin:60px auto;padding:0 16px;line-height:1.5"><h1 style="font-size:22px">#encodeForHtml(application.blog.t("documents.error.cantOpen"))#</h1><p>#encodeForHtml(docFile.message)#</p><p><a href="#encodeForHtmlAttribute(application.baseUrl)#/documents/index.cfm#len(docLang) ? "?lang=" & encodeForUrl(docLang) : ""#">#encodeForHtml(application.blog.t("documents.error.seeYours"))#</a></p></body></html></cfoutput>
	<cfabort>
</cfif>
<cfscript>
	// The name twice: plain letters for old browsers, and the real one (RFC 6266).
	docPlainName = reReplace(docFile.name, "[^A-Za-z0-9 ._()+-]", "-", "all");
	cfheader(name="Cache-Control", value="private, no-store");
	cfheader(name="X-Content-Type-Options", value="nosniff");
	cfheader(name="X-Robots-Tag", value="noindex");
	cfheader(name="Content-Disposition", value="attachment; filename=""" & docPlainName & """; filename*=UTF-8''" & replace(encodeForUrl(docFile.name), "+", "%20", "all"));
	cfcontent(type="application/octet-stream", file=docFile.path, deletefile="false", reset="true");
</cfscript>
