component displayName="TestUtility" output="false" hint="Reusable dev/test diagnostics and one-off data-repair tools, grown out of throwaway debug scripts written during 2026-09 dev sessions. See feedback-test-utility-cfc memory for why this exists as one component instead of a folder of standalone .cfm scripts: one file to grep for existing tools, shared auth/dry-run handling instead of copy-pasted boilerplate, and it matches this codebase's own ProxyController.cfc pattern (a component full of access=remote methods, each starting with an auth check). Lives in models/ alongside every other real app component (moved here from common/utilities/ on 2026-09-25 once the file had settled down) - see reminder-move-testutility-to-common-cfc memory." {

// *************************************************************************************************************
// Every public method here is meant to be hit directly in a browser while logged into the admin interface,
// e.g.:  /tools/TestUtility.cfc?method=checkThemeBackgroundImages
//        /tools/TestUtility.cfc?method=importPostsFromRss&confirm=true
// Every method calls requireEditSiteAccess() as its first line - a logged-in session with the
// EditServerSetting capability (the same one gating Blog Settings/Blog Options in the admin toolbar) is
// required for all of them. Anything that writes to the database defaults to a dry run; pass confirm=true
// to actually persist.
// 2026-11-21: converted from tags to script (no change in what it does).
// *************************************************************************************************************

private void function requireEditSiteAccess() output="yes" hint="Shared guard for every public method below. These tools can read and rewrite live database rows, so they must never be reachable by an unauthenticated request." {
	// statustext dropped from both cfheader calls below - Lucee supports it as an extension, but Adobe
	// ColdFusion's cfheader only accepts CHARSET/NAME/STATUSCODE/VALUE and hard-errors on an unknown attribute,
	// confirmed via a live 500 on CF2025 dev (this guard, called by every method in this file, had never actually
	// run there before this). statuscode alone is sufficient - the numeric code is what actually matters for the
	// response, the reason phrase is cosmetic.
	if (not application.Udf.isLoggedIn()) {
		cfheader(statuscode="403");
		writeOutput("Access denied - log in to the admin interface first.");
		abort;
	}
	var proxyController = createObject("component", application.proxyControllerComponentPath);
	if (not proxyController.authorizedCapability("EditServerSetting")) {
		cfheader(statuscode="403");
		writeOutput("Access denied - your account doesn't have the Edit Site capability.");
		abort;
	}
}

// *************************************************************************************************************
// dumpPostHero
//
// Read-only - dumps a single Post's Hero* fields (gradient/overlay text-color-font, animation effect/options)
// straight from the entity, bypassing getPost()'s HQL/PostStruct copy-step entirely. Useful whenever the
// rendered HTML doesn't match what was just saved - tells you immediately whether the problem is "didn't
// persist" (this comes back empty) vs. "persisted fine, something in the render/getPost() path is wrong"
// (this shows the real value). /tools/TestUtility.cfc?method=dumpPostHero&postId=123
// *************************************************************************************************************
remote void function dumpPostHero(required numeric postId) output="yes" {
	requireEditSiteAccess();
	var post = entityLoadByPK("Post", arguments.postId);
	if (not isObject(post)) {
		writeOutput("No post found for postId=#arguments.postId#");
		return;
	}
	writeOutput("--- Direct entity read ---<br>");
	writeOutput("HeroGradient: [#post.getHeroGradient()#]<br>");
	writeOutput("HeroOverlayText: [#post.getHeroOverlayText()#]<br>");
	writeOutput("HeroOverlayTextColor: [#post.getHeroOverlayTextColor()#]<br>");
	writeOutput("HeroOverlayFont: [#post.getHeroOverlayFont()#]<br>");
	writeOutput("HeroAnimationEffect: [#post.getHeroAnimationEffect()#]<br>");
	writeOutput("HeroAnimationOptions: [#post.getHeroAnimationOptions()#]<br>");
	writeOutput("HeroCoverImageUrl: [#post.getHeroCoverImageUrl()#]<br>");
	// Also call the real getPost() path, isolating whether the problem is inside that function vs.
	// somewhere downstream of it (renderMediaPreview/postDetail.cfm).
	var viaGetPost = application.blog.posts.getPost(postIdList=arguments.postId, showPendingPosts=true, showRemovedPosts=true);
	writeOutput("<br>--- Via application.blog.posts.getPost(postIdList=#arguments.postId#) ---<br>");
	writeOutput("arrayLen: [#arrayLen(viaGetPost)#]<br>");
	if (arrayLen(viaGetPost)) {
		writeOutput("HeroGradient: [#viaGetPost[1]['HeroGradient']#]<br>");
		writeOutput("HeroOverlayText: [#viaGetPost[1]['HeroOverlayText']#]<br>");
		writeOutput("HeroOverlayTextColor: [#viaGetPost[1]['HeroOverlayTextColor']#]<br>");
		var hasOverlayFontKey = structKeyExists(viaGetPost[1], "HeroOverlayFont");
		writeOutput("HeroOverlayFont key exists: [#hasOverlayFontKey#]<br>");
		if (hasOverlayFontKey) {
			writeOutput("HeroOverlayFont: [#viaGetPost[1]['HeroOverlayFont']#]<br>");
		}
		var hasCoverImageKey = structKeyExists(viaGetPost[1], "HeroCoverImageUrl");
		writeOutput("HeroCoverImageUrl key exists: [#hasCoverImageKey#]<br>");
		if (hasCoverImageKey) {
			writeOutput("HeroCoverImageUrl: [#viaGetPost[1]['HeroCoverImageUrl']#]<br>");
		}
	}
}

// 2026-10-01: diagnostic for the curated-homepage promoted-post highlight bug - lists every post with
// Promote=true (Post.Promote, aliased "Promoted" by getPost()'s own SELECT) so you can confirm whether a post the
// user expects to see highlighted actually has the flag set, without guessing a postId first.
remote void function dumpPromotedPosts() output="yes" {
	requireEditSiteAccess();
	var getPromoted = application.blog.posts.getPost(showPromoteAtTopOfQuery=true, params={maxEntries: 500, startRow: 1});
	writeOutput("arrayLen: [#arrayLen(getPromoted)#]<br><br>");
	for (i = 1; i <= arrayLen(getPromoted); i++) {
		var hasPromotedKey = structKeyExists(getPromoted[i], "Promoted");
		writeOutput("PostId: [#getPromoted[i]['PostId']#] Title: [#getPromoted[i]['Title']#] hasPromotedKey: [#hasPromotedKey#]");
		if (hasPromotedKey) {
			writeOutput(" Promoted: [#getPromoted[i]['Promoted']#]");
		}
		writeOutput("<br>");
	}
}

// 2026-10-01: companion to dumpPromotedPosts() above - lets you toggle a post's Promote flag directly for
// testing the promoted-post highlight without fighting the admin post editor's own save-confirmation dialogs
// (verifyPostEmail()'s subscriber-email prompt, etc.).
remote void function setPostPromoted(required numeric postId, required boolean promoted) output="yes" {
	requireEditSiteAccess();
	var post = entityLoadByPK("Post", arguments.postId);
	if (not isObject(post)) {
		writeOutput("No post found for postId=#arguments.postId#");
		return;
	}
	post.setPromote(arguments.promoted);
	entitySave(post);
	ormFlush();
	writeOutput("postId=#arguments.postId# Promote set to #arguments.promoted#");
}

// 2026-10-01: companion cleanup helper for Hero Cover Image testing - clears HeroCoverImageUrl back to
// empty without needing to go through the admin upload UI.
remote void function clearHeroCoverImage(required numeric postId) output="yes" {
	requireEditSiteAccess();
	application.blog.posts.savePostHeroCoverImage(postId=arguments.postId, heroCoverImageUrl="");
	writeOutput("postId=#arguments.postId# HeroCoverImageUrl cleared");
}

// 2026-10-01: live test for blog.cfc's new getComplementaryColor()/getRotatedThemeColors() - confirms
// java.awt.Color's RGBtoHSB/HSBtoRGB round-trips correctly through Lucee/CF's Java marshalling (the one thing not
// yet verified about this approach) against the site's actual current theme, before wiring it into
// Image.cfc's generateHeroArt()/generateAnimationDefault().
remote void function testComplementaryColors() output="yes" {
	requireEditSiteAccess();
	var kendoTheme = application.blog.themes.getSelectedKendoTheme();
	var accentColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme=kendoTheme, setting="accentColor");
	var complement = application.blog.themes.getComplementaryColor(accentColor);
	var rotated = application.blog.themes.getRotatedThemeColors(kendoTheme=kendoTheme, count=8);
	writeOutput("kendoTheme: [#kendoTheme#]<br>");
	writeOutput("accentColor: [###accentColor#]<br>");
	writeOutput("complement of accentColor: [###complement#]<br>");
	writeOutput("complement of complement (should round-trip back to accentColor): [###application.blog.themes.getComplementaryColor(complement)#]<br>");
	writeOutput("<br>");
	writeOutput("getRotatedThemeColors(count=8):<br>");
	for (i = 1; i <= arrayLen(rotated); i++) {
		writeOutput("[#i#]: ###rotated[i]#<br>");
	}
	// End-to-end check: generateHeroArt() actually writes a real SVG using these colors - postId mod 8 runs
	// through 0-7 (200-207) so every one of the 8 rotation angles gets exercised, since the flat-gradient bug
	// (fixed 2026-10-01) only showed up for some angles, not all.
	ImageTestObj = createObject("component", application.imageComponentPath);
	writeOutput("<br>");
	for (testPostId in [200,201,202,203,204,205,206,207]) {
		writeOutput("generateHeroArt(#testPostId#) angle=#(testPostId mod 8) * 45#: <a href=""#ImageTestObj.generateHeroArt(testPostId)#"" target=""_blank"">#ImageTestObj.generateHeroArt(testPostId)#</a><br>");
	}
}

// *************************************************************************************************************
// setDebugTrace
//
// Turns Udf.cfc's session-scoped debugTrace() tracer on or off for your own admin session only - use to
// capture a fresh trace of a suspect code path while reproducing a hard-to-catch "no error, but nothing
// happened" bug, then turn it back off. See galaxieDebugTrace.log (same folder as galaxieBlogErrors.log) for
// the actual trace output once enabled.
// *************************************************************************************************************
remote string function setDebugTrace(boolean enabled="true") output="false" returnformat="plain" hint="Turns the session-scoped debugTrace() tracer on or off for your own admin session only." {
	// returnformat="plain" - without it, a remote CFC method hit directly by URL defaults to Content-Type:
	// text/xml (WDDX), which Firefox renders as a hard XML parse error the moment the body isn't well-formed XML
	// (a plain confirmation string here, or the full styled error page on a 403). Chrome/Edge tolerate it, which is
	// why this went unnoticed on the other methods in this file - same fix would apply to those if it comes up.
	// returntype must be "string" (not "void") and the confirmation must be a real cfreturn, not cfoutput -
	// confirmed via a live 500 on Adobe ColdFusion (though not Lucee, which tolerated the original void+plain
	// combination fine): "RETURNFORMAT cannot be plain for a complex return type", and ACF treats void as complex
	// for this purpose.

	requireEditSiteAccess();
	session.debugTraceEnabled = arguments.enabled;
	return "debugTrace is now " & (arguments.enabled ? "ON" : "OFF") & " for this session. Log file: galaxieDebugTrace.log (same folder as galaxieBlogErrors.log).";
}

// *************************************************************************************************************
// setSuppressOutput
//
// Lucee's Application.cfc OnRequestStart sets cfsetting enablecfoutputonly="true" (suppressing the raw
// whitespace its own cfset/cfif plumbing would otherwise emit on every single request) unless this session
// has turned it off. Turn it off (enabled=false) only while you specifically need to see a debug-gated
// cfoutput block in Application.cfc itself (the ones guarded by the hardcoded "debug" var near the top of the
// file) - normal debugging of everything else (TestUtility's own tools, ProxyController methods, etc.) doesn't
// need this. Turn it back on (enabled=true, the default) when done. Kept in this file for consistency across all
// three copies even though this specific Application.cfc (CF2025 dev's /blog-subfolder install) hasn't had the
// matching enablecfoutputonly fix applied yet - see reminder-onrequeststart-whitespace-cleanup memory.
// *************************************************************************************************************
remote string function setSuppressOutput(boolean enabled="true") output="false" returnformat="plain" hint="Turns Application.cfc's OnRequestStart whitespace suppression on (normal, the default) or off (verbose, for debugging) for your own admin session only." {
	// returntype="string" + cfreturn, not "void" + cfoutput - see setDebugTrace's own comment on why;
	// same fix applies here since this was copied from that function.

	requireEditSiteAccess();
	session.outputSuppressionEnabled = arguments.enabled;
	return "Output suppression is now " & (arguments.enabled ? "ON (normal)" : "OFF (verbose/debug)") & " for this session.";
}

remote string function reloadOrm() output="false" returnformat="plain" hint="Forces Hibernate to reload every ORM entity's mapping (a fresh SessionFactory) and, per this.ormSettings.dbcreate='update' in Application.cfc, run any pending ALTER TABLE for a newly added cfproperty tag - without a full server restart or OS-level service-restart rights. A plain .cfc file edit (e.g. adding a new PageCollection.cfc property) does NOT trigger this on its own - CFML happily recompiles the .cfc source on next reference, but the ORM mapping/schema it was built from stays cached until something explicitly reloads it. Before this method existed, the only options were ?reloadOrm (needs an admin login, which this same login already satisfies) or editing Application.cfc's this.name to force a whole fresh application scope (a bigger hammer: the date at the end of the name, 2026-10-20, which replaced the old '_ormfix' counter)." {
	requireEditSiteAccess();
	// 2026-10-13: first set the long text columns of the entities for this blog's database (DatabaseOrmTypes.cfc), as
	// Application.cfc does when the application starts. That only runs once per application, so a new entity uploaded to a running
	// site kept SQL Server's varchar(max), and on MySQL/MariaDB its table was silently not created by the reload (found with
	// WebFormSubmission on the local Lucee/MariaDB blog).
	var databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	if (len(databaseType)) {
		createObject("component", replace(application.databaseUpdaterComponentPath, "DatabaseUpdater", "DatabaseOrmTypes")).apply(databaseType, expandPath(application.baseUrl & "/models/entities/"));
	}
	ORMReload();
	return "ORM reloaded - new/changed entity properties and any pending schema update should now be live.";
}

// *************************************************************************************************************
// clearTemplateCache and reloadPlugins (2026-12-14)
//
// After uploading files to a server with ColdFusion's Trusted Cache on, CF keeps running the old compiled copies
// until they are cleared, and the blog keeps each plugin it made at start in memory. These two do both, signed in,
// without restarting ColdFusion or opening the CF Administrator:
//   /blog/tools/TestUtility.cfc?method=clearTemplateCache                                  every .cfm and .cfc of the blog
//   /blog/tools/TestUtility.cfc?method=clearTemplateCache&files=plugins/autopost/Plugin.cfc,Application.cfc
//   /blog/tools/TestUtility.cfc?method=reloadPlugins                                       plugins only (no cache clear)
// clearTemplateCache also reloads the plugins. It signs in to the CF Administrator API with the password in a JSON file
// outside the web root, never in this file or the address: variables.cfAdminSecretFile, the file the server's other
// cache-clear page already uses ({ "password": "...", "username": "..." }; username only if CF Admin has user names).
// Only files inside this blog's folder can be cleared. Adobe ColdFusion only: Lucee has no cfide.adminapi.
// *************************************************************************************************************
variables.cfAdminSecretFile = "C:\inetpub\services\secret\cfadmin\cfadmin.json";

