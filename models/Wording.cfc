component displayName="Wording" output="false" hint="The blog owner's own wording for Galaxie's reader text and emails (5.35, the Languages window's Wording). Kept in the BlogText table, so an update, which replaces the lang/ files, never changes it. Used through blog.cfc getWording(); models/services/Language.cfc lays it over the files." {

	/*
		BlogText: one row per phrase (or plural form) an owner changed.
			LanguageCode   en, fr, pt-BR: the lang/ folder the phrase belongs to
			TextKey        comments.heading: the key in lang/<code>/*.json
			TextForm       text for a plain phrase, or the plural form (zero, one, two, few, many, other)
			TextValue      the owner's wording, plain text with the phrase's {names} kept

		What the owner types is text, not HTML: < and > are refused, so a stray tag can't break a page or an email. The few phrases
		Galaxie writes with markup of its own (the comment form's messages end with <br/>) keep it: the editor shows them without
		it and puts it back on save, as it does a leading space.

		Nothing is read on a request. load() runs once, when the blog first needs its words, and again after a save.
	*/

	variables.tableReady = false;
	variables.codePattern = "^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$";
	variables.formNames = "text,zero,one,two,few,many,other";
	variables.maxLength = 1990;

	public any function init() output="false" {
		return this;
	}

	public struct function load() output="false" hint="The owner's wording: language code -> { key: text, or { form: text } }, for Language.cfc setOverrides(). Empty when there is none, or no table yet." {
		var result = {};
		var rows = "";
		var row = "";
		try {
			ensureTable();
			rows = queryExecute("SELECT LanguageCode, TextKey, TextForm, TextValue FROM BlogText WHERE BlogRef = :blogId", { blogId: { value: blogId(), cfsqltype: "cf_sql_integer" } });
		} catch (any cfcatch) {
			return result;
		}
		for (row in rows) {
			if (not reFind(variables.codePattern, row.LanguageCode) or not len(row.TextKey) or not listFind(variables.formNames, row.TextForm)) {
				continue;
			}
			if (not structKeyExists(result, row.LanguageCode)) {
				result[row.LanguageCode] = {};
			}
			if (row.TextForm eq "text") {
				result[row.LanguageCode][row.TextKey] = toString(row.TextValue);
			} else {
				if (not structKeyExists(result[row.LanguageCode], row.TextKey) or not isStruct(result[row.LanguageCode][row.TextKey])) {
					result[row.LanguageCode][row.TextKey] = {};
				}
				result[row.LanguageCode][row.TextKey][row.TextForm] = toString(row.TextValue);
			}
		}
		return result;
	}

	public string function storeCode(required string language) output="false" hint="The language the owner's wording is kept under: its own lang/ folder if Galaxie has one (pt-BR), otherwise its base language (en for en-US, fr for fr-CA without a folder)." {
		var languageService = application.blog.getLanguage();
		var code = languageService.getCode(arguments.language);
		if (arrayFindNoCase(languageService.getLanguages(), code)) {
			return code;
		}
		return listFirst(code, "-");
	}

	public array function getRows(required string language) output="false" hint="The phrases for the Wording editor: [{ key, file, forms: [{ form, original, custom, english, placeholders }] }], with Galaxie's own markup (a leading space, a closing <br/>) taken off both texts." {
		var rows = application.blog.getLanguage().getWordingRows(storeCode(arguments.language));
		var row = "";
		var formEntry = "";
		for (row in rows) {
			for (formEntry in row.forms) {
				formEntry["placeholders"] = arrayToList(placeholdersOf(formEntry.original), " ");
				formEntry["original"] = corePhrase(formEntry.original);
				formEntry["custom"] = len(formEntry.custom) ? corePhrase(formEntry.custom) : "";
			}
		}
		return rows;
	}

	public struct function getNotes() output="false" hint="When readers see a phrase that only shows at times (a message, an error), for the Wording editor: { key: note }, from lang/notes.json. A key without a note has none." {
		var file = expandPath(application.baseUrl & "/lang/") & "/notes.json";
		var notes = {};
		if (isNull(variables.notes)) {
			if (fileExists(file)) {
				notes = deserializeJson(fileRead(file, "utf-8"));
			}
			variables.notes = notes;
		}
		return variables.notes;
	}

	public struct function getPlaces(required string language) output="false" hint="Where readers see each group of phrases, for the Wording editor's See it links: { place: address }, in that language's pages. A place is left out when the blog has none (no shop, no sign-in), and all of them for a language that isn't shown to readers." {
		var places = {};
		var entry = {};
		var one = "";
		var code = "";
		var home = "";
		var share = "";
		var commented = "";
		for (one in application.blog.getTranslations().getLanguages()) {
			if (structIsEmpty(entry) and storeCode(one.code) eq storeCode(arguments.language)) {
				entry = one;
			}
		}
		if (structIsEmpty(entry)) {
			// A blog with one language may have no language rows.
			if (storeCode(application.blog.getMainLanguage()) neq storeCode(arguments.language)) {
				return places;
			}
			entry = { code: application.blog.getMainLanguage(), isMain: true };
		}
		code = entry.isMain ? "main" : entry.code;
		home = application.blog.getHomeLink(code);
		places["home"] = home;
		places["contact"] = application.blog.getVisitorLink("contact=1", entry.code);
		places["subscribe"] = application.blog.getVisitorLink("subscribe=1", entry.code);
		places["search"] = application.blog.getVisitorLink("search=1", entry.code);
		places["notFound"] = application.blog.addLanguagePrefix(application.blogHostUrl & (application.serverRewriteRuleInPlace ? "" : "/index.cfm") & "/page-not-found-example", code);
		places["post"] = postAddress(entry, "(p.IsPage IS NULL OR p.IsPage = #application.sqlFalse#)");
		if (not len(places.post)) {
			places["post"] = home;
		}
		if (not application.includeDisqus) {
			// A post with comments shows more of the phrases than one without.
			commented = commentedPosts();
			places["comments"] = len(commented) ? postAddress(entry, "p.AllowComment = #application.sqlTrue# AND p.PostId IN (#commented#)") : "";
			if (not len(places.comments)) {
				places["comments"] = postAddress(entry, "(p.IsPage IS NULL OR p.IsPage = #application.sqlFalse#) AND p.AllowComment = #application.sqlTrue#");
			}
		}
		try {
			share = application.blog.sharing.getSettings();
			if (share.posts and len(share.networks)) {
				places["share"] = postAddress(entry, "(p.IsPage IS NULL OR p.IsPage = #application.sqlFalse#)");
			}
		} catch (any cfcatch) {}
		// Someone signed in to the administration isn't a member, so this opens the sign-in window (assets/js/members.js).
		if (application.members.isEnabled()) {
			places["account"] = home;
			places["signin"] = application.blog.getHomeLink(code) & "##memberJoin=1";
		}
		if (application.shop.getSettings().enabled) {
			places["shop"] = offerAddress(entry, "shopOffer", "data-product=");
		}
		if (arrayLen(application.bookings.getBookingTypes(true))) {
			places["bookings"] = offerAddress(entry, "bookingOffer", "data-booking=");
		}
		places["forms"] = postAddress(entry, "(p.Body LIKE '%data-webform=%' OR p.MoreBody LIKE '%data-webform=%')");
		if (arrayLen(application.events.getPublicEvents("upcoming", 1)) or arrayLen(application.events.getPublicEvents("past", 1))) {
			places["events"] = application.blog.addLanguagePrefix(application.events.getEventsPageUrl(), code);
		}
		if (arrayLen(application.blog.getDocuments().readerList().groups)) {
			places["documents"] = application.blogHostUrl & "/documents/index.cfm" & (entry.isMain ? "" : "?lang=" & encodeForUrl(entry.code));
		}
		for (one in structKeyArray(places)) {
			if (not len(places[one])) {
				structDelete(places, one);
			}
		}
		return places;
	}

	private string function commentedPosts() output="false" hint="The ids of posts with approved comments, the latest commented first (50 at most), for a list in SQL; empty when there are none." {
		var ids = "";
		var id = "";
		try {
			for (id in ormExecuteQuery("SELECT Comment.PostRef.PostId FROM Comment as Comment WHERE Comment.Approved = true AND Comment.PostRef.BlogRef.BlogId = :blogId GROUP BY Comment.PostRef.PostId ORDER BY MAX(Comment.CommentId) DESC", { blogId: javaCast("int", blogId()) }, false, { maxResults: 50 })) {
				ids = listAppend(ids, val(id));
			}
		} catch (any cfcatch) {
			return "";
		}
		return ids;
	}

	private string function offerAddress(required struct entry, required string setting hint="shopOffer or bookingOffer: what makes a page a shop or a booking page.", required string marker hint="What the editor's Insert menu puts in a post.") output="false" hint="The shop or booking page in a language, or else a post with a product or a booking in it." {
		var found = postAddress(arguments.entry, "p.PostId IN (SELECT s.PostRef FROM BlogEventSetting s WHERE s.BlogRef = :blogId AND s.SettingName = '#arguments.setting#' AND s.SettingValue LIKE '_%')");
		return len(found) ? found : postAddress(arguments.entry, "(p.Body LIKE '%#arguments.marker#%' OR p.MoreBody LIKE '%#arguments.marker#%')");
	}

	private string function postAddress(required struct entry hint="{ code, isMain }", required string condition hint="SQL of our own, never something typed.") output="false" hint="The newest released post or page that everyone may read, in a language and with a condition; empty when there is none." {
		var row = "";
		try {
			row = queryExecute("SELECT p.PostAlias, p.DatePosted, p.IsPage FROM Post p
				WHERE p.BlogRef = :blogId AND p.Released = #application.sqlTrue# AND p.Remove = #application.sqlFalse# AND p.DatePosted <= :now
				AND (p.ReadAccess IS NULL OR p.ReadAccess = '')
				AND #arguments.entry.isMain ? "(p.Language IS NULL OR p.Language = '' OR p.Language = :code)" : "p.Language = :code"#
				AND #arguments.condition#
				ORDER BY p.DatePosted DESC", {
				blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
				now: { value: application.blog.getBlogDateTime(now()), cfsqltype: "cf_sql_timestamp" },
				code: { value: arguments.entry.code, cfsqltype: "cf_sql_varchar" }
			}, { maxrows: 1 });
		} catch (any cfcatch) {
			// No settings table yet (made the first time a setting is saved).
			return "";
		}
		if (not row.recordCount) {
			return "";
		}
		return application.blog.makeLink(isPage = isBoolean(row.IsPage) and row.IsPage ? 1 : 0, postAlias = row.PostAlias, datePosted = row.DatePosted, language = arguments.entry.isMain ? "main" : arguments.entry.code);
	}

	public struct function save(required string language, required array changes hint="[{ key, form, value }]: an empty value, or Galaxie's own wording, puts the phrase back.") output="false" hint="Checks every change, then saves them all, or none: { saved, errors: [{ key, form, message }] }." {
		var code = storeCode(arguments.language);
		var byKey = {};
		var row = "";
		var formEntry = "";
		var change = "";
		var given = "";
		var errors = [];
		var work = [];
		var value = "";
		var original = "";
		var missing = [];
		var extra = [];
		var name = "";
		var originalNames = "";
		var newNames = "";
		var i = 0;

		if (not reFind(variables.codePattern, code)) {
			throw(message="'#arguments.language#' isn't a language code.");
		}
		for (row in application.blog.getLanguage().getWordingRows(code)) {
			byKey[row.key] = {};
			for (formEntry in row.forms) {
				byKey[row.key][formEntry.form] = formEntry.original;
			}
		}
		for (given in arguments.changes) {
			if (not isStruct(given)) {
				continue;
			}
			change = { key: trim(given.key ?: ""), form: trim(given.form ?: "text"), value: trim(given.value ?: "") };
			if (not structKeyExists(byKey, change.key) or not structKeyExists(byKey[change.key], change.form)) {
				arrayAppend(errors, { "key": change.key, "form": change.form, "message": "There's no such phrase." });
				continue;
			}
			original = byKey[change.key][change.form];
			// Line breaks would end up in JavaScript strings and email subjects: a phrase is one line.
			value = reReplace(change.value, "[\r\n\t]+", " ", "all");
			// compare, as eq ignores case: "SUBSCRIBE" is a change to "Subscribe".
			if (not len(value) or compare(value, corePhrase(original)) eq 0) {
				arrayAppend(work, { key: change.key, form: change.form, value: "" });
				continue;
			}
			if (reFind("[<>]", value)) {
				arrayAppend(errors, { "key": change.key, "form": change.form, "message": "Use plain text: < and > can't be used." });
				continue;
			}
			if (len(value) gt variables.maxLength) {
				arrayAppend(errors, { "key": change.key, "form": change.form, "message": "Keep it under #variables.maxLength# characters." });
				continue;
			}
			// The {names} are filled in when the phrase is shown, so each one the original has must stay, and no new one can come in.
			// A plural form other than "other" may leave out {count} ("There is 1 comment").
			originalNames = placeholdersOf(original);
			newNames = placeholdersOf(value);
			missing = [];
			extra = [];
			for (name in originalNames) {
				if (not arrayFind(newNames, name) and not (name eq "{count}" and change.form neq "other" and change.form neq "text")) {
					arrayAppend(missing, name);
				}
			}
			for (name in newNames) {
				if (not arrayFind(originalNames, name)) {
					arrayAppend(extra, name);
				}
			}
			if (arrayLen(missing)) {
				arrayAppend(errors, { "key": change.key, "form": change.form, "message": "Keep #arrayToList(missing, ', ')#: it's filled in when the phrase is shown." });
				continue;
			}
			if (arrayLen(extra)) {
				arrayAppend(errors, { "key": change.key, "form": change.form, "message": "#arrayToList(extra, ', ')# isn't filled in for this phrase. Use only #arrayLen(originalNames) ? arrayToList(originalNames, ', ') : 'plain text'#." });
				continue;
			}
			arrayAppend(work, { key: change.key, form: change.form, value: wrapPhrase(value, original) });
		}
		if (arrayLen(errors)) {
			return { "saved": 0, "errors": errors };
		}
		ensureTable();
		transaction {
			for (i = 1; i le arrayLen(work); i++) {
				queryExecute("DELETE FROM BlogText WHERE BlogRef = :blogId AND LanguageCode = :code AND TextKey = :textKey AND TextForm = :textForm", {
					blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
					code: { value: code, cfsqltype: "cf_sql_varchar" },
					textKey: { value: work[i].key, cfsqltype: "cf_sql_varchar" },
					textForm: { value: work[i].form, cfsqltype: "cf_sql_varchar" }
				});
				if (len(work[i].value)) {
					queryExecute("INSERT INTO BlogText (BlogRef, LanguageCode, TextKey, TextForm, TextValue) VALUES (:blogId, :code, :textKey, :textForm, :textValue)", {
						blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
						code: { value: code, cfsqltype: "cf_sql_varchar" },
						textKey: { value: work[i].key, cfsqltype: "cf_sql_varchar" },
						textForm: { value: work[i].form, cfsqltype: "cf_sql_varchar" },
						textValue: { value: work[i].value, cfsqltype: textType() }
					});
				}
			}
		}
		application.blog.getLanguage().setOverrides(load());
		return { "saved": arrayLen(work), "errors": [] };
	}

	public array function placeholdersOf(required string text) output="false" hint="The {names} in a phrase, each once, in order." {
		var found = reMatch("\{[A-Za-z][A-Za-z0-9_]*\}", arguments.text);
		var result = [];
		var name = "";
		for (name in found) {
			if (not arrayFind(result, name)) {
				arrayAppend(result, name);
			}
		}
		return result;
	}

	private string function corePhrase(required string text) output="false" hint="A phrase without Galaxie's own markup around it." {
		var out = arguments.text;
		if (right(out, 5) eq "<br/>") {
			out = left(out, len(out) - 5);
		}
		return trim(out);
	}

	private string function wrapPhrase(required string text, required string original) output="false" hint="The owner's phrase with the original's leading space and closing <br/> put back." {
		var lead = reMatch("^\s+", arguments.original);
		return (arrayLen(lead) ? lead[1] : "") & arguments.text & (right(arguments.original, 5) eq "<br/>" ? "<br/>" : "");
	}

	private string function textType() output="false" hint="SQL Server only keeps text in any language as NVARCHAR (Adobe ColdFusion sends cf_sql_varchar in the server's code page), and the other databases' drivers don't all take that type. As Documents.cfc txt()." {
		return (application.databaseType ?: "") eq "sqlServer" ? "cf_sql_nvarchar" : "cf_sql_varchar";
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	public void function ensureTable() output="false" hint="Creates the BlogText table the first time it's needed, once per application start. The 5.35 database step makes it too." {
		var updater = "";
		if (variables.tableReady) {
			return;
		}
		lock name="galaxieBlogTextTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not variables.tableReady) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("BlogText", getTableSql());
				variables.tableReady = true;
			}
		}
	}

	public struct function getTableSql() output="false" hint="The CREATE TABLE statements for BlogText, for createTableIfMissing. Oracle, Db2, Derby and SQLite take the PostgreSQL one." {
		return {
			sqlServer: "CREATE TABLE BlogText (BlogTextId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, LanguageCode NVARCHAR(20) NOT NULL, TextKey NVARCHAR(100) NOT NULL, TextForm NVARCHAR(10) NOT NULL, TextValue NVARCHAR(2000) NOT NULL)",
			mySql: "CREATE TABLE BlogText (BlogTextId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, LanguageCode VARCHAR(20) NOT NULL, TextKey VARCHAR(100) NOT NULL, TextForm VARCHAR(10) NOT NULL, TextValue VARCHAR(2000) NOT NULL, INDEX (BlogRef)) DEFAULT CHARSET=utf8mb4",
			postgre: "CREATE TABLE BlogText (BlogTextId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, LanguageCode VARCHAR(20) NOT NULL, TextKey VARCHAR(100) NOT NULL, TextForm VARCHAR(10) NOT NULL, TextValue VARCHAR(2000) NOT NULL)"
		};
	}

}
