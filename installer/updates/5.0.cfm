<!--- description: Galaxie 5.0: adds the columns for the post hero text, glow and hero styles, the carousel text shadow, the post hero style in Blog Options and the Site Wizard, creates the Scenes and shop tables, switches GreenSock on, turns background pictures back on for themes that have one, and moves the built-in theme backgrounds to their new folder. --->
<!--- The work is done by DatabaseUpdater.cfc's ensureColumns(), which adds only the columns that are missing (ORM may already have
added them when the blog restarted with the new files). --->
<cfscript>
	ensureColumns("Post", [
	{ name: "HeroOverlaySubText", length: 500 },
	{ name: "HeroOverlayFontSizePhone", length: 10 },
	{ name: "HeroOverlayShadow", length: 20 },
	{ name: "HeroOverlayShadowColor", length: 20 },
	{ name: "HeroOverlayGlowColor", length: 20 },
	{ name: "HeroOverlayGlowOpacity", length: 10 },
	{ name: "HeroOverlayGlowSoftness", length: 10 },
	{ name: "HeroStyle", length: 20 }
]);
	// A booking type's picture (2026-10-22).
	ensureColumns("BookingType", [
	{ name: "ImageUrl", length: 500 }
]);
	ensureColumns("Carousel", [
	{ name: "CarouselTextShadow", length: 20 },
	{ name: "CarouselTextShadowColor", length: 20 }
]);
	ensureColumns("BlogOption", [
	{ name: "PostHeroStyle", length: 20 },
	{ name: "SetupStepsDone", length: 200 },
	{ name: "SetupFinished", length: 30 },
	{ name: "SetupHomeLayout", length: 20 }
]);
	// Scenes (Scene, SceneSection, SceneLayer, SceneSetting, SceneTemplate): Scenes.cfc creates its tables the first time it is
	// used, so listing the scenes makes sure they exist now.
	application.blog.getScenes().listScenes();
	// The visitor log's indexes (2026-10-27): only the missing ones; never stops the update.
	ensureLogIndexes();
	addToLog("The Scenes tables are in place.");
	// The shop (2026-10-20): Product, ShopOrder and ShopOrderItem. ORM also adds Payment.ShopOrderRef when it creates them. The shop
	// stays closed until the owner switches it on in Blog Options.
	ensureOrmTables("Product,ShopOrder,ShopOrderItem");
	// GreenSock on (2026-10-20, owner): in 5.0 it covers scenes too, and it only loads on pages that use an animation, so it is
	// switched on once here. An owner can switch it off again in Blog Options.
	gsapTurnedOn = ormExecuteQuery("SELECT count(*) FROM BlogOption WHERE IncludeGsap = :off OR IncludeGsap IS NULL", { off = false }, true);
	if (gsapTurnedOn) {
		ormExecuteQuery("UPDATE BlogOption SET IncludeGsap = :on WHERE IncludeGsap = :off OR IncludeGsap IS NULL", { on = true, off = false });
		application.includeGsap = true;
	}
	addToLog("GreenSock: switched on (#gsapTurnedOn# blog setting changed).");
	// Theme backgrounds (2026-10-21): the built-in themes' background pictures moved to /images/background/themes/, so the themes
	// that still point at the old folders are pointed at the new one. Only the picture fields are changed, and only the folder part,
	// so a picture the owner chose themselves stays the same picture.
	themePathsMoved = 0;
	try {
		themePictureFields = ["BlogBackgroundImage","BlogBackgroundImageMobile","HeaderBackgroundImage","HeaderBodyDividerImage",
		"MenuBackgroundImage","LogoImage","LogoImageMobile","DefaultLogoImageForSocialMediaShare","FooterImage"];
		for (themeSettingRow in entityLoad('ThemeSetting')) {
			for (pictureField in themePictureFields) {
				oldPicture = invoke(themeSettingRow, "get" & pictureField) ?: "";
				if (len(oldPicture)) {
					newPicture = reReplaceNoCase(oldPicture, "/images/background/gregoryalexander/purchased/([^/]+/)?", "/images/background/themes/", "all");
					if (newPicture neq oldPicture) {
						invoke(themeSettingRow, "set" & pictureField, [newPicture]);
						themePathsMoved++;
					}
				}
			}
		}
		if (themePathsMoved) {
			ormFlush();
			application.blog.flushGalaxieCache(type = "all");
		}
	} catch (any cfcatch) {
		addToLog("The theme background folders couldn't be updated: " & cfcatch.message);
	}
	addToLog("Theme backgrounds: #themePathsMoved# picture address(es) moved to the new folder.");
	// Background pictures (2026-10-20): a theme with no background picture, or with "show background pictures" switched off,
	// shows a plain page, and nothing on the old Themes screen made that easy to spot (the owner found Snow like this on
	// galaxieblog.org: switched off while testing, and its picture gone). Every built-in theme ships with its picture on, so:
	// 1. a built-in theme with no background picture gets the one it was installed with (installer/dataFiles/getThemeSetting.txt),
	//    as WebP when the server serves WebP and the file is there, as the installer does;
	// 2. every theme with a background picture has pictures switched on.
	// Either can be changed again in Themes > Customize > Background. HQL, so the boolean is right on every database.
	backgroundsRestored = 0;
