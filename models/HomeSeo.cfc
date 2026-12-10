/*
	HomeSeo: what search engines see on the home page (2026-12-10, owner: "lets fix the search issues", from the galaxieblog.org SEO audit).
	The audit found the home page's title was only the blog's name, it had no H1, and its words never said what the site is. These
	settings, in Configure Homepage under "Search engines", give the home page its own title and description, a heading (H1) with a
	short introduction above the homepage sections, and optional structured data of the owner's own (eg. a SoftwareApplication block).
	Every value is optional: left empty, the home page is as before (the blog's title and description, no heading).
	Kept in BlogEventSetting (application.events getSetting/setSetting, post 0), like the privacy page and IndexNow, so no schema change.
	Used through blog.cfc getHomeSeo().
*/
component displayName="HomeSeo" output="false" hint="The home page's own title, description, heading, introduction and structured data (2026-12-10)." {

	variables.limits = { title: 70, description: 300, heading: 120, intro: 500, jsonLd: 4000 };
	variables.chunk = 500;
	variables.chunkCount = 8;

	public struct function getLimits() output="false" hint="The longest value each setting takes." {
		return duplicate(variables.limits);
	}

	public struct function get() output="false" hint="{ title, description, heading, intro, jsonLd }, each an empty string when not set. Read once and kept until a save." {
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
			for (i = 1; i lte variables.chunkCount; i++) {
				s.jsonLd &= application.events.getSetting(0, "homeSeoJsonLd" & i, "");
			}
		} catch (any cfcatch) {
			// No settings table yet, or the events component isn't there: nothing set.
		}
		application.galaxieHomeSeo = s;
		return s;
	}

	public struct function save(string title="", string description="", string heading="", string intro="", string jsonLd="") output="false" hint="Saves all five. { success, errorMessage }. Text is kept as typed (the page encodes it); structured data must be valid JSON." {
		var result = { success: false, errorMessage: "" };
		var values = {
			title: trimLine(arguments.title),
			description: trimLine(arguments.description),
			heading: trimLine(arguments.heading),
			intro: trim(arguments.intro),
			jsonLd: trim(arguments.jsonLd)
		};
		var key = "";
		var i = 0;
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
		application.events.setSetting(0, "homeSeoIntro", values.intro);
		for (i = 1; i lte variables.chunkCount; i++) {
			application.events.setSetting(0, "homeSeoJsonLd" & i, mid(values.jsonLd, (i - 1) * variables.chunk + 1, variables.chunk));
		}
		structDelete(application, "galaxieHomeSeo");
		result.success = true;
		return result;
	}

	public string function siteJsonLd(required string homeUrl, required string name, string description="", string logoUrl="") output="false" hint="The home page's WebSite, Organization and Blog structured data, as one JSON-LD @graph. Every blog gets it." {
		var home = arguments.homeUrl;
		var org = home & "##organization";
		var parts = [];
		arrayAppend(parts, '{"@type":"WebSite","@id":' & jsonString(home & "##website") & ',"url":' & jsonString(home) & ',"name":' & jsonString(arguments.name)
			& (len(arguments.description) ? ',"description":' & jsonString(arguments.description) : '')
			& ',"inLanguage":"en-US","publisher":{"@id":' & jsonString(org) & '}}');
		arrayAppend(parts, '{"@type":"Organization","@id":' & jsonString(org) & ',"name":' & jsonString(arguments.name) & ',"url":' & jsonString(home)
			& (len(arguments.logoUrl) ? ',"logo":' & jsonString(arguments.logoUrl) : '') & '}');
		arrayAppend(parts, '{"@type":"Blog","@id":' & jsonString(home & "##blog") & ',"url":' & jsonString(home) & ',"name":' & jsonString(arguments.name)
			& (len(arguments.description) ? ',"description":' & jsonString(arguments.description) : '')
			& ',"publisher":{"@id":' & jsonString(org) & '},"isPartOf":{"@id":' & jsonString(home & "##website") & '}}');
		return '{"@context":"https://schema.org","@graph":[' & arrayToList(parts, ",") & ']}';
	}

	public string function htmlText(required string value) output="false" hint="Text for HTML: only & < > and quotes are encoded, so a title reads 'My Blog: Free Software' in the page source (encodeForHtml also encodes : ? / and such, which search engines show decoded but makes the source hard to read)." {
		return replaceList(arguments.value, "&,<,>,"",'", "&amp;,&lt;,&gt;,&quot;,&##39;");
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
