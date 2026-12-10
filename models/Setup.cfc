component displayName="Setup" output="false" hint="The Site Wizard's saves (Galaxie 5, 2026-10-19): admin/setup.cfm, through ProxyController.cfc saveSetup*. One function per screen. Each marks its screen done in BlogOption.SetupStepsDone, so the wizard can show what is finished and pick up where the owner left off." {

/*
	2026-11-21: converted from tags to script (no change in what it does).

	The screens: site (name, description, email, time zone), look (theme), logo, about (the owner's profile and the About and
	Bio windows), home (home page layout and post hero style), starter (a welcome post and an About page), then Done.

	Nothing here changes a blog that never ran the wizard: the About window shows the owner's text because it is saved as the
	About window's content (ContentOutput), and the Bio window shows the owner's biography only once SetupStepsDone includes
	"about" (includes/templates/content/windows/bio.cfm). Without them both windows keep their built-in text.
*/

variables.steps = "site,look,logo,about,home,starter";

/*//*****************************************************************************************************
		State
//******************************************************************************************************/

private void function applyShippedLook() output="false"
		hint="A new blog's built-in themes get their solid headers, name colors and logo marks (installer/shippedHeaders.cfm), once, the first time the wizard opens. Never on an upgraded blog." {
	if (isUpgradedBlog() or application.events.getSetting(0, "shippedLookApplied", "") eq "1") {
		return;
	}
	include "../installer/shippedHeaders.cfm";
	application.events.setSetting(0, "shippedLookApplied", "1");
	// IndexNow is on for a new blog (2026-11-11, owner 11-09); an updated blog turns it on in Blog Options, Search Engines.
	if (application.events.getSetting(0, "indexNow", "") eq "") {
		application.events.setSetting(0, "indexNow", "1");
	}
	application.blog.flushGalaxieCache(type = "all");
}

public struct function getState() output="false" hint="What the wizard shows on opening: the blog's current settings, the owner's profile and the screens already done." {
	var blogObj = "";
	applyShippedLook();
	blogObj = application.BlogDbObj;
	var optionObj = application.BlogOptionDbObj;
	var owner = getOwner();
	var selected = ormExecuteQuery("SELECT ThemeAlias FROM Theme WHERE SelectedTheme = 1");
	var state = {
		title = blogObj.getBlogTitle() ?: "",
		description = blogObj.getBlogDescription() ?: "",
		email = blogObj.getBlogEmail() ?: "",
		timeZone = blogObj.getBlogTimeZone() ?: "",
		theme = arrayLen(selected) ? selected[1] : "",
		stepsDone = optionObj.getSetupStepsDone() ?: "",
		finished = optionObj.getSetupFinished() ?: "",
		homeLayout = optionObj.getSetupHomeLayout() ?: "",
		heroStyle = optionObj.getPostHeroStyle() ?: "classic",
		firstName = "", lastName = "", displayName = "", biography = "", profilePicture = "",
		facebookUrl = "", linkedInUrl = "", instagramUrl = "", twitterUrl = ""
	};
	// The installer's old stand-ins (a blog installed before 5.0) read as empty, and the email starts as the owner's (2026-10-25).
	if (state.description eq "Your blog description") {
		state.description = "";
	}
	if (state.email eq "myblog@yournewblog.com") {
		state.email = "";
	}
	if (not len(state.email) and not isNull(owner)) {
		state.email = owner.getEmail() ?: "";
	}
	if (not isNull(owner)) {
		state.firstName = owner.getFirstName() ?: "";
		state.lastName = owner.getLastName() ?: "";
		state.displayName = owner.getDisplayName() ?: "";
		state.biography = owner.getBiography() ?: "";
		state.profilePicture = owner.getProfilePicture() ?: "";
		state.facebookUrl = owner.getFacebookUrl() ?: "";
		state.linkedInUrl = owner.getLinkedInUrl() ?: "";
		state.instagramUrl = owner.getInstagramUrl() ?: "";
		state.twitterUrl = owner.getTwitterUrl() ?: "";
	}
	// For the previews (2026-10-20): the starter posts if they exist, and the footer choice.
	structAppend(state, starterLinks(), true);
	state.footer = application.events.getSetting(0, "setupFooter", "simple");
	state.footerIsCustom = footerIsCustom();
	state.footerLogo = application.events.getSetting(0, "setupFooterLogo", "same");
	/* 2026-10-24 (owner): a blog updated from an older version already has its posts, pages and home page, so the wizard
	starts with no starter content ticked and with "Keep my home page as it is" picked. */
	state.upgradedBlog = isUpgradedBlog();
	return state;
}

public struct function starterLinks() output="false" hint="The welcome post's and About page's ids and addresses, when the Site Wizard has made them (0 and empty otherwise)." {
	var result = { welcomePostId = 0, welcomeUrl = "", aboutPageId = 0, aboutUrl = "" };
	var found = ormExecuteQuery("SELECT PostId FROM Post WHERE Title = :title AND Remove = :removed ORDER BY PostId", { title = "Welcome to " & (application.BlogDbObj.getBlogTitle() ?: ""), removed = false });
	if (arrayLen(found)) {
		result.welcomePostId = found[1];
		result.welcomeUrl = application.blog.makeLink(postId = found[1]);
	}
	found = ormExecuteQuery("SELECT PostId FROM Post WHERE Title = 'About' AND IsPage = :isPage AND Remove = :removed ORDER BY PostId", { isPage = true, removed = false });
	if (arrayLen(found)) {
		result.aboutPageId = found[1];
		result.aboutUrl = application.blog.makeLink(postId = found[1]);
	}
	return result;
}

public boolean function isStepDone(required string step) output="false" {
	return listFindNoCase(application.BlogOptionDbObj.getSetupStepsDone() ?: "", arguments.step) gt 0;
}

public boolean function usesOwnText() output="false" hint="Whether the About and Bio windows show the owner's own details rather than the built-in text: after the wizard's About screen, or on any blog installed with 5.0 or later (the installer marks it 'new')." {
	return isStepDone("about") or isStepDone("new");
}

public numeric function stepsDoneCount() output="false" hint="How many of the six screens are saved (not counting the installer's 'new' mark)." {
	var count = 0;
	var step = "";
	for (step in listToArray(variables.steps)) {
		if (isStepDone(step)) {
			count++;
		}
	}
	return count;
}

public boolean function shouldAutoOpen() output="false" hint="True on a blog installed with 5.0 or later (the installer's 'new' mark) whose owner hasn't started setup yet: the admin home then opens the wizard once per session. Blogs updated from older versions never have the mark, so they are never sent there." {
	return isStepDone("new") and stepsDoneCount() eq 0 and not isFinished();
}

public boolean function isUpgradedBlog() output="false" hint="True on a blog updated from a version before 5.0: it never has the installer's 'new' mark." {
	return not isStepDone("new");
}

public boolean function isFinished() output="false" hint="True once the owner pressed Done. The admin home shows the Finish setting up banner until then." {
	return len(application.BlogOptionDbObj.getSetupFinished() ?: "") gt 0;
}

private void function markDone(required string step) output="false" {
	var optionObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
	var done = optionObj.getSetupStepsDone() ?: "";
	if (not listFindNoCase(done, arguments.step)) {
		optionObj.setSetupStepsDone(listAppend(done, arguments.step));
		entitySave(optionObj);
		ormFlush();
	}
	application.BlogOptionDbObj = entityLoadByPK("BlogOption", optionObj.getBlogOptionId());
}

private any function getOwner() output="false" hint="The blog owner's Users entity, or null: the same person the Bio window shows (blog.cfc getBlogOwner - the owner named in galaxie.ini.cfm, or the first user when it names none)." {
	var owners = application.blog.users.getBlogOwner();
	if (arrayLen(owners) and val(owners[1]["UserId"] ?: 0)) {
		return entityLoadByPK("Users", owners[1]["UserId"]);
	}
	return javaCast("null", "");
}

private void function fail(required string message) output="false" {
	throw(type="GalaxieBlog.Setup", message=arguments.message);
}

/*//*****************************************************************************************************
		Screen 1: your site
//******************************************************************************************************/

public void function saveSite(required string title, string description="", string email="", string timeZone="") output="false" hint="The site's name, one-line description, blog email and time zone (a Java/IANA id such as America/Los_Angeles)." {
	var blogObj = "";
	var siteTitle = left(trim(arguments.title), 125);
	var siteEmail = trim(arguments.email);
	var siteZone = trim(arguments.timeZone);
	if (not len(siteTitle)) {
		fail("Please give your site a name.");
	}
	if (len(siteEmail) and not isValid("email", siteEmail)) {
		fail("That email address doesn't look right.");
	}
	// Only a time zone Java knows; anything else keeps the current one.
	if (len(siteZone) and createObject("java", "java.util.TimeZone").getTimeZone(siteZone).getID() neq siteZone) {
		siteZone = "";
	}
	transaction {
		blogObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId());
		blogObj.setBlogTitle(siteTitle);
		blogObj.setBlogDescription(left(trim(arguments.description), 500));
		if (len(siteEmail)) {
			blogObj.setBlogEmail(siteEmail);
		}
		if (len(siteZone)) {
			blogObj.setBlogTimeZone(siteZone);
		}
		blogObj.setDate(application.blog.blogNow());
		entitySave(blogObj);
	}
	application.BlogDbObj = entityLoadByPK("Blog", blogObj.getBlogId());
	markDone("site");
	// The name is in every page's header and title.
	application.blog.flushGalaxieCache(type = "all");
}