remote string function clearTemplateCache(string files="" hint="Optional: paths relative to the blog folder, comma separated. Empty: every .cfm and .cfc of the blog.") output="false" returnformat="plain" hint="Clears ColdFusion's Trusted Cache for this blog's files (or the files listed), then reloads the plugins. Signed-in EditServerSetting only." {
	requireEditSiteAccess();
	setting requesttimeout="300";
	var root = createObject("java", "java.io.File").init(getDirectoryFromPath(getCurrentTemplatePath()) & "..").getCanonicalPath();
	var templates = [];
	var skipped = [];
	var relativePath = "";
	var fullPath = "";
	var secret = {};
	var admin = "";
	var runtime = "";
	var loggedIn = false;
	var batch = "";
	var template = "";
	var i = 0;
	var parts = listToArray(arguments.files, ",");
	for (i = 1; i lte arrayLen(parts); i++) {
		relativePath = trim(replace(parts[i], "/", "\", "all"));
		if (not len(relativePath)) {
			continue;
		}
		fullPath = createObject("java", "java.io.File").init(root, relativePath).getCanonicalPath();
		if (find("..", relativePath) or find(":", relativePath) or left(relativePath, 1) eq "\"
			or left(fullPath, len(root) + 1) neq root & "\"
			or not listFindNoCase("cfm,cfc", listLast(fullPath, "."))
			or not fileExists(fullPath)) {
			arrayAppend(skipped, relativePath);
		} else {
			arrayAppend(templates, fullPath);
		}
	}
	if (len(trim(arguments.files)) and not arrayLen(templates)) {
		return "Nothing cleared: none of these is a .cfm or .cfc in the blog folder (" & arrayToList(skipped, ", ") & ").";
	}
	if (not arrayLen(templates)) {
		templates = directoryList(root, true, "path", "*.cfm|*.cfc");
	}
	if (not fileExists(variables.cfAdminSecretFile)) {
		return "Nothing cleared: there is no " & variables.cfAdminSecretFile & " on this server.";
	}
	try {
		// Notepad can save the file with a byte order mark, which deserializeJSON doesn't accept.
		secret = deserializeJSON(trim(replace(fileRead(variables.cfAdminSecretFile, "utf-8"), chr(65279), "", "all")));
	} catch (any readError) {
		return "Nothing cleared: " & variables.cfAdminSecretFile & " isn't valid JSON.";
	}
	try {
		admin = createObject("component", "cfide.adminapi.administrator");
	} catch (any apiError) {
		return "Nothing cleared: this server has no CF Administrator API (cfide.adminapi), eg. Lucee. Plugins not reloaded either.";
	}
	if (len(secret.username ?: "")) {
		loggedIn = admin.login(secret.password ?: "", secret.username);
	} else {
		loggedIn = admin.login(secret.password ?: "");
	}
	if (not loggedIn) {
		return "Nothing cleared: the CF Administrator didn't accept the password in " & variables.cfAdminSecretFile & ".";
	}
	runtime = createObject("component", "cfide.adminapi.runtime");
	// The Administrator API takes at most 4000 characters a call, so the list goes in batches. Only these templates are
	// cleared, never the server-wide component cache (clearing that is what made the first cfbloggers page hang).
	for (i = 1; i lte arrayLen(templates); i++) {
		template = templates[i];
		if (len(batch) and len(batch) + len(template) + 1 gt 3900) {
			runtime.clearTrustedCache(templateList = batch);
			batch = "";
		}
		batch = listAppend(batch, template);
	}
	if (len(batch)) {
		runtime.clearTrustedCache(templateList = batch);
	}
	admin.logout();
	cflog(file="galaxiePlugins", type="information", text="clearTemplateCache: " & arrayLen(templates) & " templates cleared by " & (session.userName ?: "?") & (arrayLen(skipped) ? "; skipped " & arrayToList(skipped, ", ") : ""));
	reloadPluginsNow();
	return "Cleared " & arrayLen(templates) & " templates" & (arrayLen(skipped) ? " (skipped, not found in the blog folder: " & arrayToList(skipped, ", ") & ")" : "")
		& ". The plugins are made again on the next request.";
}

remote string function reloadPlugins() output="false" returnformat="plain" hint="Makes every plugin that is on again on the next request, from the Plugin.cfc on disk (same as turning one off and on). Signed-in EditServerSetting only." {
	requireEditSiteAccess();
	reloadPluginsNow();
	return "The plugins are made again on the next request.";
}

private void function reloadPluginsNow() output="false" {
	// Hooks.cfc clear(): every listener goes, and the next request adds back the webhooks, the API's change log and the plugins that are on.
	lock name="galaxieHooks_#application.applicationName#" type="exclusive" timeout="5" {
		application.galaxieHookListeners = {};
		structDelete(application, "galaxieWebhooksListening");
		structDelete(application, "galaxieApiChangesListening");
		structDelete(application, "galaxiePluginsLoaded");
	}
}

remote string function simulateStripeCheckoutPaid(required string sessionId) output="false" returnformat="plain" hint="Local testing of paid bookings and event sign-ups (2026-10-15) without typing a card on Stripe's page, and without the Stripe CLI forwarding webhooks. TEST MODE ONLY. For a checkout this blog started (a pending Payment with that Checkout Session id): makes a real test-mode payment with Stripe's published test card token pm_card_visa (so refunds can be tested for real afterwards), then sends this blog's own webhook (api/stripeWebhook.cfm) a checkout.session.completed message for the session, signed with the saved webhook signing secret exactly as Stripe signs it. The Checkout Session itself stays unpaid at Stripe and simply expires. eg. TestUtility.cfc?method=simulateStripeCheckoutPaid&sessionId=cs_test_..." {
	requireEditSiteAccess();
	var keys = application.payments.getStripeKeys();
	var payment = application.payments.getPaymentBySession(trim(arguments.sessionId));
	var total = 0;
	var minor = "";
	var intent = "";
	var intentData = {};
	var payload = "";
	var stamp = "";
	var mac = "";
	var signature = "";
	var delivery = "";
	if (not keys.testMode or not reFind("^sk_test_", keys.secretKey)) {
		return "Refused: this only works in Stripe test mode with a test secret key.";
	}
	if (structIsEmpty(payment)) {
		return "No payment of this blog has that Checkout Session id.";
	}
	if (payment.status neq "pending") {
		return "That payment is already #payment.status#.";
	}
	total = payment.amount + payment.taxAmount;
	minor = application.payments.toMinorUnits(total, payment.currency);
	// A real test-mode payment, so its PaymentIntent can be refunded later.
	cfhttp(method="post", url="https://api.stripe.com/v1/payment_intents", result="intent", timeout="30") {
		cfhttpparam(type="header", name="Authorization", value="Bearer #keys.secretKey#");
		cfhttpparam(type="formfield", name="amount", value="#minor#");
		cfhttpparam(type="formfield", name="currency", value="#lCase(payment.currency)#");
		cfhttpparam(type="formfield", name="payment_method", value="pm_card_visa");
		cfhttpparam(type="formfield", name="confirm", value="true");
		cfhttpparam(type="formfield", name="automatic_payment_methods[enabled]", value="true");
		cfhttpparam(type="formfield", name="automatic_payment_methods[allow_redirects]", value="never");
		cfhttpparam(type="formfield", name="description", value="Galaxie Blog local test for #arguments.sessionId#");
	}
	if (not isJSON(intent.fileContent)) {
		return "Stripe didn't answer: #intent.statusCode#";
	}
	intentData = deserializeJSON(intent.fileContent);
	if (not structKeyExists(intentData, "id") or not structKeyExists(intentData, "status") or intentData.status neq "succeeded") {
		return "The test payment didn't go through: #intent.fileContent#";
	}
	// The webhook message, signed the way Stripe signs it: HMAC-SHA256 of "<timestamp>.<payload>" with the signing secret.
	stamp = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000);
	payload = '{"id":"evt_local_' & lCase(hash(createUUID(), "MD5")) & '","object":"event","type":"checkout.session.completed","livemode":false,"data":{"object":{"id":"' & arguments.sessionId & '","object":"checkout.session","payment_status":"paid","amount_total":' & minor & ',"currency":"' & lCase(payment.currency) & '","payment_intent":"' & intentData.id & '"}}}';
	signature = lCase(hmac(stamp & "." & payload, keys.webhookSecret, "HmacSHA256", "utf-8"));
	cfhttp(method="post", url="#application.payments.getWebhookUrl()#", result="delivery", timeout="60") {
		cfhttpparam(type="header", name="Stripe-Signature", value="t=#stamp#,v1=#signature#");
		cfhttpparam(type="header", name="Content-Type", value="application/json");
		cfhttpparam(type="body", value="#payload#");
	}
	return "Test payment #intentData.id# (#application.payments.formatMoney(total, payment.currency)#); webhook answered #delivery.statusCode#: #left(trim(delivery.fileContent), 200)#";
}

remote void function checkAndFixNullColumns(
	required string entityName hint="e.g. 'PageCollection'.",
	required string propertyList hint="Comma-separated property names as declared in the entity's own cfproperty name=..., e.g. 'HeroGradient,HeroOverlayText,HeroOverlayTextColor'.",
	boolean confirm="false" hint="true actually applies + ormFlush(); false just reports what was found."
) output="yes" hint="Checks every row of a given ORM entity for a NULL value in one or more properties and optionally backfills to a type-appropriate default (false for boolean, 0 for numeric, '' otherwise). The recurring gap this generalizes: a cfproperty default='...' added to an already-populated entity only applies that default to NEW rows created in code - dbcreate='update' creates the column, but every pre-existing row keeps a true SQL NULL until saved once. That NULL then trips things downstream (a HQL 'SELECT new Map(...)' silently omits the key on Lucee - see checkAndFixMissingBlogRef's own BlogRef case, PageCollection.HeroGradient/HeroOverlayText/HeroOverlayTextColor from 2026-09-27, and BlogOption.HomepageShowPages/HomepageShowCollections/HomepageShowBlogPosts from the 2026-09-28 galaxieblog.org deploy - that last case is exactly why this function now picks a type-aware default instead of always using '': blindly setting a boolean property to '' silently failed to actually clear the NULL, since Hibernate can't coerce an empty string into a boolean). Defaults to a dry run - pass confirm=true to actually persist (calls ormFlush())." {

	requireEditSiteAccess();
	setting requesttimeout="60";

	var rows = entityLoad(arguments.entityName);
	var row = "";
	var propName = "";
	var propArray = listToArray(arguments.propertyList);
	var fixed = [];
	var rowHasNull = false;
	var idValue = "";
	var f = "";
	var entityMeta = getMetaData(entityNew(arguments.entityName));
	var propMeta = "";
	var ormType = "";
	var fieldType = "";
	var isRelationship = false;
	var defaultForType = "";
	for (row in rows) {
		rowHasNull = false;
		for (propName in propArray) {
			// Check the property's declared ormtype/fieldtype BEFORE deciding whether a NULL here even
			// counts as something to fix. A relationship property (fieldtype="many-to-one" etc.) staying NULL is
			// its correct, expected state when nothing has been assigned yet (eg. HeroImagePoolCarouselRef with
			// no Hero Image Pool carousel configured) - there is no sensible non-null default for an optional
			// reference. The original crash on gregoryalexander.com (2026-09-28) wasn't caused by this property
			// being NULL at all; it was caused by an earlier version of THIS function trying to force a non-null
			// value onto it anyway (a raw 0 threw ClassCastException on flush; explicit null-sets that followed
			// were silent no-ops, since it was already correctly null). The real fix is simpler than any of
			// that: skip relationship properties from this check entirely, same as any other property that's
			// legitimately allowed to be NULL.
			ormType = "";
			fieldType = "";
			for (propMeta in entityMeta.properties) {
				if (structKeyExists(propMeta, "name") and propMeta.name eq propName) {
					if (structKeyExists(propMeta, "ormtype")) {
						ormType = lCase(propMeta.ormtype);
					}
					if (structKeyExists(propMeta, "fieldtype")) {
						fieldType = lCase(propMeta.fieldtype);
					}
				}
			}
			isRelationship = listFindNoCase("many-to-one,one-to-one,one-to-many,many-to-many", fieldType) gt 0;
			if (not isRelationship and isNull(invoke(row, "get" & propName))) {
				rowHasNull = true;
				if (arguments.confirm) {
					// Pick a default matching this property's own declared ormtype - setting a boolean/numeric
					// property to '' silently fails to clear a NULL (Hibernate can't coerce it), which is exactly
					// the bug that made this function report "fixed" while HomepageShowPages stayed NULL.
					if (listFindNoCase("boolean", ormType)) {
						defaultForType = false;
					} else if (listFindNoCase("int,integer,numeric,float,double,big_decimal,short,long", ormType)) {
						defaultForType = 0;
					} else {
						defaultForType = "";
					}
					invoke(row, "set" & propName, [defaultForType]);
				}
			}
		}
		if (rowHasNull) {
			// This codebase's own convention (see PageCollectionId/ThemeId/UserId etc.) is EntityName & "Id" -
			// good enough for a readable label, falls back to a plain "?" rather than throwing if some entity
			// doesn't follow it.
			try {
				idValue = invoke(row, "get" & arguments.entityName & "Id");
			} catch (any cfcatch) {
				idValue = "?";
			}
			arrayAppend(fixed, "#arguments.entityName# id=#idValue#");
		}
	}
	if (arguments.confirm and arrayLen(fixed)) {
		ormFlush();
	}

	writeOutput("<h2>" & (arguments.confirm ? "Fixed" : "Dry run (add confirm=true to apply)") & "</h2>");
	writeOutput("<p>Entity: #arguments.entityName#, properties checked: #arguments.propertyList#</p>");
	writeOutput("<ul>");
	for (f in fixed) {
		writeOutput("<li>#f#</li>");
	}
	writeOutput("</ul>");
	writeOutput("<p><strong>#arrayLen(fixed)#</strong> row(s) with at least one NULL property " & (arguments.confirm ? "fixed." : "found.") & "</p>");
}

// *************************************************************************************************************
// checkThemeBackgroundImages
//
// Loads every Theme + its ThemeSetting and makes a real HTTP request (via this same server) to every image
// path field it finds (background, header, menu, logo, footer, social-share). Reports any URL that doesn't
// come back 200.
//
// Why HTTP instead of fileExists()/directoryList(): on Windows, NTFS is case-insensitive, so a mismatched
// case in a stored path will always "exist" as far as CFML file functions are concerned - it silently works.
// But Tomcat/Lucee's static resource serving (via the images junction) IS case-sensitive at the
// URL-to-resource lookup layer, so a bad-case path 404s in the browser even though fileExists() would say
// true. Making the actual HTTP request is the only way to reproduce what a real visitor/theme-tester sees.
// See doc/caseSensitivityWindowsWontWarnYou for the background on this.
// *************************************************************************************************************
remote void function checkThemeBackgroundImages(string theme="" hint="Limit the check to a single theme alias instead of all of them.") output="yes" hint="Checks every theme's background/header/menu/logo/footer image URL for 404s, including case-only mismatches Windows hides." {

	requireEditSiteAccess();
	setting requesttimeout="120";

	var stringFields = ["BlogBackgroundImage","BlogBackgroundImageMobile","HeaderBackgroundImage","HeaderBodyDividerImage",
		"MenuBackgroundImage","LogoImageMobile","LogoImage","DefaultLogoImageForSocialMediaShare","FooterImage"];
	// application.baseUrl is often "" for a root install, which isn't a valid absolute URL for cfhttp -
	// build the real request origin instead so this works on any install (root or /blog subfolder).
	var serverOrigin = (cgi.https eq "on" ? "https" : "http") & "://" & cgi.http_host;
	var themes = entityLoad("Theme");
	var checks = [];
	var t = "";
	var ts = "";
	var fn = "";
	var getter = "";
	var val = "";
	var chk = "";
	var httpResult = "";
	var code = "";
	var failCount = 0;

	for (t in themes) {
		if (len(arguments.theme) and compareNoCase(t.getThemeAlias(), arguments.theme) neq 0) {
			continue;
		}
		ts = t.getThemeSettingRef();
		for (fn in stringFields) {
			getter = "get" & fn;
			val = "";
			try {
				val = invoke(ts, getter);
			} catch (any cfcatch) {
				val = "";
			}
			if (len(val)) {
				arrayAppend(checks, {"theme": t.getThemeAlias(), "field": fn, "path": val});
			}
		}
	}

	writeOutput("<h2>Theme background/image URL check");
	if (len(arguments.theme)) {
		writeOutput(" - #arguments.theme#");
	}
	writeOutput("</h2>");
	writeOutput("<p>#arrayLen(checks)# paths checked against #serverOrigin#</p>");

	writeOutput("<table border=""1"" cellpadding=""4"" cellspacing=""0"">");
	writeOutput("<tr><th>Status</th><th>Theme</th><th>Field</th><th>Path</th></tr>");
	for (chk in checks) {
		cfhttp(url="#serverOrigin##application.baseUrl##chk.path#", method="head", result="httpResult", timeout="10", throwonerror="false");
		code = isDefined("httpResult.statusCode") ? httpResult.statusCode : "ERR";
		if (code does not contain "200") {
			failCount++;
			writeOutput("<tr style=""background:##ffe0e0"">");
			writeOutput("<td>#code#</td>");
			writeOutput("<td>#chk.theme#</td>");
			writeOutput("<td>#chk.field#</td>");
			writeOutput("<td>#chk.path#</td>");
			writeOutput("</tr>");
		}
	}
	writeOutput("</table>");
	writeOutput("<p><strong>#failCount#</strong> broken path(s) found.</p>");
}

// *************************************************************************************************************
// reportNonWebpEnclosures
//
// Lists every Post/Page whose Image-type enclosure isn't already a .webp file. Uploading the picture again makes its
// WebP copy (assets/js/galaxiePictures.js); this is the list of the ones that don't have one. Read-only, no dry-run/confirm needed.
// *************************************************************************************************************
remote void function reportNonWebpEnclosures() output="yes" hint="Lists every post/page whose Image-type enclosure is not already a .webp file." {
	requireEditSiteAccess();

	var getRows = "";
	var row = "";
	var rowCount = 0;

	getRows = ormExecuteQuery("
		SELECT new Map (
			Post.PostId as PostId,
			Post.Title as Title,
			Post.IsPage as IsPage,
			Post.Released as Released,
			Enclosure.MediaUrl as MediaUrl
		)
		FROM Post as Post
		INNER JOIN Post.EnclosureMedia as Enclosure
		INNER JOIN Enclosure.MediaTypeRef as MediaType
		WHERE Post.Remove = 0
			AND MediaType.MediaType = 'Image'
			AND Enclosure.MediaUrl NOT LIKE '%.webp'
		ORDER BY Post.IsPage, Post.Title
	");
	rowCount = arrayLen(getRows);

	writeOutput("<h2>Enclosure images that are not WebP</h2>");
	writeOutput("<p><strong>#rowCount#</strong> post(s)/page(s) with a non-WebP image enclosure.</p>");

	writeOutput("<table border=""1"" cellpadding=""4"" cellspacing=""0"">");
	writeOutput("<tr><th>PostId</th><th>Type</th><th>Released</th><th>Title</th><th>Enclosure File</th></tr>");
	for (row in getRows) {
		writeOutput("<tr>");
		writeOutput("<td>#row.PostId#</td>");
		writeOutput("<td>" & (row.IsPage ? "Page" : "Post") & "</td>");
		writeOutput("<td>" & (row.Released ? "Yes" : "No") & "</td>");
		writeOutput("<td>#row.Title#</td>");
		writeOutput("<td>#row.MediaUrl#</td>");
		writeOutput("</tr>");
	}
	writeOutput("</table>");
}

// *************************************************************************************************************
// verifyPaginationCoverage
//
// Walks a paginated listing exactly the way the real pager does - startRow=1 (offset 0) for page 1, then
// firstPageSize + (page-2)*maxEntries for every page after that, fetching page by page via the real
// blog.cfc getPost() - and diffs the combined PostIds collected against a single unpaginated fetch of the
// same filter. Reports any post that never showed up on any page (a gap) or showed up on more than one (a
// duplicate). Built 2026-09-30 while verifying the homepage's column-aware page-2+ row-budget fix (see
// [[curated-homepage-page2-row-count-fix-2026-09-30]]) - pass firstPageSize/maxEntries to match whatever page
// size math you're testing:
//   - Homepage row-budget, page 1: firstPageSize = finalBlogPageSize (rows*columns from the featured-content
//     budget), maxEntries = 5*columns (15 desktop, 5 mobile/narrow-sidebar).
//   - A plain category/tag/day/full listing: firstPageSize and maxEntries are both just application.maxEntries
//     (9) - every page, including page 1, is the same flat size.
// Read-only, no dry-run/confirm needed - it only calls getPost(), never writes anything.
// *************************************************************************************************************
remote string function verifyPaginationCoverage(
	numeric firstPageSize="9" hint="Page 1's size - finalBlogPageSize for the homepage row-budget, or plain application.maxEntries (9) for a normal listing.",
	numeric maxEntries="9" hint="Page 2+'s size - 5*columns (15 desktop/5 mobile) for the homepage row-budget, or plain application.maxEntries (9) for a normal listing.",
	boolean showPages="false",
	boolean showBlogPosts="true",
	string byCat="" hint="Optional categoryId to scope the check to one category, matching a category archive's own pagination.",
	string byTag="" hint="Optional tagId to scope the check to one tag, matching a tag archive's own pagination."
) output="false" returnformat="plain" hint="Walks a paginated getPost() listing page by page like the real pager and diffs it against an unpaginated fetch, to confirm every post is shown exactly once." {

	requireEditSiteAccess();

	var baseParams = structNew();
	var fullParams = structNew();
	var pageParams = structNew();
	var fullList = "";
	var pageResults = "";
	var fullIds = [];
	var seenIds = [];
	var seenCounts = structNew();
	var pageLog = [];
	var duplicates = [];
	var missing = [];
	var extra = [];
	var row = "";
	var key = "";
	var startRow = 0;
	var thisMax = 0;
	var pageNum = 1;
	var reportHtml = "";

	if (len(arguments.byCat)) { baseParams.byCat = arguments.byCat; }
	if (len(arguments.byTag)) { baseParams.byTag = arguments.byTag; }

	// The full, unpaginated reference set - same filter, no real-world page size limit.
	fullParams = duplicate(baseParams);
	fullParams.maxEntries = 99999;
	fullParams.startRow = 1;
	fullList = application.blog.posts.getPost(
		params = fullParams,
		showPages = arguments.showPages,
		showBlogPosts = arguments.showBlogPosts,
		showPromoteAtTopOfQuery = "true"
	);
	for (row in fullList) {
		arrayAppend(fullIds, row.PostId);
	}

	// Walk it page by page, using the exact same startRow stepping formula blogContentHtml.cfm's own pager
	// link generation uses, until a page comes back empty. A 200-page safety valve guards against an infinite
	// loop if firstPageSize/maxEntries is passed in as 0.
	while (pageNum lte 200) {
		pageParams = duplicate(baseParams);
		if (pageNum eq 1) {
			startRow = 1;
			thisMax = arguments.firstPageSize;
		} else {
			startRow = arguments.firstPageSize + ((pageNum - 2) * arguments.maxEntries);
			thisMax = arguments.maxEntries;
		}
		if (thisMax lte 0) {
			arrayAppend(pageLog, "Page #pageNum#: stopped - page size is #thisMax#, would loop forever.");
			break;
		}
		pageParams.startRow = startRow;
		pageParams.maxEntries = thisMax;
		pageResults = application.blog.posts.getPost(
			params = pageParams,
			showPages = arguments.showPages,
			showBlogPosts = arguments.showBlogPosts,
			showPromoteAtTopOfQuery = "true"
		);
		if (arrayLen(pageResults) eq 0) {
			break;
		}
		arrayAppend(pageLog, "Page #pageNum#: startRow=#startRow# requested=#thisMax# fetched=#arrayLen(pageResults)#");
		for (row in pageResults) {
			if (structKeyExists(seenCounts, row.PostId)) {
				seenCounts[row.PostId] = seenCounts[row.PostId] + 1;
			} else {
				seenCounts[row.PostId] = 1;
				arrayAppend(seenIds, row.PostId);
			}
		}
		pageNum = pageNum + 1;
	}

	// Diff against the unpaginated reference set.
	cfloop(collection=seenCounts, item="key") {
		if (seenCounts[key] gt 1) {
			arrayAppend(duplicates, key & " (shown " & seenCounts[key] & "x)");
		}
	}
	for (row in fullIds) {
		if (not arrayFind(seenIds, row)) {
			arrayAppend(missing, row);
		}
	}
	for (row in seenIds) {
		if (not arrayFind(fullIds, row)) {
			arrayAppend(extra, row);
		}
	}

	savecontent variable="reportHtml" {
		writeOutput("<h2>Pagination coverage check</h2>");
		writeOutput("<p>firstPageSize=#arguments.firstPageSize# maxEntries=#arguments.maxEntries# showPages=#arguments.showPages# showBlogPosts=#arguments.showBlogPosts#");
		if (len(arguments.byCat)) { writeOutput(" byCat=#arguments.byCat#"); }
		if (len(arguments.byTag)) { writeOutput(" byTag=#arguments.byTag#"); }
		writeOutput("</p>");
		writeOutput("<p>Unpaginated total: <strong>#arrayLen(fullIds)#</strong>. Walked and collected: <strong>#arrayLen(seenIds)#</strong> unique post(s) across #(pageNum - 1)# page(s).</p>");
		if (arrayLen(duplicates) eq 0 and arrayLen(missing) eq 0 and arrayLen(extra) eq 0) {
			writeOutput("<p style=""color:green;font-weight:bold;"">OK - every post appears exactly once. Nothing missing, nothing duplicated.</p>");
		} else {
			writeOutput("<p style=""color:red;font-weight:bold;"">PROBLEM FOUND</p>");
			if (arrayLen(duplicates)) { writeOutput("<p>Shown on more than one page (PostId): " & arrayToList(duplicates, ", ") & "</p>"); }
			if (arrayLen(missing)) { writeOutput("<p>Never shown on any page (PostId): " & arrayToList(missing, ", ") & "</p>"); }
			if (arrayLen(extra)) { writeOutput("<p>Shown by the walk but not in the unpaginated set - should not be possible, investigate the filter itself (PostId): " & arrayToList(extra, ", ") & "</p>"); }
		}
		writeOutput("<p>Page log:<br>" & arrayToList(pageLog, "<br>") & "</p>");
	}
	return reportHtml;
}

// *************************************************************************************************************
// findReplaceThemeSettingPaths
//
// Generalized version of the one-off fix used 2026-09-25 to correct a batch of ThemeSetting rows that stored
// "/images/background/gregoryAlexander/..." (wrong case) instead of the real on-disk
// "/images/background/gregoryalexander/...". Useful again any time an image gets renamed/moved and a batch
// of ThemeSetting string fields need updating to match (a folder rename, a re-cased filename, a logo swap
// applied across many themes, etc).
//
// Defaults to a dry run - it only reports what WOULD change. Pass confirm=true to actually persist.
// Only touches the image/path-ish string fields listed below, not every ThemeSetting property, so it can't
// accidentally mangle unrelated text fields like CustomHeaderHtml.
// *************************************************************************************************************
remote void function findReplaceThemeSettingPaths(
	required string find hint="The exact substring to look for, e.g. 'gregoryAlexander/'.",
	required string replace hint="What to replace it with, e.g. 'gregoryalexander/'.",
	boolean confirm="false" hint="true actually applies + ormFlush(); false just reports what would change.",
	string theme="" hint="Limit to a single theme alias.",
	string fields="" hint="Comma list of ThemeSetting fields to check; empty = the default image/path field set."
) output="yes" hint="Dry-run-by-default find/replace across ThemeSetting path fields (BlogBackgroundImage, HeaderBackgroundImage, etc)." {

	requireEditSiteAccess();
	setting requesttimeout="120";

	var allStringFields = ["BlogBackgroundImage","BlogBackgroundImageMobile","HeaderBackgroundImage","HeaderBodyDividerImage",
		"MenuBackgroundImage","LogoImageMobile","LogoImage","DefaultLogoImageForSocialMediaShare","FooterImage"];
	var stringFields = len(arguments.fields) ? listToArray(arguments.fields) : allStringFields;
	var themes = entityLoad("Theme");
	var changes = [];
	var t = "";
	var ts = "";
	var fn = "";
	var getter = "";
	var setter = "";
	var val = "";
	var newVal = "";
	var c = "";

	for (t in themes) {
		if (len(arguments.theme) and compareNoCase(t.getThemeAlias(), arguments.theme) neq 0) {
			continue;
		}
		ts = t.getThemeSettingRef();
		for (fn in stringFields) {
			getter = "get" & fn;
			setter = "set" & fn;
			val = "";
			try {
				val = invoke(ts, getter);
			} catch (any cfcatch) {
				continue;
			}
			if (len(val) and find(arguments.find, val)) {
				newVal = replace(val, arguments.find, arguments.replace, "all");
				arrayAppend(changes, {"theme": t.getThemeAlias(), "field": fn, "before": val, "after": newVal});
				if (arguments.confirm) {
					invoke(ts, setter, [newVal]);
				}
			}
		}
	}
	if (arguments.confirm and arrayLen(changes)) {
		ormFlush();
	}

	writeOutput("<h2>" & (arguments.confirm ? "Applied" : "Dry run (add confirm=true to apply)") & "</h2>");
	writeOutput("<p>find: <code>#arguments.find#</code> &rarr; replace: <code>#arguments.replace#</code></p>");
	writeOutput("<table border=""1"" cellpadding=""4"" cellspacing=""0"">");
	writeOutput("<tr><th>Theme</th><th>Field</th><th>Before</th><th>After</th></tr>");
	for (c in changes) {
		writeOutput("<tr>");
		writeOutput("<td>#c.theme#</td>");
		writeOutput("<td>#c.field#</td>");
		writeOutput("<td>#c.before#</td>");
		writeOutput("<td>#c.after#</td>");
		writeOutput("</tr>");
	}
	writeOutput("</table>");
	writeOutput("<p><strong>#arrayLen(changes)#</strong> field(s) " & (arguments.confirm ? "changed." : "would change.") & "</p>");
}

// *************************************************************************************************************
// checkAndFixMissingBlogRef
//
// Checks the login-critical entities (Users, Role) for a NULL BlogRef and, on confirm, points them at the
// current application.BlogDbObj. Found live 2026-09-25 on Lucee's dev database: Users row 1 (the only real
// admin account) and Role row 1 ("Administrator") both had BlogRef = NULL, most likely from however row 1 of
// each table got seeded when Lucee's separate database was first created/copied - every other row was fine
// (BlogRef=1).
//
// Why this breaks the admin icon menu specifically: getUserBlogRoles() and getCapabilitiesByRole() (both in
// org/camden/blog/blog.cfc) filter their HQL joins with "AND User.BlogRef = application.BlogDbObj.getBlogId()"
// / "AND Role.BlogRef = ...". A NULL BlogRef isn't an ORM crash - it's just silently excluded by that WHERE
// clause, so the query returns zero rows with no error. session.roles and session.capabilityList end up ""
// after login, every capability-gated cfif in includes/templates/admin/index.cfm evaluates false, and only
// the three icons that aren't capability-gated (User Profile, Refresh Site, Reload ORM Objects) render.
// Anyone who already has an open session from before the fix needs to log out and back in - session vars
// were cached at login time and won't self-correct until then.
//
// Other entities also carry a BlogRef (Category, Post, Theme, Page, PageCollection, etc. - any *.cfc under
// models/entities/ with a BlogRef property) and could in principle hit the same NULL seeding gap;
// Users/Role are checked here because they're what actually broke. Add more entity names to entityCheckList
// below if this class of bug turns up somewhere else.
//
// Defaults to a dry run. Pass confirm=true to actually persist (calls ormFlush()).
// *************************************************************************************************************
remote void function checkAndFixMissingBlogRef(boolean confirm="false" hint="true actually applies + ormFlush(); false just reports what was found.") output="yes" hint="Checks Users/Role for a NULL BlogRef (the cause of the 'admin toolbar shows only 3 icons' bug) and optionally fixes it." {

	requireEditSiteAccess();
	setting requesttimeout="60";

	var entityCheckList = ["Users","Role"];
	var blogObj = application.BlogDbObj;
	var fixed = [];
	var entityName = "";
	var rows = "";
	var row = "";
	var label = "";
	var f = "";

	for (entityName in entityCheckList) {
		rows = entityLoad(entityName);
		for (row in rows) {
			if (isNull(row.getBlogRef())) {
				try {
					label = entityName & ".getUserId() = " & row.getUserId();
				} catch (any cfcatch) {
					try {
						label = entityName & ".getRoleId() = " & row.getRoleId();
					} catch (any innerError) {
						label = entityName & " (id lookup failed)";
					}
				}
				if (arguments.confirm) {
					row.setBlogRef(blogObj);
				}
				arrayAppend(fixed, label);
			}
		}
	}
	if (arguments.confirm and arrayLen(fixed)) {
		ormFlush();
	}

	writeOutput("<h2>" & (arguments.confirm ? "Fixed" : "Dry run (add confirm=true to apply)") & "</h2>");
	writeOutput("<p>Checked: #arrayToList(entityCheckList)#</p>");
	writeOutput("<ul>");
	for (f in fixed) {
		writeOutput("<li>#f#</li>");
	}
	writeOutput("</ul>");
	writeOutput("<p><strong>#arrayLen(fixed)#</strong> row(s) with a NULL BlogRef " & (arguments.confirm ? "fixed." : "found.") & "</p>");
}

// *************************************************************************************************************
// importPostsFromRss
//
// Fetches a live Galaxie Blog RSS feed and imports each item as a real post on THIS installation - built to
// pull test content from https://www.gregoryalexander.com/blog/rss.cfm into a dev/test copy, but the feed URL
// is an argument so it works against any Galaxie Blog RSS feed.
//
// Only imports posts. Comments are never part of an RSS feed, so there's nothing to skip there. Pages and
// Page Collections aren't part of the RSS 2.0 format either (rss.cfm only ever emits <item> per post) - if
// this blog engine ever exposes a pages/collections feed, extend this method with a second fetch+loop
// following the same pattern rather than reworking the post loop below.
//
// Idempotent: skips any feed item whose title already exists as a Post on this blog, so it's safe to run
// repeatedly (e.g. to pick up newly-published posts) without creating duplicates. A live feed like this
// typically only carries the most recent N items, not the full history - re-running later will only ever
// pick up whatever's currently in the feed, not older posts that have since rolled off it.
//
// Defaults to a dry run (fetches and parses the feed, shows what would be imported/skipped, changes nothing).
// Pass confirm=true to actually create the posts.
// *************************************************************************************************************
remote void function importPostsFromRss(string feedUrl="https://www.gregoryalexander.com/blog/rss.cfm", boolean confirm="false") output="yes" hint="Imports posts from a Galaxie Blog RSS feed, idempotent by title, dry-run by default." {

	requireEditSiteAccess();
	setting requesttimeout="300";
	JSoupUtil = createObject("component", application.jsoupComponentPath);
	ImageObj = createObject("component", application.imageComponentPath);

	var feedHttp = "";
	var feedXml = "";
	var itemNodes = "";
	var itemNode = "";
	var catNode = "";
	var categories = "";
	var enclosureUrl = "";
	var encNodes = "";
	var items = [];
	var oneItem = "";
	var resultsLog = [];
	var existingCheck = "";
	var categoryIdList = "";
	var oneCategoryName = "";
	var oneCategoryId = "";
	var postBody = "";
	var liveDoc = "";
	var contentEls = "";
	var cleanPubDate = "";
	var postDateTime = "";
	var newPostId = "";
	var newMediaId = "";
	var enclosureImageUrl = "";
	var ogEls = "";
	var ogImagePath = "";
	var imageFileName = "";
	var localEnclosurePath = "";
	var thumbnailUrl = "";
	var oneLine = "";

	// Fetch and parse the feed
	cfhttp(method="get", url="#arguments.feedUrl#", result="feedHttp", throwonerror="true", timeout="30");
	feedXml = xmlParse(feedHttp.fileContent);
	itemNodes = xmlSearch(feedXml, "//item");

	for (itemNode in itemNodes) {
		categories = [];
		for (catNode in xmlSearch(itemNode, 'category')) {
			arrayAppend(categories, trim(catNode.xmlText));
		}
		enclosureUrl = "";
		encNodes = xmlSearch(itemNode, "enclosure");
		if (arrayLen(encNodes) and structKeyExists(encNodes[1].xmlAttributes, "url")) {
			enclosureUrl = encNodes[1].xmlAttributes.url;
		}
		arrayAppend(items, {
			title: trim(xmlSearch(itemNode, "title")[1].xmlText),
			link: trim(xmlSearch(itemNode, "link")[1].xmlText),
			description: trim(xmlSearch(itemNode, "description")[1].xmlText),
			categories: categories,
			pubDateRaw: trim(xmlSearch(itemNode, "pubDate")[1].xmlText),
			enclosureUrl: enclosureUrl
		});
	}

	for (oneItem in items) {
		try {
			// Skip if a post with this exact title already exists - keeps repeat runs safe.
			existingCheck = ormExecuteQuery("
				SELECT new Map(Post.PostId as PostId)
				FROM Post as Post
				WHERE Post.Title = :title
				AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
			", { title = oneItem.title });
			if (arrayLen(existingCheck)) {
				// HQL "new Map(...)" results are real java.util.HashMaps - case-sensitive, so bracket
				// notation with the exact alias casing is required here (dot notation looks for "POSTID" and
				// fails).
				arrayAppend(resultsLog, "SKIP (already exists, PostId=#existingCheck[1]['PostId']#): #oneItem.title#");
			} else if (not arguments.confirm) {
				arrayAppend(resultsLog, "WOULD IMPORT: #oneItem.title# (categories: #arrayToList(oneItem.categories)#)");
			} else {
				// Find-or-create each category, collect the resulting ids
				categoryIdList = "";
				for (oneCategoryName in oneItem.categories) {
					oneCategoryId = application.blog.categories.saveCategory(category=oneCategoryName);
					categoryIdList = listAppend(categoryIdList, oneCategoryId);
				}

				// Fetch the live post and pull out just its real content (not the whole page - header/sidebar/footer
				// aren't part of the post itself).
				postBody = oneItem.description;
				try {
					liveDoc = JSoupUtil.loadSiteByUrl(oneItem.link);
					contentEls = liveDoc.select(".postContent");
					if (contentEls.size() gt 0) {
						postBody = contentEls.get(0).html();
					}
				} catch (any cfcatch) {
					// Fall back to the RSS description if the live fetch fails for any reason.
				}

				// RSS pubDate is RFC822, e.g. "Fri, 25 Sep 2026 10:39:01 -0700" - strip the weekday prefix and
				// the trailing numeric timezone offset so parseDateTime() can read it.
				cleanPubDate = reReplace(oneItem.pubDateRaw, "^[A-Za-z]{3},\s*", "");
				cleanPubDate = reReplace(cleanPubDate, "\s[+-]\d{4}$", "");
				cleanPubDate = reReplace(cleanPubDate, "\s(GMT|UTC)$", "");
				postDateTime = parseDateTime(cleanPubDate);

				newPostId = application.blog.posts.insertNewPost(
					postType = "blogPost",
					author = 1,
					title = oneItem.title,
					description = oneItem.description,
					datePosted = dateFormat(postDateTime, "mm/dd/yyyy"),
					timePosted = timeFormat(postDateTime, "HH:mm:ss")
				);

				// Handle the enclosure image. If the RSS item didn't carry one, fall back to the live post's
				// og:image meta tag (RSS <enclosure> is often left blank even when the post itself has a hero image).
				newMediaId = "";
				enclosureImageUrl = oneItem.enclosureUrl;
				if (not len(enclosureImageUrl) and isDefined("liveDoc")) {
					try {
						ogEls = liveDoc.select("meta[property=og:image]");
						if (ogEls.size() gt 0) {
							ogImagePath = ogEls.get(0).attr("content");
							enclosureImageUrl = (left(ogImagePath, 4) eq "http") ? ogImagePath : ("https://www.gregoryalexander.com" & ogImagePath);
						}
					} catch (any cfcatch) {
						// No og:image available either - proceed without an enclosure for this post.
					}
				}

				if (len(enclosureImageUrl)) {
					imageFileName = listLast(enclosureImageUrl, "/");
					localEnclosurePath = expandPath(application.baseUrl & "/enclosures/" & imageFileName);
					thumbnailUrl = "";
					try {
						cfhttp(method="get", url="#enclosureImageUrl#", path="#expandPath(application.baseUrl & '/enclosures/')#", file="#imageFileName#", throwonerror="true", timeout="30");
						// Generate the real card/thumbnail image (235x138) - without this, widgets that read
						// MediaThumbnailUrl (e.g. the Popular Blogs carousel) show a generic placeholder icon instead
						// of the post's photo.
						try {
							ImageObj.createThumbnail(imagePath=localEnclosurePath, imageName=imageFileName);
							thumbnailUrl = application.baseUrl & "/enclosures/thumbnails/" & imageFileName;
						} catch (any cfcatch) {
							// Thumbnail generation failed - proceed with the full-size enclosure only.
						}
						newMediaId = application.blog.media.insertMediaRecord(
							mediaPath = localEnclosurePath,
							mediaUrl = application.baseUrl & "/enclosures/" & imageFileName,
							mediaThumbnailUrl = thumbnailUrl,
							mediaType = "image",
							enclosure = true,
							postId = newPostId
						);
					} catch (any cfcatch) {
						// Couldn't download this particular image - proceed without one for this post.
					}
				}

				// Now save the rest: full body, categories, and the mediaId if one was set up above.
				// datePosted/timePosted must be passed again here too - savePost() defaults to blogNow() when
				// they're omitted, which would silently overwrite the real historical date insertNewPost() just set.
				application.blog.posts.savePost(
					postId = newPostId,
					author = 1,
					title = oneItem.title,
					description = oneItem.description,
					post = postBody,
					postCategories = categoryIdList,
					mediaId = newMediaId,
					datePosted = dateFormat(postDateTime, "mm/dd/yyyy"),
					timePosted = timeFormat(postDateTime, "HH:mm:ss"),
					released = true,
					emailSubscriber = false
				);

				arrayAppend(resultsLog, "IMPORTED: [#newPostId#] #oneItem.title# (categories: #categoryIdList#, media: #newMediaId#)");
			}

		} catch (any cfcatch) {
			arrayAppend(resultsLog, "FAILED: #oneItem.title# -- #cfcatch.message#");
		}
	}

	writeOutput("<h3>Import results " & (arguments.confirm ? "" : "(dry run - add confirm=true to actually import)") & "</h3>");
	writeOutput("<p>Feed: #arguments.feedUrl# (#arrayLen(items)# item(s) found)</p>");
	writeOutput("<p>Pages / Page Collections: not part of the RSS format - 0 found, nothing to do.</p>");
	for (oneLine in resultsLog) {
		writeOutput("#oneLine#<br>");
	}
	writeOutput("<hr>");
	writeOutput("Total blog post count now: #application.blog.posts.getBlogPostCount()#");
}

// *************************************************************************************************************
// importDocsContent
//
// Creates or updates the galaxieblog.org docs Page Collections, their pages, and the homepage order, from
// tools/data/docsContent.json (exported from the local Lucee copy). Matches by alias (collections) and by
// post alias (pages), so running it again updates the same rows instead of making duplicates.
// Defaults to a dry run; pass confirm=true to apply.
// /tools/TestUtility.cfc?method=importDocsContent            (dry run)
// /tools/TestUtility.cfc?method=importDocsContent&confirm=true
// *************************************************************************************************************
remote void function importDocsContent(boolean confirm="false") output="yes" {
	requireEditSiteAccess();
	var filePath = getDirectoryFromPath(getCurrentTemplatePath()) & "../tools/data/docsContent.json";
	if (not fileExists(filePath)) {
		writeOutput("Missing #filePath#");
		return;
	}
	var docs = deserializeJSON(fileRead(filePath));
	var log = [];
	var aliasToId = {};
	var col = "";
	var page = "";
	var existing = "";
	var existingPost = "";
	var postId = 0;
	var pcObj = "";
	var newId = 0;
	var ids = [];
	var cur = "";

	// Collections
	for (existing in application.blog.pageCollections.getAllPageCollections()) {
		if (len(existing["collectionAlias"])) {
			aliasToId[existing["collectionAlias"]] = existing["pageCollectionId"];
		}
	}
	for (col in docs.collections) {
		if (structKeyExists(aliasToId, col.alias)) {
			arrayAppend(log, "collection exists: " & col.alias);
		} else {
			arrayAppend(log, "create collection: " & col.alias);
			if (arguments.confirm) {
				newId = application.blog.pageCollections.savePageCollection(title = col.title, description = col.description);
				pcObj = entityLoadByPK("PageCollection", newId);
				pcObj.setCollectionAlias(col.alias);
				entitySave(pcObj);
				ormFlush();
				aliasToId[col.alias] = newId;
			}
		}

		// Pages in this collection
		for (page in col.pages) {
			// ormExecuteQuery returns an array, so a missing post is an empty array rather than a null entity (which Lucee reads as an undefined variable).
			existingPostList = ormExecuteQuery("FROM Post WHERE PostAlias = :alias", { alias = page.postAlias });
			if (arrayLen(existingPostList)) {
				postId = existingPostList[1].getPostId();
				arrayAppend(log, "update page: " & page.title);
			} else {
				postId = 0;
				arrayAppend(log, "create page: " & page.title);
			}
			if (arguments.confirm and structKeyExists(aliasToId, col.alias)) {
				if (postId eq 0) {
					// insertNewPost returns the id of any existing post with the same title, which would overwrite a live blog post (this happened with "Promoting a Post"). Create under the unique docs alias instead; savePost below sets the real title.
					postId = application.blog.posts.insertNewPost(postType = "page", author = 1, title = page.postAlias, description = page.description);
					// insertNewPost builds the alias from the title. Set the docs alias (docs- prefixed) so it can't collide with an existing post that has the same title-based alias.
					newPostObj = entityLoadByPK("Post", postId);
					newPostObj.setPostAlias(page.postAlias);
					entitySave(newPostObj);
					ormFlush();
				}
				application.blog.posts.savePost(
					postId = postId,
					author = 1,
					postType = "page",
					title = page.title,
					description = page.description,
					post = page.body,
					released = (arrayLen(existingPostList) ? existingPostList[1].getReleased() : false),
					emailSubscriber = false,
					pageCollectionIdList = aliasToId[col.alias]
				);
				application.blog.pageCollections.setPageCollectionsForPost(postId = postId, pageCollectionIdList = aliasToId[col.alias]);
			}
		}
	}

	// Homepage order
	for (col in docs.homepageCollectionAliases) {
		if (structKeyExists(aliasToId, col)) {
			arrayAppend(ids, aliasToId[col]);
		}
	}
	cur = application.blog.pageCollections.getHomepageSettings();
	arrayAppend(log, "homepage collections: " & arrayToList(ids));
	if (arguments.confirm) {
		application.blog.pageCollections.saveHomepageSettings(
			showPages = cur.showPages,
			pageIdList = cur.pageIdList,
			showCollections = docs.homepageShowCollections,
			collectionIdList = arrayToList(ids),
			showBlogPosts = cur.showBlogPosts
		);
	}

	writeOutput("<h2>" & (arguments.confirm ? "Applied" : "Dry run (add confirm=true to apply)") & "</h2>");
	for (line in log) {
		writeOutput("<div>#line#</div>");
	}
}

	// Sets the order of the docs collections in the Docs menu. Run once after the docs import. Lower numbers appear first. Only collections that exist are changed.
	remote void function setDocsMenuOrder(boolean confirm="false") output="yes" {
		requireEditSiteAccess();
		var readingOrder = ["docs-releases-and-upgrades","docs-install-and-admin","docs-homepage-and-page-collections","docs-themes-and-grids","docs-media-maps-and-animated-heroes","docs-writing-and-editing-posts","docs-visitors-and-safety","docs-credits-and-licenses"];
		for (i = 1; i <= arrayLen(readingOrder); i++) {
			var alias = readingOrder[i];
			var found = ormExecuteQuery("FROM PageCollection WHERE CollectionAlias = :alias", { alias = alias });
			if (arrayLen(found)) {
				writeOutput("#alias# -> #i * 10#<br>");
				if (arguments.confirm) {
					found[1].setMenuOrder(i * 10);
					entitySave(found[1]);
				}
			} else {
				writeOutput("#alias# not found<br>");
			}
		}
		if (arguments.confirm) { ormFlush(); writeOutput("Saved."); }
	}

// *************************************************************************************************************
// fixDocsLinks
//
// The docs pages' "See Also" (and other) links were written with "docs-" addresses (eg. /docs-image-optimization-
// and-webp), but on galaxieblog.org some pages were saved without that prefix (eg. /media-and-maps-start-to-finish),
// so those links fall through to the blog listing or "No Entries". This checks every "docs-..." link in every
// post/page body (absolute, root-relative, or /index.cfm/ form) and:
// - leaves it alone when it already works: a Page Collection alias (collections really do use "docs-") or a
//   released, non-removed page;
// - rewrites it to the plain alias when no live page has the "docs-" alias but a live page has the same alias
//   without "docs-";
// - only reports it when the "docs-" page exists but isn't released yet (it starts working once released), or
//   when nothing matches at all.
// Only the alias inside the link is changed - the rest of the URL (domain, /index.cfm/) is kept. Defaults to a
// dry run; pass confirm=true to save. Clears the page caches after saving.
// e.g.  /tools/TestUtility.cfc?method=fixDocsLinks
//       /tools/TestUtility.cfc?method=fixDocsLinks&confirm=true
// *************************************************************************************************************
remote void function fixDocsLinks(boolean confirm="false") output="yes" {
	requireEditSiteAccess();
	// Send this as an HTML page. On Lucee a remote method's output can otherwise go out as XML, where a bare & (or
	// any other non-XML character) stops the browser rendering it ("EntityRef: expecting ';'").
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var blogId = application.BlogDbObj.getBlogId();
	var livePages = {};
	var draftPages = {};
	var collections = {};
	var row = "";
	var posts = [];
	var post = "";
	var body = "";
	var newBody = "";
	var hrefs = [];
	var href = "";
	var docsAlias = "";
	var plainAlias = "";
	var newHref = "";
	var changes = [];
	var report = [];
	var postsChanged = 0;
	var linksFixed = 0;

	// The database does the bit comparisons and hands back plain 1/0 integers, so the result reads the same on any
	// engine/driver (MySQL or SQL Server, Lucee or Adobe ColdFusion).
	var aliasRows = queryExecute("SELECT PostAlias, Title, CASE WHEN Released = 1 THEN 1 ELSE 0 END AS Released, CASE WHEN Remove = 1 THEN 1 ELSE 0 END AS Remove FROM Post WHERE BlogRef = :blogId", { blogId = blogId });
	// Live aliases keyed by title, and the original docs- addresses keyed to their titles (from the docs import file),
	// for pages whose new address isn't just the old one without docs- (2026-10-09): eg. /docs-an-installer-that-updates-itself
	// is "Updating Galaxie Blog", now at /updating-galaxie-blog.
	var liveAliasByTitle = {};
	var docsTitleByAlias = {};
	var docsContentPath = expandPath(application.baseUrl & "/tools/data/docsContent.json");
	var docsContentData = "";
	var docsCollection = "";
	var docsPage = "";
	if (fileExists(docsContentPath)) {
		try {
			docsContentData = deserializeJson(fileRead(docsContentPath, "utf-8"));
			for (docsCollection in docsContentData.COLLECTIONS) {
				for (docsPage in docsCollection.PAGES) {
					docsTitleByAlias[lCase(docsPage.POSTALIAS)] = lCase(trim(docsPage.TITLE));
				}
			}
		} catch (any cfcatch) {
			// No import file, or an older format - fall back to the alias matching below.
		}
	}
	var collectionRows = queryExecute("SELECT CollectionAlias FROM PageCollection WHERE BlogRef = :blogId", { blogId = blogId });

	// Every post/page alias, split into live (released, not removed) and not-yet-live. Released/Remove are bit
	// columns: Adobe ColdFusion returns them as 1/0, but Lucee with MySQL returns true/false - and val("true") is 0,
	// which made every page look unreleased on galaxieblog.org. bitIsTrue() handles both.
	cfloop(query="aliasRows") {
		if (len(aliasRows.PostAlias)) {
			if (bitIsTrue(aliasRows.Released) and not bitIsTrue(aliasRows.Remove)) {
				livePages[lCase(aliasRows.PostAlias)] = true;
				liveAliasByTitle[lCase(trim(aliasRows.Title))] = lCase(aliasRows.PostAlias);
			} else if (not bitIsTrue(aliasRows.Remove)) {
				draftPages[lCase(aliasRows.PostAlias)] = true;
			}
		}
	}
	cfloop(query="collectionRows") {
		if (len(collectionRows.CollectionAlias)) { collections[lCase(collectionRows.CollectionAlias)] = true; }
	}
	// Live aliases keyed by their letters/digits only, for links whose alias differs just by hyphens - eg. a link to
	// /docs-advanced-xml-post-directives-and-json-ld when the editor rebuilt the page's alias from its title as
	// advanced-xml-post-directives-and-jsonld ("JSON-LD" loses its hyphen).
	var livePagesByLetters = {};
	cfloop(collection=livePages, item="row") {
		livePagesByLetters[reReplace(row, "[^a-z0-9]", "", "all")] = row;
	}
	var lettersOnly = "";
	var targetAlias = "";

	posts = ormExecuteQuery("FROM Post WHERE BlogRef = :blogId AND Remove = 0 AND Body LIKE :pattern", { blogId = application.BlogDbObj, pattern = "%docs-%" });
	for (post in posts) {
		body = post.getBody();
		if (isNull(body) or not len(body)) { continue; }
		newBody = body;
		changes = [];
		// href="..." or href='...' whose last path segment starts with docs- (optionally with #anchor).
		hrefs = reMatchNoCase("href=[""'][^""']*/docs-[a-z0-9-]+(##[^""']*)?[""']", body);
		for (href in hrefs) {
			docsAlias = lCase(reReplaceNoCase(href, "^.*/(docs-[a-z0-9-]+)(##[^""']*)?[""']$", "\1"));
			plainAlias = mid(docsAlias, 6, len(docsAlias));
			lettersOnly = reReplace(plainAlias, "[^a-z0-9]", "", "all");
			targetAlias = "";
			if (structKeyExists(collections, docsAlias) or structKeyExists(livePages, docsAlias)) {
				continue;
			} else if (structKeyExists(livePages, plainAlias)) {
				targetAlias = plainAlias;
			} else if (structKeyExists(livePagesByLetters, lettersOnly)) {
				targetAlias = livePagesByLetters[lettersOnly];
			} else if (structKeyExists(docsTitleByAlias, docsAlias) and structKeyExists(liveAliasByTitle, docsTitleByAlias[docsAlias])) {
				// Renamed page: follow it by its title.
				targetAlias = liveAliasByTitle[docsTitleByAlias[docsAlias]];
			}
			if (len(targetAlias)) {
				newHref = reReplaceNoCase(href, "/" & docsAlias & "(##[^""']*)?([""'])$", "/" & targetAlias & "\1\2");
				// The same link can appear more than once in a body - replace every copy, list it once.
				if (newHref neq href and find(href, newBody)) {
					newBody = replace(newBody, href, newHref, "all");
					arrayAppend(changes, "/" & docsAlias & " -> /" & targetAlias);
				}
			} else if (structKeyExists(draftPages, docsAlias)) {
				// Saving a page that isn't released yet rebuilds its alias from the title (postDetail.cfm's
				// changeTitleAndLink), which drops the docs- prefix - so this link will break when the page is released.
				arrayAppend(report, post.getTitle() & ": /" & docsAlias & " - page not released yet. Releasing it will drop the docs- from its address, so run this tool again afterwards");
			} else if (structKeyExists(draftPages, plainAlias)) {
				arrayAppend(report, post.getTitle() & ": /" & docsAlias & " - page /" & plainAlias & " exists but is not released yet; release it, then run this again");
			} else {
				arrayAppend(report, post.getTitle() & ": /" & docsAlias & " - no page found with or without docs-");
			}
		}
		if (newBody neq body) {
			postsChanged = postsChanged + 1;
			linksFixed = linksFixed + arrayLen(changes);
			writeOutput("<div><strong>" & encodeForHtml(post.getTitle()) & "</strong>: " & encodeForHtml(arrayToList(changes, ", ")) & "</div>");
			if (arguments.confirm) {
				post.setBody(newBody);
				entitySave(post);
			}
		}
	}

	if (arguments.confirm and postsChanged) {
		ormFlush();
		application.blog.flushGalaxieCache('all');
	}
	writeOutput("<h2>" & (arguments.confirm ? "Saved" : "Dry run (add &amp;confirm=true to the address to save)") & ": #linksFixed# link(s) to fix in #postsChanged# post(s)</h2>");
	if (arrayLen(report)) {
		writeOutput("<h3>Not changed - needs a look (#arrayLen(report)#)</h3>");
		for (row in report) {
			writeOutput("<div>" & encodeForHtml(row) & "</div>");
		}
	}
}

// *************************************************************************************************************
// fixContentOutputIdentity (2026-10-11) - SQL Server only. The ContentOutput table (saved content templates: the
// Composite Footer, a custom Navigation Menu, pods...) was originally created by hand (see ContentOutput.cfc), and on
// gregoryalexander.com its ContentOutputId column ended up without IDENTITY, so saving a content template for the first
// time failed with "Cannot insert the value NULL into column 'ContentOutputId'" (Hibernate's native generator leaves the
// id to the database). SQL Server can't add IDENTITY to an existing column, so this rebuilds the table:
//   - a new ContentOutput with an IDENTITY id, every row copied with its existing id, then swapped in;
//   - the foreign keys from ContentOutputTheme and to ContentTemplate dropped and recreated (WITH NOCHECK, so an old
//     orphan row can't stop it);
//   - the old table kept as ContentOutput_old_noidentity, as a backup (drop it yourself once you're happy);
//   - all in one transaction: any error rolls everything back.
// Dry run by default (reports whether the id is already IDENTITY, the row count and the foreign keys); add
// &confirm=true to rebuild. Does nothing if the column is already IDENTITY.
// Usage: /tools/TestUtility.cfc?method=fixContentOutputIdentity  (then &confirm=true)
// *************************************************************************************************************
public string function buildContentOutputIdentityFixSql(string tableName="ContentOutput", string childTableName="ContentOutputTheme", string templateTableName="ContentTemplate") output="false" hint="The T-SQL batch fixContentOutputIdentity runs. Table names are parameters only so the batch can be tested against scratch copies; fixContentOutputIdentity always uses the real ones." {
	var t = arguments.tableName;
	var c = arguments.childTableName;
	var p = arguments.templateTableName;
	var cols = "ContentOutputId, PageRef, ThemeRef, ContentOutput, ContentOutputMobile, Active, LastCached, [Date], ContentTemplateRef";
	var sqlText = "";
	// The batch is built line by line with explicit CR+LF line breaks, the same text the tag version's
	// cfsavecontent captured from this CRLF file (a line break typed inside a script string loses its CR on Adobe).
	var nl = chr(13) & chr(10);
	sqlText = nl
		& "SET XACT_ABORT ON;" & nl
		& "BEGIN TRY" & nl
		& "	BEGIN TRANSACTION;" & nl
		& "	DECLARE @dropFks NVARCHAR(MAX) = N'';" & nl
		& "	SELECT @dropFks = @dropFks + N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(parent_object_id)) + N'.' + QUOTENAME(OBJECT_NAME(parent_object_id)) + N' DROP CONSTRAINT ' + QUOTENAME(name) + N'; '" & nl
		& "	FROM sys.foreign_keys WHERE referenced_object_id = OBJECT_ID(N'dbo.#t#') OR parent_object_id = OBJECT_ID(N'dbo.#t#');" & nl
		& "	EXEC sp_executesql @dropFks;" & nl
		& "	CREATE TABLE dbo.#t#_identityfix (" & nl
		& "		ContentOutputId INT IDENTITY(1,1) NOT NULL PRIMARY KEY," & nl
		& "		PageRef INT NULL," & nl
		& "		ThemeRef INT NULL," & nl
		& "		ContentOutput VARCHAR(MAX) NULL," & nl
		& "		ContentOutputMobile VARCHAR(MAX) NULL," & nl
		& "		Active BIT NULL," & nl
		& "		LastCached DATE NULL," & nl
		& "		[Date] DATETIME2 NULL," & nl
		& "		ContentTemplateRef INT NULL" & nl
		& "	);" & nl
		& "	SET IDENTITY_INSERT dbo.#t#_identityfix ON;" & nl
		& "	INSERT INTO dbo.#t#_identityfix (#cols#) SELECT #cols# FROM dbo.#t#;" & nl
		& "	SET IDENTITY_INSERT dbo.#t#_identityfix OFF;" & nl
		& "	EXEC sp_rename N'dbo.#t#', N'#t#_old_noidentity';" & nl
		& "	EXEC sp_rename N'dbo.#t#_identityfix', N'#t#';" & nl
		& "	IF OBJECT_ID(N'dbo.#c#') IS NOT NULL" & nl
		& "		ALTER TABLE dbo.#c# WITH NOCHECK ADD CONSTRAINT FK_#c#_#t#Ref FOREIGN KEY (ContentOutputRef) REFERENCES dbo.#t#(ContentOutputId);" & nl
		& "	IF OBJECT_ID(N'dbo.#p#') IS NOT NULL" & nl
		& "		ALTER TABLE dbo.#t# WITH NOCHECK ADD CONSTRAINT FK_#t#_#p#Ref FOREIGN KEY (ContentTemplateRef) REFERENCES dbo.#p#(ContentTemplateId);" & nl
		& "	COMMIT TRANSACTION;" & nl
		& "END TRY" & nl
		& "BEGIN CATCH" & nl
		& "	IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;" & nl
		& "	THROW;" & nl
		& "END CATCH;" & nl;
	return sqlText;
}

remote void function fixContentOutputIdentity(boolean confirm="false") output="yes" {
	requireEditSiteAccess();
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var status = "";
	var fks = "";
	var rowCount = "";
	try {
		status = queryExecute("SELECT c.is_identity FROM sys.columns c WHERE c.object_id = OBJECT_ID(N'dbo.ContentOutput') AND c.name = 'ContentOutputId'", {}, { datasource: application.dsn });
	} catch (any cfcatch) {
		writeOutput("<h2>Not run</h2><p>This tool only works on SQL Server (" & encodeForHtml(cfcatch.message) & ").</p>");
		return;
	}
	if (not status.recordCount) {
		writeOutput("<h2>Not run</h2><p>Couldn't find dbo.ContentOutput.ContentOutputId.</p>");
		return;
	}
	rowCount = queryExecute("SELECT COUNT(*) AS n FROM dbo.ContentOutput", {}, { datasource: application.dsn }).n;
	fks = queryExecute("SELECT name, OBJECT_NAME(parent_object_id) AS child, OBJECT_NAME(referenced_object_id) AS parent FROM sys.foreign_keys WHERE referenced_object_id = OBJECT_ID(N'dbo.ContentOutput') OR parent_object_id = OBJECT_ID(N'dbo.ContentOutput')", {}, { datasource: application.dsn });
	writeOutput("<h2>ContentOutput.ContentOutputId is ");
	if (status.is_identity) { writeOutput("already"); }
	if (not status.is_identity) { writeOutput("NOT"); }
	writeOutput(" IDENTITY - #rowCount# row(s)</h2>");
	writeOutput("<p>Foreign keys: ");
	cfloop(query="fks") {
		writeOutput(encodeForHtml(fks.name) & " (" & encodeForHtml(fks.child) & " -> " & encodeForHtml(fks.parent) & "); ");
	}
	if (not fks.recordCount) { writeOutput("none"); }
	writeOutput("</p>");
	if (status.is_identity) {
		writeOutput("<p>Nothing to do.</p>");
		return;
	}
	if (not arguments.confirm) {
		writeOutput("<p>Dry run (add &amp;confirm=true to the address to rebuild the table). The old table will be kept as ContentOutput_old_noidentity.</p>");
		return;
	}
	queryExecute(buildContentOutputIdentityFixSql(), {}, { datasource: application.dsn });
	status = queryExecute("SELECT c.is_identity FROM sys.columns c WHERE c.object_id = OBJECT_ID(N'dbo.ContentOutput') AND c.name = 'ContentOutputId'", {}, { datasource: application.dsn });
	var newCount = queryExecute("SELECT COUNT(*) AS n FROM dbo.ContentOutput", {}, { datasource: application.dsn }).n;
	writeOutput("<h2>Rebuilt: ContentOutputId is now ");
	if (not status.is_identity) { writeOutput("STILL NOT"); }
	writeOutput(" IDENTITY - #newCount# of #rowCount# row(s) copied</h2>");
	writeOutput("<p>The old table is kept as ContentOutput_old_noidentity. Restart the ORM next (?reloadOrm=1 while logged in), then save the footer again.</p>");
}

// *************************************************************************************************************
// inspectContentOutput (2026-10-11) - read only. Shows why a saved content template (Composite Footer, Navigation Menu,
// a pod...) does or doesn't show on the site: the ContentTemplate row(s) with that name, whether each is linked to page 2
// in PageContentTemplate (getContentOutputByContentTemplate joins through it), every ContentOutput row for the template,
// and what getContentOutputData actually returns for desktop and mobile.
// Usage: /tools/TestUtility.cfc?method=inspectContentOutput&contentTemplate=compositeFooter
// *************************************************************************************************************
remote void function inspectContentOutput(string contentTemplate="compositeFooter") output="yes" {
	requireEditSiteAccess();
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var ds = { datasource: application.dsn };
	var templates = queryExecute("SELECT ContentTemplateId, ContentTemplateName, Active FROM ContentTemplate WHERE ContentTemplateName = :n", { n: arguments.contentTemplate }, ds);
	var links = queryExecute("SELECT PageRef, ContentTemplateRef FROM PageContentTemplate WHERE ContentTemplateRef IN (SELECT ContentTemplateId FROM ContentTemplate WHERE ContentTemplateName = :n)", { n: arguments.contentTemplate }, ds);
	var outputs = queryExecute("SELECT ContentOutputId, ContentTemplateRef, PageRef, ThemeRef, Active, [Date], LEN(ContentOutput) AS DesktopLength, LEN(ContentOutputMobile) AS MobileLength, SUBSTRING(ContentOutput, 1, 120) AS DesktopStart FROM ContentOutput WHERE ContentTemplateRef IN (SELECT ContentTemplateId FROM ContentTemplate WHERE ContentTemplateName = :n) ORDER BY ContentOutputId", { n: arguments.contentTemplate }, ds);
	var viaOrm = application.blog.themes.getContentOutputByContentTemplate(pageId=2, contentTemplate=arguments.contentTemplate);
	var desktop = application.blog.themes.getContentOutputData(contentTemplate=arguments.contentTemplate, isMobile=false);
	var mobile = application.blog.themes.getContentOutputData(contentTemplate=arguments.contentTemplate, isMobile=true);
	var i = "";
	writeOutput("<h2>" & encodeForHtml(arguments.contentTemplate) & "</h2>");
	writeOutput("<p><b>ContentTemplate rows:</b> ");
	cfloop(query="templates") {
		writeOutput("id #templates.ContentTemplateId# (active #templates.Active#); ");
	}
	if (not templates.recordCount) { writeOutput("none"); }
	writeOutput("</p>");
	writeOutput("<p><b>PageContentTemplate links:</b> ");
	cfloop(query="links") {
		writeOutput("page #links.PageRef# -> template #links.ContentTemplateRef#; ");
	}
	if (not links.recordCount) { writeOutput("none (so the lookup, which joins through page 2, finds nothing)"); }
	writeOutput("</p>");
	writeOutput("<p><b>ContentOutput rows:</b></p>");
	writeOutput("<table border=""1"" cellpadding=""4""><tr><th>id</th><th>template</th><th>page</th><th>theme</th><th>active</th><th>date</th><th>desktop length</th><th>mobile length</th><th>desktop starts with</th></tr>");
	cfloop(query="outputs") {
		writeOutput("<tr><td>#outputs.ContentOutputId#</td><td>#outputs.ContentTemplateRef#</td><td>#outputs.PageRef#</td><td>#outputs.ThemeRef#</td><td>#outputs.Active#</td><td>#outputs.Date#</td><td>#outputs.DesktopLength#</td><td>#outputs.MobileLength#</td><td>" & encodeForHtml(outputs.DesktopStart) & "</td></tr>");
	}
	writeOutput("</table>");
	writeOutput("<p><b>getContentOutputByContentTemplate(page 2) returned #arrayLen(viaOrm)# row(s), in this order:</b> ");
	for (i = 1; i <= arrayLen(viaOrm); i++) {
		writeOutput("ContentOutputId " & viaOrm[i]["ContentOutputId"] & " (theme " & (structKeyExists(viaOrm[i], "ContentOutputThemeId") ? viaOrm[i]["ContentOutputThemeId"] : "null") & "); ");
	}
	writeOutput("</p>");
	writeOutput("<p><b>getContentOutputData:</b> desktop #len(desktop)# characters, mobile #len(mobile)# characters. The site uses the first row in that list.</p>");
}

// *************************************************************************************************************
// migrateMenuFor48 (2026-10-10) - one-time move to the 4.8 top menu, for a site that already has content. Run it
// after uploading the 4.8 menu files and restarting the ORM (so the MenuLink table and the new columns exist).
// Dry run by default; add &confirm=true to save. Safe to run more than once - it only fills in what is missing:
//   1. Menu links: if there are none yet, copies the old single "parent site" link from Blog Settings, plus the link
//      the old menu hard-coded on this site (galaxieblog.org -> Gregory's Blog, gregoryalexander.com -> Galaxie Blog
//      Documentation), so the Menu dropdown looks the same as before.
//   2. Collections: ticks Show in Menu on every collection whose address starts with "docs-", which the old menu
//      listed automatically.
//   3. Label: names the collections menu "Docs" when those docs- collections exist and no name has been set.
// Usage: /tools/TestUtility.cfc?method=migrateMenuFor48  (then &confirm=true)
// *************************************************************************************************************
remote void function migrateMenuFor48(boolean confirm="false") output="yes" {
	requireEditSiteAccess();
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var blogId = application.BlogDbObj.getBlogId();
	var actions = [];
	var newLinks = [];
	var existingLinkCount = arrayLen(ormExecuteQuery("FROM MenuLink WHERE BlogRef = :blogId", { blogId = blogId }));
	var parentName = isNull(application.BlogDbObj.getBlogParentSiteName()) ? "" : trim(application.BlogDbObj.getBlogParentSiteName());
	var parentLink = isNull(application.BlogDbObj.getBlogParentSiteUrl()) ? "" : trim(application.BlogDbObj.getBlogParentSiteUrl());
	var docsCollections = ormExecuteQuery("FROM PageCollection WHERE BlogRef = :blogRef AND CollectionAlias LIKE 'docs-%'", { blogRef = application.BlogDbObj });
	var oneCollection = "";
	var oneLink = "";
	var position = 0;
	var newMenuLink = "";
	var savedLabel = isNull(application.BlogOptionDbObj.getCollectionsMenuLabel()) ? "" : trim(application.BlogOptionDbObj.getCollectionsMenuLabel());
	var freshBlogOption = "";

	// 1. Menu links
	if (existingLinkCount eq 0) {
		if (len(parentName) and len(parentLink)) {
			arrayAppend(newLinks, { label: parentName, linkUrl: parentLink, newWindow: false });
		}
		if (cgi.http_host contains "galaxieblog.org") {
			arrayAppend(newLinks, { label: "Gregory's Blog", linkUrl: "https://gregoryalexander.com/blog/", newWindow: false });
		} else if (cgi.http_host contains "gregoryalexander.com") {
			arrayAppend(newLinks, { label: "Galaxie Blog Documentation", linkUrl: "https://galaxieblog.org/", newWindow: false });
		}
		for (oneLink in newLinks) {
			arrayAppend(actions, "Add Menu link: " & oneLink.label & " -> " & oneLink.linkUrl);
		}
	} else {
		arrayAppend(actions, "Menu links: " & existingLinkCount & " already saved - left as they are.");
	}

	// 2. Collections
	for (oneCollection in docsCollections) {
		if (isNull(oneCollection.getShowInMenu()) or not oneCollection.getShowInMenu()) {
			arrayAppend(actions, "Show in menu: " & oneCollection.getTitle());
		}
	}

	// 3. Label
	if (arrayLen(docsCollections) and not len(savedLabel)) {
		arrayAppend(actions, "Name the collections menu ""Docs""");
	}

	if (arguments.confirm) {
		transaction {
			for (oneLink in newLinks) {
				position = position + 1;
				newMenuLink = entityNew("MenuLink");
				newMenuLink.setBlogRef(blogId);
				newMenuLink.setLabel(oneLink.label);
				newMenuLink.setLinkUrl(oneLink.linkUrl);
				newMenuLink.setNewWindow(oneLink.newWindow);
				newMenuLink.setSortOrder(position);
				newMenuLink.setDate(now());
				entitySave(newMenuLink);
			}
			for (oneCollection in docsCollections) {
				if (isNull(oneCollection.getShowInMenu()) or not oneCollection.getShowInMenu()) {
					oneCollection.setShowInMenu(true);
					entitySave(oneCollection);
				}
			}
			if (arrayLen(docsCollections) and not len(savedLabel)) {
				freshBlogOption = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
				freshBlogOption.setCollectionsMenuLabel("Docs");
				entitySave(freshBlogOption);
			}
		}
		application.BlogOptionDbObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
		application.blog.flushGalaxieCache('menu');
	}

	writeOutput("<h2>" & (arguments.confirm ? "Saved" : "Dry run (add &amp;confirm=true to the address to save)") & ": #arrayLen(actions)# change(s)</h2>");
	for (oneLink in actions) {
		writeOutput("<div>" & encodeForHtml(oneLink) & "</div>");
	}
}

// *************************************************************************************************************
// listUnreleasedPages
//
// Read-only - lists every Page (not blog post) that exists but isn't released yet (and isn't removed), grouped by
// the Page Collection(s) it belongs to, with its current address and last-changed date - so the docs pages still
// waiting to be released can be seen at a glance instead of opening each one. Pages in no collection are listed
// under "Not in any collection".
// e.g.  /tools/TestUtility.cfc?method=listUnreleasedPages
// *************************************************************************************************************
remote void function listUnreleasedPages() output="yes" {
	requireEditSiteAccess();
	// Send this as an HTML page - see fixDocsLinks for why (Lucee can send a remote method's output as XML).
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var blogId = application.BlogDbObj.getBlogId();
	// The database does the bit comparisons (CASE ... THEN 1 ELSE 0) so this reads the same on any engine/driver.
	var pages = queryExecute("
		SELECT p.PostId, p.Title, p.PostAlias, p.DatePosted,
			COALESCE(pc.Title, '') AS CollectionTitle
		FROM Post p
		LEFT JOIN PageCollectionMemberLookup pcm ON pcm.PostRef = p.PostId
		LEFT JOIN PageCollection pc ON pc.PageCollectionId = pcm.PageCollectionRef
		WHERE p.BlogRef = :blogId
			AND (CASE WHEN p.IsPage = 1 THEN 1 ELSE 0 END) = 1
			AND (CASE WHEN p.Released = 1 THEN 1 ELSE 0 END) = 0
			AND (CASE WHEN p.Remove = 1 THEN 1 ELSE 0 END) = 0
		ORDER BY CASE WHEN pc.Title IS NULL THEN 1 ELSE 0 END, pc.Title, p.Title
	", { blogId = blogId });
	var uniquePages = {};
	var lastGroup = "##none##";
	var thisGroup = "";
	cfloop(query="pages") { uniquePages[pages.PostId] = true; }
	writeOutput("<h2>#structCount(uniquePages)# page(s) not released yet</h2>");
	writeOutput("<p>A page in more than one collection is listed under each. Releasing a page rebuilds its address from its title" & chr(13) & chr(10) & "	(dropping any ""docs-"" prefix), so run fixDocsLinks again after releasing.</p>");
	cfloop(query="pages") {
		thisGroup = len(pages.CollectionTitle) ? pages.CollectionTitle : "Not in any collection";
		if (thisGroup neq lastGroup) {
			if (lastGroup neq "##none##") { writeOutput("</ol>"); }
			writeOutput("<h3>" & encodeForHtml(thisGroup) & "</h3><ol>");
			lastGroup = thisGroup;
		}
		writeOutput("<li>" & encodeForHtml(pages.Title) & " &nbsp; <small>/" & encodeForHtml(pages.PostAlias));
		if (isDate(pages.DatePosted)) { writeOutput(" &middot; " & dateFormat(pages.DatePosted, "mmm d, yyyy")); }
		writeOutput("</small></li>");
	}
	if (pages.recordCount) { writeOutput("</ol>"); } else { writeOutput("<p>Every page is released.</p>"); }
}

// *************************************************************************************************************
// exportDocsContent (2026-10-12) - read-only. Downloads every Page Collection and its pages, with each page's body exactly
// as it is stored in the database, as a JSON file in the same format as tools/data/docsContent.json (the file
// importDocsContent reads), plus each page's POSTID and RELEASED. Use it:
//   - after editing the docs on galaxieblog.org, to refresh tools/data/docsContent.json so a new install's docs match
//     the live site (do NOT run importDocsContent on galaxieblog.org afterwards - the live site is already the source);
//   - before writing find/replace edits for applyDocsEdits, so the "find" text matches the stored HTML exactly (the
//     rendered page differs from the stored body).
// Pages are listed in each collection's own order (SortOrder, then title). Nothing is changed.
// Usage: /tools/TestUtility.cfc?method=exportDocsContent   (downloads docsContent-export-yyyy-mm-dd.json)
//        add &view=true to show it in the browser instead of downloading it.
// *************************************************************************************************************
remote void function exportDocsContent(boolean view="false") output="yes" {
	requireEditSiteAccess();
	var blogId = application.BlogDbObj.getBlogId();
	var collectionRows = queryExecute("SELECT PageCollectionId, Title, CollectionAlias, Description FROM PageCollection WHERE BlogRef = :blogId ORDER BY COALESCE(MenuOrder, 0), Title", { blogId = blogId });
	var memberRows = "";
	var collections = [];
	var aliasById = {};
	var homepageAliases = [];
	var pages = [];
	var post = "";
	var body = "";
	var description = "";
	var settings = "";
	var collectionId = "";
	var pageCount = 0;
	var json = "";

	cfloop(query="collectionRows") {
		aliasById[collectionRows.PageCollectionId] = collectionRows.CollectionAlias;
		memberRows = queryExecute("
			SELECT pcm.PostRef
			FROM PageCollectionMemberLookup pcm
			INNER JOIN Post p ON p.PostId = pcm.PostRef
			WHERE pcm.PageCollectionRef = :collectionId
				AND (CASE WHEN p.Remove = 1 THEN 1 ELSE 0 END) = 0
			ORDER BY COALESCE(pcm.SortOrder, 0), p.Title
		", { collectionId = collectionRows.PageCollectionId });
		pages = [];
		cfloop(query="memberRows") {
			// The body comes from the entity, not the query: a long text column can come back truncated or as a CLOB
			// object from a plain query, depending on the datasource settings.
			post = entityLoadByPK("Post", memberRows.PostRef);
			if (isNull(post)) { continue; }
			body = post.getBody();
			description = post.getDescription();
			arrayAppend(pages, [
				"TITLE": post.getTitle(),
				"POSTALIAS": post.getPostAlias(),
				"DESCRIPTION": isNull(description) ? "" : description,
				"BODY": isNull(body) ? "" : body,
				"POSTID": post.getPostId(),
				"RELEASED": bitIsTrue(post.getReleased())
			]);
			pageCount = pageCount + 1;
		}
		arrayAppend(collections, [
			"TITLE": collectionRows.Title,
			"ALIAS": collectionRows.CollectionAlias,
			"DESCRIPTION": collectionRows.Description,
			"PAGES": pages
		]);
	}

	settings = application.blog.pageCollections.getHomepageSettings();
	for (collectionId in listToArray(settings.collectionIdList)) {
		if (structKeyExists(aliasById, collectionId)) { arrayAppend(homepageAliases, aliasById[collectionId]); }
	}

	// Ordered structs ([ "key": value ] literals) keep the keys in this order and in upper case, matching docsContent.json.
	json = serializeJSON([
		"HOMEPAGECOLLECTIONALIASES": homepageAliases,
		"HOMEPAGESHOWCOLLECTIONS": bitIsTrue(settings.showCollections),
		"COLLECTIONS": collections,
		"EXPORTED": dateFormat(now(), "yyyy-mm-dd") & " " & timeFormat(now(), "HH:mm") & " from " & cgi.server_name & " (" & arrayLen(collections) & " collections, " & pageCount & " pages)"
	]);
	if (not arguments.view) {
		cfheader(name="Content-Disposition", value="attachment; filename=docsContent-export-#dateFormat(now(), 'yyyy-mm-dd')#.json");
	}
	cfcontent(type="application/json; charset=utf-8", reset="true");
	writeOutput(json);
	abort;
}

// *************************************************************************************************************
// applyDocsEdits (2026-10-12) - applies a list of documentation changes to the docs pages in one go, instead of opening
// each page in the editor. The list is tools/data/docsEdits.json:
//   ALLPAGES  - find/replace pairs applied to every page and post that contains the text (eg. a link's text);
//   PAGES     - per page (by POSTALIAS): find/replace EDITS, and an optional NEWTITLE and NEWDESCRIPTION. The address
//               (alias) is never changed, so links to the page keep working;
//   COLLECTIONS - page collections to rename (2026-10-21): COLLECTIONALIAS (or OLDTITLE) and NEWTITLE. The address stays;
//   NEWPAGES  - pages to create, as drafts (not released), in the collection named by COLLECTIONALIAS (or, when no
//               collection has that address, by COLLECTIONTITLE). A page whose
//               alias already exists is left alone, so your own changes to it are never overwritten.
// Each FIND must match the stored HTML exactly (get it with exportDocsContent). For every edit the dry run says:
//   will change          - the text was found once (ALLPAGES: anywhere) and will be replaced;
//   already done         - the replacement is already in the page, so it is skipped (running this twice is safe);
//   NOT FOUND / FOUND n TIMES - the page was edited since the list was written; nothing is changed for that edit,
//                          the other edits still apply. Make that change by hand, or fix the list and run again.
// Dry run by default (shows every change); add &confirm=true to save. Saving clears the page caches.
// Usage: /tools/TestUtility.cfc?method=applyDocsEdits            (dry run)
//        /tools/TestUtility.cfc?method=applyDocsEdits&confirm=true
// *************************************************************************************************************
remote void function applyDocsEdits(boolean confirm="false") output="yes" {
	requireEditSiteAccess();
	// Send this as an HTML page - see fixDocsLinks for why (Lucee can send a remote method's output as XML).
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var filePath = getDirectoryFromPath(getCurrentTemplatePath()) & "../tools/data/docsEdits.json";
	if (not fileExists(filePath)) {
		writeOutput("Missing " & encodeForHtml(filePath));
		return;
	}
	var docsEditList = deserializeJSON(fileRead(filePath, "utf-8"));
	var blogId = application.BlogDbObj.getBlogId();
	// Every changed post, keyed by id: the entity, its body as it is now and as it was, and what changed. Page edits and
	// ALLPAGES edits can touch the same post, so both work on this one copy and each post is saved once.
	var work = {};
	var warnings = [];
	var pageEntry = "";
	var edit = "";
	var found = "";
	var post = "";
	var key = "";
	var item = "";
	var result = "";
	var editNumber = 0;
	var postsChanged = 0;
	var editsMade = 0;
	var created = 0;
	var newPage = "";
	var collectionList = "";
	var newPostId = 0;
	var newPostObj = "";

	// Page edits
	for (pageEntry in (structKeyExists(docsEditList, 'PAGES') ? docsEditList.PAGES : [])) {
		found = ormExecuteQuery("FROM Post WHERE BlogRef = :blog AND PostAlias = :alias AND Remove = 0", { blog = application.BlogDbObj, alias = pageEntry.POSTALIAS });
		if (not arrayLen(found)) {
			arrayAppend(warnings, "/" & pageEntry.POSTALIAS & ": no page with this address - all of its edits skipped");
			continue;
		}
		item = docsEditsWorkItem(work, found[1]);
		if (structKeyExists(pageEntry, "NEWTITLE") and len(pageEntry.NEWTITLE)) {
			if (item.post.getTitle() eq pageEntry.NEWTITLE) {
				arrayAppend(item.changes, { status = "already done", note = "title", find = "", replace = pageEntry.NEWTITLE });
			} else {
				item.newTitle = pageEntry.NEWTITLE;
				arrayAppend(item.changes, { status = "will change", note = "title", find = item.post.getTitle(), replace = pageEntry.NEWTITLE });
			}
		}
		if (structKeyExists(pageEntry, "NEWDESCRIPTION") and len(pageEntry.NEWDESCRIPTION)) {
			if ((isNull(item.post.getDescription()) ? "" : item.post.getDescription()) eq pageEntry.NEWDESCRIPTION) {
				arrayAppend(item.changes, { status = "already done", note = "description", find = "", replace = pageEntry.NEWDESCRIPTION });
			} else {
				item.newDescription = pageEntry.NEWDESCRIPTION;
				arrayAppend(item.changes, { status = "will change", note = "description", find = (isNull(item.post.getDescription()) ? "" : item.post.getDescription()), replace = pageEntry.NEWDESCRIPTION });
			}
		}
		editNumber = 0;
		for (edit in pageEntry.EDITS) {
			editNumber = editNumber + 1;
			result = docsEditsApplyOne(item, edit, true);
			if (result neq "will change" and result neq "already done") {
				arrayAppend(warnings, item.post.getTitle() & ", edit " & editNumber & ": " & result);
			}
		}
	}

	// Edits for every page that contains the text
	for (edit in (structKeyExists(docsEditList, 'ALLPAGES') ? docsEditList.ALLPAGES : [])) {
		found = ormExecuteQuery("FROM Post WHERE BlogRef = :blog AND Remove = 0 AND Body LIKE :pattern", { blog = application.BlogDbObj, pattern = "%" & edit.FIND & "%" });
		for (post in found) {
			item = docsEditsWorkItem(work, post);
			docsEditsApplyOne(item, edit, false);
		}
	}

	// Report, and save
	writeOutput("<h2>" & (arguments.confirm ? "Saved" : "Dry run (add &amp;confirm=true to the address to save)") & "</h2>");

	// Collections to rename (2026-10-21): COLLECTIONS [{ COLLECTIONALIAS, OLDTITLE, NEWTITLE }]. Found by its address, or by its
	// old title; only the title changes, so the collection's address and every link to it keep working.
	for (var collectionEntry in (structKeyExists(docsEditList, 'COLLECTIONS') ? docsEditList.COLLECTIONS : [])) {
		collectionList = ormExecuteQuery("FROM PageCollection WHERE BlogRef = :blog AND CollectionAlias = :alias", { blog = application.BlogDbObj, alias = local.collectionEntry.COLLECTIONALIAS ?: "" });
		if (not arrayLen(collectionList) and len(local.collectionEntry.OLDTITLE ?: "")) {
			collectionList = ormExecuteQuery("FROM PageCollection WHERE BlogRef = :blog AND lower(Title) = :title", { blog = application.BlogDbObj, title = lCase(trim(local.collectionEntry.OLDTITLE)) });
		}
		if (not arrayLen(collectionList)) {
			arrayAppend(warnings, "Rename to " & local.collectionEntry.NEWTITLE & ": no collection /" & (local.collectionEntry.COLLECTIONALIAS ?: "") & " or titled """ & (local.collectionEntry.OLDTITLE ?: "") & """ - not renamed");
			continue;
		}
		writeOutput("<h3>Collection: " & encodeForHtml(collectionList[1].getTitle()) & " <small>/" & encodeForHtml(collectionList[1].getCollectionAlias()) & "</small></h3>");
		if (collectionList[1].getTitle() eq local.collectionEntry.NEWTITLE) {
			writeOutput("<div><b>already done</b> - title</div>");
		} else {
			writeOutput("<div><b>" & (arguments.confirm ? "renamed" : "will be renamed") & "</b> to " & encodeForHtml(local.collectionEntry.NEWTITLE) & "</div>");
			editsMade = editsMade + 1;
			if (arguments.confirm) {
				collectionList[1].setTitle(left(local.collectionEntry.NEWTITLE, 250));
				entitySave(collectionList[1]);
				postsChanged = postsChanged + 1;
			}
		}
	}
	cfloop(collection=work, item="key") {
		item = work[key];
		if (item.body neq item.originalBody or len(item.newTitle) or len(item.newDescription)) {
			postsChanged = postsChanged + 1;
			if (arguments.confirm) {
				item.post.setBody(item.body);
				if (len(item.newTitle)) { item.post.setTitle(item.newTitle); }
				if (len(item.newDescription)) { item.post.setDescription(item.newDescription); }
				entitySave(item.post);
			}
		}
		writeOutput("<h3>" & encodeForHtml(item.post.getTitle()) & " <small>/" & encodeForHtml(item.post.getPostAlias()) & "</small></h3>");
		for (edit in item.changes) {
			if (edit.status eq "will change") { editsMade = editsMade + 1; }
			writeOutput("<details>");
			writeOutput("<summary><b>" & encodeForHtml(edit.status eq "will change" and arguments.confirm ? "changed" : edit.status) & "</b>");
			if (len(edit.note)) { writeOutput(" - " & encodeForHtml(edit.note)); }
			writeOutput("</summary>");
			if (len(edit.find)) { writeOutput("<div>Before:</div><pre style=""white-space: pre-wrap;"">" & encodeForHtml(edit.find) & "</pre>"); }
			writeOutput("<div>After:</div><pre style=""white-space: pre-wrap;"">" & encodeForHtml(edit.replace) & "</pre>");
			writeOutput("</details>");
		}
	}

	// New pages, created as drafts
	for (newPage in (structKeyExists(docsEditList, 'NEWPAGES') ? docsEditList.NEWPAGES : [])) {
		found = ormExecuteQuery("FROM Post WHERE BlogRef = :blog AND PostAlias = :alias", { blog = application.BlogDbObj, alias = newPage.POSTALIAS });
		collectionList = ormExecuteQuery("FROM PageCollection WHERE BlogRef = :blog AND CollectionAlias = :alias", { blog = application.BlogDbObj, alias = newPage.COLLECTIONALIAS });
		// Or by its title (2026-10-18): a collection's address is made from its title when it's first saved and isn't shown
		// anywhere, so a list can name the collection by COLLECTIONTITLE too.
		if (not arrayLen(collectionList) and structKeyExists(newPage, "COLLECTIONTITLE") and len(newPage.COLLECTIONTITLE)) {
			collectionList = ormExecuteQuery("FROM PageCollection WHERE BlogRef = :blog AND lower(Title) = :title", { blog = application.BlogDbObj, title = lCase(trim(newPage.COLLECTIONTITLE)) });
			// A collection this same list renames (COLLECTIONS) still has its old title in a dry run (2026-10-21).
			for (var renamed in (structKeyExists(docsEditList, 'COLLECTIONS') ? docsEditList.COLLECTIONS : [])) {
				if (not arrayLen(collectionList) and (local.renamed.NEWTITLE ?: "") eq newPage.COLLECTIONTITLE and len(local.renamed.OLDTITLE ?: "")) {
					collectionList = ormExecuteQuery("FROM PageCollection WHERE BlogRef = :blog AND lower(Title) = :title", { blog = application.BlogDbObj, title = lCase(trim(local.renamed.OLDTITLE)) });
				}
			}
		}
		writeOutput("<h3>New page: " & encodeForHtml(newPage.TITLE) & " <small>/" & encodeForHtml(newPage.POSTALIAS) & "</small></h3>");
		if (arrayLen(found)) {
			writeOutput("<div><b>already exists</b> - left alone</div>");
			continue;
		}
		if (not arrayLen(collectionList)) {
			arrayAppend(warnings, "New page " & newPage.TITLE & ": no collection /" & newPage.COLLECTIONALIAS & (structKeyExists(newPage, "COLLECTIONTITLE") ? " or titled """ & newPage.COLLECTIONTITLE & """" : "") & " - not created");
			continue;
		}
		writeOutput("<details>");
		writeOutput("<summary><b>" & (arguments.confirm ? "created as a draft" : "will be created as a draft") & "</b> in " & encodeForHtml(collectionList[1].getTitle()) & "</summary>");
		writeOutput("<pre style=""white-space: pre-wrap;"">" & encodeForHtml(newPage.BODY) & "</pre>");
		writeOutput("</details>");
		if (arguments.confirm) {
			// The same steps as importDocsContent: create it under its unique alias (insertNewPost returns the id of any
			// existing post with the same title, which would overwrite it), set the alias, then save the real content.
			newPostId = application.blog.posts.insertNewPost(postType = "page", author = 1, title = newPage.POSTALIAS, description = newPage.DESCRIPTION);
			newPostObj = entityLoadByPK("Post", newPostId);
			newPostObj.setPostAlias(newPage.POSTALIAS);
			entitySave(newPostObj);
			ormFlush();
			application.blog.posts.savePost(
				postId = newPostId,
				author = 1,
				postType = "page",
				title = newPage.TITLE,
				description = newPage.DESCRIPTION,
				post = newPage.BODY,
				released = false,
				emailSubscriber = false,
				pageCollectionIdList = collectionList[1].getPageCollectionId()
			);
			application.blog.pageCollections.setPageCollectionsForPost(postId = newPostId, pageCollectionIdList = collectionList[1].getPageCollectionId());
		}
		created = created + 1;
	}

	if (arguments.confirm and (postsChanged or created)) {
		ormFlush();
		application.blog.flushGalaxieCache('all');
	}
	writeOutput("<h2>#editsMade# change(s) in #postsChanged# page(s)" & (created ? ", " & created & " new draft page(s)" : "") & (arguments.confirm ? " saved, caches cleared" : "") & "</h2>");
	if (arrayLen(warnings)) {
		writeOutput("<h3>Not changed - needs a look (#arrayLen(warnings)#)</h3>");
		for (item in warnings) {
			writeOutput("<div>" & encodeForHtml(item) & "</div>");
		}
		// A new page's collection wasn't found (2026-10-18): list them all, so the right title or address can be copied.
		if (arrayToList(warnings, chr(10)) contains ": no collection /") {
			writeOutput("<h3>The page collections on this blog</h3>");
			for (item in ormExecuteQuery('FROM PageCollection WHERE BlogRef = :blog ORDER BY Title', { blog = application.BlogDbObj })) {
				writeOutput('<div>"' & encodeForHtml(item.getTitle()) & '" - /' & encodeForHtml(item.getCollectionAlias()) & '</div>');
			}
		}
	} else {
		writeOutput("<p>Every edit matched.</p>");
	}
}

// *************************************************************************************************************
// applyPostCleanup (2026-10-18) - removes blog posts in bulk, each with an optional redirect, and sets page collection
// descriptions. Made to retire galaxieblog.org's old how-to posts once the Docs page collections replaced them.
// Reads tools/data/postCleanup.json:
//   { "POSTS": [ { "POSTALIAS": "galaxie-blog-options", "REDIRECTURL": "https://galaxieblog.org/settings-and-options-explained" }, ... ],
//     "COLLECTIONS": [ { "TITLE": "Install and Admin", "DESCRIPTION": "..." }, ... ] }
// A post is removed exactly the way the post editor removes it: Remove is set, and RedirectUrl/RedirectType (301,
// permanent) when a REDIRECTURL is given, so the old address sends visitors to the new one (getPost.cfm). Nothing is
// deleted - deleting a post would delete its redirect too. Only blog posts are touched, never pages, and a post that is
// already removed is left alone, so running this twice is safe. Collections are found by their title.
// Dry run by default (shows every change); add &confirm=true to save. Saving clears the caches.
// Usage: /tools/TestUtility.cfc?method=applyPostCleanup            (dry run)
//        /tools/TestUtility.cfc?method=applyPostCleanup&confirm=true
// *************************************************************************************************************
remote void function applyPostCleanup(boolean confirm="false") output="yes" {
	requireEditSiteAccess();
	// Send this as an HTML page - see fixDocsLinks for why (Lucee can send a remote method's output as XML).
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var filePath = getDirectoryFromPath(getCurrentTemplatePath()) & "../tools/data/postCleanup.json";
	var cleanup = "";
	var entry = "";
	var found = "";
	var post = "";
	var redirectUrl = "";
	var collection = "";
	var warnings = [];
	var removed = 0;
	var described = 0;
	var item = "";
	if (not fileExists(filePath)) {
		writeOutput("Missing " & encodeForHtml(filePath));
		return;
	}
	cleanup = deserializeJSON(fileRead(filePath, "utf-8"));
	writeOutput("<h2>" & (arguments.confirm ? "Saved" : "Dry run (add &amp;confirm=true to the address to save)") & "</h2><h3>Posts</h3>");

	for (entry in (structKeyExists(cleanup, 'POSTS') ? cleanup.POSTS : [])) {
		found = ormExecuteQuery("FROM Post WHERE BlogRef = :blog AND PostAlias = :alias", { blog = application.BlogDbObj, alias = entry.POSTALIAS });
		redirectUrl = structKeyExists(entry, "REDIRECTURL") ? trim(entry.REDIRECTURL) : "";
		if (not arrayLen(found)) {
			arrayAppend(warnings, "/" & entry.POSTALIAS & ": no post with this address - skipped");
			continue;
		}
		post = found[1];
		if (post.getIsPage()) {
			arrayAppend(warnings, "/" & entry.POSTALIAS & ": this is a page, not a blog post - skipped");
			continue;
		}
		if (post.getRemove()) {
			writeOutput("<div>already removed - " & encodeForHtml(post.getTitle()) & "</div>");
			continue;
		}
		writeOutput("<div><b>" & (arguments.confirm ? "removed" : "will remove") & "</b> - " & encodeForHtml(post.getTitle()) & " <small>/" & encodeForHtml(entry.POSTALIAS) & "</small>");
		if (len(redirectUrl)) {
			writeOutput(" &rarr; 301 to " & encodeForHtml(redirectUrl));
		} else {
			writeOutput(" (no redirect)");
		}
		writeOutput("</div>");
		if (arguments.confirm) {
			transaction {
				post.setRemove(true);
				post.setRedirectUrl(redirectUrl);
				post.setRedirectType(len(redirectUrl) ? "301" : "");
				entitySave(post);
			}
		}
		removed = removed + 1;
	}

	writeOutput("<h3>Page collection descriptions</h3>");
	for (entry in (structKeyExists(cleanup, 'COLLECTIONS') ? cleanup.COLLECTIONS : [])) {
		found = ormExecuteQuery("FROM PageCollection WHERE BlogRef = :blog AND lower(Title) = :title", { blog = application.BlogDbObj, title = lCase(trim(entry.TITLE)) });
		if (not arrayLen(found)) {
			arrayAppend(warnings, "Collection """ & entry.TITLE & """: not found - skipped");
			continue;
		}
		collection = found[1];
		if ((isNull(collection.getDescription()) ? "" : collection.getDescription()) eq entry.DESCRIPTION) {
			writeOutput("<div>already done - " & encodeForHtml(collection.getTitle()) & "</div>");
			continue;
		}
		writeOutput("<div><b>" & (arguments.confirm ? "set" : "will set") & "</b> - " & encodeForHtml(collection.getTitle()) & ": " & encodeForHtml(entry.DESCRIPTION) & "</div>");
		if (arguments.confirm) {
			transaction {
				collection.setDescription(entry.DESCRIPTION);
				entitySave(collection);
			}
		}
		described = described + 1;
	}

	if (arguments.confirm and (removed or described)) {
		ormFlush();
		application.blog.flushGalaxieCache('all');
	}
	writeOutput("<h2>#removed# post(s) " & (arguments.confirm ? "removed" : "to remove") & ", #described# collection description(s)" & (arguments.confirm ? " saved, caches cleared" : "") & "</h2>");
	if (arrayLen(warnings)) {
		writeOutput("<h3>Not changed - needs a look (#arrayLen(warnings)#)</h3>");
		for (item in warnings) {
			writeOutput("<div>" & encodeForHtml(item) & "</div>");
		}
	} else {
		writeOutput("<p>Everything matched.</p>");
	}
}

private struct function docsEditsWorkItem(required struct work, required any post) output="false" hint="applyDocsEdits: the working copy for one post, created the first time the post is touched. Structs are passed by reference, so the caller's changes land in work." {
	var key = arguments.post.getPostId();
	var body = "";
	if (not structKeyExists(arguments.work, key)) {
		body = arguments.post.getBody();
		if (isNull(body)) { body = ""; }
		arguments.work[key] = { post = arguments.post, body = body, originalBody = body, newTitle = "", newDescription = "", changes = [] };
	}
	return arguments.work[key];
}

private string function docsEditsApplyOne(required struct item, required struct edit, required boolean single) output="false" hint="applyDocsEdits: applies one find/replace to a working copy and records it. Returns 'will change', 'already done', or why it could not be applied. single=true needs the text exactly once; false replaces every copy." {
	var note = structKeyExists(arguments.edit, "NOTE") ? arguments.edit.NOTE : "";
	var count = docsEditsCount(arguments.item.body, arguments.edit.FIND);
	var status = "";
	// Already done: the replacement is in the page. Checked first because an insert's replacement contains its own find
	// text, which would otherwise be found again and inserted twice on a second run.
	if (len(arguments.edit.REPLACE) and find(arguments.edit.REPLACE, arguments.item.body) and (count eq 0 or find(arguments.edit.FIND, arguments.edit.REPLACE))) {
		status = "already done";
	} else if (count eq 0) {
		status = "NOT FOUND - the page's text has changed since this edit was written";
	} else if (arguments.single and count gt 1) {
		status = "FOUND " & count & " TIMES - not sure which one to change";
	} else {
		arguments.item.body = replace(arguments.item.body, arguments.edit.FIND, arguments.edit.REPLACE, "all");
		status = "will change";
	}
	arrayAppend(arguments.item.changes, { status = status, note = note, find = arguments.edit.FIND, replace = arguments.edit.REPLACE });
	return status;
}

private numeric function docsEditsCount(required string body, required string text) output="false" hint="How many times text appears in body (case-sensitive, literal)." {
	var count = 0;
	var position = find(arguments.text, arguments.body);
	while (position gt 0) {
		count = count + 1;
		position = find(arguments.text, arguments.body, position + len(arguments.text));
	}
	return count;
}

// *************************************************************************************************************
// checkContentTemplates (2026-10-13) - read-only. Lists content templates (the Themes content: navigation menu, windows, pods,
// Composite Footer...) whose name appears on more than one ContentTemplate row, with what is attached to each row, plus the
// Composite Footer's own row(s). Written for gregoryalexander.com, whose database was repaired from a backup on 2026-10-12:
// the Composite Footer's Enable checkbox wouldn't stay checked, and a duplicate row is the likely reason. Run it from a
// browser when SQL Server Management Studio isn't available. Nothing is changed.
// Usage: /tools/TestUtility.cfc?method=checkContentTemplates
// *************************************************************************************************************
remote void function checkContentTemplates() output="yes" {
	requireEditSiteAccess();
	// Send this as an HTML page - see fixDocsLinks for why (Lucee can send a remote method's output as XML).
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var duplicates = queryExecute("SELECT ContentTemplateName, COUNT(*) AS Copies FROM ContentTemplate GROUP BY ContentTemplateName HAVING COUNT(*) > 1 ORDER BY ContentTemplateName");
	var names = valueList(duplicates.ContentTemplateName);
	var rows = "";
	var name = "";
	if (not listFindNoCase(names, "compositeFooter")) {
		names = listAppend(names, "compositeFooter");
	}
	writeOutput("<h2>#duplicates.recordCount# template name(s) on more than one row</h2>");
	cfloop(query="duplicates") {
		writeOutput("<div>" & encodeForHtml(duplicates.ContentTemplateName) & ": #duplicates.Copies# rows</div>");
	}
	writeOutput("<p>Each row below shows what is attached to it: saved content (ContentOutput) and page links (PageContentTemplate). The row with the content and links is the one in use; a copy with nothing attached is safe to remove.</p>");
	for (name in listToArray(names)) {
		rows = queryExecute("
			SELECT ct.ContentTemplateId, ct.ContentTemplateName, CASE WHEN ct.Active = 1 THEN 1 ELSE 0 END AS Active,
				(SELECT COUNT(*) FROM ContentOutput co WHERE co.ContentTemplateRef = ct.ContentTemplateId) AS ContentOutputRows,
				(SELECT COUNT(*) FROM PageContentTemplate pct WHERE pct.ContentTemplateRef = ct.ContentTemplateId) AS PageLinks
			FROM ContentTemplate ct
			WHERE ct.ContentTemplateName = :name
			ORDER BY ct.ContentTemplateId
		", { name = name });
		writeOutput("<h3>" & encodeForHtml(name) & "</h3>");
		writeOutput("<table border=""1"" cellpadding=""4"" cellspacing=""0"">");
		writeOutput("<tr><th>ContentTemplateId</th><th>Enable (Active)</th><th>Saved content rows</th><th>Page links</th></tr>");
		cfloop(query="rows") {
			writeOutput("<tr><td>#rows.ContentTemplateId#</td><td>" & (rows.Active ? "checked" : "not checked") & "</td><td>#rows.ContentOutputRows#</td><td>#rows.PageLinks#</td></tr>");
		}
		writeOutput("</table>");
	}
}

private boolean function bitIsTrue(any value="") output="false" hint="True for a database bit/boolean value however the engine returns it: true/false (Lucee + MySQL), 1/0 (Adobe ColdFusion), or 'yes'/'no'. Empty or null is false." {
	if (isNull(arguments.value) or not isSimpleValue(arguments.value) or not len(arguments.value)) {
		return false;
	}
	if (isBoolean(arguments.value)) {
		return arguments.value;
	}
	return isNumeric(arguments.value) and arguments.value neq 0;
}
remote void function makeCardImages(boolean confirm="false") output="yes" hint="Makes the card-sized copy (Image.cfc createCardImage, 640px wide) of every picture in /enclosures/ that has none yet, for the home page and the other card lists (2026-10-31, owner: the cards showed the full-size uploads). New uploads get one automatically. Without confirm it only counts. With confirm=true it works for up to 45 seconds and stops; run it again until it says nothing is left. Then reinitialize, so the saved (cached) pages pick the new pictures up." {
	requireEditSiteAccess();
	cfcontent(type="text/html; charset=utf-8", reset="true");
	var enclosureFolder = expandPath(application.baseUrl & "/enclosures");
	var cardFolder = enclosureFolder & "/cards";
	var files = directoryList(enclosureFolder, false, "name", "*.*", "name asc", "file");
	var todo = [];
	var name = "";
	var baseName = "";
	var made = 0;
	var failed = [];
	var started = getTickCount();
	var ImageObj = createObject("component", application.imageComponentPath);
	for (name in files) {
		if (reFindNoCase("\.(jpe?g|png|webp|gif)$", name)) {
			baseName = reReplaceNoCase(name, "\.[^.]+$", "");
			if (not fileExists(cardFolder & "/" & baseName & ".webp") and not fileExists(cardFolder & "/" & name) and not fileExists(cardFolder & "/" & baseName & ".jpg")) {
				arrayAppend(todo, name);
			}
		}
	}
	writeOutput("<h2>Card images</h2><p>#arrayLen(todo)# picture(s) in /enclosures/ have no card image yet.</p>");
	if (not arguments.confirm) {
		writeOutput("<p>Nothing was changed. Add <b>&amp;confirm=true</b> to the address to make them (45 seconds at a time; run it again until none are left).</p>");
		return;
	}
	for (name in todo) {
		if (getTickCount() - started gt 45000) { break; }
		if (len(ImageObj.createCardImage(enclosureFolder & "/" & name))) {
			made++;
		} else {
			arrayAppend(failed, name);
		}
	}
	writeOutput("<p>Made #made# card image(s) in " & numberFormat((getTickCount() - started) / 1000, "0.0") & " seconds. #arrayLen(todo) - made - arrayLen(failed)# left.</p>");
	if (arrayLen(failed)) { writeOutput("<p>Could not be read (left as they are; the card keeps using the original): " & encodeForHtml(arrayToList(failed, ", ")) & "</p>"); }
	if (arrayLen(todo) - made - arrayLen(failed) gt 0) { writeOutput("<p><b>Run this again</b> to make the rest.</p>"); } else { writeOutput("<p><b>Done.</b> Now reinitialize the blog (?reinit=1) so the saved pages use them.</p>"); }
}

}
