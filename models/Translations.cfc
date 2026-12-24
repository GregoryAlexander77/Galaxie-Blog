component displayName="Translations" output="false" hint="Translated posts and pages (5.35, multi-language step 4). The languages a blog offers are in the BlogLanguage table; a translation is a Post row of its own, with Post.Language set to the language's code and Post.TranslationGroup shared with the post it was made from. An empty Language is the blog's main language, so a blog with one language has nothing to set. Used through blog.cfc getTranslations(); the design is the 'Galaxie Blog multi-language support: design' doc." {

	/*
		BlogLanguage: one row per language a blog offers.
			LanguageCode   fr, pt-BR: a BCP 47 tag, used in addresses (/fr/), hreflang, lang and Post.Language
			Locale         fr_FR: for dates and numbers (empty: the code itself)
			DisplayName    Français: what the switcher shows, in the language itself
			Direction      ltr or rtl
			IsMain         1 on the main language's row, whose pages have no prefix
			Active         0 keeps a language set up but hidden from readers
			SortOrder      the switcher's order
		The main language needs no row: without one, it is the blog's locale (blog.cfc getLocaleLanguage). The Languages window
		writes one when the owner adds a language.
	*/

	variables.languagesKept = "";
	variables.siblingsKept = {};
	variables.codePattern = "^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$";

	variables.removedKept = "";

	public any function init() output="false" {
		return this;
	}

	// ****************************************************************************************************
	// Languages
	// ****************************************************************************************************

	public array function getLanguages(boolean activeOnly = true) output="false" hint="The blog's languages, the main one first, then by SortOrder: [{ code, locale, name, direction, isMain, active, sortOrder, prefix }]. Kept in memory until a language is saved. The main language is always there, from the blog's locale when it has no row." {
		var all = loadLanguages();
		var result = [];
		var language = "";
		for (language in all) {
			if (language.isMain or language.active or not arguments.activeOnly) {
				arrayAppend(result, language);
			}
		}
		return result;
	}

	public boolean function isOn() output="false" hint="True when readers can see a language besides the main one. Every other part of translations is skipped when this is false, so a blog with one language works as before." {
		var language = "";
		for (language in loadLanguages()) {
			if (not language.isMain and language.active) {
				return true;
			}
		}
		return false;
	}

	public boolean function hasExtra() output="false" hint="True when the blog has any language besides the main one, shown to readers or not: a language can be prepared before it is shown (2026-12-23)." {
		return arrayLen(loadLanguages()) gt 1 or hasRemoved();
	}

	public boolean function hasRemoved() output="false" hint="True when the blog has posts in a language that is no longer in its list (2026-12-23): they stay out of sight, as a hidden language's do, until the language is added back. One query, kept until a post or the languages are saved." {
		var code = "";
		var found = false;
		if (isBoolean(variables.removedKept)) {
			return variables.removedKept;
		}
		try {
			for (code in ormExecuteQuery("SELECT DISTINCT Post.Language FROM Post as Post WHERE Post.BlogRef.BlogId = :blogId AND Post.Language IS NOT NULL", { blogId: javaCast("int", blogId()) })) {
				if (len(trim(code ?: "")) and not isMainCode(code) and structIsEmpty(findLanguage(code, false))) {
					found = true;
				}
			}
		} catch (any cfcatch) {
			// The column isn't there yet (an update is still running): asked again next time.
			return false;
		}
		variables.removedKept = found;
		return found;
	}

	public boolean function hasHidden() output="false" hint="True when one of the blog's languages isn't shown to readers (Shown unchecked in the Languages window), or has posts left but was removed from the list." {
		var language = "";
		for (language in loadLanguages()) {
			if (not language.isMain and not language.active) {
				return true;
			}
		}
		return hasRemoved();
	}

	public struct function getMain() output="false" hint="The main language's entry (see getLanguages)." {
		return loadLanguages()[1];
	}

	public struct function findLanguage(required string code, boolean activeOnly = true) output="false" hint="A language's entry by its code, any case (fr, FR, pt-br); empty when the blog doesn't offer it." {
		var language = "";
		if (not len(arguments.code)) {
			return {};
		}
		for (language in getLanguages(arguments.activeOnly)) {
			if (language.code eq arguments.code) {
				return language;
			}
		}
		return {};
	}

	public boolean function isMainCode(required string code) output="false" hint="True for an empty code and the main language's code (en, en-US when the main language is en-US)." {
		var main = getMain();
		return not len(arguments.code) or arguments.code eq main.code or listFirst(arguments.code, "-") eq main.code;
	}

	public string function prefixFor(required string code) output="false" hint="The address prefix for a language: /fr, or empty for the main language." {
		if (isMainCode(arguments.code)) {
			return "";
		}
		return "/" & lCase(arguments.code);
	}

	public string function fromPath(required string path hint="The part of the address after index.cfm, eg. /fr/2026/12/19/mon-article", boolean hiddenToo = false hint="For a signed-in preview: a language readers don't see yet too.") output="false" hint="The language code the address starts with (/fr/...), when it is an active language of the blog other than the main one; empty otherwise." {
		var first = listFirst(arguments.path, "/");
		var language = {};
		if (not (arguments.hiddenToo ? hasExtra() : isOn()) or not len(first) or len(first) gt 20 or not reFind(variables.codePattern, first)) {
			return "";
		}
		language = findLanguage(first, not arguments.hiddenToo);
		if (structIsEmpty(language) or language.isMain) {
			return "";
		}
		return language.code;
	}

	public string function stripPrefix(required string path, required string code) output="false" hint="The address without its language prefix: /fr/2026/12/19/a becomes /2026/12/19/a, /fr becomes /." {
		var stripped = "";
		if (not len(arguments.code)) {
			return arguments.path;
		}
		stripped = reReplaceNoCase(arguments.path, "^/*" & reReplace(arguments.code, "[^A-Za-z0-9-]", "", "all") & "(/|$)", "/");
		return len(stripped) ? stripped : "/";
	}

	public boolean function isReservedAlias(required string alias) output="false" hint="True when a page or category alias is a language code the blog offers (fr, de), which would clash with the /fr/ addresses." {
		return not structIsEmpty(findLanguage(arguments.alias, false));
	}

	public array function saveLanguages(required array languages hint="[{ code, locale, name, direction, isMain, active }] in the order to show them.") output="false" hint="Replaces the blog's languages. Exactly one must be the main language. Returns getLanguages(false)." {
		var cleaned = [];
		var seen = {};
		var mainCount = 0;
		var language = "";
		var i = 0;
		var entry = "";
		for (language in arguments.languages) {
			entry = {
				code: trim(language.code ?: ""),
				locale: left(reReplace(trim(language.locale ?: ""), "[^A-Za-z0-9_-]", "", "all"), 20),
				name: left(trim(language.name ?: ""), 60),
				direction: (language.direction ?: "") eq "rtl" ? "rtl" : "ltr",
				isMain: isBoolean(language.isMain ?: "") and language.isMain,
				// Not language.active ?: "": on Adobe ColdFusion ?: takes false for missing, and a hidden language was shown.
				active: not structKeyExists(language, "active") or not isBoolean(language.active) or language.active
			};
			if (not reFind(variables.codePattern, entry.code)) {
				throw(message="'#entry.code#' isn't a language code. Use a code such as fr, de or pt-BR.");
			}
			if (structKeyExists(seen, lCase(entry.code))) {
				throw(message="#entry.code# is in the list twice.");
			}
			seen[lCase(entry.code)] = true;
			if (not len(entry.name)) {
				entry.name = entry.code;
			}
			if (entry.isMain) {
				mainCount++;
				entry.active = true;
			}
			arrayAppend(cleaned, entry);
		}
		if (mainCount neq 1) {
			throw(message="Pick one main language.");
		}
		ensureTable();
		transaction {
			queryExecute("DELETE FROM BlogLanguage WHERE BlogRef = :blogId", { blogId: { value: blogId(), cfsqltype: "cf_sql_integer" } });
			for (i = 1; i le arrayLen(cleaned); i++) {
				entry = cleaned[i];
				queryExecute("INSERT INTO BlogLanguage (BlogRef, LanguageCode, Locale, DisplayName, Direction, IsMain, Active, SortOrder) VALUES (:blogId, :code, :locale, :name, :direction, :isMain, :active, :sortOrder)", {
					blogId: { value: blogId(), cfsqltype: "cf_sql_integer" },
					code: { value: entry.code, cfsqltype: "cf_sql_varchar" },
					locale: { value: entry.locale, cfsqltype: "cf_sql_varchar" },
					// NVARCHAR on SQL Server, or Adobe ColdFusion saves a name such as Russian's own as question marks.
					name: { value: entry.name, cfsqltype: (application.databaseType ?: "") eq "sqlServer" ? "cf_sql_nvarchar" : "cf_sql_varchar" },
					direction: { value: entry.direction, cfsqltype: "cf_sql_varchar" },
					isMain: { value: entry.isMain ? 1 : 0, cfsqltype: "cf_sql_integer" },
					active: { value: entry.active ? 1 : 0, cfsqltype: "cf_sql_integer" },
					sortOrder: { value: i, cfsqltype: "cf_sql_integer" }
				});
			}
		}
		forget();
		return getLanguages(false);
	}

	public void function forget() output="false" hint="Drops what is kept in memory: the languages and the translations of each post." {
		variables.languagesKept = "";
		variables.siblingsKept = {};
		variables.removedKept = "";
	}

	// ****************************************************************************************************
	// Translations of a post
	// ****************************************************************************************************

	public array function getSiblings(required numeric postId, boolean releasedOnly = true) output="false" hint="Every version of a post, itself included, the main language first: [{ postId, language (the code, main for the main language), isMain, alias, isPage, datePosted, released, title }]. Only the post itself when it has no translations. Released and not removed only, unless releasedOnly is false. Kept in memory for ten minutes, or until a post is saved (forget)." {
		var key = arguments.postId & (arguments.releasedOnly ? "r" : "a");
		var kept = variables.siblingsKept[key] ?: "";
		var rows = [];
		var result = [];
		var group = "";
		var row = "";
		var mainCode = getMain().code;
		var order = {};
		if (isStruct(kept) and dateDiff("n", kept.at, now()) lt 10) {
			return kept.list;
		}
		rows = ormExecuteQuery("SELECT new Map (Post.PostId as PostId, Post.TranslationGroup as TranslationGroup) FROM Post as Post WHERE Post.PostId = :postId AND Post.BlogRef.BlogId = :blogId", { postId: javaCast("int", arguments.postId), blogId: javaCast("int", blogId()) });
		if (not arrayLen(rows)) {
			return [];
		}
		group = rows[1]["TranslationGroup"] ?: "";
		if (len(group)) {
			rows = ormExecuteQuery("SELECT new Map (Post.PostId as PostId, Post.Language as Language, Post.PostAlias as PostAlias, Post.IsPage as IsPage, Post.DatePosted as DatePosted, Post.Released as Released, Post.Remove as Remove, Post.Title as Title) FROM Post as Post WHERE Post.TranslationGroup = :group AND Post.BlogRef.BlogId = :blogId ORDER BY Post.PostId", { group: group, blogId: javaCast("int", blogId()) });
		} else {
			rows = ormExecuteQuery("SELECT new Map (Post.PostId as PostId, Post.Language as Language, Post.PostAlias as PostAlias, Post.IsPage as IsPage, Post.DatePosted as DatePosted, Post.Released as Released, Post.Remove as Remove, Post.Title as Title) FROM Post as Post WHERE Post.PostId = :postId", { postId: javaCast("int", arguments.postId) });
		}
		for (row in rows) {
			if (arguments.releasedOnly and (not isTrue(row["Released"] ?: false) or isTrue(row["Remove"] ?: false) or not isDate(row["DatePosted"] ?: "") or row["DatePosted"] gt application.blog.blogNow())) {
				if (row["PostId"] neq arguments.postId) {
					continue;
				}
			}
			arrayAppend(result, {
				postId: row["PostId"],
				language: isMainCode(row["Language"] ?: "") ? mainCode : row["Language"],
				isMain: isMainCode(row["Language"] ?: ""),
				alias: row["PostAlias"] ?: "",
				isPage: isTrue(row["IsPage"] ?: false),
				datePosted: row["DatePosted"] ?: "",
				released: isTrue(row["Released"] ?: false),
				removed: isTrue(row["Remove"] ?: false),
				title: row["Title"] ?: ""
			});
		}
		// The main language first, then the blog's language order. The order is worked out before the sort, so the comparison is plain.
		order = {};
		for (row in loadLanguages()) {
			order[row.code] = structCount(order) + 1;
		}
		for (row in result) {
			row.sortKey = order[row.language] ?: 999;
		}
		arraySort(result, function(a, b) {
			return a.sortKey - b.sortKey;
		});
		variables.siblingsKept[key] = { at: now(), list: result };
		if (structCount(variables.siblingsKept) gt 2000) {
			variables.siblingsKept = {};
		}
		return result;
	}

	public string function getPostLanguage(required numeric postId) output="false" hint="A post's language code; empty for the main language." {
		var rows = ormExecuteQuery("SELECT new Map (Post.Language as Language) FROM Post as Post WHERE Post.PostId = :postId", { postId: javaCast("int", arguments.postId) });
		if (not arrayLen(rows) or isMainCode(rows[1]["Language"] ?: "")) {
			return "";
		}
		return rows[1]["Language"];
	}

	public numeric function makeTranslation(required numeric postId, required string language) output="false" hint="Makes a translation of a post: a new, unreleased post in that language, with the original's text to start from and its categories, tags, hero, theme and read access. Gives both the same TranslationGroup. Returns the new post's id; when the post already has a version in that language, that one's id." {
		var original = entityLoadByPK("Post", javaCast("int", arguments.postId));
		var target = findLanguage(arguments.language, false);
		var sibling = "";
		var copy = "";
		var meta = "";
		var prop = "";
		var value = "";
		var group = "";
		var skip = "PostId,PostUuid,PostAlias,Language,TranslationGroup,Released,Mailed,NumViews,Promote,Remove,RedirectUrl,RedirectType,CanonicalURL,JsonLd";
		var lookup = "";
		var newLookup = "";
		if (isNull(original)) {
			throw(message="That post doesn't exist.");
		}
		if (structIsEmpty(target)) {
			throw(message="Add #arguments.language# in the Languages window first.");
		}
		if (original.getBlogRef().getBlogId() neq blogId()) {
			throw(message="That post doesn't exist.");
		}
		for (sibling in getSiblings(arguments.postId, false)) {
			if ((target.isMain and sibling.isMain) or sibling.language eq target.code) {
				return sibling.postId;
			}
		}
		group = original.getTranslationGroup() ?: "";
		if (not len(group)) {
			group = lCase(createUUID());
			original.setTranslationGroup(group);
			entitySave(original);
		}
		copy = entityNew("Post");
		meta = getMetadata(original);
		for (prop in meta.properties) {
			if (listFindNoCase(skip, prop.name) or (structKeyExists(prop, "fieldtype") and listFindNoCase("id,one-to-many,many-to-many", prop.fieldtype))) {
				continue;
			}
			// The ORM's own getters and setters: called by name, so a property added to Post later is copied too.
			try {
				value = invoke(original, "get" & prop.name);
				if (not isNull(value)) {
					invoke(copy, "set" & prop.name, [value]);
				}
			} catch (any cfcatch) {
				// A property without a setter (setter="false") is left to its default.
			}
		}
		copy.setPostUuid(createUUID());
		copy.setLanguage(target.isMain ? "" : target.code);
		copy.setTranslationGroup(group);
		copy.setReleased(false);
		copy.setPromote(false);
		copy.setMailed(true);
		copy.setRemove(false);
		copy.setNumViews(0);
		// The original's address with the language's code: mon-article-fr. An original without one (a title in Chinese, say, from before
		// those got an address) lends its id.
		copy.setPostAlias(application.blog.freePostAlias(len(original.getPostAlias() ?: "") ? original.getPostAlias() : application.blog.makeAddress(original.getTitle() ?: "", isTrue(original.getIsPage() ?: false) ? "page" : "post", original.getPostId()), 0, "-" & lCase(reReplace(target.code, "[^A-Za-z0-9]", "", "all"))));
		entitySave(copy);
		ormFlush();
		// The categories and tags are shared with the original.
		for (lookup in entityLoad("PostCategoryLookup", { PostRef: original })) {
			newLookup = entityNew("PostCategoryLookup");
			newLookup.setPostRef(copy);
			newLookup.setCategoryRef(lookup.getCategoryRef());
			newLookup.setDate(now());
			entitySave(newLookup);
		}
		for (lookup in entityLoad("PostTagLookup", { PostRef: original })) {
			newLookup = entityNew("PostTagLookup");
			newLookup.setPostRef(copy);
			newLookup.setTagRef(lookup.getTagRef());
			newLookup.setDate(now());
			entitySave(newLookup);
		}
		ormFlush();
		forget();
		return copy.getPostId();
	}

	public boolean function sendsSubscriberEmail(required numeric postId) output="false" hint="False for a translation (5.35): a released translation sends no email to subscribers, who already had one for the original. Subscribers get a language of their own in a later release." {
		return not len(getPostLanguage(arguments.postId));
	}

	// ****************************************************************************************************
	// Helpers
	// ****************************************************************************************************

	private array function loadLanguages() output="false" {
		var kept = variables.languagesKept;
		var rows = "";
		var result = [];
		var hasMain = false;
		var row = "";
		var mainCode = "";
		var mainEntry = "";
		if (isArray(kept)) {
			return kept;
		}
		lock name="galaxieLanguages_#application.applicationName#" type="exclusive" timeout="10" {
			if (isArray(variables.languagesKept)) {
				return variables.languagesKept;
			}
			try {
				ensureTable();
				rows = queryExecute("SELECT LanguageCode, Locale, DisplayName, Direction, IsMain, Active, SortOrder FROM BlogLanguage WHERE BlogRef = :blogId ORDER BY IsMain DESC, SortOrder, LanguageCode", { blogId: { value: blogId(), cfsqltype: "cf_sql_integer" } });
			} catch (any cfcatch) {
				// No table yet (the database step hasn't run): the blog has its main language only.
				rows = queryNew("LanguageCode,Locale,DisplayName,Direction,IsMain,Active,SortOrder");
			}
			for (row in rows) {
				if (not reFind(variables.codePattern, row.LanguageCode)) {
					continue;
				}
				arrayAppend(result, {
					code: row.LanguageCode,
					locale: len(row.Locale) ? row.Locale : row.LanguageCode,
					name: len(row.DisplayName) ? row.DisplayName : row.LanguageCode,
					direction: row.Direction eq "rtl" ? "rtl" : "ltr",
					isMain: val(row.IsMain) eq 1 and not hasMain,
					active: val(row.Active) eq 1 or val(row.IsMain) eq 1,
					sortOrder: val(row.SortOrder),
					prefix: ""
				});
				if (val(row.IsMain) eq 1) {
					hasMain = true;
				}
			}
			if (not hasMain) {
				// The blog's locale, never getMainLanguage(): that asks this function.
				mainCode = application.blog.getLocaleLanguage();
				mainEntry = { code: mainCode, locale: replace(mainCode, "-", "_"), name: application.blog.getLanguage().t("_language", {}, mainCode), direction: application.blog.getLanguage().getDirection(mainCode), isMain: true, active: true, sortOrder: 0, prefix: "" };
				if (mainEntry.name eq "_language") {
					mainEntry.name = mainCode;
				}
				arrayPrepend(result, mainEntry);
			}
			for (row in result) {
				row.prefix = row.isMain ? "" : "/" & lCase(row.code);
			}
			variables.languagesKept = result;
		}
		return result;
	}

	private boolean function isTrue(required any value) output="false" {
		return isBoolean(arguments.value) and arguments.value;
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	public void function ensureTable() output="false" hint="Creates the BlogLanguage table the first time it's needed, once per application start. The 5.35 database step makes it too." {
		var updater = "";
		if (structKeyExists(variables, "tableReady")) {
			return;
		}
		lock name="galaxieBlogLanguageTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(variables, "tableReady")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("BlogLanguage", getTableSql());
				variables.tableReady = true;
			}
		}
	}

	public struct function getTableSql() output="false" hint="The CREATE TABLE statements for BlogLanguage, for createTableIfMissing. Oracle, Db2, Derby and SQLite take the PostgreSQL one." {
		return {
			sqlServer: "CREATE TABLE BlogLanguage (BlogLanguageId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, LanguageCode NVARCHAR(20) NOT NULL, Locale NVARCHAR(20) NULL, DisplayName NVARCHAR(60) NULL, Direction NVARCHAR(3) NULL, IsMain SMALLINT NOT NULL, Active SMALLINT NOT NULL, SortOrder INT NULL)",
			mySql: "CREATE TABLE BlogLanguage (BlogLanguageId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, LanguageCode VARCHAR(20) NOT NULL, Locale VARCHAR(20) NULL, DisplayName VARCHAR(60) NULL, Direction VARCHAR(3) NULL, IsMain SMALLINT NOT NULL, Active SMALLINT NOT NULL, SortOrder INT NULL, INDEX (BlogRef)) DEFAULT CHARSET=utf8mb4",
			postgre: "CREATE TABLE BlogLanguage (BlogLanguageId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, LanguageCode VARCHAR(20) NOT NULL, Locale VARCHAR(20) NULL, DisplayName VARCHAR(60) NULL, Direction VARCHAR(3) NULL, IsMain SMALLINT NOT NULL, Active SMALLINT NOT NULL, SortOrder INT NULL)"
		};
	}

}
