<!--- The Wording editor's Preview of an email (Languages window, 5.35): ?key=email.signInTitle&lang=fr. The email readers get, with
sample values, in that language, and the phrase highlighted (assets/js/galaxieShowText.js). In the admin folder, so only someone
signed in reaches it, and only who may change the wording. models/EmailPreview.cfc makes it: nothing is sent or saved here. --->
<cfsilent>
<cfscript>
	cfsetting(showdebugoutput="false");
	param name="url.key" default="";
	param name="url.lang" default="";
	previewKey = reFind("^email\.[A-Za-z0-9]{1,60}$", trim(url.key)) ? trim(url.key) : "";
	previewLanguage = "";
	previewLanguageName = "";
	previewEmail = {};
	previewMessage = "";
	previewAllowed = application.Udf.isLoggedIn() and application.blog.users.windowOpens("160");
	if (previewAllowed) {
		// One of the blog's own languages, else its main one.
		for (previewOne in application.blog.getTranslations().getLanguages()) {
			if (not len(previewLanguage) and application.blog.getWording().storeCode(previewOne.code) eq application.blog.getWording().storeCode(left(trim(url.lang), 20))) {
				previewLanguage = previewOne.code;
				previewLanguageName = previewOne.name;
			}
		}
		if (not len(previewLanguage)) {
			previewLanguage = application.blog.getMainLanguage();
			previewLanguageName = application.blog.getLanguage().t("_language", {}, previewLanguage);
		}
		if (len(previewKey) and application.blog.getLanguage().has(previewKey, "en")) {
			request.galaxieShowText = previewKey;
			request.galaxieLanguage = previewLanguage;
			try {
				previewEmail = createObject("component", application.modelsComponentPath & ".EmailPreview").getPreview(previewKey, previewLanguage);
			} catch (any cfcatch) {
				previewEmail = {};
				previewMessage = "The preview could not be made.";
				cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Email preview of #previewKey#: #cfcatch.message#");
			}
		}
		if (structIsEmpty(previewEmail) and not len(previewMessage)) {
			previewMessage = "No email has this phrase.";
		}
	} else {
		previewMessage = "You don't have access to the Languages window.";
	}
	cfheader(name="Cache-Control", value="private, no-store");
	cfheader(name="X-Robots-Tag", value="noindex");
	if (not previewAllowed) {
		cfheader(statuscode="403");
	}
	if (not structIsEmpty(previewEmail)) {
		// The bar goes at the top of the email's own page, the script at its end.
		savecontent variable="previewBar" {
			writeOutput('<div id="emailPreviewBar" lang="en" dir="ltr" style="background: ##1b1b1b; color: ##fff; font: 15px/1.5 system-ui, sans-serif; padding: 14px 20px; text-align: left;">'
				& '<div style="font-size: 13px; opacity: .8;">Preview in ' & encodeForHtml(previewLanguageName) & ', with sample names and amounts. Nothing is sent.</div>'
				& '<div style="font-size: 17px;">Subject: <b lang="' & encodeForHtmlAttribute(previewLanguage) & '" dir="' & encodeForHtmlAttribute(application.blog.getLanguage().getDirection(previewLanguage)) & '">' & encodeForHtml(previewEmail.subject) & '</b></div></div>');
		}
		// The links have nowhere to go: the order, booking or sign-up is made up.
		previewScript = '<script>document.addEventListener("click", function (e) { if (e.target.closest && e.target.closest("a")) { e.preventDefault(); } }, true);</script>' & application.blog.getShowTextScript();
		previewHtml = trim(previewEmail.html);
		previewAt = reFindNoCase("<body[^>]*>", previewHtml, 1, true);
		if (previewAt.pos[1]) {
			previewHtml = insert(previewBar, previewHtml, previewAt.pos[1] + previewAt.len[1] - 1);
		} else {
			previewHtml = previewBar & previewHtml;
		}
		previewHtml = findNoCase("</body>", previewHtml) ? replaceNoCase(previewHtml, "</body>", previewScript & "</body>") : previewHtml & previewScript;
	}
</cfscript>
</cfsilent><cfcontent type="text/html; charset=utf-8" reset="true"><cfif structIsEmpty(previewEmail)><cfoutput><!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Email preview</title></head>
<body style="font: 16px/1.5 system-ui, sans-serif; padding: 24px;"><p>#encodeForHtml(previewMessage)#</p></body></html></cfoutput><cfelse><cfoutput>#previewHtml#</cfoutput></cfif>