</cfscript>
<cftry>
	<cffile action="read" file="#expandPath(application.baseUrl & '/installer/dataFiles/getThemeSetting.txt')#" variable="themeSettingWddx">
	<cfwddx action="wddx2cfml" input="#themeSettingWddx#" output="shippedThemeSettings">
	<cfscript>
		cfloop(query="shippedThemeSettings") {
			shippedPicture = shippedThemeSettings.BlogBackgroundImage;
			shippedMobile = shippedThemeSettings.BlogBackgroundImageMobile;
			if (len(shippedPicture)) {
				if (isDefined("application.serverSupportsWebP") and application.serverSupportsWebP) {
					webpPicture = reReplaceNoCase(shippedPicture, "\.(png|jpg)$", ".webp");
					webpMobile = reReplaceNoCase(shippedMobile, "\.(png|jpg)$", ".webp");
					if (fileExists(expandPath(application.baseUrl & webpPicture))) {
						shippedPicture = webpPicture;
					}
					if (len(shippedMobile) and fileExists(expandPath(application.baseUrl & webpMobile))) {
						shippedMobile = webpMobile;
					}
				}
				missing = ormExecuteQuery("SELECT t.ThemeSettingRef.ThemeSettingId FROM Theme t WHERE t.ThemeName = :name AND (t.ThemeSettingRef.BlogBackgroundImage IS NULL OR t.ThemeSettingRef.BlogBackgroundImage = '')", { name = shippedThemeSettings.ThemeName });
				if (arrayLen(missing)) {
					ormExecuteQuery("UPDATE ThemeSetting SET BlogBackgroundImage = :picture, BlogBackgroundImageMobile = :mobile WHERE ThemeSettingId = :id", { picture = shippedPicture, mobile = len(shippedMobile) ? shippedMobile : shippedPicture, id = missing[1] });
					backgroundsRestored++;
				}
			}
		}
	</cfscript>
	<cfcatch type="any">
		<cfset addToLog("The built-in background pictures couldn't be read, so none were put back: " & cfcatch.message)>
	</cfcatch>
