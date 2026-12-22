/*
	HomeSeo: what search engines see on the home page (2026-12-10, owner: "lets fix the search issues", from the galaxieblog.org SEO audit).
	The audit found the home page's title was only the blog's name, it had no H1, and its words never said what the site is. These
	settings (title, description, structured data in Blog Options, Search and Analytics; heading and paragraph in Configure Homepage) give the home page its own title and description, a heading (H1) with a
	short introduction above the homepage sections, and optional structured data of the owner's own (eg. a SoftwareApplication block).
	Every value is optional: left empty, the home page is as before (the blog's title and description, no heading).
	Kept in BlogEventSetting (application.events getSetting/setSetting, post 0), like the privacy page and IndexNow, so no schema change.
	Used through blog.cfc getHomeSeo().
*/
component displayName="HomeSeo" output="false" hint="The home page's own title, description, heading, introduction and structured data (2026-12-10)." {

	// The introduction is HTML from a small TinyMCE editor since 2026-12-11 (owner), so it takes more room: up to four settings
	// (homeSeoIntro, then homeSeoIntro2 to 4). An introduction saved before then is plain text, and still shows as it did.
	variables.limits = { title: 70, description: 300, heading: 120, intro: 2000, jsonLd: 4000 };
	variables.chunk = 500;
	variables.chunkCount = 8;
	variables.introChunkCount = 4;
	// What the introduction may hold: paragraphs, line breaks, bold, italic, underline and links. Everything else is taken out.
	variables.introTags = "p,br,strong,b,em,i,u,a";

	public struct function getLimits() output="false" hint="The longest value each setting takes." {
		return duplicate(variables.limits);
	}

	public boolean function isHomePreview() output="false" hint="Configure Homepage's Preview (2026-12-11, owner): a signed-in admin's POST to the home page with homePreview=1 and the window's csrf token shows its unsaved values. Nothing is saved." {
		try {
			return cgi.request_method eq "POST" and isDefined("form.homePreview") and form.homePreview eq 1
				and isDefined("form.csrfToken") and isSimpleValue(form.csrfToken) and len(form.csrfToken)
				and application.Udf.isLoggedIn() and CSRFVerifyToken(trim(form.csrfToken), "admin");
		} catch (any cfcatch) {
			return false;
		}
	}

	public struct function previewValue(required string name, string fallback="") output="false" hint="A Preview form value, as a string, or the fallback when the form doesn't have it. The argument isn't called default: Adobe ColdFusion leaves a typed argument named default out of the arguments scope, so a Preview POST missing a field threw (2026-12-12 scratch tests)." {
		if (isDefined("form." & arguments.name) and isSimpleValue(form[arguments.name])) {
			return { value: form[arguments.name] };
		}
		return { value: arguments.fallback };
	}

	public struct function get() output="false" hint="{ title, description, heading, intro, jsonLd }, each an empty string when not set. Read once and kept until a save. In a Configure Homepage preview, the heading and introduction are the window's unsaved ones." {
		var s = stored();
		if (isHomePreview()) {
			s = duplicate(s);
			s.heading = left(previewValue("homePreviewHeading").value, variables.limits.heading);
			s.intro = left(previewValue("homePreviewIntro").value, variables.limits.intro);
		}
		return s;
	}

	private struct function stored() output="false" hint="The saved settings, read once and kept until a save." {
		var s = {};
		var i = 0;
		if (structKeyExists(application, "galaxieHomeSeo") and isStruct(application.galaxieHomeSeo)) {
			return application.galaxieHomeSeo;
		}
		s = { title: "", description: "", heading: "", intro: "", jsonLd: "" };
		try {
			s.title = application.events.getSetting(0, "homeSeoTitle", "");
			s.description = application.events.getSetting(0, "homeSeoDescription", "");
			s.heading = application.events.getSetting(0, "homeSeoHeading", "");
			s.intro = application.events.getSetting(0, "homeSeoIntro", "");
			for (i = 2; i lte variables.introChunkCount; i++) {
				s.intro &= application.events.getSetting(0, "homeSeoIntro" & i, "");
			}
			for (i = 1; i lte variables.chunkCount; i++) {
				s.jsonLd &= application.events.getSetting(0, "homeSeoJsonLd" & i, "");
			}
		} catch (any cfcatch) {
			// No settings table yet, or the events component isn't there: nothing set.
		}
		application.galaxieHomeSeo = s;
		return s;
	}

	public struct function save(string title="(unchanged)", string description="(unchanged)", string heading="(unchanged)", string intro="(unchanged)", string jsonLd="(unchanged)") output="false" hint="Saves the five; one left out (""(unchanged)"") keeps its value, as Blog Options has the search title, description and structured data and Configure Homepage the heading and introductory paragraph (2026-12-11). { success, errorMessage }. Text is kept as typed (the page encodes it); structured data must be valid JSON." {
		var result = { success: false, errorMessage: "" };
		var current = get();
		var key = "";
		var values = {};
		var i = 0;
		for (key in ["title", "description", "heading", "intro", "jsonLd"]) {
			if (arguments[key] eq "(unchanged)") {
				arguments[key] = current[key];
			}
		}
		values = {
			title: trimLine(arguments.title),
			description: trimLine(arguments.description),
			heading: trimLine(arguments.heading),
			intro: introForSaving(arguments.intro),
			jsonLd: trim(arguments.jsonLd)
		};
		for (key in variables.limits) {
			if (len(values[key]) gt variables.limits[key]) {
				result.errorMessage = labelOf(key) & " can be at most " & variables.limits[key] & " characters (it has " & len(values[key]) & ").";
				return result;
			}
		}
		if (len(values.jsonLd)) {
			// A <script type="application/ld+json"> block pasted whole is fine: only what's inside it is kept.
			values.jsonLd = trim(reReplaceNoCase(values.jsonLd, "^<script[^>]*>|</script>\s*$", "", "all"));
			if (not isJSON(values.jsonLd) or not reFind("^[\[{]", values.jsonLd)) {
				result.errorMessage = "The structured data isn't valid JSON. Paste one JSON-LD object (it starts with { and ends with }), or leave the box empty.";
				return result;
			}
		}
		application.events.setSetting(0, "homeSeoTitle", values.title);
		application.events.setSetting(0, "homeSeoDescription", values.description);
		application.events.setSetting(0, "homeSeoHeading", values.heading);
		application.events.setSetting(0, "homeSeoIntro", mid(values.intro, 1, variables.chunk));
		for (i = 2; i lte variables.introChunkCount; i++) {
			application.events.setSetting(0, "homeSeoIntro" & i, mid(values.intro, (i - 1) * variables.chunk + 1, variables.chunk));
		}
		for (i = 1; i lte variables.chunkCount; i++) {
			application.events.setSetting(0, "homeSeoJsonLd" & i, mid(values.jsonLd, (i - 1) * variables.chunk + 1, variables.chunk));
		}
		structDelete(application, "galaxieHomeSeo");
		result.success = true;
		return result;
	}

	public string function siteJsonLd(required string homeUrl, required string name, string description="", string logoUrl="", array sameAs=[]) output="false" hint="The home page's WebSite, Organization and Blog structured data, as one JSON-LD @graph. Every blog gets it. sameAs (2026-12-13): the blog's profiles on other sites (Integrations > Your profiles), on the Organization." {
		var home = arguments.homeUrl;
		var org = home & "##organization";
		var parts = [];
		var sameAsJson = [];
		var profileUrl = "";
		for (profileUrl in arguments.sameAs) {
			if (isSimpleValue(profileUrl) and len(profileUrl) and not arrayFind(sameAsJson, jsonString(profileUrl))) {
				arrayAppend(sameAsJson, jsonString(profileUrl));
			}
		}
		arrayAppend(parts, '{"@type":"WebSite","@id":' & jsonString(home & "##website") & ',"url":' & jsonString(home) & ',"name":' & jsonString(arguments.name)
			& (len(arguments.description) ? ',"description":' & jsonString(arguments.description) : '')
			& ',"inLanguage":' & jsonString(application.blog.getPageLanguage()) & ',"publisher":{"@id":' & jsonString(org) & '}}');
		arrayAppend(parts, '{"@type":"Organization","@id":' & jsonString(org) & ',"name":' & jsonString(arguments.name) & ',"url":' & jsonString(home)
			& (len(arguments.logoUrl) ? ',"logo":' & jsonString(arguments.logoUrl) : '')
			& (arrayLen(sameAsJson) ? ',"sameAs":[' & arrayToList(sameAsJson, ",") & ']' : '') & '}');
		arrayAppend(parts, '{"@type":"Blog","@id":' & jsonString(home & "##blog") & ',"url":' & jsonString(home) & ',"name":' & jsonString(arguments.name)
			& (len(arguments.description) ? ',"description":' & jsonString(arguments.description) : '')
			& ',"publisher":{"@id":' & jsonString(org) & '},"isPartOf":{"@id":' & jsonString(home & "##website") & '}}');
		return '{"@context":"https://schema.org","@graph":[' & arrayToList(parts, ",") & ']}';
	}

	public string function htmlText(required string value) output="false" hint="Text for HTML: only & < > and quotes are encoded, so a title reads 'My Blog: Free Software' in the page source (encodeForHtml also encodes : ? / and such, which search engines show decoded but makes the source hard to read)." {
		return replaceList(arguments.value, "&,<,>,"",'", "&amp;,&lt;,&gt;,&quot;,&##39;");
	}

	public boolean function isHtmlIntro(required string intro) output="false" hint="True when the introduction was made in the editor (it has tags); false for a plain-text one saved before 2026-12-11." {
		return reFind("<\s*/?\s*[A-Za-z]", arguments.intro) gt 0;
	}

	public string function introHtml(required string intro) output="false" hint="The introduction as safe HTML for the page and the editor. HTML is cleaned again here; plain text is encoded, a blank line starting a new paragraph and a line break a new line." {
		var paragraphs = [];
		var part = "";
		var lines = [];
		var line = "";
		if (isHtmlIntro(arguments.intro)) {
			return cleanIntroHtml(arguments.intro);
		}
		for (part in listToArray(reReplace(arguments.intro, "\r\n?", chr(10), "all"), chr(10) & chr(10), false, true)) {
			if (len(trim(part))) {
				lines = [];
				for (line in listToArray(trim(part), chr(10))) {
					arrayAppend(lines, htmlText(trim(line)));
				}
				arrayAppend(paragraphs, "<p>" & arrayToList(lines, "<br/>") & "</p>");
			}
		}
		return arrayToList(paragraphs, "");
	}

	public string function cleanIntroHtml(required string html) output="false" hint="Keeps only p, br, strong, b, em, i, u and links whose address starts with http://, https://, mailto:, ## or a single /. Every attribute but a link's href is dropped, and anything else (scripts, styles, frames, other tags) is taken out. The same on Adobe ColdFusion and Lucee." {
		var s = arguments.html;
		var out = "";
		var pos = 1;
		var found = {};
		var tag = "";
		var name = "";
		var href = "";
		var drop = "";
		// Whole elements whose content is never wanted, and comments. One at a time: Lucee's regex doesn't take the back reference.
		// invalidTag is what Lucee's script protection makes of an opening <script> tag (the closing one stays </script>).
		for (drop in "script,style,iframe,object,embed,template,svg,math,textarea,select,noscript,invalidTag") {
			s = reReplaceNoCase(s, "<" & drop & "(\s[^>]*)?>[\s\S]*?</(" & (drop eq "invalidTag" ? "invalidTag|script" : drop) & ")\s*>", "", "all");
		}
		s = reReplace(s, "<!--[\s\S]*?-->", "", "all");
		while (pos lte len(s)) {
			found = reFind("<[^<>]*>", s, pos, true);
			if (found.pos[1] eq 0) {
				out &= textPart(mid(s, pos, len(s) - pos + 1));
				break;
			}
			if (found.pos[1] gt pos) {
				out &= textPart(mid(s, pos, found.pos[1] - pos));
			}
			tag = mid(s, found.pos[1], found.len[1]);
			pos = found.pos[1] + found.len[1];
			name = lCase(reReplace(tag, "^<\s*/?\s*([A-Za-z0-9]*)[\s\S]*$", "\1"));
			if (not len(name) or not listFind(variables.introTags, name)) {
				continue;
			}
			if (name eq "br") {
				out &= "<br/>";
			} else if (reFind("^<\s*/", tag)) {
				out &= "</" & name & ">";
			} else if (name eq "a") {
				href = linkAddress(tag);
				out &= len(href) ? '<a href="' & htmlText(href) & '">' : "<a>";
			} else {
				out &= "<" & name & ">";
			}
		}
		// An editor that was emptied leaves an empty paragraph.
		if (not len(trim(reReplace(out, "<[^>]*>|&nbsp;", "", "all")))) {
			return "";
		}
		return trim(out);
	}

	public string function introSummary(required string intro, numeric maxLength=160) output="false" hint="The Site Introduction as plain text, cut at a word to about maxLength characters: the home page's search description when none is set in Blog Options (2026-12-11, owner)." {
		// A paragraph or line break is a space; bold, italic and links just go.
		var text = reReplace(reReplace(introHtml(arguments.intro), "<(/p|br/?)>", " ", "all"), "<[^>]*>", "", "all");
		text = replaceList(text, "&amp;,&lt;,&gt;,&quot;,&##39;,&nbsp;", "&,<,>,"",',  ");
		text = trim(reReplace(text, "\s+", " ", "all"));
		if (len(text) gt arguments.maxLength) {
			text = left(text, arguments.maxLength);
			if (find(" ", text)) {
				text = reReplace(text, "\s+\S*$", "");
			}
			text = reReplace(text, "[\s,;:.\-]+$", "") & "...";
		}
		return text;
	}

	private string function introForSaving(required string intro) output="false" {
		var value = trim(arguments.intro);
		return isHtmlIntro(value) ? cleanIntroHtml(value) : value;
	}

	private string function textPart(required string text) output="false" {
		// Text between tags: a stray < or > that isn't part of a tag shows as itself.
		return replace(replace(arguments.text, "<", "&lt;", "all"), ">", "&gt;", "all");
	}

	private string function linkAddress(required string tag) output="false" {
		var found = reFindNoCase("\shref\s*=\s*(""([^""]*)""|'([^']*)'|([^\s""'>]+))", arguments.tag, 1, true);
		var address = "";
		var i = 0;
		if (found.pos[1] eq 0) {
			return "";
		}
		for (i = 3; i lte 5; i++) {
			if (arrayLen(found.pos) gte i and found.pos[i] gt 0) {
				address = mid(arguments.tag, found.pos[i], found.len[i]);
				break;
			}
		}
		address = trim(replaceList(address, "&amp;,&quot;,&##39;,&lt;,&gt;", "&,"",',<,>"));
		if (reFind("[\x00-\x20<>""']", address)) {
			return "";
		}
		if (reFindNoCase("^(https?://|mailto:|##)", address) or (left(address, 1) eq "/" and left(address, 2) neq "//")) {
			return address;
		}
		return "";
	}

	public string function safeScriptJson(required string json) output="false" hint="JSON to put inside a script tag: a </script> in a string can't end the tag early." {
		return replace(arguments.json, "</", "<\/", "all");
	}

	public string function jsonString(required string value) output="false" hint="A JSON string literal. Written by hand: serializeJSON turns a string that looks like a number into a number on Adobe ColdFusion." {
		var s = arguments.value;
		s = replace(s, chr(92), chr(92) & chr(92), "all");
		s = replace(s, '"', chr(92) & '"', "all");
		s = replace(s, chr(13), "\r", "all");
		s = replace(s, chr(10), "\n", "all");
		s = replace(s, chr(9), "\t", "all");
		s = replace(s, "<", "<", "all");
		s = replace(s, ">", ">", "all");
		return '"' & s & '"';
	}

	private string function trimLine(required string value) output="false" {
		return trim(reReplace(arguments.value, "[\r\n\t]+", " ", "all"));
	}

	private string function labelOf(required string key) output="false" {
		switch (arguments.key) {
			case "title": return "The search title";
			case "description": return "The search description";
			case "heading": return "The heading";
			case "intro": return "The introduction";
			default: return "The structured data";
		}
	}
}