public void function sendTestEmail(required string email) output="false" hint="A short test message to the blog email, so the owner knows mail works before visitors depend on it." {
	if (not isValid("email", arguments.email)) {
		fail("That email address doesn't look right.");
	}
	/* Through the blog's own mail function, which uses the mail server in Blog Settings (or the server's default when that is
	empty), as every other email the blog sends does. */
	createObject("component", application.utilsComponentPath).mail(to = arguments.email, from = arguments.email,
		subject = "Your Galaxie Blog can send email", type = "text",
		body = "Good news: " & application.BlogDbObj.getBlogTitle() & " can send email. Sign-in links, comment notices and subscriber emails will reach you and your visitors.");
}

/*//*****************************************************************************************************
		Screen 2: pick a look
//******************************************************************************************************/

public void function saveLook(required string themeAlias) output="false" hint="Selects the theme, so the site stops changing its look day by day (with no theme selected, the blog picks one by the day)." {
	var themeRows = ormExecuteQuery("SELECT ThemeId FROM Theme WHERE ThemeAlias = :alias", { alias = arguments.themeAlias });
	if (not arrayLen(themeRows)) {
		fail("That theme isn't available.");
	}
	// blog.saveTheme clears every other theme's selection first, and clears the theme cache.
	application.blog.themes.saveTheme(themeId = themeRows[1], selectedTheme = "1");
	markDone("look");
	application.blog.flushGalaxieCache(type = "all");
}

/*//*****************************************************************************************************
		Screen 3: your logo
//******************************************************************************************************/