</cftry>
<cfscript>
	backgroundsOff = ormExecuteQuery("SELECT count(*) FROM ThemeSetting WHERE IncludeBackgroundImages = :off AND BlogBackgroundImage IS NOT NULL AND BlogBackgroundImage #application.sqlNotBlank#", { off = false }, true);
	if (backgroundsOff gt 0) {
		ormExecuteQuery("UPDATE ThemeSetting SET IncludeBackgroundImages = :on WHERE IncludeBackgroundImages = :off AND BlogBackgroundImage IS NOT NULL AND BlogBackgroundImage #application.sqlNotBlank#", { on = true, off = false });
	}
	if (backgroundsRestored or backgroundsOff) {
		application.blog.flushGalaxieCache(type = "all");
	}
	addToLog("Background pictures: #backgroundsRestored# put back, #backgroundsOff# switched back on.");
	// Neutral branding (2026-10-25): before 5.0, 29 of the 30 built-in themes linked the favicons on www.gregoryalexander.com, used
	// Gregory Alexander's logo for link previews, and three used the Gregory's Blog logo. Only values still exactly as
	// they were shipped are changed, so anything an owner set stays: the favicon is emptied (the site's own favicon.ico shows), the link
	// preview picture becomes the theme's background picture, and the three logos become the theme's Galaxie logo. The footer keeps the Gregory Alexander logo
	// (owner, 10-25: his branding stays there for now; the themes get redone in a later version). gregoryalexander.com itself is
	// skipped - they are its own.
	brandingChanged = 0;
	if (not findNoCase("gregoryalexander.com", cgi.server_name & " " & (application.blogHostUrl ?: ""))) {
		try {
			oldShare = ["/images/logo/gregoryAlexanderSocialMediaShare.png", "/images/logo/gregoryAlexanderSocialMediaShare.webp"];
			oldLogo = ["/images/logo/gregorysBlogLogo.gif"];
			oldLogoMobile = ["/images/logo/gregorysBlogMobile.png", "/images/logo/gregorysBlogMobile.webp"];
			brandingRows = ormExecuteQuery("SELECT new Map(ts.ThemeSettingId as id, ts.FavIconHtml as favicon, ts.DefaultLogoImageForSocialMediaShare as share, ts.FooterImage as footer, ts.LogoImage as logo, ts.LogoImageMobile as logoMobile, ts.BlogBackgroundImage as background) FROM ThemeSetting ts");
			for (brandingRow in brandingRows) {
				brandingNow = { favicon = brandingRow["favicon"] ?: "", share = brandingRow["share"] ?: "", footer = brandingRow["footer"] ?: "", logo = brandingRow["logo"] ?: "", logoMobile = brandingRow["logoMobile"] ?: "" };
				brandingNew = duplicate(brandingNow);
				if (findNoCase("www.gregoryalexander.com/apple-touch-icon.png", brandingNew.favicon)) {
					brandingNew.favicon = "";
				}
				if (arrayFindNoCase(oldShare, brandingNew.share) and len(brandingRow["background"] ?: "")) {
					brandingNew.share = brandingRow["background"];
				}
				if (arrayFindNoCase(oldLogo, brandingNew.logo)) {
					brandingNew.logo = "/images/logo/logoSilverThemeOs.gif";
				}
				if (arrayFindNoCase(oldLogoMobile, brandingNew.logoMobile)) {
					brandingNew.logoMobile = "/images/logo/logoSilverMobileTheme.gif";
				}
				if (not (brandingNew.favicon eq brandingNow.favicon and brandingNew.share eq brandingNow.share and brandingNew.footer eq brandingNow.footer and brandingNew.logo eq brandingNow.logo and brandingNew.logoMobile eq brandingNow.logoMobile)) {
					ormExecuteQuery("UPDATE ThemeSetting SET FavIconHtml = :favicon, DefaultLogoImageForSocialMediaShare = :share, FooterImage = :footer, LogoImage = :logo, LogoImageMobile = :logoMobile WHERE ThemeSettingId = :id",
					{ favicon = brandingNew.favicon, share = brandingNew.share, footer = brandingNew.footer, logo = brandingNew.logo, logoMobile = brandingNew.logoMobile, id = brandingRow["id"] });
					brandingChanged++;
				}
			}
			if (brandingChanged) {
				application.blog.flushGalaxieCache(type = "all");
			}
		} catch (any cfcatch) {
			addToLog("The themes' Gregory Alexander favicons and logos couldn't be replaced: " & cfcatch.message);
		}
		addToLog("Theme branding: #brandingChanged# theme(s) changed from Gregory Alexander's favicon and logos to neutral ones.");
	}
	// The settings file (2026-10-20): blogs installed before 4.9 kept the installer's copy of the administrator's password and
	// security answers in blog.ini.cfm. The administrator is saved with a hashed password, so the copies are emptied here (the
	// installer has done this itself since 2026-10-12).
	if (structKeyExists(application, "blogIniPath") and fileExists(application.blogIniPath)) {
		clearedIniKeys = 0;
		// Blog Settings keeps the datasource password on the same line (password), so a value that matches the blog's saved
		// datasource password is the owner's and stays.
		savedDsnPassword = isNull(application.BlogDbObj.getBlogDsnPassword()) ? "" : application.BlogDbObj.getBlogDsnPassword();
		cfloop(list="password,securityAnswer1,securityAnswer2,securityAnswer3", index="iniKey") {
			if (len(getProfileString(application.blogIniPath, "default", iniKey)) and not (iniKey eq "password" and len(savedDsnPassword) and getProfileString(application.blogIniPath, "default", iniKey) eq savedDsnPassword)) {
				setProfileString(application.blogIniPath, "default", iniKey, "");
				clearedIniKeys++;
			}
		}
		addToLog("Settings file: #clearedIniKeys# leftover installer value(s) cleared.");
	}
</cfscript>
