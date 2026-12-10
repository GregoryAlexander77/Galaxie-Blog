<!--- description: Your pictures move into assets/: images/ becomes assets/images/ and enclosures/ becomes assets/enclosures/. Each file is copied, the copy is checked, and only then is the original removed. The saved addresses in your posts, themes, pictures and settings are changed to the new ones (code samples are left alone). The old addresses keep working once the redirect for your web server is in place: see installer/redirects/. Page Collections get the rest of a post's hero settings (hero text, style, animation, cover and moving hero). --->
<!--- RELEASE: rename this file to the version number (eg. 5.3.cfm) when the version is set. The updater only runs files named
	by a version number, so this one doesn't run until then (2026-12-09). --->
<cfscript>
	// A blog with many pictures needs longer than a page normally gets. If it still runs out of time, the update stops with a
	// message and running it again goes on where it stopped (a file is only removed after its copy was checked).
	setting requesttimeout="3600";

	// 0. New columns: a caption for pictures, and the user an API token works for (2026-12-09).
	ensureColumns("Media", [ { name: "MediaCaption", length: 1000 } ]);
	ensureColumns("ApiToken", [ { name: "UserRef", type: "int" }, { name: "AuthorIds", length: 500 } ]);
	// The log of changes made with API tokens (the AI management design's audit table).
	ensureOrmTables("AiAction");
	// Approval requests (2026-12-10): a token may be trusted to publish its maker's own posts, and what a program asks for waits in ApprovalRequest.
	ensureColumns("ApiToken", [ { name: "Trusted", type: "int" }, { name: "CreatedByRef", type: "int" } ]);
	ensureOrmTables("ApprovalRequest");
	// Token end dates (2026-12-10).
	ensureColumns("ApiToken", [ { name: "ExpiresAt", length: 20 } ]);
	// Organizing with a token (2026-12-10): the log keeps what a change replaced, for its Undo.
	ensureColumns("AiAction", [ { name: "UndoData", length: 4000 }, { name: "UndoneAt", length: 20 }, { name: "UndoneByRef", type: "int" } ]);
	// A collection's hero has every setting a post's hero has (2026-12-09, one hero editor for both): the same columns as Post.
	ensureColumns("PageCollection", [
		{ name: "HeroOverlayFont", length: 100 }, { name: "HeroOverlayFontSize", length: 10 }, { name: "HeroOverlaySubText", length: 500 },
		{ name: "HeroOverlayFontSizePhone", length: 10 }, { name: "HeroOverlayShadow", length: 20 }, { name: "HeroOverlayShadowColor", length: 20 },
		{ name: "HeroOverlayGlowColor", length: 20 }, { name: "HeroOverlayGlowOpacity", length: 10 }, { name: "HeroOverlayGlowSoftness", length: 10 },
		{ name: "HeroStyle", length: 20 }, { name: "HeroTextMotion", length: 20 }, { name: "HeroAnimationEffect", length: 20 },
		{ name: "HeroAnimationOptions", length: 1000 }, { name: "HeroCoverImageUrl", length: 500 }, { name: "HeroScene", length: 100 }
	]);

	// 1. The files.
	for (mediaFolder in ["images", "enclosures"]) {
		mediaMove = moveFolderContents(mediaFolder, "assets/" & mediaFolder, false, 1500);
		if (mediaMove.remaining) {
			throw(message="#mediaMove.remaining# of the #mediaMove.files# files in #mediaFolder#/ still have to be moved. Nothing is lost: press the update button again to move the rest.");
		}
		if (arrayLen(mediaMove.failed)) {
			throw(message="#arrayLen(mediaMove.failed)# file#arrayLen(mediaMove.failed) eq 1 ? '' : 's'# in #mediaFolder#/ could not be moved (#arrayToList(arraySlice(mediaMove.failed, 1, min(5, arrayLen(mediaMove.failed))), ', ')#). They are still in #mediaFolder#/. Check that ColdFusion may write to assets/#mediaFolder#/, then press the update button again.");
		}
	}

	// 2. The saved addresses: every text column of every table, this blog's own addresses only.
	rewriteMediaAddresses();

	// 3. The pages kept on disk have the old addresses.
	application.blog.flushGalaxieCache(type = "all");

	addToLog("The old picture addresses (/images/..., /enclosures/...) keep working once your web server sends them to /assets/: see installer/redirects/ in the blog's folder for IIS, Apache and nginx.");
</cfscript>
