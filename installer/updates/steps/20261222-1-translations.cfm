<!--- description: Translated posts and pages: the BlogLanguage table lists the languages a blog offers, and posts, pages and collections get a Language and a TranslationGroup column. Both are empty on every existing row, which keeps them in the blog's main language. --->
<!--- 2026-12-22, 5.35 multi-language step 4 (models/Translations.cfc). Safe to run again. --->
<cfscript>
	// ORM adds the columns when the blog restarts with the new Post.cfc and PageCollection.cfc; this makes it certain.
	ensureColumns("Post", [
		{ name: "Language", length: 20 },
		{ name: "TranslationGroup", length: 40 }
	]);
	ensureColumns("PageCollection", [
		{ name: "Language", length: 20 },
		{ name: "TranslationGroup", length: 40 }
	]);
	// The languages table (raw SQL, not an entity). Translations.cfc makes it on first use too.
	createTableIfMissing("BlogLanguage", createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "Translations")).getTableSql());
	ensureIndexes([
		{ name: "IX_Post_TranslationGroup", table: "Post", columns: [ { name: "TranslationGroup", prefix: 40 } ] },
		{ name: "IX_Post_Language", table: "Post", columns: [ { name: "Language", prefix: 20 }, { name: "BlogRef" } ] },
		{ name: "IX_BlogLanguage_BlogRef", table: "BlogLanguage", columns: [ { name: "BlogRef" } ] }
	]);
</cfscript>