public struct function saveLogo(
		required string logo hint="data:image/svg+xml;base64,... (made by the wizard) or an uploaded PNG, GIF, JPG, WebP or SVG.",
		string social="" hint="data:image/png;base64,... 1200 x 630, for social media.",
		boolean hasName="true" hint="Whether the logo carries the site name.",
		string footerMode="same" hint="The footer logo (2026-10-21, owner): same (the header logo), upload (footerLogo), or none.",
		string footerLogo="" hint="An uploaded footer logo as a data URL, for footerMode upload.",
		boolean themeName="false"
			hint="2026-10-26 (owner): the name is left to the theme - its own site name, in its font and color, in whatever theme is picked later. The logo is then only a mark (a sample) or empty (no picture), and every theme shows the site name."
	) output="false" hint="Saves the logo the wizard made or the owner uploaded, and a PNG for social media, and sets them on EVERY theme (logo, mobile logo, social-share picture). Both come as data URLs. A logo with the site name in it hides the theme's own blog name text, so the name doesn't show twice." {
	var folder = expandPath(application.baseUrl & "/assets/images/logo");
	var stamp = dateTimeFormat(now(), "yyyymmddHHnnss");
	var hasPicture = not (arguments.themeName and not len(arguments.logo));
	var logoData = hasPicture ? decodeDataUrl(arguments.logo) : { ext = "", bytes = [] };
	var socialData = len(arguments.social) ? decodeDataUrl(arguments.social) : {};
	// A mark beside the theme's name is named site-mark-*, so the footer shows it at twice its size (footer.cfm).
	var logoFile = hasPicture ? (arguments.themeName ? "site-mark-" : "site-logo-") & stamp & "." & logoData.ext : "";
	var logoPath = hasPicture ? "/assets/images/logo/" & logoFile : "";
	var socialFile = "";
	var settings = "";
	var setting = "";
	if (hasPicture) {
		if (not listFind("svg,png,gif,jpg,webp", logoData.ext)) {
			fail("A logo must be a PNG, GIF, JPG, WebP or SVG picture.");
		}
		if (arrayLen(logoData.bytes) gt 2 * 1024 * 1024) {
			fail("That logo is larger than 2 MB. Please use a smaller picture.");
		}
		if (logoData.ext eq "svg") {
			checkSvg(toString(logoData.bytes, "utf-8"));
		}
	}
	// The footer logo is checked before anything is written.
	local.footerMode = listFind("same,upload,none", arguments.footerMode) ? arguments.footerMode : "same";
	local.footerPath = "";
	if (local.footerMode eq "upload") {
		if (not len(arguments.footerLogo)) {
			fail("Please choose a picture for the footer logo, or pick one of the other two choices.");
		}
		local.footerData = decodeDataUrl(arguments.footerLogo);
		if (not listFind("svg,png,gif,jpg,webp", local.footerData.ext)) {
			fail("A footer logo must be a PNG, GIF, JPG, WebP or SVG picture.");
		}
		if (arrayLen(local.footerData.bytes) gt 2 * 1024 * 1024) {
			fail("That footer logo is larger than 2 MB. Please use a smaller picture.");
		}
		if (local.footerData.ext eq "svg") {
			checkSvg(toString(local.footerData.bytes, "utf-8"));
		}
	}
	if (not directoryExists(folder)) {
		cfdirectory(action="create", directory=folder);
	}
	if (local.footerMode eq "upload") {
		local.footerPath = "/assets/images/logo/site-footer-logo-" & stamp & "." & local.footerData.ext;
		cffile(action="write", file="#folder#/site-footer-logo-#stamp#.#local.footerData.ext#", output=local.footerData.bytes);
	} else if (local.footerMode eq "same") {
		local.footerPath = logoPath;
	}
	if (hasPicture) {
		cffile(action="write", file="#folder#/#logoFile#", output=logoData.bytes);
	}
	if (structKeyExists(socialData, "ext") and socialData.ext eq "png" and arrayLen(socialData.bytes) lt 4 * 1024 * 1024) {
		socialFile = "site-logo-" & stamp & "-social.png";
		cffile(action="write", file="#folder#/#socialFile#", output=socialData.bytes);
	}
	// Every theme, so the logo stays when the owner changes theme. Theme paths are stored without the base URL.
	transaction {
		settings = entityLoad("ThemeSetting");
		for (setting in settings) {
			setting.setLogoImage(logoPath);
			setting.setLogoImageMobile(logoPath);
			if (len(socialFile)) {
				setting.setDefaultLogoImageForSocialMediaShare("/assets/images/logo/" & socialFile);
			}
			// The footer logo (2026-10-21): bigger, at the bottom of every page; empty for none.
			setting.setFooterImage(local.footerPath);
			if (arguments.themeName) {
				setting.setDisplayBlogName(true);
			} else if (arguments.hasName) {
				setting.setDisplayBlogName(false);
			}
			entitySave(setting);
		}
	}
	application.events.setSetting(0, "setupFooterLogo", local.footerMode);
	markDone("logo");
	application.blog.flushGalaxieCache(type = "all");
	return { logo = hasPicture ? application.baseUrl & logoPath : "", social = len(socialFile) ? application.baseUrl & "/assets/images/logo/" & socialFile : "" };
}

private struct function decodeDataUrl(required string dataUrl, string what="The logo") output="false" hint="A base64 data URL as { ext, bytes }; ext is empty for a type that isn't a picture." {
	/* Read without one pattern over the whole picture, and typed by the picture's own first bytes rather than the browser's label
	(gregorysblog.org 5.0 install, 2026-10-25: a JPG photo "didn't arrive as a picture" - some browsers label a JPG image/pjpeg or
	image/jpg, and a + in the data can arrive as a space). */
	var value = trim(arguments.dataUrl);
	var comma = find(",", value);
	var header = comma ? lCase(left(value, comma - 1)) : "";
	var bytes = "";
	var head = "";
	var ext = "";
	if (left(header, 5) neq "data:" or not findNoCase(";base64", header)) {
		fail(arguments.what & " didn't arrive as a picture (it began: " & encodeForHtml(left(value, 30)) & ").");
	}
	try {
		bytes = binaryDecode(reReplace(replace(mid(value, comma + 1, len(value)), " ", "+", "all"), "[\r\n\t]", "", "all"), "base64");
	} catch (any cfcatch) {
		fail(arguments.what & " arrived damaged. Please choose it again.");
	}
	// The type from the first bytes: PNG, JPG, GIF, WebP; SVG is text, so it is taken from the label.
	if (arrayLen(bytes) gte 12) {
		// Not java.util.Arrays.copyOfRange: Lucee 7 can't match it to a CFML binary (2026-12-10).
		local.headBytes = createObject("java", "java.io.ByteArrayOutputStream").init();
		local.headBytes.write(bytes, javacast("int", 0), javacast("int", 12));
		head = binaryEncode(local.headBytes.toByteArray(), "hex");
	}
	if (left(head, 16) eq "89504E470D0A1A0A") {
		ext = "png";
	} else if (left(head, 6) eq "FFD8FF") {
		ext = "jpg";
	} else if (left(head, 8) eq "47494638") {
		ext = "gif";
	} else if (left(head, 8) eq "52494646" and mid(head, 17, 8) eq "57454250") {
		ext = "webp";
	} else if (findNoCase("image/svg+xml", header)) {
		ext = "svg";
	}
	return { ext = ext, bytes = bytes };
}

