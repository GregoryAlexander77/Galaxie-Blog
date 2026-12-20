component displayName="ThemeEditor" output="false" hint="The Themes window's saves (Galaxie 5, 2026-10-20): admin/adminInterface/themeEditor.cfm (window 110), through ProxyController.cfc saveThemeEditor. Picking the theme in use, a theme's look with a live preview, the site's own pictures (the same in every theme) and the site's custom code." {

	/*
		A theme's look is sent and kept with the same names that blog.cfc getTheme() returns (ContentWidth, FontId, KendoThemeId...),
		so a draft can be laid over getTheme()'s result for the preview without translating anything. Only the names in
		variables.lookFields are ever read; anything else that arrives is ignored, and a value out of range or of the wrong kind is
		dropped (left as it was) rather than refused, so one odd old value never stops the rest from saving.

		The preview: the window sends the draft on every change (saveDraft keeps it in the session), then reloads its preview frame
		with ?previewTheme=<alias>&previewLook=1. blog.cfc getSelectedThemeAlias() shows that theme to a signed-in user, getTheme()
		lays the draft over it, and index.cfm turns the page caches off for that request. Visitors never see a draft.

		2026-11-21: converted from tags to script (no change in what it does).
	*/

	variables.lookFields = {
		"KendoThemeId" = { kind = "kendo" },
		"Breakpoint" = { kind = "choice", options = "0,1300" },
		"ContentWidth" = { kind = "int", min = 30, max = 100 },
		"MainContainerWidth" = { kind = "int", min = 40, max = 85 },
		"SideBarContainerWidth" = { kind = "int", min = 15, max = 60 },
		"SiteOpacity" = { kind = "int", min = 75, max = 100 },
		"AlignBlogMenuWithBlogContent" = { kind = "bool" },
		"StretchHeaderAcrossPage" = { kind = "bool" },
		"FontId" = { kind = "font" },
		"FontSize" = { kind = "int", min = 8, max = 24 },
		"FontSizeMobile" = { kind = "int", min = 8, max = 24 },
		"MenuFontId" = { kind = "font" },
		"BlogNameFontId" = { kind = "font" },
		"BlogNameFontSize" = { kind = "int", min = 12, max = 80 },
		"BlogNameFontSizeMobile" = { kind = "int", min = 10, max = 60 },
		"BlogNameTextColor" = { kind = "colour" },
		"DisplayBlogName" = { kind = "bool" },
		"IncludeBackgroundImages" = { kind = "bool" },
		"BlogBackgroundImage" = { kind = "picture" },
		"BlogBackgroundImageMobile" = { kind = "picture" },
		"BlogBackgroundColor" = { kind = "colour" },
		"BlogBackgroundImagePosition" = { kind = "choice", options = "center center|center top|center bottom|50% 25%|left top|left bottom", delimiter = "|" },
		"BlogBackgroundImageRepeat" = { kind = "choice", options = "no-repeat,repeat,repeat-x,repeat-y" },
		"HeaderBackgroundImage" = { kind = "picture" },
		"HeaderStyle" = { kind = "choice", options = "picture,color" },
		"HeaderBackgroundColor" = { kind = "colour" },
		"HeaderBodyDividerImage" = { kind = "picture" },
		"MenuBackgroundImage" = { kind = "picture" },
		"TopMenuAlign" = { kind = "choice", options = "left,center,right" },
		"CoverKendoMenuWithMenuBackgroundImage" = { kind = "bool" },
		// The logos, the phone logo size, the footer picture and the social media picture, per theme (2026-12-07), as the old
		// Theme Settings screen had them. Branding still sets one picture for every theme.
		"LogoImage" = { kind = "picture" },
		"LogoImageMobile" = { kind = "picture" },
		"LogoMobileWidth" = { kind = "int", min = 20, max = 200 },
		"LogoPaddingLeft" = { kind = "int", min = 0, max = 100 },
		"FooterImage" = { kind = "picture" },
		"DefaultLogoImageForSocialMediaShare" = { kind = "picture" }
	};

	// The site's own pictures (Branding): the same in every theme.
	variables.brandFields = {
		"logo" = { column = "LogoImage", folder = "logo", name = "site-logo" },
		"logoMobile" = { column = "LogoImageMobile", folder = "logo", name = "site-logo-mobile" },
		"social" = { column = "DefaultLogoImageForSocialMediaShare", folder = "logo", name = "site-social" },
		"footer" = { column = "FooterImage", folder = "footer", name = "site-footer" }
	};

	// A theme's own pictures (Customize), and the folder an uploaded one goes in.
	variables.pictureFolders = {
		"BlogBackgroundImage" = "background", "BlogBackgroundImageMobile" = "background",
		"HeaderBackgroundImage" = "header", "HeaderBodyDividerImage" = "divider", "MenuBackgroundImage" = "header",
		"LogoImage" = "logo", "LogoImageMobile" = "logo", "FooterImage" = "footer", "DefaultLogoImageForSocialMediaShare" = "logo"
	};

	// The content the Content tab lists, in the order shown.
	variables.contentNames = "aboutWindow,bioWindow,downloadWindow,compositeFooter,navigationMenu,subscribePod,recentPostsPod,recentCommentsPod,categoriesPod,monthlyArchivesPod,blogPostCalendarPod,upcomingEventsPod,downloadPod,cfblogsFeedPod,followPod";

	private void function fail(
		required string message
	) output="false" {
		throw(type="GalaxieBlog.ThemeEditor", message="#arguments.message#");
	}

	/* //*****************************************************************************************************
			Reading
	//****************************************************************************************************** */

	public array function getThemeList() output="false"
			hint="Every theme with its look, for the gallery and the editor: an array of structs keyed like getTheme(), plus ThemeAlias, ThemeName and UseTheme." {
		var rows = ormExecuteQuery("SELECT ThemeId FROM Theme ORDER BY ThemeName");
		var list = [];
		var themeId = "";
		var data = "";
		var themeObj = "";
		for (themeId in rows) {
			data = application.blog.themes.getTheme(themeId = themeId);
			if (arrayLen(data)) {
				themeObj = entityLoadByPK("Theme", themeId);
				data[1]["ThemeAlias"] = themeObj.getThemeAlias();
				data[1]["ThemeName"] = themeObj.getThemeName();
				data[1]["HeaderStyle"] = getHeaderStyle(themeId);
				arrayAppend(list, data[1]);
			}
		}
		return list;
	}

	public struct function getThemeCards(
		boolean onlyInUse="false" hint="Only the themes offered to visitors (Theme.UseTheme)."
	) output="false"
			hint="What the theme cards need (2026-10-20, assets/js/galaxieThemeCards.js, shared by the Themes window and the Site Wizard): { themes: [{ the card's keys, Dark, UseTheme }], fontFaces: the @font-face rules for the fonts the cards use }." {
		var keys = "ThemeId,ThemeAlias,ThemeName,KendoThemeId,Breakpoint,ContentWidth,SideBarContainerWidth,SiteOpacity,IncludeBackgroundImages,BlogBackgroundImage,BlogBackgroundColor,HeaderBackgroundImage,HeaderStyle,HeaderBackgroundColor,LogoImage,DisplayBlogName,BlogNameFont,BlogNameFontType,BlogNameTextColor,MenuFont,MenuFontType,Font,FontType";
		var result = { "themes": [], "fontFaces": "" };
		var renderer = createObject("component", application.rendererComponentPath);
		var fontsDone = {};
		var t = "";
		var row = "";
		var key = "";
		var value = "";
		var themeObj = "";
		for (t in getThemeList()) {
			themeObj = entityLoadByPK("Theme", t["ThemeId"]);
			if (not arguments.onlyInUse or (isBoolean(themeObj.getUseTheme() ?: false) and themeObj.getUseTheme())) {
				// Bracket keys, so Adobe ColdFusion keeps their case for the script.
				row = {};
				for (key in listToArray(keys)) {
					value = structKeyExists(t, key) and not isNull(t[key]) ? t[key] : "";
					if (isBoolean(value) and not isNumeric(value)) {
						value = value ? "1" : "0";
					}
					row[key] = toString(value);
				}
				row["Dark"] = isBoolean(themeObj.getDarkTheme() ?: false) and themeObj.getDarkTheme();
				arrayAppend(result.themes, row);
				for (key in listToArray("Font,MenuFont,BlogNameFont")) {
					value = row[key];
					if (len(value) and not structKeyExists(fontsDone, value)) {
						fontsDone[value] = true;
						result.fontFaces = result.fontFaces & renderer.getOverlayFontFaceStyle(value);
					}
				}
			}
		}
		return result;
	}

	public array function getContentList() output="false"
			hint="The content the Content tab lists: each template's name, whether it is shown, and which themes have the owner's own text (an empty ThemeRef is every theme)." {
		var list = [];
		var name = "";
		var active = "";
		var themes = "";
		var everyTheme = false;
		var row = "";
		// The Follow pod's row is made the first time it's needed (2026-12-13, SocialProfiles.cfc).
		try {
			if (structKeyExists(application.blog, "socialProfiles")) {
				application.blog.socialProfiles.ensurePodTemplate();
			}
		} catch (any podError) {}
		for (name in listToArray(variables.contentNames)) {
			active = ormExecuteQuery("SELECT Active FROM ContentTemplate WHERE ContentTemplateName = :name", { name = name });
			themes = queryExecute("
				SELECT co.ThemeRef FROM ContentOutput co JOIN ContentTemplate ct ON ct.ContentTemplateId = co.ContentTemplateRef
				WHERE ct.ContentTemplateName = :name AND ((co.ContentOutput IS NOT NULL AND " & lenFunction() & "(co.ContentOutput) > 0)
					OR (co.ContentOutputMobile IS NOT NULL AND " & lenFunction() & "(co.ContentOutputMobile) > 0))",
				{ name = { value = name, cfsqltype = "cf_sql_varchar" } }, { datasource = application.dsn });
			everyTheme = false;
			row = 0;
			cfloop(query="themes") {
				if (not len(themes.ThemeRef)) {
					everyTheme = true;
				} else {
					row++;
				}
			}
			arrayAppend(list, {
				"name" = name,
				"shown" = arrayLen(active) ? (isBoolean(active[1]) ? active[1] : true) : true,
				"everyTheme" = everyTheme,
				"themeCount" = row
			});
		}
		return list;
	}

	private string function lenFunction() output="false"
			hint="The database's length function for long text: DATALENGTH on SQL Server (LEN can't take ntext), LENGTH elsewhere." {
		return (application.databaseType ?: "") eq "sqlServer" ? "DATALENGTH" : "LENGTH";
	}

	public struct function getCustomCode() output="false"
			hint="The site's custom code: what goes in the page header and at the end of every page. Taken from the theme in use (or the first theme), and whether every theme has the same." {
		var settings = entityLoad("ThemeSetting");
		var selected = ormExecuteQuery("SELECT Theme.ThemeSettingRef.ThemeSettingId FROM Theme as Theme WHERE Theme.SelectedTheme = true");
		var source = "";
		var setting = "";
		var heads = {};
		var tails = {};
		var icons = {};
		for (setting in settings) {
			if (arrayLen(selected) and setting.getThemeSettingId() eq selected[1]) {
				source = setting;
			}
			heads[hash(setting.getCustomHeaderHtml() ?: "")] = true;
			tails[hash(setting.getTailEndScripts() ?: "")] = true;
			icons[hash(setting.getFavIconHtml() ?: "")] = true;
		}
		if (not isObject(source) and arrayLen(settings)) {
			source = settings[1];
		}
		return {
			"head" = isObject(source) ? (source.getCustomHeaderHtml() ?: "") : "",
			"tail" = isObject(source) ? (source.getTailEndScripts() ?: "") : "",
			"favicon" = isObject(source) ? (source.getFavIconHtml() ?: "") : "",
			"same" = structCount(heads) lte 1 and structCount(tails) lte 1 and structCount(icons) lte 1
		};
	}

	/* //*****************************************************************************************************
			The theme in use
	//****************************************************************************************************** */

	public void function useTheme(
		required numeric themeId
	) output="false"
			hint="Makes this theme the site's theme. themeId 0 picks none, so the site shows a different theme each day." {
		var themeObj = "";
		if (arguments.themeId gt 0) {
			themeObj = entityLoadByPK("Theme", arguments.themeId);
			if (isNull(themeObj)) {
				fail("That theme isn't there any more.");
			}
		}
		transaction {
			ormExecuteQuery("UPDATE Theme SET SelectedTheme = false WHERE SelectedTheme = true");
			if (arguments.themeId gt 0) {
				ormExecuteQuery("UPDATE Theme SET SelectedTheme = true, UseTheme = true WHERE ThemeId = :themeId", { themeId = javacast("int", arguments.themeId) });
			}
		}
		application.blog.flushGalaxieCache(type = "all");
	}

	public void function renameTheme(
		required numeric themeId,
		required string name
	) output="false" hint="A theme's name (2026-12-07, as the old Theme Settings screen had it). Its address alias stays, so links to it keep working." {
		var themeObj = entityLoadByPK("Theme", arguments.themeId);
		var newName = trim(reReplace(arguments.name, '[<>"]', "", "all"));
		if (isNull(themeObj)) {
			fail("That theme isn't there any more.");
		}
		if (not len(newName)) {
			fail("Please type a name.");
		}
		if (len(newName) gt 100) {
			fail("A theme name can be up to 100 characters.");
		}
		if (arrayLen(ormExecuteQuery("SELECT ThemeId FROM Theme WHERE lower(ThemeName) = :name AND ThemeId <> :themeId", { name = lCase(newName), themeId = javacast("int", arguments.themeId) }))) {
			fail("Another theme already has that name.");
		}
		themeObj.setThemeName(newName);
		entitySave(themeObj);
		ormFlush();
		application.blog.flushGalaxieCache(type = "all");
	}

	public void function setThemeOffered(
		required numeric themeId,
		required boolean offered
	) output="false" hint="Whether visitors are offered this theme (Theme.UseTheme): in the theme menu, and in the daily change when no theme is picked (2026-12-07). One theme always stays offered." {
		var themeObj = entityLoadByPK("Theme", arguments.themeId);
		if (isNull(themeObj)) {
			fail("That theme isn't there any more.");
		}
		if (not arguments.offered) {
			if (themeObj.getSelectedTheme() eq true) {
				fail("This is your site's theme, so visitors always get it. Pick another theme first.");
			}
			if (ormExecuteQuery("SELECT count(ThemeId) FROM Theme WHERE UseTheme = true AND ThemeId <> :themeId", { themeId = javacast("int", arguments.themeId) }, true) eq 0) {
				fail("At least one theme has to be offered.");
			}
		}
		themeObj.setUseTheme(arguments.offered ? true : false);
		entitySave(themeObj);
		ormFlush();
		application.blog.flushGalaxieCache(type = "all");
	}

	/* //*****************************************************************************************************
			A theme's look
	//****************************************************************************************************** */

	public struct function cleanLook(
		required struct look
	) output="false"
			hint="Only the look fields this editor knows, each checked. A value that doesn't pass is left out." {
		var clean = {};
		var key = "";
		var field = "";
		var value = "";
		for (key in variables.lookFields) {
			if (structKeyExists(arguments.look, key)) {
				field = variables.lookFields[key];
				value = isSimpleValue(arguments.look[key]) ? trim(arguments.look[key]) : "";
				switch (field.kind) {
					case "int":
						if (isNumeric(value) and value gte field.min and value lte field.max) {
							clean[key] = int(value);
						}
						break;
					case "bool":
						if (isBoolean(value)) {
							clean[key] = value ? true : false;
						}
						break;
					case "choice":
						if (listFind(field.options, value, field.delimiter ?: ",")) {
							clean[key] = value;
						}
						break;
					case "colour":
						if (value eq "" or reFindNoCase("^(##[0-9a-f]{3,8}|rgba?\([0-9., %]+\)|[a-z]{3,20})$", value)) {
							clean[key] = value;
						}
						break;
					case "picture":
						// A theme picture is a path in the blog's images folder (the base URL is added when the page is drawn).
						if (value eq "" or (reFind("^/images/[A-Za-z0-9_\-./ ]+\.(jpg|jpeg|png|gif|webp|svg)$", value) and not find("..", value))) {
							clean[key] = value;
						}
						break;
					case "font":
						if (isNumeric(value) and arrayLen(application.blog.themes.getFont(fontId = value))) {
							clean[key] = int(value);
						}
						break;
					case "kendo":
						if (isNumeric(value) and not isNull(entityLoadByPK("KendoTheme", int(value)))) {
							clean[key] = int(value);
						}
						break;
				}
			}
		}
		return clean;
	}

	public void function saveLook(
		required numeric themeId,
		required struct look
	) output="false"
			hint="Saves a theme's look (the fields in variables.lookFields), then drops the preview draft and the theme's cached pages." {
		var clean = cleanLook(arguments.look);
		var themeObj = entityLoadByPK("Theme", arguments.themeId);
		var setting = "";
		var kendoObj = "";
		var key = "";
		if (isNull(themeObj)) {
			fail("That theme isn't there any more.");
		}
		setting = themeObj.getThemeSettingRef();
		transaction {
			for (key in clean) {
				switch (key) {
					case "KendoThemeId":
						kendoObj = entityLoadByPK("KendoTheme", clean[key]);
						themeObj.setKendoThemeRef(kendoObj);
						themeObj.setDarkTheme(kendoObj.getDarkTheme() ? true : false);
						break;
					case "FontId":
						setting.setFontRef(entityLoadByPK("Font", clean[key]));
						break;
					case "MenuFontId":
						setting.setMenuFontRef(clean[key]);
						break;
					case "BlogNameFontId":
						setting.setBlogNameFontRef(clean[key]);
						break;
					// Text columns.
					case "LogoMobileWidth":
						setting.setLogoMobileWidth(toString(clean[key]));
						break;
					case "LogoPaddingLeft":
						setting.setLogoPaddingLeft(toString(clean[key]));
						break;
					// Not a ThemeSetting column: saved to the blog's settings below.
					case "HeaderStyle":
						break;
					default:
						// The rest are ThemeSetting columns of the same name (only the names above can get here).
						cfinvoke(component=setting, method="set#key#") {
							cfinvokeargument(name="#key#", value="#clean[key]#");
						}
				}
			}
			setting.setDate(application.blog.blogNow());
			entitySave(setting);
			entitySave(themeObj);
		}
		ormFlush();
		if (structKeyExists(clean, "HeaderStyle")) {
			setHeaderStyle(arguments.themeId, clean.HeaderStyle);
		}
		clearDraft();
		application.blog.flushGalaxieCache(type = "all");
	}

	public string function getHeaderStyle(
		required numeric themeId
	) output="false"
			hint="How a theme draws its header (5.0, 2026-10-25): picture (its header picture, what every theme does unless it is changed) or color (its HeaderBackgroundColor as a solid color). Kept in the blog's settings (Events.getSetting), so there is no new column, and remembered here so a page doesn't ask the database each time." {
		if (not structKeyExists(variables, "headerStyles")) {
			variables.headerStyles = {};
		}
		if (not structKeyExists(variables.headerStyles, arguments.themeId)) {
			variables.headerStyles[arguments.themeId] = application.events.getSetting(0, "themeHeaderStyle_" & arguments.themeId, "picture") eq "color" ? "color" : "picture";
		}
		return variables.headerStyles[arguments.themeId];
	}

	public void function setHeaderStyle(
		required numeric themeId,
		required string style
	) output="false"
			hint="Saves a theme's header style (picture or color; see getHeaderStyle). saveLook calls it." {
		application.events.setSetting(0, "themeHeaderStyle_" & arguments.themeId, arguments.style);
		if (not structKeyExists(variables, "headerStyles")) {
			variables.headerStyles = {};
		}
		variables.headerStyles[arguments.themeId] = arguments.style;
	}

	/* //*****************************************************************************************************
			The preview draft
	//****************************************************************************************************** */

	public void function saveDraft(
		required numeric themeId,
		required struct look
	) output="false"
			hint="Keeps the look being edited in the session for the preview frame. Never saved to the database." {
		session.themeEditorDraft = { themeId = arguments.themeId, look = cleanLook(arguments.look) };
	}

	public void function clearDraft() output="false" {
		structDelete(session, "themeEditorDraft");
	}

	public boolean function isPreviewRequest() output="false"
			hint="True when this request is the Themes window's preview frame: a signed-in user, with previewTheme in the address." {
		return isDefined("url.previewTheme") and isSimpleValue(url.previewTheme) and reFind("^[A-Za-z0-9_\-]{1,100}$", url.previewTheme)
			and structKeyExists(application, "Udf") and application.Udf.isLoggedIn();
	}

	public array function applyDraft(
		required array data
	) output="false"
			hint="getTheme()'s result with the preview draft laid over it, when this request is the preview of that theme with previewLook=1. Otherwise the result unchanged." {
		var draft = "";
		var key = "";
		var row = "";
		var font = "";
		var kendoObj = "";
		if (not arrayLen(arguments.data) or not isDefined("url.previewLook") or not isPreviewRequest()
				or not structKeyExists(session, "themeEditorDraft") or session.themeEditorDraft.themeId neq arguments.data[1]["ThemeId"]) {
			return arguments.data;
		}
		draft = session.themeEditorDraft.look;
		row = arguments.data[1];
		for (key in draft) {
			row[key] = draft[key];
		}
		// The names and types that come with an id.
		if (structKeyExists(draft, "FontId")) {
			font = application.blog.themes.getFont(fontId = draft.FontId);
			if (arrayLen(font)) {
				row["Font"] = font[1]["Font"];
				row["FontType"] = font[1]["FontType"];
			}
		}
		if (structKeyExists(draft, "MenuFontId")) {
			font = application.blog.themes.getFont(fontId = draft.MenuFontId);
			if (arrayLen(font)) {
				row["MenuFont"] = font[1]["Font"];
				row["MenuFontType"] = font[1]["FontType"];
			}
		}
		if (structKeyExists(draft, "BlogNameFontId")) {
			font = application.blog.themes.getFont(fontId = draft.BlogNameFontId);
			if (arrayLen(font)) {
				row["BlogNameFont"] = font[1]["Font"];
				row["BlogNameFontType"] = font[1]["FontType"];
			}
		}
		if (structKeyExists(draft, "KendoThemeId")) {
			kendoObj = entityLoadByPK("KendoTheme", draft.KendoThemeId);
			row["KendoTheme"] = kendoObj.getKendoThemeName();
			row["DarkTheme"] = kendoObj.getDarkTheme();
			row["KendoCommonCssFileLocation"] = kendoObj.getKendoCommonCssFileLocation();
			row["KendoThemeCssFileLocation"] = kendoObj.getKendoThemeCssFileLocation();
			row["KendoThemeMobileCssFileLocation"] = kendoObj.getKendoThemeMobileCssFileLocation();
		}
		if (structKeyExists(draft, "Breakpoint")) {
			row["ModernThemeStyle"] = draft.Breakpoint eq 0 ? 1 : 0;
		}
		return arguments.data;
	}

	/* //*****************************************************************************************************
			Pictures
	//****************************************************************************************************** */

	private struct function decodeDataUrl(
		required string dataUrl
	) output="false"
			hint="A base64 data URL as { ext, bytes }." {
		var m = reFind("^data:(image/(svg\+xml|png|gif|jpeg|webp));base64,(.+)$", trim(arguments.dataUrl), 1, true);
		var types = { "svg+xml" = "svg", "png" = "png", "gif" = "gif", "jpeg" = "jpg", "webp" = "webp" };
		if (not m.pos[1]) {
			fail("That file isn't a picture. Please use a PNG, GIF, JPG, WebP or SVG.");
		}
		return { ext = types[mid(trim(arguments.dataUrl), m.pos[3], m.len[3])], bytes = binaryDecode(mid(trim(arguments.dataUrl), m.pos[4], m.len[4]), "base64") };
	}

	private string function writePicture(
		required string dataUrl,
		required string folder,
		required string name,
		numeric maxMb="4"
	) output="false"
			hint="Writes an uploaded picture to images/<folder>/ and returns its theme path (/images/<folder>/<file>)." {
		var picture = decodeDataUrl(arguments.dataUrl);
		var directory = expandPath(application.baseUrl & "/images/" & arguments.folder);
		var fileName = arguments.name & "-" & dateTimeFormat(now(), "yyyymmddHHnnss") & "." & picture.ext;
		if (arrayLen(picture.bytes) gt arguments.maxMb * 1024 * 1024) {
			fail("That picture is larger than #arguments.maxMb# MB. Please use a smaller one.");
		}
		if (picture.ext eq "svg") {
			var svg = toString(picture.bytes, "utf-8");
			if (not reFindNoCase("^\s*(<\?xml[^>]*>\s*)?<svg[\s>]", svg) or reFindNoCase("<script|<foreignObject|<iframe|<embed|<object|\son[a-z]+\s*=|javascript:|<!ENTITY", svg)) {
				fail("That SVG has content a picture can't have (scripts or embedded pages). Please use a plain SVG, or a PNG.");
			}
		}
		if (not directoryExists(directory)) {
			cfdirectory(action="create", directory="#directory#");
		}
		cffile(action="write", file="#directory#/#fileName#", output="#picture.bytes#");
		return "/images/" & arguments.folder & "/" & fileName;
	}

	public string function saveThemePicture(
		required string field,
		required string dataUrl
	) output="false"
			hint="An uploaded background, header, divider or menu picture for the editor. Only written to disk; it becomes the theme's when the owner saves the look. Returns its theme path." {
		if (not structKeyExists(variables.pictureFolders, arguments.field)) {
			fail("A theme has no picture called that.");
		}
		return writePicture(arguments.dataUrl, variables.pictureFolders[arguments.field], "own-" & lCase(arguments.field), 8);
	}

	public string function saveBrandPicture(
		required string kind hint="logo, logoMobile, social or footer",
		required string dataUrl,
		string path="" hint="2026-12-07: instead of an upload, the path of a picture already in the images folder, such as /images/logo/logo.webp."
	) output="false"
			hint="The site's logo, mobile logo, social media picture or footer picture: written to disk (or a path typed by the owner) and set on EVERY theme, so it stays when the theme changes. An empty dataUrl and path clears it. Returns the full address of the new picture." {
		var field = "";
		var picturePath = "";
		if (not structKeyExists(variables.brandFields, arguments.kind)) {
			fail("The site has no picture called that.");
		}
		field = variables.brandFields[arguments.kind];
		if (len(arguments.dataUrl)) {
			picturePath = writePicture(arguments.dataUrl, field.folder, field.name, 4);
		} else if (len(trim(arguments.path))) {
			picturePath = trim(arguments.path);
			if (not reFind("^/images/[A-Za-z0-9_\-./ ]+\.(jpg|jpeg|png|gif|webp|svg)$", picturePath) or find("..", picturePath)) {
				fail("Type a path in the blog's images folder that ends in .png, .gif, .jpg, .webp or .svg.");
			}
			if (not fileExists(expandPath(application.baseUrl & picturePath))) {
				fail("There's no picture at #picturePath#.");
			}
		}
		ormExecuteQuery("
			UPDATE ThemeSetting SET " & field.column & " = :path
		", { path = toString(picturePath) });
		application.blog.flushGalaxieCache(type = "all");
		return len(picturePath) ? application.baseUrl & picturePath : "";
	}

	/* //*****************************************************************************************************
			Content and custom code
	//****************************************************************************************************** */

	public void function setContentShown(
		required string name,
		required boolean shown
	) output="false"
			hint="Shows or hides a window, pod, the menu or the footer (ContentTemplate.Active) - in every theme, as the old Themes screen did." {
		if (not listFind(variables.contentNames, arguments.name)) {
			fail("There's no content called that.");
		}
		ormExecuteQuery("
			UPDATE ContentTemplate SET Active = :shown
			WHERE ContentTemplateName = :name
		", { shown = javacast("boolean", arguments.shown), name = toString(arguments.name) });
		application.blog.flushGalaxieCache(type = "all");
	}

	public struct function getCustomCodeByTheme() output="false" hint="Each theme's own custom code, keyed by ThemeId (2026-12-07), for the Custom code tab's theme picker." {
		var code = {};
		for (var row in ormExecuteQuery("SELECT ThemeId, ThemeSettingRef FROM Theme")) {
			code[toString(row[1])] = { "head" = row[2].getCustomHeaderHtml() ?: "", "tail" = row[2].getTailEndScripts() ?: "", "favicon" = row[2].getFavIconHtml() ?: "" };
		}
		return code;
	}

	public void function saveCustomCode(
		required string head,
		required string tail,
		string favicon="",
		numeric themeId=0
	) output="false"
			hint="The site's custom code (themeId 0, every theme; or one theme's own, 2026-12-07): head goes in each page's header, tail at the end of each page, favicon is the browser icon's tags (in the header too, on every page including the admin). Both arrive with script, style and meta tags renamed (bypassScriptProtection in blogJsContent.cfm), and are put back here." {
		var stringUtils = createObject("component", application.stringUtilsComponentPath);
		var headCode = len(trim(arguments.head)) ? stringUtils.sanitizeStrForDb(arguments.head) : "";
		var tailCode = len(trim(arguments.tail)) ? stringUtils.sanitizeStrForDb(arguments.tail) : "";
		var faviconCode = len(trim(arguments.favicon)) ? stringUtils.sanitizeStrForDb(arguments.favicon) : "";
		if (len(headCode) gt 5000 or len(tailCode) gt 5000) {
			fail("Custom code can be up to 5,000 characters in each box.");
		}
		if (len(faviconCode) gt 2000) {
			fail("The browser icon tags can be up to 2,000 characters.");
		}
		if (arguments.themeId gt 0) {
			var themeObj = entityLoadByPK("Theme", arguments.themeId);
			if (isNull(themeObj)) {
				fail("That theme isn't there any more.");
			}
			var setting = themeObj.getThemeSettingRef();
			setting.setCustomHeaderHtml(toString(headCode));
			setting.setCustomHeaderHtmlApplyAcrossThemes(false);
			setting.setTailEndScripts(toString(tailCode));
			setting.setTailEndScriptsApplyAcrossThemes(false);
			setting.setFavIconHtml(toString(faviconCode));
			setting.setFavIconHtmlApplyAcrossThemes(false);
			entitySave(setting);
			ormFlush();
		} else {
			ormExecuteQuery("
				UPDATE ThemeSetting
				SET CustomHeaderHtml = :headCode,
					CustomHeaderHtmlApplyAcrossThemes = true,
					TailEndScripts = :tailCode,
					TailEndScriptsApplyAcrossThemes = true,
					FavIconHtml = :faviconCode,
					FavIconHtmlApplyAcrossThemes = true
			", { headCode = toString(headCode), tailCode = toString(tailCode), faviconCode = toString(faviconCode) });
		}
		application.blog.flushGalaxieCache(type = "all");
	}

}