private void function checkSvg(required string svg) output="false" hint="An SVG logo is served from the blog's own address, so it must not carry anything that runs: no scripts, event handlers, javascript: links or embedded HTML." {
	if (not reFindNoCase("^\s*(<\?xml[^>]*>\s*)?<svg[\s>]", arguments.svg)
			or reFindNoCase("<script|<foreignObject|<iframe|<embed|<object|\son[a-z]+\s*=|javascript:|<!ENTITY", arguments.svg)) {
		fail("That SVG has content a logo can't have (scripts or embedded pages). Please use a plain SVG, or a PNG.");
	}
}

/*//*****************************************************************************************************
		Screen 4: about you
//******************************************************************************************************/

public void function saveAbout(
		required string firstName,
		string lastName="",
		string biography="" hint="Plain text; blank lines start a new paragraph.",
		string aboutSite="" hint="Plain text for the About window.",
		string facebookUrl="",
		string linkedInUrl="",
		string instagramUrl="",
		string twitterUrl="",
		string photo="" hint="A new profile photo as a data URL (PNG, JPG, GIF or WebP); empty keeps the current one."
	) output="false" hint="The owner's name, a few lines about themselves and social links (their user profile, shown in the Bio window), and the About window's text." {
	var owner = getOwner();
	var photoData = "";
	var photoFile = "";
	var photoFolder = expandPath(application.baseUrl & "/assets/images/photo");
	var photoImage = "";
	var fullName = trim(trim(arguments.firstName) & " " & trim(arguments.lastName));
	var aboutHtml = "";
	var link = "";
	if (isNull(owner)) {
		fail("The blog owner's account couldn't be found.");
	}
	if (not len(trim(arguments.firstName))) {
		fail("Please give your first name.");
	}
	for (link in listToArray("facebookUrl,linkedInUrl,instagramUrl,twitterUrl")) {
		if (len(trim(arguments[link])) and not reFindNoCase("^https?://[^\s<>""]+$", trim(arguments[link]))) {
			fail("Links must start with https:// (check the " & replaceNoCase(link, "Url", "") & " link).");
		}
	}
	/* The photo: saved in images/photo/, as profile pictures uploaded in the profile are; a large one is made 600 pixels wide
	(the Bio window shows it at 135). A GIF is kept as it is, so an animated one stays animated. */
	if (len(arguments.photo)) {
		photoData = decodeDataUrl(arguments.photo, "The photo");
		if (not listFind("png,jpg,gif,webp", photoData.ext)) {
			fail("A photo must be a PNG, JPG, GIF or WebP picture.");
		}
		if (arrayLen(photoData.bytes) gt 8 * 1024 * 1024) {
			fail("That photo is larger than 8 MB. Please choose a smaller one.");
		}
		if (not directoryExists(photoFolder)) {
			cfdirectory(action="create", directory=photoFolder);
		}
		photoFile = "profile-" & owner.getUserId() & "-" & dateTimeFormat(now(), "yyyymmddHHnnss") & "." & photoData.ext;
		cffile(action="write", file="#photoFolder#/#photoFile#", output=photoData.bytes);
		if (photoData.ext neq "gif") {
			try {
				photoImage = imageRead(photoFolder & "/" & photoFile);
				if (imageGetWidth(photoImage) gt 600) {
					imageResize(photoImage, 600, "");
					imageWrite(photoImage, photoFolder & "/" & photoFile, 0.85, true);
				}
			} catch (any cfcatch) {
				// A picture the server can't resize is kept at its own size.
			}
		}
	}
	transaction {
		owner.setFirstName(left(trim(arguments.firstName), 125));
		owner.setLastName(left(trim(arguments.lastName), 125));
		owner.setFullName(left(fullName, 255));
		if (not len(owner.getDisplayName() ?: "")) {
			owner.setDisplayName(left(fullName, 125));
		}
		owner.setBiography(paragraphs(arguments.biography));
		owner.setFacebookUrl(trim(arguments.facebookUrl));
		owner.setLinkedInUrl(trim(arguments.linkedInUrl));
		owner.setInstagramUrl(trim(arguments.instagramUrl));
		owner.setTwitterUrl(trim(arguments.twitterUrl));
		if (len(photoFile)) {
			owner.setProfilePicture(application.baseUrl & "/assets/images/photo/" & photoFile);
		}
		entitySave(owner);
	}
	// The About window: the owner's own words, signed with their name, for every theme and both layouts.
	if (len(trim(arguments.aboutSite))) {
		aboutHtml = '<div class="k-content">' & paragraphs(arguments.aboutSite) & '<p>' & encodeForHtml(fullName) & '</p></div>';
		application.blog.themes.saveContentOutput(contentTemplate = "aboutWindow", themeId = "", contentOutputDesktop = aboutHtml, contentOutputMobile = aboutHtml);
	}
	markDone("about");
	application.blog.flushGalaxieCache(type = "all");
}

private string function paragraphs(required string text) output="false" hint="Plain text as HTML paragraphs: a blank line starts a new one, a single line break stays a line break." {
	var html = "";
	var para = "";
	var normal = replace(replace(trim(arguments.text), chr(13) & chr(10), chr(10), "all"), chr(13), chr(10), "all");
	// A blank line (perhaps with spaces on it) becomes a separator character, then the text is split on it.
	for (para in listToArray(reReplace(normal, chr(10) & "[ \t]*" & chr(10) & "\s*", chr(30), "all"), chr(30))) {
		if (len(trim(para))) {
			html = html & "<p>" & replace(encodeForHtml(trim(para)), "&##xa;", "<br>", "all") & "</p>";
		}
	}
	return html;
}

public void function saveFooter(required string style) output="false"
		hint="The footer the Site Wizard builds (2026-10-20, owner): from what the wizard knows - About and Contact links (no social icons since 2026-10-27: they are in the Bio window), with the first lines of their bio for 'blurb' - or switched off for 'none'. No email address (spam). footer.cfm adds the copyright and version lines under it by itself. Changed later in the Themes window's Content tab." {
	var owner = getOwner();
	var links = starterLinks();
	var parts = [];
	var icons = [];
	var html = "";
	var bio = "";
	var net = "";
	// A footer the owner made themselves (in Themes) is never replaced: only the default one, or one this wizard wrote.
	if (footerIsCustom()) {
		return;
	}
	application.events.setSetting(0, "setupFooter", arguments.style);
	/* None: just the basics - footer.cfm's own logo and version lines, without links. (A footer can't be switched off: footer.cfm
	always adds the version and copyright.) Only reached for the default footer or one this wizard wrote, never the owner's own. */
	/* 5.0 (owner, 2026-10-27): no links in the footer - no About page or Contact yet (to revisit next version) - so Simple is the
	standard footer, the same as "none": the logo and the version line, like gregoryalexander.com and galaxieblog.org. */
	if (arguments.style eq "none" or arguments.style eq "simple") {
		application.blog.themes.saveContentOutput(contentTemplate = "compositeFooter", themeId = "", revertDesktop = "true");
		application.blog.themes.saveContentOutput(contentTemplate = "compositeFooter", themeId = "", revertMobile = "true");
		application.events.setSetting(0, "setupFooterHash", "");
		application.blog.flushGalaxieCache(type = "all");
		return;
	}
	// No About or Contact links in 5.0 (see above).
	// No social icons in the footer (owner, 2026-10-27): they are in the Bio window.
	if (not isNull(owner)) {
		if (arguments.style eq "blurb") {
			bio = trim(reReplace(owner.getBiography() ?: "", "<[^>]*>", " ", "all"));
			bio = reReplace(bio, "\s+", " ", "all");
			if (len(bio) gt 220) {
				bio = left(bio, 217) & "...";
			}
		}
	}
	// A blurb with nothing written about yourself would be an empty footer: the standard one instead.
	if (not len(bio) and not arrayLen(parts)) {
		saveFooter("simple");
		return;
	}
	html = '<div class="siteFooter" style="text-align: center;">';
	if (len(bio)) {
		html = html & '<p>' & encodeForHtml(bio) & '</p>';
	}
	if (arrayLen(parts)) {
		html = html & '<p>' & arrayToList(parts, ' &middot; ') & '</p>';
	}
	html = html & '</div>';
	application.blog.themes.saveContentOutput(contentTemplate = "compositeFooter", themeId = "", contentOutputDesktop = html, contentOutputMobile = html, active = "true");
	// Remember exactly what was written, so a later run can tell this footer from one the owner changed.
	application.events.setSetting(0, "setupFooterHash", hash(html));
	application.blog.flushGalaxieCache(type = "all");
}

public boolean function footerIsCustom() output="false"
		hint="Whether the footer was written by the owner (in Themes) rather than being the default or the one the Site Wizard made - then the Site Wizard leaves it alone." {
	var rows = queryExecute("SELECT o.ContentOutput FROM ContentOutput o JOIN ContentTemplate t ON t.ContentTemplateId = o.ContentTemplateRef WHERE t.ContentTemplateName = 'compositeFooter' AND o.ContentOutput IS NOT NULL",
		{}, { datasource = application.dsn });
	var made = application.events.getSetting(0, "setupFooterHash", "");
	var row = 0;
	cfloop(query="rows") {
		if (len(trim(rows.ContentOutput)) and hash(toString(rows.ContentOutput)) neq made) {
			return true;
		}
	}
	return false;
}

/*//*****************************************************************************************************
		Screen 5: your home page
//******************************************************************************************************/

public void function saveHome(required string layout, string heroStyle="classic", string footer="" hint="simple, blurb or none (2026-10-20); empty leaves the footer as it is.") output="false" hint="The home page layout (posts: latest posts; about: the About page as the whole home page; featured: the About page above the latest posts; keep: leave the home page as it is) and the post hero style. The layout is applied when the owner presses Done, after the starter pages exist." {
	var optionObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
	if (not listFind("posts,about,featured,keep", arguments.layout)) {
		fail("Please choose a home page layout.");
	}
	if (listFind("simple,blurb,none", arguments.footer)) {
		saveFooter(arguments.footer);
	}
	optionObj.setSetupHomeLayout(arguments.layout);
	optionObj.setPostHeroStyle(listFind("classic,held,band,magazine,parallax", arguments.heroStyle) ? arguments.heroStyle : "classic");
	entitySave(optionObj);
	ormFlush();
	application.BlogOptionDbObj = entityLoadByPK("BlogOption", optionObj.getBlogOptionId());
	markDone("home");
	application.blog.flushGalaxieCache(type = "all");
}

/*//*****************************************************************************************************
		Screen 6: starter content
//******************************************************************************************************/

public struct function saveStarter(boolean welcomePost="false", boolean aboutPage="false", boolean contactForm="false") output="false" hint="Creates a welcome post, an About page and a contact form, each only once (a second run finds the first by its title). The posts are ordinary posts the owner edits or deletes; the contact form (5.0, owner 10-20) is a ready-made Contact form named 'Contact (About page)', placed at the end of a new About page, and answers go to the blog's email." {
	var owner = getOwner();
	var made = { welcomePostId = 0, aboutPageId = 0, contactFormId = 0 };
	var blogTitle = application.BlogDbObj.getBlogTitle();
	var aboutBody = "";
	var contact = {};
	var existingForm = {};
	if (isNull(owner)) {
		fail("The blog owner's account couldn't be found.");
	}
	if (arguments.welcomePost) {
		/* The getting-started post (5.0, owner 2026-10-27): what visitors see is this short welcome; the owner, signed in, also sees
		what is left to set up and the features under it (renderGettingStarted). It is the home page until another post is released. */
		made.welcomePostId = makePost("blogPost", owner.getUserId(), "Welcome to " & blogTitle,
			"A new site: the first post is on its way.",
			"<p>Welcome to " & encodeForHtml(blogTitle) & "! This site is brand new, and the first post is on its way. Please come back soon.</p>",
			"linear-gradient(135deg, ##1d4350 0%, ##a43931 100%)");
		application.events.setSetting(0, "gettingStartedPostId", made.welcomePostId);
		structDelete(application, "galaxieGettingStarted");
		/* The 4.x welcome text, kept for reference:
		made.welcomePostId = makePost("blogPost", owner.getUserId(), "Welcome to " & blogTitle,
			"The first post on " & blogTitle & ".",
			"<p>Welcome to " & encodeForHtml(blogTitle) & "! This is the first post. <a href=""{editLink}"">Edit it</a> to say hello in your own words, or delete it once you have written your own. (Later you will find it in the administration under Posts, Pages and Comments, then Posts: click its title in the list.)</p><p>To write a new post, sign in and choose Create Post on the administration page.</p>",
			"linear-gradient(135deg, ##1d4350 0%, ##a43931 100%)");
		*/
	}
	if (arguments.contactForm and structKeyExists(application, "webForms")) {
		for (existingForm in application.webForms.getForms()) {
			if (existingForm.title eq "Contact (About page)") {
				contact = { webFormId = existingForm.webFormId, alias = existingForm.alias };
			}
		}
		if (structIsEmpty(contact)) {
			contact = application.webForms.useReadyMade("contact", "About page");
			if (not contact.success) {
				fail("The contact form couldn't be made: " & arrayToList(contact.errors, " "));
			}
		}
		made.contactFormId = contact.webFormId;
	}
	if (arguments.aboutPage) {
		aboutBody = len(owner.getBiography() ?: "") ? owner.getBiography() : "<p>Tell your visitors who you are and what this site is about. <a href=""{editLink}"">Edit this page</a> to make it yours. (Later you will find it in the administration under Posts, Pages and Comments, then Pages: click About in the list.)</p>";
		// The contact form at the end, as Insert Form places one.
		if (not structIsEmpty(contact)) {
			aboutBody = aboutBody & '<h2>Get in touch</h2><div class="galaxieWebForm" data-webform="' & encodeForHtmlAttribute(contact.alias) & '">[Form: Contact]</div>';
		}
		made.aboutPageId = makePost("page", owner.getUserId(), "About", "About " & blogTitle & ".", aboutBody,
			"linear-gradient(135deg, ##355c7d 0%, ##6c5b7b 50%, ##c06c84 100%)");
	}
	markDone("starter");
	return made;
}

/*//*****************************************************************************************************
		Getting started (5.0, owner 2026-10-27): the wizard's first post. Shown on its own as the home page until another post is
		released, then hidden (Remove) automatically. Visitors see its short welcome; the signed-in owner also sees, under it, what is
		left to set up (worked out each time, so it ticks itself off) and a short tour of the features (renderGettingStarted).
//******************************************************************************************************/

public numeric function gettingStartedPostId() output="false" hint="The getting-started post's id while it is the home page, or 0. Once another blog post is released it hides the getting-started post (Remove), unless it was edited, and returns 0 from then on. Looked up at most once a minute." {
	var id = 0;
	var others = 0;
	var live = 0;
	var edited = false;
	if (structKeyExists(application, "galaxieGettingStarted") and dateDiff("s", application.galaxieGettingStarted.checked, now()) lt 60) {
		return application.galaxieGettingStarted.id;
	}
	try {
		id = val(application.events.getSetting(0, "gettingStartedPostId", ""));
		if (id) {
			live = ormExecuteQuery("SELECT Post.Released FROM Post as Post WHERE Post.PostId = :id AND Post.Remove = :no", { id = id, no = false });
			if (not arrayLen(live)) {
				// Deleted or removed by the owner: it's done for good.
				application.events.setSetting(0, "gettingStartedPostId", "");
				id = 0;
			} else if (not (isBoolean(live[1]) and live[1])) {
				// Unreleased for now: not shown, but it comes back if it's released again.
				id = 0;
			} else {
				others = ormExecuteQuery("SELECT count(Post.PostId) FROM Post as Post WHERE Post.PostId <> :id AND Post.Released = :yes AND Post.Remove = :no AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.BlogRef.BlogId = :blogId",
					{ id = id, yes = true, no = false, blogId = application.BlogDbObj.getBlogId() })[1];
				if (not val(others)) {
					/* A site built from pages (2026-10-28): once Configure Homepage shows pages or collections, those are the home page.
					Not shown then, but kept: it comes back if the home page goes back to the post list before a post is out. */
					try {
						var homeSettings = application.blog.pageCollections.getHomepageSettings();
						if ((homeSettings.showPages and listLen(homeSettings.pageIdList)) or homeSettings.showCollections) {
							id = 0;
						}
					} catch (any cfcatch) {
					}
				} else {
					// The first real post is out: the getting-started post steps aside (kept, as a removed post). One the owner has edited is
					// theirs now, so it stays as a normal post (owner, 2026-12-03). Every save in Edit Post keeps a revision.
					edited = false;
					try {
						edited = queryExecute("SELECT PostRevisionId FROM PostRevision WHERE PostRef = :id AND Kind = 'Saved'", { id = { value = id, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn }).recordCount gt 0;
					} catch (any cfcatch) {
						// No revisions table yet: never edited.
					}
					if (not edited) {
						queryExecute("UPDATE Post SET Remove = :yes WHERE PostId = :id", { yes = { value = true, cfsqltype = "cf_sql_bit" }, id = { value = id, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
					}
					application.events.setSetting(0, "gettingStartedPostId", "");
					id = 0;
					try {
						application.blog.flushGalaxieCache(type = "all");
					} catch (any cfcatch) {
					}
				}
			}
		}
	} catch (any cfcatch) {
		id = 0;
	}
	application.galaxieGettingStarted = { id = id, checked = now() };
	return id;
}

public string function renderGettingStarted() output="false" hint="The signed-in owner's part of the getting-started post: what is left to set up (live) and the features, each with a link that opens its window in the administrator (admin/?open=)." {
	var admin = application.baseUrl & "/admin/";
	var steps = [];
	var features = [];
	var html = "";
	var item = {};
	var stepsDone = "";
	var owner = "";
	var paymentsReady = false;
	var i = 0;
	try {
		stepsDone = application.BlogOptionDbObj.getSetupStepsDone() ?: "";
	} catch (any cfcatch) {
	}
	try {
		owner = getOwner();
	} catch (any cfcatch) {
	}
	try {
		paymentsReady = structKeyExists(application, "payments") and application.payments.getStatus().ready;
	} catch (any cfcatch) {
	}
	arrayAppend(steps, { done = application.blog.mailIsSetUp(), title = "Email",
		text = "Add your mail server in Blog Settings, then press Send a test email. Comment notices, subscriber emails and the Contact link in the menu need it.",
		link = admin & "?open=settings", label = "Blog Settings" });
	arrayAppend(steps, { done = listFindNoCase(stepsDone, "look") and listFindNoCase(stepsDone, "logo"), title = "Your look and logo",
		text = "Pick a theme and a logo in the Site Wizard. You can change the look any time in Themes.",
		link = admin & "setup.cfm", label = "Site Wizard" });
	arrayAppend(steps, { done = not isNull(owner) and isObject(owner) and (len(owner.getProfilePicture() ?: "") or len(trim(owner.getBiography() ?: ""))), title = "About you",
		text = "Add your picture and a few lines about yourself. They show under your posts.",
		link = admin & "?open=profile", label = "Your profile" });
	arrayAppend(steps, { done = paymentsReady, title = "Payments (only to sell)",
		text = "The shop, paid bookings and paid events take payment through Stripe. Add your Stripe keys in Blog Options when you are ready.",
		link = admin & "?open=payments", label = "Payments" });
	// A post or a page (owner, 2026-10-28: Galaxie builds sites, not only blogs).
	arrayAppend(steps, { done = false, title = "Your first post or page",
		text = "Write a blog post, or build a page: an About page, a service with bookings, a shop page. Release a post and it takes this page's place on the home page; for a site built from pages, set your home page to show them in Configure Homepage, and this page steps aside.",
		link = admin & "?open=post", label = "Create Post", link2 = admin & "?open=page", label2 = "Create Page", link3 = admin & "?open=homepage", label3 = "Configure Homepage" });

	features = [
		{ title = "Pictures, galleries and video", text = "In the post editor's Insert menu: pictures, galleries, carousels, YouTube and your own videos, and maps with routes.", link = admin & "?open=post", label = "Create Post" },
		{ title = "Heroes and scenes", text = "A large picture, a gradient or an animated parallax scene at the top of a post or page, with your own heading.", link = admin & "?open=scenes", label = "Scenes" },
		{ title = "Bookings", text = "Let people book a time with you: free consultations or paid sessions, with your own availability.", link = admin & "?open=bookings", label = "Bookings" },
		{ title = "Shop", text = "Sell products and downloads, with a cart and Stripe checkout.", link = admin & "?open=shop", label = "Shop" },
		{ title = "Events", text = "Event posts with a date card, sign-ups and paid tickets.", link = admin & "?open=events", label = "Events" },
		{ title = "Forms", text = "Contact and sign-up forms you can place in any post or page.", link = admin & "?open=forms", label = "Forms" },
		{ title = "Members and subscribers", text = "Visitors can subscribe to new posts, or sign in as members with an emailed link.", link = admin & "?open=members", label = "Members" },
		{ title = "Visitors and traffic", text = "Who reads what, where they came from, and the bots kept out of the counts.", link = admin & "?open=traffic", label = "Traffic Sources" },
		{ title = "Themes", text = "Over 25 themes, each with its own colors, fonts and header; customize any of them beside a live preview.", link = admin & "?open=themes", label = "Themes" }
	];

	// The HTML below keeps the tag version's text exactly, line breaks and tabs included.
	savecontent variable="html" {
		writeOutput('
<style>
	.galaxieGettingStarted { margin: 24px 0; }
	.galaxieGettingStarted h2 { margin: 26px 0 6px; }
	.galaxieGettingStarted .gsNote { opacity: .8; font-size: 90%; }
	.galaxieGettingStarted .gsList { list-style: none; padding: 0; margin: 10px 0; }
	.galaxieGettingStarted .gsList li { display: flex; gap: 12px; align-items: flex-start; padding: 12px 14px; border-radius: 8px; margin-bottom: 8px; }
	.galaxieGettingStarted .gsMark { flex: 0 0 26px; height: 26px; border-radius: 50%; border: 2px solid currentColor; display: flex; align-items: center; justify-content: center; font-weight: bold; opacity: .55; }
	.galaxieGettingStarted .gsDone .gsMark { opacity: 1; background: ##1a7f37; border-color: ##1a7f37; color: white; }
	.galaxieGettingStarted .gsBody { flex: 1; }
	.galaxieGettingStarted .gsBody strong { display: block; }
	.galaxieGettingStarted .gsDone .gsBody strong { text-decoration: line-through; opacity: .7; }
	.galaxieGettingStarted .gsBody a { white-space: nowrap; }
</style>
<div class="galaxieGettingStarted">
	<blockquote class="k-notification-info"><p><strong>Only you see this part</strong> (you are signed in). Visitors see the welcome above.
	This post stays on your home page until you release your first post, then it steps aside by itself.</p></blockquote>
	<h2>What''s left to set up</h2>
	<ul class="gsList">');
		for (item in steps) {
			writeOutput('
		<li class="' & (item.done ? 'gsDone k-content' : 'k-alt') & '"><span class="gsMark">' & (item.done ? "&##10003;" : "") & '</span>
			<span class="gsBody"><strong>' & encodeForHtml(item.title) & '</strong>' & encodeForHtml(item.text) & ' <a href="' & encodeForHtmlAttribute(item.link) & '">' & encodeForHtml(item.label) & ' &rsaquo;</a>');
			if (structKeyExists(item, "link2")) {
				writeOutput(' &nbsp; <a href="' & encodeForHtmlAttribute(item.link2) & '">' & encodeForHtml(item.label2) & ' &rsaquo;</a>');
			}
			if (structKeyExists(item, "link3")) {
				writeOutput(' &nbsp; <a href="' & encodeForHtmlAttribute(item.link3) & '">' & encodeForHtml(item.label3) & ' &rsaquo;</a>');
			}
			writeOutput('</span></li>
	');
		}
		writeOutput('</ul>
	<h2>What Galaxie can do</h2>
	<p class="gsNote">Each link opens its window in the administrator.</p>
	<ul class="gsList">');
		for (i = 1; i <= arrayLen(features); i++) {
			writeOutput('
		<li class="' & (i mod 2 ? 'k-content' : 'k-alt') & '"><span class="gsBody"><strong>' & encodeForHtml(features[i].title) & '</strong>' & encodeForHtml(features[i].text) & ' <a href="' & encodeForHtmlAttribute(features[i].link) & '">' & encodeForHtml(features[i].label) & ' &rsaquo;</a></span></li>
	');
		}
		writeOutput('</ul>
</div>
');
	}
	return html;
}

private numeric function makePost(
		required string postType,
		required numeric authorId,
		required string title,
		required string description,
		required string body,
		string gradient="" hint="A CSS gradient for the post's picture, so the home page and cards show color rather than the no-picture image. Change it with the post's picture like any other."
	) output="false" hint="A released post or page with this title, made now - or the existing one with this title." {
	var existing = ormExecuteQuery("SELECT PostId, Released FROM Post WHERE Title = :title AND Remove = :removed ORDER BY PostId", { title = arguments.title, removed = false });
	var postId = 0;
	// Made by an earlier run: kept as it is once released; one an interrupted run left unreleased is finished now.
	if (arrayLen(existing) and isBoolean(existing[1][2]) and existing[1][2]) {
		return existing[1][1];
	}
	if (arrayLen(existing)) {
		postId = existing[1][1];
	} else {
		postId = application.blog.posts.insertNewPost(postType = arguments.postType, author = arguments.authorId, title = arguments.title, description = arguments.description);
	}
	// {editLink} in the text (2026-10-20): a link that opens this post in the editor (the admin home opens ?editPost=).
	// savePost reads the author without declaring it as an argument, so it is passed by name.
	application.blog.posts.savePost(postId = postId, postType = arguments.postType, author = arguments.authorId, title = arguments.title, description = arguments.description,
		post = replace(arguments.body, "{editLink}", application.baseUrl & "/admin/?editPost=" & postId, "all"), released = true, emailSubscriber = false);
	if (len(arguments.gradient)) {
		application.blog.posts.savePostHeroGradient(postId = postId, heroGradient = arguments.gradient);
		application.blog.flushGalaxieCache(type = "post", postId = postId);
	}
	return postId;
}

/*//*****************************************************************************************************
		Done
//******************************************************************************************************/

public void function finish() output="false" hint="Applies the home page layout (now that the starter pages exist) and records that setup is finished." {
	var optionObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
	var layout = optionObj.getSetupHomeLayout() ?: "";
	var about = ormExecuteQuery("SELECT PostId FROM Post WHERE Title = 'About' AND IsPage = :isPage AND Remove = :removed ORDER BY PostId", { isPage = true, removed = false });
	if (listFind("about,featured", layout) and arrayLen(about)) {
		application.blog.pageCollections.saveHomepageSettings(showPages = true, pageIdList = about[1], showCollections = false,
			collectionIdList = "", showBlogPosts = layout eq "featured");
	} else if (layout eq "posts") {
		application.blog.pageCollections.saveHomepageSettings(showPages = false, pageIdList = "", showCollections = false,
			collectionIdList = "", showBlogPosts = true);
	}
	// "keep" (2026-10-24) changes nothing: an updated blog's own home page settings stay.
	optionObj = entityLoadByPK("BlogOption", optionObj.getBlogOptionId());
	optionObj.setSetupFinished(dateTimeFormat(application.blog.blogNow(), "yyyy-mm-dd HH:nn"));
	entitySave(optionObj);
	ormFlush();
	application.BlogOptionDbObj = entityLoadByPK("BlogOption", optionObj.getBlogOptionId());
	application.blog.flushGalaxieCache(type = "all");
}

public boolean function sendHello(boolean addToCfblogs="false", string toUrl="https://galaxieblog.org/common/services/newBlogHello.cfm" hint="Where the note goes; another address only for testing.") output="false"
		hint="Say hello (5.0.x, 2026-10-31, owner): on the owner's say-so (two boxes on the Site Wizard's last screen), tells Galaxie Blog's author that this blog is running - its name, address, Galaxie version, engine and database - and, with addToCfblogs, asks to be added to cfblogs.org with its feed and the owner's email. Posted to https://galaxieblog.org (no www: the www address redirects, and a redirected post arrives as a GET) - api/newBlogHello.cfm there, which emails the author. Waits at most 5 seconds; a failure never stops the wizard. Returns true when the note was taken." {
	var engine = application.serverProduct & " " & (server.coldfusion.productVersion ?: "");
	var result = {};
	if (application.serverProduct eq "Lucee" and structKeyExists(server, "lucee")) {
		engine = "Lucee " & server.lucee.version;
	}
	// Not from a development site (Is Production unchecked, 2026-11-18): it isn't a blog people can read yet.
	if (not application.blog.isProductionSite() and arguments.toUrl eq "https://galaxieblog.org/common/services/newBlogHello.cfm") {
		return false;
	}
	try {
		cfhttp(url="#arguments.toUrl#", method="post", timeout="5", result="result", redirect="true") {
			cfhttpparam(type="formfield", name="siteName", value="#application.BlogDbObj.getBlogTitle()#");
			cfhttpparam(type="formfield", name="siteUrl", value="#application.blogHostUrl#");
			cfhttpparam(type="formfield", name="version", value="#application.blog.getVersion()#");
			cfhttpparam(type="formfield", name="engine", value="#engine#");
			cfhttpparam(type="formfield", name="database", value="#application.databaseType ?: ''#");
			cfhttpparam(type="formfield", name="addToCfblogs", value="#arguments.addToCfblogs#");
			if (arguments.addToCfblogs) {
				cfhttpparam(type="formfield", name="feedUrl", value="#application.blogHostUrl#/rss.cfm");
				cfhttpparam(type="formfield", name="email", value="#application.BlogDbObj.getBlogEmail()#");
			}
		}
		// When it was sent (2026-11-04), so Blog Options can say so: from the Site Wizard or from Blog Options' Say hello.
		if (left(result.statusCode ?: "", 3) eq "200") {
			try {
				application.events.setSetting(0, "helloSentOn", dateFormat(application.blog.blogNow(), "yyyy-mm-dd"));
				if (arguments.addToCfblogs) {
					application.events.setSetting(0, "cfblogsSentOn", dateFormat(application.blog.blogNow(), "yyyy-mm-dd"));
				}
			} catch (any cfcatch) {
			}
		}
		return left(result.statusCode ?: "", 3) eq "200";
	} catch (any cfcatch) {
		return false;
	}
}

}
